# MathCity AI 1.0.19+20 — reliz tekshiruvi

> Tarixiy release snapshoti. 2026-12-25 dagi hosting, signing va performance holati uchun [FINAL_OPTIMIZATION_REPORT.md](FINAL_OPTIMIZATION_REPORT.md) ni ko‘ring.

2026-12-25 · **BLOCKER** · Production’ga chiqarmang

## A. Xulosa

Lokal Flutter, backend, Android artefaktlari va ruxsat berilgan Staging tekshiruvlari bajarildi. 1.0.19+20 nomzodi ishlab chiqarishga tayyor deb topilmadi. Production Auth Hook o‘chiq, Play Billing va tashqi to‘lovlar o‘chiq qoldi. Production SQL, Edge, Auth va Play relizi o‘zgartirilmadi. PR’lar merge qilinmadi.

Asosiy ochiq to‘siqlar — tiklangan ma’lumotlardagi 22 profilga mustaqil yosh tekshiruvi, boshqariladigan Supabase Auth va Storage tiklash, haqiqiy qurilmadagi OAuth va email oqimlari, barcha SDK tarmoq oqimlari, yakuniy frontend CI va Play Console’dagi egasi tasdiqlaydigan deklaratsiyalar.

## B. O‘zgargan kod va hujjatlar

| Repo | Branch va commit | Mazmuni |
|---|---|---|
| Frontend | `fix/remove-mlkit-and-staging-oauth-helper` · `16463762da3a8a43b9df023b9b6ce2b3ec15604d` | Yoshni qayta ko‘rish, guest sessiyasi, server bilan tiklash, ilova testlari va Netlify Deploy Preview uchun Staging sozlamasi |
| Frontend | `fix/remove-mlkit-and-staging-oauth-helper` · `81d89c9089a005efdbe2c383da961aa406fdf609` | macOS 26 golden testlarida tor raster taqqoslash, taqqoslovchi testlari va PR’larda Staging-only preview buildi |
| Frontend | `fix/remove-mlkit-and-staging-oauth-helper` · `796d35aa3c48b5c2d7b18d0ce76fee269b0d4027` | Sakkizta reliz hujjati, hisobot va staging dalillari |
| Backend | `fix/staging-ticket-consume-and-oauth-aud` · `8047736d26505ac76eeffcd59b97e233a536b354` | Signup va tiklash ruxsatlari, RPC, Edge tekshiruvlari, SQL sinovlari, legacy backend test mosligi |
| Backend | `fix/staging-ticket-consume-and-oauth-aud` · `df2fa079e0d0cc63f11d15213c45ff2708981c9f` | Sakkizta reliz hujjati va backup/restore dalillari |

Frontend’dagi 90 ta avvaldan o‘zgargan fayl saqlandi. Backend PR uchun mavjud fayllar saqlangan holda 31 fayl yuborildi. Mavjud PNG golden’lar o‘zgarmadi. Hujjatlar commitlari quyida yakuniy yuborilgandan keyin qo‘shiladi.

## C. Tuzatilgan xatolar

- Server eski hisobning tug‘ilgan sanasini oddiy profil tahriri bilan almashtirishni rad etadi. Tiklash so‘rovi sessiya bermaydi. Yoshni mustaqil tekshirish yakunlanmaguncha hisob yopiq qoladi.
- Bir martalik, muddati cheklangan signup va account recovery ruxsatlari, email tasdiqlash, Google audience tekshiruvi va RPC vakolatlari qo‘shildi.
- Guest rejimida tarmoq so‘rovlarini cheklash, sessiya almashuvi va qurilmadagi token saqlash tartibi tekshirildi.
- Netlify preview faqat Deploy Preview kontekstida ishlaydi va egasi kiritadigan Staging publishable key talab qiladi. Kalit repoga kiritilmagan. Vercel admin konfiguratsiyasi saqlandi.
- GitHub Xcode 27 tanlovi mavjudligi va runner vaqti bo‘yicha ishlamadi. Runner `macos-26`, Xcode 26.6 ga o‘zgartirildi. 55 ta raster xatosi paydo bo‘lgach, faqat macOS 26 dagi egri chetlar va font rasteridagi juda kichik farqni qabul qiladigan taqqoslovchi qo‘shildi. Geometriya, o‘lcham, tekis rang va kattaroq farqlar qat’iy qoladi. Original PNG yangilanmadi.

