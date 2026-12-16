import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

typedef CommandRunner = Future<ProcessResult> Function(
    String executable, List<String> arguments);

class DecoderException implements Exception {
  const DecoderException(this.message);
  final String message;
}

class DecodeCancellation {
  bool _cancelled = false;
  bool get cancelled => _cancelled;
  Process? _process;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final process = _process;
    if (process != null) _stop(process);
  }

  void _attach(Process process) {
    _process = process;
    if (_cancelled) _stop(process);
  }

  // An unresponsive decoder must not keep the next batch waiting forever.
  void _stop(Process process) {
    if (!process.kill() || Platform.isWindows) return;
    final deadline = Timer(const Duration(seconds: 1), () {
      process.kill(ProcessSignal.sigkill);
    });
    process.exitCode.whenComplete(deadline.cancel);
  }

  void check() {
    if (_cancelled) throw const DecoderException('解码已取消');
  }
}

class XlogDecoderService {
  XlogDecoderService({String? executable, CommandRunner? run})
      : _executable = executable ?? _bundledExecutable(),
        _run = run;

  final String _executable;
  final CommandRunner? _run;
  static final _privateKey = RegExp(r'^[a-fA-F0-9]{64}$');

  static bool isValidKey(String value) => _privateKey.hasMatch(value);

  static String _bundledExecutable() {
    return p.join(
      p.dirname(Platform.resolvedExecutable),
      Platform.isWindows ? 'xlog-decoder.exe' : 'xlog-decoder',
    );
  }

  Future<ProcessResult> _invoke(List<String> args,
      [DecodeCancellation? token]) async {
    token?.check();
    try {
      if (_run != null || token == null) {
        return await (_run ?? Process.run)(_executable, args);
      }
      final process = await Process.start(_executable, args);
      token._attach(process);
      // Drain both streams even when the decoder is cancelled.
      await Future.wait(
          [process.stdout.drain<void>(), process.stderr.drain<void>()]);
      return ProcessResult(process.pid, await process.exitCode, '', '');
    } on ProcessException {
      // ProcessException can contain the private key in its arguments.
      throw const DecoderException('无法启动 Xlog 解码器，请检查程序和执行权限');
    } finally {
      token?._process = null;
    }
  }

  Future<String> generateKey() async {
    final result = await _invoke(['gen-key']);
    final match =
        RegExp(r'^private_key:[ \t]*([a-fA-F0-9]{64})\s*$', multiLine: true)
            .firstMatch(result.stdout.toString());
    if (result.exitCode != 0 || match == null) {
      throw const DecoderException('密钥生成失败');
    }
    return match.group(1)!;
  }

  Future<void> decode(File input, File output,
      {String? privateKey, DecodeCancellation? cancellation}) async {
    if (privateKey != null && !isValidKey(privateKey)) {
      throw const DecoderException('私钥应为 64 位十六进制字符');
    }
    final result = await _invoke([
      'decode',
      '-i',
      input.path,
      if (privateKey != null) ...['-p', privateKey],
      '-o',
      output.path,
    ], cancellation ?? DecodeCancellation());
    cancellation?.check();
    if (result.exitCode != 0 || !await output.exists()) {
      throw const DecoderException('Xlog 解析失败，请检查日志文件和私钥');
    }
    // The bundled decoder can exit successfully despite invalid input.
    final length = await output.length();
    if (length == 0 ||
        (length <= 32 &&
            String.fromCharCodes(await output.readAsBytes()).trim() ==
                'use wrong decode script')) {
      throw const DecoderException('未能解码有效日志，请检查文件格式和私钥');
    }
  }
}
