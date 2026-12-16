import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/models/log_editor.dart';

extension on SharedPreferences {
  // Older versions can leave settings with a different stored type.
  T? readAs<T>(String key) {
    final value = get(key);
    return value is T ? value : null;
  }
}

class SettingsService {
  SettingsService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              // Use the login keychain so local Ad Hoc builds need no access group.
              mOptions: MacOsOptions(
                accountName: 'com.lxlfpeng.xlogdecoder',
                useDataProtectionKeyChain: false,
              ),
            );

  static const _encryption = 'KEnableCryptKey';
  static const _key = 'KCryptPrivateKey';
  static const _appearance = 'appearance';
  static const _directory = 'KXlogSavePathKey';

  final FlutterSecureStorage _storage;
  final Future<SharedPreferences> _prefs = SharedPreferences.getInstance();
  Future<void> _writes = Future.value();

  Future<({bool encrypted, String privateKey, String? warning})> load() async {
    final prefs = await _prefs;
    final legacy = prefs.readAs<String>(_key);
    var value = legacy ?? '';
    String? warning;
    try {
      final saved = await _storage.read(key: _key);
      value = saved ?? value;
      if (saved != null &&
          legacy != null &&
          legacy.isNotEmpty &&
          saved != legacy) {
        warning = '两处私钥不一致，已使用安全存储中的私钥，并保留本地偏好设置中的副本';
      } else if (legacy != null) {
        // A failed migration must never erase the only copy of a key.
        if (saved == null && legacy.isNotEmpty) {
          await _storage.write(key: _key, value: legacy);
          if (await _storage.read(key: _key) != legacy) {
            throw const FormatException('Key migration failed');
          }
        }
        if (!await prefs.remove(_key)) warning = '未能清除本地偏好设置中的私钥副本';
      }
    } on Exception {
      warning = '私钥安全存储不可用，请检查系统权限';
    }
    return (
      encrypted: prefs.readAs<bool>(_encryption) ?? true,
      privateKey: value,
      warning: warning
    );
  }

  Future<({LogEditor editor, AutoOpen autoOpen, String? path})>
      openPreferences() async {
    final prefs = await _prefs;
    final path = prefs.readAs<String>('customEditorPath');
    final hasCustom = path != null && path.trim().isNotEmpty;
    return (
      editor: LogEditor.values.firstWhere(
          (e) =>
              e.name == prefs.get('logEditor') &&
              (e != LogEditor.custom || hasCustom),
          orElse: () => LogEditor.system),
      autoOpen: AutoOpen.values.firstWhere(
          (e) => e.name == prefs.get('autoOpen'),
          orElse: () => AutoOpen.off),
      path: hasCustom ? path : null,
    );
  }

  Future<bool> setEditor(LogEditor editor, {String? customPath}) async {
    final prefs = await _prefs;
    if (customPath != null &&
        !await prefs.setString('customEditorPath', customPath)) return false;
    return prefs.setString('logEditor', editor.name);
  }

  Future<bool> setAutoOpen(AutoOpen mode) async =>
      (await _prefs).setString('autoOpen', mode.name);

  Future<ThemeMode> themeMode() async {
    final name = (await _prefs).get(_appearance);
    return ThemeMode.values.firstWhere((mode) => mode.name == name,
        orElse: () => ThemeMode.system);
  }

  Future<bool> setThemeMode(ThemeMode mode) async =>
      (await _prefs).setString(_appearance, mode.name);

  Future<String?> outputPath() async {
    final path = (await _prefs).readAs<String>(_directory);
    return path == null || path.trim().isEmpty ? null : path;
  }

  Future<bool> setOutputPath(String? path) async {
    final prefs = await _prefs;
    return path == null
        ? prefs.remove(_directory)
        : prefs.setString(_directory, path);
  }

  Future<bool> setEncryption(bool value) async =>
      (await _prefs).setBool(_encryption, value);

  Future<void> get pendingKeyWrites => _writes;

  Future<bool> setPrivateKey(String value) {
    final result = _writes.then((_) async {
      final prefs = await _prefs;
      if (value.isEmpty) {
        if (prefs.containsKey(_key) && !await prefs.remove(_key)) return false;
        await _storage.delete(key: _key);
        return await _storage.read(key: _key) == null;
      } else {
        await _storage.write(key: _key, value: value);
        if (await _storage.read(key: _key) != value) return false;
        if (prefs.containsKey(_key)) return prefs.remove(_key);
      }
      return true;
    });
    // Preserve write order even if one operation failed.
    _writes = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}
