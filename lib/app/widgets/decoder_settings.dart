import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:macos_ui/macos_ui.dart';

import '../../core/appearance.dart';
import '../../services/xlog_decoder_service.dart';
import '../controllers/xlog_controller.dart';
import 'feedback.dart';

class DecoderSettings extends GetView<XlogController> {
  const DecoderSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Row(children: [
      Obx(() => MacosCheckbox(
            value: controller.encrypted,
            onChanged: controller.setEncryption,
          )),
      const SizedBox(width: 7),
      GestureDetector(
        onTap: () => controller.setEncryption(!controller.encrypted),
        child:
            const Text('加密日志', style: TextStyle(fontWeight: FontWeight.w500)),
      ),
      const SizedBox(width: 18),
      const Expanded(child: _PrivateKeyField()),
      const SizedBox(width: 8),
      ActionButton('生成密钥', color: p.accent, icon: CupertinoIcons.wand_stars,
          onPressed: () async {
        final key = await controller.generateKey();
        if (context.mounted && key != null) {
          showInfo(context, '请妥善保管生成的私钥', key,
              confirm: '复制', onConfirm: () => copyText(key));
        }
      }),
    ]);
  }
}

class _PrivateKeyField extends StatefulWidget {
  const _PrivateKeyField();

  @override
  State<_PrivateKeyField> createState() => _PrivateKeyFieldState();
}

class _PrivateKeyFieldState extends State<_PrivateKeyField> {
  final _text = TextEditingController();
  final _controller = Get.find<XlogController>();
  bool _edited = false;

  @override
  void initState() {
    super.initState();
    _controller.ready.then((_) {
      if (mounted && !_edited) _text.text = _controller.privateKey;
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return MacosTextField(
      controller: _text,
      obscureText: true,
      autocorrect: false,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      prefix: Padding(
          padding: const EdgeInsets.only(left: 11),
          child: Icon(CupertinoIcons.lock, size: 16, color: p.muted)),
      placeholder: '输入 64 位十六进制私钥',
      placeholderStyle: TextStyle(color: p.muted, fontSize: 13),
      style: TextStyle(color: p.text, fontSize: 13),
      decoration: BoxDecoration(
          color: p.field,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.border)),
      suffix: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _text,
        builder: (_, value, __) {
          final key = value.text.trim();
          if (key.isEmpty) return const SizedBox.shrink();
          final valid = XlogDecoderService.isValidKey(key);
          return Padding(
              padding: const EdgeInsets.only(right: 10),
              child: MacosTooltip(
                  message: valid ? '私钥格式正确' : '私钥必须是 64 位十六进制字符',
                  child: Icon(
                      valid
                          ? CupertinoIcons.checkmark_circle
                          : CupertinoIcons.exclamationmark_circle,
                      size: 16,
                      color: valid ? p.success : p.danger)));
        },
      ),
      onChanged: (value) {
        _edited = true;
        _controller.setPrivateKey(value);
      },
    );
  }
}
