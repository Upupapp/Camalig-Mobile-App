import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../l10n/tr.dart';
import '../../services/status_popup.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../theme/status_popup_colors.dart';
import 'clay.dart';
import 'heritage_stage.dart';
import 'status_popup_scenes.dart';

/// What the resident chose on a status pop-up.
enum StatusPopupAction {
  /// The main button: "View request", "View status" or "Done". The pop-up
  /// closes onto the request it covers.
  primary,

  /// Ready to claim: close onto the page's where-and-how-to-claim card
  /// ("See where to claim it").
  claimDetails,

  /// Flagged: go to the flagged document's replace control ("Replace the
  /// flagged document").
  replace,

  /// Rejected: start a new application for the same service ("Apply
  /// Again").
  applyAgain,

  /// Close (X) or the system back gesture.
  close,
}

/// Shows the clay pop-up for [content] over the current screen and returns
/// what the resident chose. The request page stays underneath, dimmed and
/// blurred, so every choice closes onto it.
Future<StatusPopupAction> showStatusPopup(
  BuildContext context,
  StatusPopupContent content,
) async {
  final result = await showGeneralDialog<StatusPopupAction>(
    context: context,
    barrierDismissible: false,
    barrierColor: StatusPopupColors.scrim.withValues(alpha: 0),
    barrierLabel: content.title,
    // The scrim fades in on the pop-up's own clock; closing fades out.
    transitionDuration: const Duration(milliseconds: 150),
    pageBuilder: (_, _, _) => StatusPopupOverlay(content: content),
    transitionBuilder: (_, animation, _, child) =>
        animation.status == AnimationStatus.reverse
        ? FadeTransition(opacity: animation, child: child)
        : child,
  );
  return result ?? StatusPopupAction.close;
}

/// The pop-up itself: scrim, scene, title, subtitle, button and Close, all
/// on one clock that reproduces the design's keyframes. The exceptions
/// (flagged, rejected) add a reason card. Under reduced motion it
/// paints the final frame and nothing loops.
class StatusPopupOverlay extends StatefulWidget {
  final StatusPopupContent content;

  /// Holds the clock at this time (ms), for frame captures; null runs it.
  final double? frozenAt;

  const StatusPopupOverlay({super.key, required this.content, this.frozenAt});

  @override
  State<StatusPopupOverlay> createState() => _StatusPopupOverlayState();
}

