import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../theme/status_popup_colors.dart';

/// The opening film's stage, under every status pop-up (owner, 2026-12-02:
/// "customize it to match the color palette of Camalig and the art style of
/// its welcome animation"). The film ends on a lit capiz window over the
/// heritage town at dusk, its panes folding into drifting embers; a pop-up
/// opens on that same night:
///
/// * [HeritageNight]: the dusk sky over the blurred page, with its stars;
/// * [CapizWindow]: a lit capiz window behind the scene, its panes lighting
///   from the middle outwards as the pop-up opens, as the town's windows
///   light up in the film;
/// * [CapizEmbers]: capiz panes drifting up like the film's embers;
/// * [GoldFlareRule]: the gold flare under the title, as under the film's
///   name.
///
/// All painted, nothing loaded. [time] is in seconds on the pop-up's own
/// clock (the ambient loop after it ends); under reduced motion it holds
/// still and every pane is lit.

/// The night sky, faded in by [amount] (the scrim's own fade).
class HeritageNight extends StatelessWidget {
  final double amount;
  final double time;
  final bool exception;

  const HeritageNight({super.key, required this.amount, required this.time, this.exception = false});

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _NightPainter(amount, time, exception), size: Size.infinite);
}

class _NightPainter extends CustomPainter {
  final double amount;
  final double time;
  final bool exception;
  _NightPainter(this.amount, this.time, this.exception);

  static final _stars = () {
    final r = math.Random(1569); // the seal's year
    return [
      for (var i = 0; i < 46; i++)
        (x: r.nextDouble(), y: math.pow(r.nextDouble(), 1.6) * 0.5, s: 0.6 + r.nextDouble() * 1.1, p: r.nextDouble() * math.pi * 2, k: 0.6 + r.nextDouble() * 1.4),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    if (amount <= 0) return;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(rect.topCenter, rect.bottomCenter, [
          _a(StatusPopupColors.nightTop, amount),
          _a(StatusPopupColors.nightMid, amount),
          _a(StatusPopupColors.nightBottom, amount),
        ], const [0, 0.55, 1]),
    );
    final star = Paint();
    final dim = exception ? 0.6 : 1.0;
    for (final s in _stars) {
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(time * s.k + s.p));
      star.color = StatusPopupColors.star.withValues(alpha: (0.55 * twinkle * amount * dim).clamp(0, 1));
      canvas.drawCircle(Offset(s.x * size.width, s.y * size.height), s.s, star);
    }
  }

  @override
  bool shouldRepaint(_NightPainter old) => old.amount != amount || old.time != time || old.exception != exception;
}

Color _a(Color c, double f) => c.withValues(alpha: c.a * f);

/// A lit capiz window behind a scene: [cols] x [rows] panes in a dark wooden
/// lattice, glowing from the middle and fading into the night at its edges
/// so it never boxes the scene in. [ms] is the pop-up's clock: the panes
/// light from the middle outwards between 150 and ~900 ms. [dim] lowers the
/// light for the exceptions (flagged, rejected).
class CapizWindow extends StatelessWidget {
  final double ms;
  final double time;
  final bool still;
  final double dim;
  final Size size;

  const CapizWindow({
    super.key,
    required this.ms,
    required this.time,
    this.still = false,
    this.dim = 1,
    this.size = const Size(340, 300),
  });

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: CustomPaint(size: size, painter: _CapizPainter(still ? 1e9 : ms, still ? 0 : time, dim)));
}

class _CapizPainter extends CustomPainter {
  final double ms;
  final double time;
  final double dim;
  _CapizPainter(this.ms, this.time, this.dim);

  static const _cols = 6;
  static const _rows = 5;
  static const _pane = 42.0;
  static const _bar = 8.0;

  static double _ease(double t) => 1 - math.pow(1 - t.clamp(0.0, 1.0), 3).toDouble();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final w = _cols * _pane + (_cols - 1) * _bar;
    final h = _rows * _pane + (_rows - 1) * _bar;
    final origin = c - Offset(w / 2, h / 2);
    final maxD = Offset(w / 2, h / 2).distance;

