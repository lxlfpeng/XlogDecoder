import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class MissingFileException extends FileSystemException {
  const MissingFileException(String path) : super('File not found', path);
}

class FileService {
  FileService({this.downloads = getDownloadsDirectory});

  final Future<Directory?> Function() downloads;

  Future<List<String>> pickLogs() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: true);
    return result?.paths.whereType<String>().toList() ?? [];
  }

  Future<String?> pickDirectory() => FilePicker.platform.getDirectoryPath();

  Future<Directory> defaultOutput() async {
    final directory = await downloads();
    if (directory == null) {
      throw const FileSystemException('Downloads directory unavailable');
    }
    final base = await directory.exists()
        ? await directory.resolveSymbolicLinks()
        : directory.path;
    return Directory(p.join(base, 'XlogOutput'));
  }

  Future<Directory> ensureOutput(String? path) async {
    final directory =
        path == null || path.isEmpty ? await defaultOutput() : Directory(path);
    return directory.create(recursive: true);
  }

  Future<List<File>> collect(Iterable<String> paths) async {
    final files = <String, File>{};
    void add(File file) {
      if (p.extension(file.path).toLowerCase() == '.xlog') {
        files[p.normalize(file.absolute.path)] = file;
      }
    }

    for (final path in paths) {
      if (path.isEmpty) continue;
      if (await FileSystemEntity.isDirectory(path)) {
        // Only scan the selected directory, not its subdirectories.
        await for (final entry in Directory(path).list(followLinks: false)) {
          if (entry is File) add(entry);
        }
      } else {
        add(File(path));
      }
    }
    return files.values.toList();
  }

  Future<File> writeOutput(Directory directory, File input,
      Future<void> Function(File output) write) async {
    if (!await input.exists()) {
      throw MissingFileException(input.path);
    }
    // Keep incomplete plaintext out of the final path. Staging beside the
    // destination also lets a large result be renamed without a second copy.
    final staging = await directory.createTemp('.xlogdecoder-');
    final partial = File(p.join(staging.path, 'result.partial'));
    try {
      await write(partial);
      final output = await _reserveOutput(directory, input);
      return await _moveToReserved(partial, output);
    } finally {
      if (await partial.exists()) await partial.delete();
      await staging.delete();
    }
  }

  Future<File> renameOutput(File source, String value) async {
    final name = value.trim();
    final stem = name.toLowerCase().endsWith('.log')
        ? name.substring(0, name.length - 4)
        : name;
    if (stem.trim().isEmpty) throw const FormatException('请输入文件名');
    if (stem == '.' ||
        stem == '..' ||
        RegExp(r'[<>:"/\\|?*\x00-\x1f]').hasMatch(stem) ||
        RegExp(r'^(con|prn|aux|nul|com[1-9]|lpt[1-9]) *(\.|$)',
                caseSensitive: false)
            .hasMatch(stem)) {
      throw const FormatException('文件名无效，请换一个名称');
    }
    if (p.extension(source.path).toLowerCase() != '.log' ||
        await FileSystemEntity.type(source.path, followLinks: false) !=
            FileSystemEntityType.file) {
      throw MissingFileException(source.path);
    }
    final filename = '$stem.log';
    if (filename == p.basename(source.path)) return source;
    final target = File(p.join(source.parent.path, filename));
    // File.rename would otherwise replace an existing log.
    await target.create(exclusive: true);
    return _moveToReserved(source, target);
  }

  Future<File> _moveToReserved(File source, File target) async {
    try {
      return await source.rename(target.path);
    } catch (_) {
      await target.delete();
      rethrow;
    }
  }

  // Bound the hints for repeated names. Exclusive creation still arbitrates
  // collisions with other processes, even if an earlier hint is stale.
  final _nextSuffix = <String, int>{};
  Future<File> _reserveOutput(Directory directory, File input) async {
    final name = p.basename(input.path);
    final base = p.join(directory.path, name);
    final hint = _nextSuffix.remove(base) ?? 1;
    for (var i = 0;; i = i == 0 ? hint : i + 1) {
      final suffix = i == 0 ? '' : '_$i';
      final file = File(p.join(directory.path, '$name$suffix.log'));
      try {
        await file.create(exclusive: true);
        if (_nextSuffix.length >= 128) {
          _nextSuffix.remove(_nextSuffix.keys.first);
        }
        _nextSuffix[base] = i + 1;
        return file;
      } on PathExistsException {
        continue;
      }
    }
  }

  Future<void> open(FileSystemEntity item) async {
    if (!await item.exists()) {
      throw MissingFileException(item.path);
    }
    if (Platform.isMacOS) {
      final result = await Process.run('/usr/bin/open', [
        if (item is File) '-R',
        item.path,
      ]);
      if (result.exitCode != 0) throw ProcessException('open', [item.path]);
    } else if (Platform.isWindows) {
      await Process.start(
          'explorer.exe',
          [
            if (item is File) '/select,',
            item.path,
          ],
          mode: ProcessStartMode.detached);
    }
  }
}
