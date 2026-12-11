# MathCity AI — Google Play Billing & Premium Payment System Yakuniy Hisoboti (`FINAL_REPORT.md`)

> **Muhim eslatma:** Hozircha Google Play Console akkaunti ochilmagan. Shu sababli real Google serverlari, Play Console, billing sinov xaridlar va haqiqiy UZS narx/to‘lov tasdiqlari qat’iy ravishda **`BLOCKED`** holatida belgilangan va soxtalashtirilmagan.
> **Git qoidasi:** Barcha o‘zgarishlar faqat lokal **`feature/google-play-billing-v2`** branchlarida saqlangan. Birorta ham push, main merge yoki production DB migratsiyasi bajarilmagan.

---

## 1. COMPLETED (Amalga oshirilgan ishlar)

### 1.1. Loyiha auditi va Billing Library tekshiruvi
- **Android package ID:** `com.mathcityai.mathcity_ai` saqlandi.
- **Billing Library versiyasi:** `in_app_purchase: 3.3.1` va `in_app_purchase_android: 0.5.5` (`com.android.billingclient:billing:9.1.0`) ishlatilayotgani tasdiqlandi.
- **Product va Base Plan identifikatorlari:** `mathcity_pro` (`monthly`, `yearly`), `mathcity_max` (`monthly`, `yearly`), taklif `new-user-30` (30% 7 kunlik chegirma) bilan to‘liq moslashtirildi.

### 1.2. Flutter arxitekturasi va UI/UX (`mathcity-frontend`)
- **`PlayBillingService` (`lib/core/billing/play_billing_service.dart`):**
  - UI’dan ajratilgan `StateNotifier` (`playBillingProvider`) hamda testlanadigan `PlayStoreGateway` va `PlayBillingBackendClient` interfeyslari yaratildi.
  - Ilova ishga tushganda erta `purchaseStream` ulanishi va `queryPastPurchases` orqali uzilib qolgan/acknowledge bo‘lmagan xaridlarni tiklash qo‘shildi (`lib/app/app.dart`).
  - Qat’iy tartib: avval backend `/subscriptions/google-play/verify` orqali tasdiqlash (exponential backoff retry + 15s/20s timeout bilan), shundan **keyin** `completePurchase` (acknowledge).
  - **Pro → Max Upgrade:** `ChangeSubscriptionParam(replacementMode: ReplacementMode.withTimeProration)` orqali eski obunani almashtirish.
  - Takroriy faol xarid (`PRO→PRO` / `MAX→MAX`) va `MAX→PRO` downgrade bloklandi.
  - Play build’da birorta ham narx hardcode qilinmaydi; narx kelmasa `"Narx hozir mavjud emas"` ko‘rsatiladi va xarid tugmasi o‘chiriladi.
  - Native **"Obunani boshqarish"** deep link (`MainActivity.kt` dagi `com.mathcityai.mathcity_ai/external_links` kanali orqali Google Play Subscriptions sahifasiga o‘tish) qo‘shildi.
  - Ilova ichida birorta ham bank karta raqami, CVC yoki amal qilish muddatini kiritish formasi mavjud emas.