    // The lamplight the window throws, rising with the panes.
    final glowIn = _ease((ms - 150) / 700);
    if (glowIn > 0) {
      final r = size.shortestSide * 0.62;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = ui.Gradient.radial(c, r, [
            StatusPopupColors.haloGlow.withValues(alpha: 0.30 * glowIn * dim),
            StatusPopupColors.haloGlow.withValues(alpha: 0.10 * glowIn * dim),
            StatusPopupColors.haloGlow.withValues(alpha: 0),
          ], const [0, 0.5, 1]),
      );
    }

    final pane = Paint();
    final lattice = Paint()
      ..color = StatusPopupColors.lattice
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    // The wooden lattice behind the panes, fading out with them.
    final frameIn = _ease(ms / 300);
    final frame = Rect.fromCenter(center: c, width: w + _bar * 2, height: h + _bar * 2);
    canvas.drawRect(
      frame,
      Paint()
        ..shader = ui.Gradient.radial(c, maxD * 1.05, [
          StatusPopupColors.lattice.withValues(alpha: 0.92 * frameIn),
          StatusPopupColors.lattice.withValues(alpha: 0.7 * frameIn),
          StatusPopupColors.lattice.withValues(alpha: 0),
        ], const [0, 0.6, 1]),
    );
    for (var row = 0; row < _rows; row++) {
      for (var col = 0; col < _cols; col++) {
        final r = Rect.fromLTWH(origin.dx + col * (_pane + _bar), origin.dy + row * (_pane + _bar), _pane, _pane);
        final d = (r.center - c).distance / maxD;
        // Solid in the middle, fading into the night at the window's rim...
        final edge = (1 - d).clamp(0.0, 1.0);
        final opacity = (edge * 2.4).clamp(0.0, 1.0) * frameIn;
        if (opacity <= 0.01) continue;
        // ...lit from the middle outwards, each pane a little apart...
        final seed = (row * 7 + col * 13) % 5;
        final lit = _ease((ms - 150 - d * 520 - seed * 35) / 260);
        // ...a lamp flickering behind the shell, the rim in shadow.
        final flicker = 0.93 + 0.07 * math.sin(time * (1.7 + seed * 0.31) + row + col * 1.3);
        final k = lit * flicker * dim * (0.45 + 0.55 * math.pow(edge, 0.7));
        Color tone(Color litColor) =>
            Color.lerp(StatusPopupColors.capizUnlit, litColor, k)!.withValues(alpha: opacity);
        pane.shader = ui.Gradient.radial(r.center.translate(-r.width * 0.12, -r.height * 0.15), r.width * 0.8, [
          tone(StatusPopupColors.capizCore),
          tone(StatusPopupColors.capizWarm),
          tone(StatusPopupColors.capizEdge),
        ], const [0, 0.55, 1]);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), pane);
        lattice.color = StatusPopupColors.lattice.withValues(alpha: 0.6 * opacity);
        canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), lattice);
      }
    }
  }

  @override
  bool shouldRepaint(_CapizPainter old) => old.ms != ms || old.time != time || old.dim != dim;
}

/// Capiz panes drifting up the screen, as the film's window folds into
/// embers. [amount] fades them with the night; [dim] thins them for the
/// exceptions.
class CapizEmbers extends StatelessWidget {
  final double amount;
  final double time;
  final double dim;

  const CapizEmbers({super.key, required this.amount, required this.time, this.dim = 1});

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: CustomPaint(painter: _EmberPainter(amount, time, dim), size: Size.infinite));
}

class _EmberPainter extends CustomPainter {
  final double amount;
  final double time;
  final double dim;
  _EmberPainter(this.amount, this.time, this.dim);

  static final _embers = () {
    final r = math.Random(52); // Albay's area code
    return [
      for (var i = 0; i < 18; i++)
        (
          x: r.nextDouble(),
          period: 9 + r.nextDouble() * 7,
          phase: r.nextDouble(),
          size: 4 + r.nextDouble() * 6,
          sway: 8 + r.nextDouble() * 18,
          spin: (r.nextBool() ? 1 : -1) * (0.3 + r.nextDouble() * 0.8),
          a: 0.35 + r.nextDouble() * 0.45,
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    if (amount <= 0) return;
    final paint = Paint();
    final shown = (dim * _embers.length).round();
    for (var i = 0; i < shown; i++) {
      final e = _embers[i];
      final p = (time / e.period + e.phase) % 1.0;
      final y = size.height * (1.08 - p * 1.2);
      final x = e.x * size.width + math.sin((p * 2 + e.phase) * math.pi * 2) * e.sway;
      // In over the first fifth, out over the last third.
      final life = math.min(p / 0.2, (1 - p) / 0.33).clamp(0.0, 1.0);
      final a = e.a * life * amount * dim;
      if (a <= 0.01) continue;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(time * e.spin + e.phase * 6);
      final r = Rect.fromCenter(center: Offset.zero, width: e.size, height: e.size);
      paint.shader = ui.Gradient.linear(r.topLeft, r.bottomRight, [
        StatusPopupColors.emberCore.withValues(alpha: a),
        StatusPopupColors.ember.withValues(alpha: a),
        StatusPopupColors.emberEdge.withValues(alpha: a * 0.9),
      ], const [0, 0.5, 1]);
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(e.size * 0.12)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_EmberPainter old) => old.amount != amount || old.time != time || old.dim != dim;
}

/// The gold flare under the title: a hot core fading to Mayon Gold and out,
/// drawn from the middle as [progress] goes from 0 to 1.
class GoldFlareRule extends StatelessWidget {
  final double progress;
  final double width;

  const GoldFlareRule({super.key, required this.progress, this.width = 132});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: width,
      height: 8,
      child: CustomPaint(painter: _RulePainter(progress.clamp(0.0, 1.0))),
    ),
  );
}

class _RulePainter extends CustomPainter {
  final double progress;
  _RulePainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final c = size.center(Offset.zero);
    final half = size.width / 2 * progress;
    final a = Offset(c.dx - half, c.dy);
    final b = Offset(c.dx + half, c.dy);
    final colors = [
      StatusPopupColors.rule.withValues(alpha: 0),
      StatusPopupColors.rule,
      StatusPopupColors.ruleCore,
      StatusPopupColors.rule,
      StatusPopupColors.rule.withValues(alpha: 0),
    ];
    const stops = [0.0, 0.3, 0.5, 0.7, 1.0];
    canvas.drawLine(
      a,
      b,
      Paint()
        ..shader = ui.Gradient.linear(a, b, colors, stops)
        ..strokeWidth = 4
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3)
        ..color = StatusPopupColors.rule.withValues(alpha: 0.6),
    );
    canvas.drawLine(
      a,
      b,
      Paint()
        ..shader = ui.Gradient.linear(a, b, colors, stops)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RulePainter old) => old.progress != progress;
}
