import 'package:material_ui/material_ui.dart';

import 'hero_icons.dart';
import 'tokens.dart';

/// The Lumen colour roles (spec 1.1) for one theme, plus the older roles
/// some widgets read. Lerps, so a theme change fades over Motion.theme.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.dark,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.surface3,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.text2,
    required this.text3,
    required this.accent,
    required this.accentHover,
    required this.accentPressed,
    required this.accentSoft,
    required this.onAccent,
    required this.success,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.overlay,
    required this.codeBg,
  });

  final bool dark;
  final Color bg;
  final Color surface;
  final Color surface2;
  final Color surface3;
  final Color border;
  final Color borderStrong;
  final Color text;
  final Color text2;
  final Color text3;
  final Color accent;
  final Color accentHover;
  final Color accentPressed;
  final Color accentSoft;
  final Color onAccent;
  final Color success;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color overlay;
  final Color codeBg;

  // Older role names.
  Color get buttonPrimaryBg => accent;
  Color get buttonPrimaryText => onAccent;
  Color get buttonOutlineBorder => border;
  Color get chipSelectedBg => accentSoft;
  Color get chipSelectedText => accent;
  Color get surfaceVariant => surface3;

  /// Shadows in light mode; none in dark (a border-strong line instead).
  List<BoxShadow> shadow(List<BoxShadow> s) => dark ? const [] : s;

  /// The border a raised surface gets: border-strong in dark, [light] else.
  Border? raisedBorder({Color? light}) => dark
      ? Border.all(color: borderStrong)
      : (light == null ? null : Border.all(color: light));

  LinearGradient get logoGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accent, accentHover],
  );

  static const light = AppColors(
    dark: false,
    bg: LumenLight.bg,
    surface: LumenLight.surface,
    surface2: LumenLight.surface2,
    surface3: LumenLight.surface3,
    border: LumenLight.border,
    borderStrong: LumenLight.borderStrong,
    text: LumenLight.text,
    text2: LumenLight.text2,
    text3: LumenLight.text3,
    accent: LumenLight.accent,
    accentHover: LumenLight.accentHover,
    accentPressed: LumenLight.accentPressed,
    accentSoft: LumenLight.accentSoft,
    onAccent: LumenLight.onAccent,
    success: LumenLight.success,
    warning: LumenLight.warning,
    warningSoft: LumenLight.warningSoft,
    danger: LumenLight.danger,
    dangerSoft: LumenLight.dangerSoft,
    overlay: LumenLight.overlay,
    codeBg: LumenLight.codeBg,
  );

  static const darkColors = AppColors(
    dark: true,
    bg: LumenDark.bg,
    surface: LumenDark.surface,
    surface2: LumenDark.surface2,
    surface3: LumenDark.surface3,
    border: LumenDark.border,
    borderStrong: LumenDark.borderStrong,
    text: LumenDark.text,
    text2: LumenDark.text2,
    text3: LumenDark.text3,
    accent: LumenDark.accent,
    accentHover: LumenDark.accentHover,
    accentPressed: LumenDark.accentPressed,
    accentSoft: LumenDark.accentSoft,
    onAccent: LumenDark.onAccent,
    success: LumenDark.success,
    warning: LumenDark.warning,
    warningSoft: LumenDark.warningSoft,
    danger: LumenDark.danger,
    dangerSoft: LumenDark.dangerSoft,
    overlay: LumenDark.overlay,
    codeBg: LumenDark.codeBg,
  );

  /// This palette with another accent swatch (Settings > Accent colour).
  AppColors withAccent(int index) {
    if (index <= 0) return this;
    final list = dark ? AccentSwatches.dark : AccentSwatches.light;
    final a = list[index.clamp(0, list.length - 1)];
    final hsl = HSLColor.fromColor(a);
    return copyWith(
      accent: a,
      accentHover: hsl
          .withLightness((hsl.lightness + (dark ? 0.05 : -0.05)).clamp(0, 1))
          .toColor(),
      accentPressed: hsl
          .withLightness((hsl.lightness + (dark ? -0.05 : -0.10)).clamp(0, 1))
          .toColor(),
      accentSoft: Color.alphaBlend(
        a.withValues(alpha: dark ? 0.22 : 0.12),
        dark ? LumenDark.surface : LumenLight.surface,
      ),
    );
  }

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ?? light;

  @override
  AppColors copyWith({
    Color? accent,
    Color? accentHover,
    Color? accentPressed,
    Color? accentSoft,
  }) => AppColors(
    dark: dark,
    bg: bg,
    surface: surface,
    surface2: surface2,
    surface3: surface3,
    border: border,
    borderStrong: borderStrong,
    text: text,
    text2: text2,
    text3: text3,
    accent: accent ?? this.accent,
    accentHover: accentHover ?? this.accentHover,
    accentPressed: accentPressed ?? this.accentPressed,
    accentSoft: accentSoft ?? this.accentSoft,
    onAccent: onAccent,
    success: success,
    warning: warning,
    warningSoft: warningSoft,
    danger: danger,
    dangerSoft: dangerSoft,
    overlay: overlay,
    codeBg: codeBg,
  );

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      dark: t < 0.5 ? dark : other.dark,
      bg: c(bg, other.bg),
      surface: c(surface, other.surface),
      surface2: c(surface2, other.surface2),
      surface3: c(surface3, other.surface3),
      border: c(border, other.border),
      borderStrong: c(borderStrong, other.borderStrong),
      text: c(text, other.text),
      text2: c(text2, other.text2),
      text3: c(text3, other.text3),
      accent: c(accent, other.accent),
      accentHover: c(accentHover, other.accentHover),
      accentPressed: c(accentPressed, other.accentPressed),
      accentSoft: c(accentSoft, other.accentSoft),
      onAccent: c(onAccent, other.onAccent),
      success: c(success, other.success),
      warning: c(warning, other.warning),
      warningSoft: c(warningSoft, other.warningSoft),
      danger: c(danger, other.danger),
      dangerSoft: c(dangerSoft, other.dangerSoft),
      overlay: c(overlay, other.overlay),
      codeBg: c(codeBg, other.codeBg),
    );
  }
}

