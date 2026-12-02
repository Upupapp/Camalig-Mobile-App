import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../theme/opening_colors.dart';
import '../../widgets/seal_badge.dart';

/// The opening film (owner, 2026-12-01: the "Camalig Opening Animation"
/// prototype), played by [SplashScreen] before the welcome pages.
///
/// One continuous shot, drawn for a 360 x 760 phone and scaled to cover any
/// screen: a drop breaks the still water of Sumlang Lake (0 - 0.8 s); the swell rises
/// into a wave that washes Mayon Volcano into view (0.8 - 1.8 s); rice and
/// palm grow where it fell (1.8 - 2.8 s); Mayon, rice and palm glide into the
/// seal as a ripple opens it (2.8 - 4.0 s); the seal lifts, a gold flare draws
/// the tagline's rules and the name rises (4.0 - 5.0 s). The prototype's last
/// scene, the tide becoming a sign-up sheet, is left out by the owner's
/// choice: the welcome pages follow instead.
///
/// The sea and the wave are fragment shaders (shaders/opening_*.frag); where
/// shaders cannot load, the sea is a still gradient and the wave is left out.
/// Everything else is painted here from the prototype's own drawing code. The
/// seal is a widget, the welcome pages' [SealBadge], so it can fly into their
/// header when the film hands over.
class OpeningFilm extends StatefulWidget {
  const OpeningFilm({super.key, required this.time});

  /// Seconds into the film. Past [end] only the sea keeps moving.
  final double time;

  /// The film's length: the name and tagline are fully in.
  static const end = 5.0;

  /// The name over the sea.
  static const title = 'BAYAN NG CAMALIG';
  static const tagline = 'THE HERITAGE TOWN OF ALBAY';

  /// Starts loading the shaders and artwork, so the first frames have them.
  static Future<void> preload() => _FilmAssets.load();

  @override
  State<OpeningFilm> createState() => _OpeningFilmState();
}

