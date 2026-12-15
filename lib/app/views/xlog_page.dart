import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../controllers/xlog_controller.dart';
import '../widgets/decoder_settings.dart';
import '../widgets/drop_panel.dart';
import '../widgets/task_area.dart';
import '../widgets/task_footer.dart';

class XlogPage extends StatefulWidget {
  const XlogPage({super.key});

  @override
  State<XlogPage> createState() => _XlogPageState();
}

class _XlogPageState extends State<XlogPage> {
  final _dragging = false.obs;
  final _controller = Get.find<XlogController>();

  @override
  Widget build(BuildContext context) => DropTarget(
        onDragDone: (detail) {
          _dragging.value = false;
          if (ModalRoute.of(context)?.isCurrent == true) {
            _controller.addPaths(detail.files.map((file) => file.path));
          }
        },
        onDragEntered: (_) =>
            _dragging.value = ModalRoute.of(context)?.isCurrent == true,
        onDragExited: (_) => _dragging.value = false,
        child: LayoutBuilder(builder: (context, constraints) {
          final compact = constraints.maxHeight < 590;
          final space = compact ? 16.0 : 24.0;
          return Column(children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(28, space, 28, 0),
                child: Column(children: [
                  Obx(() => DropPanel(
                        dragging: _dragging.value,
                        condensed: _controller.tasks.isNotEmpty,
                        height: (constraints.maxHeight * .395)
                            .clamp(198, 300)
                            .toDouble(),
                      )),
                  const SizedBox(height: 16),
                  const DecoderSettings(),
                  SizedBox(height: space),
                  const Expanded(child: TaskArea()),
                ]),
              ),
            ),
            const TaskFooter(),
          ]);
        }),
      );
}
