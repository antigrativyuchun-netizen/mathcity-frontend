# MathCity AI logo update report

## Scope and cause

Work was done in the original application repository, `/Users/mirzobek/Desktop/MathCity Ai`, on local branch `feature/logo-newyear`. No push, merge, deployment, or production service was used.

`git log --all --oneline -- assets/branding` returned no entries, so there was no earlier Task 5 branding commit in that path. The old logo was referenced through separate asset paths in Flutter, web, and admin. The Android/iOS launcher and native splash images were generated copies, while the web favicon/manifest icons and admin image still referenced old files. `pubspec.yaml` did not have launcher/splash generator configuration or dependencies. These left the generated platform assets and scattered screen references out of sync with the supplied logo.

The provided `/Users/mirzobek/Downloads/Logo.png` is PNG, 1254×1254, RGB (no alpha; PNG color type 2). It is copied unchanged to `assets/branding/mathcity_logo_newyear.png` (1,955,160 bytes). A local Pillow lossless recompress produced no byte-size reduction, so the source pixels were not altered or quantized; appropriately sized launcher/web derivatives are generated separately. The launcher crop, derived only from that image, is 1024×1024 RGB; the Android adaptive foreground is 1024×1024 RGBA with artwork within the safe area.

## Inventory and result

| Surface | Previous asset/reference | Result |
|---|---|---|
| Flutter branding | Multiple old paths such as `assets/logo.png`, `assets/logos/mathcity_logo.png`, `assets/images/mathcity_logo.png` | Old files preserved under `assets/branding/legacy/`; `lib/core/branding/app_branding.dart` centralizes full logo and mark paths. `MathCityLogo` reads the calendar-gated brand. |
| Flutter splash/auth/onboarding | `MathCityLogo` was shared but read the old asset; auth shell, login, welcome, forgot-password and complete-profile use it | Now seasonal via the central branding widget (`lib/core/widgets/mathcity_logo.dart`, `lib/core/widgets/responsive_auth_shell.dart`, `lib/features/splash/splash_screen.dart`, `lib/features/onboarding/welcome_screen.dart`, `lib/features/auth/forgot_password_screen.dart`, `lib/features/auth/complete_profile_screen.dart`). |
| Home | No central brand asset in compact header; responsive Home variants were inconsistent | Added the mark to kids phone/tablet/desktop and teen phone/desktop headers. Phone Home has a separate title row to retain room at narrow widths and large text. |
| Pro/Max and popup | Logo referenced separately in `mathcity_pro_screen.dart` and announcement popup | Both use `AppBranding`; Pro/Max screens inherit seasonal/legacy selection. |
| Profile/about | `lib/features/profile/profile_screen.dart` has no app-logo image reference; profile avatar is user content | No app logo was present to replace. No avatar or profile behavior changed. |
| Android launcher | Generated `mipmap-*` images were stale; manifest already referenced `@mipmap/ic_launcher` | Regenerated launcher and adaptive icon. `AndroidManifest.xml:11-12` points to the generated launcher. APK contains mipmap PNGs from 48×48 to 192×192 and adaptive foreground PNGs. |
| Android/iOS splash | Generated native launch images were stale | Regenerated Android drawable splash assets and iOS LaunchImage/LaunchBackground assets from the supplied logo. Previous generated images were preserved under `assets/branding/legacy/{android,ios}/`. |
| iOS launcher | Existing `AppIcon.appiconset` images were stale | Regenerated app icons, including opaque 1024×1024 App Store image; prior images preserved under `assets/branding/legacy/ios/`. |
| Flutter web | Old `web/favicon.png`, PWA icons, logo and manifest entries | New v2 favicon, PWA icons and maskable icons; versioned URLs, seasonal Open Graph/logo and manifest selection. Legacy web icons are retained under `web/branding/legacy/` and `assets/branding/legacy/`. |
| Web cache | Flutter creates its service worker during web build; there is no committed `web/flutter_service_worker.js` source | `flutter build web --release` regenerated the worker and asset hashes. Built `flutter_bootstrap.js` has `serviceWorkerVersion: "2246469844"`; logo/icon/manifest URLs use `?rev=2`. |
| Admin | `admin/index.html` used the old admin logo and favicon | Sidebar, login and favicon now select New Year or preserved legacy images via `admin/assets/branding/seasonal.js`. `admin/build.mjs` copies these assets to `admin/dist/assets/branding/`. |
| Notifications | No app notification icon/resource was configured in the Android manifest or resources | None found to replace; no notification behavior changed. |

Admin build verification used the local placeholder `MATHCITY_ADMIN_API_BASE_URL=https://example.invalid`; it only validated configuration and copied local files. It did not contact that host.

## Seasonal behavior and rollback

