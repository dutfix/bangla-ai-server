// Bangla AI design tokens, from the Lumen design spec (Part 1): warm paper
// in light mode, warm charcoal in dark mode, one indigo accent, Inter for
// the interface, Source Serif 4 for replies, JetBrains Mono for code, and
// Noto Sans/Serif Bengali for Bangla. Every colour, size, radius, shadow
// and timing in the app comes from here or from app_theme.dart, which turns
// these into the Material theme and the LumenColors extension.
//
// The older class names (Tone, Palette, Accent, Radii, Space, Sizes...) are
// kept so the rest of the code did not have to change; their values are the
// spec's values.

import 'package:flutter/widgets.dart';

// ------------------------------------------------------------ 1.1 colours

/// Light mode colours (spec 1.1).
abstract final class LumenLight {
  static const bg = Color(0xFFFAF7F2);
  static const surface = Color(0xFFFFFFFF);
  static const surface2 = Color(0xFFF3EEE6);
  static const surface3 = Color(0xFFEAE3D8);
  static const border = Color(0xFFE7E0D5);
  static const borderStrong = Color(0xFFD3CABB);
  static const text = Color(0xFF1F1B16);
  static const text2 = Color(0xFF6B6459);
  static const text3 = Color(0xFF9A9285);
  static const accent = Color(0xFF4F46E5);
  static const accentHover = Color(0xFF4339CC);
  static const accentPressed = Color(0xFF382FB0);
  static const accentSoft = Color(0xFFE9E8FC);
  static const onAccent = Color(0xFFFFFFFF);
  static const success = Color(0xFF2F9E6B);
  static const warning = Color(0xFFD98B1F);
  static const warningSoft = Color(0xFFFBF0DF);
  static const danger = Color(0xFFD64545);
  static const dangerSoft = Color(0xFFFBE9E9);
  static const overlay = Color(0x7314120F); // rgba(20,18,15,0.45)
  static const codeBg = Color(0xFFF3EEE6);
}

/// Dark mode colours (spec 1.1). Success and warning are not given for
/// dark; the light values are used.
abstract final class LumenDark {
  static const bg = Color(0xFF14120F);
  static const surface = Color(0xFF1D1A16);
  static const surface2 = Color(0xFF272320);
  static const surface3 = Color(0xFF322D28);
  static const border = Color(0xFF342F2A);
  static const borderStrong = Color(0xFF4A433B);
  static const text = Color(0xFFF4EFE8);
  static const text2 = Color(0xFFB2AA9D);
  static const text3 = Color(0xFF7E776B);
  static const accent = Color(0xFF8B85FF);
  static const accentHover = Color(0xFF9C97FF);
  static const accentPressed = Color(0xFF7A74EE);
  static const accentSoft = Color(0xFF2A2750);
  static const onAccent = Color(0xFF14120F);
  static const success = LumenLight.success;
  static const warning = LumenLight.warning;
  static const warningSoft = Color(0xFF3A2C17);
  static const danger = Color(0xFFF26B6B);
  static const dangerSoft = Color(0xFF3A1F1F);
  static const overlay = Color(0x99000000); // rgba(0,0,0,0.6)
  static const codeBg = Color(0xFF1D1A16);
}

/// Accent colour choices in Settings > Appearance (6 swatches). The first
/// is the spec's indigo; each has a light and a dark value.
abstract final class AccentSwatches {
  static const light = [
    LumenLight.accent,
    Color(0xFF0E7C86), // teal
    Color(0xFF2F9E6B), // green
    Color(0xFFC6613F), // clay
    Color(0xFFD64575), // rose
    Color(0xFF7C3AED), // violet
  ];
  static const dark = [
    LumenDark.accent,
    Color(0xFF4FC3CC),
    Color(0xFF5CC995),
    Color(0xFFE58A69),
    Color(0xFFF27BA3),
    Color(0xFFB18CFF),
  ];
}

