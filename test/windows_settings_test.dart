import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:xlog_decoder/services/windows_settings.dart';

void main() {
  late Directory root;
  late Directory current;
  late Directory previous;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('xlog-rename-');
    current = await Directory(p.join(root.path, 'lxlfpeng', 'XlogDecoder'))
        .create(recursive: true);
    previous = await Directory(
            p.join(root.path, 'com.example', 'mars_xlog_decoder_gui'))
        .create(recursive: true);
  });
  tearDown(() => root.delete(recursive: true));

  test('the most recent Windows product directory takes precedence', () async {
    final renamed =
        await Directory(p.join(previous.parent.path, 'XlogDecoder')).create();
    await File(p.join(renamed.path, 'shared_preferences.json'))
        .writeAsString('{"history":2}');
    await File(p.join(previous.path, 'flutter_secure_storage.dat')).create();
    await importWindowsSettings(current);
    expect(
        await File(p.join(current.path, 'shared_preferences.json'))
            .readAsString(),
        '{"history":2}');
    expect(
        await File(p.join(current.path, 'flutter_secure_storage.dat')).exists(),
        isFalse);
  });

  test(
      'first run imports only application settings without changing original files',
      () async {
    final prefs = await File(p.join(previous.path, 'shared_preferences.json'))
        .writeAsString('{"history":1}');
    final secure =
        await File(p.join(previous.path, 'flutter_secure_storage.dat'))
            .writeAsBytes([0, 255, 8]);
    await File(p.join(previous.path, 'debug.log')).create();
    await importWindowsSettings(current);
    expect(
        await File(p.join(current.path, 'shared_preferences.json'))
            .readAsString(),
        '{"history":1}');
    expect(
        await File(p.join(current.path, 'flutter_secure_storage.dat'))
            .readAsBytes(),
        [0, 255, 8]);
    expect(await File(p.join(current.path, 'debug.log')).exists(), isFalse);
    expect(await prefs.exists(), isTrue);
    expect(await secure.exists(), isTrue);
  });

  test(
      'existing settings and a cleared key take precedence over previous files',
      () async {
    final prefs = await File(p.join(current.path, 'shared_preferences.json'))
        .writeAsString('{}');
    await File(p.join(previous.path, 'shared_preferences.json'))
        .writeAsString('{"history":1}');
    await File(p.join(previous.path, 'flutter_secure_storage.dat')).create();
    await importWindowsSettings(current);
    expect(await prefs.readAsString(), '{}');
    expect(
        await File(p.join(current.path, 'flutter_secure_storage.dat')).exists(),
        isFalse);
  });
}
