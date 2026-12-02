import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// The one tag the opening film's name (MUNICIPALITY OF CAMALIG) and the welcome
/// pages' wordmark (Municipality of Camalig) share, so the name flies into the
/// header beside the seal as the screens change (owner, 2026-12-02: "transition
/// the seal to the onboarding screens"; the name goes with it).
const camaligNameHeroTag = 'camalig-name';

/// The name's path: across at an even pace, but rising more slowly than the
/// seal's arc, so it travels just under the seal instead of across it.
RectTween nameRectTween(Rect? begin, Rect? end) => _NameRectTween(begin: begin, end: end);

class _NameRectTween extends RectTween {
  _NameRectTween({super.begin, super.end});

  @override
  Rect? lerp(double t) {
    final b = begin, e = end;
    if (b == null || e == null) return super.lerp(t);
    final mid = lerpDouble(b.top, e.top, .45)!;
    final top = (1 - t) * (1 - t) * b.top + 2 * (1 - t) * t * mid + t * t * e.top;
    return Rect.fromLTWH(lerpDouble(b.left, e.left, t)!, top, lerpDouble(b.width, e.width, t)!, lerpDouble(b.height, e.height, t)!);
  }
}

/// In flight, the two names cross-fade: the film's capitals give way to the
/// header's wordmark a third of the way in, each fitted to the flying box.
Widget nameFlightShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  final from = (fromHeroContext.widget as Hero).child;
  final to = (toHeroContext.widget as Hero).child;
  return Material(
    type: MaterialType.transparency,
    child: AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final v = direction == HeroFlightDirection.push ? animation.value : 1 - animation.value;
        final m = Curves.easeInOut.transform(((v - .3) / .3).clamp(0.0, 1.0));
        Widget fit(Widget child) => FittedBox(fit: BoxFit.contain, alignment: Alignment.centerLeft, child: child);
        return Stack(
          fit: StackFit.expand,
          children: [
            Opacity(opacity: 1 - m, child: fit(from)),
            Opacity(opacity: m, child: fit(to)),
          ],
        );
      },
    ),
  );
}