/// Older names used across the code, now on the Lumen palette.
abstract final class Tone {
  static const paper = LumenLight.bg;
  static const paper2 = LumenLight.surface2;
  static const paper3 = LumenLight.surface2;
  static const sand = LumenLight.surface3;
  static const hairline = LumenLight.border;
  static const hairline2 = LumenLight.borderStrong;
  static const text = LumenLight.text;
  static const text2 = LumenLight.text2;
  static const text3 = LumenLight.text2;
  static const text4 = LumenLight.text3;

  static const night = LumenDark.bg;
  static const night2 = LumenDark.surface;
  static const night3 = LumenDark.surface;
  static const night4 = LumenDark.surface2;
  static const nightBubble = LumenDark.accentSoft;
  static const nightLine = LumenDark.border;
  static const nightLine2 = LumenDark.borderStrong;
  static const nightText = LumenDark.text;
  static const nightText2 = LumenDark.text2;
  static const nightText3 = LumenDark.text3;

  static const clay = LumenLight.accent;
  static const clayBright = LumenDark.accent;
  static const clayDeep = LumenLight.accentPressed;
  static const clayTint = LumenLight.accentSoft;
  static const clayNightTint = LumenDark.accentSoft;

  static const success = LumenLight.success;
  static const warning = LumenLight.warning;
  static const danger = LumenLight.danger;
  static const dangerBright = LumenDark.danger;
  static const link = LumenLight.accent;
}

/// Base palette (old names).
abstract final class Palette {
  static const green = LumenLight.accent;
  static const greenDeep = LumenLight.accentPressed;
  static const greenBright = LumenDark.accent;
  static const greenLight = LumenLight.accentSoft;
  static const greenExtraLight = LumenLight.accentSoft;
  static const red = LumenLight.danger;
  static const redLight = LumenLight.dangerSoft;
  static const ink = LumenLight.text;
  static const active = LumenLight.text;
  static const success = LumenLight.success;
  static const warning = LumenLight.warning;
  static const error = LumenLight.danger;
  static const bg = LumenLight.bg;
  static const bg2 = LumenLight.surface2;
  static const bg3 = LumenLight.surface3;
  static const chip = LumenLight.surface2;
  static const stroke = LumenLight.border;
  static const text2 = LumenLight.text2;
  static const link = LumenLight.accent;
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF000000);
}

/// State colours (old names).
abstract final class Accent {
  static const green = LumenLight.accent;
  static const flagRed = LumenLight.accent;
  static const red = LumenLight.danger;
  static const teal = LumenLight.text2;
  static const amber = LumenLight.warning;
  static const darkBg = LumenDark.bg;
  static const darkCard = LumenDark.surface;
  static const darkCard2 = LumenDark.surface2;
  static const onGreenDark = Color(0xFFFFFFFF);
  static const recordStart = LumenDark.danger;
  static const bubbleMenu = Color(0xF01F1B16);
}

/// Tint alphas.
abstract final class Alphas {
  static const selectedRow = 0.08;
  static const iconBox = 0.12;
  static const iconBadge = 0.12;
  static const navIndicator = 0.10;
  static const circleActionFill = 0.14;
  static const circleActionBorder = 0.30;
  static const quickTileBorder = 0.6;
  static const heroSubText = 0.8;
  static const pillBlack = 0.55;

  /// Composer border when focused: accent at 40% (spec 3.4).
  static const composerFocus = 0.40;

  /// Disabled controls (spec 2.1).
  static const disabled = 0.40;

  /// Top bar translucency over the blur (spec 3.3).
  static const topBar = 0.82;
}

/// Gradients.
abstract final class Brushes {
  /// The logo tile and brand moments: accent to accent-hover (spec 1.3).
  static const primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [LumenLight.accent, LumenLight.accentHover],
  );
  static const primaryDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [LumenDark.accent, LumenDark.accentHover],
  );

  /// The voice orb's thinking ring.
  static const sweep = SweepGradient(
    colors: [
      LumenDark.accent,
      LumenLight.accent,
      LumenLight.accentSoft,
      LumenDark.accent,
    ],
  );
  static final soft = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      LumenLight.accent.withValues(alpha: 0.14),
      LumenLight.accentSoft.withValues(alpha: 0.10),
      LumenLight.accent.withValues(alpha: 0.08),
    ],
  );
  static const disc = RadialGradient(
    colors: [LumenDark.accentHover, LumenLight.accent],
  );
  static const record = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [LumenDark.danger, LumenLight.danger],
  );
  static const paused = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [LumenLight.warning, LumenLight.accent],
  );
}

