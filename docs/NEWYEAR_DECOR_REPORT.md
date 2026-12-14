# MathCity AI — New Year Home decorations

**Branch:** `feature/newyear-decor`
**Base:** `feature/supabase-full-migration` at `3243af19`
**Scope:** local Flutter presentation changes only. No payment, entitlement, data flow, route behavior, navigation, or other screens were changed. No paid assets or external art were added; the supplied `Logo.png` was used as visual reference only.

## What changed

- `SeasonalTheme.isNewYear` activates decorations from December 1 through January 15, inclusive. The single-line switch is `lib/core/theme/seasonal_theme.dart`: set `_newYearDecorEnabled` to `false` to disable all seasonal decoration.
- The existing Home `_mathAnimController` drives the falling snow and subtle glints on both the premium card and coin chip. No new `AnimationController` was added for seasonal effects. The painters are isolated with `RepaintBoundary` and wrapped in `IgnorePointer`.
- The Premium Lessons card has a small wavy snow cap inside its gold border, a 17dp custom-painted Santa hat beside its existing label, low-opacity snowfall and gold sparkles, plus a restrained gold glow. Existing copy, lock state, “Max olish” button, and route remain unchanged.
- The existing CoinBadge keeps its icon, balance, tap behavior, and colors. A narrow snow cap, four snow dots, and a subtle gold glint are painted along its top edge. XP and Reyting received no decoration; bottom navigation and other screens are untouched.
- Compact widths up to 390dp use 10 snow particles; wider layouts use 14. When `MediaQuery.disableAnimations` is set, the decorations remain static.
- `KidsHomeScreen.seasonalDecorationsOverride` is marked `@visibleForTesting` so tests can verify seasonal-on and seasonal-off states independent of the test machine’s current date.

## Screenshots

These 360dp Flutter widget goldens show the existing premium card and `780` coin chip with the seasonal flag on and off:

- [Seasonal decorations on](../test/goldens/newyear/premium_360_on.png)
- [Seasonal decorations off](../test/goldens/newyear/premium_360_off.png)

The existing full Home goldens at 360, 390, and 430dp still match with the seasonal override off.

## Files

- `lib/core/theme/seasonal_theme.dart` — seasonal date window and one-line master switch.
- `lib/core/widgets/new_year_decor.dart` — custom painters, chip overlay, and Santa hat; no image dependency.
- `lib/features/home/kids_home_screen.dart` — connects the seasonal flag and existing controller to the Home coin and card.
- `lib/features/pro_lessons/components/pro_lessons_card.dart` — conditional card glow, snow, and hat.
- `test/new_year_decor_test.dart` — season boundaries, on/off, reduce-motion, click-through, 360dp/2× text, Home integration, and golden previews.
- `test/responsive_phone_golden_test.dart` — forces the original Home goldens into the flag-off state so they remain date-independent.
- `test/goldens/newyear/premium_360_on.png` and `premium_360_off.png` — preview screenshots.

## Verification

- `flutter analyze --no-pub` — PASS, no issues.
- `flutter test --no-pub` — PASS, 507 tests.
- `test/new_year_decor_test.dart` — PASS, 8 tests.
- Existing Home goldens at 360/390/430dp with the flag off — PASS, 3 tests.
- Verified both light preview goldens and the dark 360dp Home regression test; no overflow was reported.
- The paint workload is bounded to 10 particles on compact layouts and 14 otherwise, but 60 FPS was not profiled on physical low-end devices.

## Local-worktree note

The original project’s `.git` directory initially rejected `worktree add`, so implementation proceeded in the isolated local clone `/private/tmp/mathcity-newyear-decor` on `feature/newyear-decor`, based on the original branch HEAD. After committing, the local commit was imported into the original repository’s `feature/newyear-decor` branch ref without switching branches or changing working files. The original worktree’s pre-existing modified/untracked files remain untouched. This branch was not pushed or deployed.
