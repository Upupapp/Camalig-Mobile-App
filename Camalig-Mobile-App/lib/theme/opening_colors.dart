import 'package:flutter/material.dart';

import 'app_colors.dart';

/// The opening film's illustration colours (lib/screens/splash/opening_film.dart),
/// from the owner's "Camalig Opening Animation" design (2026-12-01).
///
/// The film is drawn in the Camalig palette ([AppColors]: Deep Forest, Camalig
/// Blue, Mint, Mayon Gold, Ricefield Green); these are only the extra
/// shades its painted rice, palm, water drop and light need. They belong to
/// the artwork, not to the interface: never use them for UI.
class OpeningColors {
  OpeningColors._();

  // The palette's own colours, as the film names them.
  static const navy = AppColors.navy900;
  static const cloud = AppColors.brand50;
  static const blue = AppColors.brand400;
  static const gold = AppColors.gold500;
  static const green = AppColors.emerald500;

  /// The lake without shaders: the horizon's green into the deep.
  static const seaFallbackTop = Color(0xFF175541);
  static const seaFallbackDeep = Color(0xFF072820);

  /// The water drop's lit side.
  static const dropLight = Color(0xFF97BC9D);

  /// The gold flare's hot centre.
  static const flareCore = Color(0xFFFFF3D6);

  /// Shadows: under the seal, and behind the name and tagline.
  static const shade = Color(0xFF02100B);
  static const textShade = Color(0xFF03140F);

  // Rice: leaves dark to light, the stem into the ripe head, the grains.
  static const riceLeafDark = Color(0xFF0C5A3C);
  static const riceLeafLight = Color(0xFF5FBF8F);
  static const riceLeafEdge = Color(0xFFD2F5E1);
  static const riceStemBase = Color(0xFF2F7F4F);
  static const riceStemMid = Color(0xFF8FA94A);
  static const riceHead = Color(0xFFC9A44A);
  static const grainHusk = Color(0xFFB9822A);
  static const grainShine = Color(0xFFFFE8AA);

  // Palm: the back frond in shade, the front one in light.
  static const palmRachisShade = Color(0xFF0E5A3D);
  static const palmRachisLight = Color(0xFF2A8A5C);
  static const palmLeafShadeA = Color(0xFF0D5F40);
  static const palmLeafShadeB = Color(0xFF0A4A33);
  static const palmLeafLight = Color(0xFF2FA874);
  static const palmEdgeShade = Color(0xFFAAE6C8);
  static const palmEdgeLight = Color(0xFFD7FAE8);
}
