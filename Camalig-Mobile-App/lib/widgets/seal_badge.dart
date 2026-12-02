import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/camalig_seal.dart';

/// The one tag the opening screen's seal and the welcome pages' seal share,
/// so Flutter flies the first into the second as the screens change (owner,
/// 2026-10-12: "the logo remains and morphs to the logo on the upper left").
const camaligSealHeroTag = 'camalig-seal';

/// The municipal seal, filling the whole circle it is given: no plate, no rim
/// (owner, 2026-12-02: the white outline removed and the seal enlarged to the
/// size the outlined badge had).
///
/// The same drawing at every size, so in flight between the opening film and
/// the welcome header only the size changes. [shadow] (0 to 1) is the opening
/// film's deep drop shadow; it fades out as the seal flies, since the
/// header's seal has none.
class SealBadge extends StatelessWidget {
  const SealBadge({super.key, this.shadow = 0, this.semanticLabel});

  final double shadow;

  /// Announced when set; otherwise the seal is decoration beside a label
  /// that already names the municipality.
  final String? semanticLabel;

  /// Decoded once at the largest size it is shown, so a flight between sizes
  /// never decodes it again.
  static int cacheWidth(BuildContext context) => (260 * MediaQuery.devicePixelRatioOf(context)).round();

  /// The seal's own circle spans 437 of its 500-pixel image (a transparent
  /// margin around it), so the image is drawn this much larger to fill [d].
  static const _fill = 500 / 437;

  @override
  Widget build(BuildContext context) {
    final cache = cacheWidth(context);
    return LayoutBuilder(
      builder: (context, box) {
        final d = box.biggest.shortestSide;
        return Container(
          width: d,
          height: d,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: shadow <= 0
                ? null
                : [
                    BoxShadow(color: AppColors.navy950.withValues(alpha: 0.45 * shadow), blurRadius: 40, offset: const Offset(0, 16)),
                    BoxShadow(color: AppColors.gold400.withValues(alpha: 0.08 * shadow), spreadRadius: 6),
                  ],
          ),
          child: ClipOval(
            child: Transform.scale(
              scale: _fill,
              child: Image.asset(
                camaligSealAsset,
                fit: BoxFit.contain,
                cacheWidth: cache,
                semanticLabel: semanticLabel,
                excludeFromSemantics: semanticLabel == null,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The seal in flight: its shadow fading from the opening screen's to none.
Widget sealFlightShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  return AnimatedBuilder(
    animation: animation,
    builder: (context, _) => SealBadge(shadow: direction == HeroFlightDirection.push ? 1 - animation.value : animation.value),
  );
}
