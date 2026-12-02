# Camalig Mobile — agent rules

## Read this first: the app is NOT at the repo root

That broken leftover Flutter scaffold at the root — a `pubspec.yaml` declaring eight
assets with no `lib/` and no `assets/` — **was removed on 2026-08-29 (FE 07)**, along
with the byte-identical duplicate README, `.metadata`, both `package-lock.json` files,
the three screenshots and the duplicate alignment spec. The root now holds only
`.gitignore`, `README.md`, `CLAUDE.md`, `SWEEP_2026-08-29.md` and the app directory.

The app was deliberately **not** promoted to the root: two lanes work this repository
and the move rewrites every path in every open branch. Revisit only by agreement.

**The app is `Camalig-Mobile-App/`.** Every `flutter` command runs from there:

```sh
cd Camalig-Mobile-App
flutter pub get && flutter analyze && flutter test
```

Gate timings differ enormously by machine — do not read a slow run as a hang:

| Lane | `flutter analyze` | `flutter test` |
|---|---|---|
| macOS (Apple M4) | ~8 min | ~33 min |
| Windows | ~73 s | ~61 s |

Both lanes run Flutter 3.47.0 / Dart 3.13.0; keep them pinned together.

## What this project is

A Flutter citizen app for the Municipality of Camalig. **It talks to the real backend
(`Upupapp/esperanza-backend`) since 2026-09-25** through one client,
`lib/services/api_client.dart` (`package:http`; base URL from
`--dart-define=API_BASE_URL`, defaulting to staging). Wired to the API: citizen auth
and profile, the Dokyu/Tulong catalogue, submission and tracking, Balita (announcements,
likes, comments; only the LGU posts, owner 2026-10-20), events (with registration, the check-in
code and the e-certificate since 2026-10-30: `lib/services/event_registration_service.dart`), directory, hotlines and evacuation
centres, Sakuna incident reports, notifications, profile edits (with verify-by-code contact
changes), resident profile submission and status, the Digital ID (with its signed QR), Report
a Problem (support tickets), notification preferences, change password and data-subject
requests (Settings), the published Privacy Policy, the Master File (the Papeles wallet), and the
family's own shelter stays and relief (Sakuna > My Shelter and Relief, 2026-10-27:
`lib/services/shelter_records_service.dart`; confirming an item sits beside the paper
signature, never replaces it; the household list stays off until the LGU's DPO agrees). Nothing citizen-facing
is simulated any more: since 2026-10-09 the registration ID and face check is real too - Didit's
capture screen (`didit_sdk`, `lib/services/identity_capture.dart`) when the server's
`identity_capture` is `hosted`, the app's own ID and selfie steps when it is `own`. The identity
status (Pending, In Progress, Verified, Failed, Requires Review, Revoked) is its own closed set,
apart from the residency `status`; never route it through AppStatus. Dokyu and Tulong need both a
Verified identity and an approved account - the app takes `access_level` from the server.
**iOS:** `didit_sdk` adds a native dependency and `NSMicrophoneUsageDescription`; the macOS lane
must build and check iOS before the next iOS release. The same holds for `geolocator`
(Sakuna's map, 2026-10-26: `NSLocationWhenInUseUsageDescription`); see
`Camalig-Mobile-App/docs/SAKUNA_MAPS.md`. And for `pdfx` (My Documents opens PDFs in the app,
2026-11-06: `lib/screens/shared/pdf_viewer_screen.dart`; PDFKit on iOS, no permission string).
`pdfrx` 2.x was refused: its build hook compiles C and downloads PDFium on every `flutter test`,
which fails on a lane with no C compiler. Map points are the backend's `lat`/`lng` pair
(`lib/models/geo_point.dart`), both or neither; never place a record at a guessed point.

**Check routes against the backend, not the spec.** Citizen-only routes live under
`/citizen/...` in esperanza-backend `routes/api.php` (Balita likes and comments
included; only the reads are public). The spec's prose has been wrong about this before.

Rules for API code: parse payloads with `lib/services/json_read.dart` (never a hard
`as int`/`as String` cast; skip a malformed row, don't fail the list), page through
collections with `api.getAllPages`, and build path segments with `ApiClient.segment`.
Tests never touch the network — `test/support/fake_api.dart` swaps the client.

**Live updates (2026-11-15).** While the app is open, `lib/services/live_updates.dart`
reads the server's public change counters (`<API origin>/live/changes.json`, no sign-in)
every second; RootShell starts and stops it with the app's lifecycle and reloads the
bell on `notifications`. A screen wraps itself in `LiveRefresh`
(`lib/widgets/live_refresh.dart`, or `AsyncStateView(liveTopics: ...)`) and reloads
quietly while it shows; a hidden tab catches up when it shows. A live reload only
reads, never writes: a write moves the counters and every open app reloads again.
Tests: `FakeApi.liveFile` serves the file (404 by default); a test that calls
`LiveUpdates.instance.start()` itself must `stop()` it before the test body ends.

`Camalig-Mobile-App/CAMALIG_MOBILE_WEB_ALIGNMENT.md` is the spec and the intent
authority (there is now exactly one copy; the root duplicate is gone). It also
names the Web-Admin APIs that do not exist yet. The web counterpart is a separate,
**read-only** Laravel project (`Esperanza-Web-Platform-frontend`) — never modify it
from here.

## Universal status system

`lib/theme/app_status.dart` is the mobile port of the web platform's
`resources/views/components/ui/badge.blade.php`. **Never invent a status label.**
The canonical list lives in the web repo's own `CLAUDE.md`:

> Draft, Submitted, Pending Review, Under Verification, Assigned, Processing,
> Under Review, Resubmitted, Approved, Rejected, Mark to Release, Released,
> Completed, Cancelled, Archived.

**Check the list against `origin/main`, not a local checkout.** A web clone even a
few dozen commits stale still contains `Waiting Requirements` and `Ready for
Release` — labels since replaced — and will make mobile look correct when it is not.

**That prose list is 15; `badge.blade.php` actually styles 17.** It omits `Verified`
and `Unverified`. Where the two disagree the component wins — prose describes, a
component renders. `test/status_parity_test.dart` holds mobile to the component.

Resolved in FE 04 (2026-08-29): `Resubmitted`, `Verified` and `Unverified` were added,
and `fromLabel` now asserts in debug rather than degrading silently to `Draft`. The
`Verified` gap was not cosmetic — the Web Admin stores `Approved` and *displays*
`Verified`, so an account arriving as `Verified` used to resolve to `draft` and be
locked **out** of Dokyu.

Still open, and **not this lane's to decide**: mobile carries `Waiting Requirements`,
which appears in zero files on the current web platform. It is inert —
`requests_service.dart` migrates it to `Under Review` on load — and is marked
`PENDING OWNER DECISION` in the parity test. Recommendation: retire it.

## Design tokens

`lib/theme/app_colors.dart` is an exact 1:1 port of the web platform's
`resources/css/app.css` `@theme` block — all 23 navy/brand/gold hexes verified
matching on 2026-08-29. **Never introduce a color outside that set.**

**The design standard is `Camalig-Mobile-App/docs/DESIGN_GUIDELINES.md`** (2026-09-28):
the type roles (`AppTypography.displayTitle` … `fine`), the spacing stops and roles
(`AppSpacing.screenGutter`, `itemGap`, …), `AppRadius`, `AppSizes` (44 pt touch targets),
component rules and the accessibility checklist. Pick tokens by role; `textMuted` is now
slate-500 (AA), and slate-400 is `textDisabled`, never for content.
`test/design_standard_test.dart` enforces contrast and the scales.

## Privacy — this repository is PUBLIC

**Never add a real person's data, document scan, or identifying image.** Use synthetic
identities. `test/no_real_identities_test.dart` enforces this: it fails if any retired
real name or record id reappears under `lib/`, `test/` or `assets/`. Its denylist is
**hashed**, because listing the names in a public repo would republish the very index
it exists to remove.

Resolved at HEAD (FE 02, 2026-08-29): the three demo identities were real residents'
records — names, birthdates, addresses, household and family ids — and the bundled
profile photos and ID scans were their real images. All are now synthetic and
generated (`tool/demo_identity_art/generate.py`). See
`Camalig-Mobile-App/docs/FE02_SYNTHETIC_IDENTITIES.md`.

**This repository starts clean (2026-12-01).** It was copied from Esperanza Mobile's
working tree with **no git history** and **without `Reference_forms/`** (real residents'
scanned documents), so neither of the Esperanza repo's two open privacy items came across.
Keep it that way: never import Esperanza's history or its reference forms. See
`BASIS_REPO.md`.

## Two machines, one repo

This repo is worked from **two lanes**, and neither owns it alone:

- **macOS** — iOS / App Store. Its operator rules are at `/Users/user/CLAUDE.md`.
- **Windows** — Android / Google Play. Its operator rules are at
  `C:\Users\paulg\.claude\projects\C--Users-paulg\memory\`.

Never write an instruction here that names only one of them. Anything
machine-specific needs both paths, or an env var with a candidate list.

## Building for a device

The spec's Section 9 claim that the app has *never* been built for a device is
**out of date as of 2026-08-29**: `flutter build apk --release` succeeds on the
Windows lane in ~4½ min and produces a 94.8 MB fat APK. Two things to know:

- Gradle warns that both **AGP 8.11.1** (wants ≥ 9.0.1) and **Kotlin 2.2.20**
  (wants ≥ 2.3.20) will soon be dropped by Flutter. Not yet fatal.
- ~95 MB is almost entirely `assets/images/` (39 MB of ~2 MB PNGs). Ship an **AAB**,
  not this APK. (The demo ID images that used to carry real residents' details, and
  therefore shipped inside every binary, were replaced with generated synthetic ones
  in FE 02.)

**iOS now builds** (macOS lane, 2026-09-03): `flutter build ios --simulator --debug` in 36.5s,
installs, launches and renders on an iPhone 17 simulator with Impeller/Metal, no runtime
exceptions. Two things to know:

- **The minimum iOS is 15.0, not the 13.0 the project file used to claim.** Flutter 3.47 raises
  it during the build; measured by reverting to 13.0 and watching it re-raise. iOS 13/14 devices
  were never actually supported. Excludes iPhone 6s/7/SE-1.
- `Package.resolved` is committed for both workspaces. Two of the six transitive Swift packages
  (`DKCamera`, `DKPhotoGallery`, via `file_picker`) track branch `master`, so those revisions are
  the only thing making an iOS build reproducible.

See `Camalig-Mobile-App/docs/FE03_DEVICE_VERIFICATION.md`.

**Walking the app is automated — do not do it by hand, and do not wait on an Accessibility
grant.** `integration_test/app_walk_test.dart` drives the real app from inside its own process
(taps widgets, not screen coordinates), so it works on either lane's machine:

```sh
flutter test integration_test/app_walk_test.dart -d <device-id>
```

**62 destinations, 0 problems, ~4 min** — including the core journey end to end: launcher →
Dokyu → New Request → scope → department → service → wizard → attach both requirements →
Submit → confirmation. Extend it rather than writing a new one. Two rules it encodes the
hard way: `ensureVisible` before every tap (a target below the fold is silently missed), and
confirm a screen by a marker only that screen renders — the first version reported reaching Home
while still sitting on the sign-in screen.

Two more things it encodes: `_popToShell` pops in a loop, because one `pageBack()` is not enough
and a single failed pop cascades into ten false "NOT REACHED" entries; and the wizard's Master
File fixture is built from `MockCatalog` and the app's own `resolveRequirements()`, so a
catalogue change stalls the wizard visibly instead of hollowing the fixture out.

## Deploying

### HARD RULE — spend nothing on GitHub, minimal deploy credits (owner, 2026-09-28)

**Every deploy costs credits — the web host charges for each one (owner, restated 2026-09-28).**
So every deploy, to Netlify or any other host, is the cost-efficient one: build locally,
upload only the prebuilt output, deploy once, and never deploy just to test or preview.

- **Never use GitHub Actions.** Do not add a `.github/workflows/` file, and do not
  trigger, re-run or dispatch a workflow run. The repo has no CI by design; the local gate
  below (`scripts/hooks`) is the only gate. This holds on every lane and every branch.
- **Never spend anything on GitHub** (owner, 2026-09-28). Beyond Actions, that rules out
  anything GitHub bills for: Codespaces, Git LFS storage or bandwidth, Packages, paid
  Marketplace apps, Copilot seats, larger runners. Plain pushes, branches, PRs and
  comments cost nothing and are fine. If a task seems to need a paid GitHub feature,
  stop and ask the owner.
- **Netlify: spend as few credits as possible.**
  - Build locally, deploy the prebuilt output: `flutter build web --release` then
    `netlify deploy --prod --dir=build/web`. Never let Netlify run the Flutter build.
  - No automatic deploys on push: keep builds stopped/unlinked from Git, with no deploy
    previews and no branch deploys.
  - Deploy only when the owner asks, once per release, after the local gate passes.
    Do not redeploy to check a small change.
- If a task seems to need CI or an extra deploy, stop and ask the owner.

### Run this once per clone, before anything else

```sh
sh scripts/install-hooks.sh
```

It points `core.hooksPath` at `scripts/hooks`, so `git push` runs `flutter analyze` and the
full suite first (`scripts/check.sh`) and refuses the push if either fails. Measured warm on
the macOS lane: analyze ~4s, tests ~30-70s. Verified by planting a type error and watching
the push be refused — not assumed.

On an 8 GB Windows laptop the same gate takes 15-20 minutes, so it remembers what passed:
when `scripts/check.sh` passes and no file changed during the run, it records the exact
code's fingerprint (a git tree hash, in `.git/camalig-mobile-verified-trees`, never
committed), and the hook skips the gate for a push whose every commit holds exactly that
code. Run `sh scripts/check.sh` ahead of a push and the push goes straight through. A merge
of someone else's work is new code and runs the gate. `CAMALIG_FORCE_GATE=1 git push`
always runs it.

**Git does not version `.git/hooks`, so this step cannot be automatic.** That is the weak
link and it is stated here rather than buried: a gate you have to install by hand is a gate
that is absent until you do, and nothing announces its absence — the push simply succeeds.
The backend lane lost exactly this way (their instruction was in two documents and was still
not performed on the repo's first clone). It is written *here* because this file is loaded
automatically by every agent working this repo, which a README is not.

`--no-verify` bypasses it. That is a protocol violation, not a shortcut; if you use it, say
so in the push report.


The repository-agnostic deploy protocol from whichever lane you are on applies
here in full: sweep remote → test upstream-only items → merge preserving
local-only → sweep + test the merged result → push → verify refs. There is no CI
in this repo, so the local gate is the only gate.