// ------------------------------------------------------------ 1.4 shape

/// Corner radii (spec 1.4): xs 6, sm 8, md 12, lg 20, xl 28, full.
abstract final class Radii {
  static const rXs = 6.0; // inline code
  static const rSm = 8.0; // chips, small buttons, icon tiles
  static const rMd = 12.0; // inputs, cards, code blocks
  static const rLg = 20.0; // bubbles, sheet top
  static const rXl = 28.0; // composer, big buttons
  static const bubbleTail = 6.0; // user bubble bottom-right corner

  // Older names.
  static const xs = rMd; // text fields
  static const thumb = rMd;
  static const button = rXl;
  static const tile = rMd;
  static const toolTile = rMd;
  static const card = rMd;
  static const hero = rLg;
  static const bubbleMenu = rLg;
  static const pill = 9999.0;

  /// The logo tile's corner, as a share of its side (22%).
  static const logoShare = 0.22;
}

/// Spacing (spec 1.4): a 4dp grid, scale 4/8/12/16/20/24/32/48.
abstract final class Space {
  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s32 = 32.0;
  static const s48 = 48.0;

  // Older names, snapped to the grid.
  static const xxs = 2.0; // hairline gaps inside a component
  static const xs = s4;
  static const s = s8;
  static const sm = s8;
  static const m = s12;
  static const ml = s12;
  static const l = s16;
  static const gutter = s16; // screen side padding
  static const s18 = s20;
  static const textInset = s20;
  static const xl = s24;
  static const xxl = s24;
  static const hero = s24;
  static const emptyH = s32;
  static const emptyV = s48;
  static const tileGap = s12;
  static const rowGap = s8;
  static const pageBottom = s24;
}

/// Sizes (dp).
abstract final class Sizes {
  static const buttonPrimaryMinHeight = 48.0; // primary/secondary
  static const buttonOutlineMinHeight = 48.0;
  static const buttonSmall = 36.0;
  static const chipMinHeight = 36.0;
  static const touchTarget = 44.0; // min hit area
  static const textField = 52.0;
  static const searchField = 44.0;
  static const listRow = 52.0;
  static const listIconTile = 28.0;
  static const topBar = 56.0;
  static const composerMin = 52.0;
  static const sendButton = 36.0;
  static const fab = 44.0;
  static const fabLarge = 56.0;
  static const badge = 20.0;
  static const avatarS = 32.0;
  static const avatarM = 40.0;
  static const avatarL = 64.0;
  static const switchW = 51.0;
  static const switchH = 31.0;
  static const switchThumb = 27.0;
  static const radio = 22.0;
  static const sliderTrack = 4.0;
  static const sliderThumb = 24.0;
  static const dragHandleW = 36.0;
  static const dragHandleH = 4.0;
  static const spinner = 20.0;
  static const otpW = 48.0;
  static const otpH = 56.0;
  static const thumbnail = 64.0; // composer attachments
  static const thumbnailMsg = 96.0; // attachments above a user bubble
  static const attachTile = 96.0;
  static const sourceChip = 28.0;
  static const artifactTile = 40.0;
  static const replyAvatar = 20.0;
  static const codeHeader = 36.0;
  static const swipeAction = 72.0;
  static const orb = 160.0;
  static const holdToTalk = 72.0;
  static const endCall = 56.0;
  static const splashLogo = 72.0;
  static const emptyLogo = 48.0;
  static const swatch = 32.0;

  // Icons (spec 1.3): 16 inline/chip, 20 list rows, 24 toolbar, 28 feature,
  // 48 empty state.
  static const iconInline = 16.0;
  static const iconRow = 20.0;
  static const iconToolbar = 24.0;
  static const iconFeature = 28.0;
  static const iconEmpty = 48.0;