class _StatusPopupOverlayState extends State<StatusPopupOverlay>
    with TickerProviderStateMixin {
  late final SceneTiming _timing = SceneTiming.of(widget.content.kind);
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _timing.total.round()),
  );

  /// `cFloat 3s ease-in-out infinite` for the claim ticket; for the
  /// exceptions, one period of their loop (`fWave`, `jFlutter`).
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_timing.loopPeriod ?? 3000).round()),
  );
  /// The stage's ambient clock (stars, embers, the panes' flicker), in
  /// seconds; it keeps going after the scene's own clock ends.
  late final AnimationController _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );
  bool _started = false;
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final still =
        MediaQuery.maybeDisableAnimationsOf(context) == true ||
        MediaQuery.maybeAccessibleNavigationOf(context) == true;
    final frozen = widget.frozenAt;
    _still = frozen == null && still;
    if (frozen != null) {
      _clock.value = (frozen / _timing.total).clamp(0.0, 1.0);
      if (frozen > _timing.total && _floats && !_loops) {
        _float.value = ((frozen - 3600) / 3000) % 1;
      }
    } else if (still) {
      _clock.value = 1;
    } else {
      _ambient.repeat();
      _clock.forward().whenComplete(() {
        if (mounted && _floats) _float.repeat();
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        widget.content.title,
        Directionality.of(context),
      );
    });
  }

  bool get _floats => widget.content.kind == StatusPopupKind.release || _loops;

  /// The exceptions' loops, read from the scene's own clock past its end.
  bool get _loops => _timing.loopPeriod != null;

  /// The scene's time: the clock, then (exceptions) the loop running on
  /// past the end. A frozen frame is drawn at exactly that time.
  double _sceneMs(double ms) {
    final frozen = widget.frozenAt;
    if (!_loops) return ms;
    if (frozen != null) return frozen;
    if (_still || !_clock.isCompleted) return ms;
    return _timing.total + _float.value * _timing.loopPeriod!;
  }

  @override
  void dispose() {
    _clock.dispose();
    _float.dispose();
    _ambient.dispose();
    super.dispose();
  }

  void _close(StatusPopupAction action) => Navigator.of(context).pop(action);

  StatusPopupAction get _primaryAction => switch (widget.content.primary) {
    StatusPopupPrimary.close => StatusPopupAction.primary,
    StatusPopupPrimary.claimDetails => StatusPopupAction.claimDetails,
    StatusPopupPrimary.replace => StatusPopupAction.replace,
    StatusPopupPrimary.applyAgain => StatusPopupAction.applyAgain,
  };

  @override
  Widget build(BuildContext context) {
    final content = widget.content;
    final padding = MediaQuery.paddingOf(context);
    return PopScope(
      canPop: true,
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: content.title,
        child: Material(
          type: MaterialType.transparency,
          child: AnimatedBuilder(
            animation: Listenable.merge([_clock, _float, _ambient]),
            builder: (context, _) {
              final ms = _clock.value * _timing.total;
              final night = _scrimAmount(const CssAnim(300, curve: CssEase.easeOut), ms);
              final exception = content.kind.isException;
              const fadeIn = CssAnim(300, curve: CssEase.easeOut);
              final closeAnim = CssAnim(
                300,
                delay: _timing.closeAt,
                curve: CssEase.easeOut,
              );
              final closeOpacity = anim(
                closeAnim,
                ms,
                const [0, 1],
                const [0, 1],
                base: 1,
              );
              return Stack(
                fit: StackFit.expand,
                children: [
                  // The design's `background: rgba(<scrim>,.6); backdrop-filter:
                  // blur(10px)`, fading in over 300ms.
                  Positioned.fill(
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(
                          sigmaX: 10 * _scrimAmount(fadeIn, ms),
                          sigmaY: 10 * _scrimAmount(fadeIn, ms),
                        ),
                        child: ColoredBox(
                          color: _scrim.withValues(
                            alpha: _scrim.a * _scrimAmount(fadeIn, ms),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // The opening film's night over the blurred page, and its
                  // capiz embers drifting up.
                  Positioned.fill(
                    child: IgnorePointer(
                      child: HeritageNight(amount: night, time: _ambientTime, exception: exception),
                    ),
                  ),
                  Positioned.fill(
                    child: CapizEmbers(amount: night, time: _ambientTime, dim: exception ? 0.5 : 1),
                  ),
                  Positioned.fill(
                    child: SafeArea(
                      child: LayoutBuilder(
                        builder: (context, box) => SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: box.maxHeight,
                            ),
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                _timing.side,
                                AppSpacing.page + AppSpacing.sm,
                                _timing.side,
                                24,
                              ),
                              child: _column(content, ms),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: padding.top + 8,
                    right: 18,
                    child: IgnorePointer(
                      ignoring: closeOpacity <= 0,
                      child: fade(closeOpacity, _CloseButton(onTap: _close)),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// The ambient clock in seconds: running, frozen with the frame, or still.
  double get _ambientTime {
    final frozen = widget.frozenAt;
    if (frozen != null) return frozen / 1000;
    if (_still) return 0;
    return _ambient.value * 60;
  }

  Color get _scrim => widget.content.kind.isException
      ? StatusPopupColors.scrimException
      : StatusPopupColors.scrim;

  double _scrimAmount(CssAnim a, double ms) =>
      anim(a, ms, const [0, 1], const [0, 1], base: 1);

  Widget _column(StatusPopupContent content, double ms) {
    final text = CssAnim(380, delay: _timing.textAt, curve: CssEase.easeOut);
    final button = CssAnim(
      380,
      delay: _timing.buttonAt,
      curve: CssEase.easeOut,
    );
    Widget rise(CssAnim a, Widget child) => fade(
      anim(a, ms, const [0, 1], const [0, 1], base: 1),
      Transform.translate(
        offset: Offset(0, anim(a, ms, const [0, 1], const [16, 0])),
        child: child,
      ),
    );
    final buttonShown = (button.progress(ms) ?? 1) > 0;
    final floatT = _floats && !_loops ? _float.value : 0.0;
    final sceneMs = _sceneMs(ms);
    final cardAt = _timing.cardAt;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ExcludeSemantics(
          excluding: content.kind != StatusPopupKind.release,
          child: _sceneSemantics(
            content,
            _onCapizWindow(
              content,
              ms,
              FittedBox(
              fit: BoxFit.scaleDown,
              child: switch (content.kind) {
                StatusPopupKind.verification => VerificationScene(
                  ms: ms,
                  content: content,
                ),
                StatusPopupKind.approved => ApprovedScene(
                  ms: ms,
                  content: content,
                ),
                StatusPopupKind.release => ReleaseScene(
                  ms: ms,
                  content: content,
                  float: floatT,
                ),
                StatusPopupKind.released => ReleasedScene(
                  ms: ms,
                  content: content,
                ),
                StatusPopupKind.flagged => FlaggedScene(
                  ms: sceneMs,
                  content: content,
                  still: _still,
                ),
                StatusPopupKind.rejected => RejectedScene(
                  ms: sceneMs,
                  content: content,
                  still: _still,
                ),
              },
              ),
            ),
          ),
        ),
        SizedBox(height: _timing.gap),
        rise(
          text,
          Column(
            children: [
              Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  content.title,
                  key: const ValueKey('status-popup-title'),
                  textAlign: TextAlign.center,
                  style:
                      (content.kind.isException
                              ? StatusPopupType.titleException
                              : StatusPopupType.title)
                          .copyWith(color: StatusPopupColors.white),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              // The gold flare, as under the film's name.
              GoldFlareRule(progress: anim(CssAnim(520, delay: _timing.textAt + 120, curve: CssEase.easeOut), ms, const [0, 1], const [0, 1], base: 1)),
              const SizedBox(height: AppSpacing.sm),
              Text(
                content.subtitle,
                key: const ValueKey('status-popup-subtitle'),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: StatusPopupType.subtitle.copyWith(
                  color: StatusPopupColors.subtitle,
                ),
              ),
            ],
          ),
        ),
        if (cardAt != null && content.reasonHeading != null) ...[
          SizedBox(height: _timing.gap),
          rise(
            CssAnim(380, delay: cardAt, curve: CssEase.easeOut),
            _ReasonCard(content: content),
          ),
        ],
        SizedBox(height: _timing.gap),
        rise(
          button,
          IgnorePointer(
            ignoring: !buttonShown,
            child: Column(
              children: [
                _ClayButton(
                  label: content.buttonLabel,
                  onTap: () => _close(_primaryAction),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The scene in front of a lit capiz window, as the film's last shot.
  Widget _onCapizWindow(StatusPopupContent content, double ms, Widget scene) => Stack(
    alignment: Alignment.center,
    clipBehavior: Clip.none,
    children: [
      // As big as the scene, the window spilling evenly past its edges.
      Positioned.fill(
        child: OverflowBox(
          minWidth: 380,
          maxWidth: 380,
          minHeight: 330,
          maxHeight: 330,
          child: CapizWindow(
            ms: ms,
            time: _ambientTime,
            still: _still,
            dim: content.kind.isException ? 0.55 : 1,
          ),
        ),
      ),
      scene,
    ],
  );

  /// The flagged checklist is read out as a list; the other scenes are
  /// pictures of what the text says.
  Widget _sceneSemantics(StatusPopupContent content, Widget scene) {
    if (content.kind != StatusPopupKind.flagged) return scene;
    final rows = [
      for (final r in content.checklist)
        r.more
            ? r.label
            : '${r.label}, ${r.flagged ? tr('needs attention') : tr('received')}',
    ];
    return Semantics(
      container: true,
      label: '${tr('Requirements')}: ${rows.join('. ')}.',
      child: ExcludeSemantics(child: scene),
    );
  }
}

/// The exceptions' reason card: who flagged or decided it, and their words.
class _ReasonCard extends StatelessWidget {
  final StatusPopupContent content;
  const _ReasonCard({required this.content});

  @override
  Widget build(BuildContext context) {
    final heading = content.kind == StatusPopupKind.rejected
        ? StatusPopupColors.reasonHeadingRed
        : StatusPopupColors.reasonHeadingFlag;
    return Semantics(
      container: true,
      child: ClayBox(
        key: const ValueKey('status-popup-reason'),
        width: double.infinity,
        radius: AppRadius.lg,
        gradient: const CssGradient.linear(170, [
          StatusPopupColors.reasonTop,
          StatusPopupColors.reasonBottom,
        ]),
        insets: const [
          InsetShadow(3, 4, 6, StatusPopupColors.light90),
          InsetShadow(-4, -5, 8, StatusPopupColors.reasonShade),
        ],
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // `text-transform: uppercase`, read out in its own case.
            Semantics(
              label: content.reasonHeading,
              excludeSemantics: true,
              child: Text(
                content.reasonHeading!.toUpperCase(),
                key: const ValueKey('status-popup-reason-heading'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: StatusPopupType.reasonHeading.copyWith(color: heading),
              ),
            ),
            for (final line in content.reasonLines) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                line,
                maxLines: content.reasonLines.length > 1 ? 2 : 4,
                overflow: TextOverflow.ellipsis,
                style: StatusPopupType.reasonBody.copyWith(
                  color: StatusPopupColors.reasonInk,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The main button: the app's gold action (GoldActionButton, AppButton's
/// primary) in clay: a gold pill, navy type, a navy drop shadow. 54px tall.
class _ClayButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _ClayButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      key: const ValueKey('status-popup-button'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ClayBox(
        height: 54,
        width: double.infinity,
        radius: AppRadius.full,
        gradient: const CssGradient.linear(180, [
          StatusPopupColors.buttonTop,
          StatusPopupColors.buttonMid,
          StatusPopupColors.buttonBottom,
        ]),
        insets: const [
          InsetShadow(4, 5, 8, StatusPopupColors.light40),
          InsetShadow(-5, -6, 10, StatusPopupColors.goldShade),
        ],
        shadows: [cssShadow(0, 4, 10, 0, StatusPopupColors.buttonShadow)],
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        // A long label (in Filipino especially) takes a second line rather
        // than losing its end.
        child: Text(
          label,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: StatusPopupType.button.copyWith(
            color: StatusPopupColors.buttonInk,
          ),
        ),
      ),
    ),
  );
}

/// The round Close (X), 44px.
class _CloseButton extends StatelessWidget {
  final void Function(StatusPopupAction) onTap;
  const _CloseButton({required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tr('Close'),
    excludeSemantics: true,
    onTap: () => onTap(StatusPopupAction.close),
    child: GestureDetector(
      key: const ValueKey('status-popup-close'),
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(StatusPopupAction.close),
      child: const ClayBox(
        width: 44,
        height: 44,
        oval: true,
        color: StatusPopupColors.closeFill,
        insets: [
          InsetShadow(2, 3, 5, StatusPopupColors.closeLight),
          InsetShadow(-3, -4, 6, StatusPopupColors.closeDark),
        ],
        alignment: Alignment.center,
        child: StrokeGlyph(
          Glyph.close,
          size: 18,
          stroke: 2.4,
          color: StatusPopupColors.white,
        ),
      ),
    ),
  );
}
