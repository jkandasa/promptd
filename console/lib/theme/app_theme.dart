import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_dimens.dart';

/// Promptd's Material 3 theme.
///
/// The colour schemes below spell out the *full* tonal set. Earlier versions
/// listed only the nine required roles, so every `*Container` role silently
/// fell back to its base colour (`ColorScheme.secondaryContainer ?? secondary`,
/// `surfaceContainerHighest ?? surface`, …). That is what made
///   * the bottom navigation indicator a dark slate pill in light mode,
///   * every `IconButton.filledTonal` a heavy dark-slate circle,
///   * every well / chip / code block invisible (`surfaceContainerHighest`
///     resolved to plain `surface`), and
///   * `colorScheme.tertiary` unreadable in both modes.
class AppTheme {
  static const Color primary = Color(0xFF5B21B6);

  /// Dark-mode brand colour. Material 3 dark schemes use a *light* primary
  /// because the role is also used as a foreground (focused field labels,
  /// focus rings, accent icons). The old `#7C3AED` only reached 3.3:1 against
  /// the dark surface, which is why those read as muddy purple.
  static const Color primaryDark = Color(0xFFA78BFA);
  static const Color ink = Color(0xFF0F172A);
  static const Color mist = Color(0xFFF8FAFC);
  static const Color outline = Color(0xFFDDE3EC);
  static const String codeFontFamily = 'monospace';

