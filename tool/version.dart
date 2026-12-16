import 'dart:io';

void main(List<String> args) {
  final pubspec = File.fromUri(Platform.script.resolve('../pubspec.yaml'));
  final match =
      RegExp(r'^version:[ \t]+(\d+\.\d+\.\d+)\+(\d+)[ \t]*$', multiLine: true)
          .firstMatch(pubspec.readAsStringSync());
  if (match == null) {
    stderr.writeln('Expected version: major.minor.patch+build in pubspec.yaml');
    exit(1);
  }
  final version = '${match[1]}+${match[2]}';
  for (final part in version.split(RegExp(r'[.+]'))) {
    final number = int.tryParse(part);
    if (number == null || number > 65535 || part != number.toString()) {
      stderr.writeln('Invalid Windows version component: $part');
      exit(1);
    }
  }
  if (args.isNotEmpty && args.single != 'v${match[1]}') {
    stderr.writeln('Expected tag v${match[1]}, got ${args.single}');
    exit(1);
  }
  stdout.writeln(version);
}
