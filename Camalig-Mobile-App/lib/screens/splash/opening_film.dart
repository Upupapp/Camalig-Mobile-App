import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../theme/opening_colors.dart';
import '../../widgets/name_hero.dart';
import '../../widgets/seal_badge.dart';

/// The opening film (owner, 2026-12-02: the heritage-town animation, design
/// prototype in `design/welcome-animation/index.html`), played by
/// [SplashScreen] before the welcome pages.
///
/// Five seconds, one camera move, drawn for a 360 x 760 phone and scaled to
/// cover any screen:
///
/// * 0 - 1.5 s: the town fades up from Deep Forest (the launch window's
///   colour). The stone belfry, the church of St. John the Baptist and the
///   bahay na bato settle into frame under Mayon's silhouette as golden hour
///   turns to dusk; the capiz windows, the church door, the street lamps and
///   their reflections on the wet street light up.
/// * 1.8 - 2.85 s: the camera pushes into one lit capiz window until its
///   panes fill the screen.
/// * 2.85 - 5.0 s: the panes fold into embers over Deep Forest, the seal
///   ripples open, a gold flare draws the tagline's rules and the name rises.
///
/// The last frame is the one the welcome pages take over from: the seal is a
/// [SealBadge] under the shared Hero tag, so it flies into their header, and
/// the name flies with it into the header's wordmark ([camaligNameHeroTag]).
///
/// Everything is painted here in code. The stone, wood and clay are recorded
/// once into pictures and rasterised at the screen's resolution
/// ([_Art]); each frame then composes them with the light that changes.
class OpeningFilm extends StatelessWidget {
  const OpeningFilm({super.key, required this.time});

  /// Seconds into the film. Past [end] only the embers keep drifting.
  final double time;

  /// The film's length: the name and tagline are fully in.
  static const end = 5.0;

  /// The name and tagline over Deep Forest.
  static const title = 'MUNICIPALITY OF CAMALIG';
  static const tagline = 'THE HERITAGE TOWN OF ALBAY';

  /// Kept for [SplashScreen]: the film loads nothing from disk, so there is
  /// nothing to warm. Its artwork is rasterised on the first frame instead,
  /// at the size that frame needs.
  static Future<void> preload() async {}

  /// Frees the rasterised artwork once the film has handed over.
  static void release() => _Art.release();

