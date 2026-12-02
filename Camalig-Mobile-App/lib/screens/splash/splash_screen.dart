import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../main.dart';
import '../../services/citizen_session_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/fade_page_route.dart';
import '../onboarding/onboarding_screen.dart';
import 'opening_film.dart';

/// The every-launch opening. It leads into the [OnboardingScreen] welcome
/// pages whenever no one is signed in (owner, 2026-10-12: they used to show
/// once per phone, and never again after the first launch), and straight to
/// [AuthGate] when someone is.
///
/// It plays the [OpeningFilm] (owner, 2026-12-02: the heritage-town animation),
/// five seconds from the town at dusk, through a capiz window, to the seal, the
/// name and the tagline, then holds the last frame for a moment. A tap anywhere
/// skips to that last frame. Under reduce motion the last frame shows at once,
/// briefly. The Android launch window is the same navy, so the hand-off from
/// the system to this screen does not jump.
///
/// One [AnimationController] carries the whole film, its hold included, and
/// the film reads its time from it. A raw `Timer` for the hold would not be
/// tied to the frame scheduler, and a widget test's `pumpAndSettle` would
/// return while it was still pending, stranding every test that starts the
/// app here.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  /// The film, then the last frame held.
  static const filmSeconds = OpeningFilm.end;
  static const holdSeconds = 0.5;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  static const _total = SplashScreen.filmSeconds + SplashScreen.holdSeconds;

  /// Under reduce motion: the last frame, held briefly.
  static const _reducedHold = Duration(milliseconds: 1200);

  late final AnimationController _controller = AnimationController(vsync: this);
  bool _started = false;
  bool _reduced = false;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    unawaited(OpeningFilm.preload());
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) unawaited(_leave());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduced = MediaQuery.disableAnimationsOf(context);
    _controller.duration = _reduced ? _reducedHold : Duration(milliseconds: (_total * 1000).round());
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    // The film's rasterised stone, wood and clay are not needed again.
    OpeningFilm.release();
    super.dispose();
  }

  /// Seconds into the film.
  double get _time => _reduced ? SplashScreen.filmSeconds : _controller.value * _total;

  /// A tap skips to the last frame, which holds as usual and then leaves.
  void _skip() {
    if (_reduced || _left || _time >= SplashScreen.filmSeconds) return;
    _controller.forward(from: SplashScreen.filmSeconds / _total);
  }

  Future<void> _leave() async {
    if (_left || !mounted) return;
    _left = true;

    // Whether anyone is signed in: the saved session is read as the app
    // starts, and is almost always ready by now. Defence in depth: nothing
    // awaits this, so anything that escapes here strands the citizen on the
    // splash with no way forward; on any trouble, the welcome pages show.
    var signedIn = false;
    try {
      final session = context.read<CitizenSessionService>();
      if (session.loading) {
        final loaded = Completer<void>();
        void check() {
          if (!session.loading && !loaded.isCompleted) loaded.complete();
        }

        session.addListener(check);
        await loaded.future.timeout(const Duration(seconds: 10), onTimeout: () {});
        session.removeListener(check);
      }
      signedIn = session.isSignedIn;
    } catch (_) {
      // Show the welcome pages rather than not navigating at all.
    }
    if (!mounted) return;

    // pushReplacement (never push): the next screen becomes the new *root*
    // route. See AuthGate's doc comment in main.dart for why that matters.
    //
    // Into the welcome pages the seal and the name stay on screen and fly
    // into the header (the shared hero tags), so that hand-off is slower —
    // long enough to see them travel.
    final reduce = MediaQuery.disableAnimationsOf(context);
    Navigator.of(context).pushReplacement(
      signedIn
          ? fadePageRoute(const AuthGate())
          : fadePageRoute(const OnboardingScreen(), duration: Duration(milliseconds: reduce ? 200 : 800)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.navy900,
        body: Semantics(
          label: '${OpeningFilm.title}. ${OpeningFilm.tagline}.',
          hint: 'Tap to skip',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _skip,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => OpeningFilm(time: _time),
            ),
          ),
        ),
      ),
    );
  }
}
