import 'dart:io';

import 'package:path/path.dart' as p;

enum TaskStatus { queued, processing, fail, success, cancelled }

class XlogTask {
  XlogTask(this.input, {required this.createdAt});

  final DateTime createdAt;
  late final DateTime day =
      DateTime(createdAt.year, createdAt.month, createdAt.day);
  String get timeLabel =>
      "${createdAt.hour.toString().padLeft(2, '0')}:${createdAt.minute.toString().padLeft(2, '0')}";

  final File input;
  String get fileName => p.basename(input.path);
  TaskStatus _status = TaskStatus.queued;
  TaskStatus get status => _status;
  File? _output;
  File? get output => _output;

  String? _error;
  String? get error => _error;

  void start() => _status = TaskStatus.processing;

  void retry() {
    _error = null;
    _status = TaskStatus.queued;
  }

  void cancel() => _status = TaskStatus.cancelled;

  void finish(File? result, {String? error}) {
    _error = error;
    _output = result;
    _status = result == null ? TaskStatus.fail : TaskStatus.success;
  }
}
