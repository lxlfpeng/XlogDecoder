import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mars_xlog_decoder_gui/app/models/log_editor.dart';
import 'package:mars_xlog_decoder_gui/services/editor_service.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late File file;
  late List<List<String>> launches;
  late EditorService service;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('xlog editor ');
    file = await File(p.join(temp.path, "中文 &' test.log")).create();
    launches = [];
    service = EditorService(launch: (program, args) async {
      launches.add([program, ...args]);
    });
  });
  tearDown(() => temp.delete(recursive: true));

  test('missing outputs are reported before launching anything', () async {
    await file.delete();
    await expectLater(service.open([file], LogEditor.vsCode),
        throwsA(isA<EditorException>()));
    expect(launches, isEmpty);
  });

  test('missing custom application never falls back to another app', () async {
    await expectLater(
        service.open([file], LogEditor.custom,
            customPath: p.join(temp.path, 'moved.app')),
        throwsA(isA<EditorException>()));
    expect(launches, isEmpty);
  });

  test('macOS groups VS Code inputs without a shell or code CLI', () async {
    final second = await File(p.join(temp.path, 'two.log')).create();
    await service.open([file, second], LogEditor.vsCode);
    expect(launches.single, [
      '/usr/bin/open',
      '-b',
      'com.microsoft.VSCode',
      file.path,
      second.path
    ]);
  }, skip: !Platform.isMacOS);

  test('macOS uses the chosen application path or system association',
      () async {
    final app = await Directory(p.join(temp.path, 'Other Editor.app')).create();
    await service.open([file], LogEditor.custom, customPath: app.path);
    await service.open([file], LogEditor.system);
    expect(launches, [
      ['/usr/bin/open', '-a', app.path, file.path],
      ['/usr/bin/open', file.path]
    ]);
  }, skip: !Platform.isMacOS);
}
