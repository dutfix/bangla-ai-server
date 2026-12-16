import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_services.dart';
import 'l10n/l10n.dart';
import 'screens/chat_screen.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';
import 'widgets/error_boundary.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installErrorHandling();
  if (!kIsWeb) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
  final services = await AppServices.create();
  runApp(OmniVoiceApp(services: services));
}

class OmniVoiceApp extends StatelessWidget {
  const OmniVoiceApp({super.key, required this.services});
  final AppServices services;

  static final _themes = <String, ThemeData>{};

  /// Themes are built once per (brightness, language, accent).
  static ThemeData _theme(Brightness b, bool bangla, int accent) =>
      _themes.putIfAbsent(
        '${b.name}-$bangla-$accent',
        () => buildTheme(b, bangla: bangla, accent: accent),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: services.settings,
      builder: (context, _) => MaterialApp(
        title: 'Bangla AI',
        debugShowCheckedModeBanner: false,
        themeMode: services.settings.themeMode,
        // Bangla by default; English when picked in Settings.
        locale: Locale(services.settings.language),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: _theme(
          Brightness.light,
          services.settings.language == 'bn',
          services.settings.accentIndex,
        ),
        darkTheme: _theme(
          Brightness.dark,
          services.settings.language == 'bn',
          services.settings.accentIndex,
        ),
        themeAnimationDuration: Motion.theme,
        builder: (context, child) {
          final dark = Theme.of(context).brightness == Brightness.dark;
          final mq = MediaQuery.of(context);
          final s = services.settings;
          // Settings > Text size and Reduce motion. On a wide screen the
          // app is a centred phone-width column on a surface-2 backdrop
          // (design for 390x844, max 430).
          final wide = mq.size.width > Layout.phoneColumn;
          child = MediaQuery(
            data: mq.copyWith(
              size: wide ? Size(Layout.phoneColumn, mq.size.height) : null,
              textScaler: TextScaler.linear(
                mq.textScaler.scale(1) * s.textScale,
              ),
              disableAnimations: mq.disableAnimations || s.reduceMotion,
            ),
            child: child!,
          );
          if (wide) {
            final app = AppColors.of(context);
            child = ColoredBox(
              color: app.surface2,
              child: Center(
                child: Container(
                  width: Layout.phoneColumn + 2 * Strokes.hairline,
                  decoration: BoxDecoration(
                    color: app.bg,
                    border: Border.symmetric(
                      vertical: BorderSide(color: app.border),
                    ),
                  ),
                  child: ClipRect(child: child),
                ),
              ),
            );
          }
          // Edge to edge, with status bar icons that match the theme.
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value:
                (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                    .copyWith(
                      statusBarColor: const Color(0x00000000),
                      systemNavigationBarColor: const Color(0x00000000),
                      systemNavigationBarContrastEnforced: false,
                    ),
            child: child,
          );
        },
        home: ChatScreen(services: services),
      ),
    );
  }
}
