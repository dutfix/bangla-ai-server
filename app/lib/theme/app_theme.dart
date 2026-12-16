import 'package:material_ui/material_ui.dart';

import 'hero_icons.dart';
import 'tokens.dart';

/// Colours the design system gives per theme that are not Material roles.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.dark,
    required this.buttonPrimaryBg,
    required this.buttonPrimaryText,
    required this.buttonOutlineBorder,
    required this.chipSelectedBg,
    required this.chipSelectedText,
    required this.surfaceVariant,
  });

  final bool dark;
  final Color buttonPrimaryBg;
  final Color buttonPrimaryText;
  final Color buttonOutlineBorder;
  final Color chipSelectedBg;
  final Color chipSelectedText;

  /// The M3 surfaceVariant role from the design file (disabled buttons).
  final Color surfaceVariant;

  static const light = AppColors(
    dark: false,
    buttonPrimaryBg: Tone.text,
    buttonPrimaryText: Tone.paper,
    buttonOutlineBorder: Tone.hairline2,
    chipSelectedBg: Tone.text,
    chipSelectedText: Tone.paper,
    surfaceVariant: Tone.sand,
  );

  static const darkColors = AppColors(
    dark: true,
    buttonPrimaryBg: Tone.nightText,
    buttonPrimaryText: Tone.text,
    buttonOutlineBorder: Tone.nightLine2,
    chipSelectedBg: Tone.nightText,
    chipSelectedText: Tone.text,
    surfaceVariant: Tone.night4,
  );

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ?? light;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) =>
      t < 0.5 || other is! AppColors ? this : other;
}

/// Material 3 colour roles: warm paper (light) and warm charcoal (dark).
const lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Tone.clay,
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Tone.paper3,
  onPrimaryContainer: Tone.text,
  secondary: Tone.clayBright,
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Tone.clayTint,
  onSecondaryContainer: Color(0xFF4A2414),
  tertiary: Tone.success,
  onTertiary: Color(0xFFFFFFFF),
  error: Tone.danger,
  onError: Color(0xFFFFFFFF),
  surface: Tone.paper,
  onSurface: Tone.text,
  onSurfaceVariant: Tone.text3,
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Tone.paper2,
  surfaceContainer: Color(0xFFFFFFFF),
  surfaceContainerHigh: Tone.paper3,
  surfaceContainerHighest: Tone.sand,
  inverseSurface: Tone.text,
  onInverseSurface: Tone.paper,
  inversePrimary: Tone.clayBright,
  outline: Tone.hairline2,
  outlineVariant: Tone.hairline,
  surfaceTint: Color(0x00000000),
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
);

const darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Tone.clayBright,
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Tone.nightBubble,
  onPrimaryContainer: Tone.nightText,
  secondary: Tone.clayBright,
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Tone.clayNightTint,
  onSecondaryContainer: Color(0xFFF5D9CC),
  tertiary: Color(0xFF6FBF8A),
  onTertiary: Color(0xFF0B1F12),
  error: Tone.dangerBright,
  onError: Color(0xFF2B0000),
  surface: Tone.night,
  onSurface: Tone.nightText,
  onSurfaceVariant: Tone.nightText3,
  surfaceContainerLowest: Tone.night2,
  surfaceContainerLow: Tone.night2,
  surfaceContainer: Tone.night3,
  surfaceContainerHigh: Tone.night4,
  surfaceContainerHighest: Color(0xFF45443F),
  inverseSurface: Tone.nightText,
  onInverseSurface: Tone.text,
  inversePrimary: Tone.clay,
  outline: Tone.nightLine2,
  outlineVariant: Tone.nightLine,
  surfaceTint: Color(0x00000000),
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
);

/// The interface sans at a weight, set through the variable font's weight
/// axis. Bangla falls back to Noto Sans Bengali at the same weight.
TextStyle dm(double size, double height, int weight, {double? spacing}) =>
    TextStyle(
      fontFamily: Fonts.body,
      fontFamilyFallback: Fonts.fallback,
      fontSize: size,
      height: height / size,
      fontWeight: FontWeight.values[(weight ~/ 100) - 1],
      fontVariations: [FontVariation.weight(weight.toDouble())],
      letterSpacing: spacing ?? 0,
    );