/// Material 3 colour roles built from a Lumen palette.
ColorScheme schemeOf(AppColors c) => ColorScheme(
  brightness: c.dark ? Brightness.dark : Brightness.light,
  primary: c.accent,
  onPrimary: c.onAccent,
  primaryContainer: c.accentSoft,
  onPrimaryContainer: c.text,
  secondary: c.accentHover,
  onSecondary: c.onAccent,
  secondaryContainer: c.accentSoft,
  onSecondaryContainer: c.accent,
  tertiary: c.success,
  onTertiary: LumenLight.onAccent,
  error: c.danger,
  onError: LumenLight.onAccent,
  errorContainer: c.dangerSoft,
  onErrorContainer: c.danger,
  surface: c.bg,
  onSurface: c.text,
  onSurfaceVariant: c.text2,
  surfaceContainerLowest: c.surface,
  surfaceContainerLow: c.surface,
  surfaceContainer: c.surface,
  surfaceContainerHigh: c.surface2,
  surfaceContainerHighest: c.surface3,
  inverseSurface: c.text,
  onInverseSurface: c.bg,
  inversePrimary: c.dark ? LumenLight.accent : LumenDark.accent,
  outline: c.borderStrong,
  outlineVariant: c.border,
  surfaceTint: const Color(0x00000000),
  shadow: const Color(0xFF000000),
  scrim: c.overlay,
);

final lightScheme = schemeOf(AppColors.light);
final darkScheme = schemeOf(AppColors.darkColors);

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

/// Kept for old call sites.
TextStyle anton(double size, double height, double spacing) =>
    dm(size, height, 600, spacing: spacing);

/// A type step in the interface sans (Inter, Bangla in Noto Sans Bengali).
TextStyle sans(TypeStep t) =>
    dm(t.size, t.line, t.weight, spacing: t.trackingEm * t.size);

/// A type step in the serif (Source Serif 4, Bangla in Noto Serif Bengali).
TextStyle serifStep(TypeStep t) =>
    serif(t.size, t.line, t.weight, spacing: t.trackingEm * t.size);

/// Type scale (spec 1.2) on the Material roles.
final appTextTheme = TextTheme(
  displaySmall: sans(TypeScale.display), // greeting
  headlineLarge: sans(TypeScale.title1), // screen titles
  headlineSmall: sans(TypeScale.title1),
  titleLarge: sans(TypeScale.title2), // sheet titles, section headers
  titleMedium: sans(TypeScale.callout), // list rows
  titleSmall: sans(TypeScale.callout),
  bodyLarge: sans(TypeScale.body), // user messages, inputs
  bodyMedium: dm(TypeScale.callout.size, TypeScale.callout.line, 400),
  bodySmall: sans(TypeScale.caption), // timestamps, helper text
  labelLarge: sans(TypeScale.callout), // buttons
  labelMedium: dm(TypeScale.caption.size, TypeScale.caption.line, 500),
  labelSmall: sans(TypeScale.overline),
);

/// Extra named styles.
abstract final class AppText {
  static final display = sans(TypeScale.display);
  static final title1 = sans(TypeScale.title1);
  static final title2 = sans(TypeScale.title2);
  static final body = sans(TypeScale.body);
  static final callout = sans(TypeScale.callout);
  static final caption = sans(TypeScale.caption);
  static final overline = sans(TypeScale.overline);

  static final sectionTitle = sans(TypeScale.overline);
  static final buttonPrimary = sans(TypeScale.callout);
  static final buttonOutline = sans(TypeScale.callout);
  static final buttonSmall = dm(TypeScale.caption.size, TypeScale.caption.line, 500);
  static final pill = dm(TypeScale.caption.size, TypeScale.caption.line, 600);
  static final navLabel = sans(TypeScale.caption);

