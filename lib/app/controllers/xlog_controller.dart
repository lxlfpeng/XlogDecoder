import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:get/get.dart';

import '../../services/editor_service.dart';
import '../../services/file_service.dart';
import '../../services/settings_service.dart';
import '../../services/task_history.dart';
import '../../services/xlog_decoder_service.dart';
import '../models/log_editor.dart';
import '../models/xlog_task.dart';

class XlogController extends GetxController {
  XlogController({
    required this.onError,
    this.now = DateTime.now,
    FileService? files,
    EditorService? editors,
    SettingsService? settings,
    XlogDecoderService? decoder,
  })  : _files = files ?? FileService(),
        _editors = editors ?? EditorService(),
        _settings = settings ?? SettingsService(),
        _decoder = decoder ?? XlogDecoderService() {
    ready = _load();
  }

  final DateTime Function() now;
  final _history = TaskHistory();
  Future<void> _writes = Future.value();
  final FileService _files;
  final EditorService _editors;
  final _editor = LogEditor.system.obs;
  final _autoOpen = AutoOpen.off.obs;
  final _customPath = RxnString();
  LogEditor get editor => _editor.value;
  AutoOpen get autoOpen => _autoOpen.value;
  String? get customPath => _customPath.value;

  final SettingsService _settings;
  final XlogDecoderService _decoder;
  final ValueChanged<String> onError;
  late final Future<void> ready;
  final _tasks = <XlogTask>[].obs;
  final _byDay = <DateTime, List<XlogTask>>{};
  void _append(Iterable<XlogTask> tasks) {
    _tasks.addAll(tasks);
    for (final task in tasks) {
      (_byDay[task.day] ??= []).add(task);
    }
  }

  // GetX 4 keeps an empty group keyed by the task after the row is unmounted.
  // Release it only after the last listener, including overlapping rebuilds.
  final _rowListeners = <XlogTask, int>{};
  @override
  VoidCallback addListenerId(Object? key, VoidCallback listener) {
    final remove = super.addListenerId(key, listener);
    if (key is! XlogTask) return remove;
    _rowListeners.update(key, (n) => n + 1, ifAbsent: () => 1);
    return () {
      remove();
      final remaining = _rowListeners[key]! - 1;
      if (remaining == 0) {
        _rowListeners.remove(key);
        disposeId(key);
      } else {
        _rowListeners[key] = remaining;
      }
    };
  }

  UnmodifiableListView<XlogTask> get tasks => UnmodifiableListView(_tasks);
  final _appearance = Rxn<ThemeMode>();
  ThemeMode get themeMode => _appearance.value ?? ThemeMode.system;

  Future<void> setThemeMode(ThemeMode mode) {
    _appearance.value = mode;
    return _save(_settings.setThemeMode(mode));
  }

  final _encrypted = RxnBool();
  bool get encrypted => _encrypted.value ?? true;
  String _privateKey = '';
  String get privateKey => _privateKey;
  String? _outputPath;
  String? get outputPath => _outputPath;

  static const progressId = 'progress';
  Future<void> _tail = Future.value();
  DecodeCancellation _token = DecodeCancellation();
  // New submissions reveal the newest task. A retry keeps the original rows.
  int _submissionId = 0;
  int get submissionId => _submissionId;
  int _total = 0;
  int _remaining = 0;
  int _failed = 0;
  int get total => _total;
  int get remaining => _remaining;
  int get failed => _failed;

  Future<void> _load() async {
    try {
      final appearance = await _settings.themeMode();
      if (isClosed) return;
      _appearance.value ??= appearance;
      final prefs = await _settings.openPreferences();
      if (isClosed) return;
      _editor.value = prefs.editor;
      _autoOpen.value = prefs.autoOpen;
      _customPath.value = prefs.path;
      final saved = await _settings.load();
      if (isClosed) return;
      _encrypted.value ??= saved.encrypted;
      _privateKey = saved.privateKey;
      if (saved.warning != null) _error(saved.warning!);
      _outputPath = await _settings.outputPath();
    } on Exception {
      _error('读取设置失败');
    }
    if (isClosed) return;
    try {
      final history = await _history.load();
      if (isClosed) return;
      _append(history);
      _failed = history.where((task) => task.status == TaskStatus.fail).length;
    } on Exception {
      _error('读取解码历史失败');
    }
    if (!isClosed) update([progressId]);
  }

