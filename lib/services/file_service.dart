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
        await for (final entry in Directory(path).list()) {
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
    final output = await _reserveOutput(directory, input);
    try {
      await write(output);
      return output;
    } catch (_) {
      if (await output.exists()) await output.delete();
      rethrow;
    }
  }

  // Reserve a fresh name even when two batches contain the same basename.
  Future<File> _reserveOutput(Directory directory, File input) async {
    final name = p.basename(input.path);
    for (var i = 0;; i++) {
      final suffix = i == 0 ? '' : '_$i';
      final file = File(p.join(directory.path, '$name$suffix.log'));
      try {
        return await file.create(exclusive: true);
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
      final result = await Process.run('open', [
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
