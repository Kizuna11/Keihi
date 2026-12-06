// UC03 / UC04: Scan or upload a receipt (photo or PDF), then read it with OCR (UC05) and Gemini (UC06).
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
import '../../services/pdf_import.dart';
import '../../services/relief_tagging.dart';
import '../../services/repo.dart';
import '../../services/scan_quality.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/mascot.dart';
import '../../widgets/privacy_notice.dart';
import '../../widgets/sheet.dart';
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
  String? _pdfName; // the PDF being read (UC04 PDF import), shown on the busy screen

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
      // Getting past a quality warning means the user chose "Use anyway".
      await _readWithAi(text, image: image, usedPhotoAnyway: quality != ScanQuality.ok);
    } catch (e) {
      if (mounted) showSnack(context, 'Scan failed: $e');
    } finally {
      if (mounted) setState(() => _step = 0);
    }
  }

  /// UC04 (PDF import): an e-receipt PDF goes straight to Gemini. ML Kit can't read a PDF, so there is no OCR
  /// text and no photo quality check.
  Future<void> _importPdf() async {
    if (!await _privacyNoticeAccepted()) return;
    final PickedPdf? pdf;
    try {
      pdf = await pickReceiptPdf();
    } on PdfImportException catch (e) {
      if (mounted) _invalid(e.message);
      return;
    } catch (e) {
      if (mounted) showSnack(context, "Couldn't open the file: $e");
      return;
    }
    if (pdf == null || !mounted) return;
    try {
      setState(() {
        _image = null;
        _pdfName = pdf!.name;
      });
      await _readWithAi('', pdf: pdf);
    } catch (e) {
      if (mounted) showSnack(context, 'Import failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          _step = 0;
          _pdfName = null;
        });
      }
    }
  }

  /// UC06: Gemini reads the receipt ([image], or [pdf] with an empty [text]), then the relief rules and the
  /// user's store memory fill in what they can, and the review screen opens (UC07).
  Future<void> _readWithAi(String text, {File? image, PickedPdf? pdf, bool usedPhotoAnyway = false}) async {
    setState(() => _step = 2);
    final memories = await Repo.storeMemories();
    var parsed = await GeminiService().parse(text,
        image: pdf?.file ?? image,
        mimeType: pdf == null ? 'image/jpeg' : 'application/pdf',
        pastReceipts: memoryHints(memories.values),
        categories: await Repo.categories());
    if (!mounted) return;
    if (pdf != null && !parsed.fromAi) {
      // Every model failed, and a PDF has no OCR text for the regex fallback: the user types it in.
      await openPage(
          context,
          ReviewPage.manual(
              pdf: pdf.file,
              notice: "The AI couldn't read this PDF, so please enter the store and amount yourself."
                  "${parsed.aiError.isEmpty ? '' : '\nReason: ${parsed.aiError}'}"));
      return;
    }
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
    if (!mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ReviewPage(
                parsed: parsed,
                rawText: text,
                image: image,
                pdf: pdf?.file,
                storeAlias: memory == null || memory.to.isEmpty ? null : memory.to,
                usedPhotoAnyway: usedPhotoAnyway)));
  }

  /// The photo may not read well. True = use it anyway, false = retake, null = dismissed (cancel).
  Future<bool?> _askUseAnyway(ScanQuality quality) => showKeihiSheet<bool>(
        context,
        builder: (c) => SheetBody(
          icon: Icons.photo_filter_outlined,
          iconColor: Theme.of(c).colorScheme.tertiary,
          title: 'Check the photo',
          body: Text('${scanQualityMessage(quality)}\n\nYou can retake it, or use it anyway and fix the details '
              'on the next screen.'),
          actions: [
            FilledButton(onPressed: () => confirmSheet(c, true), child: const Text('Use anyway')),
            OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Retake')),
          ],
        ),
      );

  /// Tells the user the image isn't a receipt and lets them scan or pick another one straight away.
  Future<void> _invalid(String reason) async {
    final next = await showKeihiSheet<ImageSource>(
      context,
      builder: (c) => SheetBody(
        leading: const Mascot(size: 72, expression: MascotExpression.worried),
        title: 'Invalid image',
        body: Text('$reason\n\nPlease scan or upload a clear photo of a receipt.'),
        actions: [
          FilledButton(onPressed: () => confirmSheet(c, ImageSource.camera), child: const Text('Scan again')),
          OutlinedButton(onPressed: () => confirmSheet(c, ImageSource.gallery), child: const Text('Upload another')),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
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
    return ListView(padding: _pagePadding(context), children: [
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
      const SizedBox(height: 12),
      _OptionCard(
          icon: Icons.picture_as_pdf_outlined,
          title: 'Import PDF',
          subtitle: 'An e-receipt or bill saved as a PDF (up to 10 MB)',
          onTap: _importPdf),
      const SizedBox(height: 24),
      const ScanTipsCard(),
    ]);
  }

  Widget _busy(BuildContext context) => ListView(padding: _pagePadding(context), children: [
        if (_image != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.file(_image!, height: 280, fit: BoxFit.cover),
          ),
        if (_pdfName case final name?)
          ListTile(leading: const Icon(Icons.picture_as_pdf_outlined, size: 40), title: Text(name)),
        const SizedBox(height: 24),
        Row(children: [
          const Mascot(size: 56, blink: true),
          const SizedBox(width: Space.m),
          Expanded(child: Text('Reading your receipt...', style: Theme.of(context).textTheme.titleMedium)),
        ]),
        const SizedBox(height: Space.s),
        if (_pdfName == null) _StepRow('Reading the receipt text', done: _step > 1, active: _step == 1),
        _StepRow('Understanding the receipt with AI', done: false, active: _step == 2),
      ]);
}

/// 20 around the page, plus room at the bottom for the floating navigation (MediaQuery.padding.bottom).
EdgeInsets _pagePadding(BuildContext context) =>
    EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.paddingOf(context).bottom);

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