  // ── Font ──────────────────────────────────────────────────────────────────
  // To switch the app font: change 'montserrat' to any GoogleFonts name.
  static TextStyle _font(double size, FontWeight weight, {Color? color}) =>
      GoogleFonts.montserrat(fontSize: size, fontWeight: weight, color: color);

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      // Brand
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFEDE9FE),
      onPrimaryContainer: Color(0xFF4C1D95),
      // Neutral accent
      secondary: Color(0xFF475569),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFE2E8F0),
      onSecondaryContainer: Color(0xFF334155),
      // Secondary accent — used as a *foreground* for metrics, so it has to be
      // a saturated colour, not the pale fill it used to be.
      tertiary: Color(0xFF0E7490),
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFCFFAFE),
      onTertiaryContainer: Color(0xFF083344),
      error: Color(0xFFB42318),
      onError: Colors.white,
      errorContainer: Color(0xFFFEE4E2),
      onErrorContainer: Color(0xFF7A271A),
      // Surfaces, lowest → highest elevation
      surface: Colors.white,
      onSurface: ink,
      onSurfaceVariant: Color(0xFF55617A),
      surfaceDim: Color(0xFFE9EDF3),
      surfaceBright: Colors.white,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Color(0xFFFAFBFD),
      surfaceContainer: Color(0xFFF4F6FA),
      surfaceContainerHigh: Color(0xFFEEF1F6),
      surfaceContainerHighest: Color(0xFFE9EDF4),
      outline: outline,
      outlineVariant: Color(0xFFEBEEF5),
      shadow: Color(0x140F172A),
      scrim: Color(0x660F172A),
      inverseSurface: ink,
      onInverseSurface: Colors.white,
      inversePrimary: Color(0xFFC4B5FD),
      surfaceTint: primary,
    );

    return _buildTheme(scheme);
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: primaryDark,
      onPrimary: Color(0xFF2A0F60),
      primaryContainer: Color(0xFF2E1065),
      onPrimaryContainer: Color(0xFFDDD6FE),
      secondary: Color(0xFFCBD5E1),
      onSecondary: ink,
      secondaryContainer: Color(0xFF1E293B),
      onSecondaryContainer: Color(0xFFE2E8F0),
      // A distinct hue, not another violet: trace metrics colour "LLM" with
      // primary and "Tools" with tertiary, so the two have to be told apart.
      tertiary: Color(0xFF67E8F9),
      onTertiary: Color(0xFF08333C),
      tertiaryContainer: Color(0xFF104A57),
      onTertiaryContainer: Color(0xFFA5F3FC),
      error: Color(0xFFF97066),
      onError: ink,
      errorContainer: Color(0xFF55160C),
      onErrorContainer: Color(0xFFFDA29B),
      surface: Color(0xFF0B1120),
      onSurface: Color(0xFFF8FAFC),
      onSurfaceVariant: Color(0xFF94A3B8),
      surfaceDim: Color(0xFF060B15),
      surfaceBright: Color(0xFF22304A),
      surfaceContainerLowest: Color(0xFF070D18),
      surfaceContainerLow: Color(0xFF0E1526),
      surfaceContainer: Color(0xFF121A2C),
      surfaceContainerHigh: Color(0xFF172034),
      surfaceContainerHighest: Color(0xFF1C263C),
      outline: Color(0xFF263247),
      outlineVariant: Color(0xFF182235),
      shadow: Color(0x66000000),
      scrim: Color(0x99000000),
      inverseSurface: Color(0xFFF8FAFC),
      onInverseSurface: ink,
      inversePrimary: primary,
      surfaceTint: primaryDark,
    );

    return _buildTheme(scheme);
  }

  static ThemeData _buildTheme(ColorScheme scheme) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      // Derived from _font so non-explicit text styles also pick up the font.
      fontFamily: _font(14, FontWeight.w400).fontFamily,
      scaffoldBackgroundColor: scheme.brightness == Brightness.dark
          ? const Color(0xFF020617)
          : mist,
    );

    // Type scale. The console uses four title levels, in descending order:
    //   headlineSmall — page title       (titleLarge on compact windows)
    //   titleMedium   — panel/card/dialog title
    //   titleSmall    — list row / item title
    //   labelLarge    — group label (rendered in onSurfaceVariant)
    // Secondary text takes its colour from the scheme rather than an alpha over
    // onSurface, so it is tuned per mode instead of dimmed by a fixed amount.
    final textTheme = base.textTheme.copyWith(
      displayLarge: _font(48, FontWeight.w700, color: scheme.onSurface),
      displayMedium: _font(40, FontWeight.w700, color: scheme.onSurface),
      headlineMedium: _font(28, FontWeight.w700, color: scheme.onSurface),
      headlineSmall: _font(22, FontWeight.w700, color: scheme.onSurface),
      titleLarge: _font(20, FontWeight.w700, color: scheme.onSurface),
      titleMedium: _font(16, FontWeight.w600, color: scheme.onSurface),
      titleSmall: _font(15, FontWeight.w600, color: scheme.onSurface),
      bodyLarge: _font(15, FontWeight.w500, color: scheme.onSurface),
      bodyMedium: _font(14, FontWeight.w500, color: scheme.onSurface),
      bodySmall: _font(12, FontWeight.w500, color: scheme.onSurfaceVariant),
      labelLarge: _font(14, FontWeight.w700, color: scheme.onSurface),
      labelMedium: _font(12, FontWeight.w600, color: scheme.onSurface),
      labelSmall: _font(11, FontWeight.w600, color: scheme.onSurface),
    );

    // Button text style: w500 from the same _font() so the correct variant
    // is loaded (not a copyWith over a variant-specific fontFamily string).
    final buttonTextStyle = WidgetStatePropertyAll(_font(14, FontWeight.w500));

    // One selection language for the whole console: a `primaryContainer` fill
    // with an `onPrimaryContainer` foreground. Navigation (bottom bar, rail,
    // extended rail), segmented filters, chips and selected list rows all use
    // it, so a filter looks the same whether it renders as segments on a
    // tablet or as chips on a phone.
    final selectedFill = scheme.primaryContainer;
    final selectedForeground = scheme.onPrimaryContainer;

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      appBarTheme: AppBarTheme(
        elevation: 0,
        centerTitle: false,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        height: 64,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        indicatorColor: selectedFill,
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? selectedForeground : scheme.onSurfaceVariant,
          );
        }),
        // The indicator pill and the tinted icon carry the brand cue; the label
        // stays onSurface. Violet label text was only ~3:1 on the dark surface
        // and read as muddy rather than emphasised.
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium!.copyWith(
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: Colors.transparent,
        indicatorColor: selectedFill,
        indicatorShape: const StadiumBorder(),
        selectedIconTheme: IconThemeData(size: 22, color: selectedForeground),
        unselectedIconTheme: IconThemeData(
          size: 20,
          color: scheme.onSurfaceVariant,
        ),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w500,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        selectedColor: selectedFill,
        secondarySelectedColor: selectedFill,
        checkmarkColor: selectedForeground,
        backgroundColor: scheme.surface,
        labelStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurface),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          color: selectedForeground,
        ),
        side: BorderSide(color: scheme.outline),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.pillAll),
      ),
      dialogTheme: DialogThemeData(
        titleTextStyle: textTheme.titleMedium,
        contentTextStyle: textTheme.bodyMedium,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(
        titleTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
        subtitleTextStyle: textTheme.bodySmall,
        leadingAndTrailingTextStyle: textTheme.labelMedium,
        selectedColor: selectedForeground,
        selectedTileColor: selectedFill,
        iconColor: scheme.onSurfaceVariant,
      ),
      popupMenuTheme: PopupMenuThemeData(
        textStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
        labelTextStyle: WidgetStatePropertyAll(
          textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
        ),
        iconColor: scheme.onSurfaceVariant,
        mouseCursor: WidgetStateMouseCursor.clickable,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: scheme.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.smAll,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(scheme.surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingTextStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
        ),
        dataTextStyle: textTheme.bodySmall?.copyWith(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.mdAll,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
      ),
      tooltipTheme: TooltipThemeData(
        textStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onInverseSurface,
        ),
        decoration: BoxDecoration(
          color: scheme.inverseSurface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        // Browser-like: a flat translucent wash of the brand colour, readable
        // over both surfaces. Without this, Flutter derives it from `primary`,
        // which is a light violet in dark mode and washed the text out.
        selectionColor: scheme.primary.withValues(
          alpha: scheme.brightness == Brightness.dark ? 0.32 : 0.22,
        ),
        cursorColor: scheme.primary,
        selectionHandleColor: scheme.primary,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        // M3 defaults to primaryContainer, which is the selection fill here —
        // a floating action should not read as "selected".
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        splashColor: scheme.onPrimary.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
      ),
      // Badges here carry counts (API keys per user), so the M3 default of
      // `error` red made an ordinary number look like a problem.
      badgeTheme: BadgeThemeData(
        backgroundColor: scheme.primary,
        textColor: scheme.onPrimary,
        textStyle: textTheme.labelSmall?.copyWith(color: scheme.onPrimary),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return scheme.onSurface.withValues(alpha: 0.38);
            }
            return null;
          }),
          mouseCursor: const WidgetStatePropertyAll(
            WidgetStateMouseCursor.clickable,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return scheme.outline;
        }),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          textStyle: buttonTextStyle,
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
          ),
          mouseCursor: const WidgetStatePropertyAll(
            WidgetStateMouseCursor.clickable,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          textStyle: buttonTextStyle,
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
          ),
          mouseCursor: const WidgetStatePropertyAll(
            WidgetStateMouseCursor.clickable,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          textStyle: buttonTextStyle,
          side: WidgetStatePropertyAll(BorderSide(color: scheme.outline)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
          ),
          mouseCursor: const WidgetStatePropertyAll(
            WidgetStateMouseCursor.clickable,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(_font(12, FontWeight.w500)),
          // Without these, M3 falls back to secondaryContainer/onSecondary-
          // Container, which rendered the selected segment as a dark slate
          // block next to violet chips carrying the same meaning.
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return selectedFill;
            return scheme.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return scheme.onSurface.withValues(alpha: 0.38);
            }
            if (states.contains(WidgetState.selected)) {
              return selectedForeground;
            }
            return scheme.onSurfaceVariant;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return BorderSide(color: scheme.primary);
            }
            return BorderSide(color: scheme.outline);
          }),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
          ),
          mouseCursor: const WidgetStatePropertyAll(
            WidgetStateMouseCursor.clickable,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        // Resolved per state. A flat `primary` here tinted the label of *every*
        // filled field, not just the focused one, so forms were a wall of
        // purple captions.
        floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) {
          final base = textTheme.bodyMedium!.copyWith(
            fontWeight: FontWeight.w600,
          );
          if (states.contains(WidgetState.error)) {
            return base.copyWith(color: scheme.error);
          }
          if (states.contains(WidgetState.focused)) {
            return base.copyWith(color: scheme.primary);
          }
          return base.copyWith(color: scheme.onSurfaceVariant);
        }),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.72),
        ),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        helperStyle: textTheme.bodySmall,
        errorStyle: textTheme.bodySmall?.copyWith(color: scheme.error),
        counterStyle: textTheme.bodySmall,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: scheme.primary, width: 1.4),
        ),
      ),
    );
  }
}
