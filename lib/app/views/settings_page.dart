import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:macos_ui/macos_ui.dart' show MacosSwitch;

import '../../core/app_info.dart';
import '../../core/appearance.dart';
import '../../core/app_images.dart';
import '../controllers/update_controller.dart';
import '../controllers/xlog_controller.dart';
import '../widgets/feedback.dart';
import '../widgets/decoder_settings.dart';
import '../widgets/editor_settings.dart';
import '../widgets/task_footer.dart';
import '../widgets/update_controls.dart';

class SettingsPage extends GetView<XlogController> {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final updates = Get.find<UpdateController>();
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 28),
      child: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Section('外观',
              child: Obx(() => Row(children: [
                    for (final mode in ThemeMode.values)
                      Expanded(
                          child: _AppearanceOption(mode,
                              selected: controller.themeMode == mode,
                              onSelect: () => controller.setThemeMode(mode))),
                  ]))),
          const _Section('日志解码',
              note: '仅在日志已加密时勾选。完整私钥会自动保存到安全存储，清空输入框即可删除。',
              child: DecoderSettings()),
          const _Section('输出目录',
              note: '更改对新加入和重试的任务生效。同名文件会自动编号。',
              child: OutputControls(settings: true)),
          const _Section('打开解码结果',
              note: '双击成功任务使用首选程序，右键“打开方式”可临时换用其他应用。“包括批量”会在每批结束后打开该批所有成功文件。',
              child: EditorSettings()),
          _Section('软件更新',
              note: '每天自动检查一次 GitHub 正式版。关闭自动检查后，仍可手动检查更新。',
              child: Column(children: [
                const Row(children: [
                  Text('当前版本'),
                  SizedBox(width: 16),
                  Expanded(child: InstalledVersion()),
                  CheckForUpdatesButton(),
                ]),
                Divider(height: 28, color: p.border),
                Row(children: [
                  const Expanded(child: Text('自动检查更新')),
                  Obx(() => MacosSwitch(
                      value: updates.enabled.value,
                      semanticLabel: '自动检查更新',
                      onChanged: (value) async {
                        if (!await updates.setAutomatic(value)) {
                          showMessage('更新设置未能保存，仅本次运行有效');
                        }
                      })),
                ]),
              ])),
          const SizedBox(height: 8),
          Row(children: [
            Image.asset(AppImages.icon, width: 28, height: 28),
            const SizedBox(width: 10),
            Text(appName, style: TextStyle(color: p.muted, fontSize: 12)),
          ]),
        ]),
      )),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, {required this.child, this.note});
  final String title;
  final Widget child;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: p.panel,
              border: Border.all(color: p.border),
              borderRadius: BorderRadius.circular(12)),
          child: child,
        ),
        if (note != null)
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child:
                  Text(note!, style: TextStyle(color: p.subtle, fontSize: 13))),
      ]),
    );
  }
}

class _AppearanceOption extends StatelessWidget {
  const _AppearanceOption(this.mode,
      {required this.selected, required this.onSelect});
  final ThemeMode mode;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final (label, icon) = switch (mode) {
      ThemeMode.system => ('跟随系统', CupertinoIcons.desktopcomputer),
      ThemeMode.light => ('浅色', CupertinoIcons.sun_max),
      ThemeMode.dark => ('深色', CupertinoIcons.moon_stars),
    };
    return Semantics(
        selected: selected,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: TextButton.icon(
            label: Text(label),
            icon: Icon(icon, size: 20),
            onPressed: onSelect,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 52),
              backgroundColor: selected ? p.tint : p.field,
              foregroundColor: selected ? p.accent : p.text,
              side: BorderSide(color: selected ? p.accent : p.border),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ));
  }
}
