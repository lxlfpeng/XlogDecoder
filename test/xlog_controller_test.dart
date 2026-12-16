import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xlog_decoder/app/controllers/xlog_controller.dart';
import 'package:xlog_decoder/app/models/xlog_task.dart';
import 'package:xlog_decoder/app/models/log_editor.dart';
import 'package:xlog_decoder/services/editor_service.dart';
import 'package:xlog_decoder/services/file_service.dart';
import 'package:xlog_decoder/services/settings_service.dart';
import 'package:xlog_decoder/services/task_history.dart';
import 'package:xlog_decoder/services/xlog_decoder_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  late Directory temp;
  late Directory downloads;
  late List<String> errors;
  late FileService files;
  late _Editors editors;
  late XlogController controller;
  late List<List<String>> calls;
  void Function()? beforeDecode;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('xlog-test-');
    downloads = Directory(p.join(temp.path, 'Downloads'));
    SharedPreferences.setMockInitialValues({});
    errors = [];
    calls = [];
    editors = _Editors();
    beforeDecode = null;
    files = FileService(downloads: () async => downloads);
    controller = XlogController(
      onError: errors.add,
      files: files,
      editors: editors,
      decoder: XlogDecoderService(run: (_, args) async {
        beforeDecode?.call();
        calls.add(args);
        final source = File(args[2]);
        final data = await source.readAsString();
        await File(args.last).writeAsString(data);
        return ProcessResult(0, data == 'bad' ? 1 : 0, '', '');
      }),
    );
  });
  tearDown(() async {
    controller.onDelete();
    await temp.delete(recursive: true);
  });

  test(
      'renaming moves only the result and persists the new display name and path',
      () async {
    final input =
        await File(p.join(temp.path, 'input.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    await controller.addPaths([input.path]);
    final task = controller.tasks.single;
    final original = task.output!;
    expect(
        await controller.renameTask(task, p.basename(original.path)), isNull);
    expect(task.fileName, 'input.xlog');
    expect(await controller.renameTask(task, ' 周一 10.30 '), isNull);
    expect(await original.exists(), isFalse);
    expect(task.output!.path, p.join(original.parent.path, '周一 10.30.log'));
    expect(await task.output!.readAsString(), 'ok');
    expect(await controller.renameTask(task, 'final.log'), isNull);
    expect(await input.readAsString(), 'ok');
    final restored = (await TaskHistory().load()).single;
    expect(restored.fileName, 'final.log');
    expect(restored.output!.path, p.join(original.parent.path, 'final.log'));
    expect(restored.input.path, input.path);
    expect(await restored.output!.readAsString(), 'ok');
    expect(restored.createdAt, task.createdAt);
  });

  test(
      'invalid names, collisions and missing results keep the saved path intact',
      () async {
    final input = await File(p.join(temp.path, 'a.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    await controller.addPaths([input.path]);
    final task = controller.tasks.single;
    final output = task.output!;
    final other = await File(p.join(output.parent.path, 'taken.log'))
        .writeAsString('keep');
    for (final name in [
      ' ',
      '.log',
      '..',
      '../escape',
      r'..\escape',
      'a:b',
      'NUL',
      'taken'
    ]) {
      expect(await controller.renameTask(task, name), isNotNull, reason: name);
    }
    expect(await other.readAsString(), 'keep');
    expect(await output.readAsString(), 'ok');
    await output.delete();
    expect(await controller.renameTask(task, 'new'), contains('找不到'));
    expect(task.output!.path, output.path);
    expect((await TaskHistory().load()).single.output!.path, output.path);
    expect(await output.parent.list().length, 1);
  });

  test(
      'delete only the selected attempt, keeping both logs and the failed count correct',
      () async {
    final input =
        await File(p.join(temp.path, 'same.xlog')).writeAsString('bad');
    await controller.setEncryption(false);
    await controller.addPaths([input.path]);
    await input.writeAsString('ok');
    await controller.addPaths([input.path]);
    final failed = controller.tasks.first;
    final success = controller.tasks.last;
    final output = success.output!;
    await controller.deleteTask(failed);
    await controller.deleteTask(failed);
    expect(controller.failed, 0);
    expect(controller.tasks.single, same(success));
    expect((await TaskHistory().load()).single.output!.path, output.path);
    await controller.deleteTask(success);
    expect(controller.tasks, isEmpty);
    expect(await TaskHistory().load(), isEmpty);
    expect(await input.readAsString(), 'ok');
    expect(await output.readAsString(), 'ok');
  });

  test('an active task cannot be deleted while the decoder owns it', () async {
    final input =
        await File(p.join(temp.path, 'active.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    beforeDecode = () {
      controller.deleteTask(controller.tasks.first);
      expect(controller.tasks, hasLength(1));
    };
    await controller.addPaths([input.path]);
    expect(controller.tasks.single.status, TaskStatus.success);
  });

  test('a failed decode never exposes partial content under a final name',
      () async {
    final input = await File(p.join(temp.path, 'log.xlog')).create();
    final directory = await files.ensureOutput(null);
    await expectLater(
        files.writeOutput(directory, input, (partial) async {
          await partial.writeAsString('private');
          expect(await File(p.join(directory.path, 'log.xlog.log')).exists(),
              isFalse);
          throw const FileSystemException('failed');
        }),
        throwsA(isA<FileSystemException>()));
    expect(await directory.list().isEmpty, isTrue);
  });

  test('directory import skips links outside the selected folder', () async {
    final input = await File(p.join(temp.path, 'external.xlog')).create();
    final directory = await Directory(p.join(temp.path, 'selected')).create();
    await Link(p.join(directory.path, 'linked.xlog')).create(input.path);
    expect(await files.collect([directory.path]), isEmpty);
    expect(await files.collect([input.path]), hasLength(1));
  }, skip: Platform.isWindows);

  test('window shutdown cancels running jobs and waits for output cleanup',
      () async {
    final input = await File(p.join(temp.path, 'log.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    final decoding = Completer<void>();
    beforeDecode = () => decoding.complete();
    final job = controller.addPaths([input.path]);
    await decoding.future;
    await controller.shutdown();
    await job;
    expect(await (await files.defaultOutput()).list().isEmpty, isTrue);
    expect((await TaskHistory().load()).single.status, TaskStatus.cancelled);
    await controller.addPaths([input.path]);
    expect(calls, hasLength(1));
  });

  test(
      'restart restores outputs and failed counts without reopening logs or saving content',
      () async {
    final a = await File(p.join(temp.path, 'a.xlog')).writeAsString('bad');
    final b = await File(p.join(temp.path, 'b.xlog'))
        .writeAsString('private payload');
    await controller.setPrivateKey('ab' * 32);
    await controller.setAutoOpen(AutoOpen.all);
    await controller.addPaths([a.path, b.path]);
    final output = controller.tasks.last.output!;
    final prefs = await SharedPreferences.getInstance();
    final values = prefs.getKeys().map(prefs.get).join();
    expect(values, isNot(contains('private payload')));
    expect(values, isNot(contains('ab' * 32)));
    controller.onDelete();
    editors.opened.clear();
    controller =
        XlogController(onError: errors.add, files: files, editors: editors);
    await controller.ready;
    expect(controller.tasks.map((t) => t.status),
        [TaskStatus.fail, TaskStatus.success]);
    expect(controller.failed, 1);
    expect(controller.remaining, 0);
    expect(controller.tasks.last.output!.path, output.path);
    expect(editors.opened, isEmpty);
    await controller.clearTasks();
    expect(await TaskHistory().load(), isEmpty);
    expect(controller.privateKey, 'ab' * 32);
    expect(await output.readAsString(), 'private payload');
    expect(await a.exists(), isTrue);
  });

  test('history is saved before handing the output to another application',
      () async {
    final input =
        await File(p.join(temp.path, 'test.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    await controller.setAutoOpen(AutoOpen.single);
    editors.beforeOpen = () async {
      final restored = await TaskHistory().load();
      expect(restored.single.status, TaskStatus.success);
      expect(
          restored.single.output!.path, controller.tasks.single.output!.path);
    };
    await controller.addPaths([input.path]);
    expect(editors.opened, hasLength(1));
  });

  test('collects only .xlog files, deduplicates and skips nested directories',
      () async {
    final input = await File(p.join(temp.path, 'ABC.XLOG')).create();
    await File(p.join(temp.path, 'test.txt')).create();
    await File(p.join(temp.path, 'sub', 'nested.xlog')).create(recursive: true);
    final result = await files.collect([temp.path, input.path, '']);
    expect(result.map((file) => file.path), [input.path]);
  });

  test('resolves a linked Downloads folder before choosing XlogOutput',
      () async {
    final actual = await Directory(p.join(temp.path, 'actual')).create();
    await Link(downloads.path).create(actual.path);
    expect((await files.defaultOutput()).path,
        p.join(await actual.resolveSymbolicLinks(), 'XlogOutput'));
  }, skip: Platform.isWindows);

  test(
      'restores settings and uses a configured output path even before loading completes',
      () async {
    final input =
        await File(p.join(temp.path, 'demo.xlog')).writeAsString('ok');
    final output = p.join(temp.path, 'custom', 'logs');
    final key = 'bd' * 32;
    await controller.ready;
    expect(controller.encrypted, isTrue);
    await controller.setPrivateKey(key);
    await controller.setEncryption(false);
    await SettingsService().setOutputPath(output);
    controller.onDelete();
    controller = XlogController(
      onError: errors.add,
      files: files,
      decoder: XlogDecoderService(run: (_, args) async {
        calls.add(args);
        await File(args.last).writeAsString('log');
        return ProcessResult(0, 0, '', '');
      }),
    );
    await controller.addPaths([input.path]);
    expect(controller.privateKey, key);
    expect(controller.encrypted, isFalse);
    expect(calls.single, isNot(contains('-p')));
    expect(controller.tasks.single.output!.parent.path, output);
    expect(errors, isEmpty);
  });

  test(
      'a failed file leaves no partial output and the rest of the batch completes',
      () async {
    final bad = await File(p.join(temp.path, 'bad.xlog')).writeAsString('bad');
    final ok = await File(p.join(temp.path, 'good.xlog')).writeAsString('good');
    await controller.setEncryption(false);
    final changes = <TaskStatus>[];
    beforeDecode = () {
      beforeDecode = null;
      final first = controller.tasks.first;
      changes.add(first.status);
      controller.addListenerId(first, () => changes.add(first.status));
    };
    await controller.addPaths([bad.path, ok.path]);
    expect(changes, [TaskStatus.processing, TaskStatus.fail]);
    expect(controller.tasks.first.status, TaskStatus.fail);
    expect(controller.tasks.last.status, TaskStatus.success);
    final directory = Directory(p.join(downloads.path, 'XlogOutput'));
    expect(await directory.list().length, 1);
    expect(await controller.tasks.last.output!.readAsString(), 'good');
    expect(await File('${ok.path}.log').exists(), isFalse);
    expect(errors, hasLength(1));
    controller.clearTasks();
    expect(controller.tasks, isEmpty);
    expect(controller.failed, 0);
    expect(await directory.list().length, 1);
  });

  test(
      'missing input is retryable without starting a decoder or leaving empty results',
      () async {
    final lost = File(p.join(temp.path, 'gone.xlog'));
    final valid =
        await File(p.join(temp.path, 'good.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    await controller.addPaths([lost.path, valid.path]);
    expect(controller.tasks.first.error, contains('找不到源文件'));
    expect(controller.tasks.last.status, TaskStatus.success);
    expect(await (await files.defaultOutput()).list().length, 1);
    expect(calls, hasLength(1));
    await lost.writeAsString('restored');
    await controller.retryFailed();
    expect(await controller.tasks.first.output!.readAsString(), 'restored');
    expect(controller.failed, 0);
  });

  test('locating a missing output gives the same feedback as opening it',
      () async {
    await controller.openOutput(File(p.join(temp.path, 'missing.log')));
    expect(errors.single, contains('找不到解码结果'));
  });

  test('same-name outputs do not clobber existing logs', () async {
    final input =
        await File(p.join(temp.path, 'a.xlog')).writeAsString('first');
    await controller.setPrivateKey('aa' * 32);
    await controller.addPaths([input.path]);
    await input.writeAsString('second');
    await controller.addPaths([input.path]);
    expect(await controller.tasks.first.output!.readAsString(), 'first');
    expect(await controller.tasks.last.output!.readAsString(), 'second');
    expect(p.basename(controller.tasks.last.output!.path), 'a.xlog_1.log');
    expect(errors, isEmpty);
  });

  test('output directory failures mark every task failed', () async {
    final file = await File(p.join(temp.path, 'file')).create();
    await SettingsService().setOutputPath(file.path);
    controller.onDelete();
    controller = XlogController(
        onError: errors.add,
        files: files,
        decoder: XlogDecoderService(run: (_, __) => fail('unexpected launch')));
    await controller.addPaths(['a.xlog', 'b.xlog']);
    expect(controller.tasks.map((task) => task.status),
        [TaskStatus.fail, TaskStatus.fail]);
    expect(calls, isEmpty);
    expect(errors, hasLength(1));
  });

  test(
      'repeated shortcuts share one active file picker and can open again after cancel',
      () async {
    final picker = _PendingPicker();
    final other = XlogController(files: picker, onError: errors.add);
    addTearDown(other.onDelete);
    await other.ready;
    final pending = [
      other.pickFiles(),
      other.pickFiles(),
      other.pickFolder(),
      other.chooseOutput()
    ];
    picker.gate.complete([]);
    await Future.wait(pending);
    expect(picker.calls, 1);
    await other.pickFolder();
    expect(picker.calls, 2);
    expect(errors, isEmpty);
  });

  test('overlapping file drops never start two decoders at once', () async {
    final gate = Completer<void>();
    final started = Completer<void>();
    var active = 0;
    var maximum = 0;
    final other = XlogController(
        onError: errors.add,
        files: files,
        decoder: XlogDecoderService(run: (_, args) async {
          active++;
          if (active > maximum) maximum = active;
          if (!started.isCompleted) started.complete();
          await gate.future;
          await File(args.last).writeAsString('ok');
          active--;
          return ProcessResult(0, 0, '', '');
        }));
    addTearDown(other.onDelete);
    await other.setEncryption(false);
    final one = await File(p.join(temp.path, 'one.xlog')).create();
    final two = await File(p.join(temp.path, 'two.xlog')).create();
    final first = other.addPaths([one.path]);
    await started.future;
    final second = other.addPaths([two.path]);
    while (other.tasks.length != 2) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(other.remaining, 2);
    gate.complete();
    await Future.wait([first, second]);
    expect(maximum, 1);
    expect(other.tasks.map((t) => t.status), everyElement(TaskStatus.success));
  });

  test('cancel removes partial output, skips pending work and allows new jobs',
      () async {
    final input =
        await File(p.join(temp.path, 'first.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    beforeDecode = () {
      beforeDecode = null;
      expect(controller.remaining, 2);
      controller.clearTasks();
      expect(controller.tasks, hasLength(2));
      controller.cancelAll();
    };
    await controller.addPaths([input.path, 'second.xlog']);
    expect(calls, hasLength(1));
    expect(controller.remaining, 0);
    expect(controller.tasks.map((t) => t.status),
        everyElement(TaskStatus.cancelled));
    expect(await (await files.defaultOutput()).list().length, 0);
    expect(errors, isEmpty);
    await controller.addPaths([input.path]);
    expect(controller.tasks.last.status, TaskStatus.success);
  });

  test('retry uses the new key and directory only for failed files', () async {
    final a = await File(p.join(temp.path, 'first.xlog')).writeAsString('bad');
    final b = await File(p.join(temp.path, 'second.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    await controller.addPaths([a.path, b.path]);
    final good = controller.tasks.last.output;
    final custom = await Directory(p.join(temp.path, '新 输出')).create();
    await controller.setOutputPath(custom.path);
    await controller.setPrivateKey('dd' * 32);
    await controller.setEncryption(true);
    await a.writeAsString('fixed');
    await controller.retryFailed();
    expect(controller.tasks, hasLength(2));
    expect(controller.tasks.last.output, same(good));
    expect(controller.tasks.first.output!.parent.path, custom.path);
    expect(await controller.tasks.first.output!.readAsString(), 'fixed');
    expect(calls, hasLength(3));
    expect(calls.last, contains('dd' * 32));
    expect(await SettingsService().outputPath(), custom.path);
    expect(controller.remaining, 0);
  });

  test(
      'opening is opt-in and the VS Code override leaves the preferred app unchanged',
      () async {
    final input =
        await File(p.join(temp.path, '含 空格.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    await controller.addPaths([input.path]);
    expect(editors.opened, isEmpty);
    await controller.setEditor(LogEditor.cursor);
    final output = controller.tasks.single.output!;
    await controller.openLog(output, withEditor: LogEditor.vsCode);
    await controller.openLog(output);
    expect(editors.opened,
        [(LogEditor.vsCode, output.path), (LogEditor.cursor, output.path)]);
    expect(controller.editor, LogEditor.cursor);
  });

  test('cancelling the one-time app picker leaves the preferred editor intact',
      () async {
    await controller.setEditor(LogEditor.cursor);
    await controller.openWithOther(File('output.log'));
    expect(editors.opened, isEmpty);
    expect(controller.editor, LogEditor.cursor);
  });

  test(
      'single mode ignores multi-file batches, including partially failed ones',
      () async {
    final a = await File(p.join(temp.path, 'a.xlog')).writeAsString('bad');
    final b = await File(p.join(temp.path, 'b.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    await controller.setEditor(LogEditor.vsCode);
    await controller.setAutoOpen(AutoOpen.single);
    await controller.addPaths([a.path, b.path]);
    expect(editors.opened, isEmpty);
    await a.writeAsString('ok');
    await controller.retryFailed();
    expect(editors.opened,
        [(LogEditor.vsCode, controller.tasks.first.output!.path)]);
  });

  test('batch mode opens successful outputs once and never reopens old tasks',
      () async {
    final a = await File(p.join(temp.path, 'a.xlog')).writeAsString('bad');
    final b = await File(p.join(temp.path, 'b.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    await controller.setAutoOpen(AutoOpen.all);
    await controller.addPaths([a.path, b.path]);
    await controller.addPaths([b.path]);
    expect(editors.opened.map((e) => p.basename(e.$2)),
        ['b.xlog.log', 'b.xlog_1.log']);
    expect(controller.failed, 1);
  });

  test('a failed editor launch does not undo a successful decode', () async {
    final input = await File(p.join(temp.path, 'a.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    await controller.setAutoOpen(AutoOpen.all);
    editors.unavailable = true;
    await controller.addPaths([input.path]);
    expect(errors, ['未找到应用']);
    expect(controller.tasks.single.status, TaskStatus.success);
    expect(await controller.tasks.single.output!.readAsString(), 'ok');
    expect(controller.failed, 0);
  });

  test(
      'custom program persists and cancelling a replacement keeps the same path',
      () async {
    editors.selection = '/Applications/My Editor.app';
    await controller.setEditor(LogEditor.custom);
    editors.selection = null;
    await controller.setEditor(LogEditor.custom, reselect: true);
    final saved = await SettingsService().openPreferences();
    expect(saved.editor, LogEditor.custom);
    expect(saved.path, '/Applications/My Editor.app');
    expect(controller.customPath, saved.path);
    expect(errors, isEmpty);
  });

  test('cancelling a batch suppresses auto-open even after one success',
      () async {
    final a = await File(p.join(temp.path, 'a.xlog')).writeAsString('ok');
    final b = await File(p.join(temp.path, 'b.xlog')).writeAsString('ok');
    await controller.setEncryption(false);
    await controller.setAutoOpen(AutoOpen.all);
    beforeDecode = () {
      if (calls.isNotEmpty) controller.cancelAll();
    };
    await controller.addPaths([a.path, b.path]);
    expect(controller.tasks.first.status, TaskStatus.success);
    expect(controller.tasks.last.status, TaskStatus.cancelled);
    expect(editors.opened, isEmpty);
  });

  test('finishing after disposal does not notify the UI', () async {
    final started = Completer<void>();
    final finish = Completer<void>();
    final other = XlogController(
        onError: errors.add,
        files: files,
        decoder: XlogDecoderService(run: (_, args) async {
          started.complete();
          await finish.future;
          throw ProcessException('decoder', args);
        }));
    await other.setEncryption(false);
    final one = await File(p.join(temp.path, 'one.xlog')).create();
    final job = other.addPaths([one.path, 'two.xlog']);
    await started.future;
    other.onDelete();
    finish.complete();
    await job;
    expect(errors, isEmpty);
  });
}

class _Editors extends EditorService {
  final opened = <(LogEditor, String)>[];
  Future<void> Function()? beforeOpen;
  bool unavailable = false;
  String? selection;
  @override
  Future<String?> pickApplication() async => selection;

  @override
  Future<void> open(List<File> files, LogEditor editor,
      {String? customPath}) async {
    await beforeOpen?.call();
    if (unavailable) throw const EditorException('未找到应用');
    opened.addAll(files.map((file) => (editor, file.path)));
  }
}

class _PendingPicker extends FileService {
  final gate = Completer<List<String>>();
  int calls = 0;

  @override
  Future<List<String>> pickLogs() {
    calls++;
    return gate.future;
  }

  @override
  Future<String?> pickDirectory() async {
    calls++;
    return null;
  }
}
