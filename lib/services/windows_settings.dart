import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/app_info.dart';

// On Windows, path_provider uses the executable's ProductName for this folder.
// Keep the prior installation usable and never restore a key the user cleared.
Future<void> importWindowsSettings(Directory current) async {
  if (p.basename(current.path) != appName || !await current.list().isEmpty) {
    return;
  }
  final previous =
      Directory(p.join(current.parent.path, 'mars_xlog_decoder_gui'));
  if (!await previous.exists()) return;

  const names = ['shared_preferences.json', 'flutter_secure_storage.dat'];
  final created = <File>[];
  try {
    for (final name in names) {
      final source = File(p.join(previous.path, name));
      if (await FileSystemEntity.type(source.path, followLinks: false) !=
          FileSystemEntityType.file) continue;
      final target =
          await File(p.join(current.path, name)).create(exclusive: true);
      created.add(target);
      await source.openRead().pipe(target.openWrite());
    }
    if (created.isNotEmpty) {
      await File(p.join(current.path, '.settings-imported'))
          .create(exclusive: true);
    }
  } on FileSystemException {
    for (final file in created) {
      if (await file.exists()) await file.delete();
    }
    rethrow;
  }
}
