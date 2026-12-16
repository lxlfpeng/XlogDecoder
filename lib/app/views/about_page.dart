import 'dart:io';

import 'package:flutter/cupertino.dart' show CupertinoIcons, CupertinoPageRoute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/app_images.dart';
import '../../core/app_info.dart';
import '../../core/appearance.dart';
import '../widgets/feedback.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(CupertinoPageRoute<void>(builder: (_) => const AboutPage()));

  static const _repository = 'https://github.com/lxlfpeng/XlogDecoder';

  Future<void> _openLink(String suffix) async {
    final url = '$_repository$suffix';
    try {
      if (Platform.isMacOS) {
        final result = await Process.run('/usr/bin/open', [url]);
        if (result.exitCode == 0) return;
      } else if (Platform.isWindows) {
        await Process.start('explorer.exe', [url],
            mode: ProcessStartMode.detached);
        return;
      }
    } on ProcessException {
      // An unavailable browser shouldn't make the project link inaccessible.
    }
    await copyText(url);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    void back() => Navigator.of(context).pop();
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): back},
      child: Focus(
          autofocus: true,
          child: Theme(
            data: ThemeData(
                brightness: p.dark ? Brightness.dark : Brightness.light,
                splashFactory: NoSplash.splashFactory),
            child: Material(
              color: p.canvas,
              textStyle: TextStyle(color: p.text, fontSize: 14),
              child: Column(children: [
                Container(
                    height: 64,
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: p.border))),
                    child: Row(children: [
                      ActionButton('返回',
                          icon: CupertinoIcons.chevron_left, onPressed: back),
                      const SizedBox(width: 20),
                      const Text('关于',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w600)),
                    ])),
                Expanded(
                    child: Center(
                        child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Image.asset(AppImages.icon, width: 96, height: 96),
                    const SizedBox(height: 14),
                    const Text(appName,
                        style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.6)),
                    const SizedBox(height: 6),
                    FutureBuilder<PackageInfo>(
                        future: PackageInfo.fromPlatform(),
                        builder: (context, snapshot) {
                          final info = snapshot.data;
                          if (info == null) {
                            return Text(
                                snapshot.hasError ? '暂时无法读取版本信息' : '正在读取版本…',
                                style: TextStyle(color: p.subtle));
                          }
                          final build = info.buildNumber.isEmpty
                              ? ''
                              : '（构建 ${info.buildNumber}）';
                          return Text('版本 ${info.version}$build',
                              style: TextStyle(color: p.subtle, fontSize: 13));
                        }),
                    const SizedBox(height: 20),
                    Text('在本机批量解码腾讯 Mars Xlog 日志，用首选编辑器查看结果。',
                        style: TextStyle(color: p.subtle)),
                    const SizedBox(height: 24),
                    Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          ActionButton('项目主页',
                              outlined: true,
                              icon: CupertinoIcons.globe,
                              onPressed: () => _openLink('')),
                          ActionButton('版本发布',
                              outlined: true,
                              icon: CupertinoIcons.arrow_down_circle,
                              onPressed: () => _openLink('/releases')),
                          ActionButton('反馈问题',
                              outlined: true,
                              icon: CupertinoIcons.chat_bubble,
                              onPressed: () => _openLink('/issues')),
                        ]),
                    const SizedBox(height: 24),
                    Text('lxlfpeng  ·  Flutter + Rust',
                        style: TextStyle(color: p.muted, fontSize: 12)),
                  ]),
                ))),
              ]),
            ),
          )),
    );
  }
}