  // Keep checkpoints, cancellation and clearing in user action order.
  Future<void> _saveHistory(Set<DateTime>? days) {
    _writes = _writes.then((_) async {
      try {
        final saved = await (days == null
            ? _history.clear()
            : _history.save(
                days.expand((day) => _byDay[day] ?? const <XlogTask>[]), days));
        if (saved) return;
      } on Exception {
        // A storage failure must not mark a decoded file as failed.
      }
      _error('保存解码历史失败，本次更改可能在重启后丢失');
    });
    return _writes;
  }

  void _error(String message) {
    if (!isClosed) onError(message);
  }

  Future<void> _save(Future<bool> write) async {
    try {
      if (await write) return;
    } on Exception {
      // Keep the current session usable even when preferences are read-only.
    }
    _error('设置保存失败，本次更改仅在当前会话生效');
  }

  Future<void> setEncryption(bool value) {
    _encrypted.value = value;
    return _save(_settings.setEncryption(value));
  }

  Future<void> setPrivateKey(String value) async {
    await ready;
    if (isClosed) return;
    _privateKey = value.trim();
    if (_privateKey.isEmpty || XlogDecoderService.isValidKey(_privateKey)) {
      await _save(_settings.setPrivateKey(_privateKey));
    }
  }

  bool _picking = false;

  // Share the native panel across shortcuts, toolbar actions and settings.
  Future<T?> _pick<T>(Future<T?> Function() show, String failure) async {
    if (isClosed || _picking) return null;
    _picking = true;
    try {
      return await show();
    } on Exception {
      _error(failure);
      return null;
    } finally {
      _picking = false;
    }
  }

  Future<void> pickFiles() async {
    final paths = await _pick(_files.pickLogs, '无法打开文件选择器');
    if (!isClosed && paths != null && paths.isNotEmpty) await addPaths(paths);
  }

  Future<void> pickFolder() async {
    final path = await _pick(_files.pickDirectory, '无法选择日志文件夹');
    if (!isClosed && path != null) await addPaths([path]);
  }

  Future<void> chooseOutput() async {
    final path = await _pick(_files.pickDirectory, '无法选择输出目录');
    if (!isClosed && path != null) await setOutputPath(path);
  }

  Future<void> setOutputPath(String? path) async {
    await ready;
    if (isClosed || path == '') return;
    if (path != null && !await Directory(path).exists()) {
      _error('所选目录不存在');
      return;
    }
    if (isClosed) return;
    _outputPath = path;
    update([progressId]);
    await _save(_settings.setOutputPath(path));
  }

  Future<void> setEditor(LogEditor value, {bool reselect = false}) async {
    await ready;
    if (isClosed) return;
    String? path;
    if (value == LogEditor.custom && (customPath == null || reselect)) {
      path = await _pickApplication();
      if (isClosed || path == null) return;
      _customPath.value = path;
    }
    _editor.value = value;
    await _save(_settings.setEditor(value, customPath: path));
  }

  Future<void> setAutoOpen(AutoOpen value) async {
    await ready;
    if (isClosed) return;
    _autoOpen.value = value;
    await _save(_settings.setAutoOpen(value));
  }

  Future<String?> _pickApplication() =>
      _pick(_editors.pickApplication, '无法选择应用，请检查系统权限');

  Future<void> openLog(File output, {LogEditor? withEditor}) async {
    await ready;
    if (isClosed) return;
    await _openLogs([output], withEditor ?? editor);
  }

  Future<void> openWithOther(File output) async {
    await ready;
    if (isClosed) return;
    final path = await _pickApplication();
    if (isClosed || path == null) return;
    await _openLogs([output], LogEditor.custom, customOverride: path);
  }

