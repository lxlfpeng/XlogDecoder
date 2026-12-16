import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:macos_ui/macos_ui.dart';
import 'package:path/path.dart' as p;

import '../../core/appearance.dart';
import '../controllers/xlog_controller.dart';
import '../models/xlog_task.dart';

Future<void> showRenameTaskDialog(
    BuildContext context, XlogController controller, XlogTask task) {
  final name = p.basename(task.output!.path);
  return showMacosAlertDialog<void>(
    context: context,
    useRootNavigator: false,
    builder: (_) =>
        _RenameDialog(name, (value) => controller.renameTask(task, value)),
  );
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog(this.name, this.save);

  final String name;
  final Future<String?> Function(String) save;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _text = TextEditingController(text: widget.name)
    ..selection = TextSelection(
        baseOffset: 0,
        extentOffset: p.basenameWithoutExtension(widget.name).length);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _cancel() {
    if (!_saving) Navigator.of(context).pop();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final error = await widget.save(_text.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Palette.of(context);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _cancel},
      child: MacosAlertDialog(
        appIcon: Icon(CupertinoIcons.pencil, size: 44, color: colors.accent),
        title: const Text('重命名解码结果',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        message: Column(mainAxisSize: MainAxisSize.min, children: [
          MacosTextField(
            controller: _text,
            autofocus: true,
            enabled: !_saving,
            onSubmitted: (_) => _save(),
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          const SizedBox(height: 8),
          Text(_error ?? '自动保留 .log 后缀，源文件名不变。',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.normal,
                  color: _error == null ? colors.muted : colors.danger)),
        ]),
        secondaryButton: PushButton(
          controlSize: ControlSize.large,
          secondary: true,
          onPressed: _saving ? null : _cancel,
          child: const Text('取消'),
        ),
        primaryButton: PushButton(
          controlSize: ControlSize.large,
          onPressed: _saving ? null : _save,
          child: const Text('保存'),
        ),
      ),
    );
  }
}
