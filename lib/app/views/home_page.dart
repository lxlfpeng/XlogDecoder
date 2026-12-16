import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/app_images.dart';
import '../../core/app_info.dart';
import '../../core/appearance.dart';
import '../controllers/xlog_controller.dart';
import '../widgets/feedback.dart';
import '../widgets/update_dialog.dart';
import 'about_page.dart';
import 'settings_page.dart';
import 'xlog_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  bool _settings = false;
  final _windowFocus = FocusNode();

  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleUpdates());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _scheduleUpdates();
  }

  void _scheduleUpdates() {
    if (!mounted) return;
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnight?.cancel();
    _midnight = Timer(tomorrow.difference(now), _scheduleUpdates);
    if (ModalRoute.of(context)?.isCurrent == true) {
      checkForUpdates(context, automatic: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    _windowFocus.dispose();
    super.dispose();
  }

  void _navigate(bool settings) {
    _windowFocus.requestFocus();
    setState(() => _settings = settings);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final controller = Get.find<XlogController>();
    final modifier = <SingleActivator, VoidCallback>{
      for (final meta in [true, false]) ...{
        SingleActivator(LogicalKeyboardKey.comma, meta: meta, control: !meta):
            () => _navigate(true),
        if (!_settings)
          SingleActivator(LogicalKeyboardKey.keyO, meta: meta, control: !meta):
              controller.pickFiles,
      },
      if (_settings)
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            _navigate(false),
    };
    return CallbackShortcuts(
      bindings: modifier,
      child: Focus(
        focusNode: _windowFocus,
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
                  if (_settings) ...[
                    ActionButton('返回',
                        icon: CupertinoIcons.chevron_left,
                        onPressed: () => _navigate(false)),
                    const SizedBox(width: 20),
                    const Text('设置',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600)),
                  ] else ...[
                    Image.asset(AppImages.icon, width: 34, height: 34),
                    const SizedBox(width: 11),
                    const Text(appName,
                        style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.45)),
                  ],
                  const Spacer(),
                  ActionButton('关于',
                      icon: CupertinoIcons.info_circle,
                      onPressed: () => AboutPage.open(context)),
                  const SizedBox(width: 6),
                  ActionButton('使用帮助',
                      icon: CupertinoIcons.question_circle,
                      onPressed: () => showInfo(context, '使用帮助',
                          '选择或拖入 .xlog 文件，也可以添加整个文件夹。只读取文件夹第一层的日志。\n\n加密日志需要写入端对应的 64 位十六进制私钥。日志未加密时，请取消勾选“加密日志”。\n\n结果默认保存在下载目录下的 XlogOutput 中。点击“打开目录”查看结果。\n\n解码历史按天保存在本机，点击日期可展开或折叠。“清除当天记录”和“清空记录”都需要确认，且不会删除文件。')),
                  if (!_settings) ...[
                    Container(
                        height: 16,
                        width: 1,
                        color: p.border,
                        margin: const EdgeInsets.symmetric(horizontal: 10)),
                    ActionButton('设置',
                        icon: CupertinoIcons.gear_alt,
                        onPressed: () => _navigate(true)),
                  ],
                ]),
              ),
              Expanded(
                  child: _settings ? const SettingsPage() : const XlogPage()),
            ]),
          ),
        ),
      ),
    );
  }
}
