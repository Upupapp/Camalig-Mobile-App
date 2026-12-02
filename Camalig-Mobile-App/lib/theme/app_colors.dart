import 'package:flutter/material.dart';

/// Camalig's palette (owner, 2026-12-02), leaning on Deep Forest. The four
/// brand colours are the anchors; every other step of each scale is derived
/// from its anchor's hue and checked for WCAG AA contrast
/// (test/design_standard_test.dart):
///
/// | Name          | Hex       | Token        | Role                                     |
/// |---------------|-----------|--------------|------------------------------------------|
/// | Deep Forest   | `#0C3B2E` | [navy900]    | Primary brand, navigation, headers, text |
/// | Sage          | `#6D9773` | [brand400]   | Active states, highlights, soft fills    |
/// | Copper        | `#B46617` | [gold600]    | Warm accent, illustration shading        |
/// | Mayon Gold    | `#FFBA00` | [gold500]    | Accent, important highlights, CTA chips  |
///
/// White text on Sage itself is 3.32:1, below AA's 4.5:1, so filled buttons
/// use [brand500] (`#4A7551`, 5.31:1), the same green deeper. Copper on white
/// is 4.33:1, so text in the copper family uses [gold700] (`#8A4C10`, 6.73:1).
///
/// The token names (navy/brand/gold/emerald/rose) are kept from the app this
/// one was copied from, so every call site picks up the Camalig palette
/// without changing: "navy" is Deep Forest, "brand" is Sage. Do not invent
/// colours outside this file.
class AppColors {
  AppColors._();

  // "Navy" — sidebar / hero / dark surfaces. Anchor: Deep Forest (navy900).
  static const navy950 = Color(0xFF072820);
  static const navy900 = Color(0xFF0C3B2E);
  static const navy800 = Color(0xFF114737);
  static const navy700 = Color(0xFF175541);
  static const navy600 = Color(0xFF1F644D);

  // "Brand" — primary accent (sage green). Anchor: Sage (brand400); brand50
  // is the pale mint ground for information cards; brand500 is the AA-safe
  // fill for white text.
  static const brand50 = Color(0xFFEEF5EF);
  static const brand100 = Color(0xFFDCEBDE);
  static const brand200 = Color(0xFFBFD8C3);
  static const brand300 = Color(0xFF97BC9D);
  static const brand400 = Color(0xFF6D9773);
  static const brand500 = Color(0xFF4A7551);
  static const brand600 = Color(0xFF3B6142);
  static const brand700 = Color(0xFF2F5035);
  static const brand800 = Color(0xFF24402A);
  static const brand900 = Color(0xFF1A3020);

  // Gold — Mayon Gold (gold500) warming into Copper (gold600), used
  // sparingly for accents. Text in this family is gold700.
  static const gold50 = Color(0xFFFFF8E5);
  static const gold100 = Color(0xFFFFF0C6);
  static const gold200 = Color(0xFFFFE397);
  static const gold300 = Color(0xFFFFD45C);
  static const gold400 = Color(0xFFFFC52E);
  static const gold500 = Color(0xFFFFBA00);
  static const gold600 = Color(0xFFB46617);
  static const gold700 = Color(0xFF8A4C10);

  /// Soft White — the main app background.
  static const softWhite = Color(0xFFF7FAF7);

  // Slate — neutrals (Tailwind's default slate scale, as used throughout
  // the Web Admin for text/background/border on top of the custom tokens).
  static const slate50 = Color(0xFFF8FAFC);
  static const slate100 = Color(0xFFF1F5F9);
  static const slate200 = Color(0xFFE2E8F0);
  static const slate300 = Color(0xFFCBD5E1);
  static const slate400 = Color(0xFF94A3B8);
  static const slate500 = Color(0xFF64748B);
  static const slate600 = Color(0xFF475569);
  static const slate700 = Color(0xFF334155);
  static const slate800 = Color(0xFF1E293B);

