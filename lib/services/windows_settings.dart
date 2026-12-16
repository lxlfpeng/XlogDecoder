import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/app_info.dart';

// Windows stores app data under CompanyName/ProductName.
// Keep the prior installation usable and never restore a key the user cleared.
Future<void> importWindowsSettings(Directory current) async {
  if (p.basename(current.path) != appName || !await current.list().isEmpty) {
    return;
  }
  final oldCompany = p.join(current.parent.parent.path, 'com.example');
  const names = ['shared_preferences.json', 'flutter_secure_storage.dat'];
  // Never combine a newer preferences file with an older, possibly cleared key.
  Directory? previous;
  for (final product in [appName, 'mars_xlog_decoder_gui']) {
    final candidate = Directory(p.join(oldCompany, product));
    if (await File(p.join(candidate.path, '.settings-imported')).exists() ||
        await File(p.join(candidate.path, names.first)).exists() ||
        await File(p.join(candidate.path, names.last)).exists()) {
      previous = candidate;
      break;
    }
  }
  if (previous == null) return;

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
