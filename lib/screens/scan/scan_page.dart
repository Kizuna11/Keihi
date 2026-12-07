// UC03 / UC04: Scan or upload a receipt (photo or PDF), then read it with OCR (UC05) and Gemini (UC06).
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../services/share_intake.dart';
import '../../theme/keihi_theme.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/floating_nav.dart';
import '../../widgets/mascot.dart';
import '../../widgets/scan_viewfinder.dart';
import '../../widgets/motion.dart';
import '../../widgets/privacy_notice.dart';
import '../../widgets/sheet.dart';
import '../../widgets/system_bars.dart';
import 'review_page.dart';
import 'scan_tips_card.dart';
import '../../services/app_lock.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});
  @override
  State<ScanPage> createState() => ScanPageState();
}

class ScanPageState extends State<ScanPage> {
  int _step = 0; // 0 idle, 1 reading text, 2 asking Gemini, 3 checking the result (display only)
  File? _image;
  String? _pdfName; // the PDF being read (UC04 PDF import), shown on the busy screen

  // Share to Keihi: shared images waiting, and the one being read ("Image 2 of 3") when several were shared.
  final _sharedQueue = <File>[];
  bool _sharing = false;
  int _sharedDone = 0, _sharedTotal = 0;
  bool get _several => _sharing && _sharedTotal > 1;

  /// True while a receipt is being read or reviewed: a share must not interrupt it.
  bool get isBusy => _step != 0 || _sharing;

  /// Share to Keihi: [batch] goes through exactly what "Choose from gallery" does, one image at a time.
  /// While another receipt is being read or reviewed, the images wait and are read after it.
  Future<void> scanShared(SharedBatch batch) async {
    if (batch.images.isEmpty) {
      if (batch.unusable > 0) await _cantUse(batch.unusable);
      return;
    }
    _sharedQueue.addAll(batch.images);
    if (isBusy) {
      final n = batch.images.length;
      showSnack(context, n == 1 ? 'The shared image is read after this receipt.' : '$n shared images are read after this receipt.');
      return;
    }
    if (batch.unusable > 0) {
      showSnack(context, batch.unusable == 1 ? "1 file isn't an image, so it was skipped." : "${batch.unusable} files aren't images, so they were skipped.");
    }
    await _runShared();
  }

  Future<void> _runShared() async {
    if (_sharing || _sharedQueue.isEmpty || !mounted) return;
    _sharing = true;
    try {
      final n = _sharedQueue.length;
      if (n > 1 && await _askScanSeveral(n) != true) return _sharedQueue.clear();
      if (!await _privacyNoticeAccepted()) return _sharedQueue.clear();
      _sharedDone = 0;
      while (_sharedQueue.isNotEmpty && mounted) {
        final image = _sharedQueue.removeAt(0);
        _sharedTotal = _sharedDone + 1 + _sharedQueue.length;
        _sharedDone++;
        // One image: "Retake" picks another photo, as for the gallery. Several: it skips to the next one.
        await _process(image, source: 'shared', retake: _sharedTotal == 1 ? () => _pick(ImageSource.gallery) : () async {});
      }
    } finally {
      _sharing = false;
      _sharedDone = _sharedTotal = 0;
    }
  }

  /// Images shared while another receipt was read: their turn now.
  void _sharedNext() {
    if (_sharedQueue.isNotEmpty && !_sharing) WidgetsBinding.instance.addPostFrameCallback((_) => _runShared());
  }

  Future<bool?> _askScanSeveral(int n) => showKeihiSheet<bool>(
        context,
        builder: (c) => SheetBody(
          icon: Icons.collections_outlined,
          title: 'Scan $n images?',
          body: const Text('Keihi reads them one at a time. You check and save each receipt before the next one.'),
          actions: [
            FilledButton(onPressed: () => confirmSheet(c, true), child: Text('Scan $n images')),
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          ],
        ),
      );

