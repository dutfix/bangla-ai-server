import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

part 'hero_icons_data.dart';

/// One Heroicons v2 glyph: its SVG path data on the 24px grid.
class HeroIconData {
  const HeroIconData(
    this.paths, {
    this.solid = false,
    this.custom,
    this.stroke = 1.5,
  });

  /// Line width on the 24px grid.
  final double stroke;
  final List<String> paths;

  /// Solid icons are filled (even-odd); outline icons are stroked at 1.5px
  /// with round caps and joins.
  final bool solid;

  /// Custom drawn icons in the Heroicons style (e.g. the waveform).
  final void Function(Canvas canvas, Paint stroke)? custom;
}

/// Custom icons the design kit draws in the Heroicons style.
abstract final class HeroCustom {
  /// Audio waveform: five rounded bars, outline style.
  static const waveform = HeroIconData([
    'M4.5 10.5v3M8.25 7.5v9M12 4.5v15M15.75 7.5v9M19.5 10.5v3',
  ]);

  /// Sidebar toggle: a window with a side panel.
  static const panelLeft = HeroIconData([
    'M3.75 6A2.25 2.25 0 0 1 6 3.75h12A2.25 2.25 0 0 1 20.25 6v12A2.25 2.25 0 0 1 18 20.25H6A2.25 2.25 0 0 1 3.75 18V6Z',
    'M9.75 3.75v16.5',
  ]);

  /// Two-line menu, the short line below.
  static const menu = HeroIconData(['M3.75 8.25h16.5', 'M3.75 15.75h10.5']);

  /// Tools: two sliders.
  static const sliders = HeroIconData([
    'M3.75 7.5h9.75M18.75 7.5h1.5M3.75 16.5h1.5M10.5 16.5h9.75',
    'M15.75 9.75a2.25 2.25 0 1 0 0-4.5 2.25 2.25 0 0 0 0 4.5Z',
    'M7.5 18.75a2.25 2.25 0 1 0 0-4.5 2.25 2.25 0 0 0 0 4.5Z',
  ]);

  /// Thick up arrow for the send button.
  static const send = HeroIconData([
    'M12 19.5v-15M5.25 11.25 12 4.5l6.75 6.75',
  ], stroke: 2.25);

  /// A project folder.
  static const folder = HeroIconData([
    'M3 7.5A2.25 2.25 0 0 1 5.25 5.25h3.88a1.5 1.5 0 0 1 1.06.44l1.37 1.37a1.5 1.5 0 0 0 1.06.44h6.13A2.25 2.25 0 0 1 21 9.75v7.5a2.25 2.25 0 0 1-2.25 2.25H5.25A2.25 2.25 0 0 1 3 17.25V7.5Z',
  ]);

  /// Artifacts: overlapping shapes.
  static const shapes = HeroIconData([
    'M9 3.75 4.5 11.25h9L9 3.75Z',
    'M17.25 15.75a3.75 3.75 0 1 1-7.5 0 3.75 3.75 0 0 1 7.5 0Z',
    'M14.25 4.5h5.25v5.25h-5.25z',
  ]);

  /// Plain record dot (solid).
  static const recordDot = HeroIconData([
    'M12 6.75a5.25 5.25 0 1 0 0 10.5 5.25 5.25 0 0 0 0-10.5Z',
  ], solid: true);
}

final _cache = <String, Path>{};

Path _parse(String d) => _cache.putIfAbsent(d, () {
  final proxy = _PathProxy();
  writeSvgPathDataToPath(d, proxy);
  return proxy.path;
});

class _PathProxy extends PathProxy {
  final path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}

/// Draws a Heroicon tinted like a Material [Icon]: colour and size come from
/// the arguments, else from the surrounding [IconTheme].
class HeroIcon extends StatelessWidget {
  const HeroIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });

  final HeroIconData icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    var c = color ?? theme.color ?? const Color(0xFF000000);
    final opacity = theme.opacity;
    if (color == null && opacity != null && opacity < 1) {
      c = c.withValues(alpha: c.a * opacity);
    }
    final glyph = SizedBox.square(
      dimension: s,
      child: CustomPaint(painter: _HeroPainter(icon, c)),
    );
    if (semanticLabel == null) return ExcludeSemantics(child: glyph);
    return Semantics(label: semanticLabel, child: glyph);
  }
}

class _HeroPainter extends CustomPainter {
  _HeroPainter(this.icon, this.color);
  final HeroIconData icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true;
    if (icon.solid) {
      paint.style = PaintingStyle.fill;
    } else {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = icon.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
    }
    for (final d in icon.paths) {
      final p = _parse(d);
      if (icon.solid) p.fillType = PathFillType.evenOdd;
      canvas.drawPath(p, paint);
    }
    icon.custom?.call(canvas, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HeroPainter old) =>
      old.icon != icon || old.color != color;
}
