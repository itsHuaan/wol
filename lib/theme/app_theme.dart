import 'package:material_ui/material_ui.dart';

import '../models/app_settings.dart';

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

/// Breakpoints governing responsive navigation and layout density.
abstract final class OneUiBreakpoints {
  static const double compact = 480;
  static const double tablet = 680;
  static const double desktop = 1024;
  static const double wide = 1280;
  static const double shortWindow = 480;
  static const double ultraShortWindow = 380;
}

/// Shared spacing values for clear hierarchy and comfortable touch zones.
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

/// Shared shape sizes used by app content around Material components.
abstract final class OneUiRadius {
  static const double badge = 10;
  static const double chip = 8;
  static const double input = 12;
  static const double control = 12;
  static const double card = 12;
  static const double dialog = 28;
  static const double panel = 16;
  static const double pill = 999;
}

/// Theme-aware colors retained for the app's custom content and status cues.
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

  bool get isDark =>
      ThemeData.estimateBrightnessForColor(canvas) == Brightness.dark;

  static ColorScheme scheme(Brightness brightness) => ColorScheme.fromSeed(
    seedColor: const Color(0xFF386A9A),
    brightness: brightness,
  );

  factory OneUiColors.fromScheme(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    return OneUiColors(
      canvas: scheme.surface,
      surface: scheme.surfaceContainerLow,
      surfaceVariant: scheme.surfaceContainerHighest,
      surfaceElevated: scheme.surfaceContainerHigh,
      chrome: scheme.surfaceContainer,
      divider: scheme.outlineVariant,
      border: scheme.outlineVariant,
      primary: scheme.primary,
      onPrimary: scheme.onPrimary,
      primarySoft: scheme.primaryContainer,
      success: isDark ? const Color(0xFF8FD99D) : const Color(0xFF176B35),
      successSoft: isDark ? const Color(0xFF174D2B) : const Color(0xFFD7F2DC),
      danger: scheme.error,
      dangerSoft: scheme.errorContainer,
      textPrimary: scheme.onSurface,
      textSecondary: scheme.onSurfaceVariant,
      textTertiary: scheme.onSurfaceVariant.withValues(alpha: 0.78),
      shadow: Colors.black.withValues(alpha: isDark ? 0.3 : 0.12),
      backdrop: Colors.black.withValues(alpha: isDark ? 0.6 : 0.32),
      ripple: scheme.primary.withValues(alpha: isDark ? 0.16 : 0.12),
      switchTrackOff: scheme.surfaceContainerHighest,
      switchThumb: scheme.outline,
    );
  }

  static OneUiColors get light =>
      OneUiColors.fromScheme(scheme(Brightness.light));
  static OneUiColors get dark =>
      OneUiColors.fromScheme(scheme(Brightness.dark));

  List<BoxShadow> get cardShadow => isDark
      ? const []
      : [BoxShadow(color: shadow, blurRadius: 18, offset: const Offset(0, 6))];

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

extension AppThemeModeTheme on AppThemeMode {
  ThemeMode get materialThemeMode => switch (this) {
    AppThemeMode.system => ThemeMode.system,
    AppThemeMode.dark => ThemeMode.dark,
    AppThemeMode.light => ThemeMode.light,
  };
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
    return Theme.of(context).textTheme.titleSmall!.copyWith(
      color: context.oneUi.textSecondary,
      fontWeight: FontWeight.w600,
    );
  }

  static TextStyle pageTitle(BuildContext context, {bool compact = false}) {
    return Theme.of(context).textTheme.headlineMedium!.copyWith(
      fontSize: compact ? 26 : 32,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.4,
      color: context.oneUi.textPrimary,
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
  static ThemeData light() => _buildTheme(Brightness.light);

  static ThemeData dark() => _buildTheme(Brightness.dark);

  static ThemeData fromColorScheme(ColorScheme colorScheme) =>
      _buildTheme(colorScheme.brightness, colorSchemeOverride: colorScheme);

  static ThemeData _buildTheme(
    Brightness brightness, {
    ColorScheme? colorSchemeOverride,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = colorSchemeOverride ?? OneUiColors.scheme(brightness);
    final tokens = OneUiColors.fromScheme(colorScheme);
    final baseTextTheme = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
    ).textTheme;
    final textTheme = baseTextTheme
        .apply(bodyColor: tokens.textPrimary, displayColor: tokens.textPrimary)
        .copyWith(
          headlineMedium: baseTextTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: -0.25,
          ),
          titleLarge: baseTextTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          titleMedium: baseTextTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        );
    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(OneUiRadius.control),
    );
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(OneUiRadius.input),
      borderSide: BorderSide(color: colorScheme.outlineVariant),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      canvasColor: colorScheme.surface,
      dividerColor: tokens.divider,
      splashColor: tokens.ripple,
      highlightColor: tokens.ripple.withValues(alpha: 0.08),
      extensions: [tokens],
      textTheme: textTheme,
      iconTheme: IconThemeData(color: tokens.textSecondary, size: 22),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: tokens.textPrimary,
        surfaceTintColor: colorScheme.surfaceTint,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: baseTextTheme.titleLarge?.copyWith(
          color: tokens.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        surfaceTintColor: colorScheme.surfaceTint,
        elevation: 1,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OneUiRadius.card),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainerHigh,
        surfaceTintColor: colorScheme.surfaceTint,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OneUiRadius.dialog),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colorScheme.surfaceContainer,
        surfaceTintColor: colorScheme.surfaceTint,
        elevation: 3,
        shadowColor: tokens.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(OneUiRadius.control),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: colorScheme.surfaceContainer,
        elevation: 0,
        indicatorColor: colorScheme.secondaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colorScheme.surface,
        elevation: 0,
        useIndicator: true,
        indicatorColor: colorScheme.secondaryContainer,
        minWidth: 80,
        minExtendedWidth: 232,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: controlShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: controlShape,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: controlShape,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: fieldBorder,
        enabledBorder: fieldBorder,
        focusedBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: fieldBorder.copyWith(
          borderSide: BorderSide(color: colorScheme.error, width: 2),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStateProperty.all(const Size(48, 44)),
          shape: WidgetStateProperty.all(controlShape),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        surfaceTintColor: colorScheme.surfaceTint,
        elevation: 4,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(OneUiRadius.dialog),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colorScheme.inverseSurface,
          borderRadius: BorderRadius.circular(OneUiRadius.control),
        ),
        textStyle: TextStyle(
          color: colorScheme.onInverseSurface,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: colorScheme.primary.withValues(alpha: 0.28),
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
