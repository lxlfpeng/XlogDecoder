import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:macos_ui/macos_ui.dart';
import 'package:oktoast/oktoast.dart';
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/window_manager.dart';

import 'app/bindings/xlog_binding.dart';
import 'app/controllers/update_controller.dart';
import 'app/controllers/xlog_controller.dart';
import 'app/views/home_page.dart';
import 'app/widgets/feedback.dart';
import 'core/app_info.dart';
import 'services/windows_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var importFailed = false;
  if (Platform.isWindows) {
    try {
      await importWindowsSettings(await getApplicationSupportDirectory());
    } on Exception {
      importFailed = true;
    }
  }
  await windowManager.ensureInitialized();
  windowManager.waitUntilReadyToShow().then((_) async {
    await windowManager.setResizable(true);
    await windowManager.setMinimumSize(const Size(760, 600));
    await windowManager.setSize(const Size(1024, 800));
    await windowManager.show();
  });
  await windowManager.setPreventClose(true);
  windowManager.addListener(_CloseHandler());
  runApp(const MyApp());
  if (importFailed) {
    WidgetsBinding.instance
        .addPostFrameCallback((_) => showMessage('未能导入 Windows 设置，原有数据已保留'));
  }
}

class _CloseHandler extends WindowListener {
  bool _closing = false;

  @override
  Future<void> onWindowClose() async {
    if (_closing) return;
    _closing = true;
    try {
      if (Get.isRegistered<XlogController>()) {
        await Get.find<XlogController>()
            .shutdown()
            .timeout(const Duration(seconds: 5), onTimeout: () {});
      }
    } finally {
      await windowManager.destroy();
    }
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => OKToast(
        // Keep one queue alive while switching pages or changing the theme.
        child: GetBuilder<XlogController>(
          initState: (_) => XlogBinding().dependencies(),
          builder: (controller) => Obx(() => MacosApp(
                title: appName,
                themeMode: controller.themeMode,
                debugShowCheckedModeBanner: false,
                home: GetBuilder<UpdateController>(
                    builder: (_) => const HomePage()),
              )),
        ),
      );
}