/// The book serif (replies, greetings, page titles). Bangla falls back to
/// Noto Serif Bengali, which pairs with it.
TextStyle serif(double size, double height, int weight, {double? spacing}) =>
    TextStyle(
      fontFamily: Fonts.serif,
      fontFamilyFallback: Fonts.serifFallback,
      fontSize: size,
      height: height / size,
      fontWeight: FontWeight.values[(weight ~/ 100) - 1],
      fontVariations: [FontVariation.weight(weight.toDouble())],
      letterSpacing: spacing ?? 0,
    );

/// Kept for old call sites: display titles are the serif now.
TextStyle anton(double size, double height, double spacing) =>
    serif(size, height, 400, spacing: spacing);

/// Type scale.
final appTextTheme = TextTheme(
  displaySmall: serif(32, 40, 400, spacing: -0.3), // greeting
  headlineLarge: serif(24, 30, 500, spacing: -0.2), // page titles
  headlineSmall: serif(22, 28, 500),
  titleLarge: dm(18, 24, 600),
  titleMedium: dm(15, 21, 500),
  titleSmall: dm(14, 20, 500),
  bodyLarge: dm(16, 24, 400),
  bodyMedium: dm(14, 20, 400),
  bodySmall: dm(12, 17, 400),
  labelLarge: dm(14, 18, 500),
  labelMedium: dm(12, 16, 500),
  labelSmall: dm(11, 14, 500),
);

/// Extra named styles.
abstract final class AppText {
  static final sectionTitle = dm(12, 16, 500, spacing: 0.1);
  static final buttonPrimary = dm(15, 20, 500);
  static final buttonOutline = dm(14, 20, 500);
  static final pill = dm(11, 14, 600);
  static final navLabel = dm(12, 16, 400);

  /// Assistant replies: the serif at a reading size.
  static final reply = serif(16.5, 27, 400);
  static const code = TextStyle(
    fontFamily: Fonts.mono,
    fontFamilyFallback: Fonts.fallback,
    fontSize: 13,
    height: 20 / 13,
  );
}

/// Bangla letters carry vowel signs above and below the line and joined
/// letters break apart with letter spacing, so Bangla gets roomier lines
/// and no tracking.
TextStyle? _forBangla(TextStyle? st) {
  if (st == null) return null;
  final display = st.fontFamily == Fonts.display;
  final min = display ? 1.3 : 1.45;
  return st.copyWith(
    letterSpacing: 0,
    height: (st.height ?? min) < min ? min : st.height,
  );
}

TextTheme _banglaText(TextTheme t) => t.copyWith(
  displaySmall: _forBangla(t.displaySmall),
  headlineLarge: _forBangla(t.headlineLarge),
  headlineSmall: _forBangla(t.headlineSmall),
  titleLarge: _forBangla(t.titleLarge),
  titleMedium: _forBangla(t.titleMedium),
  titleSmall: _forBangla(t.titleSmall),
  bodyLarge: _forBangla(t.bodyLarge),
  bodyMedium: _forBangla(t.bodyMedium),
  bodySmall: _forBangla(t.bodySmall),
  labelLarge: _forBangla(t.labelLarge),
  labelMedium: _forBangla(t.labelMedium),
  labelSmall: _forBangla(t.labelSmall),
);

/// Whether the UI is in Bangla.
bool isBangla(BuildContext context) =>
    Localizations.maybeLocaleOf(context)?.languageCode == 'bn';

/// Letter spacing for a UI label: none in Bangla, [v] otherwise.
double tracking(BuildContext context, double v) => isBangla(context) ? 0 : v;

/// A named style fitted to the UI language.
TextStyle fitted(BuildContext context, TextStyle st) =>
    isBangla(context) ? _forBangla(st)! : st;