class _OpeningFilmState extends State<OpeningFilm> {
  @override
  void initState() {
    super.initState();
    if (!_FilmAssets.ready) {
      unawaited(_FilmAssets.load().then((_) {
        if (mounted) setState(() {});
      }));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.time;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final scale = math.max(size.width / _w, size.height / _h);
        final offset = Offset((size.width - _w * scale) / 2, (size.height - _h * scale) / 2);
        Widget design(Widget child) => Positioned(
          left: offset.dx,
          top: offset.dy,
          width: _w * scale,
          height: _h * scale,
          child: FittedBox(fit: BoxFit.fill, child: SizedBox(width: _w, height: _h, child: child)),
        );

        final seal = _SealGeom.at(t);
        final k = _zoom(t);
        final sealCy = _cy + k * (seal.y - _cy);
        final sealR = seal.r * k;

        final tp = _oC(_seg(t, 4.15, 4.7));
        final gp = _oC(_seg(t, 4.3, 4.85));

        return Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _SeaPainter(t, scale, offset)),
            design(CustomPaint(painter: _FilmPainter(t, _FilmAssets.map, _FilmAssets.edge))),
            design(
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: _cx - sealR,
                    top: sealCy - sealR,
                    width: sealR * 2,
                    height: sealR * 2,
                    child: Opacity(
                      opacity: seal.a,
                      alwaysIncludeSemantics: true,
                      child: ClipPath(
                        clipper: _RippleClipper(seal.rr, t),
                        child: Hero(
                          tag: camaligSealHeroTag,
                          flightShuttleBuilder: sealFlightShuttle,
                          child: SealBadge(shadow: seal.rr, semanticLabel: 'Official seal of the Municipality of Camalig'),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            design(CustomPaint(painter: _LightPainter(t))),
            CustomPaint(painter: _WavePainter(t, scale, offset)),
            design(
              Stack(
                children: [
                  Positioned(
                    left: 15,
                    width: _w - 30,
                    top: 432 + 14 * (1 - tp),
                    child: Opacity(
                      opacity: tp,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          OpeningFilm.title,
                          textAlign: TextAlign.center,
                          style: AppTypography.openingTitle.copyWith(
                            shadows: [Shadow(color: OpeningColors.textShade.withValues(alpha: 0.85), blurRadius: 14, offset: const Offset(0, 2))],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    width: _w,
                    top: 474 + 12 * (1 - gp),
                    child: Opacity(
                      opacity: gp,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _Rule(grow: gp, from: Alignment.centerRight),
                          const SizedBox(width: 10),
                          // Shrinks rather than overflows at a large text size.
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                OpeningFilm.tagline,
                                style: AppTypography.openingTagline.copyWith(
                                  shadows: [Shadow(color: OpeningColors.textShade.withValues(alpha: 0.95), blurRadius: 10, offset: const Offset(0, 1))],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _Rule(grow: gp, from: Alignment.centerLeft),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// One of the gold rules either side of the tagline, drawn out from the text.
class _Rule extends StatelessWidget {
  const _Rule({required this.grow, required this.from});

  final double grow;
  final Alignment from;

  @override
  Widget build(BuildContext context) => Transform.scale(
    scaleX: grow,
    alignment: from,
    child: Container(width: 26, height: 1.5, color: OpeningColors.gold),
  );
}

// ---------------------------------------------------------------------------
// The film's clock: the prototype's own timings and easings.

const _w = 360.0, _h = 760.0;
const _hor = 440.0, _imp = 488.0, _cx = 180.0, _cy = 330.0;

double _cl(double x) => x.clamp(0.0, 1.0);
double _seg(double t, double a, double b) => _cl((t - a) / (b - a));
double _lerp(double a, double b, double p) => a + (b - a) * p;
double _oC(double p) => 1 - math.pow(1 - p, 3).toDouble();
double _oQ(double p) => 1 - math.pow(1 - p, 5).toDouble();
double _ioC(double p) => p < .5 ? 4 * p * p * p : 1 - math.pow(-2 * p + 2, 3) / 2;
double _iQ(double p) => p * p;

/// Where the wave's head is.
double _tipX(double t) => _lerp(-30, 470, _ioC(_seg(t, .78, 1.9)));

/// The whole scene breathes in, very slightly, and back by 4.2 s.
double _zoom(double t) => 1 + .045 * math.sin(math.pi * _seg(t, 0, 4.2));

/// The seal's centre height, radius, how far its ripple has opened, and
/// opacity, at [t].
class _SealGeom {
  const _SealGeom(this.y, this.r, this.rr, this.a);

  factory _SealGeom.at(double t) {
    final u = _ioC(_seg(t, 4.0, 4.6));
    final s = .92 + .08 * _oQ(_seg(t, 3.0, 3.9));
    return _SealGeom(_cy - 40 * u, 115 * s, _oC(_seg(t, 3.0, 3.65)), _seg(t, 3.0, 3.1));
  }

  final double y, r, rr, a;
}

/// The prototype's seeded randomness, so the drop's crown and the wave's
/// spray fall the same way every time.
class _Rnd {
  int _seed = 7;
  double next() {
    _seed = _seed * 16807 % 2147483647;
    return _seed / 2147483647;
  }
}

class _Crown {
  const _Crown(this.vx, this.vy, this.r);
  final double vx, vy, r;
}

class _Spray {
  const _Spray(this.b, this.dy, this.vx, this.vy, this.r);
  final double b, dy, vx, vy, r;
}

/// The crown's droplets, then the spray's, from one seeded sequence in the
/// prototype's order.
final ({List<_Crown> crown, List<_Spray> spray}) _particles = () {
  final rnd = _Rnd();
  final crown = <_Crown>[];
  for (var i = 0; i < 9; i++) {
    final vx = (-1 + 2 * i / 8) * 62 * (.7 + rnd.next() * .5);
    final vy = -(70 + rnd.next() * 60);
    final r = 1 + rnd.next() * 1.1;
    crown.add(_Crown(vx, vy, r));
  }
  final spray = <_Spray>[];
  for (var i = 0; i < 30; i++) {
    final dy = rnd.next() * 60 - 40;
    final vx = 40 + rnd.next() * 90;
    final vy = -(30 + rnd.next() * 80);
    final r = .7 + rnd.next() * 1.4;
    spray.add(_Spray(.9 + i * .03, dy, vx, vy, r));
  }
  return (crown: crown, spray: spray);
}();

// ---------------------------------------------------------------------------
// Shaders and artwork, loaded once.

class _FilmAssets {
  static ui.FragmentProgram? sea;
  static ui.FragmentProgram? wave;
  static ui.Image? map;
  static ui.Image? edge;
  static bool ready = false;
  static Future<void>? _loading;

  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      sea = await ui.FragmentProgram.fromAsset('shaders/opening_sea.frag');
    } catch (_) {
      // The still sea stands in.
    }
    try {
      wave = await ui.FragmentProgram.fromAsset('shaders/opening_wave.frag');
    } catch (_) {
      // No wave; the map still appears with the sweep of light.
    }
    map = await _image('assets/images/opening/map.webp');
    edge = await _image('assets/images/opening/map_edge.webp');
    ready = true;
  }

  static Future<ui.Image?> _image(String asset) async {
    try {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      return (await codec.getNextFrame()).image;
    } catch (_) {
      return null;
    }
  }
}

// ---------------------------------------------------------------------------
// The sea: a shader over the whole screen, mapped onto the design space.

class _SeaPainter extends CustomPainter {
  _SeaPainter(this.t, this.scale, this.offset);

  final double t, scale;
  final Offset offset;

  @override
  void paint(Canvas canvas, Size size) {
    final a = _seg(t, 0, .8);
    final swA = _seg(t, .78, .95) * (1 - _seg(t, 1.8, 2.3));
    final program = _FilmAssets.sea;
    if (program != null) {
      final shader = program.fragmentShader()
        ..setFloat(0, t)
        ..setFloat(1, a)
        ..setFloat(2, _hor)
        ..setFloat(3, _tipX(t))
        ..setFloat(4, swA)
        ..setFloat(5, 1)
        ..setFloat(6, .5)
        ..setFloat(7, scale)
        ..setFloat(8, offset.dx)
        ..setFloat(9, offset.dy);
      canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
      return;
    }
    canvas.drawRect(Offset.zero & size, Paint()..color = OpeningColors.navy);
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.scale(scale);
    canvas.drawRect(
      const Rect.fromLTRB(-2000, _hor, 2360, 2000),
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, _hor), const Offset(0, _h), [
          OpeningColors.seaFallbackTop.withValues(alpha: a),
          OpeningColors.seaFallbackDeep.withValues(alpha: a),
        ]),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SeaPainter old) => old.t != t || old.scale != scale || old.offset != offset;
}

// ---------------------------------------------------------------------------
// The wave: its own shader layer, made of the same sea water.

class _WavePainter extends CustomPainter {
  _WavePainter(this.t, this.scale, this.offset);

  final double t, scale;
  final Offset offset;

  @override
  void paint(Canvas canvas, Size size) {
    final a = _seg(t, .78, .95) * (1 - _seg(t, 2.05, 2.45));
    final program = _FilmAssets.wave;
    if (a <= 0 || program == null) return;
    final shader = program.fragmentShader()
      ..setFloat(0, t)
      ..setFloat(1, _tipX(t))
      ..setFloat(2, _ioC(_seg(t, 1.75, 2.4)))
      ..setFloat(3, a)
      ..setFloat(4, scale)
      ..setFloat(5, offset.dx)
      ..setFloat(6, offset.dy);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.t != t || old.scale != scale || old.offset != offset;
}

// ---------------------------------------------------------------------------
// The foreground: the drop, the map, the spray, the rice and the palm.

Color _cloud(double a) => OpeningColors.cloud.withValues(alpha: _cl(a));

class _FilmPainter extends CustomPainter {
  _FilmPainter(this.t, this.map, this.edge);

  final double t;
  final ui.Image? map;
  final ui.Image? edge;

  @override
  void paint(Canvas canvas, Size size) {
    final k = _zoom(t);
    canvas.save();
    canvas.translate(_cx, _cy);
    canvas.scale(k);
    canvas.translate(-_cx, -_cy);
    _drop(canvas);
    _map(canvas);
    _splash(canvas);
    _Land(t).paint(canvas);
    canvas.restore();
  }

  void _drop(Canvas canvas) {
    if (t < .5) {
      final f = _iQ(_seg(t, .12, .5)), y = _lerp(70, _imp - 6, f), a = _seg(t, .04, .14);
      // Its reflection rises to meet it.
      final ry = _imp + (_imp - y) * .32, ra = a * .5 * f;
      canvas.save();
      canvas.translate(_cx + math.sin(t * 30) * .6, ry);
      canvas.scale(1, -.55);
      _dropShape(canvas, ra);
      canvas.restore();
      canvas.drawRect(
        Rect.fromLTWH(_cx - .6, y - 30 * f, 1.2, 30 * f),
        Paint()..shader = ui.Gradient.linear(Offset(0, y - 30), Offset(0, y), [_cloud(0), _cloud(.3 * a)]),
      );
      canvas.save();
      canvas.translate(_cx, y);
      canvas.scale(1, 1 + .3 * f);
      _dropShape(canvas, a);
      canvas.restore();
      return;
    }
    final fl = _seg(t, .5, .9);
    if (fl < 1) {
      canvas.save();
      canvas.translate(_cx, _imp);
      canvas.scale(1, .24);
      canvas.drawCircle(
        Offset.zero,
        46,
        Paint()..shader = ui.Gradient.radial(Offset.zero, 46, [_cloud(math.sin(math.pi * fl) * .6), _cloud(0)]),
      );
      canvas.restore();
    }
    final a = t - .5;
    if (a < .55) {
      final paint = Paint()..color = _cloud(.9 * (1 - a / .55));
      for (final c in _particles.crown) {
        final y = _imp + c.vy * a + 230 * a * a;
        if (y > _imp + 1) continue;
        canvas.drawOval(Rect.fromCenter(center: Offset(_cx + c.vx * a, y), width: c.r * 2, height: c.r * 2.6), paint);
      }
    }
    final j = _seg(t, .58, .95);
    if (j > 0 && j < 1) {
      canvas.save();
      canvas.translate(_cx, _imp - 40 * math.sin(math.pi * j));
      canvas.scale(.45);
      _dropShape(canvas, 1 - j * .5);
      canvas.restore();
    }
  }

  void _dropShape(Canvas canvas, double alpha) {
    if (alpha <= 0) return;
    final path = Path()
      ..moveTo(0, -12)
      ..cubicTo(3, -6, 6.5, -1, 6.5, 3)
      ..arcTo(Rect.fromCircle(center: const Offset(0, 3), radius: 6.5), 0, math.pi, false)
      ..cubicTo(-6.5, -1, -3, -6, 0, -12)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(0, 2),
          8,
          [
            OpeningColors.blue.withValues(alpha: .25 * alpha),
            OpeningColors.dropLight.withValues(alpha: .55 * alpha),
            _cloud(.95 * alpha),
          ],
          const [0, .7, 1],
          TileMode.clamp,
          null,
          const Offset(-1, 3),
          1,
        ),
    );
    canvas.save();
    canvas.translate(-2.2, 1);
    canvas.rotate(-.4);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 2.6, height: 4),
      Paint()..color = AppColors.surface.withValues(alpha: .95 * alpha),
    );
    canvas.restore();
  }

  /// Spray thrown off the wave's crest.
  void _splash(Canvas canvas) {
    final strength = _seg(t, .78, .98) * (1 - _seg(t, 1.85, 2.3));
    if (strength <= 0) return;
    for (final s in _particles.spray) {
      final a = t - s.b;
      if (a < 0 || a > .7) continue;
      canvas.drawCircle(
        Offset(_tipX(s.b) - 8 + s.vx * a, _cy - 20 + s.dy + s.vy * a + 260 * a * a),
        s.r,
        Paint()..color = _cloud((1 - a / .7) * .8 * strength),
      );
    }
  }

  /// Mayon (tool/opening_art/mayon.py), washed into view behind the wave's head, then gliding
  /// into its place on the seal.
  void _map(Canvas canvas) {
    final image = map;
    final tx = _tipX(t);
    if (image == null || tx < 60) return;
    final mq = _ioC(_seg(t, 2.85, 3.45)), alpha = 1 - _seg(t, 3.2, 3.55);
    if (alpha <= 0) return;
    final s = _lerp(1.04, 1, _oC(_seg(t, 1.4, 2.3))) * _lerp(1, .345, mq);

    canvas.save();
    if (tx < 520) {
      final clip = Path()..moveTo(-10, 120);
      for (var y = 120.0; y <= 520; y += 8) {
        clip.lineTo(tx - 60 + 10 * math.sin(y / 17 + t * 8) + 5 * math.sin(y / 7 - t * 11), y);
      }
      clip
        ..lineTo(-10, 520)
        ..close();
      canvas.clipPath(clip);
    }
    canvas.translate(_cx - 4.6 * mq, _cy - 10 * mq);
    canvas.scale(s);
    const box = Rect.fromLTWH(-115, -150, 230, 300);
    final src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());

    // The land, tinted sage while it is wet, with a band of light passing
    // down it as it dries: both only on the land itself.
    canvas.saveLayer(box, Paint()..color = AppColors.surface.withValues(alpha: alpha));
    canvas.drawImageRect(image, src, box, Paint()..filterQuality = FilterQuality.medium);
    canvas.drawRect(box, Paint()
      ..blendMode = BlendMode.srcATop
      ..color = OpeningColors.blue.withValues(alpha: .5 * (1 - _seg(t, 1.2, 2.3))));
    final sy = _lerp(-80, 380, _seg(t, 1.25, 2.5)) - 150;
    canvas.drawRect(
      Rect.fromLTWH(-115, sy - 50, 230, 80),
      Paint()
        ..blendMode = BlendMode.srcATop
        ..shader = ui.Gradient.linear(
          Offset(0, sy - 50),
          Offset(0, sy + 30),
          [_cloud(0), AppColors.surface.withValues(alpha: .6), _cloud(0)],
          const [0, .75, 1],
        ),
    );
    canvas.restore();

    final edgeImage = edge;
    final edgeAlpha = alpha * _seg(t, 1.2, 1.9) * _lerp(.85, .4, _seg(t, 2.0, 2.6));
    if (edgeImage != null && edgeAlpha > 0) {
      canvas.drawImageRect(
        edgeImage,
        Rect.fromLTWH(0, 0, edgeImage.width.toDouble(), edgeImage.height.toDouble()),
        box,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = AppColors.surface.withValues(alpha: _cl(edgeAlpha)),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FilmPainter old) => old.t != t || old.map != map || old.edge != edge;
}

// ---------------------------------------------------------------------------
// Rice and palm, drawn in code so they grow, unfold and bend.

typedef _P = Offset;

_P _q(_P a, _P c, _P b, double u) =>
    Offset((1 - u) * (1 - u) * a.dx + 2 * (1 - u) * u * c.dx + u * u * b.dx, (1 - u) * (1 - u) * a.dy + 2 * (1 - u) * u * c.dy + u * u * b.dy);

_P _qt(_P a, _P c, _P b, double u) {
  final x = 2 * (1 - u) * (c.dx - a.dx) + 2 * u * (b.dx - c.dx);
  final y = 2 * (1 - u) * (c.dy - a.dy) + 2 * u * (b.dy - c.dy);
  final l = math.sqrt(x * x + y * y);
  return l == 0 ? const Offset(1, 0) : Offset(x / l, y / l);
}

class _Land {
  _Land(this.t);

  final double t;
  double _bend = 0, _bh = 220;

  /// Bends a point by the wind, more the higher it is.
  _P _bp(_P p) {
    final s = _cl(-p.dy / _bh);
    return Offset(p.dx + _bend * s * s, p.dy);
  }

  void paint(Canvas canvas) {
    if (t < 1.85) return;
    final mq = _ioC(_seg(t, 2.85, 3.5)), fade = 1 - _seg(t, 3.15, 3.5);
    if (fade <= 0) return;
    final push = 20 * math.exp(-math.max(0, t - 2.05) * 2.4) * _seg(t, 1.85, 2.05);
    final breeze = math.sin(t * 2.1) * 4 * _seg(t, 2.1, 2.6);

    canvas.save();
    canvas.translate(_lerp(24, 101, mq), _lerp(690, 365, mq));
    canvas.rotate(_lerp(0, .12, mq));
    canvas.scale(_lerp(1, .48, mq));
    _bend = push + breeze;
    _withAlpha(canvas, _seg(t, 1.85, 1.95) * fade, _rice);
    canvas.restore();

    final sc = _lerp(1, .72, mq);
    canvas.save();
    canvas.translate(_lerp(350, 275, mq), _lerp(700, 411, mq));
    canvas.rotate(_lerp(-.18, 0, _oC(_seg(t, 1.95, 2.6))));
    canvas.scale(sc);
    _bend = -(push * .7 + breeze * 1.3);
    _palm(canvas, _seg(t, 1.95, 2.05) * fade);
    canvas.restore();
  }

  void _withAlpha(Canvas canvas, double alpha, void Function(Canvas) draw) {
    if (alpha <= 0) return;
    if (alpha >= 1) return draw(canvas);
    canvas.saveLayer(null, Paint()..color = AppColors.surface.withValues(alpha: alpha));
    draw(canvas);
    canvas.restore();
  }

  /// A leaf blade: a tapered ribbon along a curve, with a light edge.
  void _blade(Canvas canvas, _P a, _P c, _P b, double w, double grow, Paint fill, Color edge) {
    if (grow <= 0) return;
    const n = 16;
    final left = <Offset>[], right = <Offset>[];
    for (var i = 0; i <= n; i++) {
      final u = i / n * grow, p = _q(a, c, b, u), tn = _qt(a, c, b, u);
      final ww = w * math.pow(math.sin(math.pi * math.min(.98, u * .92 + .04)), .7) * (u < grow - .02 ? 1 : .3);
      left.add(_bp(Offset(p.dx - tn.dy * ww, p.dy + tn.dx * ww)));
      right.add(_bp(Offset(p.dx + tn.dy * ww, p.dy - tn.dx * ww)));
    }
    final shape = Path()..addPolygon([...left, ...right.reversed], true);
    canvas.drawPath(shape, fill);
    canvas.drawPath(
      Path()..addPolygon(left, false),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..color = edge,
    );
  }

  void _curve(Canvas canvas, _P a, _P c, _P b, double grow, double width, Paint paint) {
    if (grow <= 0) return;
    final points = [for (var i = 0; i <= 18; i++) _bp(_q(a, c, b, i / 18 * grow))];
    canvas.drawPath(
      Path()..addPolygon(points, false),
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  static const _riceLeaves = [
    (Offset(0, 0), Offset(-10, -70), Offset(-44, -128), 6.5),
    (Offset(2, 0), Offset(20, -58), Offset(70, -92), 5.5),
    (Offset(0, 0), Offset(-4, -105), Offset(-24, -172), 5.0),
    (Offset(4, 0), Offset(44, -36), Offset(104, -54), 4.5),
    (Offset(0, 0), Offset(8, -80), Offset(14, -148), 4.5),
  ];

  static const _riceStems = [
    (a: Offset(3, 0), c: Offset(8, -120), b: Offset(26, -204), dc: Offset(96, -238), de: Offset(150, -118), ph: 0.0),
    (a: Offset(5, 0), c: Offset(16, -104), b: Offset(44, -178), dc: Offset(112, -196), de: Offset(168, -78), ph: 1.3),
    (a: Offset(1, 0), c: Offset(-2, -112), b: Offset(4, -192), dc: Offset(62, -228), de: Offset(98, -132), ph: 2.4),
  ];

  void _rice(Canvas canvas) {
    _bh = 230;
    final gs = _oC(_seg(t, 1.85, 2.45)), gl = _oC(_seg(t, 1.85, 2.4)), gp = _seg(t, 2.15, 2.8);
    final leaf = Paint()
      ..shader = ui.Gradient.linear(const Offset(0, 0), const Offset(0, -170), const [
        OpeningColors.riceLeafDark,
        OpeningColors.green,
        OpeningColors.riceLeafLight,
      ], const [0, .55, 1]);
    for (var i = 0; i < _riceLeaves.length; i++) {
      final l = _riceLeaves[i];
      _blade(canvas, l.$1, l.$2, l.$3, l.$4, _cl(gl * 1.15 - i * .06), leaf, OpeningColors.riceLeafEdge.withValues(alpha: .35));
    }
    final stem = ui.Gradient.linear(const Offset(0, 0), const Offset(0, -210), const [
      OpeningColors.riceStemBase,
      OpeningColors.riceStemMid,
      OpeningColors.riceHead,
    ], const [0, .7, 1]);
    for (final s in _riceStems) {
      _curve(canvas, s.a, s.c, s.b, gs, 2.2, Paint()..shader = stem);
      if (gs < 1) continue;
      final sway = math.sin(t * 2.4 + s.ph) * 3 * _seg(t, 2.2, 2.7);
      final de = Offset(s.de.dx + sway, s.de.dy + sway.abs() * .4);
      final pg = _oC(_cl(gp * 1.4 - s.ph * .08));
      _curve(canvas, s.b, s.dc, de, pg, 1.3, Paint()..color = OpeningColors.riceHead.withValues(alpha: .95));
      // Grains appear one by one along the drooping head.
      const ng = 13;
      for (var i = 0; i < ng; i++) {
        final u = .1 + i / ng * .9;
        final pop = _oC(_cl((pg - u) / .12 + .2));
        if (pop <= 0) continue;
        final p = _bp(_q(s.b, s.dc, de, u)), tn = _qt(s.b, s.dc, de, u);
        for (final side in const [-1.0, 1.0]) {
          final ang = math.atan2(tn.dy, tn.dx) + side * .75;
          final off = 4.6 * side;
          final sc = pop * (1 - u * .25);
          canvas.save();
          canvas.translate(p.dx - tn.dy * off, p.dy + tn.dx * off);
          canvas.rotate(ang);
          canvas.scale(sc);
          canvas.drawOval(Rect.fromCenter(center: const Offset(3, 0), width: 3.2, height: 1.8), Paint()..color = OpeningColors.grainHusk);
          canvas.drawOval(Rect.fromCenter(center: const Offset(8, 0), width: 11.6, height: 5.2), Paint()..color = OpeningColors.gold);
          canvas.drawOval(
            Rect.fromCenter(center: const Offset(7, -.9), width: 6, height: 1.8),
            Paint()..color = OpeningColors.grainShine.withValues(alpha: .9),
          );
          canvas.restore();
        }
      }
    }
  }

  void _frond(Canvas canvas, List<_P> rach, double gr, double gu, bool dark, double scale) {
    final a = rach[0], c = rach[1], b = rach[2];
    _curve(canvas, a, c, b, gr, 2.4 * scale, Paint()..color = dark ? OpeningColors.palmRachisShade : OpeningColors.palmRachisLight);
    const n = 17;
    for (var i = 0; i < n; i++) {
      final k = .1 + i / n * .88;
      if (k > gr) break;
      final open = _oC(_cl((gu - k * .55) / .45));
      final p = _q(a, c, b, k), tn = _qt(a, c, b, k);
      final len = (26 + 64 * math.sin(math.pi * (.15 + .75 * k))) * (1 - .25 * k) * scale, w = (5.2 - 2 * k) * scale;
      for (final side in const [-1.0, 1.0]) {
        final ang = side * _lerp(.06, 1.0 - .3 * k, open);
        final ca = math.cos(ang), sa = math.sin(ang);
        final dx = tn.dx * ca - tn.dy * sa, dy = tn.dx * sa + tn.dy * ca;
        final tip = Offset(p.dx + dx * len, p.dy + dy * len + len * .22 * open);
        final mid = Offset(p.dx + dx * len * .55, p.dy + dy * len * .55 - len * .06);
        final fill = dark
            ? (side > 0 ? OpeningColors.palmLeafShadeA : OpeningColors.palmLeafShadeB)
            : (side > 0 ? OpeningColors.palmLeafLight : OpeningColors.green);
        _blade(
          canvas,
          p,
          mid,
          tip,
          w,
          open > 0 ? 1 : 0,
          Paint()..color = fill,
          dark ? OpeningColors.palmEdgeShade.withValues(alpha: .15) : OpeningColors.palmEdgeLight.withValues(alpha: .42),
        );
      }
    }
  }

  void _palm(Canvas canvas, double alpha) {
    _bh = 210;
    final gr = _oC(_seg(t, 1.95, 2.45)), gu = _seg(t, 2.05, 2.85);
    _withAlpha(canvas, alpha * .85, (c) => _frond(c, const [Offset(0, 0), Offset(-8, -120), Offset(-58, -205)], gr, gu, true, .85));
    _withAlpha(canvas, alpha, (c) => _frond(c, const [Offset(0, 0), Offset(-34, -146), Offset(-168, -182)], gr, gu, false, 1));
  }
}

// ---------------------------------------------------------------------------
// Over the seal: its sweep of light and ripple rings, and the gold flare.

class _LightPainter extends CustomPainter {
  _LightPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final seal = _SealGeom.at(t);
    final k = _zoom(t);
    canvas.save();
    canvas.translate(_cx, _cy);
    canvas.scale(k);
    canvas.translate(-_cx, -_cy);
    final centre = Offset(_cx, seal.y);
    final r = seal.r;

    final sw = _seg(t, 3.6, 4.15);
    if (sw > 0 && sw < 1) {
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: centre, radius: r)));
      final bx = _lerp(-1.4, 1.4, _ioC(sw)) * r;
      canvas.drawRect(
        Rect.fromCircle(center: centre, radius: r),
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.linear(
            Offset(_cx + bx - 40, seal.y - 20),
            Offset(_cx + bx + 40, seal.y + 20),
            [_cloud(0), _cloud(.5), _cloud(0)],
            const [0, .5, 1],
          ),
      );
      canvas.restore();
    }

    for (final (start, blue) in const [(3.0, false), (3.16, true), (4.05, false)]) {
      final p = _seg(t, start, start + 1.0);
      if (p <= 0 || p >= 1) continue;
      final late = start > 4;
      final color = blue ? OpeningColors.blue : OpeningColors.cloud;
      canvas.drawCircle(
        centre,
        r * (late ? 1 : seal.rr) + 70 * _oC(p),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6 * (1 - p) + .5
          ..color = color.withValues(alpha: (1 - p) * (late ? .3 : .5)),
      );
    }
    canvas.restore();

    final p = _seg(t, 3.75, 4.35);
    if (p > 0 && p < 1) {
      final a = math.sin(math.pi * p);
      canvas.save();
      canvas.translate(_cx, 481);
      canvas.scale(_oC(p) * 180, 7);
      canvas.drawCircle(
        Offset.zero,
        1,
        Paint()
          ..shader = ui.Gradient.radial(Offset.zero, 1, [
            OpeningColors.flareCore.withValues(alpha: .95 * a),
            OpeningColors.gold.withValues(alpha: .85 * a),
            OpeningColors.gold.withValues(alpha: .22 * a),
            OpeningColors.gold.withValues(alpha: 0),
          ], const [0, .15, .5, 1]),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.t != t;
}

/// The seal opens as a ripple: a wavering circle growing to its full size.
class _RippleClipper extends CustomClipper<Path> {
  _RippleClipper(this.rr, this.t);

  final double rr, t;

  @override
  Path getClip(Size size) {
    if (rr >= 1) return Path()..addRect((Offset.zero & size).inflate(size.width));
    final c = size.center(Offset.zero), r = size.width / 2;
    final path = Path();
    for (var a = 0; a <= 72; a++) {
      final th = a / 72 * math.pi * 2;
      final rad = r * 1.02 * rr * (1 + .05 * (1 - rr) * math.sin(th * 7 + t * 9));
      final p = c + Offset(math.cos(th), math.sin(th)) * rad;
      a == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_RippleClipper old) => old.rr != rr || old.t != t;
}
