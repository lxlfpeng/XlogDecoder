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
  bool _renamed = false;
  bool get renamed => _renamed;
  File get displayFile => _renamed ? _output! : input;
  String get fileName => p.basename(displayFile.path);
  bool get canDelete =>
      status != TaskStatus.queued && status != TaskStatus.processing;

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

  void finish(File? result, {String? error, bool renamed = false}) {
    _renamed = renamed && result != null;
    _error = error;
    _output = result;
    _status = result == null ? TaskStatus.fail : TaskStatus.success;
  }
}
