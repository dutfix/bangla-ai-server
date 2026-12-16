// Bangla AI design tokens, in the warm "paper and clay" look of today's
// leading AI chat apps: warm ivory paper in light mode, warm charcoal in
// dark mode, one clay-orange accent, hairline borders instead of shadows,
// a grotesque sans for the interface and a book serif for replies.
// Every colour, size, radius and timing in the app comes from here or from
// the Material 3 colour schemes in app_theme.dart.
//
// The class names (Palette.green, Accent.flagRed, ...) are kept from the
// earlier design so the rest of the code did not have to change; their
// values are the new palette.

import 'package:flutter/widgets.dart';

/// Warm neutrals and the clay accent.
abstract final class Tone {
  // Light mode.
  static const paper = Color(0xFFFAF9F5); // page
  static const paper2 = Color(0xFFF5F4ED); // sidebar, sheets
  static const paper3 = Color(0xFFF0EEE6); // user bubble, chips, hover
  static const sand = Color(0xFFE8E6DC); // pressed, secondary buttons
  static const hairline = Color(0xFFE3E1D7); // borders
  static const hairline2 = Color(0xFFD1CFC5); // stronger borders
  static const text = Color(0xFF141413);
  static const text2 = Color(0xFF3D3D3A);
  static const text3 = Color(0xFF73726C);
  static const text4 = Color(0xFF9C9A92);

  // Dark mode.
  static const night = Color(0xFF262624); // page
  static const night2 = Color(0xFF1F1E1D); // sidebar
  static const night3 = Color(0xFF30302E); // composer, cards
  static const night4 = Color(0xFF3A3A37); // hover, chips
  static const nightBubble = Color(0xFF141413); // user bubble
  static const nightLine = Color(0xFF3E3E3A);
  static const nightLine2 = Color(0xFF4A4945);
  static const nightText = Color(0xFFFAF9F5);
  static const nightText2 = Color(0xFFC2C0B6);
  static const nightText3 = Color(0xFF9C9A92);

  // Accent.
  static const clay = Color(0xFFC6613F); // buttons, send
  static const clayBright = Color(0xFFD97757); // dark mode, brand moments
  static const clayDeep = Color(0xFFAE5630); // pressed
  static const clayTint = Color(0xFFF5E6DE); // light tint
  static const clayNightTint = Color(0xFF4A2E24);

  static const success = Color(0xFF3F8F5A);
  static const warning = Color(0xFFB7791F);
  static const danger = Color(0xFFB53333);
  static const dangerBright = Color(0xFFE5675F);
  static const link = Color(0xFF2C84DB);
}

/// Base palette (old names, new values).
abstract final class Palette {
  static const green = Tone.clay;
  static const greenDeep = Tone.clayDeep;
  static const greenBright = Tone.clayBright;
  static const greenLight = Color(0xFFEBC9B7);
  static const greenExtraLight = Tone.clayTint;
  static const red = Tone.clayBright;
  static const redLight = Color(0xFFE59A80);
  static const ink = Tone.text;
  static const active = Tone.text;
  static const success = Tone.success;
  static const warning = Tone.warning;
  static const error = Tone.danger;
  static const bg = Tone.paper;
  static const bg2 = Tone.paper2;
  static const bg3 = Tone.sand;
  static const chip = Tone.paper3;
  static const stroke = Tone.hairline;
  static const text2 = Tone.text3;
  static const link = Tone.link;
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF000000);
}

/// Accents (states). Icons are monochrome; colour is kept for meaning.
abstract final class Accent {
  static const green = Tone.clay;
  static const flagRed = Tone.clay;

  /// Errors, hang-up and recording.
  static const red = Tone.danger;
  static const teal = Tone.text3;
  static const amber = Tone.warning;
  static const darkBg = Tone.night;
  static const darkCard = Tone.night3;
  static const darkCard2 = Tone.night4;
  static const onGreenDark = Color(0xFFFFFFFF);
  static const recordStart = Color(0xFFE5675F);
  static const bubbleMenu = Color(0xF0141413);
}

/// Tint alphas.
abstract final class Alphas {
  static const selectedRow = 0.08;
  static const iconBox = 0.10;
  static const iconBadge = 0.12;
  static const navIndicator = 0.10;
  static const circleActionFill = 0.14;
  static const circleActionBorder = 0.30;
  static const quickTileBorder = 0.6;
  static const heroSubText = 0.8;
  static const pillBlack = 0.55;
}

