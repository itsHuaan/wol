import 'package:material_ui/material_ui.dart';

/// Design tokens replicated directly from docs/wol-client/src/index.css.
abstract final class AppColors {
  static const Color graphite950 = Color(0xFF111319);
  static const Color graphite900 = Color(0xFF171A21);
  static const Color graphite850 = Color(0xFF1E222B);
  static const Color graphite800 = Color(0xFF262B35);
  static const Color graphite700 = Color(0xFF353C4A);
  static const Color graphite600 = Color(0xFF4A5265);

  static const Color ash500 = Color(0xFF737B8C);
  static const Color ash400 = Color(0xFF8B93A6);
  static const Color ash300 = Color(0xFFAAB1BF);
  static const Color frost = Color(0xFFE9EBF1);

  static const Color busbar600 = Color(0xFF0891B2);
  static const Color busbar500 = Color(0xFF06B6D4);
  static const Color busbar400 = Color(0xFF22D3EE);

  static const Color phosphor = Color(0xFF3EDC84);
  static const Color alarm500 = Color(0xFFE5484D);
  static const Color alarm400 = Color(0xFFF26B6F);
}

abstract final class AppTypography {
  static const String sansFamily = 'Archivo';
  static const String monoFamily = 'IBM Plex Mono';

  static const TextStyle eyebrow = TextStyle(
    fontFamily: monoFamily,
    fontFamilyFallback: ['monospace'],
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 1.98, // 0.18em at 11px
    color: AppColors.ash400,
    height: 1.2,
  );

  static TextStyle mono({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w400,
    Color color = AppColors.frost,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: monoFamily,
      fontFamilyFallback: const ['monospace'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextStyle sans({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color color = AppColors.frost,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: sansFamily,
      fontFamilyFallback: const ['sans-serif'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }
}

abstract final class AppTheme {
  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: AppColors.busbar500,
      onPrimary: AppColors.graphite950,
      secondary: AppColors.graphite800,
      onSecondary: AppColors.frost,
      error: AppColors.alarm500,
      onError: Colors.white,
      surface: AppColors.graphite900,
      onSurface: AppColors.frost,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.graphite950,
      canvasColor: AppColors.graphite900,
      fontFamily: AppTypography.sansFamily,
      fontFamilyFallback: const ['sans-serif'],
      textSelectionTheme: const TextSelectionThemeData(
        selectionColor: AppColors.busbar500,
        cursorColor: AppColors.busbar500,
        selectionHandleColor: AppColors.busbar500,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.all(4),
        radius: const Radius.circular(2),
        thumbColor: WidgetStateProperty.all(AppColors.graphite700),
      ),
      dividerColor: AppColors.graphite800,
    );
  }
}
