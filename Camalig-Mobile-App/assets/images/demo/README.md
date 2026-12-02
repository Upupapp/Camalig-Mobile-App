# Demo sample photos

Pictures the in-app demo backend (`lib/demo/`) and the seed catalogue (`MockCatalog`) show on the Home banners, Balita
posts, events and the demo resident's profile. They are served as `asset:` URLs
(`lib/utils/app_image.dart`); a real build loads every picture from the server.

**No file here shows a real, identifiable person.** This repository is public
(see `CLAUDE.md`, Privacy).

Every photo here is **AI-generated for Camalig** (Figma AI, 2026-12-02): inland
Albay scenes, Mayon Volcano where it fits, synthetic people, no text or logos. They
replaced the photos carried over from Pilar, most of which had a seaside backdrop.

| File | Used for |
|---|---|
| `resident.jpg` | Juan Dela Cruz's profile and Digital ID photo (a synthetic face) |
| `profile-perlita.jpg` | Perlita Quiambao's profile photo, the verified sign-in account (synthetic) |
| `profile-nicanor.jpg` | Nicanor Sarmiento's profile photo, the pending account (synthetic) |
| `profile-anacleto.jpg` | Anacleto Dimaculangan's profile photo, the duplicate accounts (synthetic) |
| `medical.jpg` | Medical and dental mission event, its Balita post, banner 1 |
| `lake-cleanup.jpg` | Sumlang Lake clean-up drive (upcoming) |
| `basketball.jpg` | Mayor's Cup event and post |
| `jobfair.jpg` | Livelihood and job fair event and post |
| `relief.jpg` | Relief packs post |
| `rain.jpg` | Rainfall advisory post |
| `dokyu.jpg` | Banner 2 (Dokyu) |
| `paskuhan.jpg` | Paskuhan sa Camalig event, its post, banner 3 |

Past events, each also on its Balita post where it has one:

| File | Used for |
|---|---|
| `brigada.jpg` | Brigada Eskwela at Tumpa Elementary School |
| `vaccination.jpg` | Catch-up vaccination for children under 5 |
| `jobfair-midyear.jpg` | Mid-year Job Fair |
| `bloodletting.jpg` | Dugtong-Buhay Bloodletting Drive |
| `pinangat-training.jpg` | Pinangat-making livelihood training |
| `creek-cleanup.jpg` | Creek clean-up drive, Tumpa |
| `fiesta-parade.jpg` | Fiesta civic and cultural parade |
| `tree-planting.jpg` | Upland tree planting, Quirangay |
| `barangay-assembly.jpg` | Barangay Assembly Day |

Resized to 1200 × 800 (`paskuhan.jpg` 1480 × 634, the portraits 640 × 640), JPEG
quality 82. The onboarding pages' backgrounds are in `../welcome/`: page 1 is the
owner's photo of Mayon over Camalig (enhanced, `tool/photo_enhance/`), pages 2 and 3
are AI-generated like these.