  // Older names.
  static const iconBadge = listIconTile;
  static const icon = iconToolbar;
  static const iconBadgeGlyph = iconInline;
  static const iconButton = iconRow;
  static const iconOutlineButton = iconRow;
  static const iconChip = iconInline;
  static const iconThumb = iconToolbar;
  static const iconBig = iconFeature;
  static const titleDot = 8.0;
  static const circleAction = endCall;
  static const circleActionBig = holdToTalk;
  static const actionOrb = orb;
  static const bubble = 56.0;
  static const bubbleMenuButton = touchTarget;
}

/// Line widths.
abstract final class Strokes {
  static const icon = 1.75; // Lucide icons
  static const hairline = 1.0;
  static const focus = 2.0; // focus ring and focused field
  static const focusGap = 2.0; // focus ring offset
  static const glow = 4.0; // accent-soft glow around a focused field
  static const activeBar = 3.0; // active chat in the drawer
  static const quote = 3.0; // markdown blockquote
  static const thought = 2.0; // thinking block
  static const spinner = 2.0;
}

/// Elevation (spec 1.4). Dark mode uses a 1px border-strong instead.
abstract final class Shadows {
  static const sm = [
    BoxShadow(color: Color(0x0F1F1B16), offset: Offset(0, 1), blurRadius: 2),
  ];
  static const md = [
    BoxShadow(color: Color(0x1A1F1B16), offset: Offset(0, 4), blurRadius: 16),
  ];
  static const lg = [
    BoxShadow(color: Color(0x291F1B16), offset: Offset(0, -8), blurRadius: 32),
  ];
}

/// Stacking order (spec 1.4), for overlays built in a Stack.
abstract final class ZIndex {
  static const base = 0;
  static const topbar = 10;
  static const composer = 20;
  static const fab = 30;
  static const drawer = 40;
  static const sheet = 50;
  static const toast = 60;
  static const splash = 100;
}

/// Chat page message layout.
abstract final class ChatLayout {
  static const side = Space.s16;

  /// Gap between two messages (spec 3.3).
  static const gap = Space.s24;

  /// A user bubble is at most this share of the column width.
  static const userBubbleMax = 0.85;
  static const bubblePadH = 14.0;
  static const bubblePadV = 10.0;

  /// Visual inset of the icon inside a compact icon button.
  static const actionInset = 8.0;
  static const actionHit = 36.0;

  /// Distance from the bottom after which the scroll FAB shows.
  static const fabAfter = 200.0;

  /// Side margin of the floating composer.
  static const composerMargin = Space.s12;
}

abstract final class Layout {
  /// On wider screens the app is a centred phone-width column on a
  /// surface-2 backdrop (spec header: design for 390x844, max 430).
  static const phoneColumn = 430.0;

  // The sidebar rail never shows inside the phone column; these stay for
  // the layout logic, which reads the column width.
  static const railBreakpoint = 600.0;
  static const railMinHeight = 480.0;
  static const railAlwaysWidth = 960.0;
  static const maxWidthPage = phoneColumn;
  static const maxWidthGrid = phoneColumn;
  static const settingValueUnderTitleBelow = 340.0;
  static const settingHideBadgeBelow = 300.0;

  /// Drawer: 85% of the width, at most 340 (spec 3.5).
  static const drawerShare = 0.85;
  static const sidebarWidth = 340.0;

  /// Edge that opens the drawer with a swipe.
  static const drawerEdge = 20.0;

  /// The main screen shifts this far right as the drawer opens.
  static const drawerParallax = 24.0;

  /// Sheets are at most this share of the screen height.
  static const sheetMax = 0.92;
}

// ------------------------------------------------------------ 1.5 motion