  Future<void> _cantUse(int n) => showKeihiSheet<void>(
        context,
        builder: (c) => SheetBody(
          leading: const Mascot(size: 72, expression: MascotExpression.worried),
          title: n == 1 ? "Keihi can't open this file" : "Keihi can't open these files",
          body: const Text('Share a photo or a screenshot of a receipt (such as JPG, PNG or HEIC). '
              'For an e-receipt saved as a PDF, use Import PDF on the Scan screen.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );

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
      // AppLock.outside: Keihi goes to the background for the picker, and must not lock for it.
      x = await AppLock.instance
          .outside(() => ImagePicker().pickImage(source: src, maxWidth: 2048, maxHeight: 2048, imageQuality: 85));
    } catch (e) {
      if (mounted) showSnack(context, 'Scan failed: $e');
    }
    if (x != null) await _process(File(x.path), retake: () => _pick(src));
  }

  /// OCR (UC05), a quality check, then Gemini (UC06), then the review screen (UC07).
  /// [retake] repeats the same way of capturing (scanner, camera or gallery).
  /// [source] is saved with the receipt: 'scan', or 'shared' for Share to Keihi.
  Future<void> _process(File image, {required Future<void> Function() retake, String source = 'scan'}) async {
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
        // With several shared images, the next one waits until this message is closed.
        final shown = _invalid('No text was found in this image. It may not be a receipt, or it is too dark or blurry.');
        if (_several) await shown;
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
      await _readWithAi(text, image: image, usedPhotoAnyway: quality != ScanQuality.ok, source: source);
    } catch (e) {
      if (mounted) showSnack(context, 'Scan failed: $e');
    } finally {
      if (mounted) setState(() => _step = 0);
      _sharedNext();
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
      _sharedNext();
    }
  }

  /// UC06: Gemini reads the receipt ([image], or [pdf] with an empty [text]), then the relief rules and the
  /// user's store memory fill in what they can, and the review screen opens (UC07).
  Future<void> _readWithAi(String text,
      {File? image, PickedPdf? pdf, bool usedPhotoAnyway = false, String source = 'scan'}) async {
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
      final shown = _invalid(parsed.notReceiptReason);
      if (_several) await shown;
      return;
    }
    setState(() => _step = 3); // display only: the AI has answered; the numbers are checked next
    // UC06 tax relief: keyword rules decide first and only then the AI's suggestion (see relief_tagging.dart).
    parsed = parsed.copyWith(items: tagItems(parsed.items, ReliefRules.current.reliefs));
    // Fill in what the user chose last time at this store (category, total row, tax relief tags...).
    // Their relief choices beat the rules and the AI.
    final memory = Repo.memoryFor(memories, parsed.store);
    if (memory != null) parsed = applyMemory(parsed, memory, text);
    if (!mounted) return;
    HapticFeedback.lightImpact(); // the receipt has been read
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ReviewPage(
                parsed: parsed,
                rawText: text,
                image: image,
                pdf: pdf?.file,
                storeAlias: memory == null || memory.to.isEmpty ? null : memory.to,
                usedPhotoAnyway: usedPhotoAnyway,
                source: source)));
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
    if (_several) return _invalidShared(reason);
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

  /// With several shared images, the message only goes on to the next image (or stops).
  Future<void> _invalidShared(String reason) async {
    final more = _sharedQueue.isNotEmpty;
    final next = await showKeihiSheet<bool>(
      context,
      builder: (c) => SheetBody(
        leading: const Mascot(size: 72, expression: MascotExpression.worried),
        title: 'Image $_sharedDone of $_sharedTotal: invalid image',
        body: Text(reason),
        actions: [
          FilledButton(onPressed: () => confirmSheet(c, true), child: Text(more ? 'Next image' : 'OK')),
          if (more) TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Stop')),
        ],
      ),
    );
    if (more && next == false) _sharedQueue.clear();
  }

  @override
  Widget build(BuildContext context) => SystemBars(
        child: Scaffold(
          appBar: AppBar(title: const Text('Scan Receipt')),
          body: _step == 0 ? _idle(context) : _busy(context),
        ),
      );

  Widget _idle(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(padding: _pagePadding(context), children: [
      const SizedBox(height: Space.s),
      Text('Add a receipt', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: Space.xs),
      Text('Keihi reads the receipt and fills in the store, date, total and category for you.',
          textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
      const SizedBox(height: Space.l),
      // The main way in: a large round button.
      BigScanButton(
          title: 'Scan receipt',
          subtitle: 'Finds the edges, crops and straightens the receipt for you',
          onTap: _scanReceipt),
      const SizedBox(height: Space.l),
      // Opens the phone's photo picker straight away; the photo then goes through the same reading and review.
      _OptionCard(
          icon: Icons.photo_library,
          title: 'Choose from gallery',
          subtitle: 'Pick a photo of a receipt from your phone',
          onTap: () => _pick(ImageSource.gallery)),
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
            // Brackets and a scanning line over the captured photo while it is read; a check once the AI has answered.
            child: ScanViewfinder(
              scanning: _step == 1 || _step == 2,
              done: _step == 3,
              child: Image.file(_image!, height: 280, width: double.infinity, fit: BoxFit.cover),
            ),
          ),
        if (_pdfName case final name?)
          ListTile(leading: const Icon(Icons.picture_as_pdf_outlined, size: 40), title: Text(name)),
        const SizedBox(height: 24),
        Row(children: [
          // Its eyes move left and right while the receipt is read.
          const Mascot(size: 56, expression: MascotExpression.reading),
          const SizedBox(width: Space.m),
          Expanded(
              child: Text(_several ? 'Reading image $_sharedDone of $_sharedTotal...' : 'Reading your receipt...',
                  style: Theme.of(context).textTheme.titleMedium)),
        ]),
        const SizedBox(height: Space.s),
        if (_pdfName == null) _StepRow('Reading the receipt text', done: _step > 1, active: _step == 1),
        _StepRow('Understanding the receipt with AI', done: _step > 2, active: _step == 2),
        _StepRow('Checking the numbers', done: false, active: _step == 3),
      ]);
}

