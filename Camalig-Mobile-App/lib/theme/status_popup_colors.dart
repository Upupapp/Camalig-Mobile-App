import 'package:flutter/painting.dart';

import 'app_colors.dart';

/// The clay status pop-ups' colours (lib/widgets/status_popup/): the
/// Milagros app's design, drawn for Camalig Mobile (owner, 2026-12-01).
///
/// Three rules keep them one system with the rest of the app:
///
/// 1. **The chrome is the app's own.** The scrim is navy950, as the app's
///    pop-ups dim (OccasionGreetingPopup); the main button is the app's gold
///    action (GoldActionButton, AppButton.primary: gold300 → gold500, navy
///    type, a navy950 drop shadow).
/// 2. **One family of materials and light in every scene.** Paper and
///    tickets are Mayon Gold's palest steps, folders Mayon Gold, the
///    clay tools (magnifier, stamp, printer, punch, clipboard) Sage and
///    Deep Forest, every "received / fine" tick Ricefield Green. Clay
///    highlights are white and shades are each material's own deep step.
/// 3. **Each status keeps its badge's colour** (app_status.dart,
///    tulong_status.dart): Under Verification indigo, Approved emerald, Mark
///    to Release / Ready for Release teal, Released cyan, Completed green,
///    Under Review orange, Rejected rose. The scene's accent (the check in
///    the lens, the imprint, the printer's check, the band, the flag, the
///    note) is that family, so the pop-up and the request page read alike.
///
/// Every colour is an [AppColors] token where one matches. The few new
/// shades (marked "derived") are the same hue as their anchor, lighter or
/// deeper, for a clay highlight or for type that must hold 4.5:1;
/// `test/status_popup_test.dart` checks every pair a resident reads.
class StatusPopupColors {
  StatusPopupColors._();

  // ---- Chrome: the app's own surfaces ----------------------------------------

  /// navy950 at .66: the app's pop-up dim (OccasionGreetingPopup dims at
  /// .55), a little deeper so the subtitle keeps 4.5:1 over a white page.
  static const scrim = Color(0xA8072820);

  /// navy950 at .68: the exceptions' scrim is a touch darker.
  static const scrimException = Color(0xAD072820);
  static const white = AppColors.surface;

  /// The line under the title: Mint on the scrim.
  static const subtitle = AppColors.brand50;
  static const closeFill = Color(0x29FFFFFF);
  static const closeLight = Color(0x40FFFFFF);
  static const closeDark = Color(0x33000000);

  /// The main button: the app's gold action, navy type.
  static const buttonTop = AppColors.gold300;
  static const buttonMid = AppColors.gold400;
  static const buttonBottom = AppColors.gold500;
  static const buttonInk = AppColors.navy900;

  /// gold700 at .35: the gold clay's inner shade.
  static const goldShade = Color(0x598A4C10);

  /// navy950 at .35: GoldActionButton's drop shadow.
  static const buttonShadow = Color(0x59072820);

  /// navy950 at .4: the deep inner shade of navy and blue clay.
  static const navyShade = Color(0x66072820);

  static const groundShadow = Color(0x66000000);
  static const dropShadow = Color(0x80000000);
  static const dropShadowSoft = Color(0x73000000);

  /// navy950 at .6 / .55 / .35 / .4: the shadows a scene casts on the scrim.
  static const sceneShadow = Color(0x99072820);
  static const sceneShadowLight = Color(0x8C072820);
  static const ticketShadow = Color(0x59072820);
  static const ticketShadowDeep = Color(0x66072820);

  // Highlights and shades (white and black at the design's alphas).
  static const light25 = Color(0x40FFFFFF);
  static const light35 = Color(0x59FFFFFF);
  static const light40 = Color(0x66FFFFFF);
  static const light45 = Color(0x73FFFFFF);
  static const light50 = Color(0x80FFFFFF);
  static const light55 = Color(0x8CFFFFFF);
  static const light60 = Color(0x99FFFFFF);
  static const light70 = Color(0xB3FFFFFF);
  static const light80 = Color(0xCCFFFFFF);
  static const light90 = Color(0xE6FFFFFF);
  static const light95 = Color(0xF2FFFFFF);
  static const dark08 = Color(0x14000000);
  static const dark15 = Color(0x26000000);
  static const dark18 = Color(0x2E000000);
  static const dark25 = Color(0x40000000);
  static const dark35 = Color(0x59000000);
  static const dark40 = Color(0x66000000);
  static const dark60 = Color(0x99000000);