/// Motion tokens (spec 1.5).
abstract final class Motion {
  static const instant = Duration(milliseconds: 80);
  static const fast = Duration(milliseconds: 150);
  static const base = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 320);
  static const theme = Duration(milliseconds: 200);
  static const reduced = Duration(milliseconds: 100);
  static const checkDraw = Duration(milliseconds: 180);
  static const plusRotate = Duration(milliseconds: 180);
  static const copiedFor = Duration(milliseconds: 1500);
  static const toastFor = Duration(seconds: 3);
  static const shimmer = Duration(milliseconds: 1400);
  static const spinner = Duration(milliseconds: 700);
  static const streamDot = Duration(milliseconds: 1000);
  static const logoFloat = Duration(seconds: 4);
  static const splashLogo = Duration(milliseconds: 400);
  static const splashWordDelay = Duration(milliseconds: 100);
  static const splashOut = Duration(milliseconds: 800);
  static const typewriterChar = Duration(milliseconds: 30);
  static const shake = Duration(milliseconds: 300);
  static const wordFade = Duration(milliseconds: 100);

  static const standard = Cubic(0.2, 0, 0, 1);
  static const decelerate = Cubic(0, 0, 0, 1);
  static const accelerate = Cubic(0.3, 0, 1, 1);

  /// Sheets and the drawer.
  static const sheetSpring = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 32,
  );

  /// Toggles and the send button.
  static const bouncy = SpringDescription(mass: 1, stiffness: 500, damping: 22);

  /// Every tappable scales to this while pressed.
  static const pressScale = 0.97;
  static const cardPressScale = 0.98;
  static const liftScale = 1.02;
  static const enterSlide = 8.0; // message entrance slide-up
  static const shakeDistance = 8.0;
  static const shakeCycles = 3;

  // Drag to dismiss a sheet.
  static const dismissDistance = 120.0;
  static const dismissVelocity = 500.0;

  // Older names.
  static const pressDamping = 0.7;
  static const pressStiffness = 700.0;
  static const screenEnterScaleFrom = 0.98;
  static const orbSpin = Duration(milliseconds: 6000);
  static const orbBreathe = Duration(milliseconds: 2000);
  static const orbBreatheMin = 1.0;
  static const orbBreatheMax = 1.05;
  static const bubblePulse = Duration(milliseconds: 600);
  static const fade = theme;
}

/// Haptic patterns (spec 1.5), in ms.
abstract final class Haptics {
  static const light = 10;
  static const medium = 20;
  static const success = [10, 40, 10];
}

// ------------------------------------------------------------ 1.2 type

/// Font families bundled in assets/fonts (all SIL OFL 1.1).
abstract final class Fonts {
  /// Interface (spec: Inter).
  static const body = 'Inter';

  /// AI replies (spec: Source Serif 4).
  static const serif = 'Source Serif 4';

  /// Display titles use the interface sans in this design.
  static const display = body;

  /// Bangla script for the sans and the serif.
  static const bangla = 'Noto Sans Bengali';
  static const banglaSerif = 'Noto Serif Bengali';
  static const fallback = [bangla];
  static const serifFallback = [banglaSerif];

  /// Code.
  static const mono = 'JetBrains Mono';
}

/// One step of the type scale: size / line height, weight, tracking (em).
class TypeStep {
  const TypeStep(this.size, this.line, this.weight, [this.trackingEm = 0]);
  final double size;
  final double line;
  final int weight;
  final double trackingEm;
}

/// Type scale (spec 1.2).
abstract final class TypeScale {
  static const display = TypeStep(28, 34, 600, -0.02); // greeting
  static const title1 = TypeStep(22, 28, 600, -0.01); // screen titles
  static const title2 = TypeStep(18, 24, 600); // sheet titles, sections
  static const bodySerif = TypeStep(17, 27, 400); // AI replies
  static const body = TypeStep(16, 24, 400); // user messages, inputs
  static const callout = TypeStep(15, 22, 500); // buttons, list rows
  static const caption = TypeStep(13, 18, 400); // timestamps, helper text
  static const overline = TypeStep(11, 14, 600, 0.06); // drawer groups
  static const code = TypeStep(14, 21, 400);
  static const h1 = TypeStep(24, 30, 600);
  static const h2 = TypeStep(20, 26, 600);
  static const h3 = TypeStep(18, 24, 600);

  /// Paragraph spacing and list indent in Markdown.
  static const paragraphGap = 12.0;
  static const listIndent = 20.0;
}
