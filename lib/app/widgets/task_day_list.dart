import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show mergeSort;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/appearance.dart';
import '../controllers/xlog_controller.dart';
import '../models/xlog_task.dart';
import 'xlog_task_cell.dart';

class TaskDayList extends StatefulWidget {
  const TaskDayList({
    super.key,
    required this.tasks,
    required this.submissionId,
    required this.failedOnly,
    required this.busy,
    required this.onClear,
  });

  final List<XlogTask> tasks;
  final bool failedOnly;
  final bool busy;
  final int submissionId;
  final Future<bool> Function(DateTime day) onClear;

  @override
  State<TaskDayList> createState() => _TaskDayListState();
}

class _TaskDayListState extends State<TaskDayList> with WidgetsBindingObserver {
  final _expanded = <(DateTime, bool), bool>{};
  final _now = Get.find<XlogController>().now;
  Timer? _midnight;
  late DateTime _today;
  final _groups = <DateTime, List<XlogTask>>{};
  int _count = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
    _groupTasks();
  }

  @override
  void didUpdateWidget(TaskDayList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final added = oldWidget.submissionId != widget.submissionId;
    if (added) _expanded.remove((widget.tasks.last.day, false));
    if (added ||
        oldWidget.failedOnly != widget.failedOnly ||
        _count != widget.tasks.length) {
      _groupTasks();
    }
  }

  void _scheduleMidnight() {
    final now = _now();
    _today = DateUtils.dateOnly(now);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnight?.cancel();
    _midnight =
        Timer(tomorrow.difference(now), () => setState(_scheduleMidnight));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(_scheduleMidnight);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    super.dispose();
  }

  bool _isOpen(DateTime day) =>
      _expanded[(day, widget.failedOnly)] ??
      (day == _today || widget.failedOnly);

  // Expanding a group or repainting a task doesn't require sorting history.
  void _groupTasks() {
    final tasks = widget.tasks.toList();
    _count = tasks.length;
    // Keep file selection order for tasks from the same drop.
    mergeSort(tasks, compare: (a, b) => b.createdAt.compareTo(a.createdAt));
    _groups.clear();
    for (final task in tasks) {
      (_groups[task.day] ??= []).add(task);
    }
  }

  @override
  Widget build(BuildContext context) {
    final border = Palette.of(context).border;
    return CustomScrollView(
      key: ValueKey((widget.failedOnly, widget.submissionId)),
      slivers: [
        for (final group in _groups.entries) ...[
          SliverToBoxAdapter(
            child: _DayHeader(
              label: _dayLabel(group.key, _today),
              count: group.value.length,
              expanded: _isOpen(group.key),
              failedOnly: widget.failedOnly,
              toggle: () => setState(() {
                _expanded[(group.key, widget.failedOnly)] = !_isOpen(group.key);
              }),
              clear: widget.busy
                  ? null
                  : () async {
                      final key = (group.key, widget.failedOnly);
                      if (await widget.onClear(group.key)) {
                        _expanded.remove(key);
                      }
                    },
            ),
          ),
          if (_isOpen(group.key))
            SliverList(
              key: ValueKey(group.key),
              delegate: SliverChildBuilderDelegate((context, index) {
                final task = group.value[index];
                return Column(key: ObjectKey(task), children: [
                  GetBuilder<XlogController>(
                    id: task,
                    builder: (_) => XlogTaskCell(task: task),
                  ),
                  if (index < group.value.length - 1)
                    Divider(height: 1, color: border),
                ]);
              }, childCount: group.value.length),
            ),
        ]
      ],
    );
  }
}

String _dayLabel(DateTime day, DateTime today) {
  final year = day.year == today.year ? '' : '${day.year}年';
  final date = '$year${day.month}月${day.day}日';
  if (day == today) return '今天 · $date';
  if (day == DateTime(today.year, today.month, today.day - 1)) {
    return '昨天 · $date';
  }
  return '$date 星期${'一二三四五六日'[day.weekday - 1]}';
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.label,
    required this.count,
    required this.expanded,
    required this.failedOnly,
    required this.toggle,
    required this.clear,
  });

  final String label;
  final int count;
  final bool expanded;
  final bool failedOnly;
  final VoidCallback toggle;
  final VoidCallback? clear;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: p.panel,
        borderRadius: BorderRadius.circular(8),
        child: Row(children: [
          Expanded(
              child: InkWell(
            onTap: toggle,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                Icon(
                    expanded
                        ? CupertinoIcons.chevron_down
                        : CupertinoIcons.chevron_right,
                    size: 13,
                    color: p.subtle,
                    semanticLabel: expanded ? '折叠' : '展开'),
                const SizedBox(width: 9),
                Text(label,
                    style: TextStyle(
                        color: p.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
                const SizedBox(width: 12),
                Text('$count 个文件',
                    style: TextStyle(fontSize: 12, color: p.subtle)),
              ]),
            ),
          )),
          ActionButton(failedOnly ? '清除当天失败项' : '清除当天记录',
              color: p.subtle, onPressed: clear),
          const SizedBox(width: 5),
        ]),
      ),
    );
  }
}