  // ---- Materials shared by every scene -------------------------------------

  /// Sage clay: the magnifier, printer, punch and clipboard.
  static const blueLight = AppColors.brand300;
  static const blue = AppColors.brand400;
  static const blueDeep = AppColors.brand500;
  static const blueSoft = AppColors.brand100;

  /// brand900 at .4 and .38: the blue clay's inner shade.
  static const blueShade = Color(0x660C2B5A);
  static const blueShadeSoft = Color(0x610C2B5A);

  /// The magnifier's lens: Mint at .55, shaded with brand600.
  static const lens = Color(0x8CEEF5EF);
  static const lensShade = Color(0x591C5C9C);

  /// Deep Forest clay: the magnifier's handle, the stamp, the clip, the
  /// flag's pole.
  static const navyClayLight = AppColors.navy600;
  static const navyClay = AppColors.navy800;
  static const navyDeep = AppColors.navy900;
  static const navySlot = AppColors.navy950;
  static const vent = AppColors.brand600;

  /// Paper and tickets: Mayon Gold's palest steps.
  static const paperTop = AppColors.gold50;
  static const paperBottom = AppColors.gold100;
  static const paperWhite = AppColors.surface;
  static const paperCream = AppColors.gold50;

  /// gold600 at .28: the paper's inner shade.
  static const paperShade = Color(0x47AB7221);
  static const paperInk = AppColors.navy900;
  static const paperLine = AppColors.gold200;

  /// The folder: Mayon Gold clay.
  static const folderLight = AppColors.gold300;
  static const folderTab = AppColors.gold500;
  static const folderBack = AppColors.gold500;
  static const folderFrontLight = AppColors.gold200;
  static const folderFront = AppColors.gold400;

  /// gold700 at .3 and .28.
  static const folderShade = Color(0x4D8A4C10);
  static const folderFrontShade = Color(0x478A4C10);

  /// The reference on the folder's pill.
  static const folderInk = AppColors.navy900;

  /// The lines on the papers.
  static const lineBlue = AppColors.brand200;
  static const lineBlueSoft = AppColors.brand50;
  static const lineGold = AppColors.gold200;
  static const lineGoldSoft = AppColors.gold100;

  /// Sparkles.
  static const goldLight = AppColors.gold100;
  static const gold = AppColors.gold500;
  static const goldDeep = AppColors.gold600;

  /// A "received / fine" tick: Ricefield Green, as the app's accepted
  /// documents (emerald700 icons) and Verified badges.
  static const successLight = AppColors.emerald500;
  static const success = AppColors.emerald700;
  static const successSpark = AppColors.emerald50;

  /// The printer's lights.
  static const ledLight = AppColors.gold100;
  static const led = AppColors.gold500;

  /// The claim ticket's lettering.
  static const ticketBottom = AppColors.gold100;
  static const ticketLabel = AppColors.gold700;
  static const ticketCode = AppColors.navy900;
  static const ticketDash = AppColors.gold400;
  static const ticketRule = AppColors.gold200;

  /// The printer's screen.
  static const screenTop = AppColors.gold50;
  static const screenBottom = AppColors.gold100;
  static const screenShade = Color(0x47AB7221);

  /// The punched hole and its chad.
  static const hole = AppColors.navy950;
  static const chad = AppColors.gold100;

  /// The punch's pin.
  static const pinDark = AppColors.slate400;
  static const pinLight = AppColors.slate200;

  // ---- 1 · Being checked: Under Verification's indigo ------------------------

  /// The check that pops into the lens.
  static const verifyLight = AppColors.indigo500;
  static const verify = AppColors.indigo700;
  static const verifySpark = AppColors.indigo50;

  // ---- 2 · Approved: Approved's emerald on a navy stamp ----------------------

  /// The stamp: a Sage knob, a navy neck and body, a navy950 rubber.
  static const knobLight = AppColors.brand300;
  static const knob = AppColors.brand500;
  static const neckDark = AppColors.navy700;
  static const neckLight = AppColors.brand600;
  static const neckEdge = AppColors.navy800;
  static const stampLight = AppColors.navy600;
  static const stamp = AppColors.navy900;
  static const rubber = AppColors.navy950;

