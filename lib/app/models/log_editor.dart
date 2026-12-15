import 'package:path/path.dart' as p;

enum LogEditor {
  system('系统默认'),
  vsCode('VS Code'),
  cursor('Cursor'),
  sublime('Sublime Text'),
  custom('自定义');

  const LogEditor(this.label);
  final String label;

  String displayName(String? customPath) => this == custom && customPath != null
      ? p.basenameWithoutExtension(customPath)
      : label;

  String openLabel(String? customPath) =>
      this == system ? '打开文件' : '用 ${displayName(customPath)} 打开';
}

enum AutoOpen {
  off('关闭'),
  single('仅单个文件'),
  all('包括批量');

  const AutoOpen(this.label);
  final String label;
}
