import 'dart:ui' show FontFeature;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:macos_ui/macos_ui.dart';

import '../../core/appearance.dart';
import '../models/xlog_task.dart';
import 'task_output_actions.dart';

class XlogTaskCell extends StatelessWidget {
  const XlogTaskCell({super.key, required this.task});
  final XlogTask task;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final (label, color, icon) = switch (task.status) {
      TaskStatus.queued => ('等待中', p.subtle, CupertinoIcons.clock),
      TaskStatus.processing => (
          '解码中',
          p.accent,
          CupertinoIcons.arrow_clockwise
        ),
      TaskStatus.cancelled => ('已取消', p.muted, CupertinoIcons.xmark_circle),
      TaskStatus.fail => (
          '失败',
          p.danger,
          CupertinoIcons.exclamationmark_circle_fill
        ),
      TaskStatus.success => (
          '成功',
          p.success,
          CupertinoIcons.checkmark_circle_fill
        ),
    };
    final detail = task.error ?? task.input.absolute.parent.path;
    final output = task.output;
    final info = Row(children: [
      Container(
        decoration: BoxDecoration(
            color: p.tint, borderRadius: BorderRadius.circular(8)),
        width: 36,
        height: 36,
        child: Icon(CupertinoIcons.doc_text, size: 21, color: p.accent),
      ),
      const SizedBox(width: 12),
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        MacosTooltip(
            message: task.input.path,
            child: Text(task.fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600))),
        const SizedBox(height: 4),
        MacosTooltip(
            message: detail,
            child: Text(detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12,
                    color: task.error == null ? p.muted : p.danger))),
      ])),
      const SizedBox(width: 12),
      Text(task.timeLabel,
          style: TextStyle(
              color: p.subtle,
              fontSize: 12,
              fontFeatures: const [FontFeature.tabularFigures()])),
      const SizedBox(width: 18),
      Container(
        decoration: BoxDecoration(
            color: color.withOpacity(.1),
            borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 9),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  fontSize: 12, color: color, fontWeight: FontWeight.w500)),
        ]),
      ),
    ]);
    if (output != null) return TaskOutputActions(output: output, child: info);
    return Padding(
      padding: TaskOutputActions.padding,
      child: Row(children: [
        Expanded(child: info),
        const SizedBox(width: TaskOutputActions.width),
      ]),
    );
  }
}
