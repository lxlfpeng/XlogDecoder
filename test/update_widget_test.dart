import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:macos_ui/macos_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xlog_decoder/app/controllers/update_controller.dart';
import 'package:xlog_decoder/main.dart';
import 'package:xlog_decoder/services/update_service.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({'appearance': 'dark'});
    PackageInfo.setMockInitialValues(
        appName: 'XlogDecoder',
        packageName: 'com.lxlfpeng.xlogdecoder',
        version: '1.0.0',
        buildNumber: '1',
        buildSignature: '');
  });
  tearDown(Get.reset);

  Future<void> launch(
      WidgetTester tester, Future<ReleaseUpdate?> Function() fetch) async {
    Get.lazyPut<UpdateController>(() => UpdateController(fetch: fetch));
    await tester.binding.setSurfaceSize(const Size(760, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
  }

  testWidgets(
      'long notes fit a compact dark window, skip allows manual check and Escape',
      (tester) async {
    final next = ReleaseUpdate('1.1.0', '## 更新内容\n- 测试日志\n' * 100,
        'https://github.com/lxlfpeng/XlogDecoder/releases/download/v1.1.0/XlogDecoder-1.1.0-macos-universal.dmg');
    await launch(tester, () async => next);
    expect(find.text('发现新版本 1.1.0'), findsOneWidget);
    expect(find.textContaining('测试日志'), findsOneWidget);
    expect(find.text('立即下载').hitTestable(), findsOneWidget);
    await tester.tap(find.text('跳过此版本'));
    await tester.pumpAndSettle();
    expect(
        (await SharedPreferences.getInstance())
            .getString('updates.skippedVersion'),
        '1.1.0');
    await tester.tap(find.text('关于'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.text('发现新版本 1.1.0'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('检查更新'), findsOneWidget);
    expect(find.text('立即下载'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'settings shows installed version and can check with automatic checks off',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'appearance': 'dark', 'updates.automatic': false});
    final pending = Completer<ReleaseUpdate?>();
    var calls = 0;
    await launch(tester, () {
      calls++;
      return pending.future;
    });
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(MacosSwitch));
    await tester.pumpAndSettle();
    expect(find.text('当前版本').hitTestable(), findsOneWidget);
    expect(find.text('v1.0.0').hitTestable(), findsOneWidget);
    expect(calls, 0);
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.text('检查中…'), findsOneWidget);
    await tester.tap(find.text('检查中…'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    pending.complete(const ReleaseUpdate('1.1.0', '更新说明', null));
    await tester.pumpAndSettle();
    expect(find.text('发现新版本 1.1.0'), findsOneWidget);
    await tester.tap(find.text('稍后'));
    await tester.pumpAndSettle();
    expect(find.text('检查更新').hitTestable(), findsOneWidget);
    expect(tester.widget<MacosSwitch>(find.byType(MacosSwitch)).value, isFalse);
  });

  testWidgets(
      'switch disables background requests but manual failures allow retry',
      (tester) async {
    var calls = 0;
    await launch(tester, () async {
      if (++calls <= 2) throw const UpdateException('检查更新超时');
      return null;
    });
    expect(find.text('检查更新超时'), findsNothing);
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    final toggle = find.byType(MacosSwitch);
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getBool('updates.automatic'),
        isFalse);
    await tester.tap(find.text('关于'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.text('检查更新超时'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.text('已是最新版本'), findsOneWidget);
    expect(calls, 3);
  });

  testWidgets(
      'leaving About before the request finishes suppresses a stale dialog',
      (tester) async {
    SharedPreferences.setMockInitialValues({'updates.automatic': false});
    final pending = Completer<ReleaseUpdate?>();
    await launch(tester, () => pending.future);
    await tester.tap(find.text('关于'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.text('检查中…'), findsOneWidget);
    await tester.tap(find.text('返回'));
    await tester.pumpAndSettle();
    pending.complete(const ReleaseUpdate('1.1.0', 'notes', null));
    await tester.pumpAndSettle();
    expect(find.text('发现新版本 1.1.0'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
