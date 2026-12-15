import 'package:material_ui/material_ui.dart';

/// Legacy tokens retained for compatibility while widgets migrate to
/// [OneUiColors] via `context.oneUi`.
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

/// Breakpoints governing responsive One UI navigation and layout density.
abstract final class OneUiBreakpoints {
  static const double compact = 480;
  static const double tablet = 680;
  static const double desktop = 1024;
  static const double wide = 1280;
  static const double shortWindow = 480;
  static const double ultraShortWindow = 380;
}

/// Spacing scale tuned for spacious One UI rhythm and comfortable touch zones.
abstract final class OneUiSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double pageMaxWidth = 1440;
  static const double formMaxWidth = 720;
  static const double discoverMaxWidth = 860;
}

/// Rounded surface radii characteristic of Samsung One UI.
abstract final class OneUiRadius {
  static const double badge = 10;
  static const double chip = 14;
  static const double input = 16;
  static const double control = 18;
  static const double card = 24;
  static const double dialog = 28;
  static const double panel = 28;
  static const double pill = 999;
}

/// Theme-aware color tokens for Samsung One UI light and dark appearances.
@immutable
class OneUiColors extends ThemeExtension<OneUiColors> {
  const OneUiColors({
    required this.canvas,
    required this.surface,
    required this.surfaceVariant,
    required this.surfaceElevated,
    required this.chrome,
    required this.divider,
    required this.border,
    required this.primary,
    required this.onPrimary,
    required this.primarySoft,
    required this.success,
    required this.successSoft,
    required this.danger,
    required this.dangerSoft,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.shadow,
    required this.backdrop,
    required this.ripple,
    required this.switchTrackOff,
    required this.switchThumb,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceVariant;
  final Color surfaceElevated;
  final Color chrome;
  final Color divider;
  final Color border;
  final Color primary;
  final Color onPrimary;
  final Color primarySoft;
  final Color success;
  final Color successSoft;
  final Color danger;
  final Color dangerSoft;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color shadow;
  final Color backdrop;
  final Color ripple;
  final Color switchTrackOff;
  final Color switchThumb;

  bool get isDark => ThemeData.estimateBrightnessForColor(canvas) == Brightness.dark;

  static const OneUiColors light = OneUiColors(
    canvas: Color(0xFFF2F3F7),
    surface: Color(0xFFFFFFFF),
    surfaceVariant: Color(0xFFEAECEF),
    surfaceElevated: Color(0xFFFFFFFF),
    chrome: Color(0xFFF2F3F7),
    divider: Color(0xFFE2E4EA),
    border: Color(0xFFDADDE5),
    primary: Color(0xFF0381FE),
    onPrimary: Color(0xFFFFFFFF),
    primarySoft: Color(0x1A0381FE),
    success: Color(0xFF159B63),
    successSoft: Color(0x1A159B63),
    danger: Color(0xFFD9383A),
    dangerSoft: Color(0x1AD9383A),
    textPrimary: Color(0xFF141519),
    textSecondary: Color(0xFF565963),
    textTertiary: Color(0xFF777B86),
    shadow: Color(0x12000000),
    backdrop: Color(0x66000000),
    ripple: Color(0x140381FE),
    switchTrackOff: Color(0xFFC5C9D3),
    switchThumb: Color(0xFFFFFFFF),
  );

  static const OneUiColors dark = OneUiColors(
    canvas: Color(0xFF010101),
    surface: Color(0xFF17171A),
    surfaceVariant: Color(0xFF232328),
    surfaceElevated: Color(0xFF1F1F24),
    chrome: Color(0xFF0B0B0D),
    divider: Color(0xFF2B2B31),
    border: Color(0xFF2F2F36),
    primary: Color(0xFF3E91FF),
    onPrimary: Color(0xFFFFFFFF),
    primarySoft: Color(0x263E91FF),
    success: Color(0xFF2ED48A),
    successSoft: Color(0x222ED48A),
    danger: Color(0xFFF25C5E),
    dangerSoft: Color(0x24F25C5E),
    textPrimary: Color(0xFFFAFAFC),
    textSecondary: Color(0xFFA7A9B2),
    textTertiary: Color(0xFF7F828E),
    shadow: Color(0x55000000),
    backdrop: Color(0x99000000),
    ripple: Color(0x223E91FF),
    switchTrackOff: Color(0xFF474852),
    switchThumb: Color(0xFFFAFAFC),
  );

  List<BoxShadow> get cardShadow => isDark
      ? const []
      : [
          BoxShadow(
            color: shadow,
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ];

  List<BoxShadow> get floatingShadow => [
        BoxShadow(
          color: isDark ? const Color(0x88000000) : const Color(0x22000000),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ];

  @override
  OneUiColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceVariant,
    Color? surfaceElevated,
    Color? chrome,
    Color? divider,
    Color? border,
    Color? primary,
    Color? onPrimary,
    Color? primarySoft,
    Color? success,
    Color? successSoft,
    Color? danger,
    Color? dangerSoft,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? shadow,
    Color? backdrop,
    Color? ripple,
    Color? switchTrackOff,
    Color? switchThumb,
  }) {
    return OneUiColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceVariant: surfaceVariant ?? this.surfaceVariant,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      chrome: chrome ?? this.chrome,
      divider: divider ?? this.divider,
      border: border ?? this.border,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      primarySoft: primarySoft ?? this.primarySoft,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      shadow: shadow ?? this.shadow,
      backdrop: backdrop ?? this.backdrop,
      ripple: ripple ?? this.ripple,
      switchTrackOff: switchTrackOff ?? this.switchTrackOff,
      switchThumb: switchThumb ?? this.switchThumb,
    );
  }

  @override
  OneUiColors lerp(ThemeExtension<OneUiColors>? other, double t) {
    if (other is! OneUiColors) return this;
    return OneUiColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceVariant: Color.lerp(surfaceVariant, other.surfaceVariant, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      chrome: Color.lerp(chrome, other.chrome, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      border: Color.lerp(border, other.border, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      backdrop: Color.lerp(backdrop, other.backdrop, t)!,
      ripple: Color.lerp(ripple, other.ripple, t)!,
      switchTrackOff: Color.lerp(switchTrackOff, other.switchTrackOff, t)!,
      switchThumb: Color.lerp(switchThumb, other.switchThumb, t)!,
    );
  }
}

extension OneUiThemeContext on BuildContext {
  OneUiColors get oneUi =>
      Theme.of(this).extension<OneUiColors>() ?? OneUiColors.dark;

  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}

abstract final class AppTypography {
  static const String sansFamily = 'sans-serif';
  static const String monoFamily = 'monospace';

  static const TextStyle eyebrow = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.6,
    color: AppColors.ash400,
    height: 1.25,
  );

  static TextStyle sectionLabel(BuildContext context) {
    return TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.25,
      color: context.oneUi.textSecondary,
      height: 1.3,
    );
  }

  static TextStyle pageTitle(BuildContext context, {bool compact = false}) {
    return TextStyle(
      fontSize: compact ? 26 : 32,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.6,
      color: context.oneUi.textPrimary,
      height: 1.15,
    );
  }

  static TextStyle mono({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w500,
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
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }
}

abstract final class AppTheme {
  static ThemeData light() => _buildTheme(Brightness.light, OneUiColors.light);

  static ThemeData dark() => _buildTheme(Brightness.dark, OneUiColors.dark);

  static ThemeData _buildTheme(Brightness brightness, OneUiColors tokens) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: tokens.primary,
      onPrimary: tokens.onPrimary,
      secondary: tokens.surfaceVariant,
      onSecondary: tokens.textPrimary,
      error: tokens.danger,
      onError: Colors.white,
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
    );

    final baseTextTheme = isDark
        ? ThemeData.dark(useMaterial3: true).textTheme
        : ThemeData.light(useMaterial3: true).textTheme;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.canvas,
      canvasColor: tokens.surface,
      dividerColor: tokens.divider,
      splashColor: tokens.ripple,
      highlightColor: tokens.ripple.withValues(alpha: 0.08),
      extensions: [tokens],
      textTheme: baseTextTheme.apply(
        bodyColor: tokens.textPrimary,
        displayColor: tokens.textPrimary,
      ),
      iconTheme: IconThemeData(color: tokens.textSecondary, size: 22),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.canvas,
        foregroundColor: tokens.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: tokens.textPrimary,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OneUiRadius.card),
          side: isDark ? BorderSide(color: tokens.border) : BorderSide.none,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OneUiRadius.dialog),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: tokens.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 8 : 10,
        shadowColor: tokens.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: isDark ? BorderSide(color: tokens.border) : BorderSide.none,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.divider,
        thickness: 1,
        space: 1,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2C2C33) : const Color(0xFF1F2128),
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: tokens.primary.withValues(alpha: 0.28),
        cursorColor: tokens.primary,
        selectionHandleColor: tokens.primary,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: WidgetStateProperty.all(6),
        radius: const Radius.circular(OneUiRadius.pill),
        thumbColor: WidgetStateProperty.all(
          tokens.textTertiary.withValues(alpha: isDark ? 0.45 : 0.35),
        ),
      ),
    );
  }
}
