// UC03 / UC04: Scan or upload a receipt, then read it with OCR (UC05) and Gemini (UC06).
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../memory/store_memory.dart';
import '../../models/relief.dart';
import '../../services/document_capture.dart';
import '../../services/gemini_service.dart';
import '../../services/image_enhance.dart';
import '../../services/image_loader.dart';
import '../../services/ocr_service.dart';
import '../../services/relief_tagging.dart';
import '../../services/repo.dart';
import '../../services/scan_quality.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/privacy_notice.dart';
import 'review_page.dart';
import 'scan_tips_card.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});
  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  int _step = 0; // 0 idle, 1 reading text, 2 asking Gemini
  File? _image;

  /// Before the first scan, shows the privacy notice (the photo goes to Gemini). True when the user may go on;
  /// remembered in the profile (`privacyNoticeSeen`), so it is shown once per account.
  Future<bool> _privacyNoticeAccepted() async {
    try {
      if ((await Repo.profile().first)['privacyNoticeSeen'] == true) return true;
    } catch (_) {}
    if (!mounted) return false;
    final ok = await showPrivacyNotice(context, askToContinue: true);
    if (ok) Repo.saveProfile({'privacyNoticeSeen': true}); // not awaited: works offline too
    return ok;
  }

  /// Main camera option: the document scanner. If it can't run on this phone, use the plain camera instead.
  Future<void> _scanReceipt() async {
    if (!await _privacyNoticeAccepted()) return;
    File? scanned;
    try {
      scanned = await scanReceiptDocument();
    } catch (_) {
      if (mounted) showSnack(context, 'The document scanner isn\'t available, so the camera is used instead.');
      return _pick(ImageSource.camera);
    }
    if (scanned != null) await _process(scanned, retake: _scanReceipt);
  }

  /// Gallery option: the document scanner with its gallery button, so the photo is cropped and straightened
  /// like a live scan. If the scanner can't run on this phone, the plain gallery picker is used instead.
  Future<void> _scanFromGallery() async {
    if (!await _privacyNoticeAccepted()) return;
    File? scanned;
    try {
      scanned = await scanReceiptDocument(galleryImport: true);
    } catch (_) {
      if (mounted) showSnack(context, "The document scanner isn't available, so the plain gallery is used instead.");
      return _pick(ImageSource.gallery);
    }
    if (scanned != null) await _process(scanned, retake: _scanFromGallery);
  }

  /// Plain camera or gallery picker, used when the document scanner can't run.
  Future<void> _pick(ImageSource src) async {
    if (!await _privacyNoticeAccepted()) return;
    XFile? x;
    try {
      // 2048 px keeps small print readable for OCR while keeping the upload to Gemini small.
      x = await ImagePicker().pickImage(source: src, maxWidth: 2048, maxHeight: 2048, imageQuality: 85);
    } catch (e) {
      if (mounted) showSnack(context, 'Scan failed: $e');
    }
    if (x != null) await _process(File(x.path), retake: () => _pick(src));
  }

  /// OCR (UC05), a quality check, then Gemini (UC06), then the review screen (UC07).
  /// [retake] repeats the same way of capturing (scanner, camera or gallery).
  Future<void> _process(File image, {required Future<void> Function() retake}) async {
    try {
      setState(() {
        _image = image;
        _step = 1;
      });
      // Optional (kEnhanceImage, off by default): OCR reads a greyscale, contrast-boosted copy; Gemini gets the original.
      final ocrImage = kEnhanceImage ? (await enhancedCopyForOcr(image) ?? image) : image;
      final ocr = await OcrService().read(ocrImage);
      final text = ocr.text;
      if (text.trim().isEmpty) {
        if (mounted) _invalid('No text was found in this image. It may not be a receipt, or it is too dark or blurry.');
        return;
      }
      // Check the photo before spending an AI call on it. The user can always continue.
      final quality =
          checkScanQuality(text: text, ocrConfidence: ocr.confidence, image: await loadGreyThumbnail(image));
      if (quality != ScanQuality.ok) {
        if (!mounted) return;
        final useAnyway = await _askUseAnyway(quality);
        if (useAnyway != true) {
          if (useAnyway == false && mounted) retake(); // not awaited: the busy screen closes first
          return;
        }
      }
      setState(() => _step = 2);
      final memories = await Repo.storeMemories();
      var parsed = await GeminiService().parse(text,
          image: _image, pastReceipts: memoryHints(memories.values), categories: await Repo.categories());
      if (!mounted) return;
      if (!parsed.isReceipt) {
        _invalid(parsed.notReceiptReason);
        return;
      }
      // UC06 tax relief: keyword rules decide first and only then the AI's suggestion (see relief_tagging.dart).
      parsed = parsed.copyWith(items: tagItems(parsed.items, ReliefRules.current.reliefs));
      // Fill in what the user chose last time at this store (category, total row, tax relief tags...).
      // Their relief choices beat the rules and the AI.
      final memory = Repo.memoryFor(memories, parsed.store);
      if (memory != null) parsed = applyMemory(parsed, memory, text);
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ReviewPage(
                  parsed: parsed,
                  rawText: text,
                  image: _image,
                  storeAlias: memory == null || memory.to.isEmpty ? null : memory.to,
                  // Getting here past a quality warning means the user chose "Use anyway".
                  usedPhotoAnyway: quality != ScanQuality.ok)));
    } catch (e) {
      if (mounted) showSnack(context, 'Scan failed: $e');
    } finally {
      if (mounted) setState(() => _step = 0);
    }
  }

  /// The photo may not read well. True = use it anyway, false = retake, null = dismissed (cancel).
  Future<bool?> _askUseAnyway(ScanQuality quality) => showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          icon: Icon(Icons.photo_filter_outlined, color: Theme.of(c).colorScheme.tertiary),
          title: const Text('Check the photo'),
          content: Text('${scanQualityMessage(quality)}\n\nYou can retake it, or use it anyway and fix the details '
              'on the next screen.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Retake')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Use anyway')),
          ],
        ),
      );

  /// Tells the user the image isn't a receipt and lets them scan or pick another one straight away.
  Future<void> _invalid(String reason) async {
    final next = await showDialog<ImageSource>(
      context: context,
      builder: (c) => AlertDialog(
        icon: Icon(Icons.image_not_supported_outlined, color: Theme.of(c).colorScheme.error),
        title: const Text('Invalid image'),
        content: Text('$reason\n\nPlease scan or upload a clear photo of a receipt.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, ImageSource.gallery), child: const Text('Upload another')),
          FilledButton(onPressed: () => Navigator.pop(c, ImageSource.camera), child: const Text('Scan again')),
        ],
      ),
    );
    if (next == ImageSource.camera && mounted) return _scanReceipt();
    if (next == ImageSource.gallery && mounted) return _scanFromGallery();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Scan Receipt')),
        body: _step == 0 ? _idle(context) : _busy(context),
      );

  Widget _idle(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.all(20), children: [
      const SizedBox(height: 8),
      Center(
        child: CircleAvatar(
            radius: 52,
            backgroundColor: cs.primaryContainer,
            child: Icon(Icons.document_scanner_outlined, size: 52, color: cs.onPrimaryContainer)),
      ),
      const SizedBox(height: 16),
      Text('Add a receipt', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 4),
      Text('Keihi reads the receipt and fills in the store, date, total and category for you.',
          textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
      const SizedBox(height: 24),
      _OptionCard(
          icon: Icons.document_scanner,
          title: 'Scan receipt',
          subtitle: 'Finds the edges, crops and straightens the receipt for you',
          highlight: true,
          onTap: _scanReceipt),
      const SizedBox(height: 12),
      _OptionCard(
          icon: Icons.photo_library,
          title: 'Choose from gallery',
          subtitle: 'Tap the gallery icon in the scanner, then crop and straighten the photo',
          onTap: _scanFromGallery),
      const SizedBox(height: 24),
      const ScanTipsCard(),
    ]);
  }

  Widget _busy(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
        if (_image != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.file(_image!, height: 280, fit: BoxFit.cover),
          ),
        const SizedBox(height: 24),
        _StepRow('Reading the receipt text', done: _step > 1, active: _step == 1),
        _StepRow('Understanding the receipt with AI', done: false, active: _step == 2),
      ]);
}

class _OptionCard extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final bool highlight;
  final VoidCallback onTap;
  const _OptionCard(
      {required this.icon, required this.title, required this.subtitle, required this.onTap, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = highlight ? cs.onPrimary : cs.onSurface;
    return Material(
      color: highlight ? cs.primary : cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: highlight ? cs.onPrimary.withValues(alpha: 0.2) : cs.primaryContainer,
              child: Icon(icon, color: highlight ? cs.onPrimary : cs.onPrimaryContainer),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(color: fg, fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(color: fg.withValues(alpha: 0.8))),
              ]),
            ),
            Icon(Icons.chevron_right, color: fg),
          ]),
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final String label;
  final bool done, active;
  const _StepRow(this.label, {required this.done, required this.active});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: SizedBox(
        width: 28,
        height: 28,
        child: done
            ? Icon(Icons.check_circle, color: cs.primary)
            : active
                ? const Padding(padding: EdgeInsets.all(4), child: CircularProgressIndicator(strokeWidth: 3))
                : Icon(Icons.radio_button_unchecked, color: cs.outline),
      ),
      title: Text(label, style: TextStyle(color: done || active ? cs.onSurface : cs.outline)),
    );
  }
}
