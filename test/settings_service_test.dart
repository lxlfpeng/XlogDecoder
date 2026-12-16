import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xlog_decoder/services/settings_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final key = 'cd' * 32;
  const legacy = 'KCryptPrivateKey';
  setUp(() {
    SharedPreferences.setMockInitialValues({legacy: key});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('a silent secure storage deletion failure is reported', () async {
    final settings = SettingsService(storage: _StickyStorage());
    expect(await settings.setPrivateKey(''), isFalse);
  });

  test(
      'invalid preference types fall back independently and preserve secure keys',
      () async {
    SharedPreferences.setMockInitialValues({
      'appearance': 1,
      'KEnableCryptKey': 'false',
      legacy: true,
      'logEditor': 'custom',
      'customEditorPath': false,
      'autoOpen': 'single',
      'KXlogSavePathKey': 42,
    });
    FlutterSecureStorage.setMockInitialValues({legacy: key});
    final service = SettingsService();
    final saved = await service.load();
    expect(saved.encrypted, isTrue);
    expect(saved.privateKey, key);
    expect((await service.themeMode()).name, 'system');
    expect(await service.outputPath(), isNull);
    final editor = await service.openPreferences();
    expect(editor.editor.name, 'system');
    expect(editor.path, isNull);
    expect(editor.autoOpen.name, 'single');
  });

  test('legacy key survives restart after plaintext migration', () async {
    expect((await SettingsService().load()).privateKey, key);
    expect(
        (await SharedPreferences.getInstance()).containsKey(legacy), isFalse);
    expect((await SettingsService().load()).privateKey, key);
  });

  test('unverified secure writes preserve the old key and encryption flag',
      () async {
    SharedPreferences.setMockInitialValues(
        {legacy: key, 'KEnableCryptKey': false});
    final result = await SettingsService(storage: _UnavailableStorage()).load();
    expect(result.warning, isNotNull);
    expect(result.privateKey, key);
    expect(result.encrypted, isFalse);
    expect((await SharedPreferences.getInstance()).getString(legacy), key);
  });

  test(
      'a conflicting stored key does not silently destroy a different legacy key',
      () async {
    FlutterSecureStorage.setMockInitialValues({legacy: 'ab' * 32});
    final result = await SettingsService().load();
    expect(result.warning, isNotNull);
    expect((await SharedPreferences.getInstance()).getString(legacy), key);
    expect(result.privateKey, 'ab' * 32);
  });

  test('clearing a key cannot restore a stale legacy value', () async {
    final settings = SettingsService();
    await settings.load();
    await settings.setPrivateKey('');
    expect((await SettingsService().load()).privateKey, isEmpty);
    expect(
        (await SharedPreferences.getInstance()).containsKey(legacy), isFalse);
  });

  test('rapid changes persist the last key without writing preferences',
      () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();
    await Future.wait(
        [settings.setPrivateKey('ab' * 32), settings.setPrivateKey(key)]);
    expect((await SettingsService().load()).privateKey, key);
    expect(
        (await SharedPreferences.getInstance()).containsKey(legacy), isFalse);
  });
}

class _UnavailableStorage extends Fake implements FlutterSecureStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #read) return Future<String?>.value(null);
    if (invocation.memberName == #write) return Future<void>.value();
    return super.noSuchMethod(invocation);
  }
}

class _StickyStorage extends Fake implements FlutterSecureStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #read) return Future<String?>.value('ab' * 32);
    if (invocation.memberName == #delete) return Future<void>.value();
    return super.noSuchMethod(invocation);
  }
}