  Future<void> _openLogs(List<File> files, LogEditor target,
      {String? customOverride}) async {
    try {
      await _editors.open(files, target,
          customPath:
              target == LogEditor.custom ? customOverride ?? customPath : null);
    } on EditorException catch (e) {
      _error(e.message);
    } on Exception {
      _error('无法打开日志，请检查文件和应用权限');
    }
  }

  Future<void> openOutput([File? file]) async {
    try {
      await ready;
      if (isClosed) return;
      await _files.open(file ?? await _files.ensureOutput(_outputPath));
    } on MissingFileException {
      _error(file == null ? '找不到输出目录，请检查目录设置' : '找不到解码结果，请确认文件是否已移动或删除');
    } on Exception {
      _error('无法打开输出位置，请检查文件和目录权限');
    }
  }

  Future<String?> generateKey() async {
    try {
      return await _decoder.generateKey();
    } on DecoderException catch (e) {
      _error(e.message);
    } on Exception {
      _error('密钥生成失败');
    }
    return null;
  }

  Future<void> addPaths(Iterable<String> paths) async {
    final token = _token;
    await ready;
    if (isClosed || token.cancelled) return;
    final List<File> inputs;
    try {
      inputs = await _files.collect(paths);
    } on FileSystemException {
      _error('无法读取文件或文件夹');
      return;
    }
    if (isClosed || token.cancelled) return;
    if (inputs.isEmpty) {
      _error('请选择 .xlog 文件或包含日志的文件夹');
      return;
    }
    final createdAt = now();
    final batch =
        inputs.map((file) => XlogTask(file, createdAt: createdAt)).toList();
    _submissionId++;
    _append(batch);
    await _enqueue(batch);
  }

  Future<void> retryFailed() async {
    if (isClosed || _token.cancelled || _remaining != 0 || _failed == 0) return;
    final batch = _tasks.where((t) => t.status == TaskStatus.fail).toList();
    for (final task in batch) {
      task.retry();
    }
    _failed = 0;
    update(batch);
    await _enqueue(batch);
  }

  Future<void> _enqueue(List<XlogTask> batch) {
    final token = _token;
    final key = encrypted ? privateKey : null;
    final path = _outputPath;
    if (_remaining == 0) _total = 0;
    _total += batch.length;
    _remaining += batch.length;
    update([progressId]);
    // Serialize separate drops, preserving each batch's key and directory.
    final days = batch.map((task) => task.day).toSet();
    final queued = _saveHistory(days);
    final work = _tail.then((_) async {
      await queued;
      await _runBatch(batch, token, key, path);
      if (token.cancelled) return;
      await _saveHistory(days);
      if (!token.cancelled && !isClosed) await _openBatchResults(batch);
    });
    _tail = work.then<void>((_) {}, onError: (Object _) {});
    return work;
  }

  Future<void> _runBatch(List<XlogTask> batch, DecodeCancellation token,
      String? key, String? path) async {
    if (token.cancelled) return;
    final Directory directory;
    try {
      directory = await _files.ensureOutput(path);
    } on Exception {
      if (token.cancelled) return;
      for (final task in batch) {
        task.finish(null, error: '无法创建输出目录，请检查写入权限');
      }
      _remaining -= batch.length;
      _failed += batch.length;
      update([...batch, progressId]);
      _error('无法创建输出目录，请检查写入权限');
      return;
    }

    final reported = <String>{};
    final checkpoint = Stopwatch()..start();
    for (var i = 0; i < batch.length; i++) {
      if (token.cancelled) return;
      final task = batch[i];
      task.start();
      update([task]);
      try {
        final output =
            await _files.writeOutput(directory, task.input, (file) async {
          await _decoder.decode(task.input, file,
              privateKey: key, cancellation: token);
          token.check();
        });
        if (token.cancelled) {
          // Cancellation can arrive during the final filesystem rename.
          await output.delete();
          return;
        }
        task.finish(output);
      } on Exception catch (e) {
        if (token.cancelled) return;
        _failed++;
        final message = switch (e) {
          DecoderException() => e.message,
          MissingFileException() when e.path == task.input.path =>
            '找不到源文件，请确认文件是否已移动或删除',
          _ => '解码失败，请检查文件和输出目录',
        };
        task.finish(null, error: message);
        if (reported.add(message)) _error(message);
      }
      if (token.cancelled) return;
      _remaining--;
      update([task, progressId]);
      // Checkpoint long batches and completed days during multi-day retries.
      if (i + 1 < batch.length &&
          (checkpoint.elapsed.inSeconds >= 2 || batch[i + 1].day != task.day)) {
        await _saveHistory({task.day});
        checkpoint.reset();
      }
    }
  }

