import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/appearance.dart';
import '../controllers/update_controller.dart';
import 'update_dialog.dart';

class InstalledVersion extends StatelessWidget {
  const InstalledVersion({super.key, this.showBuild = false});

  final bool showBuild;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(color: Palette.of(context).subtle, fontSize: 13);
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (context, snapshot) {
        final info = snapshot.data;
        if (info == null) {
          return Text(snapshot.hasError ? '暂时无法读取版本信息' : '正在读取版本…',
              style: style);
        }
        if (!showBuild) return Text('v${info.version}', style: style);
        final build =
            info.buildNumber.isEmpty ? '' : '（构建 ${info.buildNumber}）';
        return Text('版本 ${info.version}$build', style: style);
      },
    );
  }
}

class CheckForUpdatesButton extends GetView<UpdateController> {
  const CheckForUpdatesButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final checking = controller.checking.value;
      return ActionButton(
        checking ? '检查中…' : '检查更新',
        filled: true,
        icon: CupertinoIcons.arrow_clockwise,
        onPressed: checking ? null : () => checkForUpdates(context),
      );
    });
  }
}
