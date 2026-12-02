import 'package:flutter/material.dart';

/// One first-run scene: a photograph, two lines of headline, and a promise the
/// app can keep.
///
/// Structured after the Servana client's `WelcomeSceneSpec` — copy, assets and
/// screen-reader descriptions live here rather than inside animation widgets,
/// so the words can be reviewed without reading a layout.
///
/// **What is deliberately absent.** The retired composite artwork advertised
/// "Business Permit — Approved" on screen two. Business permits are a real
/// Dokyu service; an onboarding screen implying one has been *approved* is not,
/// because nothing in this app approves anything — there is no backend. Every
/// line below is one the frontend can keep.
@immutable
class OnboardingSceneSpec {
  const OnboardingSceneSpec({
    required this.id,
    required this.headline,
    required this.subtext,
    required this.backgroundAsset,
    required this.semanticDescription,
    required this.features,
  });

  /// Stable id, used for widget keys.
  final String id;

  /// Two short lines. The break is authored, not left to the layout — these
  /// are the words a citizen reads first and they should break where they were
  /// meant to. The second line is set in gold.
  final String headline;

  /// One sentence of detail. Must not describe anything the app cannot do.
  final String subtext;

  final String backgroundAsset;

  /// What the photograph shows, for a screen reader.
  final String semanticDescription;

  /// The three capabilities under the copy: icon tiles on page one, row
  /// cards on pages two and three.
  final List<OnboardingFeature> features;

  /// The first headline line (white).
  String get headlineLead => headline.split('\n').first;

  /// The second headline line (gold).
  String get headlineAccent => headline.split('\n').last;
}

@immutable
class OnboardingFeature {
  const OnboardingFeature({required this.icon, required this.label, this.motion = FeatureMotion.bob});

  final IconData icon;
  final String label;

  /// How the icon moves while the page is open (the design's own choice
  /// per icon).
  final FeatureMotion motion;
}

/// The design's small ambient motions for a feature icon.
enum FeatureMotion { bob, swing, wobble, pulse }

/// The three scenes, as the owner's design sets them ("Camalig Onboarding
/// Prototype", 2026-10-12).
///
/// **Copy language.** English throughout on pages two and three (owner,
/// 2026-12-02), headline and supporting line alike: "Request it here. / Skip
/// the line." and "Always informed. / Always ready." replace the Filipino
/// "Mag-request. / Hindi na pumila." and "Laging alam. / Laging handa.".
/// Page one followed the same day: "All of Camalig, / one tap away."
/// replaces "Ang Camalig, / nasa iyong kamay." (owner: in English, and not
/// "in your hands").
///
/// Page two used to carry a line of its own, "Dokyu and Tulong are available
/// to verified residents."; the design has none, and Dokyu and Tulong still
/// say so themselves to anyone not yet verified.
final onboardingScenes = <OnboardingSceneSpec>[
  OnboardingSceneSpec(
    id: 'scene_bayan',
    headline: 'All of Camalig,\none tap away.',
    subtext:
        'Municipal services, local news, and your resident account — all in one app.',
    backgroundAsset: 'assets/images/welcome/page_1_bg.jpg',
    semanticDescription: 'Page 1 of 3: Mayon Volcano over the town of Camalig',
    features: [
      OnboardingFeature(icon: Icons.person_outline_rounded, label: 'Resident Profile'),
      OnboardingFeature(icon: Icons.badge_outlined, label: 'Digital ID'),
      OnboardingFeature(icon: Icons.account_balance_outlined, label: 'LGU Services'),
    ],
  ),
  OnboardingSceneSpec(
    id: 'scene_serbisyo',
    headline: 'Request it here.\nSkip the line.',
    subtext:
        'Send Dokyu and Tulong requests, upload your requirements, and follow every update from your phone.',
    // AI-generated for Camalig (Figma AI, 2026-12-02; no real person), in place
    // of the photo carried over from Esperanza. So is page three's.
    backgroundAsset: 'assets/images/welcome/page_2_bg.jpg',
    semanticDescription:
        'Page 2 of 3: a resident sending a request from her phone at home, with rice fields and Mayon Volcano '
        'through the window',
    features: [
      OnboardingFeature(icon: Icons.description_rounded, label: 'Submit Requirements'),
      OnboardingFeature(icon: Icons.trending_up_rounded, label: 'Track Status'),
      OnboardingFeature(icon: Icons.notifications_rounded, label: 'View Updates', motion: FeatureMotion.swing),
    ],
  ),
  OnboardingSceneSpec(
    id: 'scene_handa',
    headline: 'Always informed.\nAlways ready.',
    subtext:
        'Official news and events, emergency hotlines, evacuation centers, and incident reporting — ready when you need them.',
    backgroundAsset: 'assets/images/welcome/page_3_bg.jpg',
    semanticDescription:
        'Page 3 of 3: rescue responders guiding a family to an evacuation centre in the rain, Mayon behind',
    features: [
      OnboardingFeature(icon: Icons.campaign_rounded, label: 'Official Balita', motion: FeatureMotion.wobble),
      OnboardingFeature(icon: Icons.calendar_month_rounded, label: 'Upcoming Events'),
      OnboardingFeature(icon: Icons.health_and_safety_rounded, label: 'Emergency Help', motion: FeatureMotion.pulse),
    ],
  ),
];

/// Shown beside the seal on every scene, on two lines in the design.
const onboardingBrandName = 'Municipality of Camalig';

/// `rectangle_cityhall.jpg` is deliberately unused here. It used to be a
/// different LGU's hall (inherited from the app this one was copied from);
/// since 2026-12-01 it is the Camalig Municipal Hall photo, the same as the
/// sign-in screen's. The welcome pages keep their own plates.
const onboardingExcludedAsset = 'assets/images/rectangle_cityhall.jpg';