  @override
  Widget build(BuildContext context) {
    final t = time;
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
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
        final tp = _oC(_seg(t, 3.5, 4.05));
        final gp = _oC(_seg(t, 3.65, 4.2));
        // The stage is cropped at the sides on a tall phone: the name and
        // tagline keep 32 clear of the edge that is actually visible.
        final visible = math.min(_w, size.width / scale);
        final side = (_w - visible) / 2 + 32;

        return Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _FilmPainter(t, scale, offset, (scale * dpr * 1.05).clamp(1.5, 3.2))),
            design(
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: _cx - seal.r,
                    top: seal.y - seal.r,
                    width: seal.r * 2,
                    height: seal.r * 2,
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
            design(
              Stack(
                children: [
                  Positioned(
                    left: side,
                    width: _w - side * 2,
                    top: 432 + 14 * (1 - tp),
                    height: 30,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Hero(
                          tag: camaligNameHeroTag,
                          createRectTween: nameRectTween,
                          flightShuttleBuilder: nameFlightShuttle,
                          child: Opacity(
                            opacity: tp,
                            child: Text(
                              OpeningFilm.title,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              softWrap: false,
                              style: AppTypography.openingTitle.copyWith(
                                shadows: [Shadow(color: OpeningColors.textShade.withValues(alpha: 0.85), blurRadius: 14, offset: const Offset(0, 2))],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: side,
                    width: _w - side * 2,
                    top: 474 + 12 * (1 - gp),
                    child: Opacity(
                      opacity: gp,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _Rule(grow: gp, from: Alignment.centerRight),
                          const SizedBox(width: 8),
                          // Shrinks rather than overflows at a large text size.
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                OpeningFilm.tagline,
                                maxLines: 1,
                                softWrap: false,
                                style: AppTypography.openingTagline.copyWith(
                                  shadows: [Shadow(color: OpeningColors.textShade.withValues(alpha: 0.95), blurRadius: 10, offset: const Offset(0, 1))],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _Rule(grow: gp, from: Alignment.centerLeft),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            IgnorePointer(child: CustomPaint(painter: _GrainPainter(t))),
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
    child: Container(width: 20, height: 1.5, color: OpeningColors.gold),
  );
}

// ---------------------------------------------------------------------------
// The film's clock and stage.

const _w = 360.0, _h = 760.0, _cx = 180.0;

double _cl(double x) => x.clamp(0.0, 1.0);
double _seg(double t, double a, double b) => _cl((t - a) / (b - a));
double _lerp(double a, double b, double p) => a + (b - a) * p;
double _oC(double p) => 1 - math.pow(1 - p, 3).toDouble();
double _ioC(double p) => p < .5 ? 4 * p * p * p : 1 - math.pow(-2 * p + 2, 3) / 2;
double _sm(double a, double b, double x) {
  final t = _cl((x - a) / (b - a));
  return t * t * (3 - 2 * t);
}

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, _cl(t))!;
Color _a(Color c, double alpha) => c.withValues(alpha: _cl(alpha) * c.a);

/// The hero capiz window the camera pushes into: 4 x 8 panes of 6 x 6.5.
const _hx = 304.0, _hy = 396.0, _pw = 6.0, _ph = 6.5, _hc = 4, _hr = 8;
const _hcx = _hx + _hc * _pw / 2, _hcy = _hy + _hr * _ph / 2;

/// How far the camera has pushed in when the panes fill the screen, and where
/// the window's centre then sits.
const _zoom = 18.0, _zx = 180.0, _zy = 380.0;

class _Window {
  const _Window(this.x, this.y, this.cols, this.rows, this.ph, {this.ventanilla = false, this.hero = false});
  final double x, y, ph;
  final int cols, rows;
  final bool ventanilla, hero;
  double get w => cols * _pw;
  double get h => rows * ph;
}

const _windows = [
  _Window(268, 396, 4, 8, 6.5, ventanilla: true),
  _Window(_hx, _hy, _hc, _hr, _ph, ventanilla: true, hero: true),
  _Window(340, 396, 4, 8, 6.5, ventanilla: true),
  _Window(2, 448, 3, 6, 6.4),
  _Window(44, 448, 3, 6, 6.4),
];

/// When each window lights: the hero first, then the rest one after another.
double _windowLight(double t, int i, bool hero) =>
    hero ? _oC(_seg(t, .7, 1.2)) : _oC(_seg(t, .8 + i * .07, 1.2 + i * .07));

/// The seal's centre height, radius, how far its ripple has opened, and
/// opacity, at [t]. Its last frame is the one the welcome pages fly it from.
class _SealGeom {
  const _SealGeom(this.y, this.r, this.rr, this.a);

  factory _SealGeom.at(double t) {
    final s = .92 + .08 * _oC(_seg(t, 3.05, 3.85));
    return _SealGeom(_lerp(330, 290, _ioC(_seg(t, 3.35, 3.85))), 115 * s, _oC(_seg(t, 3.05, 3.65)), _seg(t, 3.05, 3.13));
  }

  final double y, r, rr, a;
}

/// The prototype's seeded randomness, so the stone and the embers fall the
/// same way every time.
class _Rnd {
  _Rnd(this._seed);
  int _seed;
  double next() {
    _seed = _seed * 16807 % 2147483647;
    return _seed / 2147483647;
  }
}

double _hash(int x, int y) {
  var h = (x * 374761393 + y * 668265263) & 0xFFFFFFFF;
  h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF;
  return ((h ^ (h >> 16)) & 0xFFFFFFFF) / 4294967296;
}

// ---------------------------------------------------------------------------
// Artwork recorded once, rasterised at the screen's resolution.

class _Layer {
  _Layer(this.rect, this.res, this.picture, this.image);

  factory _Layer.make(double res, Rect rect, void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(res);
    canvas.translate(-rect.left, -rect.top);
    draw(canvas);
    final picture = recorder.endRecording();
    ui.Image? image;
    try {
      image = picture.toImageSync((rect.width * res).ceil(), (rect.height * res).ceil());
    } catch (_) {
      // Drawn from the picture itself instead.
    }
    return _Layer(rect, res, picture, image);
  }

  final Rect rect;
  final double res;
  final ui.Picture picture;
  final ui.Image? image;

  void draw(Canvas canvas, [double opacity = 1]) {
    if (opacity <= 0) return;
    final img = image;
    if (img != null) {
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        rect,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = AppColors.surface.withValues(alpha: _cl(opacity)),
      );
      return;
    }
    if (opacity < 1) canvas.saveLayer(rect, Paint()..color = AppColors.surface.withValues(alpha: opacity));
    canvas.save();
    canvas.translate(rect.left, rect.top);
    canvas.scale(1 / res);
    canvas.drawPicture(picture);
    canvas.restore();
    if (opacity < 1) canvas.restore();
  }

  void dispose() {
    image?.dispose();
    picture.dispose();
  }
}

class _Art {
  _Art(this.res)
    : mayon = _Layer.make(res, const Rect.fromLTRB(-40, 230, 400, 534), _paintMayon),
      treesDay = _Layer.make(res, const Rect.fromLTRB(-60, 380, 420, 560), (c) => _paintTrees(c, 0)),
      treesDusk = _Layer.make(res, const Rect.fromLTRB(-60, 380, 420, 560), (c) => _paintTrees(c, 1)),
      townDay = _Layer.make(res, _townRect, (c) => _paintTown(c, 0)),
      townDusk = _Layer.make(res, _townRect, (c) => _paintTown(c, 1)),
      grain = _grainImage();

  final double res;
  final _Layer mayon, treesDay, treesDusk, townDay, townDusk;
  final ui.Image? grain;

  static const _townRect = Rect.fromLTRB(-30, 300, 400, 575);
  static _Art? _current;

  /// The artwork at [res] pixels per stage unit, made again only when the
  /// resolution moves noticeably (a rotation, a resized window).
  static _Art of(double res) {
    final art = _current;
    if (art != null && (art.res - res).abs() < .3) return art;
    art?._dispose();
    return _current = _Art(res);
  }

  static void release() {
    _current?._dispose();
    _current = null;
  }

  void _dispose() {
    for (final l in [mayon, treesDay, treesDusk, townDay, townDusk]) {
      l.dispose();
    }
    grain?.dispose();
  }

  static ui.Image? _grainImage() {
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder);
    const n = 128;
    for (var level = 0; level < 6; level++) {
      final points = <Offset>[];
      for (var i = 0; i < n * n; i++) {
        final x = i % n, y = i ~/ n;
        if ((_hash(x, y) * 6).floor() == level) points.add(Offset(x + .5, y + .5));
      }
      c.drawPoints(
        ui.PointMode.points,
        points,
        Paint()
          ..strokeWidth = 1
          ..color = _mix(OpeningColors.shade, AppColors.surface, level / 5),
      );
    }
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(n, n);
    } catch (_) {
      return null;
    } finally {
      picture.dispose();
    }
  }
}

// Mayon: a concave cone, gullies running from the summit, ash above and green
// below, in the dusk haze.
void _paintMayon(Canvas c) {
  const cx = 150.0, ay = 238.0, by = 472.0, hw = 250.0, hh = by - ay;
  double prof(double x) {
    final u = (x - cx).abs() / hw;
    if (u >= 1) return by;
    final uu = math.sqrt(u * u + .0012);
    return by - hh * math.pow(1 - math.min(1, uu), 2.35);
  }

  final cone = Path()..moveTo(-40, 534);
  for (var x = -40.0; x <= 400; x += 1.5) {
    cone.lineTo(x, prof(x));
  }
  cone
    ..lineTo(400, 534)
    ..close();
  c.drawPath(
    cone,
    Paint()
      ..shader = ui.Gradient.linear(const Offset(cx - 70, 0), const Offset(cx + 70, 0), [
        OpeningColors.mayonShade,
        _mix(OpeningColors.mayonShade, OpeningColors.mayonLit, .45),
        OpeningColors.mayonLit,
      ], const [0, .5, 1]),
  );
  c.save();
  c.clipPath(cone);
  final rnd = _Rnd(41);
  for (var i = 0; i < 180; i++) {
    final ang = (rnd.next() - .5) * 2.5, len = 40 + rnd.next() * 230, start = 4 + rnd.next() * 20;
    final dx = math.sin(ang), dy = math.cos(ang);
    final light = ang > 0 && rnd.next() < .5;
    c.drawLine(
      Offset(cx + dx * start, ay + dy * start),
      Offset(cx + dx * len, ay + dy * len),
      Paint()
        ..strokeWidth = .35 + rnd.next() * .9
        ..color = light ? _a(OpeningColors.mayonAsh, .16 + rnd.next() * .14) : _a(OpeningColors.shade, .18 + rnd.next() * .2),
    );
  }
  c.drawRect(
    const Rect.fromLTRB(-40, ay - 4, 400, ay + hh * .34),
    Paint()
      ..shader = ui.Gradient.linear(const Offset(0, ay), const Offset(0, ay + hh * .34), [
        _a(OpeningColors.mayonAsh, .38),
        _a(OpeningColors.mayonAsh, 0),
      ]),
  );
  c.drawRect(
    const Rect.fromLTRB(-40, ay + hh * .42, 400, 534),
    Paint()
      ..shader = ui.Gradient.linear(const Offset(0, ay + hh * .42), const Offset(0, by), [
        _a(OpeningColors.mayonGreen, 0),
        _a(OpeningColors.mayonGreen, .8),
      ]),
  );
  c.drawRect(
    const Rect.fromLTRB(-40, ay + hh * .5, 400, 534),
    Paint()
      ..shader = ui.Gradient.linear(const Offset(0, ay + hh * .5), const Offset(0, by + 20), [
        _a(OpeningColors.mayonHaze, 0),
        _a(OpeningColors.mayonHaze, .4),
      ]),
  );
  c.restore();
  final rim = Path()..moveTo(cx + 2, prof(cx + 2));
  for (var x = cx + 2; x <= cx + hw * .8; x += 1.5) {
    rim.lineTo(x, prof(x));
  }
  c.drawPath(
    rim,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..shader = ui.Gradient.linear(Offset(cx, ay), Offset(cx + hw * .8, by), [_a(OpeningColors.gold, .55), _a(OpeningColors.gold, 0)]),
  );
}

// The tree line and coconut palms behind the town.
void _paintTrees(Canvas c, double dusk) {
  final line = Path()..moveTo(-60, 560);
  for (var x = -60; x <= 420; x += 6) {
    line.lineTo(x.toDouble(), 478 - (math.sin(x * .07)).abs() * 14 - math.sin(x * .23) * 4 - _hash(x, 8) * 6);
  }
  line
    ..lineTo(420, 560)
    ..close();
  c.drawPath(line, Paint()..color = _mix(OpeningColors.treesDay, OpeningColors.treesDusk, dusk));
  final rnd = _Rnd(77);
  final palm = _mix(OpeningColors.palmDay, OpeningColors.palmDusk, dusk);
  for (final (x, y, h) in const [(-6.0, 500.0, 70.0), (70.0, 508.0, 58.0), (238.0, 500.0, 64.0), (392.0, 504.0, 72.0)]) {
    _palm(c, x, y, h, palm, rnd);
  }
}

void _palm(Canvas c, double x, double y, double h, Color color, _Rnd rnd) {
  final lean = (rnd.next() - .5) * .5;
  final tx = x + lean * h * .6, ty = y - h;
  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..color = color;
  c.drawPath(
    Path()
      ..moveTo(x, y)
      ..quadraticBezierTo(x + lean * h * .1, y - h * .5, tx, ty),
    stroke..strokeWidth = math.max(.5, h * .045),
  );
  for (var a = 0; a < 9; a++) {
    final ang = -math.pi + a * (math.pi / 8) + (rnd.next() - .5) * .2, len = h * (.42 + rnd.next() * .12);
    final ex = tx + math.cos(ang) * len, ey = ty + math.sin(ang) * len * .45 + len * .38;
    final mx = tx + math.cos(ang) * len * .5, my = ty - len * .22;
    c.drawPath(
      Path()
        ..moveTo(tx, ty)
        ..quadraticBezierTo(mx, my, ex, ey),
      stroke..strokeWidth = math.max(.4, h * .03),
    );
    final leaflets = Path();
    for (var k = 1; k < 9; k++) {
      final u = k / 9;
      final qx = (1 - u) * (1 - u) * tx + 2 * (1 - u) * u * mx + u * u * ex;
      final qy = (1 - u) * (1 - u) * ty + 2 * (1 - u) * u * my + u * u * ey;
      leaflets
        ..moveTo(qx, qy)
        ..lineTo(qx + math.cos(ang + 1.3) * len * .18 * (1 - u * .5), qy + len * .16)
        ..moveTo(qx, qy)
        ..lineTo(qx + math.cos(ang - 1.3) * len * .18 * (1 - u * .5), qy + len * .16);
    }
    c.drawPath(leaflets, stroke..strokeWidth = math.max(.3, h * .012));
  }
}

// The town: the belfry and church of St. John the Baptist between two bahay
// na bato, at golden hour (0) or dusk (1).
Path _rect(double x, double y, double w, double h) => Path()..addRect(Rect.fromLTWH(x, y, w, h));
Path _arch(double x, double y, double w, double h) {
  final r = w / 2;
  return Path()
    ..moveTo(x, y + h)
    ..lineTo(x, y + r)
    ..arcTo(Rect.fromCircle(center: Offset(x + r, y + r), radius: r), math.pi, math.pi, false)
    ..lineTo(x + w, y + h)
    ..close();
}

void _stone(Canvas c, Path path, Rect b, Color base, int seed) {
  final rnd = _Rnd(seed);
  c.save();
  c.clipPath(path);
  c.drawRect(b, Paint()..color = base);
  final block = Paint();
  for (var y = b.top; y < b.bottom; y += 3.4) {
    var x = b.left - rnd.next() * 6;
    while (x < b.right) {
      final w = 4.5 + rnd.next() * 5, k = .82 + rnd.next() * .3, tint = rnd.next();
      var col = Color.from(alpha: 1, red: _cl(base.r * k), green: _cl(base.g * k), blue: _cl(base.b * k));
      if (tint < .15) col = _mix(col, OpeningColors.copper, .18);
      if (tint > .9) col = _mix(col, OpeningColors.sage, .18);
      c.drawRect(Rect.fromLTWH(x + .25, y + .25, w - .5, 2.9), block..color = col);
      c.drawRect(Rect.fromLTWH(x + .25, y + .25, w - .5, .5), block..color = _a(OpeningColors.stoneLight, .1));
      x += w;
    }
  }
  for (var i = 0; i < b.width * .5; i++) {
    final x = b.left + rnd.next() * b.width, y = b.top + rnd.next() * b.height * .8, l = 8 + rnd.next() * 40, w = .6 + rnd.next() * 2.4;
    c.drawRect(
      Rect.fromLTWH(x, y, w, l),
      Paint()..shader = ui.Gradient.linear(Offset(0, y), Offset(0, y + l), [_a(OpeningColors.stoneStreak, .32), _a(OpeningColors.stoneStreak, 0)]),
    );
  }
  c.drawRect(
    Rect.fromLTWH(b.left, b.bottom - 14, b.width, 14),
    Paint()
      ..shader = ui.Gradient.linear(Offset(0, b.bottom - 14), Offset(0, b.bottom), [
        _a(OpeningColors.forestLight, 0),
        _a(OpeningColors.forestLight, .45),
      ]),
  );
  c.restore();
}

void _cornice(Canvas c, double x, double y, double w, double h) {
  c.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = OpeningColors.stoneCornice);
  c.drawRect(Rect.fromLTWH(x, y, w, .7), Paint()..color = _a(OpeningColors.stoneLight, .35));
  c.drawRect(
    Rect.fromLTWH(x + 1, y + h, w - 2, 4),
    Paint()..shader = ui.Gradient.linear(Offset(0, y + h), Offset(0, y + h + 4), [_a(OpeningColors.forestDeep, .45), _a(OpeningColors.forestDeep, 0)]),
  );
}

void _hole(Canvas c, Path p) => c.drawPath(p, Paint()..color = OpeningColors.opening);

void _shrub(Canvas c, double x, double y, double w, double h, int seed) {
  final rnd = _Rnd(seed);
  for (var i = 0; i < w * 1.2; i++) {
    final px = x + rnd.next() * w, py = y - rnd.next() * h, r = 1 + rnd.next() * 2.6;
    c.drawCircle(Offset(px, py), r, Paint()..color = _a(_mix(OpeningColors.forest, OpeningColors.sage, rnd.next() * .6), .95));
  }
}

void _wood(Canvas c, double x, double y, double w, double h, int seed) {
  final rnd = _Rnd(seed);
  c.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = OpeningColors.woodDeep);
  for (var bx = x; bx < x + w; bx += 3) {
    final k = .8 + rnd.next() * .35;
    const base = OpeningColors.wood;
    c.drawRect(
      Rect.fromLTWH(bx + .2, y, 2.6, h),
      Paint()..color = Color.from(alpha: 1, red: _cl(base.r * k), green: _cl(base.g * k), blue: _cl(base.b * k)),
    );
    for (var j = 0; j < 3; j++) {
      c.drawRect(Rect.fromLTWH(bx + .4 + rnd.next() * 2, y + rnd.next() * h, .25, 4 + rnd.next() * 14), Paint()..color = _a(OpeningColors.woodGrain, .18));
    }
    c.drawRect(Rect.fromLTWH(bx, y, .3, h), Paint()..color = _a(OpeningColors.woodGrain, .35));
  }
}

void _tiles(Canvas c, List<Offset> pts, int seed) {
  final rnd = _Rnd(seed);
  final roof = Path()..addPolygon(pts, true);
  final top = pts.map((p) => p.dy).reduce(math.min), bottom = pts.map((p) => p.dy).reduce(math.max);
  c.save();
  c.clipPath(roof);
  for (var y = top; y < bottom; y += 2.4) {
    final k = .85 + rnd.next() * .25;
    Color shade(Color b) => Color.from(alpha: 1, red: _cl(b.r * k), green: _cl(b.g * k), blue: _cl(b.b * k));
    c.drawRect(
      Rect.fromLTWH(-40, y, 480, 2.5),
      Paint()..shader = ui.Gradient.linear(Offset(0, y), Offset(0, y + 2.4), [shade(OpeningColors.clayLight), shade(OpeningColors.clayDeep)]),
    );
    final line = Paint()..color = _a(OpeningColors.clayLine, .35);
    for (var x = -40 + rnd.next() * 3; x < 440; x += 3.2) {
      c.drawRect(Rect.fromLTWH(x, y, .35, 2.4), line);
    }
  }
  for (var i = 0; i < 40; i++) {
    c.drawRect(
      Rect.fromLTWH(-40 + rnd.next() * 480, top + rnd.next() * (bottom - top), 2 + rnd.next() * 5, 1 + rnd.next() * 1.5),
      Paint()..color = _a(OpeningColors.forestLight, .08 + rnd.next() * .12),
    );
  }
  c.restore();
  c.drawLine(
    pts.last,
    pts.first,
    Paint()
      ..strokeWidth = 1.2
      ..color = _a(OpeningColors.clayLine, .9),
  );
}

void _paintTown(Canvas c, double dusk) {
  const bounds = _Art._townRect;
  c.saveLayer(bounds, Paint());

  // The belfry.
  _stone(c, _rect(92, 440, 42, 120), const Rect.fromLTWH(92, 440, 42, 120), OpeningColors.stoneBelfry, 3);
  _stone(c, _rect(95, 398, 36, 42), const Rect.fromLTWH(95, 398, 36, 42), OpeningColors.stoneBelfryMid, 4);
  _stone(c, _rect(99, 362, 28, 36), const Rect.fromLTWH(99, 362, 28, 36), OpeningColors.stoneBelfryTop, 5);
  _cornice(c, 89, 436, 48, 5);
  _cornice(c, 92, 394, 42, 4);
  _cornice(c, 96, 358, 34, 4);
  _hole(c, _arch(105, 404, 16, 32));
  _hole(c, _arch(107, 368, 12, 26));
  c.drawPath(
    Path()
      ..moveTo(108, 428)
      ..quadraticBezierTo(108, 416, 113, 414)
      ..quadraticBezierTo(118, 416, 118, 428)
      ..close(),
    Paint()..color = OpeningColors.bell,
  );
  c.drawRect(const Rect.fromLTWH(114, 416, 1.2, 10), Paint()..color = _a(OpeningColors.gold, .25));
  final dome = Path()
    ..moveTo(99, 358)
    ..quadraticBezierTo(113, 330, 127, 358)
    ..close();
  _stone(c, dome, const Rect.fromLTWH(99, 334, 28, 24), OpeningColors.stoneDome, 6);
  final iron = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..color = OpeningColors.iron;
  c.drawPath(
    Path()
      ..moveTo(113, 336)
      ..lineTo(113, 322)
      ..moveTo(109, 326)
      ..lineTo(117, 326),
    iron,
  );

  // The church facade.
  _stone(c, _rect(134, 410, 116, 150), const Rect.fromLTWH(134, 410, 116, 150), OpeningColors.stoneFacade, 7);
  final pediment = Path()
    ..moveTo(130, 406)
    ..lineTo(192, 352)
    ..lineTo(254, 406)
    ..close();
  _stone(c, pediment, const Rect.fromLTWH(130, 352, 124, 54), OpeningColors.stonePediment, 8);
  c.drawPath(
    Path()
      ..moveTo(128, 407)
      ..lineTo(192, 350)
      ..lineTo(256, 407),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..color = OpeningColors.stoneTrim,
  );
  _cornice(c, 128, 404, 128, 6);
  _cornice(c, 134, 470, 116, 3);
  for (final (x, w) in const [(134.0, 6.0), (244.0, 6.0), (168.0, 4.0), (212.0, 4.0)]) {
    c.drawRect(Rect.fromLTWH(x, 410, w, 150), Paint()..color = _a(OpeningColors.stoneTrim, .35));
    c.drawRect(Rect.fromLTWH(x + w - .8, 410, .8, 150), Paint()..color = _a(OpeningColors.forestDeep, .18));
  }
  c.drawCircle(const Offset(192, 384), 7, Paint()..color = OpeningColors.opening);
  c.drawCircle(
    const Offset(192, 384),
    7,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = OpeningColors.stoneTrim,
  );
  c.drawPath(
    Path()
      ..moveTo(192, 350)
      ..lineTo(192, 334)
      ..moveTo(187, 339)
      ..lineTo(197, 339),
    iron..strokeWidth = 1.8,
  );
  _hole(c, _arch(146, 432, 12, 28));
  _hole(c, _arch(226, 432, 12, 28));
  _hole(c, _arch(188, 478, 8, 16));
  final door = _arch(177, 502, 30, 58);
  c.save();
  c.clipPath(door);
  _wood(c, 177, 502, 30, 58, 9);
  c.restore();
  c.drawPath(
    door,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = OpeningColors.stoneArch,
  );
  c.drawRect(const Rect.fromLTWH(191.6, 512, .8, 48), Paint()..color = OpeningColors.woodGrain);
  _shrub(c, 134, 560, 30, 8, 21);
  _shrub(c, 214, 560, 34, 7, 22);
  _shrub(c, 90, 560, 24, 9, 23);

  // The bahay na bato on the left.
  _stone(c, _rect(-24, 500, 112, 60), const Rect.fromLTWH(-24, 500, 112, 60), OpeningColors.stoneHouse, 10);
  _hole(c, _arch(6, 524, 20, 36));
  _hole(c, _arch(48, 524, 20, 36));
  c.drawRect(const Rect.fromLTWH(-26, 494, 116, 6), Paint()..color = OpeningColors.beam);
  c.drawRect(const Rect.fromLTWH(-22, 440, 108, 54), Paint()..color = OpeningColors.plaster);
  final stain = _Rnd(12);
  for (var i = 0; i < 60; i++) {
    c.drawRect(
      Rect.fromLTWH(-22 + stain.next() * 108, 440 + stain.next() * 54, 1 + stain.next() * 6, .6),
      Paint()..color = _a(OpeningColors.copper, stain.next() * .08),
    );
  }
  _tiles(c, const [Offset(-34, 440), Offset(-8, 414), Offset(74, 414), Offset(98, 440)], 13);

  // The hero bahay na bato: stone below, wood and capiz above.
  _stone(c, _rect(258, 480, 116, 80), const Rect.fromLTWH(258, 480, 116, 80), OpeningColors.stoneHero, 14);
  final zaguan = _arch(272, 512, 26, 48);
  c.save();
  c.clipPath(zaguan);
  _wood(c, 272, 512, 26, 48, 15);
  c.restore();
  c.drawPath(
    zaguan,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = OpeningColors.stoneArch,
  );
  _hole(c, _arch(318, 522, 16, 30));
  _hole(c, _arch(346, 522, 16, 30));
  c.drawRect(const Rect.fromLTWH(254, 474, 124, 7), Paint()..color = OpeningColors.beam);
  _wood(c, 256, 382, 120, 92, 16);
  c.drawRect(const Rect.fromLTWH(256, 388, 120, 1.2), Paint()..color = _a(OpeningColors.woodGrain, .45));
  c.drawRect(const Rect.fromLTWH(256, 468, 120, 1.4), Paint()..color = _a(OpeningColors.woodGrain, .45));
  _tiles(c, const [Offset(246, 383), Offset(272, 350), Offset(360, 350), Offset(386, 383)], 17);
  c.drawRect(
    const Rect.fromLTWH(256, 383, 120, 9),
    Paint()..shader = ui.Gradient.linear(const Offset(0, 383), const Offset(0, 392), [_a(OpeningColors.forestDeep, .6), _a(OpeningColors.forestDeep, 0)]),
  );
  for (final w in _windows) {
    c.drawRect(Rect.fromLTWH(w.x - 2, w.y - 2, w.w + 4, w.h + 4), Paint()..color = OpeningColors.casing);
    if (!w.ventanilla) continue;
    c.drawRect(Rect.fromLTWH(w.x - 2, w.y + w.h + 4, w.w + 4, 14), Paint()..color = OpeningColors.casingDeep);
    for (var b = 0; b < 6; b++) {
      final bx = w.x + b * (w.w / 5.4) + .5;
      c.drawRect(Rect.fromLTWH(bx, w.y + w.h + 6, 2, 10), Paint()..color = OpeningColors.baluster);
      c.drawRect(Rect.fromLTWH(bx, w.y + w.h + 6, .5, 10), Paint()..color = _a(OpeningColors.stoneLight, .25));
    }
  }
  _shrub(c, 300, 560, 26, 6, 24);
  _shrub(c, -20, 560, 30, 8, 25);

  // The sidewalk.
  c.drawRect(const Rect.fromLTWH(-30, 560, 430, 10), Paint()..color = OpeningColors.curb);
  c.drawRect(const Rect.fromLTWH(-30, 560, 430, .8), Paint()..color = _a(OpeningColors.stoneLight, .3));
  c.drawRect(const Rect.fromLTWH(-30, 570, 430, 5), Paint()..color = OpeningColors.gutter);

  // The light falling on all of it, only where something is drawn.
  final atop = Paint()..blendMode = BlendMode.srcATop;
  if (dusk < .5) {
    c.drawRect(
      bounds,
      atop
        ..shader = ui.Gradient.linear(const Offset(-30, 0), const Offset(400, 0), [
          _a(OpeningColors.forest, .42),
          _a(OpeningColors.gold, 0),
          _a(OpeningColors.goldLight, .24),
        ], const [0, .45, 1]),
    );
    c.drawRect(
      bounds,
      atop
        ..shader = ui.Gradient.linear(const Offset(0, 300), const Offset(0, 575), [
          _a(OpeningColors.goldLight, .16),
          _a(OpeningColors.forestDeep, .3),
        ]),
    );
  } else {
    c.drawRect(bounds, atop..shader = null..color = _a(OpeningColors.forestDeep, .62));
    c.drawRect(
      bounds,
      atop
        ..shader = ui.Gradient.linear(const Offset(0, 300), const Offset(0, 575), [
          _a(OpeningColors.copper, .12),
          _a(OpeningColors.shade, .35),
        ]),
    );
  }
  c.restore();
}

// ---------------------------------------------------------------------------
// The film, frame by frame.

final _rndEmbers = _Rnd(31);
final _stars = [for (var i = 0; i < 40; i++) (x: _rndEmbers.next() * 360, y: _rndEmbers.next() * 300, r: .3 + _rndEmbers.next() * .7, p: _rndEmbers.next() * 6)];
final _embers = [
  for (var i = 0; i < 46; i++) (x: _rndEmbers.next() * 360, y: 200 + _rndEmbers.next() * 600, v: 20 + _rndEmbers.next() * 50, r: .5 + _rndEmbers.next() * 1.4, p: _rndEmbers.next() * 6),
];

class _Tile {
  const _Tile(this.rect, this.shade, this.delay, this.drift, this.dx, this.spin);
  final Rect rect;
  final double shade, delay, drift, dx, spin;
}

final _tiles0 = () {
  final rnd = _Rnd(55);
  final out = <_Tile>[];
  for (var i = 0; i < _hc; i++) {
    for (var j = 0; j < _hr; j++) {
      final x = _zx - _zoom * _hcx + _zoom * (_hx + i * _pw + .45), y = _zy - _zoom * _hcy + _zoom * (_hy + j * _ph + .45);
      final r = Rect.fromLTWH(x, y, _zoom * (_pw - .9), _zoom * (_ph - .9));
      out.add(_Tile(r, _hash(i + 9, j) * .12, (r.center - const Offset(_zx, _zy)).distance / 560, 80 + rnd.next() * 160, rnd.next() * 80 - 40, rnd.next() * 2 - 1));
    }
  }
  return out;
}();

void _glow(Canvas c, Offset at, double r, Color color, double alpha) {
  if (alpha <= 0) return;
  c.drawCircle(
    at,
    r,
    Paint()
      ..blendMode = BlendMode.plus
      ..shader = ui.Gradient.radial(at, r, [_a(color, alpha), _a(color, alpha * .35), _a(color, 0)], const [0, .35, 1]),
  );
}

Shader _capiz(Rect r, double shade) => ui.Gradient.radial(
  Offset(r.left + r.width * .35, r.top + r.height * .3),
  math.max(r.width, r.height) * .8,
  [OpeningColors.flareCore, shade > .06 ? OpeningColors.goldLight : OpeningColors.goldWarm, OpeningColors.capizEdge],
  const [0, .55, 1],
);

void _puff(Canvas c, Offset at, double r, Color lit, Color shade, double alpha) {
  if (alpha <= 0) return;
  c.drawCircle(
    at,
    r,
    Paint()
      ..shader = ui.Gradient.radial(at, r, [_a(lit, alpha), _a(shade, alpha * .75), _a(shade, 0)], const [0, .55, 1], TileMode.clamp, null,
          at + Offset(r * .35, -r * .4), r * .05),
  );
}

class _FilmPainter extends CustomPainter {
  _FilmPainter(this.t, this.scale, this.offset, this.res);

  final double t, scale, res;
  final Offset offset;

  @override
  void paint(Canvas canvas, Size size) {
    final art = _Art.of(res);
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.scale(scale);
    if (t < 2.85) {
      _town(canvas, art);
    } else {
      _seal(canvas);
    }
    // The town fades up out of the launch window's Deep Forest.
    final open = 1 - _oC(_seg(t, 0, .45));
    if (open > 0) canvas.drawRect(const Rect.fromLTRB(-400, -400, 760, 1160), Paint()..color = _a(OpeningColors.forest, open));
    canvas.restore();
  }

  void _town(Canvas c, _Art art) {
    final dk = _ioC(_seg(t, 0, 1.5)), settle = _oC(_seg(t, 0, 1.6)), zp = _ioC(_seg(t, 1.8, 2.85));

    final sky = [for (var i = 0; i < 5; i++) _mix(OpeningColors.skyDay[i], OpeningColors.skyDusk[i], dk)];
    c.drawRect(
      const Rect.fromLTRB(-400, -400, 760, 1160),
      Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(0, _h), sky, const [0, .3, .47, .58, .64]),
    );

    // Houses as the subject: framed ~18% closer and settling in. The push
    // into the window starts exactly from that framing; [par] is each
    // layer's depth (sky far, lamps near).
    final s0 = _lerp(1.3, 1.18, settle);
    void cam(double par, void Function() draw) {
      final sp = math.pow(s0, par).toDouble();
      final k = sp * math.pow(math.pow(_zoom, par) / sp, zp);
      final hx = 180 + sp * (_hcx - 225), hy = 490 + sp * (_hcy - 470);
      final px = _lerp(hx, _zx, zp), py = _lerp(hy, _zy, zp);
      c.save();
      c.translate(px - k * _hcx, py - k * _hcy);
      c.scale(k.toDouble());
      draw();
      c.restore();
    }

    cam(.35, () {
      for (final s in _stars) {
        final a = _sm(.6, 1, dk) * (.4 + .4 * math.sin(t * 3.6 + s.p));
        if (a > 0) c.drawCircle(Offset(s.x, s.y * .8), s.r, Paint()..color = _a(OpeningColors.mint, a * .7));
      }
      _glow(c, const Offset(320, 450), 220, OpeningColors.gold, .35 * (1 - dk) + .12);
      _glow(c, const Offset(320, 465), 90, OpeningColors.flareCore, .3 * (1 - dk));
      art.mayon.draw(c);
      for (var i = 0; i < 16; i++) {
        final p = ((t / 3.6) + i / 16) % 1;
        _puff(
          c,
          Offset(150 + 4 + p * 90 * .75 + math.sin(p * 6 + i) * 3.75, 238 - 4 - p * 120 * .75 + math.sin(i * 2.1) * 3),
          (5 + p * 26) * .75,
          dk > .5 ? OpeningColors.steamDusk : OpeningColors.steamDay,
          OpeningColors.steamShade,
          (math.pow(math.sin(math.pi * p), .8) * .55 * (1 - dk * .5)).toDouble(),
        );
      }
    });
    cam(.6, () {
      art.treesDay.draw(c);
      art.treesDusk.draw(c, dk);
    });
    cam(1, () {
      art.townDay.draw(c);
      art.townDusk.draw(c, dk);
      for (var wi = 0; wi < _windows.length; wi++) {
        final w = _windows[wi];
        final light = _windowLight(t, wi, w.hero);
        if (light > 0) _glow(c, Offset(w.x + w.w / 2, w.y + w.h / 2), w.w * 1.6, OpeningColors.gold, .28 * light);
        c.drawRect(Rect.fromLTWH(w.x, w.y, w.w, w.h), Paint()..color = OpeningColors.casing);
        final dim = _mix(OpeningColors.capizDay, OpeningColors.capizDusk, dk * .8);
        for (var i = 0; i < w.cols; i++) {
          for (var j = 0; j < w.rows; j++) {
            final r = Rect.fromLTWH(w.x + i * _pw + .45, w.y + j * w.ph + .45, _pw - .9, w.ph - .9);
            final sh = _hash(i + wi * 9, j) * .12;
            c.drawRect(r, Paint()..color = _mix(dim, OpeningColors.shade, sh));
            if (light > 0) c.drawRect(r, Paint()..shader = _capiz(r, sh)..color = AppColors.surface.withValues(alpha: light));
          }
        }
        c.drawRect(Rect.fromLTWH(w.x + w.w / 2 - .6, w.y, 1.2, w.h), Paint()..color = OpeningColors.casing);
      }
      final door = _oC(_seg(t, 1.0, 1.5)), lamps = _oC(_seg(t, .8, 1.3));
      _glow(c, const Offset(192, 535), 40, OpeningColors.gold, .35 * door);
      c.drawRect(
        const Rect.fromLTRB(-60, 575, 420, 875),
        Paint()
          ..shader = ui.Gradient.linear(const Offset(0, 575), const Offset(0, 760), [
            _mix(OpeningColors.roadDay, OpeningColors.roadDusk, dk),
            _mix(OpeningColors.roadFarDay, OpeningColors.roadFarDusk, dk),
          ]),
      );
      final lane = Paint()..color = _a(OpeningColors.laneMark, .18 * (1 - dk) + .05);
      for (var i = 0; i < 8; i++) {
        c.drawRect(Rect.fromLTWH(-20 + i * 60.0, 668, 26, 1.4), lane);
      }
      // The lights, again, in the wet street.
      final plus = Paint()..blendMode = BlendMode.plus;
      for (var wi = 0; wi < _windows.length; wi++) {
        final w = _windows[wi];
        final light = _windowLight(t, wi, w.hero);
        if (light <= 0 || w.y > 440) continue;
        c.drawRect(
          Rect.fromLTWH(w.x + 2, 578, w.w - 4, 122),
          plus..shader = ui.Gradient.linear(const Offset(0, 578), const Offset(0, 700), [_a(OpeningColors.gold, .22 * light), _a(OpeningColors.gold, 0)]),
        );
      }
      for (final x in const [40.0, 232.0]) {
        c.drawRect(
          Rect.fromLTWH(x - 3, 580, 6, 160),
          plus..shader = ui.Gradient.linear(const Offset(0, 580), const Offset(0, 740), [_a(OpeningColors.goldLight, .4 * lamps), _a(OpeningColors.goldLight, 0)]),
        );
      }
      c.drawRect(
        const Rect.fromLTWH(180, 578, 24, 90),
        plus..shader = ui.Gradient.linear(const Offset(0, 578), const Offset(0, 668), [_a(OpeningColors.gold, .25 * door), _a(OpeningColors.gold, 0)]),
      );
    });
    cam(1.25, () {
      final lamps = _oC(_seg(t, .8, 1.3));
      for (final x in const [40.0, 232.0]) {
        final ironPaint = Paint()..color = OpeningColors.lampIron;
        c.drawRect(Rect.fromLTWH(x - 1.4, 600, 2.8, 90), ironPaint);
        c.drawRect(Rect.fromLTWH(x - 4, 686, 8, 6), ironPaint);
        c.drawPath(
          Path()
            ..moveTo(x - 6, 600)
            ..lineTo(x + 6, 600)
            ..lineTo(x + 4, 586)
            ..lineTo(x - 4, 586)
            ..close(),
          Paint()..color = _mix(OpeningColors.lampGlassOff, OpeningColors.goldPale, lamps),
        );
        c.drawPath(
          Path()
            ..moveTo(x - 6, 586)
            ..lineTo(x, 579)
            ..lineTo(x + 6, 586)
            ..close(),
          ironPaint,
        );
        c.drawRect(Rect.fromLTWH(x - 6, 600, 12, 1.6), ironPaint);
        _glow(c, Offset(x, 593), 60, OpeningColors.gold, .55 * lamps);
        _glow(c, Offset(x, 593), 14, OpeningColors.flareCore, .8 * lamps);
      }
    });
  }

  // Deep Forest, the embers, and the capiz panes folding into them.
  void _seal(Canvas c) {
    c.drawRect(
      const Rect.fromLTRB(-400, -400, 760, 1160),
      Paint()
        ..shader = ui.Gradient.radial(const Offset(180, 330), 560, [OpeningColors.forestLight, OpeningColors.forest, OpeningColors.forestDeep], const [0, .45, 1], TileMode.clamp, null,
            const Offset(180, 300), 20),
    );
    final emberA = _seg(t, 3.05, 3.8);
    for (final e in _embers) {
      final a = emberA * (.3 + .3 * math.sin(t * 3.3 + e.p));
      final y = ((e.y - (t - 2.85) * e.v) % 760 + 760) % 760;
      _glow(c, Offset(e.x + math.sin(t * 1.4 + e.p) * 6, y), e.r * 5, OpeningColors.gold, a * .6);
    }
    if (t >= 3.65 + .78) return;
    final wood = 1 - _oC(_seg(t, 2.91, 3.45));
    if (wood > 0) c.drawRect(const Rect.fromLTRB(-400, -400, 760, 1160), Paint()..color = _a(OpeningColors.casing, wood));
    for (final o in _tiles0) {
      final st = 2.85 + o.delay * .3, p = _ioC(_seg(t, st, st + .54)), fade = 1 - _seg(t, st + .36, st + .78);
      if (fade <= 0) continue;
      final cx = o.rect.center.dx, cy = o.rect.center.dy;
      c.save();
      c.translate(cx + o.dx * p, cy - o.drift * p);
      c.rotate((o.spin + .8) * p);
      final s = _lerp(1, .04, p);
      c.scale(s);
      c.translate(-cx, -cy);
      c.drawRect(o.rect, Paint()..shader = _capiz(o.rect, o.shade)..color = AppColors.surface.withValues(alpha: fade));
      c.restore();
      if (p > .3) _glow(c, Offset(cx + o.dx * p, cy - o.drift * p), 10, OpeningColors.gold, .5 * fade * p);
    }
  }

  @override
  bool shouldRepaint(_FilmPainter old) => old.t != t || old.scale != scale || old.offset != offset || old.res != res;
}

// ---------------------------------------------------------------------------
// Over the seal: its ripple rings, the sweep of light, and the gold flare.

class _LightPainter extends CustomPainter {
  _LightPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final seal = _SealGeom.at(t);
    final centre = Offset(_cx, seal.y);
    final r = seal.r;

    final sw = _seg(t, 3.4, 3.9);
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
            [_a(OpeningColors.mint, 0), _a(OpeningColors.mint, .5), _a(OpeningColors.mint, 0)],
            const [0, .5, 1],
          ),
      );
      canvas.restore();
    }