  /// AI replies: Body-serif 17/27.
  static final reply = serifStep(TypeScale.bodySerif);
  static final h1 = sans(TypeScale.h1);
  static final h2 = sans(TypeScale.h2);
  static final h3 = sans(TypeScale.h3);
  static final code = TextStyle(
    fontFamily: Fonts.mono,
    fontFamilyFallback: Fonts.fallback,
    fontSize: TypeScale.code.size,
    height: TypeScale.code.line / TypeScale.code.size,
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

ThemeData buildTheme(
  Brightness brightness, {
  bool bangla = false,
  int accent = 0,
}) {
  final dark = brightness == Brightness.dark;
  final app = (dark ? AppColors.darkColors : AppColors.light).withAccent(
    accent,
  );
  final s = schemeOf(app);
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
    iconTheme: IconThemeData(color: app.text2, size: Sizes.icon),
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
        padding: const EdgeInsets.symmetric(horizontal: Space.s20),
        shape: r(Radii.rXl),
        textStyle: AppText.buttonPrimary,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: app.text,
        backgroundColor: app.surface2,
        minimumSize: const Size(0, Sizes.buttonOutlineMinHeight),
        padding: const EdgeInsets.symmetric(horizontal: Space.s20),
        shape: r(Radii.rXl),
        side: BorderSide(color: app.border),
        textStyle: AppText.buttonOutline,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: app.accent,
        textStyle: text.labelLarge,
        shape: r(Radii.rXl),
        minimumSize: const Size(Sizes.touchTarget, Sizes.touchTarget),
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
        borderSide: BorderSide(color: app.accent, width: Strokes.focus),
      ),
      hintStyle: text.bodyLarge?.copyWith(color: app.text3),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.rMd),
        borderSide: BorderSide(color: app.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.rMd),
        borderSide: BorderSide(color: app.danger, width: Strokes.focus),
      ),
      errorStyle: text.bodySmall?.copyWith(color: app.danger),
      floatingLabelStyle: text.bodySmall?.copyWith(color: app.accent),
      labelStyle: text.bodyLarge?.copyWith(color: app.text3),
      helperStyle: text.bodySmall?.copyWith(color: s.onSurfaceVariant),
      helperMaxLines: 4,
      filled: true,
      fillColor: app.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Space.s16,
        vertical: Space.s16 - 2,
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: s.primary,
      selectionColor: s.primary.withValues(alpha: Alphas.circleActionBorder),
      selectionHandleColor: s.primary,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (st) => Palette.white,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (st) => st.contains(WidgetState.selected)
            ? app.accent
            : app.surface3,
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
      dragHandleColor: app.borderStrong,
      dragHandleSize: const Size(Sizes.dragHandleW, Sizes.dragHandleH),
      modalBarrierColor: app.overlay,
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.rXs)),
      fillColor: WidgetStateProperty.resolveWith(
        (st) => st.contains(WidgetState.selected) ? app.accent : null,
      ),
      checkColor: WidgetStatePropertyAll(app.onAccent),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: s.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      width: Layout.sidebarWidth,
      shape: const RoundedRectangleBorder(),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: app.surface3,
      contentTextStyle: text.labelLarge?.copyWith(color: app.text),
      actionTextColor: app.accent,
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      shape: r(Radii.rXl),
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
        TargetPlatform.android: SlideParallaxPageTransitionsBuilder(),
        TargetPlatform.iOS: SlideParallaxPageTransitionsBuilder(),
        TargetPlatform.linux: SlideParallaxPageTransitionsBuilder(),
        TargetPlatform.macOS: SlideParallaxPageTransitionsBuilder(),
        TargetPlatform.windows: SlideParallaxPageTransitionsBuilder(),
        TargetPlatform.fuchsia: SlideParallaxPageTransitionsBuilder(),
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

/// Push navigation (spec 3.12): the new screen slides in from the right
/// over Motion.slow while the one below moves a third of the way left
/// (parallax). With reduced motion it is a short fade.
class SlideParallaxPageTransitionsBuilder extends PageTransitionsBuilder {
  const SlideParallaxPageTransitionsBuilder();

  @override
  Duration get transitionDuration => Motion.slow;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return FadeTransition(opacity: animation, child: child);
    }
    final inCurve = CurvedAnimation(
      parent: animation,
      curve: Motion.standard,
      reverseCurve: Motion.accelerate,
    );
    final outCurve = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Motion.standard,
    );
    return SlideTransition(
      position: Tween(
        begin: Offset.zero,
        end: const Offset(-0.3, 0),
      ).animate(outCurve),
      child: SlideTransition(
        position: Tween(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(inCurve),
        child: child,
      ),
    );
  }
}
