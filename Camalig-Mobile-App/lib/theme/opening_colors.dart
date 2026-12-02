import 'package:flutter/material.dart';

import 'app_colors.dart';

/// The opening film's illustration colours (lib/screens/splash/opening_film.dart):
/// Camalig's heritage houses at dusk, a capiz window, and the seal (owner,
/// 2026-12-02: "make it more realistic and match the color of the app").
///
/// The film is painted in the Camalig palette ([AppColors]: Deep Forest, Sage,
/// Copper, Mayon Gold); these are only the extra shades its sky, stone, wood,
/// clay, capiz and lamplight need, each one a step of those families. They
/// belong to the artwork, not to the interface: never use them for UI.
class OpeningColors {
  OpeningColors._();

  // The palette's own colours, as the film names them.
  static const forest = AppColors.navy900;
  static const forestDeep = AppColors.navy950;
  static const forestLight = AppColors.navy700;
  static const sage = AppColors.brand400;
  static const mint = AppColors.brand50;
  static const copper = AppColors.gold600;
  static const gold = AppColors.gold500;
  static const goldLight = AppColors.gold300;
  static const goldWarm = AppColors.gold400;
  static const goldPale = AppColors.gold100;

  /// The gold flare's hot centre, and a capiz pane's brightest point.
  static const flareCore = Color(0xFFFFF3D6);

  /// Shadows: under the seal, and behind the name and tagline.
  static const shade = Color(0xFF02100B);
  static const textShade = Color(0xFF03140F);

  // The sky, top to horizon, at golden hour and at dusk.
  static const skyDay = [Color(0xFF0F4436), Color(0xFF3F7A63), Color(0xFFE0A24A), Color(0xFFFFD17A), AppColors.gold100];
  static const skyDusk = [Color(0xFF03120D), AppColors.navy900, Color(0xFF5A5A3A), AppColors.gold600, Color(0xFFD98A2E)];

  // Mayon behind the town, in the dusk haze.
  static const mayonShade = Color(0xFF163029);
  static const mayonLit = Color(0xFF5E5548);
  static const mayonAsh = Color(0xFF77736A);
  static const mayonGreen = Color(0xFF123D30);
  static const mayonHaze = Color(0xFF5F6A58);
  static const steamDay = AppColors.gold100;
  static const steamDusk = Color(0xFFCFC6B4);
  static const steamShade = Color(0xFF5D6A62);

  // The tree line and coconut palms behind the town.
  static const treesDay = Color(0xFF1F4A3A);
  static const treesDusk = Color(0xFF05201A);
  static const palmDay = Color(0xFF163F31);
  static const palmDusk = Color(0xFF03150F);

  // Stone: the belfry's three tiers, the facade and pediment, the houses' ground floors.
  static const stoneBelfry = Color(0xFF8F7D63);
  static const stoneBelfryMid = Color(0xFF988569);
  static const stoneBelfryTop = Color(0xFF9C896D);
  static const stoneDome = Color(0xFF8A785F);
  static const stoneFacade = Color(0xFF9A876B);
  static const stonePediment = Color(0xFFA08D70);
  static const stoneHouse = Color(0xFF857259);
  static const stoneHero = Color(0xFF998569);
  static const stoneCornice = Color(0xFFA8957A);
  static const stoneTrim = Color(0xFFAD9A7D);
  static const stoneArch = Color(0xFFB4A183);
  static const stoneLight = Color(0xFFFFF0D2);
  static const stoneStreak = Color(0xFF141812);
  static const opening = Color(0xFF120F0B);
  static const iron = Color(0xFF2B2418);
  static const bell = Color(0xFF3A2A12);

  // Wood, plaster and clay.
  static const wood = Color(0xFF6B3A1A);
  static const woodDeep = Color(0xFF5B3216);
  static const woodGrain = Color(0xFF1E0E04);
  static const beam = Color(0xFF3A2210);
  static const plaster = Color(0xFFD5C6A6);
  static const casing = Color(0xFF24140A);
  static const casingDeep = Color(0xFF1A0F06);
  static const baluster = Color(0xFFA8763E);
  static const clayLight = Color(0xFFC4722E);
  static const clayDeep = Color(0xFF7A3814);
  static const clayLine = Color(0xFF3C1806);

  // The capiz panes: unlit at golden hour, unlit at dusk, lit.
  static const capizDay = Color(0xFFCBBF9C);
  static const capizDusk = Color(0xFF3E4A3C);
  static const capizEdge = Color(0xFFD9902A);

  // The street.
  static const curb = Color(0xFF8A7B66);
  static const gutter = Color(0xFF4D453A);
  static const roadDay = Color(0xFF4A4A3A);
  static const roadDusk = Color(0xFF122A22);
  static const roadFarDay = Color(0xFF24302A);
  static const roadFarDusk = Color(0xFF05150F);
  static const laneMark = Color(0xFFFFF0C6);
  static const lampIron = Color(0xFF08150F);
  static const lampGlassOff = Color(0xFF6A6A55);
}
