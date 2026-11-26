# Prime Heaven Admin — native Flutter app

**Delivery status: Development Ready** — real backend (Supabase), debug
APK, needs Jabir's on-phone test. Not a Play Store release.

This is the native rebuild of the Prime Heaven Admin App. The earlier
WebView wrapper APK was rejected because it felt like a web app. This
app has no WebView and needs **no website hosting**: every screen is a
Flutter widget talking directly to the same Supabase backend the
storefront uses.

- App name: **Prime Heaven Admin**
- Package: `com.primeheaven.admin`
- Backend: Supabase project `hdozybedowpfjbwwyynk`
  (https://hdozybedowpfjbwwyynk.supabase.co), PostgREST via the anon key
  in `lib/supabase_config.dart`. No Auth — the app opens straight into
  the console (Jabir's decision: personal use, only he runs it).
- Database starts **empty** — no demo data is seeded anywhere. Jabir
  adds real products himself from the app.

## What it does — 15 sections in 6 groups (same as the web Admin App)

| Group | Sections |
|---|---|
| Overview | Dashboard (stats, sales chart Day/Week/Month, pipeline, best sellers, low stock, sales by category, payments breakdown, recent orders) |
| Shop | Orders, Products, Categories, Customers |
| Money | Payments (TrxID verify via `verify_payment` RPC), Coupons & Offers (coupons, flash sales, bundles — discount capped at 10%), Expenses & Returns |
| Storefront | Homepage Content (banners, ticker, promo cards, FAQs), Delivery & Courier |
| Inbox | Reviews & Q&A, Live Chat (stored threads), Notifications, Engagement (stock alerts, abandoned carts, loyalty, recently viewed) |
| Admin | Settings (store details, Meta Pixel / GA4, sitemap, notification toggles, admin users) |

Server rules respected: COD is never marked paid before delivery,
bundle discount never exceeds 10%, sold counts and ratings are derived
from orders / approved reviews (never hand-edited), order totals always
add up, order numbers continue from PH-1076.

## Project structure

```
lib/
  main.dart                  App entry — AdminShell, 15 routes, no login
  theme.dart                 Design system (colours, spacing, type, motion)
  models.dart                Data models matching schema.sql exactly
  supabase_config.dart       Project URL + anon key (do NOT print/share)
  supabase_client.dart       PostgREST client (get/insert/update/delete/rpc)
  services/admin_api.dart    Typed API — every admin action, dashboard aggregates
  widgets/common.dart        Navy nav shell, stat cards, empty/error states,
                             status chips, form helpers, dialogs
  screens/                   One file per section (15 screens)
android/                     Package com.primeheaven.admin, Store-logo launcher
                             icons (mipmap, all densities)
assets/
  fonts/                     Manrope 500/600/700/800, Newsreader 600/700,
                             GeistMono 500 (self-hosted, no Google Fonts)
  images/store-logo.webp     Store logo (brand tile + invoice)
.github/workflows/
  build-flutter-apk.yml      GitHub Actions: Flutter → debug APK → Release
```

## Design rules applied (and where)

Read in full before building: `unslop`, `design-taste-frontend`,
`landing-page-design`, `pass_skills_to_builder`,
`state_delivery_status_before_building`.

- 4px grid; spacing tokens 0/2/4/8/12/16/24/32/40/48/64/80/96
  (`AppSpacing` in `theme.dart`).
- One tinted neutral ramp (paper/surface/raised/sunken), one accent
  violet `#5D3FD3`, navy `#000080`; no gradients, glows or shadows.
- Nested radii, one icon set (Phosphor SOLID fill), sentence case.
- Motion: `cubic-bezier(0.22,1,0.36,1)`, 500ms layout / 300ms colour,
  transform + opacity only.
- **Jabir's bold override (taste beats the skill caps):** Manrope 800
  headings/wordmark, Manrope 500/700 body, Newsreader 700 brand/page
  titles, 26px solid filled icons in 40px tiles, 48px nav rows, gold
  only for tiny signature accents.
- Every list has loading / error-with-retry / empty states
  ("No products yet" etc.).

## Build

### GitHub Actions (recommended — no PC setup)

1. Push this folder to a repo (e.g.
   `blackpa420-dev/primeheaven-admin-flutter`) on the `main` branch.
2. Actions → **Build Flutter APK** → Run workflow (it also runs on
   push to `lib/**`, `android/**`, `assets/**`, `pubspec.yaml`).
3. When it finishes, open the repo's **Releases** page and download
   `app-debug.apk` from the latest
   `apk-flutter-build-<run number>` release.
4. Install on the phone. No hosting needed — the app talks to Supabase
   directly.

The workflow publishes the APK as a GitHub Release because the
account's 500 MB artifact storage quota is full (upload-artifact fails
with "Artifact storage quota has been hit").

### On a PC (Flutter SDK installed)

```sh
flutter pub get
flutter build apk --debug
# APK: build/app/outputs/flutter-apk/app-debug.apk
```

No keystore is needed for a debug APK. A Play Store release would need
a real keystore and signing — out of scope for this personal-use build.

## Known limits (v1)

- **Not verified by running:** this VM has no Flutter/Dart SDK, so the
  project was verified statically only (balanced delimiters, imports
  resolve, pubspec + assets exist, theme tokens + API methods referenced
  all exist). The first real compile happens in GitHub Actions.
- **Invoice PNG:** captured from the on-screen invoice at 900×1240 and
  named `PrimeHeaven-<order>-<phone>.png`. A direct write to Downloads
  works on older Android; on Android 11+ scoped storage may refuse it,
  so the app always shows a preview to save from (screenshot).
- **Product photo:** an asset-path text field (same as the web admin);
  local photo compression + upload is not in v1 and needs native
  testing.
- **Sitemap:** generated as XML text in Settings with a Copy button
  (no file-share plugin yet).
- **Integrations marked "Not connected yet":** bKash Payment Gateway,
  ZiniPay, Pathao, Steadfast, SMS provider, live-chat provider. Manual
  TrxID verification and manual courier tracking work now.
- **Supabase key:** embedded in `lib/supabase_config.dart` (the same
  publishable key already in the storefront). Never print it in chat,
  reports or screenshots. Anyone with the project URL + this key can
  change shop data — that is the accepted no-login setup; a PIN lock
  was offered for later.

## Repo layout

The project lives under `flutter-admin/` in `blackpa420-dev/primeheavenwebsiteadminapp` (the repo root already holds the WebView wrapper's `android/` folder, so the Flutter project cannot sit at the root). The workflow `.github/workflows/build-flutter-apk.yml` builds it from there.

Launcher icons: the Store-logo mipmap PNGs are NOT committed under `flutter-admin/` — the workflow copies them from the wrapper's `android/app/src/main/res/mipmap-*/` before building. On a PC build, copy those five `mipmap-*` folders into `flutter-admin/android/app/src/main/res/` first.
