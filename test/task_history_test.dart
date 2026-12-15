import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mars_xlog_decoder_gui/app/models/xlog_task.dart';
import 'package:mars_xlog_decoder_gui/services/task_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
      'invalid local paths or timestamps cannot become actionable history rows',
      () async {
    final time = DateTime(2026, 1, 1, 16, 30);
    final task = XlogTask(File('ok.XLOG'), createdAt: time)
      ..finish(File('ok.log'));
    final history = TaskHistory();
    await history.save([task], {task.day});
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getKeys().single;
    final good = prefs.getStringList(key)!.single;
    final record = jsonDecode(good) as Map<String, dynamic>;
    await prefs.setStringList(key, [
      good,
      jsonEncode({...record, 'input': 'relative.xlog'}),
      jsonEncode({...record, 'input': File('note.txt').absolute.path}),
      jsonEncode({...record, 'output': File('other.app').absolute.path}),
      jsonEncode({...record, 'output': 'bad.log'}),
      jsonEncode({...record, 'createdAt': '2026-01-01T15:90:00.000'}),
    ]);
    final rows = await history.load();
    expect(rows, hasLength(1));
    expect(rows.single.fileName, 'ok.XLOG');
  });

  test('interrupted tasks restore as cancelled, malformed rows are isolated',
      () async {
    final now = DateTime(2026, 1, 1, 12, 30);
    final tasks = [
      XlogTask(File('a.xlog'), createdAt: now)..start(),
      XlogTask(File('b.xlog'), createdAt: now),
      XlogTask(File('c.xlog'), createdAt: now)
        ..finish(null, error: 'sensitive details'),
    ];
    final history = TaskHistory();
    await history.save(tasks, {tasks.first.day});
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getKeys().single;
    final rows = prefs.getStringList(key)!;
    expect(rows.join(), isNot(contains('sensitive details')));
    await prefs.setStringList(key, ['{', ...rows, '{}', 'null', '{"input":5}']);
    final restored = await TaskHistory().load();
    expect(restored.map((t) => t.status),
        [TaskStatus.cancelled, TaskStatus.cancelled, TaskStatus.fail]);
    expect(restored.first.createdAt, now);
  });
}
