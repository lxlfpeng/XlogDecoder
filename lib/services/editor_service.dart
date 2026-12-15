import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

import '../app/models/log_editor.dart';

class EditorException implements Exception {
  const EditorException(this.message);
  final String message;
}

typedef EditorLauncher = Future<void> Function(
    String program, List<String> arguments);

class EditorService {
  EditorService({EditorLauncher? launch}) : _launch = launch ?? _start;
  final EditorLauncher _launch;

  Future<String?> pickApplication() async {
    if (Platform.isMacOS) {
      // Application bundles are directories. A regular file picker may try
      // to read their file sizes and discard them.
      final result = await Process.run('/usr/bin/osascript', [
        '-e',
        '''try
          set chosenApp to choose file of type {"com.apple.application-bundle"} default location (path to applications folder) with prompt "选择打开日志的应用"
          return POSIX path of chosenApp
        on error number -128
          return ""
        end try''',
      ]);
      if (result.exitCode != 0) throw const EditorException('无法打开应用选择器');
      final path = result.stdout.toString().trim();
      return path.isEmpty ? null : p.normalize(path);
    }
    final choice = await FilePicker.platform.pickFiles(
      dialogTitle: '选择打开日志的程序',
      type: FileType.custom,
      allowedExtensions: ['exe'],
    );
    return choice?.files.single.path;
  }

  static Future<void> _start(String program, List<String> arguments) async {
    if (Platform.isMacOS) {
      final result = await Process.run(program, arguments);
      if (result.exitCode != 0) throw ProcessException(program, arguments);
    } else {
      // Do not wait for a Windows editor window to close.
      await Process.start(program, arguments, mode: ProcessStartMode.detached);
    }
  }

  Future<void> open(List<File> files, LogEditor editor,
      {String? customPath}) async {
    if (files.isEmpty) return;
    final paths = <String>[];
    for (final file in files) {
      if (await file.exists()) paths.add(file.absolute.path);
    }
    if (paths.isEmpty) throw const EditorException('找不到解码结果，请确认文件是否已移动或删除');
    if (editor == LogEditor.custom) {
      if (customPath == null ||
          !p.isAbsolute(customPath) ||
          (Platform.isMacOS
              ? p.extension(customPath).toLowerCase() != '.app' ||
                  !await Directory(customPath).exists()
              : p.extension(customPath).toLowerCase() != '.exe' ||
                  !await File(customPath).exists())) {
        throw const EditorException('找不到自定义程序，请在设置中重新选择');
      }
    }
    final name = editor.displayName(customPath);
    try {
      if (Platform.isMacOS) {
        final flags = switch (editor) {
          LogEditor.system => <String>[],
          LogEditor.vsCode => ['-b', 'com.microsoft.VSCode'],
          LogEditor.cursor => ['-a', 'Cursor'],
          LogEditor.sublime => ['-a', 'Sublime Text'],
          LogEditor.custom => ['-a', customPath!],
        };
        for (final group in _groups(paths)) {
          await _launch('/usr/bin/open', [...flags, ...group]);
        }
      } else if (Platform.isWindows) {
        if (editor == LogEditor.system) {
          for (final path in paths) {
            await _launch('explorer.exe', [path]);
          }
        } else {
          final program = editor == LogEditor.custom
              ? customPath!
              : await _windowsEditor(editor);
          for (final group in _groups(paths)) {
            await _launch(program, group);
          }
        }
      } else {
        throw const EditorException('此平台暂不支持打开日志');
      }
    } on ProcessException {
      throw EditorException('无法使用 $name 打开日志，请检查应用是否已安装，或在设置中更换程序');
    }
    if (paths.length != files.length) {
      throw const EditorException('部分日志已移动或删除，已打开其余文件');
    }
  }

  // Keep large batches below the OS command-line length limit.
  Iterable<List<String>> _groups(List<String> paths) sync* {
    var group = <String>[];
    var length = 0;
    for (final path in paths) {
      if (group.isNotEmpty && length + path.length + 3 > 24000) {
        yield group;
        group = [];
        length = 0;
      }
      group.add(path);
      length += path.length + 3;
    }
    if (group.isNotEmpty) yield group;
  }

  Future<String> _windowsEditor(LogEditor editor) async {
    final (directory, executable) = switch (editor) {
      LogEditor.vsCode => ('Microsoft VS Code', 'Code.exe'),
      LogEditor.cursor => ('cursor', 'Cursor.exe'),
      LogEditor.sublime => ('Sublime Text', 'sublime_text.exe'),
      _ => throw ArgumentError.value(editor),
    };
    final env = Platform.environment;
    final roots = [
      if (env['LOCALAPPDATA'] != null) p.join(env['LOCALAPPDATA']!, 'Programs'),
      env['ProgramFiles'],
      env['ProgramFiles(x86)'],
    ];
    for (final root in roots.whereType<String>()) {
      final path = p.join(root, directory, executable);
      if (await File(path).exists()) return path;
    }
    throw EditorException('未找到${editor.label}，请在设置中选择它的 .exe 文件');
  }
}
