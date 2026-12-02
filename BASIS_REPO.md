# Camalig Mobile — basis repo

Copied on 2026-12-02 from **Pilar City Mobile** (`Pilar-Mobile-App`, `main` at `4e824fa`),
working tree only. Pilar was itself copied from Esperanza Mobile (`Upupapp/Esperanza-Mobile`,
`main` at `415520d`) on 2026-12-01; that history is summarised at the end.

## What was carried over, and what was not

- **Copied:** every tracked file at that commit, with the app directory renamed
  `Pilar-Mobile-App/` → `Camalig-Mobile-App/`.
- **Not copied:** the git history. (Pilar's own copy had already left out Esperanza's history,
  which holds real residents' data, and Esperanza's `Reference_forms/`.)

## The Camalig pass (owner, 2026-12-02)

- **Name:** Pilar → Camalig throughout code, tests and docs. Camalig is a **municipality**, not a
  city: "City of Pilar" → "Municipality of Camalig" (Filipino: "Bayan ng Camalig");
  "Pilar, Sorsogon" → "Camalig, Albay"; every "City" office became its municipal one (Office of
  the Municipal Mayor, Municipal Civil Registrar, MSWDO, MDRRMO, MPDO, Municipal Treasurer...);
  "the City" → "the Municipality". Home-screen name **Camalig**; full product name
  **Camalig Mobile**. Package `camalig_mobile`; Android `ph.gov.camalig.camalig_mobile`;
  iOS `ph.gov.camalig.camaligMobile`. Area code (056) → **(052)**.
- **Logo:** the Municipality of Camalig official seal with its outer white removed
  (`assets/images/Logo/camalig-seal.png`, `assets/images/camalig-seal.png`,
  `tool/placeholder_posters/camalig-seal-source.png`), the launcher-icon sources in
  `tool/icon/` and regenerated Android/iOS/web icons (`dart run flutter_launcher_icons`), and a
  redrawn notification silhouette (`android/.../drawable/ic_stat_camalig.xml`: ring, dots, inner
  circle, the four-paned shield with Mayon).
- **Colours:** `lib/theme/app_colors.dart`, anchored on the owner's palette and leaning on the
  dark green: Deep Forest `#0C3B2E` (`navy900`: headers, navigation, text), Sage `#6D9773`
  (`brand400`; `brand500` `#4A7551` is the AA-safe button fill), Copper `#B46617` (`gold600`;
  `gold700` `#8A4C10` for copper text) and Mayon Gold `#FFBA00` (`gold500`). The token names are
  unchanged, so "navy" now means Deep Forest and "brand" Sage. Tulong's module colour is Copper.
  Status colours stay the web platform's.
- **Barangays:** Camalig's 50 (PSA PSGC, via PhilAtlas, 2026-12-02), Barangays 1–7 as the
  Poblacion, in `MockCatalog.barangays` and `DemoIdentity.barangays`. Pilar barangay names in
  demo data and tests were mapped to Camalig ones (Dao → Tumpa, the demo resident's barangay;
  Bayasong → Bariw; Abucay → Anoling; Calongay → Quirangay; ...).
- **Map home point:** Camalig Municipal Hall, about 13.1820 N, 123.6560 E (a GPS waypoint in
  front of the hall; PhilAtlas and Mapcarta agree within ~100 m). Demo evacuation centres and
  incident pins were moved with it, mirrored to lie south of the town, away from Mayon's
  danger zones.
- **Demo content re-themed for an inland town:** the coastal stories (fishing, the port,
  mangroves, shorelines, gale warnings, the maritime police) became Camalig ones: farming
  (rice, abaca, pili), pinangat making, Sumlang Lake, creek clean-ups, upland tree planting,
  ashfall and lahar advisories. The demo resident is a farmer.