    for (final (start, color, alpha, late) in const [
      (3.05, OpeningColors.mint, .5, false),
      (3.21, OpeningColors.sage, .5, false),
      (3.4, OpeningColors.mint, .3, true),
    ]) {
      final p = _seg(t, start, start + 1.0);
      if (p <= 0 || p >= 1) continue;
      canvas.drawCircle(
        centre,
        r * (late ? 1 : seal.rr) + 70 * _oC(p),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6 * (1 - p) + .5
          ..color = _a(color, (1 - p) * alpha),
      );
    }

    final p = _seg(t, 3.35, 3.8);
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
            _a(OpeningColors.flareCore, .95 * a),
            _a(OpeningColors.gold, .85 * a),
            _a(OpeningColors.gold, .22 * a),
            _a(OpeningColors.gold, 0),
          ], const [0, .15, .5, 1]),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.t != t;
}

// ---------------------------------------------------------------------------
// Film grain and a soft vignette over everything; lighter over the seal.

class _GrainPainter extends CustomPainter {
  _GrainPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final town = t < 2.85;
    final grain = _Art._current?.grain;
    if (grain != null) {
      final frame = (t * 24).floor();
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..blendMode = BlendMode.overlay
          ..color = AppColors.surface.withValues(alpha: town ? .10 : .05)
          ..shader = ImageShader(
            grain,
            TileMode.repeated,
            TileMode.repeated,
            Matrix4.translationValues(-(frame * 97 % 128).toDouble(), -(frame * 57 % 128).toDouble(), 0).storage,
          ),
      );
    }
    final centre = Offset(size.width / 2, size.height * .5);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(
          centre,
          size.height * .75,
          [_a(OpeningColors.shade, 0), _a(OpeningColors.shade, town ? .45 : .3)],
          [math.min(.9, size.width * .35 / (size.height * .75)), 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_GrainPainter old) => old.t != t;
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
