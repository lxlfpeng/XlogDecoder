import 'package:flutter/material.dart';
import 'package:macos_ui/macos_ui.dart';

class Palette {
  const Palette(this.dark);
  final bool dark;
  static Palette of(BuildContext context) =>
      Palette(MacosTheme.brightnessOf(context) == Brightness.dark);

  Color get canvas => Color(dark ? 0xff1b1d22 : 0xffffffff);
  Color get panel => Color(dark ? 0xff24272e : 0xfff7f8fa);
  Color get field => Color(dark ? 0xff1c1f26 : 0xffffffff);
  Color get border => Color(dark ? 0xff393e48 : 0xffe1e5ec);
  Color get text => Color(dark ? 0xfff1f4fb : 0xff182132);
  Color get subtle => Color(dark ? 0xffacb5c5 : 0xff606e82);
  Color get muted => Color(dark ? 0xff929daf : 0xff768296);
  Color get accent => Color(dark ? 0xff81b6ff : 0xff1465d9);
  Color get tint => Color(dark ? 0xff223551 : 0xffe8f2ff);
  Color get danger => Color(dark ? 0xffff938c : 0xffc53733);
  Color get success => Color(dark ? 0xff60dfa7 : 0xff08774d);
  static const blue = Color(0xff146ce5);
}

class ActionButton extends StatelessWidget {
  const ActionButton(this.label,
      {super.key,
      this.icon,
      required this.onPressed,
      this.filled = false,
      this.outlined = false,
      this.color,
      this.large = false});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool filled;
  final bool outlined;
  final bool large;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final foreground =
        filled ? Colors.white : color ?? (outlined ? p.text : p.subtle);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: foreground,
        disabledForegroundColor: p.muted.withOpacity(.57),
        backgroundColor: filled
            ? Palette.blue
            : outlined
                ? p.field
                : Colors.transparent,
        visualDensity: VisualDensity.standard,
        minimumSize: Size(0, large ? 37 : 32),
        padding: EdgeInsets.symmetric(
            horizontal: large
                ? 18
                : outlined
                    ? 12
                    : 8),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: outlined ? BorderSide(color: p.border) : null,
        textStyle:
            TextStyle(fontSize: large ? 14 : 13, fontWeight: FontWeight.w500),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: large ? 17 : 16),
          const SizedBox(width: 6)
        ],
        Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
    );
  }
}
