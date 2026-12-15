import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:macos_ui/macos_ui.dart';

import '../../core/appearance.dart';
import '../controllers/xlog_controller.dart';
import '../models/log_editor.dart';

class EditorSettings extends GetView<XlogController> {
  const EditorSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Obx(() => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Choices<LogEditor>(
              title: '打开程序',
              options: LogEditor.values,
              selected: controller.editor,
              label: (value) => value.label,
              onChanged: controller.setEditor,
            ),
            if (controller.editor == LogEditor.custom) ...[
              const SizedBox(height: 8),
              Row(children: [
                const SizedBox(width: 80),
                Expanded(
                    child: MacosTooltip(
                  message: controller.customPath ?? '请选择程序',
                  child: Text(controller.customPath ?? '请选择程序',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: p.subtle)),
                )),
                ActionButton('重新选择',
                    color: p.accent,
                    onPressed: () =>
                        controller.setEditor(LogEditor.custom, reselect: true)),
              ]),
            ],
            Divider(height: 28, color: p.border),
            _Choices<AutoOpen>(
              title: '自动打开',
              options: AutoOpen.values,
              selected: controller.autoOpen,
              label: (value) => value.label,
              onChanged: controller.setAutoOpen,
            ),
          ],
        ));
  }
}

class _Choices<T> extends StatelessWidget {
  const _Choices(
      {required this.title,
      required this.options,
      required this.selected,
      required this.label,
      required this.onChanged});

  final String title;
  final List<T> options;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Row(children: [
      SizedBox(
          width: 80,
          child:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w500))),
      Expanded(
          child: Wrap(spacing: 8, runSpacing: 6, children: [
        for (final value in options)
          Semantics(
              selected: selected == value,
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  visualDensity: VisualDensity.standard,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  backgroundColor: selected == value ? p.tint : p.field,
                  foregroundColor: selected == value ? p.accent : p.text,
                  side: BorderSide(
                      color: selected == value ? p.accent : p.border),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => onChanged(value),
                child: Text(label(value), style: const TextStyle(fontSize: 13)),
              )),
      ])),
    ]);
  }
}
