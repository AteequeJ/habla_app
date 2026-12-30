import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Habla's palette: near-black surfaces, a lime accent, and pastel cards with dark text.
abstract final class AppColors {
  static const background = Color(0xFF0E0E0F);
  static const surface = Color(0xFF1B1B1D); // raised areas: sheets, bubbles
  static const surfaceHigh = Color(0xFF262628); // pills, round buttons, inputs
  static const surfaceHighest = Color(0xFF323235);
  static const outline = Color(0xFF3A3A3D);
  static const text = Color(0xFFF5F5F2);
  static const textMuted = Color(0xFF9C9CA1);
  static const lime = Color(0xFFE2F89C);
  static const ink = Color(0xFF111111); // text on lime and pastels
  static const error = Color(0xFFFF8A80);

  static const pink = Color(0xFFF9D0E3);
  static const limePastel = Color(0xFFE6F7A8);
  static const mint = Color(0xFFAEF3DE);
  static const lavender = Color(0xFFDDD8FB);
  static const peach = Color(0xFFFFD9B8);
  static const sky = Color(0xFFC8E2FF);

  static const pastels = [pink, limePastel, mint, lavender, peach, sky];

  /// The pastel at position [i] in the rotation (for things with an order, like contacts).
  static Color pastelAt(int i) => pastels[i % pastels.length];

  /// A stable pastel for an id (a scenario, a contact), so it keeps its colour between visits.
  static Color pastelFor(String key) {
    var h = 0;
    for (final c in key.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return pastels[h % pastels.length];
  }
}

class AppTheme {
  static const _radius = 28.0;

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AppColors.lime,
      onPrimary: AppColors.ink,
      primaryContainer: AppColors.lime,
      onPrimaryContainer: AppColors.ink,
      secondary: AppColors.lavender,
      onSecondary: AppColors.ink,
      secondaryContainer: AppColors.surfaceHigh,
      onSecondaryContainer: AppColors.text,
      tertiary: AppColors.pink,
      onTertiary: AppColors.ink,
      tertiaryContainer: AppColors.pink,
      onTertiaryContainer: AppColors.ink,
      error: AppColors.error,
      onError: AppColors.ink,
      surface: AppColors.background,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textMuted,
      surfaceContainerLowest: AppColors.background,
      surfaceContainerLow: Color(0xFF151516),
      surfaceContainer: AppColors.surface,
      surfaceContainerHigh: AppColors.surfaceHigh,
      surfaceContainerHighest: AppColors.surfaceHighest,
      outline: AppColors.outline,
      outlineVariant: Color(0xFF2A2A2D),
      inverseSurface: AppColors.text,
      onInverseSurface: AppColors.ink,
    );

    final base = ThemeData(colorScheme: scheme, useMaterial3: true, brightness: Brightness.dark);
    final text = GoogleFonts.outfitTextTheme(base.textTheme)
        .apply(bodyColor: AppColors.text, displayColor: AppColors.text)
        .copyWith(
          displaySmall: GoogleFonts.outfit(fontSize: 36, fontWeight: FontWeight.w600, height: 1.1),
          headlineMedium: GoogleFonts.outfit(fontSize: 30, fontWeight: FontWeight.w600, height: 1.15),
          headlineSmall: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.w600),
          titleLarge: GoogleFonts.outfit(fontSize: 21, fontWeight: FontWeight.w600),
          titleMedium: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.w600),
        );

    const stadium = StadiumBorder();
    const buttonSize = Size.fromHeight(56);
    final buttonText = GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w600);

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.lime,
          foregroundColor: AppColors.ink,
          disabledBackgroundColor: AppColors.surfaceHigh,
          disabledForegroundColor: AppColors.textMuted,
          minimumSize: buttonSize,
          shape: stadium,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surfaceHigh,
          foregroundColor: AppColors.text,
          side: BorderSide.none,
          minimumSize: buttonSize,
          shape: stadium,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.textMuted, textStyle: buttonText),
      ),
      // Round grey icon buttons, like the reference designs' header buttons.
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          backgroundColor: AppColors.surfaceHigh,
          foregroundColor: AppColors.text,
          minimumSize: const Size(48, 48),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceHigh,
        hintStyle: const TextStyle(color: AppColors.textMuted),
        labelStyle: const TextStyle(color: AppColors.textMuted),
        floatingLabelStyle: const TextStyle(color: AppColors.lime),
        contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radius),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radius),
          borderSide: const BorderSide(color: AppColors.lime, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: AppColors.outline,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surfaceHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surfaceHighest,
        contentTextStyle: text.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: AppColors.lime,
        textColor: AppColors.ink,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.lime,
        linearTrackColor: AppColors.surfaceHigh,
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.ink : AppColors.textMuted,
        ),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.outline, space: 1),
    );
  }
}