/// Fills. The look is flat: these are solid or near-solid clay.
abstract final class Brushes {
  static const primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Tone.clay, Tone.clay],
  );

  /// The voice orb's ring: clay with a lighter flare.
  static const sweep = SweepGradient(
    colors: [Tone.clayBright, Tone.clay, Color(0xFFEBC9B7), Tone.clayBright],
  );
  static final soft = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Tone.clayBright.withValues(alpha: 0.14),
      Tone.paper3.withValues(alpha: 0.10),
      Tone.clay.withValues(alpha: 0.08),
    ],
  );
  static const disc = RadialGradient(
    colors: [Color(0xFFE59A80), Tone.clayBright],
  );
  static const record = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Accent.recordStart, Tone.danger],
  );
  static const paused = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Tone.warning, Tone.clay],
  );
}

/// Corner radii (dp).
abstract final class Radii {
  static const xs = 8.0; // text fields, small buttons
  static const thumb = 8.0;
  static const button = 10.0; // buttons, send button
  static const tile = 10.0; // list rows, menu items
  static const toolTile = 12.0;
  static const card = 14.0; // cards
  static const hero = 20.0; // composer, dialogs, sheets
  static const bubbleMenu = 20.0;
  static const pill = 9999.0;
}

/// Spacing scale (dp), on a 4dp grid.
abstract final class Space {
  static const xxs = 2.0;
  static const xs = 4.0;
  static const s = 6.0;
  static const sm = 8.0;
  static const m = 10.0;
  static const ml = 12.0;
  static const l = 14.0;
  static const gutter = 16.0;
  static const s18 = 18.0;
  static const textInset = 20.0;
  static const xl = 22.0;
  static const xxl = 24.0;
  static const hero = 26.0;
  static const emptyH = 32.0;
  static const emptyV = 56.0;
  static const tileGap = 10.0;
  static const rowGap = 8.0;
  static const pageBottom = 24.0;
}

/// Sizes (dp).
abstract final class Sizes {
  static const buttonPrimaryMinHeight = 44.0;
  static const buttonOutlineMinHeight = 44.0;
  static const chipMinHeight = 36.0;
  static const touchTarget = 44.0;
  static const iconBadge = 32.0;
  static const icon = 22.0;
  static const iconBadgeGlyph = 20.0;
  static const iconButton = 18.0;
  static const iconOutlineButton = 18.0;
  static const iconChip = 16.0;
  static const iconThumb = 24.0;
  static const iconBig = 30.0;
  static const iconEmpty = 40.0;
  static const titleDot = 8.0;
  static const circleAction = 56.0;
  static const circleActionBig = 68.0;
  static const actionOrb = 150.0;
  static const bubble = 56.0;
  static const bubbleMenuButton = 44.0;
}

/// Chat page message layout.
abstract final class ChatLayout {
  /// Side padding of the message list.
  static const side = 16.0;

  /// Gap between two messages.
  static const gap = 22.0;

  /// A user bubble is at most this share of the column width.
  static const userBubbleMax = 0.85;

  /// Visual inset of the icon inside a compact icon button, used to line
  /// the action icons up with the message edge.
  static const actionInset = 8.0;
}

abstract final class Layout {
  static const railBreakpoint = 600.0;

  /// Below this height (a phone on its side) the sidebar is a drawer...
  static const railMinHeight = 480.0;

  /// ...unless the window is at least this wide.
  static const railAlwaysWidth = 960.0;

  /// The reading column of the chat, like a book page.
  static const maxWidthPage = 720.0;
  static const maxWidthGrid = 900.0;
  static const settingValueUnderTitleBelow = 340.0;
  static const settingHideBadgeBelow = 300.0;

  /// Width of the chat history sidebar (drawer on phones, fixed at 600dp+).
  static const sidebarWidth = 288.0;
}

/// Motion: quick and calm.
abstract final class Motion {
  static const pressScale = 0.97;
  static const pressDamping = 0.7;
  static const pressStiffness = 700.0;
  static const screenEnterScaleFrom = 0.98;
  static const orbSpin = Duration(milliseconds: 6000);
  static const orbBreathe = Duration(milliseconds: 1400);
  static const orbBreatheMin = 0.92;
  static const orbBreatheMax = 1.06;
  static const bubblePulse = Duration(milliseconds: 600);
  static const fade = Duration(milliseconds: 200);
}

/// Font families bundled in assets/fonts (all SIL OFL 1.1).
abstract final class Fonts {
  /// Interface: a clean grotesque.
  static const body = 'Hanken Grotesk';

  /// Replies and big titles: a book serif.
  static const serif = 'Source Serif 4';

  /// Kept for old call sites: display titles are now the serif.
  static const display = serif;

  /// Bangla script for the sans and the serif.
  static const bangla = 'Noto Sans Bengali';
  static const banglaSerif = 'Noto Serif Bengali';
  static const fallback = [bangla];
  static const serifFallback = [banglaSerif];

  /// Code.
  static const mono = 'JetBrains Mono';
}
