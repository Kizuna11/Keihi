// The receipt copy kept on this phone for a saved transaction: View receipt, Share, "Saved on this phone only".
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/receipt_photos.dart';
import '../../widgets/dialogs.dart';
import '../../services/app_lock.dart';

/// Opens a receipt photo full screen with pinch zoom.
void viewReceiptPhoto(BuildContext context, File photo) => showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: InteractiveViewer(maxScale: 6, child: Image.file(photo)),
      ),
    );

/// Shown on a saved transaction that has a receipt copy on this phone (a photo, or an imported PDF).
class SavedReceiptCard extends StatelessWidget {
  final File file;
  final ReceiptFileKind kind;
  const SavedReceiptCard({super.key, required this.file, required this.kind});

  bool get _isPdf => kind == ReceiptFileKind.pdf;

  /// A photo opens in the app; a PDF opens in the phone's PDF viewer.
  Future<void> _view(BuildContext context) async {
    if (!_isPdf) return viewReceiptPhoto(context, file);
    final result = await AppLock.instance.outside(() => OpenFilex.open(file.path, type: 'application/pdf'));
    if (result.type != ResultType.done && context.mounted) {
      showSnack(context, 'No app to open PDFs was found. Use Share to send it to one.');
    }
  }

  Future<void> _share(BuildContext context) async {
    try {
      await AppLock.instance.outside(() => SharePlus.instance.share(ShareParams(
          files: [XFile(file.path, mimeType: _isPdf ? 'application/pdf' : 'image/jpeg')], subject: 'Receipt')));
    } catch (e) {
      if (context.mounted) showSnack(context, 'Couldn\'t share the receipt: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(_isPdf ? Icons.picture_as_pdf_outlined : Icons.receipt_long_outlined, color: cs.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(_isPdf ? 'Receipt PDF' : 'Receipt photo')),
            TextButton.icon(
                onPressed: () => _view(context), icon: const Icon(Icons.visibility_outlined), label: const Text('View receipt')),
            IconButton(onPressed: () => _share(context), tooltip: 'Share', icon: const Icon(Icons.share_outlined)),
          ]),
          Row(children: [
            Icon(Icons.phone_android, size: 14, color: cs.onSurfaceVariant),
            const SizedBox(width: 4),
            Text('Saved on this phone only', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ]),
        ]),
      ),
    );
  }
}
