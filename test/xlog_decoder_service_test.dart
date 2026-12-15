import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mars_xlog_decoder_gui/services/xlog_decoder_service.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late File input;
  late File output;
  final key = 'ab' * 32;
  final failure = throwsA(isA<DecoderException>());

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('xlog test ');
    input = File(p.join(temp.path, '原始 日志.xlog'));
    output = File('${input.path}.log');
  });
  tearDown(() => temp.delete(recursive: true));

  test('private key is passed as a separate argument only when enabled',
      () async {
    final calls = <List<String>>[];
    final decoder = XlogDecoderService(run: (executable, args) async {
      calls.add(args);
      await output.writeAsString('sample\n');
      return ProcessResult(0, 0, '', '');
    });
    await decoder.decode(input, output);
    await decoder.decode(input, output, privateKey: key);
    expect(calls, [
      ['decode', '-i', input.path, '-o', output.path],
      ['decode', '-i', input.path, '-p', key, '-o', output.path],
    ]);
  });

  test('invalid private keys never launch the decoder', () async {
    final decoder =
        XlogDecoderService(run: (_, __) => fail('unexpected launch'));
    for (final value in ['', 'a' * 63, 'x' * 64]) {
      await expectLater(
          decoder.decode(input, output, privateKey: value), failure);
    }
  });

  test(
      'gen-key accepts CRLF and extra lines, rejects malformed or failed output',
      () async {
    var result = ProcessResult(
        0, 0, 'info\r\nprivate_key: $key\r\npublic_key: other\r\n', '');
    final decoder = XlogDecoderService(run: (_, args) async {
      expect(args, ['gen-key']);
      return result;
    });
    expect(await decoder.generateKey(), key);
    result = ProcessResult(0, 0, 'private_key: missing', '');
    await expectLater(decoder.generateKey(), failure);
    result = ProcessResult(0, 1, 'private_key: $key', '');
    await expectLater(decoder.generateKey(), failure);
  });

  test('missing, empty and error-only output fail even with exit code zero',
      () async {
    final decoder =
        XlogDecoderService(run: (_, __) async => ProcessResult(0, 0, '', ''));
    await expectLater(decoder.decode(input, output), failure);
    for (final content in ['', 'use wrong decode script\n']) {
      await output.writeAsString(content);
      await expectLater(decoder.decode(input, output), failure);
    }
  });

  test('cancellation stops a running child process promptly', () async {
    final executable = File(p.join(temp.path, 'slow-decoder'));
    await executable
        .writeAsString('#!/bin/sh\necho partial > "\$5"\nexec /bin/sleep 15\n');
    await Process.run('chmod', ['+x', executable.path]);
    final token = DecodeCancellation();
    final decoder = XlogDecoderService(executable: executable.path);
    final decoding = decoder.decode(input, output, cancellation: token);
    try {
      for (var i = 0; i < 200 && !await output.exists(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await output.exists(), isTrue);
    } finally {
      token.cancel();
    }
    await expectLater(decoding.timeout(const Duration(seconds: 3)), failure);
  }, skip: !Platform.isMacOS);

  test('cancellation releases the queue when a child ignores termination',
      () async {
    final executable = File(p.join(temp.path, 'stalled-decoder'));
    await executable.writeAsString(
        "#!/bin/sh\ntrap '' TERM\necho partial > \"\$5\"\nexec /bin/sleep 5\n");
    await Process.run('chmod', ['+x', executable.path]);
    final token = DecodeCancellation();
    final decoder = XlogDecoderService(executable: executable.path);
    final running = decoder.decode(input, output, cancellation: token);
    try {
      for (var i = 0; i < 200 && !await output.exists(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await output.exists(), isTrue);
    } finally {
      token.cancel();
    }
    await expectLater(running.timeout(const Duration(seconds: 3)), failure);
  }, skip: !Platform.isMacOS);

  test('bundled Rust decoder reads a compressed unencrypted Mars record',
      () async {
    final executable = File(p.join(
        'assets',
        'binaries',
        Platform.operatingSystem,
        Platform.isWindows ? 'xlog-decoder.exe' : 'xlog-decoder'));
    final decoder = XlogDecoderService(executable: executable.absolute.path);
    const text = 'Mars Xlog 测试\n';
    final compressed = ZLibEncoder(raw: true).convert(utf8.encode(text));
    // Magic 0x09, sequence, time range, little-endian size, 64-byte key slot.
    await input.writeAsBytes([
      9,
      1,
      0,
      1,
      1,
      compressed.length,
      0,
      0,
      0,
      ...List.filled(64, 0),
      ...compressed,
      0,
    ]);
    await output.create(exclusive: true);
    await decoder.decode(input, output, cancellation: DecodeCancellation());
    expect(await output.readAsString(), text);
    expect(await decoder.generateKey(), matches(RegExp(r'^[a-fA-F0-9]{64}$')));
    await input.writeAsString('invalid log');
    await output.writeAsString('');
    await expectLater(decoder.decode(input, output), failure);
  }, skip: !Platform.isMacOS && !Platform.isWindows);
}
