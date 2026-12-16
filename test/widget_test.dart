import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:xlog_decoder/services/editor_service.dart';
import 'package:xlog_decoder/app/models/log_editor.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:macos_ui/macos_ui.dart';
import 'package:xlog_decoder/app/controllers/update_controller.dart';
import 'package:xlog_decoder/app/controllers/xlog_controller.dart';
import 'package:xlog_decoder/main.dart';
import 'package:xlog_decoder/services/file_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    Get.lazyPut<UpdateController>(
        () => UpdateController(fetch: () async => null));
  });
  testWidgets('the app, home page and settings show XlogDecoder',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(tester.widget<MacosApp>(find.byType(MacosApp)).title, 'XlogDecoder');
    expect(find.text('XlogDecoder'), findsOneWidget);
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('XlogDecoder'), findsOneWidget);
  });

  testWidgets(
      'about reads installed version and returns to settings via Escape',
      (tester) async {
    SharedPreferences.setMockInitialValues({'appearance': 'dark'});
    PackageInfo.setMockInitialValues(
        appName: 'XlogDecoder',
        packageName: 'com.lxlfpeng.xlogdecoder',
        version: '3.2.1',
        buildNumber: '19',
        buildSignature: '');
    await tester.binding.setSurfaceSize(const Size(760, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('关于'));
    await tester.pumpAndSettle();
    expect(find.text('版本 3.2.1（构建 19）'), findsOneWidget);
    expect(find.text('项目主页').hitTestable(), findsOneWidget);
    expect(find.text('版本发布').hitTestable(), findsOneWidget);
    expect(find.text('反馈问题').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('外观'), findsOneWidget);
    await tester.tap(find.text('返回'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('关于'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('返回'));
    await tester.pumpAndSettle();
    expect(find.text('选择文件'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Decoder controls fit before and after window resizing',
      (tester) async {
    SharedPreferences.setMockInitialValues({'KXlogSavePathKey': '/tmp'});
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.binding.setSurfaceSize(const Size(800, 600));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(MacosTextField), findsOneWidget);
    expect(find.text('加密日志').hitTestable(), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(1024, 800));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('使用帮助').hitTestable(), findsOneWidget);
    expect(find.text('选择文件夹').hitTestable(), findsOneWidget);
    expect(find.text('选择文件').hitTestable(), findsOneWidget);
  });

  testWidgets('help explains decoding without changing the saved key',
      (tester) async {
    SharedPreferences.setMockInitialValues({'KCryptPrivateKey': 'saved'});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('使用帮助'));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.byType(MacosAlertDialog),
            matching: find.textContaining('.xlog')),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(MacosAlertDialog),
            matching: find.textContaining('XlogOutput')),
        findsOneWidget);
    expect(find.byType(MacosAlertDialog), findsOneWidget);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    expect(find.byType(MacosAlertDialog), findsNothing);
    expect(Get.find<XlogController>().privateKey, 'saved');
    expect(tester.widget<EditableText>(find.byType(EditableText)).obscureText,
        isTrue);
    expect(
        tester.widget<MacosTextField>(find.byType(MacosTextField)).placeholder,
        isNot('saved'));
  });

  testWidgets('dragging toggles only the file drop overlay', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final target = tester.widget<DropTarget>(find.byType(DropTarget));
    final details = DropEventDetails(
        localPosition: Offset.zero, globalPosition: Offset.zero);
    final hint = find.text('松开以添加日志');
    target.onDragEntered!(details);
    await tester.pump();
    expect(hint, findsOneWidget);
    target.onDragExited!(details);
    await tester.pump();
    expect(hint, findsNothing);
    expect(tester.widget(find.byType(DropTarget)), same(target));
  });

  testWidgets(
      'the whole drop panel opens the picker, folder button uses its own picker',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final files = _RetryFiles();
    Get.lazyPut(() => XlogController(onError: (_) {}, files: files));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('拖入日志文件或文件夹'));
    await tester.pumpAndSettle();
    expect(find.text('picked.xlog'), findsOneWidget);
    files.retry.complete(File('folder.log'));
    await tester.tap(find.text('选择文件夹'));
    await tester.pumpAndSettle();
    expect(find.text('folder.xlog'), findsOneWidget);
    expect(find.text('picked.xlog'), findsOneWidget);
  });

  testWidgets('an active batch continues on the settings page', (tester) async {
    SharedPreferences.setMockInitialValues({'KXlogSavePathKey': '/tmp'});
    final files = _RetryFiles();
    Get.lazyPut(() => XlogController(onError: (_) {}, files: files));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final controller = Get.find<XlogController>();
    final job =
        controller.addPaths(['bad.xlog', 'working.xlog', 'pending.xlog']);
    await tester.pumpAndSettle();
    expect(find.text('等待中'), findsOneWidget);
    expect(find.text('解码中'), findsOneWidget);
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('恢复默认'));
    await tester.pumpAndSettle();
    expect(controller.outputPath, isNull);
    expect(
        (await SharedPreferences.getInstance()).containsKey('KXlogSavePathKey'),
        isFalse);
    files.retry.complete(File('working.log'));
    await job;
    await tester.tap(find.text('返回'));
    await tester.pumpAndSettle();
    expect(find.text('成功'), findsNWidgets(2));
    expect(find.text('失败'), findsOneWidget);
  });

  testWidgets(
      'retry updates the failed row in place and removes the retry button',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final files = _RetryFiles();
    Get.lazyPut(() => XlogController(onError: (_) {}, files: files));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await Get.find<XlogController>().addPaths(['sample.xlog']);
    await tester.pumpAndSettle();
    expect(find.text('失败'), findsOneWidget);
    final retry = find.textContaining('重试失败项');
    expect(retry.hitTestable(), findsOneWidget);
    await tester.tap(retry);
    await tester.pump();
    expect(find.text('取消全部'), findsOneWidget);
    expect(find.text('选择文件夹').hitTestable(), findsOneWidget);
    files.retry.complete(File('sample.xlog.log'));
    await tester.pumpAndSettle();
    expect(find.text('sample.xlog'), findsOneWidget);
    expect(find.text('成功'), findsOneWidget);
    expect(find.text('打开文件').hitTestable(), findsOneWidget);
    expect(retry, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'appearance survives reopening, and settings preserve the current queue',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    Get.lazyPut(() => XlogController(onError: (_) {}, files: _RetryFiles()));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final controller = Get.find<XlogController>();
    await controller.addPaths(['failed.xlog']);
    await tester.pumpAndSettle();
    expect(find.text('选择文件').hitTestable(), findsOneWidget);
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.byType(DropTarget), findsNothing);
    expect(find.text('选择输出目录').hitTestable(), findsOneWidget);
    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(MacosTheme.brightnessOf(tester.element(find.text('深色'))),
        Brightness.dark);
    await tester.tap(find.text('返回'));
    await tester.pumpAndSettle();
    expect(Get.find<XlogController>(), same(controller));
    expect(find.text('failed.xlog'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(MacosTheme.brightnessOf(tester.element(find.text('选择文件'))),
        Brightness.dark);
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    expect(MacosTheme.brightnessOf(tester.element(find.text('浅色'))),
        Brightness.light);
  });

  testWidgets('today has one collapsible group and rows display local times',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final (controller, _) = await _pumpSuccessfulTask(tester);
    await controller.addPaths(['second.xlog']);
    await tester.pumpAndSettle();
    final group = find.textContaining('今天');
    expect(group, findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d{2}:\d{2}$')), findsNWidgets(2));
    expect(tester.getTopLeft(find.text('second.xlog')).dy,
        lessThan(tester.getTopLeft(find.text('input.xlog')).dy));
    await tester.tap(group);
    await tester.pumpAndSettle();
    expect(find.text('second.xlog'), findsNothing);
    await tester.tap(group);
    await tester.pumpAndSettle();
    expect(find.text('second.xlog'), findsOneWidget);
  });

  testWidgets('an open confirmation never clears tasks added afterwards',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final (controller, _) = await _pumpSuccessfulTask(tester);
    await tester.tap(find.text('清除当天记录'));
    await tester.pumpAndSettle();
    expect(find.textContaining('将清除 1 条解码记录'), findsOneWidget);
    await controller.addPaths(['later.xlog']);
    await tester.pumpAndSettle();
    await tester.tap(find.text('清除'));
    await tester.pumpAndSettle();
    expect(controller.tasks, hasLength(2));
    expect(find.textContaining('任务列表已变化'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('later.xlog'), findsOneWidget);
    expect(find.text('input.xlog'), findsOneWidget);
  });

  testWidgets(
      'new drops reveal results after collapsing today or filtering failures',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final files = _RetryFiles()..retry.complete(File('new.log'));
    Get.lazyPut(() => XlogController(onError: (_) {}, files: files));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final controller = Get.find<XlogController>();
    await controller.addPaths(['failed.xlog']);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('今天'));
    await tester.pumpAndSettle();
    expect(find.text('failed.xlog'), findsNothing);
    await controller.addPaths(['next.xlog']);
    await tester.pumpAndSettle();
    expect(find.text('next.xlog').hitTestable(), findsOneWidget);
    await tester.tap(find.text('仅看失败'));
    await tester.pumpAndSettle();
    expect(find.text('next.xlog'), findsNothing);
    await controller.addPaths(['latest.xlog']);
    await tester.pumpAndSettle();
    expect(find.text('latest.xlog').hitTestable(), findsOneWidget);
    expect(find.text('清空记录'), findsOneWidget);
  });

  testWidgets('a new drop returns a scrolled task list to the newest row',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final (controller, _) = await _pumpSuccessfulTask(tester);
    await controller.addPaths(List.generate(32, (i) => 'item$i.xlog'));
    await tester.pumpAndSettle();
    await tester.drag(find.text('item0.xlog'), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('item0.xlog').hitTestable(), findsNothing);
    await controller.addPaths(['newest.xlog']);
    await tester.pumpAndSettle();
    expect(find.text('newest.xlog').hitTestable(), findsOneWidget);
  });

  testWidgets(
      'midnight rolls over and history can be retried, filtered and cleared by date',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(900, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var now = DateTime(2025, 12, 31, 23, 59, 59);
    final files = _RetryFiles();
    Get.lazyPut(
        () => XlogController(onError: (_) {}, files: files, now: () => now));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final controller = Get.find<XlogController>();
    await controller.addPaths(['earlier.xlog']);
    await tester.pumpAndSettle();
    expect(find.text('23:59'), findsOneWidget);
    now = DateTime(2026, 1, 1, 0, 1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('昨天 · 2025年12月31日'), findsOneWidget);
    expect(find.text('earlier.xlog'), findsNothing);
    files.retry.complete(File('done.log'));
    await controller.addPaths(['today.xlog']);
    await tester.pumpAndSettle();
    expect(find.text('今天 · 1月1日'), findsOneWidget);
    expect(find.text('00:01'), findsOneWidget);
    await tester.tap(find.text('仅看失败'));
    await tester.pumpAndSettle();
    expect(find.text('earlier.xlog'), findsOneWidget);
    expect(find.text('today.xlog'), findsNothing);
    await tester.tap(find.text('重试失败项 (1)'));
    await tester.pumpAndSettle();
    expect(controller.failed, 0);
    expect(
        controller.tasks.first.createdAt, DateTime(2025, 12, 31, 23, 59, 59));
    await tester.tap(find.textContaining('昨天'));
    await tester.pumpAndSettle();
    expect(find.text('earlier.xlog'), findsOneWidget);
    expect(find.text('成功'), findsNWidgets(2));
    await tester.tap(find.text('清除当天记录').last);
    await tester.pumpAndSettle();
    expect(find.text('清除当天记录？'), findsOneWidget);
    expect(find.textContaining('2025年12月31日\n将清除 1 条解码记录'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('earlier.xlog'), findsOneWidget);
    expect(controller.tasks, hasLength(2));
    await tester.tap(find.text('清除当天记录').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('清除'));
    await tester.pumpAndSettle();
    expect(find.textContaining('昨天'), findsNothing);
    expect(find.text('today.xlog'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    Get.lazyPut(() => XlogController(onError: (_) {}, now: () => now));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('today.xlog'), findsOneWidget);
    expect(find.textContaining('昨天'), findsNothing);
  });

  testWidgets(
      'clearing one filtered day preserves hidden successful outputs after restart',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final files = _RetryFiles()..retry.complete(File('b.log'));
    Get.lazyPut(() => XlogController(onError: (_) {}, files: files));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final controller = Get.find<XlogController>();
    await controller.addPaths(['a.xlog', 'b.xlog']);
    await tester.pumpAndSettle();
    await tester.tap(find.text('仅看失败'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('清除当天失败项'));
    await tester.pumpAndSettle();
    expect(find.text('清除当天失败项？'), findsOneWidget);
    expect(find.textContaining('1 条失败记录'), findsOneWidget);
    expect(controller.tasks, hasLength(2));
    await tester.tap(find.text('清除'));
    await tester.pumpAndSettle();
    expect(find.text('b.xlog'), findsOneWidget);
    expect(find.text('a.xlog'), findsNothing);
    expect(controller.failed, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('b.xlog'), findsOneWidget);
    expect(find.text('a.xlog'), findsNothing);
    expect(find.text('打开文件'), findsOneWidget);
  });

  testWidgets('filtered clear-all counts hidden records and defaults to cancel',
      (tester) async {
    SharedPreferences.setMockInitialValues({'appearance': 'dark'});
    final files = _RetryFiles()..retry.complete(File('b.log'));
    Get.lazyPut(() => XlogController(onError: (_) {}, files: files));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final controller = Get.find<XlogController>();
    await controller.addPaths(['a.xlog', 'b.xlog']);
    await tester.pumpAndSettle();
    await tester.tap(find.text('仅看失败'));
    await tester.pumpAndSettle();
    for (final key in [LogicalKeyboardKey.escape, LogicalKeyboardKey.enter]) {
      await tester.tap(find.text('清空全部记录'));
      await tester.pumpAndSettle();
      expect(find.byType(MacosAlertDialog), findsOneWidget);
      expect(find.textContaining('全部 2 条解码记录'), findsOneWidget);
      expect(find.textContaining('隐藏的 1 条记录'), findsOneWidget);
      expect(Focus.of(tester.element(find.text('取消'))).hasPrimaryFocus, isTrue);
      expect(MacosTheme.of(tester.element(find.text('清空全部'))).accentColor,
          AccentColor.red);
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(find.byType(MacosAlertDialog), findsNothing);
      expect(controller.tasks, hasLength(2));
      expect(find.text('a.xlog'), findsOneWidget);
      expect(find.text('b.xlog'), findsNothing);
    }
    await tester.tap(find.text('清空全部记录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('清空全部'));
    await tester.pumpAndSettle();
    expect(controller.tasks, isEmpty);
    expect(find.text('暂无解码任务'), findsOneWidget);
  });

  testWidgets('task filtering and clearing leave the saved key alone',
      (tester) async {
    SharedPreferences.setMockInitialValues({'KCryptPrivateKey': 'saved'});
    final files = _RetryFiles();
    Get.lazyPut(() => XlogController(onError: (_) {}, files: files));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final controller = Get.find<XlogController>();
    files.retry.complete(File('b.log'));
    await controller.addPaths(['a.xlog', 'b.xlog']);
    await tester.pumpAndSettle();
    await tester.tap(find.text('仅看失败'));
    await tester.pumpAndSettle();
    expect(find.text('a.xlog'), findsOneWidget);
    expect(find.text('b.xlog'), findsNothing);
    await tester.tap(find.text('仅看失败'));
    await tester.pumpAndSettle();
    expect(find.text('b.xlog'), findsOneWidget);
    await tester.tap(find.text('清空记录'));
    await tester.pumpAndSettle();
    expect(find.text('清空全部记录？'), findsOneWidget);
    expect(find.textContaining('全部 2 条解码记录'), findsOneWidget);
    expect(find.textContaining('不会删除源文件和解码结果'), findsOneWidget);
    expect(controller.tasks, hasLength(2));
    await tester.tap(find.text('清空全部'));
    await tester.pumpAndSettle();
    expect(controller.tasks, isEmpty);
    expect(controller.failed, 0);
    expect(controller.privateKey, 'saved');
    expect(find.text('暂无解码任务'), findsOneWidget);
  });

  testWidgets(
      'settings shortcuts open and close the page with the same controller',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final controller = Get.find<XlogController>();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.comma);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(find.text('跟随系统'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('选择文件'), findsOneWidget);
    expect(Get.find<XlogController>(), same(controller));
  });

  testWidgets(
      'the task button follows the preferred editor and double-click opens the same result',
      (tester) async {
    SharedPreferences.setMockInitialValues({'logEditor': 'cursor'});
    final (controller, editors) = await _pumpSuccessfulTask(tester);
    expect(find.text('用 Cursor 打开'), findsOneWidget);
    await tester.tap(find.text('用 Cursor 打开'));
    await tester.pumpAndSettle();
    final row = find.text('input.xlog');
    await tester.tap(row);
    await tester.pump(const Duration(milliseconds: 90));
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(editors.calls, [
      (LogEditor.cursor, 'renamed_1.log'),
      (LogEditor.cursor, 'renamed_1.log')
    ]);
    await controller.setEditor(LogEditor.sublime);
    await tester.pumpAndSettle();
    expect(find.text('用 Sublime Text 打开'), findsOneWidget);
    await controller.setEditor(LogEditor.vsCode);
    await tester.pumpAndSettle();
    await tester.tap(find.text('用 VS Code 打开'));
    await tester.pumpAndSettle();
    expect(editors.calls.last, (LogEditor.vsCode, 'renamed_1.log'));
    await controller.setEditor(LogEditor.system);
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开文件'));
    await tester.pumpAndSettle();
    expect(editors.calls.last, (LogEditor.system, 'renamed_1.log'));
  });

  testWidgets(
      'right-click renames a successful result and deletes only after confirmation',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final (controller, editors) = await _pumpSuccessfulTask(tester);
    await _rightClick(tester, '成功');
    expect(find.text('删除该条记录'), findsOneWidget);
    await tester.tap(find.text('重命名'));
    await tester.pumpAndSettle();
    final field = find.descendant(
        of: find.byType(MacosAlertDialog),
        matching: find.byType(MacosTextField));
    expect(
        tester.widget<MacosTextField>(field).controller!.text, 'renamed_1.log');
    await tester.enterText(field, 'taken.log');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.textContaining('同名文件'), findsOneWidget);
    await tester.enterText(field, '周报.log');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(MacosAlertDialog), findsNothing);
    expect(find.text('周报.log'), findsOneWidget);
    await tester.tap(find.text('打开文件'));
    await tester.pumpAndSettle();
    expect(editors.calls.single, (LogEditor.system, '周报.log'));

    for (final action in ['取消', '删除']) {
      await _rightClick(tester, '周报.log');
      await tester.tap(find.text('删除该条记录'));
      await tester.pumpAndSettle();
      expect(find.textContaining('不会删除源文件和解码结果'), findsOneWidget);
      expect(controller.tasks, hasLength(1));
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
    }
    expect(controller.tasks, isEmpty);
    expect(find.text('周报.log'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('failed rows allow deletion without offering output actions',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final files = _RetryFiles()..retry.complete(File('b.log'));
    Get.lazyPut(() => XlogController(onError: (_) {}, files: files));
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final controller = Get.find<XlogController>();
    await controller.addPaths(['a.xlog', 'b.xlog']);
    await tester.pumpAndSettle();
    await tester.tap(find.text('仅看失败'));
    await tester.pumpAndSettle();
    await _rightClick(tester, 'a.xlog');
    expect(find.text('重命名'), findsNothing);
    expect(find.text('打开方式'), findsNothing);
    await tester.tap(find.text('删除该条记录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(controller.failed, 0);
    expect(find.text('a.xlog'), findsNothing);
    expect(find.text('b.xlog'), findsOneWidget);
  });

  testWidgets(
      'open-with submenu uses a temporary editor without updating preferences',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'logEditor': 'cursor', 'autoOpen': 'off'});
    final (controller, editors) = await _pumpSuccessfulTask(tester);
    final row = find.text('input.xlog');
    final mouse = await tester.startGesture(tester.getCenter(row),
        buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
    await mouse.up();
    await tester.pumpAndSettle();
    expect(find.text('用 Cursor 打开'), findsNWidgets(2));
    expect(find.text('复制文件路径'), findsOneWidget);
    expect(find.text('打开方式'), findsOneWidget);
    await mouse.moveTo(tester.getCenter(find.text('打开方式')));
    await tester.pumpAndSettle();
    for (final label in [
      '系统默认',
      'VS Code',
      'Cursor',
      'Sublime Text',
      '其他应用…'
    ]) {
      expect(find.text(label).hitTestable(), findsOneWidget);
    }
    await tester.tap(find.text('VS Code'));
    await tester.pumpAndSettle();
    expect(editors.calls, [(LogEditor.vsCode, 'renamed_1.log')]);
    expect(find.text('打开方式'), findsNothing);
    expect(controller.autoOpen, AutoOpen.off);
    expect(controller.editor, LogEditor.cursor);
    expect((await SharedPreferences.getInstance()).getString('logEditor'),
        'cursor');
    expect(find.text('用 Cursor 打开'), findsOneWidget);
  });

  testWidgets(
      'long custom names fit a compact window and an alternate app is not saved',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(760, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final name = "${'My Very Long Editor ' * 4}Pro";
    final path = '/Applications/$name.app';
    SharedPreferences.setMockInitialValues({
      'logEditor': 'custom',
      'customEditorPath': path,
      'appearance': 'dark'
    });
    final (controller, editors) = await _pumpSuccessfulTask(tester);
    final button = find.text('用 $name 打开');
    expect(button.hitTestable(), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(editors.programs, [path]);
    final mouse = await tester.startGesture(tester.getCenter(find.text('定位文件')),
        buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
    await mouse.up();
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开方式'));
    await tester.pumpAndSettle();
    expect(find.text(name).hitTestable(), findsOneWidget);
    editors.selection = '/Applications/Other.app';
    await tester.tap(find.text('其他应用…'));
    await tester.pumpAndSettle();
    expect(editors.programs, [path, '/Applications/Other.app']);
    expect(
        (await SharedPreferences.getInstance()).getString('customEditorPath'),
        path);
    expect(controller.customPath, path);
    expect(controller.editor, LogEditor.custom);
    expect(tester.takeException(), isNull);
  });

  testWidgets('open preferences survive a restart', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('VS Code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('VS Code'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('仅单个文件'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('仅单个文件'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final restored = Get.find<XlogController>();
    expect(restored.editor, LogEditor.vsCode);
    expect(restored.autoOpen, AutoOpen.single);
  });

  testWidgets('closing the application releases its GetX controller',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final controller = Get.find<XlogController>();
    expect(controller.isClosed, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(Get.isRegistered<XlogController>(), isFalse);
    expect(controller.isClosed, isTrue);
  });

  testWidgets('encryption and key input rebuild independently and persist',
      (tester) async {
    SharedPreferences.setMockInitialValues({'KEnableCryptKey': false});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    final checkbox = find.byType(MacosCheckbox);
    expect(tester.widget<MacosCheckbox>(checkbox).value, isFalse);
    final input = find.byType(MacosTextField);
    final oldInput = tester.widget(input);
    await tester.tap(checkbox);
    await tester.pumpAndSettle();
    expect(tester.widget<MacosCheckbox>(checkbox).value, isTrue);
    expect(tester.widget(input), same(oldInput));
    final oldCheckbox = tester.widget(checkbox);
    await tester.enterText(find.byType(EditableText), 'ab' * 32);
    await tester.pump();
    expect(tester.widget(checkbox), same(oldCheckbox));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('KEnableCryptKey'), isTrue);
    expect(prefs.containsKey('KCryptPrivateKey'), isFalse);
    expect(Get.find<XlogController>().privateKey, 'ab' * 32);
  });
}

Future<void> _rightClick(WidgetTester tester, String label) async {
  final mouse = await tester.startGesture(tester.getCenter(find.text(label)),
      buttons: kSecondaryMouseButton, kind: PointerDeviceKind.mouse);
  await mouse.up();
  await tester.pumpAndSettle();
}

Future<(XlogController, _TestEditors)> _pumpSuccessfulTask(
    WidgetTester tester) async {
  final files = _RetryFiles()..first = false;
  final editors = _TestEditors();
  Get.lazyPut(
      () => XlogController(onError: (_) {}, files: files, editors: editors));
  await tester.pumpWidget(const MyApp());
  await tester.pumpAndSettle();
  final controller = Get.find<XlogController>();
  files.retry.complete(File('renamed_1.log'));
  await controller.addPaths(['input.xlog']);
  await tester.pumpAndSettle();
  return (controller, editors);
}

class _RetryFiles extends FileService {
  @override
  Future<File> renameOutput(File source, String value) async {
    if (value == 'taken.log') throw PathExistsException(value, const OSError());
    return File(value);
  }

  @override
  Future<List<String>> pickLogs() async => ['picked.xlog'];

  @override
  Future<String?> pickDirectory() async => 'logs';

  final retry = Completer<File>();
  bool first = true;

  @override
  Future<List<File>> collect(Iterable<String> paths) async => paths
      .map((path) => File(path == 'logs' ? 'logs/folder.xlog' : path))
      .toList();

  @override
  Future<Directory> ensureOutput(String? path) async => Directory('out');

  @override
  Future<File> writeOutput(Directory directory, File input,
      Future<void> Function(File output) write) async {
    if (first) {
      first = false;
      throw const FileSystemException('Output inaccessible');
    }
    return retry.future;
  }
}

class _TestEditors extends EditorService {
  final calls = <(LogEditor, String)>[];
  final programs = <String?>[];
  String? selection;
  @override
  Future<String?> pickApplication() async => selection;
  @override
  Future<void> open(List<File> files, LogEditor editor,
      {String? customPath}) async {
    calls.add((editor, files.single.path));
    programs.add(customPath);
  }
}
