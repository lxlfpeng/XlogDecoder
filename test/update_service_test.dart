import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:xlog_decoder/services/update_service.dart';

const _root = 'https://github.com/lxlfpeng/XlogDecoder/releases';
const _prefix = '$_root/download/v1.10.0/XlogDecoder-1.10.0-';

http.Response release(
    {String tag = 'v1.10.0',
    bool draft = false,
    bool prerelease = false,
    bool unsafe = false}) {
  return http.Response.bytes(
      utf8.encode(jsonEncode({
        'tag_name': tag,
        'prerelease': prerelease,
        'draft': draft,
        'body': '## 新功能\r\n- 支持批量解码',
        'assets': [
          for (final suffix in [
            'windows-x64.zip',
            'windows-x64-setup.exe.sha256',
            'macos-universal.dmg',
            'windows-x64-setup.exe'
          ])
            {
              'name': 'XlogDecoder-1.10.0-$suffix',
              'state': 'uploaded',
              'browser_download_url':
                  unsafe ? 'https://example.org/$suffix' : '$_prefix$suffix'
            },
        ]
      })),
      200);
}

void main() {
  for (final (os, file) in [
    ('macos', 'macos-universal.dmg'),
    ('windows', 'windows-x64-setup.exe')
  ]) {
    test('compares numeric components and selects only the $os installer',
        () async {
      final service = UpdateService(
          platform: os,
          client: () => MockClient((request) async {
                expect(request.url.toString(),
                    'https://api.github.com/repos/lxlfpeng/XlogDecoder/releases/latest');
                expect(request.headers['authorization'], isNull);
                return release();
              }));
      final update = await service.check('1.9.9');
      expect(update!.download, '$_prefix$file');
      expect(update.notes, contains('支持批量解码'));
      expect(await service.check('1.10.0'), isNull);
      expect(await service.check('2.0.0'), isNull);
    });
  }

  test('draft, prerelease, malformed and untrusted assets are never downloaded',
      () async {
    var response = release(unsafe: true);
    final service = UpdateService(
        platform: 'macos', client: () => MockClient((_) async => response));
    final update = await service.check('1.0.0');
    expect(update!.download, isNull);
    expect(update.page, '$_root/tag/v1.10.0');
    for (final data in [
      release(draft: true),
      release(prerelease: true),
      release(tag: 'v1.3.2-beta'),
      release(tag: 'v1.2.3/../../other'),
      http.Response('bad data', 200),
      http.Response('not found', 404),
      http.Response('', 503)
    ]) {
      response = data;
      await expectLater(
          service.check('1.0.0'), throwsA(isA<UpdateException>()));
    }
  });

  test(
      'rate limit uses the official redirect and tagged notes without fetching the installer',
      () async {
    final requests = <String>[];
    final service = UpdateService(
        platform: 'windows',
        client: () => MockClient((request) async {
              final url = request.url.toString();
              requests.add(url);
              expect(request.followRedirects, isFalse);
              if (url.contains('api.github.com')) return http.Response('', 403);
              if (url == '$_root/latest') {
                return http.Response('', 302,
                    headers: {'location': '$_root/tag/v1.10.0'});
              }
              if (url.contains('raw.githubusercontent.com')) {
                expect(url, endsWith('/v1.10.0/CHANGELOG.md'));
                return http.Response(
                    '# History\n## 1.10.0\nNew features\n## 1.9.0\nOld', 200);
              }
              expect(request.method, 'HEAD');
              return http.Response('', 302);
            }));
    expect(await service.check('1.10.0'), isNull);
    expect(requests, hasLength(2));
    final update = await service.check('1.0.0');
    expect(update!.notes, 'New features');
    expect(update.download, '${_prefix}windows-x64-setup.exe');
  });

  test('timeouts and foreign redirects fail safely', () async {
    final timeout = UpdateService(
        timeout: const Duration(milliseconds: 20),
        client: () => MockClient((_) => Completer<http.Response>().future));
    await expectLater(
        timeout.check('1.0.0'),
        throwsA(isA<UpdateException>()
            .having((e) => e.message, 'message', contains('超时'))));
    final foreign = UpdateService(
        client: () => MockClient((r) async => r.method == 'GET'
            ? http.Response('', 429)
            : http.Response('', 302,
                headers: {'location': 'https://example.org/tag/v3.0.0'})));
    await expectLater(foreign.check('1.0.0'), throwsA(isA<UpdateException>()));
  });
}
