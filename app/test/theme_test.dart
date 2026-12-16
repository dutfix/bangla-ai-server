import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omni_voice_call/l10n/l10n.dart';
import 'package:omni_voice_call/theme/app_theme.dart';
import 'package:omni_voice_call/theme/hero_icons.dart';
import 'package:omni_voice_call/theme/tokens.dart';
import 'package:omni_voice_call/widgets/components.dart';
import 'package:omni_voice_call/widgets/markdown_view.dart';

void main() {
  test('theme uses the Lumen tokens: paper, indigo and the type pairing', () {
    final light = buildTheme(Brightness.light);
    final dark = buildTheme(Brightness.dark);
    expect(light.colorScheme.primary, LumenLight.accent);
    expect(light.colorScheme.primary, const Color(0xFF4F46E5));
    expect(light.colorScheme.surface, const Color(0xFFFAF7F2));
    expect(dark.colorScheme.primary, const Color(0xFF8B85FF));
    expect(dark.colorScheme.surface, const Color(0xFF14120F));
    // Inter for the interface, Source Serif 4 for replies.
    expect(light.textTheme.headlineLarge!.fontFamily, Fonts.body);
    expect(light.textTheme.headlineLarge!.fontSize, 22);
    expect(light.textTheme.displaySmall!.fontSize, 28);
    expect(light.textTheme.bodyLarge!.fontFamily, 'Inter');
    expect(AppText.reply.fontFamily, 'Source Serif 4');
    expect(AppText.reply.fontSize, 17);
    expect(AppText.reply.fontFamilyFallback, contains(Fonts.banglaSerif));
    // Primary buttons are accent with on-accent text.
    expect(
      light.filledButtonTheme.style!.backgroundColor!.resolve({}),
      LumenLight.accent,
    );
    expect(
      dark.filledButtonTheme.style!.backgroundColor!.resolve({}),
      LumenDark.accent,
    );
    // Another accent swatch changes the primary colour.
    expect(buildTheme(Brightness.light, accent: 1).colorScheme.primary,
        AccentSwatches.light[1]);
  });

  testWidgets('components and a code block render in both themes', (
    tester,
  ) async {
    for (final b in Brightness.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(b),
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(
              children: [
                const PageTitle(title: 'Settings', sub: 'Sub'),
                const SectionTitle('Voice'),
                PrimaryButton(
                  label: 'Go',
                  icon: HeroIcons.sparkles,
                  onPressed: () {},
                ),
                OutlineButton(label: 'Cancel', onPressed: () {}),
                ChipButton(label: 'Chip', selected: true, onPressed: () {}),
                const AppCard(
                  child: SettingRow(
                    icon: HeroIcons.key,
                    accent: Accent.amber,
                    title: 'Key',
                    value: 'A long value that goes under the title',
                  ),
                ),
                const MarkdownView(
                  data: '# Hi\n\nSome **bold** text.\n\n```dart\nvoid main() {}\n```',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('dart'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