- Flutter runtime selection is in `lib/core/theme/seasonal_theme.dart:6-10`: `SeasonalTheme.isNewYear` is true from December 1 through January 15, inclusive, when `_newYearDecorEnabled` is true. Set that single constant to `false` to disable Flutter seasonal logos/decorations and use the legacy Flutter assets.
- Flutter paths are centralized in `lib/core/branding/app_branding.dart:4-18` and consumed by `MathCityLogo`.
- Web and admin static pages independently select New Year assets between December 1 and January 15 and legacy assets outside those dates. Their switching code is in `web/branding-seasonal.js` and `admin/assets/branding/seasonal.js`.
- Launcher icons and native splash resources are build-time outputs, not runtime date-aware. At a season boundary, regenerate them with `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`, then rebuild/reinstall. The current generated native images use the New Year artwork.
- To revert the complete code and asset change, revert the local branding commit. The moved legacy source/generated assets are retained for recovery.

## Changed and preserved files

- New supplied artwork and derivatives: `assets/branding/mathcity_logo_newyear.png`, `assets/branding/mathcity_launcher_newyear.png`, `assets/branding/mathcity_launcher_foreground.png`.
- New central Flutter selector: `lib/core/branding/app_branding.dart`; seasonal flag: `lib/core/theme/seasonal_theme.dart`.
- Old Flutter/admin/web logos and old Android/iOS generated logo assets were preserved below `assets/branding/legacy/`; old web PWA assets are additionally available under `web/branding/legacy/`, and standalone admin legacy files are under `admin/assets/branding/legacy/`.
- Added generator dev dependencies/configuration in `pubspec.yaml` (`flutter_launcher_icons` and `flutter_native_splash`).
- Added `test/app_branding_test.dart`; updated phone and tablet/desktop responsive golden tests. Added/updated visual goldens under `test/goldens/branding/`, `test/goldens/phone/`, and `test/goldens/wide/`.

## Verification evidence

| Check | Result and evidence |
|---|---|
| Source logo | PNG header inspection: 1254×1254, RGB/no alpha, `assets/branding/mathcity_logo_newyear.png`. |
| Flutter setup | `flutter clean` and `flutter pub get` completed successfully before final checks. |
| Generator commands | `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create` completed; generated native resource files changed. |
| Static analysis | `flutter analyze --no-pub`: **No issues found** (5.2s). |
| Flutter tests | Final `flutter test --no-pub`: **513 passed**, exit code 0; no failed tests. |
| Responsive/golden tests | Phone golden run: 36 passed; tablet/desktop matrix: 86 passed. Regression coverage includes Home at 320–768dp with large text and seasonal/legacy brand asset selection. |
| Visual golden evidence | Login: `test/goldens/phone/login_360.png`; Home: `test/goldens/phone/home_360.png`; mark: `test/goldens/branding/mark_newyear.png`. These are automated widget golden captures, not a physical-device screenshot. |
| Web release | `flutter build web --release`: succeeded (`Built build/web`). Built New Year logo, v2 icons, both manifests and legacy fallback files were present; manifest icon paths resolved. Flutter printed Wasm dry-run compatibility warnings for existing third-party dependencies (`flutter_secure_storage_web`/`dart:html`, `flutter_tts` JS interop); the requested release build succeeded. |
| Android APK | `flutter build apk --debug --flavor standalone`: succeeded at `build/app/outputs/flutter-apk/app-standalone-debug.apk`. APK inspection found `res/mipmap-*-v4/ic_launcher.png`, adaptive `ic_launcher.xml`/foregrounds, and generated splash PNGs from 313×313 through 1254×1254. |
| Admin/static JS | `node --check web/branding-seasonal.js` and `node --check admin/assets/branding/seasonal.js` succeeded. Local admin build succeeded and copied New Year logo, favicon, legacy logo/favicon, and seasonal JS into `admin/dist/assets/branding/`. |

Android Gradle emitted deprecation notices for the project's existing Gradle/AGP/Kotlin setup. They did not fail the debug APK build and were not changed as part of this visual task.

## Remaining limits

- The main profile screen has no MathCity app logo image to replace; the profile avatar is user-specific. If a separate profile/about surface is intended, it was not found among `Image.asset`, `SvgPicture`, or `MathCityLogo` references in the profile/settings/auth/onboarding screen source.
- No notification icon is configured.
- Native launcher/splash assets are the New Year variant until regenerated; Dart, web and admin runtime selectors switch by date, native icons do not.
- Golden images prove widget rendering in Flutter tests. No physical device, deployed web host, or production admin page was used.
- Web release build passed with the Wasm dry-run warnings described above.

## Run locally

Use the original repo folder:

```sh
cd "/Users/mirzobek/Desktop/MathCity Ai"
flutter clean && flutter pub get && flutter run
```

For launcher icon verification on a phone, uninstall the existing app and install the newly built APK again; the launcher icon is packaged at build time. For web, use Ctrl+Shift+R (Cmd+Shift+R on macOS). If the old PWA still appears, clear that site's service worker and cached storage, then reopen it.

## Protected worktree changes

The pre-existing modified/untracked `docs/API_REFERENCE.md`, `docs/FINAL_MIGRATION_REPORT.md`, `scripts/backup_db.sh`, `FULL_MIGRATION_AUDIT.md`, and `MATHCITY_FINAL_DEPLOYMENT_REPORT.md` were left out of this change and must remain unstaged. The separate backend checkout's `data/rag_knowledge.json` was not accessed or changed.

No push, merge, or deployment was performed.
