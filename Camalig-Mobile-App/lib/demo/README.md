# The demo account

**Try the demo account** on the Sign In screen signs in as a verified Camalig resident
(synthetic: Juan Santos Dela Cruz, Barangay Tumpa) so the whole signed-in app can be seen
without a real account or a Camalig backend (owner, 2026-12-01).

## How it works

- `demo_mode.dart`: `DemoMode.start()` swaps the global `api` (services/api_client.dart)
  for an `ApiClient` whose HTTP client is `DemoBackend`, then signs in through the real
  `CitizenSessionService.loginWithCredentials`. The demo is remembered across launches
  (`camalig_demo_mode` in shared preferences, read by `DemoMode.restore()` in `main()`).
  Signing out, or a 401, calls `DemoMode.stop()`, which puts the real backend back.
- `demo_backend.dart`: an in-process `MockClient` that answers the real API's routes in
  the real envelope (`{"data", "meta"}` / `{"error"}`). Its base URL is
  `https://demo.camalig.invalid/api/v1`; `.invalid` cannot resolve, so nothing can leak to a
  real server. A route no handler knows answers `[]` (GET) or `{}` (a write), never a 401.
- `data/`: the handlers, by area. Each returns `null` for a route that is not its own.
  - `services_demo.dart`: the Dokyu and Tulong catalogue, requests, appointments, uploads,
    certificates.
  - `records_demo.dart`: the resident's records: resident profile, Digital ID, wallet,
    Papeles, notifications, support, data requests, Sakuna household and incidents.
  - `content_demo.dart`: public content: Balita, events (with the bundled placeholder
    posters, via the demo-only `image_asset` field), directory, hotlines, barangays,
    alerts, evacuation centres, site content.
- `demo_clock.dart`: every demo date is relative to today, so the demo never goes stale.
  A record is numbered in the year it was filed (`DemoClock.year(days)`).
- `demo_identity.dart`: the demo resident and the city facts every handler shares.
- Multipart uploads (an ID photo, a Papeles file, a report with photos) are read for their
  text fields and file names (`DemoBackend.multipartFields`), so they are kept like any
  other write; the files themselves are not.

## The story the data tells

The resident has used the app for about eleven months (`DemoIdentity.joinedDaysAgo`): the
account and the PhilSys ID were verified then, and since then the household (wife Maria,
son Jose in Grade 9, daughter Angela) has filed some twenty Dokyu and Tulong requests
(cedula, clearances, birth and marriage certificate copies, medical, burial and
educational assistance; one cancelled, two not approved), kept appointments (one missed),
gone through a typhoon evacuation and a flood evacuation with their relief, joined events
with e-certificates, written to support, and liked and commented on Balita. Everything in a
given month agrees with everything else: a released request has its Papeles copy, its
notification, its appointment and, where one was issued, its document.

The Balita feed, events, the barangay profile, the terms and the FAQs read as the Municipality's own.
Nothing a viewer can see says "demo" or "sample".

The bell holds one notification for each clay status pop-up (`services/status_popup.dart`):
tapping it opens the request with that step's pop-up, once (signing out shows them again).
Being checked: the Certificate of Residency; Approved: the Barangay Business Clearance; Ready
to claim: the birth certificate copy; Released: the Certificate of Indigency (and Completed: the
Financial Assistance); a document flagged: the Barangay Certification; Rejected: the Real
Property Tax Clearance.

Juan's birthdate is always today (`DemoIdentity.birthdate`), so every time the app is shown
the birthday greeting opens first after sign-in, then the Municipality's welcome greeting.

The banners, eleven Balita posts, every event (upcoming and past) and Juan's profile and Digital ID carry photos,
bundled in `assets/images/demo/` and sent as `asset:` URLs (`utils/app_image.dart`). Their
sources are listed in that folder's README: AI-generated, or an owner-supplied photo with
no people in it.

In a build with a real backend, a gold **DEMO** ribbon shows in the corner of every screen
while the demo is on (`main.dart`); a demo build (no `API_BASE_URL`) shows none. Every
screen, public ones included, shows demo data. Writes (a new request, a comment, a read
notification, an uploaded ID) last until the app closes.

## Rules

- Everything here is **synthetic**. No real resident or official: Municipal offices name roles,
  not people; Barangay Tumpa's officials are invented, common Filipino names, NOT Camalig's
  actual officials (`test/no_real_identities_test.dart` guards the retired real names).
- Phone numbers: **never a made-up number on an emergency line.** The hotlines carry real
  numbers only: 911, the Red Cross's 143, and BFP Camalig, PNP Camalig and the Municipal Health
  Office from the LGU's published "LGU-Camalig Hotlines" (owner, 2026-12-02). The directory uses
  that list's real numbers too (Mayor, Vice Mayor, Civil Registrar, MSWDO, MHO, Agriculture,
  Assessor, OSCA, PDAO, MPDO, MENRO, Tourism, PIO, HRMO, GSO, Library, BFP, PNP, BJMP). Offices it
  does not list (MDRRMO, Treasurer, BPLO, PESO, DILG, PAO, the post office and others) show
  `(052) 000-01xx` / `000-02xx`, which cannot be dialled. Those are stand-ins: confirm each
  before a release. Where there is no real number (support,
  the barangay hall), the app points to the Public Assistance Desk at Municipal Hall instead.
- No invented email at a real domain. The resident's address is at `example.com`.
- Never point the demo at a network image. Issued documents' QR codes point at
  `DemoIdentity.verifyBase` (a `.gov.ph` name, which only a government office can hold);
  confirm the Municipality's real verification address before a release. The API base stays on
  `.invalid`, which is never shown.
- The barangay list is demo data: check it against the PSA's PSGC before any of it is
  presented as official.
- `test/demo_account_test.dart` covers sign-in, sign-out and the backend's guarantees.