- **`SubscriptionCheckoutSheet` (`lib/features/payment/widgets/subscription_checkout_sheet.dart`):**
  - Minimalistik, glassmorphic, Light/Dark mode va telefon/planshetga mos qayta dizayn qilindi.
  - Chegirmali birinchi to‘lov narxi VA keyingi avtomatik yangilanish narxi/sanasi xariddan oldin ko‘rsatiladi.
  - Avtomatik yangilanish va yuridik havolalar ko‘rsatiladi; mahsulot qaroriga ko‘ra to‘lov oynasidagi sariq ota-ona/vasiy ogohlantirish bloki olib tashlandi (*Families Policy / Target audience* Play Console'da to‘g‘ri tanlanishi kerak).
  - Yolgon shoshilinchlik taymerlari va manipulyativ elementlar yo‘q.
  - Play flavor’da Click/Payme UI va tashqi havolalar butunlay yashirilgan; eski qora to‘lov oynasi (`_showPaymentSheet` / `AddPaymentScreen`) barcha build’lardan olib tashlanib yagona `SubscriptionCheckoutSheet` ga ulandi (`Payme — Tez kunda` va `Click — Tez kunda` faqat non-Play UI’da disabled holatda ko‘rinadi).
  - Narx mavjud bo‘lmaganda sabablar `(a)–(d)` (`web/desktop`, `Play Billing mavjud emas`, `mahsulot topilmadi`, `tarmoq xatosi + Qayta urinish`) aniq ko‘rsatiladi; faqat `kDebugMode` da **Play Billing diagnostikasi** paneli (`getInstallSource`, so‘ralgan/topilgan ID va offer’lar) mavjud.
  - `ApiClient` faqat `play` flavor’da `X-App-Flavor: play` sarlavhasini yuboradi (Web/standalone CORS muammosisiz).
  - Hisobni o‘chirish oynasida (`SettingsScreen`) Google Play obunasi avtomatik bekor bo‘lmasligi haqida ogohlantirish qo‘shildi.
- **Rasmiy Play emblemasi eslatmasi:** Rasmiy Google Play emblemasi aktivi loyiha tarkibida yo‘qligi sababli brending qoidalarini buzmaslik uchun matnli belgi (`"Google Play orqali xavfsiz to‘lov"`) ishlatildi.

### 1.3. Backend va Database (`mathcity-backend`)
- **Prisma schema & additiv migratsiya (`prisma/migrations/20261209000000_play_billing_v2_fields/migration.sql`):**
  - `google_play_purchases` jadvaliga `auto_renewing` va `linked_purchase_token_hash` (indekslangan) ustunlari qo‘shildi (`ADD COLUMN IF NOT EXISTS`).
- **`GooglePlayBilling` & `GooglePlayClient`:**
  - `linkedPurchaseToken` orqali **Pro → Max** almashinuvida eski xarid atomik ravishda `SUBSCRIPTION_STATE_EXPIRED`, `autoRenewing: false` va `PURCHASE_REPLACED` hodisasi bilan yopiladi (muddatlar qo‘shilmaydi).
  - Barcha RTDN xabar turlari (`1..13, 20`: recovered, renewed, canceled, restarted, on hold, in grace period, paused, revoked, expired va h.k.) Google API’dan haqiqiy holatni qayta tekshirib yangilanadi.
  - Uzilib qolgan / qayta o‘rnatilgan xaridlarni `obfuscatedExternalAccountId` mos kelganda xavfsiz tiklash (`recover`).
  - 7 kunlik 30% chegirma server soati bo‘yicha tekshiriladi; muddati o‘tgan yoki takroriy `new-user-30` suiiste’moli `409 Conflict` bilan rad etiladi.
- **Play Flavor API himoyasi (`src/modules/payments/click.routes.ts`):**
  - `X-App-Flavor: play` (`platform`/`distribution: play|google_play`) sarlavhasi bilan kelgan `/create-order` va `/click/create-invoice` so‘rovlari `403 EXTERNAL_PAYMENT_BLOCKED_ON_PLAY` bilan rad etiladi (server-to-server Click/Payme webhook’lari saqlandi).

### 1.4. Admin Panel (`admin/index.html` + `admin.routes.ts` + `platformConfigStore.ts`)
- Sozlanadigan Google komissiyasi (standart **15%**, `0..50%` oralig‘ida) asosida **Taxminiy Google Play hisob-kitobi** (brutto, komissiya, taxminiy sof daromad, davrlar, holatlar va Pro/Max oylik/yillik bo‘linmasi) Click/Payme tushumidan alohida chiqarildi.
- Taxminiy hisob-kitob `"TAXMINIY (ilova narxlari asosida)"` yorlig‘i va ogohlantirish matni bilan belgilandi.
- **"Google bilan tasdiqlangan moliyaviy hisobot"** (`GET /api/admin/finance/google-play/reports`, RBAC himoyalangan) `BLOCKED` holatda ajratildi; soxta `"Kartaga pul chiqarish"` tugmasi qo‘shilmadi.

### 1.5. O‘zbekcha Hujjatlar (`/docs`)
- `docs/GOOGLE_PLAY_SETUP.md` (11 bosqichli Play Console qo‘llanma)
- `docs/PLAY_POLICY_AUDIT.md` (Payments Policy, Families Policy, Data Safety, Help ro‘yxati)
- `docs/PAYMENT_STATE_MACHINE.md` (Mermaid diagramma + RTDN jadvali)
- `docs/SECURITY_REPORT.md` (xavfsizlik tekshiruvlari va cheklovlar)

---

## 2. TESTED (Tekshirilgan buyruqlar va aniq natijalar)

| Tekshiruv | Buyruq | Natija |
|---|---|---|
| **Flutter Static Analysis** | `flutter analyze` | **PASS** — `No issues found!` |
| **Flutter Test Suite (To‘liq)** | `flutter test --reporter expanded` | **PASS** — **464/464 test o‘tdi** (baseline 455 + 9 ta yangi `test/play_billing_v2_test.dart` testi, 0 xato, 0 skipped) |
| **Play AAB Release Build** | `flutter build appbundle --release --flavor play` | **PASS** — `build/app/outputs/bundle/playRelease/app-play-release.aab` (78 MB, `CN=MathCity AI` release kaliti bilan imzolangan) |
| **Standalone APK Release Build** | `flutter build apk --release --flavor standalone` | **PASS** — `build/app/outputs/flutter-apk/app-standalone-release.apk` (81 MB / 84.6MB Gradle output, `apksigner` v2 verified `CN=MathCity AI`) |
| **Flutter Web Release Build** | `flutter build web --release` | **PASS** — `build/web` muvaffaqiyatli qurildi |
| **Backend TypeScript Build** | `npm run build` (`tsc`) | **PASS** — `0` kompilatsiya xatosi |
| **Backend Prisma Schema & Clean DB Migration** | `npx prisma validate`, `npx prisma migrate deploy`, `npx prisma migrate status`, `npx prisma migrate diff --exit-code` (izolyatsiyalangan PostgreSQL 18 bazada) | **PASS** — **21/21** migratsiya muvaffaqiyatli qo‘llandi, **`No difference detected.`** |
| **Backend Full Jest Suite (PostgreSQL 18 bilan)** | `DATABASE_URL=... BILLING_TEST_DATABASE_URL=... npx jest --runInBand --forceExit` | **PASS** — **50/50 suite**, **1291/1291 test o‘tdi**, **0 skipped**, **0 failed** |
| **Backend Production Dependencies Audit** | `npm audit --omit=dev` | **PASS** — `found 0 vulnerabilities` |
| **Secret Scanning (`lib/`, `admin/`, `test/`, `src/`, `tests/`)** | `grep` tekshiruvi | **PASS** — `CLEAN_NO_SECRETS` |

---

## 3. FAILED / MUAMMOLI HOLATLAR (Yangi vs Legacy DB)

- **Yangi kodlar va barcha avtomatik testlar (`464/464` Flutter, `50/50` / `1291/1291` Backend) bo‘yicha muvaffaqiyatsiz test: `0 ta`.**
- **Legacy Production Backup DB Upgrade Tekshiruvi (`~/.mathcity-backups/production/mathcity_ai_db_prod_20261206_185027.dump` nusxasida izolyatsiyalangan sinov):**
  - Mavjud **17 ta foydalanuvchi** saqlangan holda tekshirilganda `prisma migrate deploy` **`P3009`** xatosi bilan xavfsiz to‘xtadi: bazadagi `_prisma_migrations` jadvalida oldingi muvaffaqiyatsiz yozuv (`20261202150000_add_house_store_finance_card_bonuses`, `2026-12-05 08:52:40 UTC`) va `prisma migrate diff` bo‘yicha oldindan qolgan drift mavjud.
  - **Xulosa:** Yangi `20261209000000_play_billing_v2_fields` migratsiyasi 100% additiv (`ADD COLUMN IF NOT EXISTS`) va toza bazada bexato ishlaydi; ammo **production DB’ga migratsiya qilishdan avval** operator production jadval holatini tekshirib, `prisma migrate resolve` orqali eski `P3009` holatini xavfsiz hal qilishi shart. Production bazaga tegilmadi.

---

## 4. BLOCKED (Google Play Console mavjud emasligi sababli)

Quyidagi vazifalar haqiqiy Google Play Developer Console hisobi yo‘qligi sababli **tasdiqlanmagan (`BLOCKED`)**:
1. Haqiqiy Google Play xarid oynasi va real purchase flow (`launchBillingFlow`).
2. Real Google Play Developer API (`purchases.subscriptionsv2.get`) chaqiruvi.
3. Google Cloud Pub/Sub orqali haqiqiy RTDN OIDC webhook yetkazilishi.
4. License testers, Internal testing va Closed testing (12 tester, 14 kun).
5. Play Billing Lab yordamida real end-to-end sinovlar (xarid, grace, hold, cancel, refund, upgrade, restore).
6. Haqiqiy `new-user-30` developer-determined offer eligibility va Play Store’da ko‘rinishi.
7. Google Play Console’dagi UZS valyutasini qo‘llab-quvvatlash va bank payout sozlamalari (**TEKSHIRILMAGAN: Console ochilgach tasdiqlanadi**).
8. Cloud Storage’dan Google bilan tasdiqlangan earnings/sales CSV moliyaviy hisobotlarini avtomatik olish.
9. To‘liq yuridik tasdiqlangan ota-ona roziligi (*verifiable parental consent*) va yuridik ko‘rik (ilova ichida faqat UX/ogohlantirish darajasida amalga oshirildi).

---

## 5. Modified & Added Files

### Frontend (`mathcity-frontend` — `feature/google-play-billing-v2`)
- `lib/core/billing/play_billing_service.dart` (yangi)
- `lib/features/payment/widgets/subscription_checkout_sheet.dart` (yangi)
- `lib/app/app.dart` (o‘zgartirilgan)
- `lib/core/network/api_client.dart` (o‘zgartirilgan)
- `lib/features/pro_lessons/components/paywall_sheet.dart` (o‘zgartirilgan)
- `lib/features/settings/mathcity_pro_screen.dart` (o‘zgartirilgan)
- `lib/features/settings/settings_screen.dart` (o‘zgartirilgan)
- `android/app/src/main/kotlin/com/mathcityai/mathcity_ai/MainActivity.kt` (o‘zgartirilgan)
- `admin/index.html` (o‘zgartirilgan)
- `test/play_billing_v2_test.dart` (yangi)
- `docs/GOOGLE_PLAY_SETUP.md`, `docs/PLAY_POLICY_AUDIT.md`, `docs/PAYMENT_STATE_MACHINE.md`, `docs/SECURITY_REPORT.md` (yangi)
- `FINAL_REPORT.md` (yangi)

### Backend (`mathcity-backend` — `feature/google-play-billing-v2` ichida `/tmp/mathcity-backend-work`)
- `prisma/schema.prisma` (o‘zgartirilgan)
- `prisma/migrations/20261209000000_play_billing_v2_fields/migration.sql` (yangi)
- `src/billing/googlePlay.client.ts` (o‘zgartirilgan)
- `src/billing/googlePlay.billing.ts` (o‘zgartirilgan)
- `src/modules/payments/click.routes.ts` (o‘zgartirilgan)
- `src/modules/admin/platformConfigStore.ts` (o‘zgartirilgan)
- `src/modules/admin/admin.routes.ts` (o‘zgartirilgan)
- `tests/googlePlayBilling.test.ts` (o‘zgartirilgan)

---

## 6. Database Changes & Rollback Yo‘li

- **Migratsiya:** `prisma/migrations/20261209000000_play_billing_v2_fields/migration.sql`
  - `ALTER TABLE "google_play_purchases" ADD COLUMN IF NOT EXISTS "auto_renewing" BOOLEAN NOT NULL DEFAULT true;`
  - `ALTER TABLE "google_play_purchases" ADD COLUMN IF NOT EXISTS "linked_purchase_token_hash" TEXT;`
  - `CREATE INDEX IF NOT EXISTS "google_play_purchases_linked_purchase_token_hash_idx" ON "google_play_purchases"("linked_purchase_token_hash");`
- **Ta’siri:** Mavjud foydalanuvchi, dars, coin va to‘lov ma’lumotlariga zarar yetkazmaydi (100% additiv).
- **Rollback yo‘li:** Zarurat bo‘lsa indeks va faqat ushbu 2 ta ustunni olib tashlash (`DROP INDEX IF EXISTS ...`, `DROP COLUMN IF EXISTS ...`) orqali eski ma’lumotlarga tegmasdan orqaga qaytish mumkin.

---

## 7. Google Play Console Setup Checklist (Console ochilgandan keyingi ishlar)

1. Google Play Console akkauntini ro‘yxatdan o‘tkazish va shaxs/tashkilotni tasdiqlash (`$25`).
2. Payments profile va bank hisobini ulash, UZS valyuta shartlarini tasdiqlash.
3. `com.mathcityai.mathcity_ai` ilovasini yaratish va **Play App Signing** ni yoqish.
4. `mathcity_pro` va `mathcity_max` mahsulotlarini (`monthly` / `yearly` base plan + `new-user-30` offer) yaratish (`docs/GOOGLE_PLAY_SETUP.md` bo‘yicha).
5. Google Cloud Project ulash, **Google Play Android Developer API** ni yoqish va Service Account JSON yaratish.
6. Pub/Sub topic va OIDC himoyalangan Push Subscription (`/api/subscriptions/google-play/rtdn`) sozlash.
7. Render backend env o‘zgaruvchilarini (`GOOGLE_PLAY_*`) kiritish.
8. License testers, Internal testing va Closed testing (12 tester / 14 kun) o‘tkazish.
9. Play App Signing SHA-1 ni Google Cloud OAuth Client’ga qo‘shish (Google Sign-In uchun).
10. Play Billing Lab orqali end-to-end testlar (xarid, upgrade, grace, hold, cancel, refund, restore).

---

## 8. Commit Ro‘yxati va Branch Holati (Push Qilinmagan!)

### Frontend (`mathcity-frontend` — `feature/google-play-billing-v2`, asosiy branch `feature/google-play-billing` dan)
1. `d2561ace` — `feat(billing): extract PlayBillingService with early stream, Pro->Max replacement, and retry`
2. `f94d1111` — `feat(billing): integrate PlayBillingService into Play checkout sheet and paywalls`
3. `47b7e518` — `feat(admin): add estimated Play commission summary and BLOCKED Console CSV indicator`
4. `86579bd2` — `test(billing): add unit and widget tests for PlayBillingService and SubscriptionCheckoutSheet`
5. *(Hozirgi yakuniy hujjat commit’i)* — `docs(billing): add Uzbek Play Console guides, policy audit, and FINAL_REPORT.md`

### Backend (`/tmp/mathcity-backend-work` — `feature/google-play-billing-v2`, asosiy branch `fix/audit-remediation` dan)
1. `510ec3d` — `feat(prisma): add additive autoRenewing and linkedPurchaseTokenHash columns for Play Billing v2`
2. `cfe2e37` — `feat(billing): handle linkedPurchaseToken replacement, recovery, RTDN types, and Play-flavor block`
3. `3a849f1` — `feat(admin): separate estimated vs Google-verified Play metrics and add RBAC report stub`
4. `f7d2863` — `test(billing): cover Pro->Max replacement, lifecycle states, replay, recovery, and Play-flavor block`

> **Eslatma:** Frontend ham, Backend ham hali GitHub’ga **push qilinmagan** (`git push` faqat sizning alohida ruxsatingizdan keyin bajariladi).
