import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:macos_ui/macos_ui.dart';
import 'package:oktoast/oktoast.dart';
import 'package:window_manager/window_manager.dart';

import 'app/bindings/xlog_binding.dart';
import 'app/controllers/xlog_controller.dart';
import 'app/views/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();
  windowManager.waitUntilReadyToShow().then((_) async {
    await windowManager.setResizable(true);
    await windowManager.setMinimumSize(const Size(760, 600));
    await windowManager.setSize(const Size(1024, 800));
    await windowManager.show();
  });
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => OKToast(
        // Keep one queue alive while switching pages or changing the theme.
        child: GetBuilder<XlogController>(
          initState: (_) => XlogBinding().dependencies(),
          builder: (controller) => Obx(() => MacosApp(
                title: 'Xlog Decoder',
                themeMode: controller.themeMode,
                debugShowCheckedModeBanner: false,
                home: const HomePage(),
              )),
        ),
      );
}
