import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:macos_ui/macos_ui.dart';

import '../../core/appearance.dart';

Future<bool> confirmClearHistory(
  BuildContext context, {
  required int count,
  DateTime? day,
  bool failedOnly = false,
  int hiddenCount = 0,
}) async {
  final String title;
  final String scope;
  if (day == null) {
    title = '清空全部记录？';
    final hidden = hiddenCount > 0 ? '，\n包括筛选时隐藏的 $hiddenCount 条记录' : '';
    scope = '将清空全部 $count 条解码记录$hidden。';
  } else {
    title = failedOnly ? '清除当天失败项？' : '清除当天记录？';
    final date = '${day.year}年${day.month}月${day.day}日';
    final kind = failedOnly ? '失败记录' : '解码记录';
    scope = '$date\n将清除 $count 条$kind。';
  }

  final result = await showMacosAlertDialog<bool>(
    context: context,
    useRootNavigator: false,
    builder: (context) {
      final danger = Palette.of(context).danger;
      void cancel() => Navigator.of(context).pop(false);
      void confirm() => Navigator.of(context).pop(true);
      return CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): cancel},
        child: MacosTheme(
          data: MacosTheme.of(context).copyWith(accentColor: AccentColor.red),
          child: MacosAlertDialog(
            appIcon: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                  shape: BoxShape.circle, color: danger.withOpacity(.10)),
              child: Icon(CupertinoIcons.trash, size: 29, color: danger),
            ),
            title: Text(title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            message: Text('$scope\n\n此操作无法撤销。\n不会删除源文件和解码结果。',
                style: const TextStyle(
                    fontWeight: FontWeight.normal, fontSize: 13)),
            secondaryButton: _button('取消', cancel, cancel: true),
            primaryButton: _button(day == null ? '清空全部' : '清除', confirm),
          ),
        ),
      );
    },
  );
  return result == true;
}

// macos_ui's PushButton handles pointer clicks only.
PushButton _button(String label, VoidCallback action, {bool cancel = false}) {
  return PushButton(
    controlSize: ControlSize.large,
    secondary: cancel,
    onPressed: action,
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): action,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): action,
        const SingleActivator(LogicalKeyboardKey.space): action,
      },
      child: Focus(
        autofocus: cancel,
        child: Builder(
            builder: (context) => Text(label,
                style: TextStyle(
                  decoration: Focus.of(context).hasPrimaryFocus
                      ? TextDecoration.underline
                      : TextDecoration.none,
                ))),
      ),
    ),
  );
}