  Future<void> _openBatchResults(List<XlogTask> batch) async {
    // Only launch the successful outputs from this batch. Editor errors are
    // independent of decoding, including when retrying failed rows.
    if (autoOpen == AutoOpen.off ||
        (autoOpen == AutoOpen.single && batch.length != 1)) return;
    final outputs = batch.map((task) => task.output).whereType<File>().toList();
    if (outputs.isNotEmpty) await _openLogs(outputs, editor);
  }

  Future<String?>? _renaming;

  // The rename dialog stays open for validation and filesystem errors.
  Future<String?> renameTask(XlogTask task, String name) async {
    final output = task.output;
    if (isClosed ||
        _token.cancelled ||
        output == null ||
        _byDay[task.day]?.contains(task) != true) {
      return '该记录已失效';
    }
    if (_renaming != null) return '正在重命名，请稍后再试';
    try {
      _renaming = _renameOutput(task, output, name);
      return await _renaming;
    } finally {
      _renaming = null;
    }
  }

  Future<String?> _renameOutput(XlogTask task, File output, String name) async {
    try {
      final result = await _files.renameOutput(output, name);
      if (result.path == output.path) return null;
      task.finish(result, renamed: true);
      if (!isClosed) update([task]);
      await _saveHistory({task.day});
      return null;
    } on FormatException catch (e) {
      return e.message;
    } on PathExistsException {
      return '已存在同名文件，请换一个名称';
    } on MissingFileException {
      return '找不到解码结果，请确认文件是否已移动或删除';
    } on FileSystemException {
      return '重命名失败，请检查文件名、文件占用和目录权限';
    }
  }

  Future<void> deleteTask(XlogTask task) async {
    if (isClosed ||
        _renaming != null ||
        !task.canDelete ||
        !_tasks.remove(task)) return;
    final day = _byDay[task.day]!;
    day.remove(task);
    if (day.isEmpty) _byDay.remove(task.day);
    if (task.status == TaskStatus.fail) _failed--;
    if (_remaining == 0) _total = 0;
    update([progressId]);
    await _saveHistory({task.day});
  }

  // This action only forgets rows. Files on disk are never removed.
  Future<void> clearTasks({DateTime? day, bool failedOnly = false}) async {
    if (isClosed || _remaining != 0 || _renaming != null) return;
    if (day == null) {
      _tasks.clear();
      _byDay.clear();
      _failed = 0;
    } else {
      bool remove(XlogTask task) =>
          task.day == day && (!failedOnly || task.status == TaskStatus.fail);
      _tasks.removeWhere(remove);
      _byDay[day]?.removeWhere(remove);
      if (_byDay[day]?.isEmpty == true) _byDay.remove(day);
      _failed = _tasks.where((t) => t.status == TaskStatus.fail).length;
    }
    _total = 0;
    update([progressId]);
    await _saveHistory(day == null ? null : {day});
  }

  void cancelAll() {
    _token.cancel();
    _token = DecodeCancellation();
    final pending = _tasks
        .where((t) =>
            t.status == TaskStatus.processing || t.status == TaskStatus.queued)
        .toList();
    for (final task in pending) {
      task.cancel();
    }
    _remaining = 0;
    update([...pending, progressId]);
    if (pending.isNotEmpty) _saveHistory(pending.map((t) => t.day).toSet());
  }

  // Stop accepting new submissions and let pending disk writes settle.
  Future<void> shutdown() async {
    if (isClosed) return;
    cancelAll();
    _token.cancel();
    await _tail;
    await _renaming;
    await _writes;
    await _settings.pendingKeyWrites;
    _privateKey = '';
  }

  @override
  void onClose() {
    _token.cancel();
    _privateKey = '';
    super.onClose();
  }
}