  /// The imprint, APPROVED and BAYAN NG CAMALIG: the Approved badge's ink
  /// (emerald700), 6:1 on the cream paper.
  static const ink = AppColors.emerald700;
  static const inkDot = AppColors.emerald500;

  /// The rings the slam sends out: the Approved badge's emerald and gold.
  static const ringAccent = AppColors.emerald500;
  static const ringGold = AppColors.gold400;

  /// The dust puffs: white into a pale slate.
  static const puff = AppColors.slate200;

  /// The stamp's shadow on the paper before it lands.
  static const stampShadow = Color(0x8C072820);
  static const stampShadowClear = Color(0x00072820);

  // ---- 3 · Ready to claim: Mark to Release / Ready for Release teal ----------

  /// The check on the printer's screen and the ticket's box badge.
  static const releaseLight = AppColors.teal500;
  static const release = AppColors.teal700;
  static const releaseSpark = AppColors.teal50;

  /// teal700 at .35 / .45: the teal clay's shade and drop shadow.
  static const releaseShade = Color(0x590F766E);
  static const releaseShadow = Color(0x730F766E);

  // ---- 4 · Released (cyan) / Completed (green) -------------------------------

  /// The band across the punched ticket, white type (large, bold): the
  /// Released badge's cyan700, deepening to a derived cyan (same hue) ...
  static const releasedTop = AppColors.cyan700;
  static const releasedBottom = Color(0xFF155E75); // derived: cyan700, deeper
  static const releasedShade = Color(0x66083344); // derived: cyan, deepest, .4

  /// ... or, for a completed case, the Completed badge's green700.
  static const completedTop = AppColors.green700;
  static const completedBottom = Color(0xFF166534); // derived: green700, deeper
  static const completedShade = Color(0x66052E16); // derived: green, deepest, .4

  // ---- 5 · Flagged: Under Review's orange -----------------------------------

  /// The clay flag.
  static const flagLight = Color(0xFFFDBA74); // derived: orange500, lighter
  static const flag = AppColors.orange500;

  /// orange700 at .35: the flag's shade.
  static const flagShade = Color(0x59C2410C);

  /// The "!" badge and the flagged row's wash, with ink at 5.9:1 and more.
  static const flagBadgeTop = AppColors.orange50;
  static const flagBadge = Color(0xFFFED7AA); // derived: orange500, much lighter
  static const flagHighlight = Color(0xFFFFEDD5); // derived: orange50, deeper
  static const flagInk = Color(0xFF9A3412); // derived: orange700, deeper (type)

  /// The clipboard: Sage board, cream sheet, navy rows.
  static const boardLight = AppColors.brand300;
  static const board = AppColors.brand600;
  static const boardShade = Color(0x590C2B5A);
  static const sheetTop = AppColors.surface;
  static const sheetBottom = AppColors.gold50;
  static const sheetShade = Color(0x33AB7221);
  static const rowInk = AppColors.navy900;

  // ---- The reason card -------------------------------------------------------

  /// Cream, as the paper. The heading is the status badge's own ink:
  /// orange700 for a flag, rose700 for a rejection.
  static const reasonTop = AppColors.surface;
  static const reasonBottom = AppColors.gold50;
  static const reasonShade = Color(0x33AB7221);
  static const reasonHeadingFlag = AppColors.orange700;
  static const reasonHeadingRed = AppColors.rose700;
  static const reasonInk = AppColors.navy900;

  // ---- 6 · Rejected: Rejected's rose ------------------------------------------

  /// The sticky note: the Rejected badge's rose, lightened for a note.
  static const noteLight = Color(0xFFFAD4D4); // derived: rose500, much lighter
  static const note = Color(0xFFEC8A8A); // derived: rose500, lighter
  static const noteInk = Color(0xFF6B1515); // derived: rose700, deeper (type)

  /// rose700 at .3.
  static const noteShade = Color(0x4DA82424);

  /// The rose line on the sent-back paper.
  static const lineRed = Color(0xFFF6CFCF); // derived: rose50, deeper
}
