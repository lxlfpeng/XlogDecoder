import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/app_images.dart';
import '../../core/app_info.dart';
import '../../core/appearance.dart';
import '../../services/update_service.dart';
import '../controllers/update_controller.dart';
import 'feedback.dart';

enum _Action { download, skip }

Future<void> checkForUpdates(BuildContext context,
    {bool automatic = false}) async {
  final controller = Get.find<UpdateController>();
  if (controller.checking.value) return;
  try {
    final release = await controller.check(automatic: automatic);
    if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
      if (release != null) {
        await _showRelease(context, release, controller);
      } else if (!automatic) {
        showInfo(context, '已是最新版本', '当前已安装最新正式版。');
      }
    }
  } on UpdateException catch (error) {
    if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
      showInfo(context, '未能检查更新', error.message,
          confirm: '查看发布页',
          onConfirm: () => openProjectLink('$repositoryUrl/releases'));
    }
  }
}

Future<void> _showRelease(BuildContext context, ReleaseUpdate release,
    UpdateController controller) async {
  final action = await showGeneralDialog<_Action>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '稍后提醒',
    barrierColor: Colors.black38,
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (context, _, __) => _UpdateDialog(release),
  );
  if (action == _Action.download) {
    await openProjectLink(release.download ?? release.page);
  } else if (action == _Action.skip && !controller.isClosed) {
    if (!await controller.skip(release.version)) {
      showMessage('跳过设置未能保存，仅本次运行有效');
    }
  }
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog(this.release);
  final ReleaseUpdate release;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final download = release.download;
    final description = download == null
        ? '请在 GitHub 发布页选择合适的安装包。'
        : download.endsWith('.dmg')
            ? 'macOS 通用版 · DMG'
            : 'Windows x64 · EXE';
    void close() => Navigator.of(context).pop();
    final notes = release.notes
        .replaceAll(RegExp(r'^#{1,6} +', multiLine: true), '')
        .replaceAll(RegExp(r'^[-*] +', multiLine: true), '•  ')
        .replaceAll('**', '')
        .trim();
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
      child: Focus(
          autofocus: true,
          child: Center(
              child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 490, maxHeight: 470),
              child: Material(
                elevation: 14,
                color: p.canvas,
                borderRadius: BorderRadius.circular(16),
                textStyle: TextStyle(color: p.text, fontSize: 14),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Image.asset(AppImages.icon, width: 50, height: 50),
                          const SizedBox(width: 14),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text('发现新版本 ${release.version}',
                                    style: const TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 4),
                                Text(description,
                                    style: TextStyle(
                                        color: p.subtle, fontSize: 13)),
                              ])),
                        ]),
                        const SizedBox(height: 20),
                        const Text('更新内容',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 9),
                        Flexible(
                            child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                              border: Border.all(color: p.border),
                              borderRadius: BorderRadius.circular(10),
                              color: p.panel),
                          child: SingleChildScrollView(
                              padding: const EdgeInsets.all(14),
                              child: Text(notes.isEmpty ? '此版本暂无更新说明。' : notes,
                                  style: TextStyle(
                                      color: p.text,
                                      height: 1.6,
                                      fontSize: 13))),
                        )),
                        const SizedBox(height: 20),
                        Row(children: [
                          ActionButton('跳过此版本',
                              onPressed: () =>
                                  Navigator.of(context).pop(_Action.skip)),
                          const Spacer(),
                          ActionButton('稍后', outlined: true, onPressed: close),
                          const SizedBox(width: 10),
                          ActionButton(download == null ? '查看发布页' : '立即下载',
                              filled: true,
                              icon: CupertinoIcons.arrow_down_circle,
                              onPressed: () =>
                                  Navigator.of(context).pop(_Action.download)),
                        ]),
                      ]),
                ),
              ),
            ),
          ))),
    );
  }
}