- **Directory and hotlines:** Pilar's real numbers were removed. The real Camalig numbers come
  from the LGU's published "LGU-Camalig Hotlines" (owner, 2026-12-02): Mayor, Vice Mayor, Civil
  Registrar, MSWDO, MHO, Agriculture, Assessor, OSCA, PDAO, MPDO, MENRO, Tourism and Cultural
  Heritage, PIO, HRMO, GSO, the Library, and BFP, PNP and BJMP Camalig. Emergency hotlines:
  911, BFP Camalig, PNP Camalig, the Municipal Health Office and the Red Cross's 143. Offices not
  on that list (MDRRMO, Treasurer, BPLO, PESO, DILG, PAO, the post office, MARO, COMELEC, the
  water district, the trial court) show non-dialable stand-ins `(052) 000-01xx` / `000-02xx`.
  No official is named.

## Pictures

- **Onboarding page 1** is the owner's photo of Mayon over the town of Camalig, enhanced
  (`tool/photo_enhance/enhance.py`: artefact clean-up, Lanczos upscale, sharpening,
  auto-contrast). The same photo, cropped, stands in for the Municipal Hall on sign-in and on
  Home's directory card (`municipal_hall.jpg`, `camalig_town_hall.jpg`; `rectangle_cityhall.jpg`
  stays unused). The owner's Municipal Hall photo was **not** used: it carries a copyright
  watermark and an "all rights reserved, may not be copied without permission" notice. Use a
  hall photo the LGU owns or is licensed to use.
- **Onboarding pages 2–3, the demo photos and the demo resident's portrait** are AI-generated
  for Camalig (Figma AI, 2026-12-02; synthetic people). See `assets/images/demo/README.md`.
- **Posters** (`Home_Banner.png`, the five tab promos, the five event posters) are placeholders
  regenerated from the Camalig seal and palette (`tool/placeholder_posters/`). The five event
  posters were retired: the seed events use the AI event photos.
- **The other three demo residents' profile photos** (the verified, pending and duplicate
  sign-in accounts) are AI-generated portraits of synthetic people too (owner, 2026-12-02),
  replacing the initials avatars. The Digital ID wallet cards still show no face.
- **The opening film** is Camalig's own since 2026-12-02 (owner): five seconds on the heritage
  town at dusk (the stone belfry, the church of St. John the Baptist and the bahay na bato under
  Mayon), a push through a lit capiz window, then the seal; the seal and the name fly into the
  welcome pages' header. All drawn in code (`lib/screens/splash/opening_film.dart`); the design
  prototype is `design/welcome-animation/index.html`. The earlier lake-and-wave film, its shaders
  and its map art are retired. The name reads "MUNICIPALITY OF CAMALIG" (owner, 2026-12-02; it was "BAYAN NG CAMALIG"), the tagline "THE HERITAGE TOWN OF ALBAY" (Camalig's own,
  owner 2026-12-02; it is also the posters' footer). Its other taglines, "Home of the Famous
  Pinangat Delicacy" and "Camalig: Home of Adventures", are not used yet.

## Deliberately left pointing at Esperanza

These are real upstream services and repositories, not branding:

- The API default (`lib/services/api_client.dart`). The app runs on the in-app demo backend
  unless built with `--dart-define=API_BASE_URL=...`.
- References to `esperanza-backend`, `esperanza-website` and `Esperanza-Web-Platform-frontend`.

## Still to confirm before a release

- Numbers for the offices the LGU's hotline list leaves out (MDRRMO above all, for the
  emergency list), the trunkline, and the Data Protection Officer's contact (the bundled privacy policy is the old app's text renamed: Camalig must publish its
  own).
- `verifyBase` (`lib/demo/demo_identity.dart`) is a placeholder `.gov.ph` host.

## Inherited from Pilar (2026-12-01 to 2026-12-02)

The opening film, the status pop-ups, the lived-in demo (about eleven months of history), the
demo account ("Try the demo account" on Sign In) and the no-backend demo build all came across
unchanged in behaviour; see `Camalig-Mobile-App/lib/demo/README.md`.
