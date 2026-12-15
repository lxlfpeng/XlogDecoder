import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/appearance.dart';
import '../controllers/xlog_controller.dart';
import '../models/xlog_task.dart';
import 'clear_history_dialog.dart';
import 'feedback.dart';
import 'task_day_list.dart';

class TaskArea extends StatefulWidget {
  const TaskArea({super.key});

  @override
  State<TaskArea> createState() => _TaskAreaState();
}

class _TaskAreaState extends State<TaskArea> {
  int? _filteredSubmission;

  Future<bool> _clear(XlogController controller,
      {DateTime? day, required bool filtered}) async {
    // A folder scan started before the dialog opened may still finish.
    final failedOnly = day != null && filtered;
    List<XlogTask> selection() => controller.tasks
        .where((t) =>
            (day == null || t.day == day) &&
            (!failedOnly || t.status == TaskStatus.fail))
        .toList();
    final shown = selection();
    final confirmed = await confirmClearHistory(
      context,
      count: shown.length,
      day: day,
      failedOnly: failedOnly,
      hiddenCount:
          filtered && day == null ? shown.length - controller.failed : 0,
    );
    if (!mounted || !confirmed) return false;
    if (controller.remaining > 0 || !listEquals(shown, selection())) {
      showMessage('任务列表已变化，请重新确认要清除的记录');
      return false;
    }
    await controller.clearTasks(day: day, failedOnly: failedOnly);
    if (mounted && controller.failed == 0) {
      setState(() => _filteredSubmission = null);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return GetBuilder<XlogController>(
      id: XlogController.progressId,
      // While the queue runs, only its header and the changed rows need updates.
      filter: (controller) =>
          (controller.tasks.length, controller.remaining == 0),
      builder: (controller) {
        final busy = controller.remaining > 0;
        final failed = controller.failed;
        final filtered = _filteredSubmission == controller.submissionId &&
            !busy &&
            failed > 0;
        final tasks = filtered
            ? controller.tasks
                .where((task) => task.status == TaskStatus.fail)
                .toList()
            : controller.tasks;
        return Column(children: [
          _TaskHeader(
              count: tasks.length,
              filtered: filtered,
              clearAll: () => _clear(controller, filtered: filtered),
              toggleFilter: () => setState(() => _filteredSubmission =
                  filtered ? null : controller.submissionId),
              resetFilter: () => setState(() => _filteredSubmission = null)),
          Expanded(
              child: tasks.isEmpty
                  ? Center(
                      child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(CupertinoIcons.tray,
                            color: p.muted.withOpacity(.65), size: 38),
                        const SizedBox(height: 10),
                        Text('暂无解码任务',
                            style: TextStyle(color: p.muted, fontSize: 14)),
                      ]),
                    ))
                  : TaskDayList(
                      tasks: tasks,
                      busy: busy,
                      failedOnly: filtered,
                      submissionId: controller.submissionId,
                      onClear: (day) =>
                          _clear(controller, day: day, filtered: filtered),
                    )),
        ]);
      },
    );
  }
}

class _TaskHeader extends StatelessWidget {
  const _TaskHeader(
      {required this.count,
      required this.filtered,
      required this.toggleFilter,
      required this.clearAll,
      required this.resetFilter});

  final int count;
  final bool filtered;
  final VoidCallback toggleFilter;
  final VoidCallback clearAll;
  final VoidCallback resetFilter;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return GetBuilder<XlogController>(
        id: XlogController.progressId,
        builder: (controller) {
          final busy = controller.remaining > 0;
          final failed = controller.failed;
          final done = controller.total - controller.remaining;
          return Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Text('解码任务',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              Container(
                constraints: const BoxConstraints(minWidth: 22),
                padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 7),
                decoration: BoxDecoration(
                    color: p.panel, borderRadius: BorderRadius.circular(8)),
                child: Text('$count',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12,
                        color: p.subtle,
                        fontWeight: FontWeight.w600)),
              ),
              const Spacer(),
              if (busy) ...[
                Text('已处理 $done / ${controller.total}',
                    style: TextStyle(color: p.subtle, fontSize: 13)),
                const SizedBox(width: 12),
                ActionButton('取消全部',
                    color: p.danger,
                    icon: CupertinoIcons.xmark_circle,
                    onPressed: controller.cancelAll),
              ] else if (failed > 0) ...[
                ActionButton('仅看失败',
                    icon: filtered
                        ? CupertinoIcons.checkmark_circle_fill
                        : CupertinoIcons.line_horizontal_3_decrease_circle,
                    color: filtered ? p.accent : p.subtle,
                    onPressed: toggleFilter),
                const SizedBox(width: 6),
                ActionButton('重试失败项 ($failed)',
                    color: p.accent,
                    icon: CupertinoIcons.arrow_clockwise, onPressed: () {
                  resetFilter();
                  controller.retryFailed();
                }),
              ],
              const SizedBox(width: 8),
              ActionButton(filtered ? '清空全部记录' : '清空记录',
                  icon: CupertinoIcons.trash,
                  onPressed: busy || count == 0 ? null : clearAll),
            ]),
            const SizedBox(height: 9),
            if (busy)
              LinearProgressIndicator(
                  value: done / controller.total,
                  color: p.accent,
                  backgroundColor: p.tint,
                  minHeight: 3)
            else
              Divider(height: 1, color: p.border),
          ]);
        });
  }
}
