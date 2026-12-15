import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/appearance.dart';
import '../controllers/xlog_controller.dart';

class DropPanel extends GetView<XlogController> {
  const DropPanel(
      {super.key,
      required this.dragging,
      required this.condensed,
      required this.height});
  final bool dragging;
  final bool condensed;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final small = height < 240;
    final title = Text(
        dragging
            ? '松开以添加日志'
            : condensed
                ? '继续拖入文件或文件夹'
                : '拖入日志文件或文件夹',
        style: TextStyle(
            fontSize: condensed ? 15 : 19,
            fontWeight: FontWeight.w600,
            color: dragging ? p.accent : p.text));
    final hint = Text('支持批量解码 .xlog 文件',
        style: TextStyle(fontSize: 13, color: p.subtle));
    final actions = Row(mainAxisSize: MainAxisSize.min, children: [
      ActionButton('选择文件',
          icon: CupertinoIcons.doc_text,
          filled: true,
          large: !condensed,
          onPressed: controller.pickFiles),
      const SizedBox(width: 12),
      ActionButton('选择文件夹',
          icon: CupertinoIcons.folder,
          outlined: true,
          large: !condensed,
          onPressed: controller.pickFolder),
    ]);
    final illustration = CustomPaint(
      size: const Size(164, 100) *
          (condensed
              ? .58
              : small
                  ? .67
                  : 1),
      painter: const _FolderPainter(),
    );
    return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
            onTap: controller.pickFiles,
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              height: condensed ? 96 : height,
              width: double.infinity,
              decoration: BoxDecoration(
                color: dragging
                    ? p.tint
                    : p.dark
                        ? const Color(0xff1e2839)
                        : const Color(0xfff3f8ff),
                borderRadius: BorderRadius.circular(15),
              ),
              child: CustomPaint(
                painter: _DropOutline(
                    dragging
                        ? p.accent
                        : p.dark
                            ? const Color(0xff42699d)
                            : const Color(0xffa2c6fa),
                    dragging),
                child: condensed
                    ? Padding(
                        padding: const EdgeInsets.only(left: 8, right: 22),
                        child: Row(children: [
                          illustration,
                          Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                title,
                                const SizedBox(height: 5),
                                hint
                              ]),
                          const Spacer(),
                          actions,
                        ]),
                      )
                    : Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            illustration,
                            SizedBox(height: small ? 4 : 10),
                            title,
                            const SizedBox(height: 6),
                            hint,
                            SizedBox(height: small ? 12 : 19),
                            actions,
                          ]),
                        ),
                      ),
              ),
            )));
  }
}

class _DropOutline extends CustomPainter {
  const _DropOutline(this.color, this.active);
  final Color color;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(1), const Radius.circular(14));
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = active ? 2 : 1.25
      ..color = color;
    if (active) {
      canvas.drawRRect(rect, stroke);
      return;
    }
    final outline = (Path()..addRRect(rect)).computeMetrics().first;
    for (var start = 0.0; start < outline.length; start += 11) {
      canvas.drawPath(outline.extractPath(start, start + 6), stroke);
    }
  }

  @override
  bool shouldRepaint(_DropOutline oldDelegate) =>
      oldDelegate.color != color || oldDelegate.active != active;
}

// Draw the document and folded folder at the display's native resolution.
class _FolderPainter extends CustomPainter {
  const _FolderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 164);
    final paint = Paint();
    void fill(Path path, Color from, Color to) {
      paint.shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [from, to]).createShader(path.getBounds());
      canvas.drawPath(path, paint);
      paint.shader = null;
    }

    for (final pos in const [
      Offset(18, 47),
      Offset(135, 16),
      Offset(149, 62)
    ]) {
      paint
        ..color = const Color(0xff83b5ff)
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
          pos - const Offset(0, 3.2), pos + const Offset(0, 3.2), paint);
      canvas.drawLine(
          pos - const Offset(3.2, 0), pos + const Offset(3.2, 0), paint);
    }
    for (final pos in const [Offset(37, 13), Offset(147, 38), Offset(24, 75)]) {
      canvas.drawCircle(pos, 2, paint..color = const Color(0xffaecfff));
    }
    final back = Path()
      ..moveTo(37, 77)
      ..lineTo(34, 29)
      ..quadraticBezierTo(34, 21, 42, 21)
      ..lineTo(64, 21)
      ..lineTo(75, 30)
      ..lineTo(120, 30)
      ..quadraticBezierTo(127, 30, 127, 38)
      ..lineTo(124, 82)
      ..lineTo(40, 82)
      ..close();
    canvas.drawShadow(back, const Color(0x661456bc), 9, false);
    fill(back, const Color(0xff6baeff), const Color(0xff2561d8));
    canvas.save();
    canvas.translate(86, 42);
    canvas.rotate(-math.pi / 18);
    final sheet = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-29, -34, 58, 70), const Radius.circular(6));
    canvas.drawRRect(sheet.inflate(1), paint..color = const Color(0xffbdd9ff));
    canvas.drawRRect(sheet, paint..color = Colors.white);
    for (var i = 0; i < 4; i++) {
      paint
        ..color = i == 0 ? const Color(0xff75aaff) : const Color(0xffccdefa)
        ..strokeWidth = 3;
      canvas.drawLine(Offset(-18, -22 + i * 8),
          Offset(i == 0 ? 0 : 18, -22 + i * 8), paint);
    }
    canvas.restore();
    final front = Path()
      ..moveTo(36, 46)
      ..quadraticBezierTo(35, 40, 42, 40)
      ..lineTo(70, 40)
      ..quadraticBezierTo(74, 40, 77, 43)
      ..lineTo(81, 46)
      ..lineTo(126, 46)
      ..quadraticBezierTo(133, 46, 132, 53)
      ..lineTo(127, 82)
      ..quadraticBezierTo(126, 89, 119, 89)
      ..lineTo(49, 89)
      ..quadraticBezierTo(41, 89, 40, 81)
      ..close();
    fill(front, const Color(0xff89cbff), const Color(0xff277cfa));
    canvas.drawPath(
        front,
        Paint()
          ..color = const Color(0x88ffffff)
          ..style = PaintingStyle.stroke);
    final arrow = Path()
      ..moveTo(83, 54)
      ..lineTo(83, 74)
      ..moveTo(74, 65)
      ..lineTo(83, 74)
      ..lineTo(92, 65);
    canvas.drawPath(
        arrow,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 4
          ..color = Colors.white);
  }

  @override
  bool shouldRepaint(_FolderPainter oldDelegate) => false;
}