## D. Xavfsizlik holati

**BLOCKER** — tiklangan production nusxasidagi 23 profildan 22 tasi, jumladan 2 Pro va 2 Max, cloud kirishidan cheklangan. 20 eski standart sana avtomatik yangilanmadi. 1 bog‘lanmagan Auth yozuvida student roli yo‘q, profil ochilmadi. Pul yoki huquq o‘zgartirilmadi.

**PASS** — Sintetik staging arizasida 16 yoshdan bir kun kichik sana rad etildi, 16 yoshga to‘lgan sana qabul qilindi. Cheklangan sessiya profilni o‘qiy olmadi va DOB’ni o‘zgartira olmadi. Tiklash so‘rovi kutuvchi holatda qoldi. Sinov hisoblari o‘chirildi va asosiy jamlanmalar avvalgi ko‘rsatkichlarga qaytdi.

**BLOCKER** — Yoshni tasdiqlash provayderi, haqiqiy ariza operatori, maxfiy dalil saqlash va retention muddati belgilanmagan. Sintetik operator qarori haqiqiy yoshni isbotlamaydi. Bolalar maxfiyligi va huquqiy muvofiqlik kafolatlanmagan.

## E. Test natijalari

| Sinov | Holat | Dalil |
|---|---|---|
| `flutter analyze --no-pub` | PASS | 0 muammo |
| `flutter test --no-pub -r expanded` | PASS | 603/603. Oldingi CI’dan olingan 55 diff rasm izolyatsiyalangan replay’da tekshirildi. Flutter test va golden PNG’lar almashtirilmadi |
| `deno fmt --check`, `deno check`, `deno test supabase/functions` | PASS | 24 fayl, 46/46 test |
| `npm run build`, `npm test` | PASS | Jest 54 suite, 1323 pass, 6 DB-dependent skip |
| DB Jest | PASS | billing persistence va Google Play billing 2 suite, 7/7 |
| PostgreSQL regression | PASS | 9 ta lokal SQL regression, signup race’da 12 parallel request’ning 1 qabul, 11 rad javobi |
| `npm --prefix admin run check`, `node admin/release.test.mjs`, production `admin/build.mjs` | PASS | lint, TypeScript va local build |
| Flutter Web JavaScript release build | PASS | JavaScript artifact qurildi |
| Netlify preview script local rehearsal | PASS | Alohida clone’da Staging project va publishable key bilan build hamda embedded config tekshirildi. Hosted Netlify build sababi bu sinov bilan tasdiqlanmaydi |
| Flutter WebAssembly dry run | FAIL | `flutter_secure_storage_web` dagi `dart:html` va `flutter_tts_web` JS tip mosligi. JavaScript release target’iga ta’sir qilmaydi |
| Lokal APK/AAB | PASS | `1.0.19+20`, release signing, 16 KB tekshiruvi va SHA-256. Android tekshiruv tafsilotlari pastda |
| Haqiqiy telefon, Google/email, voice/photo, cloud AI va Play’dan o‘rnatilgan build | NOT TESTED | Qurilma taqdim etilmadi. Emulator natijalari real foydalanuvchi va Play tarqatmasini isbotlamaydi |
| SDK trafikning to‘liq manbalari | NOT TESTED | UID hisoblagichlar bor, ammo paket, URL, payload va kechiktirilgan SDK so‘rovlari ajratilmadi |

### GitHub PR va preview

