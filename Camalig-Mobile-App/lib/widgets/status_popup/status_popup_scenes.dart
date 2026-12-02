import 'package:flutter/material.dart';

import '../../l10n/tr.dart';
import '../../services/status_popup.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../theme/status_popup_colors.dart';
import 'clay.dart';

/// The animated clay scenes of the status pop-ups: the Milagros app's design
/// (its "Tulong status pop-ups", four steps and two exceptions), ported
/// keyframe by keyframe and redrawn in Camalig's palette
/// ([StatusPopupColors]): a navy and Sage stamp inking "APPROVED /
/// BAYAN NG CAMALIG", Mayon Gold folders and tickets, Ricefield Green
/// checks, an Alert Red fix-it note. Each scene is a pure function of [ms],
/// the pop-up's clock in milliseconds, so the overlay drives them from one
/// controller and reduced motion simply paints the last frame. Positions
/// are the design's px inside its stage.
///
/// Every animation below names its CSS source: `@keyframes`, duration,
/// timing function and delay. The timings are the design's, unchanged.

typedef C = StatusPopupColors;

/// Timings shared with the overlay: when the text, button and Close
/// appear, and how long the whole scene runs.
class SceneTiming {
  final double textAt;
  final double buttonAt;
  final double closeAt;
  final double total;
  final double stageHeight;
  final double gap;

  /// The exceptions' reason card rises between the text and the buttons.
  final double? cardAt;

  /// The column's side padding: the app's section stop (the design had
  /// 26px and 24px).
  final double side;

  /// A loop that keeps running after the clock ends (`infinite`), as one
  /// period in ms: the flag waving, the sticky note fluttering. The scene
  /// reads it from the same `ms`, which then runs past [total].
  final double? loopPeriod;

  const SceneTiming({
    required this.textAt,
    required this.buttonAt,
    required this.closeAt,
    required this.total,
    this.stageHeight = 320,
    this.gap = AppSpacing.xxl,
    this.cardAt,
    this.side = AppSpacing.xxl,
    this.loopPeriod,
  });

  static SceneTiming of(StatusPopupKind kind) => switch (kind) {
    // kRise 2.7s / 2.85s, kFade 2.7s (+300ms), sparkles end 3.22s.
    StatusPopupKind.verification => const SceneTiming(
      textAt: 2700,
      buttonAt: 2850,
      closeAt: 2700,
      total: 3250,
    ),
    // pRise 1.75s / 1.9s, pFade 2.2s.
    StatusPopupKind.approved => const SceneTiming(
      textAt: 1750,
      buttonAt: 1900,
      closeAt: 2200,
      total: 2500,
    ),
    // cRise 3.1s / 3.25s, cFade 3.25s. Then the ticket floats (cFloat).
    StatusPopupKind.release => const SceneTiming(
      textAt: 3100,
      buttonAt: 3250,
      closeAt: 3250,
      total: 3650,
      stageHeight: 400,
      gap: AppSpacing.lg,
    ),
    // zRise 2.05s / 2.2s, zFade 2.5s.
    StatusPopupKind.released => const SceneTiming(
      textAt: 2050,
      buttonAt: 2200,
      closeAt: 2500,
      total: 2800,
    ),
    // fRise 2s / 2.15s / 2.3s, fFade 2.4s. fWave 1.1s infinite.
    StatusPopupKind.flagged => const SceneTiming(
      textAt: 2000,
      cardAt: 2150,
      buttonAt: 2300,
      closeAt: 2400,
      total: 2700,
      stageHeight: 250,
      gap: AppSpacing.lg,

      loopPeriod: 1100,
    ),
    // jRise 1.85s / 2s / 2.15s, jFade 2.2s. jFlutter 2.6s infinite.
    // The buttons' rise ends last, at 2.53s.
    StatusPopupKind.rejected => const SceneTiming(
      textAt: 1850,
      cardAt: 2000,
      buttonAt: 2150,
      closeAt: 2200,
      total: 2530,
      stageHeight: 230,
      gap: AppSpacing.lg,

      loopPeriod: 2600,
    ),
  };
}

const _pop = [0.0, 0.7, 1.0];
const _popOpacity = [0.0, 1.0, 1.0];

/// `@keyframes kPop/pPop/zPop` (scale 0 -> 1.18 -> 1, opacity 0 -> 1).
Widget _popIn(CssAnim a, double ms, Widget child, {double peak = 1.18}) {
  final s = anim(a, ms, _pop, [0, peak, 1], base: 1);
  final o = anim(a, ms, _pop, _popOpacity, base: 1);
  return fade(o, Transform.scale(scale: s, child: child));
}

Widget _ground(double ms, double width, double height, CssAnim fadeIn) => fade(
  anim(fadeIn, ms, const [0, 1], const [0, 1], base: 1),
  BlurredOval(width: width, height: height, color: C.groundShadow),
);

Widget _bubble(double size, Color light, Color dark) => ClayBox(
  width: size,
  height: size,
  oval: true,
  gradient: CssGradient.radial(const Offset(.35, .3), [light, dark]),
);

const _check = InsetShadow(2, 3, 4, C.light45);

/// 1 · Being checked, "Case file search": the Mayon Gold folder drops in,
/// a Sage magnifier searches over it and a green check pops into the
/// lens.
class VerificationScene extends StatelessWidget {
  final double ms;
  final StatusPopupContent content;
  const VerificationScene({super.key, required this.ms, required this.content});

  static const _drop = CssAnim(620, delay: 250, curve: CssEase.drop);
  static const _squash = CssAnim.none(480, delay: 2550, curve: CssEase.easeOut);
  static const _search = CssAnim(
    1800,
    delay: 750,
    curve: Cubic(0.45, 0, 0.55, 1),
  );
  static const _glassPop = CssAnim(380, delay: 650, curve: CssEase.pop);
  static const _checkPop = CssAnim(400, delay: 2600, curve: CssEase.pop);

