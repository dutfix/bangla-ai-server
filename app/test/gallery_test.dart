import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omni_voice_call/main.dart';
import 'package:omni_voice_call/widgets/composer.dart';

import 'responsive_test.dart' show longChat;
import 'support/rig.dart';

/// Screenshots of the main screens in light and dark, at phone and tablet
/// sizes. Runs as a smoke test without SHOTS; saves PNGs with
/// --dart-define=SHOTS=/some/dir.
const shotDir = String.fromEnvironment('SHOTS');

void main() {
  setUpAll(loadFonts);

  for (final (name, w, h) in [
    ('phone', 390.0, 844.0),
    ('desktop', 1440.0, 900.0),
  ]) {
    for (final dark in [false, true]) {
      final tag = '${name}_${dark ? 'dark' : 'light'}';
      testWidgets('gallery $tag', (tester) async {
        tester.view.physicalSize = Size(w * 2, h * 2);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final sv = await rig();
        await sv.settings.setThemeMode(dark ? ThemeMode.dark : ThemeMode.light);
        await tester.pumpWidget(OmniVoiceApp(services: sv));
        await settle(tester);
        expect(find.byType(Composer), findsOneWidget);
        await shot(tester, shotDir, 'g_${tag}_1_new');

        // The agent menu in the message box.
        await tester.tap(find.byKey(const ValueKey('composer-agent')));
        await settle(tester);
        expect(find.byKey(const ValueKey('agent-shongket')), findsOneWidget);
        await shot(tester, shotDir, 'g_${tag}_2_agent_menu');
        await tester.tap(find.byKey(const ValueKey('agent-shongket')));
        await settle(tester);

        // A chat.
        sv.chat.open(longChat(sv));
        await settle(tester);
        await shot(tester, shotDir, 'g_${tag}_3_chat');

        // The agent's page from the title.
        await tester.tap(find.byKey(const ValueKey('agent-title')));
        await settle(tester);
        await shot(tester, shotDir, 'g_${tag}_4_agent_page');
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        nav.pop();
        await settle(tester);

        // The account menu at the foot of the sidebar.
        // The app is a phone-width column at every size, so the sidebar
        // is always the drawer.
        await tester.tap(find.byTooltip('চ্যাট').first);
        await settle(tester);
        await tester.tap(find.byKey(const ValueKey('sidebar-account')));
        await settle(tester);
        await shot(tester, shotDir, 'g_${tag}_5_account_menu');
        await tester.tap(find.byKey(const ValueKey('menu-account')));
        await settle(tester);
        await shot(tester, shotDir, 'g_${tag}_6_sign_in');
      });
    }
  }
}