ThemeData buildTheme(Brightness brightness, {bool bangla = false}) {
  final dark = brightness == Brightness.dark;
  final s = dark ? darkScheme : lightScheme;
  final app = dark ? AppColors.darkColors : AppColors.light;
  final text = (bangla ? _banglaText(appTextTheme) : appTextTheme).apply(
    bodyColor: s.onSurface,
    displayColor: s.onSurface,
  );
  RoundedRectangleBorder r(double v) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(v));

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: s,
    textTheme: text,
    fontFamily: Fonts.body,
    fontFamilyFallback: Fonts.fallback,
    scaffoldBackgroundColor: s.surface,
    canvasColor: s.surface,
    dividerColor: s.outlineVariant,
    splashFactory: NoSplash.splashFactory,
    highlightColor: s.onSurface.withValues(alpha: 0.06),
    hoverColor: s.onSurface.withValues(alpha: 0.04),
    focusColor: s.onSurface.withValues(alpha: 0.06),
    extensions: [app],
    iconTheme: IconThemeData(color: s.onSurface, size: Sizes.icon),
    dividerTheme: DividerThemeData(
      color: s.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const HeroIcon(HeroIcons.arrowLeft),
      closeButtonIconBuilder: (_) => const HeroIcon(HeroIcons.xMark),
      drawerButtonIconBuilder: (_) => const HeroIcon(HeroCustom.menu),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: s.surface,
      foregroundColor: s.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: app.buttonPrimaryBg,
        foregroundColor: app.buttonPrimaryText,
        disabledBackgroundColor: app.surfaceVariant,
        disabledForegroundColor: s.onSurfaceVariant,
        minimumSize: const Size(0, Sizes.buttonPrimaryMinHeight),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        shape: r(Radii.button),
        textStyle: AppText.buttonPrimary,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: s.onSurface,
        minimumSize: const Size(0, Sizes.buttonOutlineMinHeight),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        shape: r(Radii.button),
        side: BorderSide(color: app.buttonOutlineBorder),
        textStyle: AppText.buttonOutline,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: s.onSurface,
        textStyle: text.labelLarge,
        shape: r(Radii.button),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: s.onSurface,
        minimumSize: const Size(Sizes.touchTarget, Sizes.touchTarget),
        iconSize: Sizes.icon,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.xs),
        borderSide: BorderSide(color: s.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.xs),
        borderSide: BorderSide(color: s.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.xs),
        borderSide: BorderSide(color: dark ? Tone.nightText3 : Tone.text4),
      ),
      hintStyle: text.bodyLarge?.copyWith(color: s.onSurfaceVariant),
      helperStyle: text.bodySmall?.copyWith(color: s.onSurfaceVariant),
      helperMaxLines: 4,
      filled: true,
      fillColor: dark ? Tone.night3 : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: s.primary,
      selectionColor: s.primary.withValues(alpha: Alphas.circleActionBorder),
      selectionHandleColor: s.primary,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (st) => st.contains(WidgetState.selected) || !dark
            ? Palette.white
            : Tone.nightText2,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (st) => st.contains(WidgetState.selected)
            ? Tone.link
            : (dark ? Tone.night4 : Tone.hairline2),
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: s.primary,
      thumbColor: s.primary,
      overlayColor: Colors.transparent,
      inactiveTrackColor: s.surfaceContainerHighest,
      valueIndicatorTextStyle: text.labelLarge?.copyWith(color: s.onPrimary),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: s.primary,
      linearTrackColor: s.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(Radii.pill),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: s.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      shape: r(Radii.hero),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium?.copyWith(color: s.onSurfaceVariant),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: s.surfaceContainer,
      modalBackgroundColor: s.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: s.outline,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.hero)),
      ),
    ),
    listTileTheme: ListTileThemeData(
      shape: r(Radii.tile),
      iconColor: s.onSurfaceVariant,
      dense: true,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: s.surface,
      side: BorderSide(color: s.outlineVariant),
      shape: r(Radii.tile),
      labelStyle: text.labelLarge,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      fillColor: WidgetStateProperty.resolveWith(
        (st) => st.contains(WidgetState.selected) ? s.onSurface : null,
      ),
      checkColor: WidgetStatePropertyAll(s.surface),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: s.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      width: Layout.sidebarWidth,
      shape: const RoundedRectangleBorder(),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: s.inverseSurface,
      contentTextStyle: text.bodyMedium?.copyWith(color: s.onInverseSurface),
      actionTextColor: dark ? Tone.clay : Tone.clayBright,
      behavior: SnackBarBehavior.floating,
      shape: r(Radii.button),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: s.inverseSurface,
        borderRadius: BorderRadius.circular(Radii.xs),
      ),
      textStyle: text.bodySmall?.copyWith(color: s.onInverseSurface),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: s.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      menuPadding: const EdgeInsets.all(6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.toolTile),
        side: BorderSide(color: s.outlineVariant),
      ),
      textStyle: text.bodyMedium,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeScalePageTransitionsBuilder(),
        TargetPlatform.iOS: FadeScalePageTransitionsBuilder(),
      },
    ),
  );
}

/// 8. Opening a full screen: fade in + scale in from 0.96 (no slides, no bounce).
class FadeScalePageTransitionsBuilder extends PageTransitionsBuilder {
  const FadeScalePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOut);
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween(
          begin: Motion.screenEnterScaleFrom,
          end: 1.0,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