  @override
  Widget build(BuildContext context) {
    const dropStops = [0.0, .55, .75, 1.0];
    final folder = CssTransform(
      ty: anim(_drop, ms, dropStops, const [-320, 12, -6, 0]),
      sx: anim(_drop, ms, dropStops, const [.9, 1.06, .98, 1], base: 1),
      sy: anim(_drop, ms, dropStops, const [1.1, .92, 1.03, 1], base: 1),
    );
    final folderOpacity = anim(
      _drop,
      ms,
      const [0, .55, 1],
      const [0, 1, 1],
      base: 1,
    );
    const squashStops = [0.0, .3, .6, 1.0];
    final squash = CssTransform(
      sx: anim(_squash, ms, squashStops, const [1, 1.06, .97, 1], base: 1),
      sy: anim(_squash, ms, squashStops, const [1, .92, 1.04, 1], base: 1),
    );
    const searchStops = [0.0, .2, .4, .6, .8, 1.0];
    final glass = CssTransform(
      tx: anim(_search, ms, searchStops, const [20, 110, 40, 120, 60, 80]),
      ty: anim(_search, ms, searchStops, const [120, 70, 150, 140, 80, 100]),
      rotateDeg: anim(_search, ms, searchStops, const [0, 8, -6, 6, -4, 0]),
    );

    return SizedBox(
      width: 260,
      height: 320,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          at(
            34,
            296,
            _ground(
              ms,
              192,
              20,
              const CssAnim(400, delay: 500, curve: CssEase.easeOut),
            ),
          ),
          at(
            30,
            136,
            fade(
              folderOpacity,
              folder.apply(
                squash.apply(
                  _folder(content.reference),
                  origin: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          at(
            0,
            0,
            glass.apply(
              _popIn(
                _glassPop,
                ms,
                SizedBox(width: 120, height: 150, child: _magnifier()),
              ),
            ),
          ),
          at(
            6,
            70,
            _popIn(
              const CssAnim(420, delay: 2700, curve: CssEase.easeOut),
              ms,
              _bubble(16, C.blueSoft, C.blue),
            ),
          ),
          at(
            240,
            110,
            _popIn(
              const CssAnim(420, delay: 2800, curve: CssEase.easeOut),
              ms,
              _bubble(12, C.goldLight, C.gold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paperLines(List<(double, Color)> lines) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < lines.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        FractionallySizedBox(
          widthFactor: lines[i].$1,
          child: Container(
            height: 7,
            decoration: BoxDecoration(
              color: lines[i].$2,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      ],
    ],
  );

  Widget _paper(Color color, double deg, List<(double, Color)> lines) =>
      Transform.rotate(
        angle: deg * 3.141592653589793 / 180,
        child: ClayBox(
          width: 150,
          height: 110,
          radius: 14,
          color: color,
          padding: const EdgeInsets.all(16),
          alignment: Alignment.topLeft,
          insets: const [InsetShadow(-4, -5, 8, C.dark08)],
          shadows: [cssShadow(0, 4, 8, -2, C.dark15)],
          child: _paperLines(lines),
        ),
      );

  Widget _folder(String reference) => SizedBox(
    width: 200,
    height: 160,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        at(
          12,
          0,
          const ClayBox(
            width: 84,
            height: 34,
            radius: 14,
            gradient: CssGradient.linear(160, [C.folderLight, C.folderTab]),
            insets: [InsetShadow(4, 4, 6, C.light45)],
          ),
        ),
        at(
          0,
          14,
          const ClayBox(
            width: 200,
            height: 146,
            radius: 26,
            gradient: CssGradient.linear(160, [C.folderLight, C.folderBack]),
            insets: [
              InsetShadow(6, 8, 12, C.light40),
              InsetShadow(-8, -10, 16, C.folderShade),
            ],
          ),
        ),
        at(
          20,
          2,
          _paper(C.paperWhite, -5, const [
            (.6, C.lineBlue),
            (.9, C.lineBlueSoft),
            (.75, C.lineBlueSoft),
          ]),
        ),
        at(
          34,
          12,
          _paper(C.paperCream, 4, const [
            (.5, C.lineGold),
            (.85, C.lineGoldSoft),
            (.7, C.lineGoldSoft),
          ]),
        ),
        at(
          0,
          56,
          ClayBox(
            width: 200,
            height: 104,
            radius: 26,
            gradient: const CssGradient.linear(160, [
              C.folderFrontLight,
              C.folderFront,
            ]),
            insets: const [
              InsetShadow(6, 8, 12, C.light50),
              InsetShadow(-8, -10, 16, C.folderFrontShade),
            ],
            shadows: [cssShadow(0, 16, 26, -12, C.sceneShadow)],
            alignment: Alignment.center,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 176),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: C.light55,
                borderRadius: BorderRadius.circular(999),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  reference,
                  maxLines: 1,
                  style: StatusPopupType.folderReference.copyWith(
                    color: C.folderInk,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _magnifier() => Stack(
    clipBehavior: Clip.none,
    children: [
      at(
        66,
        74,
        Transform.rotate(
          angle: -40 * 3.141592653589793 / 180,
          alignment: Alignment.topCenter,
          child: const ClayBox(
            width: 26,
            height: 70,
            radius: 13,
            gradient: CssGradient.linear(160, [
              C.navyClayLight,
              C.navyClay,
            ]),
            insets: [
              InsetShadow(3, 4, 6, C.light45),
              InsetShadow(-4, -4, 6, C.navyShade),
            ],
          ),
        ),
      ),
      at(
        0,
        0,
        ClayBox(
          width: 96,
          height: 96,
          oval: true,
          gradient: const CssGradient.linear(150, [C.blueLight, C.blue]),
          insets: const [
            InsetShadow(5, 6, 10, C.light55),
            InsetShadow(-6, -7, 12, C.blueShade),
          ],
          shadows: [cssShadow(0, 14, 22, -8, C.sceneShadowLight)],
          padding: const EdgeInsets.all(13),
          child: ClayBox(
            oval: true,
            color: C.lens,
            insets: const [
              InsetShadow(4, 4, 10, C.light80),
              InsetShadow(-3, -4, 8, C.lensShade),
            ],
            alignment: Alignment.center,
            child: _popIn(
              _checkPop,
              ms,
              const ClayBox(
                width: 40,
                height: 40,
                oval: true,
                gradient: CssGradient.linear(150, [C.verifyLight, C.verify]),
                insets: [_check],
                alignment: Alignment.center,
                child: StrokeGlyph(
                  Glyph.check,
                  size: 22,
                  stroke: 3.4,
                  color: C.white,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// 2 · Approved, "The official stamp": the paper rises, the stamp winds up
/// and slams, APPROVED inks in, a gold ring ripples and puffs fly.
class ApprovedScene extends StatelessWidget {
  final double ms;
  final StatusPopupContent content;
  const ApprovedScene({super.key, required this.ms, required this.content});

  static const _upIn = CssAnim(520, delay: 200, curve: CssEase.drop);
  static const _squash = CssAnim.none(420, delay: 1080, curve: CssEase.easeOut);
  static const _stampCurve = Cubic(0.45, 0, 0.4, 1);
  static const _stamp = CssAnim(1700, delay: 300, curve: _stampCurve);
  static const _shadow = CssAnim.forwards(1700, delay: 300, curve: _stampCurve);
  static const _ink = CssAnim(240, delay: 1100, curve: CssEase.easeOut);

  @override
  Widget build(BuildContext context) {
    const upStops = [0.0, .6, 1.0];
    final paper = CssTransform(
      ty: anim(_upIn, ms, upStops, const [260, -10, 0]),
      sx: anim(_upIn, ms, upStops, const [.9, 1.05, 1], base: 1),
      sy: anim(_upIn, ms, upStops, const [1.1, .95, 1], base: 1),
    );
    final paperOpacity = anim(_upIn, ms, upStops, const [0, 1, 1], base: 1);
    const sq = [0.0, .3, .6, 1.0];
    final squash = CssTransform(
      sx: anim(_squash, ms, sq, const [1, 1.07, .97, 1], base: 1),
      sy: anim(_squash, ms, sq, const [1, .9, 1.04, 1], base: 1),
    );
    const st = [0.0, .18, .34, .46, .56, .78, 1.0];
    final stamp = CssTransform(
      ty: anim(_stamp, ms, st, const [-240, -10, -34, 70, 64, -52, -42]),
      sx: anim(_stamp, ms, st, const [1, 1, 1, 1.08, 1, 1, 1], base: 1),
      sy: anim(_stamp, ms, st, const [1, 1, 1.04, .88, 1, 1, 1], base: 1),
      rotateDeg: anim(_stamp, ms, st, const [0, 0, 0, 0, 0, 7, 5]),
    );
    final stampOpacity = anim(
      _stamp,
      ms,
      const [0, .18, 1],
      const [0, 1, 1],
      base: 1,
    );

    return SizedBox(
      width: 260,
      height: 320,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          at(
            34,
            294,
            _ground(
              ms,
              192,
              20,
              const CssAnim(400, delay: 400, curve: CssEase.easeOut),
            ),
          ),
          at(
            30,
            160,
            fade(
              paperOpacity,
              paper.apply(
                squash.apply(_paper(), origin: Alignment.bottomCenter),
              ),
            ),
          ),
          at(40, 196, _ring(180, 56, 5, C.ringGold, 620, 1080)),
          at(60, 204, _ring(140, 40, 3, C.ringAccent, 560, 1160)),
          at(72, 214, _puff(18, -34, -14, 480, 1080)),
          at(172, 214, _puff(16, 34, -16, 480, 1080)),
          at(60, 222, _puff(12, -40, 4, 440, 1100)),
          at(188, 222, _puff(12, 40, 2, 440, 1100)),
          at(
            70,
            0,
            fade(
              stampOpacity,
              stamp.apply(_stampBody(), origin: Alignment.bottomCenter),
            ),
          ),
        ],
      ),
    );
  }

  Widget _paper() {
    const sh = [0.0, .18, .34, .46, .56, .78, 1.0];
    final shadowScale = anim(_shadow, ms, sh, const [
      .3,
      .55,
      .5,
      1,
      1,
      .6,
      .65,
    ], base: .3);
    final shadowOpacity = anim(_shadow, ms, sh, const [
      0,
      .12,
      .1,
      .5,
      .45,
      .12,
      .14,
    ]);
    final inkScale = anim(_ink, ms, const [0, 1], const [1.3, 1], base: 1);
    final inkOpacity = anim(_ink, ms, const [0, 1], const [0, 1], base: 1);
    Widget dot(double size, double delay) => _popIn(
      CssAnim(200, delay: delay, curve: CssEase.easeOut),
      ms,
      Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(color: C.inkDot, shape: BoxShape.circle),
      ),
    );
    return ClayBox(
      width: 200,
      height: 136,
      radius: 22,
      gradient: const CssGradient.linear(170, [C.paperTop, C.paperBottom]),
      insets: const [
        InsetShadow(5, 6, 10, C.light95),
        InsetShadow(-6, -8, 12, C.paperShade),
      ],
      shadows: [cssShadow(0, 16, 26, -12, C.sceneShadow)],
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          at(
            30,
            22,
            fade(
              shadowOpacity,
              Transform.scale(
                scale: shadowScale,
                child: Container(
                  width: 140,
                  height: 52,
                  // radial-gradient(closest-side, ...): an ellipse filling
                  // the box.
                  decoration: const BoxDecoration(
                    gradient: RadialGradient(
                      colors: [C.stampShadow, C.stampShadowClear],
                      transform: StretchToBox(),
                    ),
                  ),
                ),
              ),
            ),
          ),
          at(
            18,
            22,
            fade(
              inkOpacity,
              Transform.rotate(
                angle: -8 * 3.141592653589793 / 180,
                child: Transform.scale(
                  scale: inkScale,
                  child: Container(
                    width: 164,
                    height: 52,
                    decoration: BoxDecoration(
                      border: Border.all(color: C.ink, width: 4),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    // The city's imprint: APPROVED, and the city's name
                    // under it, as a municipal rubber stamp reads.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const StrokeGlyph(
                                Glyph.check,
                                size: 22,
                                stroke: 3.6,
                                color: C.ink,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                stampWord,
                                style: StatusPopupType.stampInk.copyWith(
                                  color: C.ink,
                                  height: 1.05,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            stampCity,
                            style: StatusPopupType.stampSeal.copyWith(
                              color: C.ink,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          at(10, 16, dot(8, 1120)),
          at(186, 72, dot(6, 1140)),
          at(173, 10, dot(5, 1160)),
          Positioned(
            left: 22,
            right: 22,
            bottom: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  content.paperLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StatusPopupType.paperReference.copyWith(
                    color: C.paperInk,
                  ),
                ),
                const SizedBox(height: 7),
                FractionallySizedBox(
                  widthFactor: .8,
                  child: Container(
                    height: 7,
                    decoration: BoxDecoration(
                      color: C.paperLine,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// `@keyframes pRing`: scale .5 -> 1.7 while it fades from .9.
  Widget _ring(
    double w,
    double h,
    double border,
    Color color,
    double duration,
    double delay,
  ) {
    final a = CssAnim.forwards(
      duration,
      delay: delay,
      curve: const Cubic(0.2, 0.8, 0.3, 1),
    );
    final s = anim(a, ms, const [0, 1], const [.5, 1.7], base: 1);
    final o = a.active(ms) ? anim(a, ms, const [0, 1], const [.9, 0]) : 0.0;
    return fade(
      o,
      Transform.scale(
        scale: s,
        child: ClayBox(
          width: w,
          height: h,
          oval: true,
          borderColor: color,
          borderWidth: border,
        ),
      ),
    );
  }

  /// `@keyframes pPuff`: a dust puff drifts out and fades.
  Widget _puff(double size, double dx, double dy, double dur, double delay) {
    final a = CssAnim.forwards(dur, delay: delay, curve: CssEase.easeOut);
    if (!a.active(ms)) return const SizedBox.shrink();
    final t = CssTransform(
      tx: anim(a, ms, const [0, 1], [0, dx]),
      ty: anim(a, ms, const [0, 1], [0, dy]),
      sx: anim(a, ms, const [0, 1], const [.3, 1]),
      sy: anim(a, ms, const [0, 1], const [.3, 1]),
    );
    final o = anim(a, ms, const [0, .25, 1], const [0, .9, 0]);
    return fade(o, t.apply(_bubble(size, C.white, C.puff)));
  }

  Widget _stampBody() => SizedBox(
    width: 120,
    height: 150,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        at(
          33,
          0,
          const ClayBox(
            width: 54,
            height: 54,
            oval: true,
            gradient: CssGradient.linear(150, [C.knobLight, C.knob]),
            insets: [
              InsetShadow(4, 5, 8, C.light55),
              InsetShadow(-5, -6, 10, C.navyShade),
            ],
          ),
        ),
        at(
          43,
          44,
          const ClayBox(
            width: 34,
            height: 50,
            radius: 10,
            gradient: CssGradient.linear(
              90,
              [C.neckDark, C.neckLight, C.neckEdge],
              stops: [0, .45, 1],
            ),
          ),
        ),
        at(
          0,
          86,
          ClayBox(
            width: 120,
            height: 46,
            radius: 18,
            gradient: const CssGradient.linear(160, [C.stampLight, C.stamp]),
            insets: const [
              InsetShadow(5, 6, 10, C.light45),
              InsetShadow(-6, -7, 12, C.navyShade),
            ],
            shadows: [cssShadow(0, 14, 20, -8, C.dropShadow)],
          ),
        ),
        at(
          8,
          128,
          Container(
            width: 104,
            height: 12,
            decoration: const BoxDecoration(
              color: C.rubber,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(8)),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The claim ticket card shared by scenes 3 and 4.
class _TicketCard extends StatelessWidget {
  final double width;
  final double height;
  final double notchAt;
  final EdgeInsets padding;
  final Widget child;
  final List<Widget> overlays;
  const _TicketCard({
    required this.width,
    required this.height,
    required this.notchAt,
    required this.padding,
    required this.child,
    this.overlays = const [],
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: ClipPath(
      clipper: TicketClipper(notchAt),
      child: ClayBox(
        width: width,
        height: height,
        radius: 20,
        gradient: const CssGradient.linear(170, [C.paperTop, C.ticketBottom]),
        insets: const [
          InsetShadow(5, 6, 10, C.light95),
          InsetShadow(-6, -8, 12, C.paperShade),
        ],
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // The design's fixed-height ticket: content that runs past the
            // bottom (large text) is cut by the ticket's edge, not reflowed.
            Positioned.fill(
              child: Padding(
                padding: padding,
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  maxHeight: double.infinity,
                  child: child,
                ),
              ),
            ),
            ...overlays,
          ],
        ),
      ),
    ),
  );
}

/// [ticket] with the design's `filter: drop-shadow(...)` behind its shape.
Widget _withTicketShadow(
  Widget ticket, {
  required Size size,
  required double notchAt,
  required Color color,
  double contentDy = 0,
}) => Stack(
  clipBehavior: Clip.none,
  children: [
    Positioned.fill(
      child: CustomPaint(
        painter: TicketShadowPainter(
          notchAt: notchAt,
          offset: const Offset(0, 14),
          blur: 12,
          color: color,
          contentDy: contentDy,
        ),
      ),
    ),
    ticket,
  ],
);

/// 3 · Mark to Release, "Claim ticket": the printer buzzes, the ticket
/// feeds out with the claim code letter by letter, tears off and floats.
class ReleaseScene extends StatelessWidget {
  final double ms;

  /// The idle float after the scene (`cFloat 3s ease-in-out infinite`),
  /// 0..1 through one cycle; 0 under reduced motion.
  final double float;
  final StatusPopupContent content;
  const ReleaseScene({
    super.key,
    required this.ms,
    required this.content,
    this.float = 0,
  });

  static const _center = CssAnim(
    1150,
    delay: 2400,
    curve: Cubic(.35, 1, .4, 1),
  );
  static const _print = CssAnim(1300, delay: 950, curve: CssEase.linear);
  static const _in = CssAnim(640, delay: 250, curve: CssEase.drop);
  static const _away = CssAnim.forwards(
    460,
    delay: 2700,
    curve: Cubic(.5, 0, .75, 0),
  );
  static const _buzz = CssAnim.none(
    110,
    delay: 950,
    curve: CssEase.linear,
    iterations: 12,
  );
  static const _squash = CssAnim.none(520, delay: 2400, curve: CssEase.easeOut);

  @override
  Widget build(BuildContext context) {
    const cs = [0.0, .25, .65, .82, 1.0];
    final centerP = _center.progress(ms) ?? 0;
    final ticketOnTop = centerP >= .26;
    final center = CssTransform(
      ty: anim(_center, ms, cs, const [0, -40, 106, 90, 96]),
      sx: anim(_center, ms, cs, const [1, 1.06, 1.2, 1.15, 1.16], base: 1),
      sy: anim(_center, ms, cs, const [1, 1.06, 1.2, 1.15, 1.16], base: 1),
      rotateDeg: anim(_center, ms, cs, const [0, -8, -1, -3.5, -3]),
    );
    const ps = [0.0, .2, .27, .47, .54, .74, .81, 1.0];
    final printed = anim(_print, ms, ps, const [
      1,
      .78,
      .78,
      .5,
      .5,
      .22,
      .22,
      0,
    ]);
    final floatDy = float == 0
        ? 0.0
        : track(float, const [0, .5, 1], const [0, -6, 0], CssEase.easeInOut);

    final ticket = Positioned(
      left: 40,
      top: 0,
      child: Transform.translate(
        offset: Offset(0, floatDy),
        child: center.apply(
          _withTicketShadow(
            SizedBox(
              width: 180,
              height: 197,
              child: ClipRect(
                child: Transform.translate(
                  offset: Offset(0, printed * 197),
                  child: _ticket(),
                ),
              ),
            ),
            // Only the printed part casts a shadow.
            size: const Size(180, 197),
            notchAt: .7,
            color: C.ticketShadow,
            contentDy: printed * 197,
          ),
          origin: const Alignment(0, .8),
        ),
      ),
    );

    // Printer: cIn, overridden by cAway once it starts.
    const inStops = [0.0, .55, .75, 1.0];
    final away = _away.active(ms);
    final printer = away
        ? CssTransform(
            ty: anim(_away, ms, const [0, 1], const [0, 90]),
            sx: anim(_away, ms, const [0, 1], const [1, .7]),
            sy: anim(_away, ms, const [0, 1], const [1, .7]),
          )
        : CssTransform(
            ty: anim(_in, ms, inStops, const [300, -14, 4, 0]),
            sx: anim(_in, ms, inStops, const [.9, 1.05, .98, 1], base: 1),
            sy: anim(_in, ms, inStops, const [1.1, .95, 1.02, 1], base: 1),
          );
    final printerOpacity = away
        ? anim(_away, ms, const [0, 1], const [1, 0])
        : anim(_in, ms, const [0, .55, 1], const [0, 1, 1], base: 1);
    final buzzing = _buzz.active(ms);
    final inner = buzzing
        ? CssTransform(
            tx: anim(
              _buzz,
              ms,
              const [0, .25, .75, 1],
              const [0, -1.5, 1.5, 0],
            ),
          )
        : CssTransform(
            sx: anim(
              _squash,
              ms,
              const [0, .3, .6, 1],
              const [1, 1.07, .97, 1],
              base: 1,
            ),
            sy: anim(
              _squash,
              ms,
              const [0, .3, .6, 1],
              const [1, .9, 1.05, 1],
              base: 1,
            ),
          );

    // Ground shadow: cFade, then cShadowMove slides it under the ticket.
    const move = CssAnim.forwards(520, delay: 2750, curve: CssEase.easeInOut);
    final shadowMoving = move.active(ms);
    final shadow = CssTransform(
      ty: shadowMoving ? anim(move, ms, const [0, 1], const [0, -64]) : 0,
      sx: shadowMoving ? anim(move, ms, const [0, 1], const [1, .78]) : 1,
    );
    final shadowOpacity = shadowMoving
        ? anim(move, ms, const [0, 1], const [1, .85])
        : anim(
            const CssAnim(400, delay: 500, curve: CssEase.easeOut),
            ms,
            const [0, 1],
            const [0, 1],
            base: 1,
          );

    Widget spark(double size, Color light, Color dark, double delay) {
      final a = CssAnim(420, delay: delay, curve: CssEase.easeOut);
      return fade(
        anim(a, ms, const [0, .45, 1], const [0, 1, 1], base: 1),
        Transform.scale(
          scale: anim(a, ms, const [0, .45, 1], const [0, 1.15, 1], base: 1),
          child: _bubble(size, light, dark),
        ),
      );
    }

    return SizedBox(
      width: 260,
      height: 400,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          at(
            30,
            374,
            fade(
              shadowOpacity,
              shadow.apply(
                const BlurredOval(
                  width: 200,
                  height: 22,
                  color: C.groundShadow,
                ),
              ),
            ),
          ),
          if (!ticketOnTop) ticket,
          Positioned(
            left: 10,
            top: 196,
            child: fade(
              printerOpacity,
              printer.apply(
                inner.apply(_printer(), origin: Alignment.bottomCenter),
              ),
            ),
          ),
          at(8, 96, spark(18, C.goldLight, C.goldDeep, 3150)),
          at(240, 78, spark(14, C.goldLight, C.gold, 3250)),
          at(231, 236, spark(11, C.releaseSpark, C.releaseLight, 3350)),
          at(4, 262, spark(12, C.white, C.paperLine, 3200)),
          if (ticketOnTop) ticket,
        ],
      ),
    );
  }

  Widget _ticket() {
    final code = content.ticketCode;
    return _TicketCard(
      width: 180,
      height: 197,
      notchAt: .7,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            ticketHeader,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: StatusPopupType.ticketHeader.copyWith(color: C.ticketLabel),
          ),
          const SizedBox(height: 8),
          ClayBox(
            width: 44,
            height: 44,
            radius: 16,
            gradient: const CssGradient.linear(150, [C.releaseLight, C.release]),
            insets: const [
              InsetShadow(3, 4, 6, C.light55),
              InsetShadow(-4, -5, 8, C.releaseShade),
            ],
            shadows: [cssShadow(0, 6, 10, -4, C.releaseShadow)],
            alignment: Alignment.center,
            child: const StrokeGlyph(
              Glyph.box,
              size: 24,
              stroke: 2.4,
              color: C.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            content.ticketLabel,
            style: StatusPopupType.ticketLabel.copyWith(color: C.ticketLabel),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: '${tr('Reference number')} $code',
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < code.length; i++) ...[
                    if (i > 0) const SizedBox(width: 1),
                    _char(code[i], i),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8 + 6),
          const DashedRule(color: C.ticketRule),
        ],
      ),
    );
  }

  /// `@keyframes cChar`: each character bounces in, 70ms apart from 1.55s.
  /// Codes longer than the design's nine characters keep the same pace.
  Widget _char(String ch, int i) {
    final a = CssAnim(220, delay: 1550 + 70.0 * i, curve: CssEase.pop);
    final o = anim(a, ms, const [0, 1], const [0, 1], base: 1);
    final y = anim(a, ms, const [0, 1], const [6, 0]);
    final s = anim(a, ms, const [0, 1], const [.7, 1], base: 1);
    return fade(
      o,
      Transform.translate(
        offset: Offset(0, y),
        child: Transform.scale(
          scale: s,
          child: Text(
            ch,
            style: StatusPopupType.code.copyWith(
              color: ch == '-' ? C.ticketDash : C.ticketCode,
            ),
          ),
        ),
      ),
    );
  }

  Widget _printer() {
    Widget dot(Color color, double delay) {
      final a = CssAnim.none(
        500,
        delay: delay,
        curve: CssEase.easeInOut,
        iterations: 3,
      );
      return Transform.translate(
        offset: Offset(0, anim(a, ms, const [0, .5, 1], const [0, -6, 0])),
        child: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      );
    }

    const out = CssAnim(200, delay: 2250, curve: CssEase.easeIn);
    const led = CssAnim.none(
      300,
      delay: 950,
      curve: CssEase.linear,
      iterations: 5,
    );
    return SizedBox(
      width: 240,
      height: 178,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClayBox(
              radius: 46,
              gradient: const CssGradient.linear(
                160,
                [C.blueLight, C.blue, C.blueDeep],
                stops: [0, .55, 1],
              ),
              insets: const [
                InsetShadow(8, 10, 16, C.light45),
                InsetShadow(-10, -12, 20, C.blueShadeSoft),
              ],
              shadows: [cssShadow(0, 22, 34, -14, C.sceneShadow)],
            ),
          ),
          Positioned(
            left: 26,
            right: 26,
            top: -6,
            height: 14,
            child: ClayBox(
              radius: 8,
              color: C.navySlot,
              insets: const [InsetShadow(0, 4, 6, C.dark60)],
              shadows: [cssShadow(0, 2, 0, 0, C.light35)],
            ),
          ),
          Positioned(
            left: 28,
            right: 28,
            top: 34,
            height: 70,
            child: ClayBox(
              radius: 24,
              gradient: const CssGradient.linear(160, [
                C.screenTop,
                C.screenBottom,
              ]),
              insets: const [
                InsetShadow(4, 5, 8, C.light95),
                InsetShadow(-5, -6, 10, C.screenShade),
              ],
              alignment: Alignment.center,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  fade(
                    anim(out, ms, const [0, 1], const [1, 0], base: 1),
                    Transform.scale(
                      scale: anim(
                        out,
                        ms,
                        const [0, 1],
                        const [1, .6],
                        base: 1,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          dot(C.blueDeep, 950),
                          const SizedBox(width: 8),
                          dot(C.blue, 1100),
                          const SizedBox(width: 8),
                          dot(C.blueLight, 1250),
                        ],
                      ),
                    ),
                  ),
                  _popIn(
                    const CssAnim(380, delay: 2350, curve: CssEase.pop),
                    ms,
                    peak: 1.2,
                    const ClayBox(
                      width: 34,
                      height: 34,
                      oval: true,
                      color: C.release,
                      insets: [
                        InsetShadow(2, 3, 4, C.light40),
                        InsetShadow(-3, -3, 5, C.dark25),
                      ],
                      alignment: Alignment.center,
                      child: StrokeGlyph(
                        Glyph.check,
                        size: 18,
                        stroke: 3.2,
                        color: C.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          at(
            34,
            136,
            Row(
              children: [
                fade(
                  anim(led, ms, const [0, .5, 1], const [1, .35, 1], base: 1),
                  ClayBox(
                    width: 18,
                    height: 18,
                    oval: true,
                    gradient: const CssGradient.radial(Offset(.35, .3), [
                      C.ledLight,
                      C.led,
                    ]),
                    shadows: [cssShadow(0, 3, 4, 0, C.dark25)],
                  ),
                ),
                const SizedBox(width: 10),
                ClayBox(
                  width: 18,
                  height: 18,
                  oval: true,
                  gradient: const CssGradient.radial(Offset(.35, .3), [
                    C.goldLight,
                    C.gold,
                  ]),
                  shadows: [cssShadow(0, 3, 4, 0, C.dark25)],
                ),
              ],
            ),
          ),
          at(
            152,
            138,
            const ClayBox(
              width: 54,
              height: 14,
              radius: 7,
              color: C.vent,
              insets: [InsetShadow(0, 3, 4, C.dark35)],
            ),
          ),
        ],
      ),
    );
  }
}

/// 4 · Released, "Ticket punched": the ticket drops, a clay hole punch
/// chomps it, paper bits fall and a RELEASED band slaps across.
class ReleasedScene extends StatelessWidget {
  final double ms;
  final StatusPopupContent content;
  const ReleasedScene({super.key, required this.ms, required this.content});

  static const _drop = CssAnim(640, delay: 250, curve: CssEase.drop);
  static const _squash = CssAnim.none(380, delay: 1150, curve: CssEase.easeOut);
  static const _punch = CssAnim.forwards(
    1100,
    delay: 650,
    curve: Cubic(.45, 0, .4, 1),
  );
  static const _ribbon = CssAnim(
    420,
    delay: 1550,
    curve: Cubic(.55, 0, .35, 1.3),
  );
  static const _hole = CssAnim(120, delay: 1150, curve: CssEase.easeOut);

  @override
  Widget build(BuildContext context) {
    const ds = [0.0, .55, .75, 1.0];
    final drop = CssTransform(
      ty: anim(_drop, ms, ds, const [-320, 10, -5, 0]),
      rotateDeg: anim(_drop, ms, ds, const [-6, -3, -3, -3], base: -3),
      sx: anim(_drop, ms, ds, const [.9, 1.05, .98, 1], base: 1),
      sy: anim(_drop, ms, ds, const [1.1, .93, 1.02, 1], base: 1),
    );
    final dropOpacity = anim(
      _drop,
      ms,
      const [0, .55, 1],
      const [0, 1, 1],
      base: 1,
    );
    const sq = [0.0, .3, .6, 1.0];
    final squash = CssTransform(
      sx: anim(_squash, ms, sq, const [1, 1.06, .97, 1], base: 1),
      sy: anim(_squash, ms, sq, const [1, .9, 1.04, 1], base: 1),
    );
    const pk = [0.0, .25, .4, .52, .62, 1.0];
    final punchOn = _punch.active(ms);
    final punch = CssTransform(
      ty: anim(_punch, ms, pk, const [-200, 0, 0, 22, 18, -220]),
      sx: anim(_punch, ms, pk, const [1, 1, 1, 1.06, 1, 1], base: 1),
      sy: anim(_punch, ms, pk, const [1, 1, 1, .86, 1, 1], base: 1),
    );
    final punchOpacity = punchOn
        ? anim(_punch, ms, const [0, .25, 1], const [0, 1, 0])
        : 0.0;

    Widget chad(
      double size,
      Color color,
      double dx,
      double dur,
      double delay, {
      bool lit = false,
    }) {
      final a = CssAnim.forwards(dur, delay: delay, curve: CssEase.easeIn);
      if (!a.active(ms)) return const SizedBox.shrink();
      final t = CssTransform(
        tx: anim(a, ms, const [0, 1], [0, dx]),
        ty: anim(a, ms, const [0, 1], const [0, 150]),
        rotateDeg: anim(a, ms, const [0, 1], const [0, 220]),
      );
      return fade(
        anim(a, ms, const [0, 1], const [1, 0]),
        t.apply(
          ClayBox(
            width: size,
            height: size,
            oval: true,
            color: color,
            insets: lit ? const [InsetShadow(2, 2, 3, C.white)] : const [],
          ),
        ),
      );
    }

    return SizedBox(
      width: 260,
      height: 320,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          at(
            50,
            292,
            _ground(
              ms,
              160,
              20,
              const CssAnim(400, delay: 450, curve: CssEase.easeOut),
            ),
          ),
          at(
            34,
            60,
            fade(
              dropOpacity,
              drop.apply(squash.apply(_ticket(), origin: Alignment.topCenter)),
            ),
          ),
          at(124, 74, chad(12, C.ticketBottom, -30, 700, 1170, lit: true)),
          at(124, 74, chad(9, C.chad, 26, 760, 1200)),
          at(92, 4, fade(punchOpacity, punch.apply(_punchBody()))),
        ],
      ),
    );
  }

  Widget _ticket() {
    // The band is the status badge's colour: Released cyan, Completed green.
    final completed = content.ribbonText == 'COMPLETED';
    final ribbonScale = anim(
      _ribbon,
      ms,
      const [0, .65, 1],
      const [1.8, .94, 1],
      base: 1,
    );
    final ribbonOpacity = anim(
      _ribbon,
      ms,
      const [0, .65, 1],
      const [0, 1, 1],
      base: 1,
    );
    final holeScale = anim(_hole, ms, const [0, 1], const [0, 1], base: 1);
    return _withTicketShadow(
      SizedBox(
        width: 192,
        height: 210,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            _TicketCard(
              width: 192,
              height: 210,
              notchAt: .72,
              padding: const EdgeInsets.fromLTRB(14, 34, 14, 16),
              overlays: [
                Positioned(
                  left: 87,
                  top: 10,
                  child: Transform.scale(
                    scale: holeScale,
                    child: ClayBox(
                      width: 18,
                      height: 18,
                      oval: true,
                      color: C.hole,
                      insets: const [InsetShadow(0, 3, 4, C.dark60)],
                      shadows: [cssShadow(0, 1, 0, 0, C.light70)],
                    ),
                  ),
                ),
              ],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    ticketHeader,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StatusPopupType.ticketHeader.copyWith(
                      color: C.ticketLabel,
                    ),
                  ),
                  const SizedBox(height: 8 + 6),
                  Text(
                    content.ticketLabel,
                    style: StatusPopupType.ticketLabel.copyWith(
                      color: C.ticketLabel,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      content.ticketCode,
                      maxLines: 1,
                      style: StatusPopupType.code.copyWith(color: C.ticketCode),
                    ),
                  ),
                  const SizedBox(height: 8 + 18),
                  const DashedRule(color: C.ticketRule),
                ],
              ),
            ),
            Positioned(
              left: -22,
              right: -22,
              top: 96,
              height: 44,
              child: fade(
                ribbonOpacity,
                Transform.rotate(
                  angle: -14 * 3.141592653589793 / 180,
                  child: Transform.scale(
                    scale: ribbonScale,
                    child: ClayBox(
                      radius: 14,
                      gradient: CssGradient.linear(160, [
                        completed ? C.completedTop : C.releasedTop,
                        completed ? C.completedBottom : C.releasedBottom,
                      ]),
                      insets: [
                        InsetShadow(4, 5, 8, C.light45),
                        InsetShadow(-5, -6, 10, completed ? C.completedShade : C.releasedShade),
                      ],
                      shadows: [cssShadow(0, 10, 16, -6, C.dropShadowSoft)],
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const StrokeGlyph(
                            Glyph.check,
                            size: 18,
                            stroke: 3.6,
                            color: C.white,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            content.ribbonText,
                            style: StatusPopupType.ribbon.copyWith(
                              color: C.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      size: const Size(192, 210),
      notchAt: .72,
      color: C.ticketShadowDeep,
    );
  }

  Widget _punchBody() => SizedBox(
    width: 76,
    height: 70,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 44,
          child: ClayBox(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(22),
              bottom: Radius.circular(14),
            ),
            gradient: const CssGradient.linear(160, [C.blueLight, C.blue]),
            insets: const [
              InsetShadow(4, 5, 8, C.light50),
              InsetShadow(-5, -6, 10, C.blueShadeSoft),
            ],
            shadows: [cssShadow(0, 10, 14, -6, C.dropShadowSoft)],
          ),
        ),
        at(
          28,
          40,
          const ClayBox(
            width: 20,
            height: 24,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(10)),
            gradient: CssGradient.linear(90, [
              C.pinDark,
              C.pinLight,
              C.pinDark,
            ]),
          ),
        ),
      ],
    ),
  );
}

/// `cubic-bezier(.3,1.6,.5,1)`: the checklist badges' pop.
const _badgeCurve = Cubic(0.3, 1.6, 0.5, 1);

/// `@keyframes fDrop` / `jDrop` (the same keyframes): falls from 300px
/// above, squashes on landing, settles.
CssTransform _exceptionDrop(CssAnim a, double ms) {
  const stops = [0.0, .6, .8, 1.0];
  return CssTransform(
    ty: anim(a, ms, stops, const [-300, 8, -3, 0]),
    sx: anim(a, ms, stops, const [.92, 1.04, .99, 1], base: 1),
    sy: anim(a, ms, stops, const [1.08, .95, 1.01, 1], base: 1),
  );
}

double _exceptionDropOpacity(CssAnim a, double ms) =>
    anim(a, ms, const [0, .6, 1], const [0, 1, 1], base: 1);

/// 5 · Flagged for requirement, "Flagged checklist": the clipboard drops
/// in, its rows slide in and tick green, each flagged row turns gold,
/// wiggles, and a clay flag pops up beside it and waves.
///
/// The rows are the application's own requirements ([StatusPopupContent.
/// checklist]); the design had four sample rows.
/// Its timings are kept for rows in the same places; a flagged row in any
/// place gets the flagged row's sequence, a little later for each further
/// flag.
class FlaggedScene extends StatelessWidget {
  final double ms;
  final StatusPopupContent content;

  /// Reduced motion: the loops rest at their first frame.
  final bool still;
  const FlaggedScene({
    super.key,
    required this.ms,
    required this.content,
    this.still = false,
  });

  static const _drop = CssAnim(620, delay: 250, curve: CssEase.drop);

  /// Each row's `fRow` delay: .7s, .9s, 1.1s, 1.3s.
  static double rowAt(int i) => 700 + 200.0 * i;

  /// Each green tick's `fPop` delay: .85s, 1.05s, (1.25s), 1.4s.
  static double tickAt(int i) =>
      const <double>[850, 1050, 1250, 1400][i.clamp(0, 3)];

  static const _normalRow = 32.0;
  static const _flaggedRow = 38.0;
  static const _rowGap = 6.0;

  /// The paper's inside height (178 less 12px top and bottom).
  static const _room = 154.0;

  /// A flagged row is 38px (7px padding); with several flagged rows it
  /// gives up a little padding so four rows still fit on the paper.
  static double flaggedRowHeight(List<ChecklistRow> rows) {
    final flagged = rows.where((r) => r.flagged).length;
    if (flagged == 0) return _flaggedRow;
    final fixed =
        (rows.length - flagged) * _normalRow + (rows.length - 1) * _rowGap;
    return ((_room - fixed) / flagged).clamp(28.0, _flaggedRow);
  }

  @override
  Widget build(BuildContext context) {
    final rows = content.checklist;
    final drop = _exceptionDrop(_drop, ms);
    final flaggedHeight = flaggedRowHeight(rows);
    // Where each flagged row sits on the stage, for its flag: the paper
    // starts 46px down (board 16 + 30), its rows 12px inside.
    final flags = <(double top, int k)>[];
    var y = 46.0 + 12;
    var k = 0;
    for (final r in rows) {
      if (r.flagged) flags.add((y, k++));
      y += (r.flagged ? flaggedHeight : _normalRow) + _rowGap;
    }
    return SizedBox(
      width: 270,
      height: 250,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          at(
            40,
            234,
            fade(
              anim(
                const CssAnim(400, delay: 450, curve: CssEase.easeOut),
                ms,
                const [0, 1],
                const [0, 1],
                base: 1,
              ),
              const BlurredOval(
                width: 190,
                height: 16,
                color: C.groundShadow,
                blur: 7,
              ),
            ),
          ),
          at(
            20,
            16,
            fade(
              _exceptionDropOpacity(_drop, ms),
              drop.apply(_clipboard(rows)),
            ),
          ),
          // Later flags are drawn first, so the top flag's cloth stays in
          // front of the pole below it.
          for (final (top, k) in flags.reversed) at(222, top - 68, _flag(k)),
        ],
      ),
    );
  }

  Widget _clipboard(List<ChecklistRow> rows) {
    var k = 0;
    return SizedBox(
      width: 220,
      height: 220,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClayBox(
            width: 220,
            height: 220,
            radius: 30,
            gradient: const CssGradient.linear(160, [C.boardLight, C.board]),
            insets: const [
              InsetShadow(6, 8, 12, C.light35),
              InsetShadow(-8, -10, 16, C.boardShade),
            ],
            shadows: [cssShadow(0, 18, 28, -12, C.sceneShadow)],
          ),
          at(
            12,
            30,
            ClayBox(
              width: 196,
              height: 178,
              radius: 20,
              gradient: const CssGradient.linear(170, [
                C.sheetTop,
                C.sheetBottom,
              ]),
              insets: const [
                InsetShadow(4, 5, 8, C.light95),
                InsetShadow(-5, -6, 10, C.sheetShade),
              ],
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
              alignment: Alignment.topLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) const SizedBox(height: _rowGap),
                    rows[i].flagged
                        ? _flaggedRowWidget(
                            rows[i],
                            i,
                            k++,
                            flaggedRowHeight(rows),
                          )
                        : _row(rows[i], i),
                  ],
                ],
              ),
            ),
          ),
          // The clip, over the paper.
          at(
            62,
            -14,
            ClayBox(
              width: 96,
              height: 38,
              radius: 16,
              gradient: const CssGradient.linear(160, [C.navyClayLight, C.navyDeep]),
              insets: const [
                InsetShadow(4, 5, 8, C.light45),
                InsetShadow(-5, -6, 10, C.navyShade),
              ],
              shadows: [cssShadow(0, 6, 10, -4, C.dark40)],
            ),
          ),
        ],
      ),
    );
  }

  /// `fRow 260ms ease-out <delay> both`: slides in from 12px left.
  Widget _slideIn(int i, Widget child) {
    final a = CssAnim(260, delay: rowAt(i), curve: CssEase.easeOut);
    return fade(
      anim(a, ms, const [0, 1], const [0, 1], base: 1),
      Transform.translate(
        offset: Offset(anim(a, ms, const [0, 1], const [-12, 0]), 0),
        child: child,
      ),
    );
  }

  Widget _badgePop(double delay, Widget child) {
    final a = CssAnim(320, delay: delay, curve: _badgeCurve);
    final scale = anim(a, ms, const [0, .7, 1], const [0, 1.18, 1], base: 1);
    final opacity = anim(a, ms, const [0, .7, 1], const [0, 1, 1], base: 1);
    return fade(opacity, Transform.scale(scale: scale, child: child));
  }

  Widget _label(String text, TextStyle style) => Expanded(
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
      style: style,
    ),
  );

  Widget _row(ChecklistRow row, int i) => _slideIn(
    i,
    SizedBox(
      height: _normalRow,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            if (row.more)
              const SizedBox(width: 24)
            else
              _badgePop(
                tickAt(i),
                const ClayBox(
                  width: 24,
                  height: 24,
                  radius: 8,
                  gradient: CssGradient.linear(150, [C.successLight, C.success]),
                  insets: [_check],
                  alignment: Alignment.center,
                  child: StrokeGlyph(
                    Glyph.check,
                    size: 14,
                    stroke: 3.6,
                    color: C.white,
                  ),
                ),
              ),
            const SizedBox(width: 10),
            _label(
              row.label,
              StatusPopupType.checklistRow.copyWith(color: C.rowInk),
            ),
          ],
        ),
      ),
    ),
  );

  /// The flagged row: `fRow`, then `fHi` (amber wash, forwards) and
  /// `fWiggle` (no fill), with the "!" badge popping at 1.5s.
  Widget _flaggedRowWidget(ChecklistRow row, int i, int k, double height) {
    final shift = 150.0 * k;
    final hi = CssAnim.forwards(
      300,
      delay: 1550 + shift,
      curve: CssEase.easeOut,
    );
    final wiggle = CssAnim.none(
      420,
      delay: 1700 + shift,
      curve: CssEase.easeInOut,
    );
    final wash = anim(hi, ms, const [0, 1], const [0, 1]);
    final dx = anim(
      wiggle,
      ms,
      const [0, .2, .4, .6, .8, 1],
      const [0, -5, 5, -3, 2, 0],
    );
    return _slideIn(
      i,
      Transform.translate(
        offset: Offset(dx, 0),
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            // rgba(255,255,255,0) -> #FFF0C7, as CSS blends it.
            color: C.flagHighlight.withValues(alpha: wash.clamp(0.0, 1.0)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              _badgePop(
                1500 + shift,
                ClayBox(
                  width: 24,
                  height: 24,
                  radius: 8,
                  gradient: const CssGradient.linear(150, [
                    C.flagBadgeTop,
                    C.flagBadge,
                  ]),
                  insets: const [InsetShadow(2, 3, 4, C.light60)],
                  alignment: Alignment.center,
                  child: Text(
                    '!',
                    style: StatusPopupType.checklistBang.copyWith(
                      color: C.flagInk,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _label(
                row.label,
                StatusPopupType.checklistRowFlagged.copyWith(color: C.flagInk),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The clay flag: `fPole` grows it from the bottom of the pole, then
  /// `fWave 1.1s ease-in-out 2s infinite` waves the cloth.
  Widget _flag(int k) {
    final shift = 150.0 * k;
    final pole = CssAnim(420, delay: 1600 + shift, curve: CssEase.pop);
    final wave = CssAnim.none(
      1100,
      delay: 2000 + shift,
      curve: CssEase.easeInOut,
      iterations: double.infinity,
    );
    final waveMs = still ? 0.0 : ms;
    final skew = anim(wave, waveMs, const [0, .5, 1], const [0, -9, 0]);
    final squeeze = anim(
      wave,
      waveMs,
      const [0, .5, 1],
      const [1, .9, 1],
      base: 1,
    );
    return fade(
      anim(pole, ms, const [0, .7, 1], const [0, 1, 1], base: 1),
      Transform(
        // transform-origin: 4px 100%.
        alignment: const Alignment(4 / 24 - 1, 1),
        transform: Matrix4.diagonal3Values(
          1,
          anim(pole, ms, const [0, .7, 1], const [0, 1.1, 1], base: 1),
          1,
        ),
        child: SizedBox(
          width: 48,
          height: 78,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 7,
                height: 78,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: const LinearGradient(
                    colors: [C.navyClay, C.navyClayLight, C.navyDeep],
                  ),
                ),
              ),
              at(
                5,
                4,
                Transform(
                  // transform-origin: 0 50%; skewY() then scaleX().
                  alignment: Alignment.centerLeft,
                  transform: Matrix4.skewY(skew * 3.141592653589793 / 180)
                    ..scaleByDouble(squeeze, 1, 1, 1),
                  child: const ClayBox(
                    width: 40,
                    height: 30,
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(4),
                      right: Radius.circular(12),
                    ),
                    gradient: CssGradient.linear(160, [C.flagLight, C.flag]),
                    insets: [
                      InsetShadow(3, 3, 5, C.light60),
                      InsetShadow(-3, -4, 6, C.flagShade),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 6 · Rejected, "Fix-it note": the folder from Verified drops in, a paper
/// slides out, an Alert Red sticky note slaps on and flutters, and the folder
/// gives a small sigh. The note's words are [StatusPopupContent.noteText]
/// ("Not approved"), not the design's "Needs a fix": a rejected
/// application cannot be fixed and sent again.
class RejectedScene extends StatelessWidget {
  final double ms;
  final StatusPopupContent content;
  final bool still;
  const RejectedScene({
    super.key,
    required this.ms,
    required this.content,
    this.still = false,
  });

  static const _drop = CssAnim(620, delay: 250, curve: CssEase.drop);
  static const _sigh = CssAnim.none(600, delay: 1750, curve: CssEase.easeInOut);
  static const _paper = CssAnim(640, delay: 850, curve: Cubic(.3, 1.2, .4, 1));
  static const _slap = CssAnim(420, delay: 1450, curve: Cubic(.5, 0, .35, 1.3));
  static const _flutter = CssAnim.none(
    2600,
    delay: 2300,
    curve: CssEase.easeInOut,
    iterations: double.infinity,
  );

  @override
  Widget build(BuildContext context) {
    final drop = _exceptionDrop(_drop, ms);
    final sigh = CssTransform(
      sx: anim(_sigh, ms, const [0, .4, 1], const [1, 1.04, 1], base: 1),
      sy: anim(_sigh, ms, const [0, .4, 1], const [1, .94, 1], base: 1),
    );
    return SizedBox(
      width: 260,
      height: 230,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          at(
            40,
            214,
            fade(
              anim(
                const CssAnim(400, delay: 450, curve: CssEase.easeOut),
                ms,
                const [0, 1],
                const [0, 1],
                base: 1,
              ),
              const BlurredOval(
                width: 180,
                height: 16,
                color: C.groundShadow,
                blur: 7,
              ),
            ),
          ),
          at(
            30,
            86,
            fade(
              _exceptionDropOpacity(_drop, ms),
              drop.apply(sigh.apply(_folder(), origin: Alignment.bottomCenter)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _folder() => SizedBox(
    width: 200,
    height: 132,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        at(
          12,
          0,
          const ClayBox(
            width: 80,
            height: 30,
            radius: 12,
            gradient: CssGradient.linear(160, [C.folderLight, C.folderTab]),
          ),
        ),
        at(
          0,
          12,
          const ClayBox(
            width: 200,
            height: 120,
            radius: 24,
            gradient: CssGradient.linear(160, [C.folderLight, C.folderBack]),
            insets: [
              InsetShadow(6, 8, 12, C.light40),
              InsetShadow(-8, -10, 16, C.folderShade),
            ],
          ),
        ),
        at(
          26,
          18,
          Transform.translate(
            offset: Offset(
              0,
              anim(_paper, ms, const [0, .7, 1], const [0, -78, -72]),
            ),
            child: _sheet(),
          ),
        ),
        at(
          0,
          48,
          ClayBox(
            width: 200,
            height: 84,
            radius: 24,
            gradient: const CssGradient.linear(160, [
              C.folderFrontLight,
              C.folderFront,
            ]),
            insets: const [
              InsetShadow(6, 8, 12, C.light50),
              InsetShadow(-8, -10, 16, C.folderFrontShade),
            ],
            shadows: [cssShadow(0, 16, 26, -12, C.sceneShadow)],
            alignment: Alignment.center,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 176),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: C.light55,
                borderRadius: BorderRadius.circular(999),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  content.reference,
                  maxLines: 1,
                  style: StatusPopupType.folderReference.copyWith(
                    color: C.folderInk,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _sheet() => SizedBox(
    width: 148,
    height: 104,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        ClayBox(
          width: 148,
          height: 104,
          radius: 14,
          color: C.paperCream,
          insets: const [InsetShadow(-4, -5, 8, C.dark08)],
          shadows: [cssShadow(0, 4, 8, -2, C.dark18)],
          padding: const EdgeInsets.all(16),
          alignment: Alignment.topLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, (w, c)) in const [
                (.55, C.lineGold),
                (.85, C.lineGoldSoft),
                (.70, C.lineRed),
              ].indexed) ...[
                if (i > 0) const SizedBox(height: 8),
                FractionallySizedBox(
                  widthFactor: w,
                  child: Container(
                    height: 7,
                    decoration: BoxDecoration(
                      color: c,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        // right: -18px; top: -14px.
        at(148 + 18 - 70, -14, _note()),
      ],
    ),
  );

  /// `jSlap` (rotate 20deg scale 1.7 -> 6deg .95 -> 8deg 1), then
  /// `jFlutter` (8deg -> 4deg -> 8deg) for as long as the pop-up is open.
  Widget _note() {
    final double rotate;
    final double scale;
    final flutter = _flutter.progress(still ? 0 : ms);
    if (flutter != null) {
      rotate = track(
        flutter,
        const [0, .5, 1],
        const [8, 4, 8],
        _flutter.curve,
      );
      scale = 1;
    } else {
      rotate = anim(_slap, ms, const [0, .65, 1], const [20, 6, 8], base: 8);
      scale = anim(_slap, ms, const [0, .65, 1], const [1.7, .95, 1], base: 1);
    }
    return fade(
      anim(_slap, ms, const [0, .65, 1], const [0, 1, 1], base: 1),
      Transform(
        // transform-origin: 30% 0.
        alignment: const Alignment(-0.4, -1),
        transform: Matrix4.rotationZ(rotate * 3.141592653589793 / 180)
          ..scaleByDouble(scale, scale, 1, 1),
        child: ClayBox(
          width: 70,
          height: 62,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(12),
            topRight: Radius.circular(12),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(12),
          ),
          gradient: const CssGradient.linear(155, [C.noteLight, C.note]),
          insets: const [
            InsetShadow(3, 4, 6, C.light55),
            InsetShadow(-4, -5, 8, C.noteShade),
          ],
          shadows: [cssShadow(0, 8, 12, -4, C.dark40)],
          padding: const EdgeInsets.symmetric(horizontal: 2),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const StrokeGlyph(
                Glyph.pencil,
                size: 20,
                stroke: 2.6,
                color: C.noteInk,
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  content.noteText,
                  maxLines: 1,
                  style: StatusPopupType.stickyNote.copyWith(color: C.noteInk),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
