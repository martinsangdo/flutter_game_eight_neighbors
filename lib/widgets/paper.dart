import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/game_models.dart';

extension PaperColors on PaperTheme {
  bool get dark => this == PaperTheme.midnight;
  Color get paper => dark
      ? const Color(0xff101e39)
      : this == PaperTheme.zen
          ? const Color(0xfffff3df)
          : const Color(0xfffff8ea);
  Color get ink => dark ? const Color(0xffffefd5) : const Color(0xff38251d);
  Color get accent => switch (this) {
        PaperTheme.zen => const Color(0xff254e79),
        PaperTheme.garden => const Color(0xff446437),
        PaperTheme.midnight => const Color(0xfff8cb7b)
      };
  ThemeData get material => ThemeData(
      colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: dark ? Brightness.dark : Brightness.light,
          surface: paper,
          primary: accent),
      scaffoldBackgroundColor: paper,
      fontFamily: 'Georgia',
      fontFamilyFallback: const ['serif']);
  SystemUiOverlayStyle get bars =>
      dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
}

class PaperScene extends StatelessWidget {
  final PaperTheme theme;
  const PaperScene(this.theme, {super.key});
  @override
  Widget build(BuildContext context) => AspectRatio(
      aspectRatio: 3.04,
      child: ClipRect(
          child: OverflowBox(
              maxHeight: double.infinity,
              alignment: Alignment(0, [-0.997, -0.003, 0.995][theme.index]),
              child: Image.asset('assets/origami.png',
                  fit: BoxFit.fitWidth, excludeFromSemantics: true))));
}
