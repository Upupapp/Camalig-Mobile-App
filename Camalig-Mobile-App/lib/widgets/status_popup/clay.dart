import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The drawing kit for the clay status pop-ups: a CSS keyframe clock and a
/// box painter that reproduces the design's gradients and inset shadows.
/// Ported unchanged from the Milagros app's pop-ups, whose design is HTML/CSS,
/// so these helpers speak its terms: milliseconds on one clock,
/// `cubic-bezier` easing applied per keyframe interval,
/// `linear-gradient(<deg>)` and `inset` box shadows. Colours come from the
/// callers (lib/theme/status_popup_colors.dart); nothing here draws one.

/// The CSS named timing functions.
class CssEase {
  CssEase._();
  static const Curve ease = Cubic(0.25, 0.1, 0.25, 1);
  static const Curve easeOut = Cubic(0, 0, 0.58, 1);
  static const Curve easeIn = Cubic(0.42, 0, 1, 1);
  static const Curve easeInOut = Cubic(0.42, 0, 0.58, 1);
  static const Curve linear = Curves.linear;

  /// `cubic-bezier(.3,1.3,.5,1)`: the drop-in overshoot.
  static const Curve drop = Cubic(0.3, 1.3, 0.5, 1);

  /// `cubic-bezier(.3,1.5,.5,1)`: the pop overshoot.
  static const Curve pop = Cubic(0.3, 1.5, 0.5, 1);
}

/// One CSS `animation`: [duration] and [delay] in ms on the pop-up's clock.
///
/// [progress] is the keyframe position (0..1) at a time, or null when the
/// animation has no effect then (not started without `backwards` fill, or
/// ended without `forwards` fill), so the element shows its base value.
class CssAnim {
  final double duration;
  final double delay;
  final Curve curve;
  final double iterations;
  final bool backwards;
  final bool forwards;

  const CssAnim(
    this.duration, {
    this.delay = 0,
    this.curve = CssEase.ease,
    this.iterations = 1,
    this.backwards = true,
    this.forwards = true,
  });

  /// `forwards` only: before the delay the element keeps its base value.
  const CssAnim.forwards(
    this.duration, {
    this.delay = 0,
    this.curve = CssEase.ease,
    this.iterations = 1,
  }) : backwards = false,
       forwards = true;

  /// No fill: the element keeps its base value outside the animation.
  const CssAnim.none(
    this.duration, {
    this.delay = 0,
    this.curve = CssEase.ease,
    this.iterations = 1,
  }) : backwards = false,
       forwards = false;

  double get end => delay + duration * iterations;

  double? progress(double ms) {
    final t = ms - delay;
    if (t < 0) return backwards ? 0 : null;
    if (iterations.isFinite && t >= duration * iterations) {
      return forwards ? 1 : null;
    }
    return (t % duration) / duration;
  }

  /// Whether this animation is in effect (running or filling) at [ms].
  bool active(double ms) => progress(ms) != null;
}

/// The value of one animated property at keyframe position [p], with
/// [values] set at [stops] and [curve] easing each interval, as CSS does.
double track(double p, List<double> stops, List<double> values, Curve curve) {
  assert(stops.length == values.length);
  if (p <= stops.first) return values.first;
  if (p >= stops.last) return values.last;
  for (var i = 0; i < stops.length - 1; i++) {
    if (p <= stops[i + 1]) {
      final span = stops[i + 1] - stops[i];
      final local = span == 0 ? 1.0 : (p - stops[i]) / span;
      final eased = curve.transform(local.clamp(0.0, 1.0));
      return values[i] + (values[i + 1] - values[i]) * eased;
    }
  }
  return values.last;
}

/// [track] for an animation at [ms], or [base] when it has no effect.
double anim(
  CssAnim a,
  double ms,
  List<double> stops,
  List<double> values, {
  double base = 0,
}) {
  final p = a.progress(ms);
  if (p == null) return base;
  return track(p, stops, values, a.curve);
}

/// A CSS `transform` made of the parts the design uses, applied in its
/// order (translate, then scale, then rotate) about [origin].
class CssTransform {
  final double tx;
  final double ty;
  final double sx;
  final double sy;
  final double rotateDeg;
  const CssTransform({
    this.tx = 0,
    this.ty = 0,
    this.sx = 1,
    this.sy = 1,
    this.rotateDeg = 0,
  });

  Matrix4 get matrix => Matrix4.identity()
    ..translateByDouble(tx, ty, 0, 1)
    ..scaleByDouble(sx, sy, 1, 1)
    ..rotateZ(rotateDeg * math.pi / 180);