  // Status system colors (Tailwind defaults) — must match badge.blade.php's
  // universal status system exactly. Each pair is [tint-bg, solid-dot/text].
  static const blue500 = Color(0xFF3B82F6);
  static const blue700 = Color(0xFF1D4ED8);
  static const blue50 = Color(0xFFEFF6FF);
  static const amber500 = Color(0xFFF59E0B);
  static const amber700 = Color(0xFFB45309);
  static const amber50 = Color(0xFFFFFBEB);
  static const indigo500 = Color(0xFF6366F1);
  static const indigo700 = Color(0xFF4338CA);
  static const indigo50 = Color(0xFFEEF2FF);
  static const purple500 = Color(0xFFA855F7);
  static const purple700 = Color(0xFF7E22CE);
  static const purple50 = Color(0xFFFAF5FF);
  // Tailwind sky-*, which is what the Web Admin's `bg-sky-50 text-sky-700
  // bg-sky-500` classes on the `Resubmitted` badge resolve to. Not a new
  // colour invented here: every status hex in this file is the Tailwind
  // default the shared badge component already uses (orange-500 #F97316,
  // emerald-50 #ECFDF5, purple-50 #FAF5FF ... all verified matching).
  static const sky500 = Color(0xFF0EA5E9);
  static const sky700 = Color(0xFF0369A1);
  static const sky50 = Color(0xFFF0F9FF);
  static const orange500 = Color(0xFFF97316);
  static const orange700 = Color(0xFFC2410C);
  static const orange50 = Color(0xFFFFF7ED);
  // Success green — Ricefield Green (emerald500) and its tint and text shade.
  static const emerald500 = Color(0xFF16865B);
  static const emerald700 = Color(0xFF0F6745);
  static const emerald50 = Color(0xFFECF9F4);
  // Danger red — Alert Red (rose600) and its tint, lighter and text shades.
  static const rose500 = Color(0xFFE05252);
  static const rose600 = Color(0xFFD93636);
  static const rose700 = Color(0xFFA82424);
  static const rose50 = Color(0xFFFDF1F1);
  static const teal500 = Color(0xFF14B8A6);
  static const teal700 = Color(0xFF0F766E);
  static const teal50 = Color(0xFFF0FDFA);
  static const cyan500 = Color(0xFF06B6D4);
  static const cyan700 = Color(0xFF0E7490);
  static const cyan50 = Color(0xFFECFEFF);
  static const green500 = Color(0xFF22C55E);
  static const green700 = Color(0xFF15803D);
  static const green50 = Color(0xFFF0FDF4);

  // Semantic aliases used across the mobile app.
  static const success = emerald500;
  static const warning = amber500;
  static const danger = rose600;
  static const info = brand500;

  /// Tulong's module colour (owner, 2026-12-02 for Camalig): the palette's
  /// Copper, so Tulong reads apart from Dokyu's greens. tulong is the AA-safe
  /// copper for text and fills under white text; tulongBright is Copper itself.
  /// Aliases of existing tokens, not new colours.
  static const tulong = gold700;
  static const tulongBright = gold600;
  static const tulongSoft = gold50;

  /// Fully transparent: a surface that lets the backdrop behind it show
  /// (the tab screens over RootShell's glass backdrop).
  static const clear = Color(0x00000000);

  /// Balita photos and videos (2026-10-18): the full-screen viewer's ground,
  /// the scrims over a video's tile and controls, and what is drawn on them.
  static const mediaBackdrop = Color(0xFF000000);
  static const mediaScrim = Color(0x8C000000);
  static const mediaScrimStrong = Color(0xAA000000);
  static const onMedia = Color(0xFFFFFFFF);
  static const onMediaMuted = Color(0x66FFFFFF);
  static const onMediaFaint = Color(0x33FFFFFF);

  static const background = softWhite;
  static const surface = Colors.white;
  static const border = slate100;
  static const textPrimary = navy900;
  static const textBody = slate800;

  /// Secondary text: captions, helper lines, timestamps, metadata.
  ///
  /// Was `slate400`, which is **2.56:1** on white — below WCAG AA's 4.5:1
  /// for text — and was used for ~100 lines of real content. `slate500` is
  /// 4.76:1 on white and 4.55:1 on [background]; the smallest step darker
  /// that passes on both surfaces. See docs/DESIGN_GUIDELINES.md §2.
  static const textMuted = slate500;

  /// Placeholders, disabled labels and purely decorative glyphs only —
  /// never information a citizen has to read (2.56:1 on white).
  static const textDisabled = slate400;
}
