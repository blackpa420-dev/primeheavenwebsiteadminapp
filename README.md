# Prime Heaven Admin — website + Android app

Repo: **blackpa420-dev/primeheavenwebsiteadminapp**

One repo, two parts:

| Part | Files | What it is |
| --- | --- | --- |
| **The site** | `index.html`, `manifest.webmanifest`, `sw.js`, `icon-*.png` | The Admin App itself (static web app, data from Supabase). Hosted at `admin.primeheaven.site` via Cloudflare Pages. |
| **The Android app** | `android/` | A thin wrapper: one full-screen WebView that loads `https://admin.primeheaven.site`. GitHub Actions builds it into an APK. |

- Package name: `com.primeheaven.admin`
- App name: Prime Heaven Admin, version 1.0 (versionCode 1)
- Icon: the Store logo (white storefront awning + P sign + shopping bag on violet #5D3FD3)
- The APK is a **debug** build on purpose: it installs directly on a phone with no keystore. Personal use only — never publish a debug APK to the Play Store.

## 1. Host the site (once)

1. Connect this repo to Cloudflare Pages (Framework preset: None / static; build output directory: `/`).
2. Add the custom domain `admin.primeheaven.site`.
3. Open `https://admin.primeheaven.site` — the Dashboard should load with empty states. Add one test product and check it appears on `primeheaven.site`, then delete the test product.

## 2. Get the APK (automatic)

Every push to `main` that touches `android/` (or a manual run from the Actions tab) builds the APK:

1. Go to the repo's **Actions** tab → **Build APK** → the latest green run.
2. Download the artifact **prime-heaven-admin-apk** (a zip containing `app-debug.apk`).
3. Send the APK to the phone and install it (allow "Install unknown apps" for the browser/file manager if asked).

To rebuild after changing the app, just push to `main` — a new APK appears in Actions.

## Important

The app only shows the admin once `admin.primeheaven.site` is live (step 1). Until then it loads an error page — that means the site is not hosted yet, not that the APK is broken.

## Changing the app

- `android/app/src/main/kotlin/com/primeheaven/admin/MainActivity.kt` — the WebView, its URL and behaviour.
- `android/app/src/main/res/mipmap-*/` — the app icons (adaptive + legacy, all densities).
- `android/app/build.gradle.kts` — package name, `versionCode` / `versionName`, SDK levels.
