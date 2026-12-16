import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../app/models/xlog_task.dart';

/// Each local calendar day is independent, so new drops don't rewrite old days.
class TaskHistory {
  static const _prefix = 'taskHistory.v1.';
  final _prefs = SharedPreferences.getInstance();

  String _key(DateTime day) =>
      '$_prefix${day.toIso8601String().split('T').first}';

  Future<List<XlogTask>> load() async {
    final prefs = await _prefs;
    final tasks = <XlogTask>[];
    for (final key in prefs.getKeys().where((k) => k.startsWith(_prefix))) {
      final rows = prefs.get(key);
      if (rows is! List) continue;
      for (final row in rows.whereType<String>()) {
        try {
          final task = _restore(jsonDecode(row));
          if (task != null && _key(task.day) == key) tasks.add(task);
        } on FormatException {
          // One damaged entry shouldn't hide the rest of the day.
        }
      }
    }
    return tasks;
  }

  bool _validPath(String path, String extension) =>
      !path.contains('\x00') &&
      p.isAbsolute(path) &&
      p.extension(path).toLowerCase() == extension;

  XlogTask? _restore(Object? data) {
    if (data
        case {
          'input': String input,
          'createdAt': String date,
          'status': String status
        }) {
      final time = DateTime.tryParse(date);
      // tryParse normalizes out-of-range minutes and calendar dates.
      if (time == null ||
          time.isUtc ||
          time.toIso8601String() != date ||
          !_validPath(input, '.xlog')) return null;
      final task = XlogTask(File(input), createdAt: time);
      switch (status) {
        case 'success':
          final output = data['output'];
          if (output is! String || !_validPath(output, '.log')) return null;
          task.finish(File(output), renamed: data['renamed'] == true);
        case 'fail':
          task.finish(null);
        case 'cancelled':
        case 'queued':
        case 'processing':
          task.cancel();
        default:
          return null;
      }
      return task;
    }
    return null;
  }

  Future<bool> save(Iterable<XlogTask> tasks, Set<DateTime> days) async {
    final prefs = await _prefs;
    final rows = {for (final day in days) day: <String>[]};
    for (final task in tasks) {
      rows[task.day]?.add(jsonEncode({
        'input': task.input.absolute.path,
        'createdAt': task.createdAt.toIso8601String(),
        'status': task.status.name,
        if (task.renamed) 'renamed': true,
        if (task.output != null) 'output': task.output!.absolute.path,
      }));
    }
    var ok = true;
    for (final entry in rows.entries) {
      final key = _key(entry.key);
      final saved = entry.value.isEmpty
          ? await prefs.remove(key)
          : await prefs.setStringList(key, entry.value);
      if (!saved) ok = false;
    }
    return ok;
  }

  Future<bool> clear() async {
    final prefs = await _prefs;
    var ok = true;
    for (final key in prefs.getKeys().where((k) => k.startsWith(_prefix))) {
      if (!await prefs.remove(key)) ok = false;
    }
    return ok;
  }
}
