import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xlog_decoder/app/controllers/update_controller.dart';
import 'package:xlog_decoder/services/update_service.dart';

void main() {
  const release = ReleaseUpdate('2.0.0', 'notes', null);
  late DateTime time;
  late int requests;
  UpdateController create() => UpdateController(
      now: () => time,
      fetch: () async {
        requests++;
        return release;
      });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    time = DateTime(2026, 12, 31, 23, 59);
    requests = 0;
  });

  test('automatic checks run once per local day across restarts', () async {
    final controller = create();
    expect(await controller.check(automatic: true), release);
    expect(await create().check(automatic: true), isNull);
    expect(requests, 1);
    time = time.add(const Duration(minutes: 2));
    expect(await controller.check(automatic: true), release);
    expect(requests, 2);
  });

  test('disabling persists and manual checks ignore both switch and skip',
      () async {
    final controller = create();
    expect(await controller.setAutomatic(false), isTrue);
    expect(await controller.skip(release.version), isTrue);
    final other = create();
    expect(await other.check(automatic: true), isNull);
    expect(requests, 0);
    expect(await other.check(), release);
    await other.setAutomatic(true);
    time = time.add(const Duration(days: 1));
    expect(await create().check(automatic: true), isNull);
    expect(requests, 2);
    time = time.add(const Duration(days: 1));
    const next = ReleaseUpdate('2.0.1', 'notes', null);
    final newer = UpdateController(now: () => time, fetch: () async => next);
    expect(await newer.check(automatic: true), next);
  });

  test(
      'concurrent checks and disabling during a fetch do not show duplicate dialogs',
      () async {
    final pending = Completer<ReleaseUpdate?>();
    final started = Completer<void>();
    final controller = UpdateController(fetch: () {
      started.complete();
      return pending.future;
    });
    final first = controller.check(automatic: true);
    await started.future;
    expect(controller.checking.value, isTrue);
    expect(await controller.check(automatic: true), isNull);
    await controller.setAutomatic(false);
    pending.complete(release);
    expect(await first, isNull);
    expect(controller.checking.value, isFalse);
  });

  test('automatic failure is silent and manual retry reports a useful error',
      () async {
    final controller = UpdateController(fetch: () async {
      requests++;
      throw const UpdateException('无法连接');
    });
    expect(await controller.check(automatic: true), isNull);
    expect(await controller.check(automatic: true), isNull);
    await expectLater(controller.check(), throwsA(isA<UpdateException>()));
    expect(requests, 2);
    expect(controller.checking.value, isFalse);
  });
}
