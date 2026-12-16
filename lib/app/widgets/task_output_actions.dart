import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:macos_ui/macos_ui.dart';

import '../../core/appearance.dart';
import '../controllers/xlog_controller.dart';
import '../models/log_editor.dart';
import '../models/xlog_task.dart';
import 'clear_history_dialog.dart';
import 'feedback.dart';
import 'rename_task_dialog.dart';

class TaskOutputActions extends GetView<XlogController> {
  const TaskOutputActions({super.key, required this.task, required this.child});

  static const width = 260.0;
  static const padding = EdgeInsets.symmetric(horizontal: 4, vertical: 12);
  final XlogTask task;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final menuStyle = MenuStyle(
      backgroundColor: MaterialStatePropertyAll(p.field),
      padding: const MaterialStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 5, vertical: 9)),
      shape: MaterialStatePropertyAll(RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: p.border),
      )),
    );
    final itemStyle = TextButton.styleFrom(
      minimumSize: const Size(164, 34),
      foregroundColor: p.text,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    Widget menu({required Widget child, List<Widget> items = const []}) {
      return MenuAnchor(
        anchorTapClosesMenu: true,
        style: menuStyle,
        menuChildren: [
          ...items,
          if (items.isNotEmpty) Divider(height: 9, color: p.border),
          MenuItemButton(
            style: itemStyle,
            onPressed: () async {
              if (!context.mounted) return;
              final actions = controller;
              if (await confirmDeleteTask(context, task.fileName)) {
                await actions.deleteTask(task);
              }
            },
            child: Text('删除该条记录', style: TextStyle(color: p.danger)),
          ),
        ],
        // Listen before the row's buttons compete for secondary taps.
        builder: (_, menu, child) => Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            if (event.buttons == kSecondaryMouseButton) {
              menu.open(position: event.localPosition);
            }
          },
          child: child,
        ),
        child: child,
      );
    }

    final output = task.output;
    if (output == null) {
      final row = Padding(
        padding: padding,
        child: Row(children: [
          Expanded(child: child),
          const SizedBox(width: width),
        ]),
      );
      return task.canDelete ? menu(child: row) : row;
    }

    void open() => controller.openLog(output);
    void reveal() => controller.openOutput(output);
    return Obx(() {
      final preferred = controller.editor;
      final path = controller.customPath;
      final label = preferred.openLabel(path);
      return menu(
        items: [
          MenuItemButton(
              style: itemStyle, onPressed: open, child: _menuText(label)),
          SubmenuButton(
            style: itemStyle,
            menuStyle: menuStyle,
            menuChildren: [
              for (final editor in LogEditor.values)
                if (editor != LogEditor.custom || path != null)
                  MenuItemButton(
                    style: itemStyle,
                    leadingIcon: SizedBox(
                        width: 16,
                        child: editor == preferred
                            ? Icon(CupertinoIcons.check_mark,
                                size: 14, color: p.accent)
                            : null),
                    onPressed: () =>
                        controller.openLog(output, withEditor: editor),
                    child: _menuText(editor.displayName(path)),
                  ),
              MenuItemButton(
                  style: itemStyle,
                  leadingIcon: const SizedBox(width: 16),
                  onPressed: () => controller.openWithOther(output),
                  child: const Text('其他应用…')),
            ],
            child: const Text('打开方式'),
          ),
          MenuItemButton(
              style: itemStyle, onPressed: reveal, child: const Text('定位文件')),
          MenuItemButton(
              style: itemStyle,
              onPressed: () => copyText(output.path),
              child: const Text('复制文件路径')),
          MenuItemButton(
            style: itemStyle,
            onPressed: () {
              if (context.mounted) {
                showRenameTaskDialog(context, controller, task);
              }
            },
            child: const Text('重命名'),
          ),
        ],
        child: Padding(
          padding: padding,
          child: Row(children: [
            Expanded(
                child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onDoubleTap: open,
              child: child,
            )),
            SizedBox(
                width: width,
                child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Flexible(
                      child: MacosTooltip(
                          message: label,
                          child: ActionButton(label,
                              color: p.accent,
                              icon: CupertinoIcons.arrow_up_right_square,
                              onPressed: open))),
                  MacosTooltip(
                      message: output.path,
                      child: ActionButton('定位文件',
                          color: p.accent,
                          icon: CupertinoIcons.folder,
                          onPressed: reveal)),
                ])),
          ]),
        ),
      );
    });
  }

  Widget _menuText(String label) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 160),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
}
