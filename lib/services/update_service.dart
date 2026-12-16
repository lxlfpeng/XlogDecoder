import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/app_info.dart';

class UpdateException implements Exception {
  const UpdateException(this.message);
  final String message;
}

class ReleaseUpdate {
  const ReleaseUpdate(this.version, this.notes, this.download);
  final String version;
  final String notes;
  final String? download;
  String get page => '$repositoryUrl/releases/tag/v$version';
}

class UpdateService {
  UpdateService(
      {String? platform,
      http.Client Function()? client,
      this.timeout = const Duration(seconds: 12)})
      : _platform = platform ?? Platform.operatingSystem,
        _client = client ?? http.Client.new;

  final String _platform;
  final http.Client Function() _client;
  final Duration timeout;
  static const _releases = '$repositoryUrl/releases';
  static const _latest =
      'https://api.github.com/repos/$repository/releases/latest';
  static final _version =
      RegExp(r'^(0|[1-9]\d{0,4})\.(0|[1-9]\d{0,4})\.(0|[1-9]\d{0,4})$');

  Future<ReleaseUpdate?> check(String current) async {
    final client = _client();
    try {
      return await _check(client, current).timeout(timeout);
    } on TimeoutException {
      throw const UpdateException('检查更新超时，请稍后重试。');
    } on FormatException {
      throw const UpdateException('无法识别版本信息，请前往发布页查看。');
    } on UpdateException {
      rethrow;
    } on Exception {
      throw const UpdateException('无法连接 GitHub，请检查网络后重试。');
    } finally {
      client.close();
    }
  }

  // Only fetch metadata. Never follow a redirect to an installer or third party.
  Future<http.Response> _request(http.Client client, String url,
      {bool head = false}) async {
    final request = http.Request(head ? 'HEAD' : 'GET', Uri.parse(url))
      ..followRedirects = false
      ..headers['User-Agent'] = appName;
    final response = await client.send(request);
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > 1024 * 1024) {
        throw const FormatException();
      }
      bytes.addAll(chunk);
    }
    return http.Response.bytes(bytes, response.statusCode,
        headers: response.headers);
  }

  Future<ReleaseUpdate?> _check(http.Client client, String current) async {
    final response = await _request(client, _latest);
    if (response.statusCode == 403 || response.statusCode == 429) {
      return _fromReleasePage(client, current);
    }
    if (response.statusCode != 200) {
      throw const UpdateException('GitHub 暂时无法提供发布信息，请稍后重试。');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data
        case {
          'tag_name': String tag,
          'prerelease': false,
          'draft': false,
          'assets': List assets
        }) {
      final version = _newer(tag, current);
      if (version == null) return null;
      final url = _installer(version);
      final found = url != null &&
          assets.any((asset) =>
              asset is Map &&
              asset['state'] == 'uploaded' &&
              asset['name'] == url.split('/').last &&
              asset['browser_download_url'] == url);
      final body = data['body'];
      return ReleaseUpdate(
          version, body is String ? body.trim() : '', found ? url : null);
    }
    throw const FormatException();
  }

  String? _newer(String tag, String current) {
    if (!tag.startsWith('v')) throw const FormatException();
    final version = tag.substring(1);
    if (!_version.hasMatch(version) || !_version.hasMatch(current)) {
      throw const FormatException();
    }
    final local = current.split('.');
    final remote = version.split('.');
    for (var i = 0; i < 3; i++) {
      final delta = int.parse(remote[i]) - int.parse(local[i]);
      if (delta != 0) return delta > 0 ? version : null;
    }
    return null;
  }

  String? _installer(String version) {
    final base = '$_releases/download/v$version/$appName-$version';
    return switch (_platform) {
      'macos' => '$base-macos-universal.dmg',
      'windows' => '$base-windows-x64-setup.exe',
      _ => null,
    };
  }

  // The public latest redirect remains usable when the anonymous API quota
  // is exhausted. Only accept the canonical tag URL for this repository.
  Future<ReleaseUpdate?> _fromReleasePage(
      http.Client client, String current) async {
    final response = await _request(client, '$_releases/latest', head: true);
    const prefix = '$_releases/tag/';
    final location = response.headers['location'];
    if (response.statusCode != 302 ||
        location == null ||
        !location.startsWith(prefix)) {
      throw const UpdateException('GitHub 请求受限，请稍后重试或查看发布页。');
    }
    final version = _newer(location.substring(prefix.length), current);
    if (version == null) return null;
    final url = _installer(version);
    String? download;
    var notes = '';
    try {
      if (url != null) {
        final asset = await _request(client, url, head: true);
        if ([200, 302].contains(asset.statusCode)) download = url;
      }
      final log = await _request(client,
          'https://raw.githubusercontent.com/$repository/v$version/CHANGELOG.md');
      if (log.statusCode == 200) {
        final sections =
            utf8.decode(log.bodyBytes).split(RegExp(r'^## ', multiLine: true));
        for (final section in sections.skip(1)) {
          final lines = const LineSplitter().convert(section);
          if (lines.isNotEmpty && lines.first.split(' ').first == version) {
            notes = lines.skip(1).join('\n').trim();
            break;
          }
        }
      }
    } on Exception {
      // The release page is still useful without its optional metadata.
    }
    return ReleaseUpdate(version, notes, download);
  }
}
