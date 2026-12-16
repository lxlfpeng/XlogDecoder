import 'package:get/get.dart';

import '../../services/editor_service.dart';
import '../../services/file_service.dart';
import '../../services/settings_service.dart';
import '../../services/xlog_decoder_service.dart';
import '../controllers/update_controller.dart';
import '../controllers/xlog_controller.dart';
import '../widgets/feedback.dart';

class XlogBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<UpdateController>(() => UpdateController());
    Get.lazyPut<XlogController>(() => XlogController(
          files: FileService(),
          editors: EditorService(),
          settings: SettingsService(),
          decoder: XlogDecoderService(),
          onError: showMessage,
        ));
  }
}
