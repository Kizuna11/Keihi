// Tests for Share to Keihi: the shared batch (usable and unusable items), cold and warm shares through the channel, and the 'shared' source.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keihi/models/txn.dart';
import 'package:keihi/services/share_intake.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('keihi/share');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() => pendingShare.value = null);
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('a batch keeps the usable images and counts the rest', () {
    final b = SharedBatch.fromPaths(['/c/a.jpg', null, '/c/b.jpg', '']);
    expect([for (final f in b.images) f.path], ['/c/a.jpg', '/c/b.jpg']);
    expect(b.unusable, 2);
    expect(b.isEmpty, isFalse);
    expect(SharedBatch.fromPaths(const []).isEmpty, isTrue);
  });

  test('nothing shared leaves nothing waiting; two shares wait together', () {
    addShared(const SharedBatch([]));
    expect(pendingShare.value, isNull);
    addShared(SharedBatch.fromPaths(['/c/a.jpg']));
    addShared(SharedBatch.fromPaths(['/c/b.jpg', null]));
    expect(pendingShare.value!.images.length, 2);
    expect(pendingShare.value!.unusable, 1);
  });

  test('cold start: what opened the app is taken once; warm: a later share is taken when Android says so', () async {
    final answers = [
      ['/c/cold.jpg'],
      <String>[],
      ['/c/warm1.jpg', '/c/warm2.jpg'],
    ];
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'takeShared');
      return answers[calls++];
    });
    await setUpShareIntake();
    expect(pendingShare.value!.images.single.path, '/c/cold.jpg');

    pendingShare.value = null; // the Scan screen took it
    await messenger.handlePlatformMessage(
        'keihi/share', const StandardMethodCodec().encodeMethodCall(const MethodCall('sharedWaiting')), (_) {});
    expect(pendingShare.value, isNull, reason: 'nothing new was shared');
    await messenger.handlePlatformMessage(
        'keihi/share', const StandardMethodCodec().encodeMethodCall(const MethodCall('sharedWaiting')), (_) {});
    expect([for (final f in pendingShare.value!.images) f.path], ['/c/warm1.jpg', '/c/warm2.jpg']);
  });

  test('no channel (tests, other platforms): nothing happens and nothing throws', () async {
    await setUpShareIntake();
    expect(pendingShare.value, isNull);
  });

  Map<String, dynamic> doc(Object? source) => {
        'store': 'Grab',
        'amount': 12.0,
        'date': Timestamp.fromDate(DateTime(2026, 12, 1)),
        'category': 'Transport',
        'source': ?source,
      };

  test("'shared' is kept; old values read as before", () {
    expect(Txn.fromMap('a', doc('shared')).source, 'shared');
    expect(Txn.fromMap('a', doc('shared')).isManual, isFalse);
    expect(Txn.fromMap('a', doc('manual')).source, 'manual');
    expect(Txn.fromMap('a', doc('scan')).source, 'scan');
    expect(Txn.fromMap('a', doc(null)).source, 'scan');
    expect(Txn.fromMap('a', doc('something else')).source, 'scan');
    expect(Txn.fromMap('a', doc('shared')).toMap()['source'], 'shared');
  });
}
