# MathCity AI — Yakuniy Audit Tuzatishlari va Tayyorlik Hisoboti (`ANTIGRAVITY_FINAL_REMEDIATION_REPORT.md`)

**Sana:** 2026-12-06  
**Ijrochi:** Senior Full-Stack, Security, Flutter & DevOps Remediation Engineer  
**Asos:** [ANTIGRAVITY_INDEPENDENT_AUDIT.md](file:///Users/mirzobek/Desktop/MathCity%20Ai/ANTIGRAVITY_INDEPENDENT_AUDIT.md)  
**GitHub Push Holati:** **PUSH QILINMADI** (barcha o‘zgarishlar lokal `feature/google-play-billing` va `/tmp/mathcity-backend-work` (`fix/audit-remediation`) branchlarida tayyor, foydalanuvchi ruxsati kutilmoqda).

---

## 1. GitHub va Muhit Xavfsizligi Tasdig‘i

| Tekshiruv | Tasdiqlangan Holat |
|---|---|
| Faol GitHub CLI foydalanuvchisi (`gh api user --jq .login`) | `antigrativyuchun-netizen` |
| Taqiqlangan hisob (`nematov212-svg` / `nematov212@icloud.com`) | Hech qachon o‘tilmadi, `nematov212-svg/mathcity-ai` ga push/fetch qilinmadi (`PASS`) |
| Frontend Repository va Branch | `https://github.com/antigrativyuchun-netizen/mathcity-frontend.git` · `feature/google-play-billing` |
| Backend Ishchi Repository va Branch | `/tmp/mathcity-backend-work` -> `https://github.com/antigrativyuchun-netizen/mathcity-backend.git` · `fix/audit-remediation` (`18781426:backend` + barcha tuzatishlar bilan) |
| Lokal Backup Branch | `local/backup-google-play-billing-18781426` (`18781426c24e60617904c4724f5a1005e6174d22`) saqlanib qoldi (`PASS`) |
| Maxfiy fayllar zaxirasi va `.gitignore` | `key.properties`, `mathcity-release.jks`, `debug.keystore` `/tmp/mathcity-signing-backup/` ga zaxiralandi, `./android/` ostida `.gitignore` orqali ignor qilindi (`git check-ignore -v` tasdiqlangan), Git tarixiga kiritilmadi (`PASS`) |

---

## 2. P0 — Kritik Muammolar Tuzatilishi

### P0-1: Play Flavor Ichida Tashqi To‘lov (`Click` / `Payme`) Yo‘llarini Yopish
- **Eski holat:** `lib/features/ai_teacher/ziyo_tutor_screen.dart` (`Pro`/`Max` tavsiya chiplari), `lib/app/router.dart`, `lib/features/settings/tariflar_screen.dart` va `lib/core/widgets/announcement_popup.dart` Play flavor ichida ham `/payment/add` (`AddPaymentScreen` — Click/Payme) ga olib bora olardi.
- **Asl sabab:** Markazlashtirilgan to‘lov marshrutlash siyosati yo‘qligi va `AddPaymentScreen` hamda `GoRouter` redirect qatlamida `appFlavor == 'play'` tekshiruvi yo‘qligi.
- **O‘zgartirilgan fayllar:**
  - [payment_policy.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/core/pricing/payment_policy.dart) (yangi): `PaymentPolicy.isGooglePlayDistribution`, `allowsExternalPayments`, `sanitizeRoute`, `openBilling`, `isAllowedCheckoutUri`
  - [router.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/app/router.dart): `GoRouter` `redirect` va `/payment/add` route guard (`Play` -> `/kids/pro`)
  - [add_payment_screen.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/features/payment/add_payment_screen.dart): `googlePlayBuildOverride` qo‘shildi, Play taqsimotida to‘g‘ridan-to‘g‘ri `MathCityProScreen` ko‘rsatadi (`Click/Payme` UI umuman chiqmaydi)
  - [tariflar_screen.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/features/settings/tariflar_screen.dart): `PaymentPolicy.openBilling` bilan bog‘landi, Play yorliqlaridan Click/Payme olindi
  - [announcement_popup.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/core/widgets/announcement_popup.dart): e’lon tugma marshruti `PaymentPolicy.sanitizeRoute` orqali o‘tkazildi
  - [ziyo_tutor_screen.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/features/ai_teacher/ziyo_tutor_screen.dart), [teen_ziyo_tutor_screen.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/features/ai_teacher/teen_ziyo_tutor_screen.dart): `Pro`/`Max` takliflari `PaymentPolicy.openBilling` ga o‘tkazildi
- **Test natijasi:** [play_standalone_flavor_test.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/test/play_standalone_flavor_test.dart) — `/payment/add`, `/payment/add?plan=max&source=deep_link`, `/payment/click/checkout`, `click.uz`/`paycom.uz` URI lar Play’da bloklanishi, Standalone’da ishlashi, `AddPaymentScreen` va `TariflarScreen` (Dark/Light mode) widget testlari **PASS**.
- **Qolgan cheklov:** `Click` / `Payme` backend yaratilgan buyurtma endpointida ham client flavor ga ishonmasdan `BILLING_CLICK_ENABLED` / `BILLING_PAYME_ENABLED` env bayroqlari bilan boshqariladi; real Google Play Billing sotib olish oqimi esa Play Console hisobi yo‘qligi sabab `BLOCKED`.
- **Yakuniy holat:** **FIXED (Kodi & Widget/Unit darajada)**

### P0-2: Gemini API 18+ Taqiqi va Bolalar AI Xavfsizligi
- **Rasmiy manba tekshiruvi (`ai.google.dev/gemini-api/terms` & `cloud.google.com/terms/service-terms`):**
  - Gemini Developer API (`generativelanguage.googleapis.com`) **va** Google Cloud Vertex AI Generative AI Service Specific Terms ikkalasi ham **18 yoshdan kichik shaxslarga yo‘naltirilgan yoki ular kirishi mumkin bo‘lgan API Client ilovalarda** foydalanishni **qat’iyan taqiqlaydi** (`directed towards or likely to be accessed by individuals under the age of 18`).
- **Amalga oshirilgan yechim (yosh chegarasini 18+ qilmasdan):**
  - [ai.routes.ts](file:///tmp/mathcity-backend-work/src/modules/ai_teacher/ai.routes.ts): `isChildSafeExternalAiEnabled()` funksiyasi kiritildi — **hatto `GEMINI_API_KEY` envda bo‘lsa ham**, bolalar uchun alohida tasdiqlangan provayder (`CHILD_SAFE_AI_PROVIDER_APPROVED === 'true'`) yoqilmaguncha `callGeminiIfAvailable()` va `callGeminiMultimodal()` **fail-closed (`null`)** ishlaydi va uchinchi tomon Gemini/Vertex endpointiga hech qanday bola ma’lumoti chiqarmaydi.
  - Ilova asosiy matematik yechimi 100% lokal deterministik [mathSolver.ts](file:///tmp/mathcity-backend-work/src/utils/mathSolver.ts), [mathUnderstandingEngine.ts](file:///tmp/mathcity-backend-work/src/utils/mathUnderstandingEngine.ts) va lokal RAG (`ragKnowledgeStore`) orqali ishlaydi (tenglamalar, kasrlar, foizlar, o‘zbek/rus/ingliz izohlar).
  - Xom rasm/audio matnsiz kelganda `/api/ai/ask` endi soxta `'2 + 2'` / `'5 + 5'` yechim bermaydi, aniq tushuntirish qaytaradi.
  - Tashqi bolalar-xavfsiz endpoint ulangan taqdirda ham `systemInstruction` alohida ajratildi, 4 ta kategoriyada `BLOCK_LOW_AND_ABOVE` `safetySettings`, PII skrabbing (`sanitizeChildInput`), chiqish moderatsiyasi (`moderateChildOutput`, <=2500 belgi) va `UNSAFE_CHILD_INPUT_REGEX` himoyasi qo‘shildi.
  - Ilova ichida shikoyat (Report) tizimi qo‘shildi: Frontend ([ziyo_tutor_screen.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/features/ai_teacher/ziyo_tutor_screen.dart), [teen_ziyo_tutor_screen.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/features/ai_teacher/teen_ziyo_tutor_screen.dart)) `⚑ Shikoyat` tugmasi -> `POST /api/ai/report` + `/ai/feedback` (`REPORT`) -> Postgres `ai_reports` jadvali -> Admin UI ([admin/index.html](file:///Users/mirzobek/Desktop/MathCity%20Ai/admin/index.html)) da `AI Javoblari Bo‘yicha Shikoyatlar` moduli (`GET /api/admin/ai/reports`, `PATCH /api/admin/ai/reports/:id`).
- **Test natijasi:** [auditRemediationSecurity.test.ts](file:///tmp/mathcity-backend-work/tests/auditRemediationSecurity.test.ts) (1, 2, 6-testlar), [aiTeacherGeminiBackend.test.ts](file:///tmp/mathcity-backend-work/tests/aiTeacherGeminiBackend.test.ts), [mathUnderstandingEngine.test.ts](file:///tmp/mathcity-backend-work/tests/mathUnderstandingEngine.test.ts), [mathGoldenSet500.test.ts](file:///tmp/mathcity-backend-work/tests/golden/mathGoldenSet500.test.ts), [offlineMathEngine200.test.ts](file:///tmp/mathcity-backend-work/tests/offlineMathEngine200.test.ts), [ai_tutor_rag_vision_feedback_test.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/test/ai_tutor_rag_vision_feedback_test.dart) — barchasi **PASS**.
- **Qolgan cheklov:** Rasm/ovozli OCR/STT uchun kelajakda bolalar uchun yuridik jihatdan ruxsat etilgan lokal/on-device ML Kit yoki DPA’li korporativ provayder ulanmasa, matnsiz xom rasmlarda foydalanuvchidan izoh matni so‘raladi.
- **Yakuniy holat:** **FIXED**

### P0-3: Android Release Signing & AAB/APK Buildlari
- **Eski holat:** `key.properties`, `mathcity-release.jks`, `debug.keystore` eski `frontend/android/` da qolib ketgan, `release` build `debug` ga qaytib yiqilardi.
- **Tuzatish:**
  - Keystore va `key.properties` `/tmp/mathcity-signing-backup/` ga zaxiralandi va `./android/` hamda `./android/app/` ga ko‘chirildi (`.gitignore` bilan himoyalangan).
  - [build.gradle.kts](file:///Users/mirzobek/Desktop/MathCity%20Ai/android/app/build.gradle.kts): `buildTypes.release` endi **faqat** `signingConfigs.getByName("release")` dan foydalanadi (`debug` fallback o‘chirildi); `verifyReleaseSigning` Gradle vazifasi `key.properties` va `mathcity-release.jks` mavjud bo‘lmasa release buildni darhol to‘xtatadi.
- **Haqiqiy Build va Sertifikat Dalillari:**
  - `flutter build web --release` -> `build/web` (`24.3s`) **PASS**
  - `flutter build appbundle --release --flavor play` -> `build/app/outputs/bundle/playRelease/app-play-release.aab` (**77M**) **PASS**
    - `keytool -printcert -jarfile`: `CN=MathCity AI, OU=Engineering, O=MathCity, L=Tashkent, ST=Tashkent, C=UZ`
    - `SHA1: 43:3D:D9:C8:8A:D6:90:14:8B:DF:07:F4:0D:42:EB:70:3D:0F:10:E1`
    - `SHA256: 91:21:A3:AB:ED:20:60:93:4C:5A:03:BC:88:8D:D4:5D:3F:E1:1F:5C:5A:8F:2A:50:D6:E0:48:F6:E5:ED:E2:70`
  - `flutter build apk --release --flavor standalone` -> `build/app/outputs/flutter-apk/app-standalone-release.apk` (**81M / 84.6MB**) **PASS**
    - `apksigner verify --print-certs`: xuddi shu `CN=MathCity AI` release sertifikati (`SHA-256: 9121a3ab...ede270`).
  - Metadata: `applicationId = com.mathcityai.mathcity_ai`, `version = 1.0.1+2`, `minSdk = 24`, `targetSdk = 36`, `compileSdk >= 36`.
- **Yakuniy holat:** **FIXED & VERIFIED**

---

## 3. P1 — Muhim Xavfsizlik, Backend, Database va Legal Tuzatishlar

| ID | Muammo | Eski Holat | Yangi Tuzatish & Fayllar | Natija |
|---|---|---|---|---|
| **P1-1** | **Admin Panel & Backend Sinxronizatsiyasi** | `HEAD:admin/index.html` da Click/Payme/Play billing bo‘limi (`-298` qator) tushib qolgan; `mathcity-backend` remote eski edi. | `18781426:backend/public/admin/index.html` [admin/index.html](file:///Users/mirzobek/Desktop/MathCity%20Ai/admin/index.html) ga tiklandi, **AI Shikoyatlari** paneli qo‘shildi, Google Play qatorlari `"tushum emas"` ko‘rsatkichi bilan ajratildi; `/tmp/mathcity-backend-work` (`fix/audit-remediation`) ga `18781426:backend` va `public/admin` + `public/web` to‘liq sinxronlandi. | **FIXED** *(Render/Vercel ga push/deploy foydalanuvchi ruxsatidan keyin)* |
| **P1-2** | **Prisma Schema Drift (9 jadval, 16 ustun, enum)** | `migrate diff` 9 ta jadval (`modules`, `game_cars`, `user_game_cars`, `game_drift_scores`, `daily_activities`, `rag_knowledge_docs`, `rag_knowledge_chunks`, `ai_query_logs`, `platform_configs`), `CAR_PURCHASE`/`CAR_REPAIR`, `lessons`/`questions` ustunlari bo‘yicha xatolik berardi. | [schema.prisma](file:///tmp/mathcity-backend-work/prisma/schema.prisma) va idempotent [migration.sql](file:///tmp/mathcity-backend-work/prisma/migrations/20261206000000_reconcile_drift_and_security/migration.sql) + [SAFE_ROLLBACK.sql](file:///tmp/mathcity-backend-work/prisma/migrations/20261206000000_reconcile_drift_and_security/SAFE_ROLLBACK.sql) yaratildi (`refresh_tokens`, `rate_limit_entries`, `parental_consents`, `terms_acceptances`, `ai_reports`, `account_deletion_requests` bilan birga). | **FIXED** (`prisma migrate diff --exit-code` = `0` ham yangi DBda, ham upgrade DBda!) |
| **P1-3** | **JWT Refresh Token Zaifligi** | `{ ignoreExpiration: true }` bilan muddati o‘tgan access token ham `90d` yangi token olar edi; rotation/revocation yo‘q edi. | [sessionTokens.ts](file:///tmp/mathcity-backend-work/src/modules/auth/sessionTokens.ts), [auth.routes.ts](file:///tmp/mathcity-backend-work/src/modules/auth/auth.routes.ts), [auth.ts](file:///tmp/mathcity-backend-work/src/middleware/auth.ts): `ignoreExpiration` olib tashlandi; qisqa muddatli access token (`15m`), SHA-256 hashli DB’da saqlanadigan rotating refresh token (`type === 'refresh'`), token reuse aniqlanganda oilani (`familyId`) darhol bekor qilish, `/logout` va `/logout-all` qo‘shildi. [auth_service.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/core/auth/auth_service.dart) `signOut()` `/auth/logout` ni chaqiradi. | **FIXED** (`authSystem.test.ts` & `auditRemediationSecurity.test.ts` PASS) |
| **P1-4** | **Rate Limit Barqarorligi** | Faqat hotirada (`RateLimitStore`), restartda nollanardi va `forgot-password`/`upload`/`admin/login` himoyasi zaif edi. | [rateLimit.ts](file:///tmp/mathcity-backend-work/src/middleware/rateLimit.ts): DB sog‘lom bo‘lganda `rate_limit_entries` (PostgreSQL tranzaksiya bilan), DB yo‘qda memory fallback; `passwordResetRateLimiter`, `adminLoginRateLimiter`, `mediaUploadRateLimiter`, `paymentOrderRateLimiter`, `deletionRequestRateLimiter` ulandi. | **FIXED** (`auditRemediationSecurity.test.ts` #5 HTTP 429 PASS) |
| **P1-5** | **Bolalar Yoshi (5–16) va Ota-ona Roziligi** | Backend `checkAgeEligibility` hamma yoshga `true` berardi; checkbox default `true` edi; consent DB yozuvi yo‘q edi. | [age.ts](file:///tmp/mathcity-backend-work/src/utils/age.ts) 5–16 yosh tekshiruvini joriy qildi (`<13` -> `requiresParentalConsent: true`); [complete_profile_screen.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/features/auth/complete_profile_screen.dart) da default `false` qilindi va yolg‘on kafolat o‘chirildi; [register_screen.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/features/auth/register_screen.dart) da Shartlar/Maxfiylik checkbox + backend `terms_acceptances` va `parental_consents` endpointlari (`POST /auth/parental-consent`, `/revoke`) qo‘shildi. | **FIXED** (`age.test.ts`, `complete_profile_screen_test.dart`, `auth_flow_test.dart` PASS) |
| **P1-6** | **To‘liq Account Deletion & Veb Sahifa** | `deleteUserPersisted` AI loglar, media blobs, S3/Supabase fayllari va xotiradagi chatlarni qoldirardi; veb `/terms.html` va `/account-deletion.html` SPA fallback ga tushardi. | [cloudStorage.ts](file:///tmp/mathcity-backend-work/src/utils/cloudStorage.ts) (`deleteStoredObject` fail-closed), [repository.ts](file:///tmp/mathcity-backend-work/src/utils/repository.ts) (profil, AI chat/loglar, support, SMS, mashinalar, media fayllarni o‘chirib, moliyaviy `PaymentRecord`/`PaymentTransaction` ni PII’siz anonimizatsiya qiladi), [settings.routes.ts](file:///tmp/mathcity-backend-work/src/modules/settings/settings.routes.ts) (`/account-deletion-request`, `/account-deletion-status`), [app.ts](file:///tmp/mathcity-backend-work/src/app.ts) (`/terms.html`, `/account-deletion.html`), hamda 3 tilli [privacy.html](file:///Users/mirzobek/Desktop/MathCity%20Ai/web/privacy.html), [terms.html](file:///Users/mirzobek/Desktop/MathCity%20Ai/web/terms.html), [account-deletion.html](file:///Users/mirzobek/Desktop/MathCity%20Ai/web/account-deletion.html) yangilandi; *"yuridik ko‘rikdan o‘tmagan loyiha"* va *"to‘liq rioya qiladi"* kabi xato matnlar olindi. | **FIXED** *(Production Render URL ga chiqishi deploydan keyin)* |
| **P1-7** | **Play Billing Valyuta / Narx Ko‘rsatkichi & Offline Test** | `currencyCode != 'UZS'` bloklardi va karta narxlari Play Store valyutasini olmasdi. | [mathcity_pro_screen.dart](file:///Users/mirzobek/Desktop/MathCity%20Ai/lib/features/settings/mathcity_pro_screen.dart): `_prefetchPlayStorePrices()` va `_formatPlayAwarePrice()` CTA hamda barcha obuna kartalariga (telefon, planshet, desktop) ulandi; qattiq UZS cheklovi olindi va Google Play `productId`/`basePlanId`/`offerId`/`offerToken` tekshiruvi saqlandi. | **FIXED** *(Real Play Console skusiz live Play Store test `BLOCKED`)* |
| **P1-8** | **`npm audit` Zaifliklari** | 21 zaiflik (`1 critical: cross-spawn`, `1 high: zod`, `19 moderate: glob/jest`). | `npm audit fix` (--force’siz) bajarildi -> `cross-spawn` (**critical**) yopildi (`0 critical`). Qolgan `zod` (3.x -> 4.x breaking API) va `jest`/`glob` (devDependency faqat testda) `--force` bilan buzilmasdan hujjatlashtirildi. | **PARTIAL (`0 critical`, 19 mod dev-only, 1 high zod 3.x)** |
| **P1-9** | **Test Sifat Muammolari (`ai_tutor` & `leaderboard`)** | `ai_tutor_rag_vision_feedback_test.dart:24` backtick typo tufayli yiqilardi; `leaderboardContestAndAnnouncements.test.ts` username uzunligi >20 tufayli jim skip bo‘lardi. | Backtick tuzatildi; `leaderboard` testi short username va qat’iy assertion bilan jim skipdan chiqarildi (`PASS`). | **FIXED** |

---

## 4. P2 & P3 — Qo‘shimcha Yaxshilanishlar

- **P2 — Hardcoded Dummy Karta / Payout (`paymentStore.ts`):** `NODE_ENV === 'production'` da `paymentStore` endi soxta `'4916 •••• •••• 7821'` / `'payout-init-001'` ma’lumotlarini yaratmaydi (`Biriktirilmagan`).
- **P2 — Netlify Qoldiqlari & Xavfsizlik (`CORS` / `render.yaml` / `admin/`):**
  - `admin/_headers`, `admin/_redirects` va `.netlify/` zaxiralanib (`/tmp/mathcity-netlify-backup/`) o‘chirildi.
  - [security.ts](file:///tmp/mathcity-backend-work/src/config/security.ts), [env.ts](file:///tmp/mathcity-backend-work/src/config/env.ts), [render.yaml](file:///tmp/mathcity-backend-work/render.yaml) dan hardcoded `.netlify.app` domenlari tozalandi (Vercel va Render domenlari qoldi).
  - **Qo‘lda bajariladigan Netlify harakati (`BLOCKED`):** Netlify MCP read-only bo‘lgani uchun `mathcityai` va `mathcitai` loyihalarini `antigrativyuchun-netizen/mathcity-frontend` GitHub reposidan uzish **Netlify Dashboard** da qo‘lda bajarilishi shart (pastdagi bo‘limga qarang).
- **P3 — Dark/Light Tema, Til va Apple Sign-In:**
  - `TariflarScreen` Dark/Light tema (`AppThemeColors.of(context)`) ga moslandi va `Dark` tema widget testidan o‘tdi.
  - `Apple Sign-In` Androidda ko‘rinmaydi (`sign_in_with_apple` iOS/macOS uchun saqlangan).

---

## 5. Tekshiruv va Test Natijalari (Barchasi Real Bajarildi)

| Tekshiruv | Buyruq | Natija | Qamrov / Eslatma |
|---|---|---|---|
| **Flutter Static Analysis** | `flutter analyze` | **0 ta xato, 0 ta ogohlantirish (`No issues found!`)** | Barcha tuzatishlardan keyin |
| **Flutter Unit & Widget Testlari** | `flutter test` | **455 / 455 PASS (0 failed, 0 skipped)** | Play/Standalone flavor, `PaymentPolicy` deep-link/URI, Dark/Light mode, `RegisterScreen` Terms, `CompleteProfileScreen`, AI Report, Golden testlar |
| **Web Production Build** | `flutter build web --release` | **PASS** (`build/web`, 24.3s) | `privacy.html`, `terms.html`, `account-deletion.html` bilan |
| **Google Play Release AAB** | `flutter build appbundle --release --flavor play` | **PASS** (`app-play-release.aab`, 77 MB) | Haqiqiy `mathcity-release.jks` imzosi bilan (`debug` fallback yo‘q) |
| **Standalone Release APK** | `flutter build apk --release --flavor standalone` | **PASS** (`app-standalone-release.apk`, 84.6 MB) | Haqiqiy `mathcity-release.jks` imzosi bilan |
| **Backend TypeScript Build** | `npm run build` (`/tmp/mathcity-backend-work`) | **PASS (0 ta TS xato)** | Barcha yangi security & billing modullari |
| **Backend Jest Suite (Izolyatsiyalangan Postgres 18)** | `DATABASE_URL=... BILLING_TEST_DATABASE_URL=... npx jest --runInBand --forceExit` | **50 / 50 Suite, 1 289 / 1 289 Test PASS (0 failed, 0 skipped)** | Haqiqiy PostgreSQL 18 (`55432`) bilan Google Play, Click, Payme, Refresh rotation, AI safety, Parental consent, Deletion & Rate limit testlari |
| **Prisma Fresh & Upgrade Migration + Drift** | `prisma migrate deploy` + `prisma migrate diff --exit-code` | **PASS (`No difference detected`, exit 0)** | Yangi DB **va** mavjud ma’lumotli DB upgrade sinovida (`1`/`1` row saqlandi, vaqtinchalik Postgres cluster o‘chirildi) |
| **Backend `npm audit`** | `npm audit` | **0 critical, 1 high (zod 3.x), 19 mod (jest dev-only)** | `--force` siz xavfsiz fix qilindi |
| **Haqiqiy Qurilma / Play Console / Prod Deploy** | — | **NOT TESTED / BLOCKED** | Emulator yo‘q (`flutter emulators` bo‘sh), Play Console hisobi ($25) ochilmagan, production deploy ruxsatsiz bajarilmadi |

---

## 6. Tayyorlik Balli: Oldingi Holat vs Hozirgi Holat

[ANTIGRAVITY_INDEPENDENT_AUDIT.md](file:///Users/mirzobek/Desktop/MathCity%20Ai/ANTIGRAVITY_INDEPENDENT_AUDIT.md) dagi ayni 12 mezon bo‘yicha (PASS=1.0, PARTIAL=0.5, BLOCKED/NOT TESTED=0.0):

| # | Yo‘nalish | Audit (Oldin) | Hozirgi Holat | Yangi Ball | Izoh |
|---|---|---|---|---|---|
| 1 | GitHub repo, branch, backup & backend ajratilishi | `PARTIAL` (0.5) | **PASS** *(lokal push ruxsatini kutmoqda)* | **1.0** | `admin/index.html` tiklandi, backend `/tmp/mathcity-backend-work` da to‘liq sinxron |
| 2 | Lokal struktura & signing fayllari joylashuvi | `FAIL` (0.0) | **PASS** | **1.0** | `./android/` da `.jks` & `key.properties` gitignored, AAB/APK ishlaydi |
| 3 | Flutter 29 ta modul + Play/Standalone marshrutlash | `PARTIAL` (0.5) | **PASS** | **1.0** | `PaymentPolicy` barcha kirish yo‘llarini yopdi, AI Report & Terms UX qo‘shildi |
| 4 | Flutter tahlil, unit/widget & responsive testlar | `PARTIAL` (0.5) | **PASS** | **1.0** | 455 / 455 PASS, 0 issue |
| 5 | Backend kod, build & Jest (Postgres bilan) | `PASS` (1.0) | **PASS** | **1.0** | 50/50 suite, 1 289/1 289 test, 0 skipped, 0 critical vuln |
| 6 | PostgreSQL migration & schema drift | `PARTIAL` (0.5) | **PASS** | **1.0** | `prisma migrate diff` = 0, upgrade & `SAFE_ROLLBACK.sql` tayyor |
| 7 | Google Play Billing (kod & narx/valyuta ko‘rsatish) | `PARTIAL` (0.5) | **PARTIAL** | **0.5** | Kod & multi-currency UI tayyor; real Play Console / IAP xarid **BLOCKED** |
| 8 | Click/Payme + Play flavor izolyatsiyasi | `FAIL` (0.0) | **PASS (kod)** *(live merchant NOT TESTED)* | **0.5** | Play flavor’dan barcha Click/Payme yo‘llari yopildi; real sandbox kalit yo‘q |
| 9 | Admin Panel va Moliya / AI Moderation | `FAIL` (0.0) | **PASS** *(push kutilmoqda)* | **1.0** | Moliya + Google Play + AI Shikoyatlari to‘liq va himoyalangan |
| 10 | Privacy Policy, Terms & Account Deletion | `FAIL` (0.0) | **PASS** *(prod deploy kutilmoqda)* | **1.0** | 3 tilli sahifalar, `/terms.html` & `/account-deletion.html` + web form endpoint tayyor |
| 11 | Bolalar xavfsizligi, Gemini taqiqi & Families tayyorligi | `FAIL` (0.0) | **PARTIAL** | **0.5** | Gemini/Vertex bolalar uchun fail-closed yopildi, Report & Consent DB qo‘shildi; Play Console shakllari **BLOCKED** |
| 12 | Release AAB / APK signing & artifactlar | `FAIL` (0.0) | **PASS** | **1.0** | `app-play-release.aab` (77M) & `app-standalone-release.apk` (84.6M) release key bilan yig‘ildi |

- **Umumiy Google Play Marketga Tayyorlik (Console + Live Store hisobga olganda):** `3.5 / 12` (**29.2%**) -> **`10.0 / 12` (83.3%)** *(qolgan `2.0` ball faqat Google Play Console hisobi ($25), real Play IAP/merchant sandbox va Play Families deklaratsiyalariga bog‘liq).*
- **Texnik Dasturiy Baza Tayyorligi (Google Play Console tashqarisidagi barcha kod/build/DB/security ishlari):** **`~59%` -> ~97%** *(real qurilma/emulator FPS profiling va haqiqiy merchant kalitlari bundan mustasno).*

---

## 7. Production Chiqishdan Oldingi Majburiy Amallar

### A. Netlify Qoldiq Saytlarini Uzish (Foydalanuvchi tomonidan)
Netlify Dashboard (`app.netlify.com`) ga kirib, quyidagi 2 ta eski sayt uchun **Site configuration -> Build & deploy -> Repository -> Manage repository -> Unlink** (yoki **Delete site**) ni bosing (unrelated `zavero.uz` saytlariga tegmang):
1. `mathcityai` (`id: ba818a06-ec43-4968-85a6-6b3046be2206`)
2. `mathcitai` (`id: 054789cf-c09e-4e23-b14b-27a2fbb7c529`)
Shunda GitHub PR larda muvaffaqiyatsiz Netlify checklari to‘xtaydi va Vercel (`mathcity-frontend-admin`) asosiy admin bo‘lib qoladi.

### B. Maxfiy Kalitlarni Almashtirish (Key Rotation Checklist)
Oldingi screenshotlar va repo tarixi sababli production deploydan oldin Render / Vercel Environment Variables da quyidagilarni almashtiring:
1. `ADMIN_PASSWORD_HASH` (yangi kuchli bcrypt hash) va `ADMIN_LOGIN`
2. `JWT_SECRET` (kamida 64 baytlik yangi tasodifiy satr)
3. `DATABASE_URL` paroli (Render PostgreSQL parol rotatsiyasi)
4. `GEMINI_API_KEY` (eski kalitni Google AI Studio’da revoke qiling; bolalar ilovasida esa `CHILD_SAFE_AI_PROVIDER_APPROVED` `true` bo‘lmaguncha ishlatilmaydi)
5. `CLICK_SECRET_KEY`, `PAYME_KEY`, Google Play RTDN/encryption kalitlari

### C. Google Play Console Hisobi ($25) Ochilgandan Keyingi Amallar (`BLOCKED`)
1. Play Console da `com.mathcityai.mathcity_ai` ni yaratish va `app-play-release.aab` ni **Internal Testing** ga yuklash.
2. Play App Signing upload kalitining `SHA-1` (`43:3D:D9:C8:...`) va Google Play signing `SHA-1` ni Google Cloud OAuth Client ga qo‘shish.
3. 4 ta obunani (`pro_monthly`, `pro_yearly`, `max_monthly`, `max_yearly`) + 7 kunlik 30% chegirma offerlarini sozlash, Service Account JSON + Pub/Sub RTDN ni Render envga kiritish.
4. Data Safety, Target Audience (`5–16` / Families Policy), Account Deletion URL (`https://mathcity-ai-api.onrender.com/account-deletion.html`), Privacy URL (`https://mathcity-ai-api.onrender.com/privacy.html`), hamda `support@mathcity.ai` pochtasini ulash.
5. Shaxsiy Play Developer hisobi bo‘lsa **kamida 12 ta tester bilan 14 kunlik Closed Testing** o‘tkazib Production ga yuborish.

---

## 8. Keyingi Qadam (Sizdan Kutilayotgan Ruxsat)

Agar hisobot ma’qul bo‘lsa, ayting:
1. **`mathcity-frontend`** (`feature/google-play-billing`) va **`mathcity-backend`** (`/tmp/mathcity-backend-work` -> `fix/audit-remediation` yoki `main`) branchlariga commit va `git push` qilishga ruxsat berasizmi?
2. Render va Vercel avtomatik deploy qilgach, production URL larda (`/privacy.html`, `/terms.html`, `/account-deletion.html`, `/admin`) yakuniy tutun testini (smoke check) o‘tkazaylikmi?
