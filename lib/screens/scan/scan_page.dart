// UC03 / UC04: Scan or upload a receipt, then read it with OCR (UC05) and Gemini (UC06).
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../memory/store_memory.dart';
import '../../services/gemini_service.dart';
import '../../services/ocr_service.dart';
import '../../services/repo.dart';
import '../../widgets/dialogs.dart';
import 'review_page.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});
  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  int _step = 0; // 0 idle, 1 reading text, 2 asking Gemini
  File? _image;

  Future<void> _pick(ImageSource src) async {
    try {
      // 2048 px keeps small print readable for OCR while keeping the upload to Gemini small.
      final x = await ImagePicker().pickImage(source: src, maxWidth: 2048, maxHeight: 2048, imageQuality: 85);
      if (x == null) return;
      setState(() {
        _image = File(x.path);
        _step = 1;
      });
      final text = await OcrService().read(_image!);
      if (text.trim().isEmpty) {
        if (mounted) _invalid('No text was found in this image. It may not be a receipt, or it is too dark or blurry.');
        return;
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
      // Fill in what the user chose last time at this store (category, total row, tax relief tags...).
      final memory = Repo.memoryFor(memories, parsed.store);
      if (memory != null) parsed = applyMemory(parsed, memory, text);
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ReviewPage(
                  parsed: parsed,
                  rawText: text,
                  image: _image,
                  storeAlias: memory == null || memory.to.isEmpty ? null : memory.to)));
    } catch (e) {
      if (mounted) showSnack(context, 'Scan failed: $e');
    } finally {
      if (mounted) setState(() => _step = 0);
    }
  }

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
    if (next != null && mounted) {
      _pick(next);
    }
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
          icon: Icons.photo_camera,
          title: 'Take a photo',
          subtitle: 'Use your camera to scan a paper receipt',
          highlight: true,
          onTap: () => _pick(ImageSource.camera)),
      const SizedBox(height: 12),
      _OptionCard(
          icon: Icons.photo_library,
          title: 'Choose from gallery',
          subtitle: 'Pick a receipt photo you already took',
          onTap: () => _pick(ImageSource.gallery)),
      const SizedBox(height: 24),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.lightbulb_outline, color: cs.primary),
            const SizedBox(width: 8),
            Text('Tips for a good scan', style: Theme.of(context).textTheme.titleSmall),
          ]),
          const SizedBox(height: 8),
          for (final tip in const [
            'Lay the receipt flat on a dark surface',
            'Use good lighting and avoid shadows',
            'Fit the whole receipt, including the total, in the frame',
          ])
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.check, size: 18, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(tip)),
              ]),
            ),
        ]),
      ),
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