  Widget apply(Widget child, {Alignment origin = Alignment.center}) =>
      Transform(transform: matrix, alignment: origin, child: child);
}

/// A CSS gradient for a box of any size: `linear-gradient(<deg>, ...)` or
/// `radial-gradient(circle at x% y%, ...)` (farthest-corner).
class CssGradient {
  final double? deg;
  final Offset? radialAt;
  final List<Color> colors;
  final List<double>? stops;

  const CssGradient.linear(this.deg, this.colors, {this.stops})
    : radialAt = null;

  /// [at] is the circle's centre as fractions of the box (35%, 30% -> .35, .3).
  const CssGradient.radial(Offset at, this.colors, {this.stops})
    : radialAt = at,
      deg = null;

  Shader shader(Rect rect) {
    final at = radialAt;
    if (at != null) {
      final c = Offset(
        rect.left + rect.width * at.dx,
        rect.top + rect.height * at.dy,
      );
      final far = [
        rect.topLeft,
        rect.topRight,
        rect.bottomLeft,
        rect.bottomRight,
      ].map((p) => (p - c).distance).reduce(math.max);
      return RadialGradient(
        center: Alignment(
          (c.dx - rect.center.dx) / (rect.width / 2),
          (c.dy - rect.center.dy) / (rect.height / 2),
        ),
        radius: far / rect.shortestSide,
        colors: colors,
        stops: stops,
      ).createShader(rect);
    }
    // CSS: 0deg points up, 90deg right; the gradient line runs through the
    // centre with length |w sin a| + |h cos a|.
    final a = deg! * math.pi / 180;
    final d = Offset(math.sin(a), -math.cos(a));
    final half =
        (rect.width * math.sin(a).abs() + rect.height * math.cos(a).abs()) / 2;
    final start = rect.center - d * half;
    final end = rect.center + d * half;
    return LinearGradient(
      begin: Alignment(
        (start.dx - rect.center.dx) / (rect.width / 2),
        (start.dy - rect.center.dy) / (rect.height / 2),
      ),
      end: Alignment(
        (end.dx - rect.center.dx) / (rect.width / 2),
        (end.dy - rect.center.dy) / (rect.height / 2),
      ),
      colors: colors,
      stops: stops,
    ).createShader(rect);
  }
}

/// A CSS `inset` box shadow: `inset <dx> <dy> <blur> <color>`.
class InsetShadow {
  final double dx;
  final double dy;
  final double blur;
  final Color color;
  const InsetShadow(this.dx, this.dy, this.blur, this.color);
}

/// CSS `box-shadow: <dx> <dy> <blur> <spread> <color>` (outer).
BoxShadow cssShadow(
  double dx,
  double dy,
  double blur,
  double spread,
  Color color,
) => BoxShadow(
  offset: Offset(dx, dy),
  blurRadius: blur,
  spreadRadius: spread,
  color: color,
);

/// Paints a clay surface: fill (colour or gradient), then each inset
/// shadow inside the shape, then an optional border.
class ClayPainter extends CustomPainter {
  final Color? color;
  final CssGradient? gradient;
  final BorderRadius radius;
  final bool oval;
  final List<InsetShadow> insets;
  final Color? borderColor;
  final double borderWidth;

  const ClayPainter({
    this.color,
    this.gradient,
    this.radius = BorderRadius.zero,
    this.oval = false,
    this.insets = const [],
    this.borderColor,
    this.borderWidth = 0,
  });

  Path _shape(Rect rect) =>
      oval ? (Path()..addOval(rect)) : (Path()..addRRect(radius.toRRect(rect)));

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shape = _shape(rect);
    final fill = Paint()..isAntiAlias = true;
    if (gradient != null) {
      fill.shader = gradient!.shader(rect);
      canvas.drawPath(shape, fill);
    } else if (color != null) {
      fill.color = color!;
      canvas.drawPath(shape, fill);
    }
    if (insets.isNotEmpty) {
      canvas.save();
      canvas.clipPath(shape);
      for (final s in insets) {
        final reach = s.blur * 2 + s.dx.abs() + s.dy.abs() + 8;
        final frame = Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(rect.inflate(reach))
          ..addPath(_shape(rect.shift(Offset(s.dx, s.dy))), Offset.zero);
        canvas.drawPath(
          frame,
          Paint()
            ..color = s.color
            ..maskFilter = s.blur > 0
                ? MaskFilter.blur(BlurStyle.normal, s.blur / 2)
                : null,
        );
      }
      canvas.restore();
    }
    if (borderColor != null && borderWidth > 0) {
      final inner = rect.deflate(borderWidth / 2);
      canvas.drawPath(
        oval
            ? (Path()..addOval(inner))
            : (Path()..addRRect(
                radius
                    .subtract(BorderRadius.circular(borderWidth / 2))
                    .resolve(TextDirection.ltr)
                    .toRRect(inner),
              )),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth
          ..color = borderColor!,
      );
    }
  }

  @override
  bool shouldRepaint(ClayPainter old) =>
      old.color != color ||
      old.gradient != gradient ||
      old.radius != radius ||
      old.oval != oval ||
      old.insets != insets ||
      old.borderColor != borderColor ||
      old.borderWidth != borderWidth;
}