/// 20 around the page; at the bottom, room for the floating navigation (navBottomInset).
EdgeInsets _pagePadding(BuildContext context) => EdgeInsets.fromLTRB(20, 20, 20, navBottomInset(context));

class _OptionCard extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _OptionCard({required this.icon, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = cs.onSurface;
    return PressScale(
      scale: 0.98,
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: cs.secondaryContainer,
                child: Icon(icon, color: cs.onSecondaryContainer),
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
      ),
    );
  }
}

/// The main scan button: a large brand-coloured circle with a soft halo that slowly grows and fades (still when
/// animations are reduced), with its title and subtitle below. The whole group is one button.
class BigScanButton extends StatefulWidget {
  final String title, subtitle;
  final VoidCallback onTap;
  const BigScanButton({super.key, required this.title, required this.subtitle, required this.onTap});

  @override
  State<BigScanButton> createState() => BigScanButtonState();
}

class BigScanButtonState extends State<BigScanButton> with SingleTickerProviderStateMixin {
  late final _halo = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  static const _size = 148.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _halo
        ..stop()
        ..value = 0;
    } else if (!_halo.isAnimating) {
      _halo.repeat();
    }
  }

  @override
  void dispose() {
    _halo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: widget.title,
      hint: widget.subtitle,
      excludeSemantics: true,
      child: PressScale(
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: Radii.large,
          child: Padding(
            padding: const EdgeInsets.all(Space.s),
            child: Column(children: [
              SizedBox.square(
                dimension: _size + Space.xl,
                child: Stack(alignment: Alignment.center, children: [
                  RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _halo,
                      builder: (_, _) => Opacity(
                        opacity: (1 - _halo.value) * 0.35,
                        child: Container(
                          width: _size * (1 + 0.2 * _halo.value),
                          height: _size * (1 + 0.2 * _halo.value),
                          decoration: BoxDecoration(shape: BoxShape.circle, color: brand.fill),
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: _size,
                    height: _size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      // The brand fill, like the Scan button in the navigation (yellow in light and dark).
                      color: brand.fill,
                      boxShadow: Shadows.floating(Theme.of(context).brightness),
                    ),
                    child: Icon(Icons.document_scanner, size: 60, color: brand.onFill),
                  ),
                ]),
              ),
              const SizedBox(height: Space.s),
              Text(widget.title, textAlign: TextAlign.center, style: tt.titleLarge),
              const SizedBox(height: Space.xs),
              Text(widget.subtitle, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// One step of reading a receipt: waiting (empty circle), running (spinner) or done (check). The icon changes with
/// a quick scale and fade, and the text brightens when the step starts.
class _StepRow extends StatelessWidget {
  final String label;
  final bool done, active;
  const _StepRow(this.label, {required this.done, required this.active});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : Motion.medium;
    final Widget icon = done
        ? Icon(Icons.check_circle, key: const ValueKey('done'), color: cs.primary)
        : active
            ? const Padding(
                key: ValueKey('active'), padding: EdgeInsets.all(4), child: CircularProgressIndicator(strokeWidth: 3))
            : Icon(Icons.radio_button_unchecked, key: const ValueKey('waiting'), color: cs.outline);
    return Semantics(
      label: '$label: ${done ? 'done' : active ? 'in progress' : 'waiting'}',
      excludeSemantics: true,
      child: ListTile(
        leading: SizedBox(
          width: 28,
          height: 28,
          child: AnimatedSwitcher(
            duration: duration,
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: child)),
            child: icon,
          ),
        ),
        title: AnimatedDefaultTextStyle(
          duration: duration,
          style: Theme.of(context).textTheme.bodyLarge!.copyWith(color: done || active ? cs.onSurface : cs.outline),
          child: Text(label),
        ),
      ),
    );
  }
}