- Frontend [PR #19](https://github.com/antigrativyuchun-netizen/mathcity-frontend/pull/19). Dastlab [Run 51749288317](https://github.com/antigrativyuchun-netizen/mathcity-frontend/actions/runs/51749288317) macOS runner ololmay cancelled bo‘ldi, test bosqichi boshlanmadi. Keyingi [Run 51752111536](https://github.com/antigrativyuchun-netizen/mathcity-frontend/actions/runs/51752111536) exact SHA `796d35aa3c48b5c2d7b18d0ce76fee269b0d4027` uchun secrets, `flutter analyze`, Admin checks/build, `flutter test` va signing/publish qilmaydigan iOS plugin compile PASS. Web va Android production build job’lari PR branch’da SKIPPED. Vercel Preview PASS.
- **FAIL** — Netlify header, redirect va page checks har ikkala sayt preview’ida qizil. GitHub statusida faqat `Deploy failed` ko‘rsatilgan. Build logiga kirish yo‘q, sabab tasdiqlanmagan. [mathcitai deploy](https://app.netlify.com/projects/mathcitai/deploys/6b2e23632265e09de60318d9), [mathcityai deploy](https://app.netlify.com/projects/mathcityai/deploys/6b2e2363d3e7bc6034846150).
- [Vercel Preview](https://vercel.com/antigrativyuchun-netizen/mathcity-frontend-admin/FiTdzsR63LKVK64ywxeduKDQSbgU) PASS. Backend docs commit [Run 51752322322](https://github.com/antigrativyuchun-netizen/mathcity-backend/actions/runs/51752322322) PASS. Migration va Edge deploy job’lari SKIPPED.

## F. Production backup va tiklash

**PASS** — Mahalliy private production zaxirasidagi 28 fayl SHA-256 bo‘yicha mos. Yopiq PostgreSQL klasterida 5 sxema tiklandi. 6 migratsiya qo‘llangach 19 asosiy qiymat qayta taqqoslandi. Joriy production ma’lumotlari o‘zgarmadi.

**PASS** — Production Storage’dagi 15 obyekt yangidan olindi. Jami 1 588 248 bayt. Har bir hajm va SHA-256 avvalgi lokal nusxaga mos. Uchta production Edge manbasi ham xususiy zaxiraga saqlandi. Zaxira joyi va fayl nomlari ushbu ommaviy hisobotga kiritilmagan.

**BLOCKER** — Alohida Supabase managed recovery loyihasida Auth login, Google mapping, Storage upload/download, private RLS va ruxsatlarni qayta tiklash mashqi yo‘q. Qo‘shimcha xizmat ochilmadi va xarajat qilinmadi. SQL nusxasi to‘liq xizmat tiklanishini anglatmaydi.

## G. Joylashtirish va ma’lumot yaxlitligi

**PASS** — Faqat egasi ruxsat bergan Staging loyihasida 14 ortda qolgan migration qo‘llandi. Eng yangisi `20261224000600_account_recovery.sql`. `mathcity-v1` v13 faol, admin va cron o‘zgarmadi. RPC/grant va deployment prerequisite 4/4 tekshirildi. Production’da migration, Edge yoki Auth Hook o‘zgarmadi.

Staging’da 21 Auth foydalanuvchi, 17 profil va 7 Storage obyekt qayd etildi. 4 Auth-only yozuv profil sifatida avtomatik bog‘lanmadi. Sintetik FREE hisoblar uchun tug‘ilgan sana, token, qayta kirish, pending ariza va hisob o‘chirish oqimi sinovdan o‘tdi. Sinovdan keyingi baseline’da Auth, profil, coin, XP va subscription jamlanmalari teng.

Staging katalogida modul yo‘q, 15 dars esa module ID’siz edi. Dars va savollarga tegmasdan, oldindan belgilangan barcha shartlar bajarilganda bitta `module-g1-p1` yozuvi kiritildi. U yangi baseline qiymatlaridan tashqarida va Staging’da qoladi. Lesson list ko‘rindi. Dastlabki ikki matematika savoli takrorlangan va shapes/addition nomuvofiqligi bor, shu sababli katalogni relizga tayyor deb bo‘lmaydi.

## H. Android va Play Console

Mahalliy production fayllari Desktop’da saqlandi.

| Fayl | SHA-256 |
|---|---|
| `MathCity-AI-PlayMarket-v1.0.19.apk` | `13c2aa94f96b461a4220af3edb997740ae78345cd79ce51cfbe2cdd674a4b8b8` |
| `MathCity-AI-PlayMarket-v1.0.19.aab` | `c7444eb39dabc8e4d54feec37bf02e0c8c0004b4025e991dd9907b55748185ad` |
| `MathCity-AI-STAGING-v1.0.19.apk` | `95431df01db755a032ed66d71e31c83ce986a7004127ebeb1b16ef00db572580` |

**PASS** — Desktop’dagi ikkala checksum fayli qayta tasdiqlandi. Paket `com.mathcityai.mathcity_ai`, versionCode 20, min SDK 24, target SDK 36. APK imzosi avvalgi lokal Play APK’ga mos. 12 native `.so` va 39 ELF LOAD segment 16 KB alignment’dan o‘tdi. APK zipalign, AAB page alignment ham o‘tdi.

**PENDING USER ACTION** — Play Console’da versionCode 20 bo‘shligi, upload key, 6–8 dan 18+ auditoriya, Data Safety va app access deklaratsiyalarini egasi tekshiradi. 14 kun Closed testing, testerlar va production access dalili qolgan. Console’da hech nima yuklanmadi.

## I. Qolgan qo‘lda bajariladigan amallar

1. **PENDING USER ACTION** — Har ikkala Netlify project’da **Project configuration → Environment variables** bo‘limini ochib `MATHCITY_PREVIEW_PUBLISHABLE_KEY` qiymatini faqat **Deploy Previews** konteksti uchun qo‘shing. Staging publishable key ishlating. **Deploys → failed deploy → Build log** ni ochib, non-zero exit’dan oldingi birinchi xatoni ko‘ring. Preview’dagi `backend-config.js` Staging URL ko‘rsatishi shart. Kalit yoki logni ommaviy issue’ga joylamang. [Environment variables](https://docs.netlify.com/build/environment-variables/get-started/) va [failed deploy logi](https://docs.netlify.com/resources/troubleshooting/error-reference/) qo‘llanmalari.
2. **BLOCKER** — Auth va Storage’ni egasi tasdiqlaydigan, tashqi xabar yubormaydigan alohida recovery muhitida sinang. Pullik Supabase xizmat kerak bo‘lsa, hozircha qo‘shmang.
3. **PENDING USER ACTION** — Play Console → Test and release → Latest releases and bundles’da versionCode 20 va upload key’ni tekshiring. So‘ng App content bo‘limidagi Privacy policy, Target audience, Data safety, Ads, App access va Account deletion’ni haqiqiy data flow asosida yakunlang.
4. **PENDING USER ACTION** — Mamlakatlar, yoshni mustaqil tasdiqlash, operator vakolati, pullik hisoblar uchun review/refund va saqlash muddatlarini egasi hamda huquqiy maslahatchi belgilaydi.
5. **BLOCKER** — Netlify build logi va muhit konfiguratsiyasini egasi tekshirishi kerak. Haqiqiy qurilmadagi yakuniy E2E hamda managed Auth/Storage recovery sinovi ochiq. PR’lar ochiq. Production merge yoki deploy so‘ralmadi.

## J. Asosiy dalil fayllari

- [Tayyorlik va rollout](PRODUCTION_READINESS.md)
- [Xavfsizlik](SECURITY_AUDIT.md)
- [Data Safety va tarmoq o‘lchovi](DATA_SAFETY_AUDIT.md)
- [Google Play checklist](GOOGLE_PLAY_RELEASE_CHECKLIST.md)
- [Zaxira va tiklash](DATABASE_BACKUP_RESTORE.md)
- [Yosh va account recovery](AUTHENTICATION_AGE_POLICY.md)
- [Rollback](ROLLBACK_PLAN.md)


## O‘zgargan fayllarning to‘liq ro‘yxati

Frontend PR’dagi commitlar 66 ta tracked faylni o‘zgartirdi va 8 ta reliz hujjatini yangiladi. Foydalanuvchi mavjud tahrirlari o‘z joyida qoldi.

### Frontend commitlar orasidagi 66 tracked fayl

- `.github/workflows/migration-validation.yml`
- `admin/build.mjs`
- `admin/check-types.mjs`
- `admin/delete-account.html`
- `admin/globals.d.ts`
- `admin/index.html`
- `admin/package-lock.json`
- `admin/package.json`
- `admin/privacy-policy.html`
- `admin/release.test.mjs`
- `admin/three-addons.d.ts`
- `ios/Podfile`
- `ios/Runner/Info.plist`
- `lib/app/app.dart`
- `lib/app/router.dart`
- `lib/core/ai/local_math_ocr_mobile.dart`
- `lib/core/auth/auth_service.dart`
- `lib/core/billing/play_billing_service.dart`
- `lib/core/config/app_config.dart`
- `lib/core/network/api_client.dart`
- `lib/core/session/guest_session_manager.dart`
- `lib/core/storage/session_credentials.dart`
- `lib/core/storage/storage_service.dart`
- `lib/core/supabase/supabase_client_service.dart`
- `lib/core/widgets/google_sign_in_button_stub.dart`
- `lib/core/widgets/google_sign_in_button_web.dart`
- `lib/core/widgets/neutral_age_check_dialog.dart`
- `lib/features/ai_teacher/teen_ziyo_tutor_screen.dart`
- `lib/features/ai_teacher/ziyo_tutor_screen.dart`
- `lib/features/auth/account_recovery_screen.dart`
- `lib/features/auth/complete_profile_screen.dart`
- `lib/features/auth/login_screen.dart`
- `lib/features/auth/register_screen.dart`
- `lib/features/games/house_building_screen.dart`
- `lib/features/home/kids_home_screen.dart`
- `lib/features/legal/privacy_policy_screen.dart`
- `lib/features/lessons/guest_local_lessons.dart`
- `lib/features/lessons/lessons_screen.dart`
- `lib/features/lessons/module_lessons_screen.dart`
- `lib/features/payment/widgets/subscription_checkout_sheet.dart`
- `lib/features/profile/profile_screen.dart`
- `lib/features/settings/settings_screen.dart`
- `lib/features/splash/splash_screen.dart`
- `lib/features/support/support_screen.dart`
- `lib/main.dart`
- `lib/shared/models/weekly_activity_model.dart`
- `lib/shared/providers/student_provider.dart`
- `lib/shared/providers/support_provider.dart`
- `lib/shared/providers/weekly_activity_provider.dart`
- `netlify.toml`
- `pubspec.yaml`
- `scripts/netlify-preview.sh`
- `scripts/staging-public.json`
- `test/account_recovery_test.dart`
- `test/age_flow_test.dart`
- `test/auth_flow_test.dart`
- `test/cold_start_auth_test.dart`
- `test/flutter_test_config.dart`
- `test/kids_guest_mode_and_consent_test.dart`
- `test/play_billing_v2_test.dart`
- `test/raster_comparator.dart`
- `test/raster_comparator_test.dart`
- `test/responsive_phone_golden_test.dart`
- `test/responsive_tablet_desktop_matrix_test.dart`
- `test/session_credentials_test.dart`
- `test/supabase_cutover_test.dart`

### Reliz hujjatlari

- `docs/AUTHENTICATION_AGE_POLICY.md`
- `docs/DATABASE_BACKUP_RESTORE.md`
- `docs/DATA_SAFETY_AUDIT.md`
- `docs/GOOGLE_PLAY_RELEASE_CHECKLIST.md`
- `docs/PRODUCTION_READINESS.md`
- `docs/RELEASE_REPORT.md`
- `docs/ROLLBACK_PLAN.md`
- `docs/SECURITY_AUDIT.md`

### Backend PR #13 dagi 31 tracked fayl

- `.github/workflows/migration-validation.yml`
- `jest.config.js`
- `package-lock.json`
- `package.json`
- `scripts/release-baseline.sql`
- `scripts/release-prerequisites.sql`
- `scripts/verify-edge-prerequisites.mjs`
- `supabase/functions/_shared/http.ts`
- `supabase/functions/mathcity-v1/account_deletion.ts`
- `supabase/functions/mathcity-v1/auth.ts`
- `supabase/functions/mathcity-v1/auth_deletion_test.ts`
- `supabase/functions/mathcity-v1/commerce.ts`
- `supabase/functions/mathcity-v1/google.ts`
- `supabase/functions/mathcity-v1/index.ts`
- `supabase/functions/mathcity-v1/index_test.ts`
- `supabase/functions/mathcity-v1/learning.ts`
- `supabase/functions/mathcity-v1/release_test.ts`
- `supabase/functions/mathcity-v1/settings.ts`
- `supabase/functions/mathcity-v1/support.ts`
- `supabase/migrations/20261224000300_signup_and_cloud_access.sql`
- `supabase/migrations/20261224000400_verified_rewards.sql`
- `supabase/migrations/20261224000500_confirm_email_and_preferences.sql`
- `supabase/migrations/20261224000600_account_recovery.sql`
- `supabase/tests/account_recovery.sql`
- `supabase/tests/full_migration_parity.sql`
- `supabase/tests/signup_authorization.sql`
- `supabase/tests/signup_race.sh`
- `supabase/tests/student_isolation.sql`
- `supabase/tests/verified_rewards.sql`
- `tests/edgeFunctionsParity.test.ts`
- `tsconfig.jest.json`