/// A sized clay box: outer shadows, then [ClayPainter], then [child].
class ClayBox extends StatelessWidget {
  final double? width;
  final double? height;
  final Color? color;
  final CssGradient? gradient;
  final double radius;
  final BorderRadius? borderRadius;
  final bool oval;
  final List<InsetShadow> insets;
  final List<BoxShadow> shadows;
  final Color? borderColor;
  final double borderWidth;
  final Widget? child;
  final EdgeInsetsGeometry? padding;
  final AlignmentGeometry? alignment;

  const ClayBox({
    super.key,
    this.width,
    this.height,
    this.color,
    this.gradient,
    this.radius = 0,
    this.borderRadius,
    this.oval = false,
    this.insets = const [],
    this.shadows = const [],
    this.borderColor,
    this.borderWidth = 0,
    this.child,
    this.padding,
    this.alignment,
  });

  @override
  Widget build(BuildContext context) {
    final r = borderRadius ?? BorderRadius.circular(radius);
    Widget body = CustomPaint(
      painter: ClayPainter(
        color: color,
        gradient: gradient,
        radius: r,
        oval: oval,
        insets: insets,
        borderColor: borderColor,
        borderWidth: borderWidth,
      ),
      child: Container(
        width: width,
        height: height,
        padding: padding,
        alignment: alignment,
        child: child,
      ),
    );
    if (shadows.isNotEmpty) {
      body = DecoratedBox(
        decoration: BoxDecoration(
          boxShadow: shadows,
          borderRadius: oval ? null : r,
          shape: oval ? BoxShape.circle : BoxShape.rectangle,
        ),
        child: body,
      );
    }
    return body;
  }
}

