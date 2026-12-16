import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/update_service.dart';

class UpdateController extends GetxController {
  UpdateController(
      {this.now = DateTime.now, Future<ReleaseUpdate?> Function()? fetch})
      : _fetch = fetch ?? _latest {
    ready = _load();
  }

  static const _enabledKey = 'updates.automatic';
  static const _dayKey = 'updates.lastDay';
  static const _skipKey = 'updates.skippedVersion';

  final DateTime Function() now;
  final Future<ReleaseUpdate?> Function() _fetch;
  final enabled = false.obs;
  final checking = false.obs;
  late final Future<void> ready;
  SharedPreferences? _prefs;
  String? _lastDay;
  String? _skipped;

  static Future<ReleaseUpdate?> _latest() async {
    final info = await PackageInfo.fromPlatform();
    return UpdateService().check(info.version);
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (isClosed) return;
      _prefs = prefs;
      _lastDay = prefs.get(_dayKey)?.toString();
      _skipped = prefs.get(_skipKey)?.toString();
      enabled.value = prefs.get(_enabledKey) != false;
    } on Exception {
      // If a saved opt-out cannot be read, only allow manual requests.
    }
  }

  Future<bool> _save(String key, String value) async {
    try {
      return await _prefs?.setString(key, value) ?? false;
    } on Exception {
      return false;
    }
  }

  Future<bool> setAutomatic(bool value) async {
    await ready;
    enabled.value = value;
    try {
      return await _prefs?.setBool(_enabledKey, value) ?? false;
    } on Exception {
      return false;
    }
  }

  Future<bool> skip(String version) async {
    await ready;
    _skipped = version;
    return _save(_skipKey, version);
  }

  Future<void> _record(String day) async {
    _lastDay = day;
    await _save(_dayKey, day);
  }

  Future<ReleaseUpdate?> check({bool automatic = false}) async {
    await ready;
    if (isClosed || checking.value) return null;
    final day = now().toLocal().toIso8601String().split('T').first;
    if (automatic && (!enabled.value || _lastDay == day)) return null;
    checking.value = true;
    try {
      // Count even unsuccessful background attempts. Manual retry is always allowed.
      if (automatic) await _record(day);
      if (isClosed || (automatic && !enabled.value)) return null;
      final update = await _fetch();
      if (isClosed) return null;
      if (!automatic) await _record(day);
      if (automatic && (!enabled.value || update?.version == _skipped)) {
        return null;
      }
      return update;
    } on UpdateException {
      if (!automatic) rethrow;
    } on Exception {
      if (!automatic) throw const UpdateException('暂时无法检查更新，请稍后重试。');
    } finally {
      if (!isClosed) checking.value = false;
    }
    return null;
  }
}
