import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:macos_ui/macos_ui.dart';
import 'package:oktoast/oktoast.dart';

import '../../core/app_images.dart';

void showMessage(String message) =>
    showToast(message, textPadding: const EdgeInsets.all(15));

void showInfo(BuildContext context, String title, String message,
    {String confirm = '知道了', VoidCallback? onConfirm}) {
  showMacosAlertDialog(
    barrierDismissible: true,
    useRootNavigator: false,
    context: context,
    builder: (context) => MacosAlertDialog(
      appIcon: Image.asset(AppImages.icon, width: 64, height: 64),
      title: Text(title,
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
      message: Text(message),
      horizontalActions: false,
      primaryButton: PushButton(
        controlSize: ControlSize.large,
        onPressed: () {
          Navigator.of(context).pop();
          onConfirm?.call();
        },
        child: Text(confirm),
      ),
      secondaryButton: onConfirm == null
          ? null
          : PushButton(
              controlSize: ControlSize.large,
              onPressed: Navigator.of(context).pop,
              child: const Text('取消'),
            ),
    ),
  );
}

Future<void> copyText(String text) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    showMessage('已复制到剪贴板');
  } on PlatformException {
    showMessage('无法写入剪贴板');
  }
}

Future<void> openProjectLink(String url) async {
  try {
    if (Platform.isMacOS) {
      final result = await Process.run('/usr/bin/open', [url]);
      if (result.exitCode == 0) return;
    } else if (Platform.isWindows) {
      await Process.start('explorer.exe', [url],
          mode: ProcessStartMode.detached);
      return;
    }
  } on ProcessException {
    // An unavailable browser shouldn't make the project link inaccessible.
  }
  await copyText(url);
}
