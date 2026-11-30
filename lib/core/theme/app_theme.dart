import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';

/// Farmly palette. Read it with `context.farm`.
@immutable
class FarmColors extends ThemeExtension<FarmColors> {
  const FarmColors({
    required this.bg,
    required this.surface,
    required this.surfaceMuted,
    required this.chip,
    required this.ink,
    required this.inkSoft,
    required this.muted,
    required this.faint,
    required this.primary,
    required this.primaryDeep,
    required this.primarySoft,
    required this.primaryInk,
    required this.iconBox,
    required this.track,
    required this.danger,
    required this.dangerSoft,
    required this.pest,
    required this.pestSoft,
    required this.leaf,
    required this.leafSoft,
    required this.water,
    required this.waterSoft,
    required this.sky,
    required this.amber,
    required this.shadow,
    required this.skyTop,
    required this.sageBottom,
  });

  final Color bg;
  final Color surface;
  final Color surfaceMuted;
  final Color chip;
  final Color ink;
  final Color inkSoft;
  final Color muted;
  final Color faint;
  final Color primary;
  final Color primaryDeep;
  final Color primarySoft;
  final Color primaryInk;
  final Color iconBox;
  final Color track;
  final Color danger;
  final Color dangerSoft;
  final Color pest;
  final Color pestSoft;
  final Color leaf;
  final Color leafSoft;
  final Color water;
  final Color waterSoft;
  final Color sky;
  final Color amber;
  final Color shadow;
  final Color skyTop;
  final Color sageBottom;

  static const light = FarmColors(
    bg: Color(0xFFF4F1E8),
    surface: Color(0xFFFFFDF8),
    surfaceMuted: Color(0xFFF7F8F4),
    chip: Color(0xFFEBE9E0),
    ink: Color(0xFF17191A),
    inkSoft: Color(0xFF3E433D),
    muted: Color(0xFF8A877E),
    faint: Color(0xFFC9C8C0),
    primary: Color(0xFF256C45),
    primaryDeep: Color(0xFF12573D),
    primarySoft: Color(0xFFDDEBDA),
    primaryInk: Color(0xFF3F5E48),
    iconBox: Color(0xFFEBEFE9),
    track: Color(0xFFE4E3DD),
    danger: Color(0xFFC94F59),
    dangerSoft: Color(0xFFFCE0DE),
    pest: Color(0xFFD9534F),
    pestSoft: Color(0xFFFBE3E1),
    leaf: Color(0xFFCF9A1E),
    leafSoft: Color(0xFFFBF0D3),
    water: Color(0xFF7468C8),
    waterSoft: Color(0xFFECE9FA),
    sky: Color(0xFF5A8FE0),
    amber: Color(0xFFE0B23C),
    shadow: Color(0x1A1E2A1F),
    skyTop: Color(0xFFE2ECEF),
    sageBottom: Color(0xFFDEE6D0),
  );

  static const dark = FarmColors(
    bg: Color(0xFF0F1411),
    surface: Color(0xFF19211C),
    surfaceMuted: Color(0xFF1E2721),
    chip: Color(0xFF253029),
    ink: Color(0xFFEEF2EC),
    inkSoft: Color(0xFFC9D1C8),
    muted: Color(0xFF8E988F),
    faint: Color(0xFF46504A),
    primary: Color(0xFF3B9A64),
    primaryDeep: Color(0xFF58B07E),
    primarySoft: Color(0xFF203629),
    primaryInk: Color(0xFFA8D6B6),
    iconBox: Color(0xFF243029),
    track: Color(0xFF2C3530),
    danger: Color(0xFFE5737C),
    dangerSoft: Color(0xFF3A2326),
    pest: Color(0xFFE5736F),
    pestSoft: Color(0xFF3A2523),
    leaf: Color(0xFFE2B547),
    leafSoft: Color(0xFF3A3220),
    water: Color(0xFF9D93E6),
    waterSoft: Color(0xFF2A2740),
    sky: Color(0xFF7FA8EA),
    amber: Color(0xFFE8C063),
    shadow: Color(0x66000000),
    skyTop: Color(0xFF16201F),
    sageBottom: Color(0xFF151B14),
  );

  @override
  FarmColors copyWith() => this;

  @override
  FarmColors lerp(ThemeExtension<FarmColors>? other, double t) {
    if (other is! FarmColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return FarmColors(
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      surfaceMuted: l(surfaceMuted, other.surfaceMuted),
      chip: l(chip, other.chip),
      ink: l(ink, other.ink),
      inkSoft: l(inkSoft, other.inkSoft),
      muted: l(muted, other.muted),
      faint: l(faint, other.faint),
      primary: l(primary, other.primary),
      primaryDeep: l(primaryDeep, other.primaryDeep),
      primarySoft: l(primarySoft, other.primarySoft),
      primaryInk: l(primaryInk, other.primaryInk),
      iconBox: l(iconBox, other.iconBox),
      track: l(track, other.track),
      danger: l(danger, other.danger),
      dangerSoft: l(dangerSoft, other.dangerSoft),
      pest: l(pest, other.pest),
      pestSoft: l(pestSoft, other.pestSoft),
      leaf: l(leaf, other.leaf),
      leafSoft: l(leafSoft, other.leafSoft),
      water: l(water, other.water),
      waterSoft: l(waterSoft, other.waterSoft),
      sky: l(sky, other.sky),
      amber: l(amber, other.amber),
      shadow: l(shadow, other.shadow),
      skyTop: l(skyTop, other.skyTop),
      sageBottom: l(sageBottom, other.sageBottom),
    );
  }
}

extension FarmContext on BuildContext {
  FarmColors get farm => Theme.of(this).extension<FarmColors>() ?? FarmColors.light;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

/// Typography: Plus Jakarta Sans, sized with ScreenUtil against a 390x844 design.
abstract final class AppText {
  /// Tests turn this off so no font is fetched.
  static bool useGoogleFonts = true;

  static TextStyle style(double size,
      {FontWeight weight = FontWeight.w500,
      Color? color,
      double height = 1.25,
      double letterSpacing = -0.1}) {
    final base = TextStyle(
      fontSize: size.sp,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
    return useGoogleFonts ? GoogleFonts.plusJakartaSans(textStyle: base) : base;
  }
}

abstract final class AppTheme {
  static ThemeData get light => _build(Brightness.light, FarmColors.light);
  static ThemeData get dark => _build(Brightness.dark, FarmColors.dark);

  static ThemeData _build(Brightness b, FarmColors c) {
    final scheme = ColorScheme.fromSeed(
      seedColor: c.primary,
      brightness: b,
      primary: c.primary,
      surface: c.surface,
      error: c.danger,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.bg,
      splashFactory: InkSparkle.splashFactory,
      fontFamily: AppText.useGoogleFonts ? GoogleFonts.plusJakartaSans().fontFamily : null,
      extensions: [c],
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}