/// A soft blurred ellipse: the ground shadow under each scene
/// (`border-radius: 50%; filter: blur(8px)`).
class BlurredOval extends StatelessWidget {
  final double width;
  final double height;
  final Color color;
  final double blur;
  const BlurredOval({
    super.key,
    required this.width,
    required this.height,
    required this.color,
    this.blur = 8,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(width, height),
    painter: _OvalPainter(color, blur),
  );
}

class _OvalPainter extends CustomPainter {
  final Color color;
  final double blur;
  const _OvalPainter(this.color, this.blur);
  @override
  void paint(Canvas canvas, Size size) => canvas.drawOval(
    Offset.zero & size,
    Paint()
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
  );
  @override
  bool shouldRepaint(_OvalPainter old) =>
      old.color != color || old.blur != blur;
}

/// The design's stroke icons (24-unit SVG paths, round caps and joins).
enum Glyph { check, close, box, pencil }

class StrokeGlyph extends StatelessWidget {
  final Glyph glyph;
  final double size;
  final double stroke;
  final Color color;
  const StrokeGlyph(
    this.glyph, {
    super.key,
    required this.size,
    required this.stroke,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _GlyphPainter(glyph, stroke, color),
  );
}

class _GlyphPainter extends CustomPainter {
  final Glyph glyph;
  final double stroke;
  final Color color;
  const _GlyphPainter(this.glyph, this.stroke, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.scale(s);
    final path = Path();
    switch (glyph) {
      case Glyph.check: // M5 12.5l4.5 4.5L19 7.5
        path
          ..moveTo(5, 12.5)
          ..lineTo(9.5, 17)
          ..lineTo(19, 7.5);
      case Glyph.close: // M6 6l12 12M18 6L6 18
        path
          ..moveTo(6, 6)
          ..lineTo(18, 18)
          ..moveTo(18, 6)
          ..lineTo(6, 18);
      case Glyph.box: // M4 8l8-4 8 4v8l-8 4-8-4z M4 8l8 4 8-4M12 12v8
        path
          ..moveTo(4, 8)
          ..lineTo(12, 4)
          ..lineTo(20, 8)
          ..lineTo(20, 16)
          ..lineTo(12, 20)
          ..lineTo(4, 16)
          ..close()
          ..moveTo(4, 8)
          ..lineTo(12, 12)
          ..lineTo(20, 8)
          ..moveTo(12, 12)
          ..lineTo(12, 20);
      case Glyph.pencil: // M4 20h4L19 9l-4-4L4 16z M13.5 6.5l4 4
        path
          ..moveTo(4, 20)
          ..lineTo(8, 20)
          ..lineTo(19, 9)
          ..lineTo(15, 5)
          ..lineTo(4, 16)
          ..close()
          ..moveTo(13.5, 6.5)
          ..lineTo(17.5, 10.5);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.stroke != stroke || old.color != color;
}

/// The claim ticket's outline: a rounded card with a half-circle notch cut
/// from each side at [notchAt] of its height (the design's radial-gradient
/// mask, `transparent 10px, #000 11px`).
Path ticketPath(Size size, {double radius = 20, double notchAt = 0.7}) {
  final card = Path()
    ..addRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
    );
  final y = size.height * notchAt;
  final notches = Path()
    ..addOval(Rect.fromCircle(center: Offset(0, y), radius: 10.5))
    ..addOval(Rect.fromCircle(center: Offset(size.width, y), radius: 10.5));
  return Path.combine(PathOperation.difference, card, notches);
}

class TicketClipper extends CustomClipper<Path> {
  final double notchAt;
  const TicketClipper(this.notchAt);
  @override
  Path getClip(Size size) => ticketPath(size, notchAt: notchAt);
  @override
  bool shouldReclip(TicketClipper old) => old.notchAt != notchAt;
}

/// `filter: drop-shadow(<dx> <dy> <blur> <color>)` behind a ticket shape.
///
/// [contentDy] moves the ticket inside its box and the shadow follows only
/// the part left inside the box, as a filter on a clipped (`overflow:
/// hidden`) element does while the ticket feeds out of the printer.
class TicketShadowPainter extends CustomPainter {
  final double notchAt;
  final Offset offset;
  final double blur;
  final Color color;
  final double contentDy;
  const TicketShadowPainter({
    required this.notchAt,
    required this.offset,
    required this.blur,
    required this.color,
    this.contentDy = 0,
  });
  @override
  void paint(Canvas canvas, Size size) {
    var shape = ticketPath(size, notchAt: notchAt).shift(Offset(0, contentDy));
    if (contentDy != 0) {
      shape = Path.combine(
        PathOperation.intersect,
        shape,
        Path()..addRect(Offset.zero & size),
      );
    }
    canvas.drawPath(
      shape.shift(offset),
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur / 2),
    );
  }

  @override
  bool shouldRepaint(TicketShadowPainter old) =>
      old.notchAt != notchAt ||
      old.offset != offset ||
      old.blur != blur ||
      old.color != color ||
      old.contentDy != contentDy;
}

/// Stretches a [RadialGradient] across its box, so `radial-gradient(
/// closest-side, ...)` on a wide box draws an ellipse, as CSS does.
class StretchToBox extends GradientTransform {
  const StretchToBox();
  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final c = bounds.center;
    return Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(bounds.width / bounds.height, 1, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }
}

/// A horizontal dashed rule (`border-top: 2px dashed`).
class DashedRule extends StatelessWidget {
  final Color color;
  final double thickness;
  const DashedRule({super.key, required this.color, this.thickness = 2});
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(double.infinity, thickness),
    painter: _DashPainter(color, thickness),
  );
}

class _DashPainter extends CustomPainter {
  final Color color;
  final double thickness;
  const _DashPainter(this.color, this.thickness);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final dash = thickness * 3;
    for (double x = 0; x < size.width; x += dash * 2) {
      canvas.drawRect(
        Rect.fromLTWH(x, 0, math.min(dash, size.width - x), thickness),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) =>
      old.color != color || old.thickness != thickness;
}

/// Places [child] at the design's absolute position (`left`/`top`, px).
Widget at(double left, double top, Widget child) =>
    Positioned(left: left, top: top, child: child);

/// [child] at [opacity] (clamped; CSS keyframes can overshoot).
Widget fade(double opacity, Widget child) =>
    Opacity(opacity: opacity.clamp(0.0, 1.0), child: child);
