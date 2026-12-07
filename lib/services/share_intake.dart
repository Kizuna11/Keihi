// Share to Keihi: images shared from other apps (Android share sheet) arrive here and wait until the Scan screen takes them.
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Images shared in one go. [unusable] counts the items that couldn't be read as an image.
class SharedBatch {
  final List<File> images;
  final int unusable;
  const SharedBatch(this.images, {this.unusable = 0});

  /// From the channel's answer: one path per shared item, null for an item that isn't a usable image.
  factory SharedBatch.fromPaths(List<Object?> paths) =>
      SharedBatch([for (final p in paths) if (p is String && p.isNotEmpty) File(p)],
          unusable: paths.where((p) => p is! String || p.isEmpty).length);

  bool get isEmpty => images.isEmpty && unusable == 0;

  /// Two shares before the first is handled are scanned together.
  SharedBatch plus(SharedBatch o) => SharedBatch([...images, ...o.images], unusable: unusable + o.unusable);
}

/// What the user shared and the app hasn't handled yet. It waits here while the user logs in; HomeShell hands
/// it to the Scan screen once the app is open and sets it back to null.
final pendingShare = ValueNotifier<SharedBatch?>(null);

const _channel = MethodChannel('keihi/share');

/// Adds [batch] to what is waiting (nothing happens for an empty one).
void addShared(SharedBatch batch) {
  if (batch.isEmpty) return;
  pendingShare.value = pendingShare.value?.plus(batch) ?? batch;
}

/// Called once at start-up: takes what was shared to open the app (cold start), then listens for shares while
/// it is open. Errors are ignored: the app works without it.
Future<void> setUpShareIntake() async {
  _channel.setMethodCallHandler((call) async {
    if (call.method == 'sharedWaiting') await _take();
  });
  await _take();
}

Future<void> _take() async {
  try {
    final paths = await _channel.invokeListMethod<Object?>('takeShared');
    if (paths != null) addShared(SharedBatch.fromPaths(paths));
  } catch (e) {
    debugPrint('Share intake: $e');
  }
}
