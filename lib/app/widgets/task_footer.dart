import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:macos_ui/macos_ui.dart';

import '../../core/appearance.dart';
import '../controllers/xlog_controller.dart';

class TaskFooter extends StatelessWidget {
  const TaskFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 11),
      decoration: BoxDecoration(
          color: p.panel, border: Border(top: BorderSide(color: p.border))),
      child: const OutputControls(),
    );
  }
}

class OutputControls extends StatelessWidget {
  const OutputControls({super.key, this.settings = false});
  final bool settings;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return GetBuilder<XlogController>(
      id: XlogController.progressId,
      filter: (controller) => controller.outputPath ?? '',
      builder: (controller) {
        final path = controller.outputPath ?? '下载目录 / XlogOutput';
        return Row(children: [
          Icon(CupertinoIcons.folder, color: p.subtle, size: 17),
          if (!settings) ...[
            const SizedBox(width: 8),
            Text('输出目录', style: TextStyle(fontSize: 13, color: p.subtle)),
          ],
          const SizedBox(width: 12),
          Expanded(
              child: MacosTooltip(
                  message: path,
                  child: Text(path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13)))),
          if (settings && controller.outputPath != null)
            ActionButton('恢复默认',
                onPressed: () => controller.setOutputPath(null)),
          ActionButton(settings ? '选择输出目录' : '更改',
              color: p.accent, onPressed: controller.chooseOutput),
          if (!settings) ...[
            const SizedBox(width: 12),
            ActionButton('打开目录',
                icon: CupertinoIcons.arrow_up_right_square,
                outlined: true,
                onPressed: () => controller.openOutput()),
          ],
        ]);
      },
    );
  }
}
