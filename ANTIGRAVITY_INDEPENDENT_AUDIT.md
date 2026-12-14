# MathCity AI — Mustaqil To‘liq Tizim Auditi (Independent Full System Audit)

**Audit sanasi:** 2026-12-06  
**Auditor roli:** Senior Software, QA, Security & DevOps Engineer (Mustaqil tekshiruv)  
**Tekshirilgan repo va branch:** `https://github.com/antigrativyuchun-netizen/mathcity-frontend` (`feature/google-play-billing`, `HEAD = c7870715c2e697cfe5b46b12399bbff94c1d503d`)  
**Backend audit manbasi:** `local/backup-google-play-billing-18781426` (`18781426c24e60617904c4724f5a1005e6174d22`) alohida vaqtinchalik Git worktree va izolyatsiyalangan PostgreSQL 18 test bazasi orqali  
**Cheklovlarga rioya:** Mavjud manba kodlari o‘zgartirilmadi, GitHub’ga push qilinmadi, `main` branchga merge qilinmadi, production DB va serverga o‘zgartirish kiritilmadi, taqiqlangan (`nematov212-svg`) hisobiga o‘tilmadi.

---

## Qisqa Xulosa (Executive Verdict)

| Yakuniy Savol | Javob | Asosiy Sabab |
|---|---|---|
| **1. Google Play Console ($25) hisobini ochishga tayyormi?** | **HA (Hisob ochish mumkin)** | Developer hisobini ochish, shaxsni tasdiqlash, Payments Profile va O‘zbekistondan USD payout sozlash ilova tayyorligiga bog‘liq emas va shu bosqichda boshlanishi shart (chunki keyingi bosqichlar `service account`, `ProductDetails` va 14 kunlik yopiq test hisobga bog‘liq). |
| **2. MathCity AI texnik jihatdan tayyormi?** | **QISMAN (PARTIAL — ~59%)** | Core ta’lim funksiyalari, API, Click/Payme/Play Billing backend mantiqi va avtotestlar (`451` Flutter, `49/49` Backend DB bilan) kuchli. Lekin AAB/APK signing fayllari eski `frontend/android/` papkasida qolib ketgan (`FAIL`), Play flavor ichida `/payment/add` orqali Click chiqishi mumkin (`P0`), Admin HTML va `mathcity-backend` remote hali yangilanmagan (`P1`), Prisma migration’larda 9 ta jadval drifti bor (`P1`). |
| **3. Google Play Marketga chiqarishga tayyormi?** | **YO‘Q (BLOCKED / FAIL)** | **P0 to‘siqlar:** (1) Play buildda AI Ustoz tavsiyasi Click Business (`/payment/add`) sahifasini ochishi mumkin; (2) Bolalar (16 yoshgacha) uchun ilovada **Gemini Developer API (`generativelanguage.googleapis.com`)** ishlatilgan (Google AI Studio shartlari <18 foydalanuvchiga taqiqlaydi); (3) Release AAB imzolanmaydi (`key.properties`/`mathcity-release.jks` `./android/` da yo‘q); (4) Verifiable parental consent va to‘liq account deletion (`AiQueryLog`, tashqi storage) yo‘q; (5) Production `/terms.html` va `/account-deletion.html` hali SPA fallback qaytarmoqda; (6) Play Console’da 12 tester / 14 kunlik Closed Testing hali o‘tilmagan. |
| **4. Haqiqiy pul orqali obuna sotishga tayyormi?** | **YO‘Q (BLOCKED / FAIL)** | Google Play uchun AAB imzo, Play Console mahsulotlari/offerlari, Service Account, RTDN/PubSub sozlanmagan va real xarid sinovi qilinmagan. Click/Payme uchun esa yangi billing kodlari `antigrativyuchun-netizen/mathcity-backend` (Render) ga hali chiqarilmagan va merchant kalitlari/sandbox sinovi tasdiqlanmagan. |

---

## 1. GitHub Xavfsizligi va Commitlar Tekshiruvi

| Tekshiruv | Holat | Dalil (Terminal / Git natijasi) |
|---|---|---|
| Faol GitHub hisobi | **PASS** | `gh api user --jq .login` -> `antigrativyuchun-netizen` (taqiqlangan `nematov212-svg` faol emas). |
| Origin fetch & push URL | **PASS** | `git remote get-url origin` va `--push origin` -> `https://github.com/antigrativyuchun-netizen/mathcity-frontend.git`. |
| Joriy branch va HEAD SHA | **PASS** | `feature/google-play-billing`, local `HEAD` = `c7870715c2e697cfe5b46b12399bbff94c1d503d`, remote `origin/feature/google-play-billing` = `c7870715c2e697cfe5b46b12399bbff94c1d503d` (mos). |
| Copilot commitlari (`2c84308e`, `c7870715`) | **PASS** | `git show --stat 2c84308e` -> 41 ta frontend/legal/test fayli; `c7870715` -> `FINAL_PRODUCTION_REPORT.md` (25 qator). |
| `origin/main` tarixi saqlanganmi? | **PASS** | `git ls-remote --heads origin` -> `refs/heads/main` = `d29f26424ea3cf30d7d94f9ce8a6d799f6b53226` (ustidan yozilmagan). |
| Frontend daraxti to‘liqligi (`18781426:frontend` vs `HEAD`) | **PASS** | Python `git ls-tree` solishtiruvi: `18781426:frontend/` da bor bo‘lib `HEAD` da yo‘q fayllar soni = **0**, farqli fayllar soni = **0**. `HEAD` da faqat `FINAL_PRODUCTION_REPORT.md` + `admin/` (6 ta fayl, `origin/main` dan) qo‘shimcha bor. |
| Backend kodlari frontend repoga tushmaganmi? | **PASS** | `git log --stat origin/main..feature/google-play-billing --name-only`: `backend/` dan birorta ham fayl commit qilinmagan. |
| **Admin panel HTML sinxronizatsiyasi** | **FAIL (P1)** | `git diff --stat 18781426:backend/public/admin/index.html HEAD:admin/index.html` -> **18 insertions, 298 deletions**. `HEAD:admin/index.html` da Click/Payme billing va Google Play verified subscriptions bo‘limlari (`#billingRevenueToday`, `/api/admin/finance/billing`) mavjud emas — Copilot faqat Flutter fayllarini ko‘chirib, `admin/index.html` ni eski `origin/main` (`d29f2642`) holatida qoldirgan. |
| **Backend remote sinxronizatsiyasi** | **FAIL (P1)** | `gh api repos/antigrativyuchun-netizen/mathcity-backend/commits?per_page=3` -> `main` hali `b01aee0` da (`18781426` dagi Click/Payme/Google Play billing backend kodlari `mathcity-backend` ga yuklanmagan). |
| Git tarixida maxfiy kalitlar | **PASS (Shartli)** | `git log --all --name-only -- "*.env" "*.pem" "*.p8" "*.p12" "*.jks" "*.keystore" "*service-account*"` bo‘sh; `AIzaSy` faqat `.env.example` placeholderida va `GOOGLE_CLIENT_ID` esa public OAuth Web Client ID (`72e47745`, `app_config.dart`). **Eslatma:** oldingi boshqa repo va Render UI screenshotda ko‘ringan barcha eski secretlarni (masalan, admin parol, `JWT_SECRET`) baribir almashtirish shart. |

---

## 2. Loyihaning Lokal Strukturasi Auditi

| Tekshiruv | Holat | Dalil |
|---|---|---|
| `local/backup-google-play-billing-18781426` backup | **PASS** | Mavjud (`18781426`), barcha backend, prisma, docs, scripts va frontend to‘liq saqlangan. |
| Hozirgi ishchi papka holati (`git status`) | **PARTIAL (P2)** | Ishchi papkada untracked `backend/`, `frontend/`, `MathCity-AI.apk`, `.netlify/`, `.vscode/` mavjud. **Muhim:** diskdagi untracked `backend/` eski (`src/billing` yo‘q!), yangi billing backend faqat `18781426` branchida turibdi. |
| Keystore va signing fayllari joylashuvi | **FAIL (P0)** | `frontend/android/app/mathcity-release.jks` (`2.7K`), `frontend/android/app/debug.keystore` (`2.6K`) va `frontend/android/key.properties` (`115B`) eski untracked `frontend/android/` papkasida qolib ketgan; joriy branchning `./android/` papkasida **yo‘q**. |
| Dirty test fayli (`test/ai_tutor_rag_vision_feedback_test.dart`) | **FAIL (P2)** | Audit davomida `15:34:46` da fayl o‘zgargan (`'AI Ustoz • O‘smirlar'` -> ``'AI Ustoz • O`smirlar'``), natijada ushbu 1 test hozirgi ishchi papkada yiqilmoqda (`HEAD c7870715` da esa o‘tgan edi). |

---

## 3. Barcha Flutter Funksiyalari Auditi (Kod + Test + API Aloqasi)

*Izoh: Real Android/iOS qurilmada qo‘lda kliklab sinov o‘tkazilmadi; baho haqiqiy Dart kodi, API endpoint ulanishi va `flutter test` natijalariga asoslangan.*

| # | Funksiya | Holat | Kod / API / Test Dalili |
|---|---|---|---|
| 1 | **Splash Screen** | **PASS** | `lib/features/splash/splash_screen.dart` (167 qator): cached profilni yuklaydi, `AuthService.warmUpBackend()`, `restoreSession()` (`3.5s` timeout), `profileCompleted` tekshiradi. |
| 2 | **Onboarding** | **PASS** | `lib/features/onboarding/welcome_screen.dart` (154 qator), `intro_screen.dart` (1287 qator), `onboarding_v2_test.dart` da sinovdan o‘tgan. |
| 3 | **Login** | **PASS** | `lib/features/auth/login_screen.dart`: email/username/parol, `/auth/login`, `Privacy Policy` va `Terms` havolalari ulangan (`auth_flow_test.dart`). |
| 4 | **Registratsiya** | **PASS** | `lib/features/auth/register_screen.dart`: live `/users/check-username`, parol, tug‘ilgan sana, `/auth/register`, `Privacy/Terms` havolalari bor. |
| 5 | **Google Sign-In** | **PARTIAL** | `lib/core/auth/auth_service.dart` + `google_sign_in` (`6.3.0`) + `POST /api/auth/google` mavjud; web GIS button testda o‘tgan. Lekin Android SHA-1/SHA-256 (`mathcity-release.jks`) yangi Google Play Console app signing key bilan mosligi real qurilmada tasdiqlanmagan (`NOT TESTED` on device). |
| 6 | **Apple Sign-In** | **FAIL (P2)** | `pubspec.yaml:50` da `sign_in_with_apple: ^8.2.0` bor, ammo `cfd2d1d0` commitda Apple Sign-In tugmasi UI dan olib tashlangan (`grep lib/features/auth/` = 0 natija). |
| 7 | **Yosh chegarasi** | **PARTIAL (P1)** | `complete_profile_screen.dart:658` UI da `age < 5 || age > 100` ogohlantiradi, `age < 13` da esa faqat ota-ona maslahat oynasini chiqaradi (verifiable parental consent yo‘q). Backend `src/utils/age.ts:28-36` barcha yoshlarni `eligible: true, mode: 'KIDS'` deb o‘tkazadi. |
| 8 | **Profil** | **PASS** | `lib/features/profile/profile_screen.dart` (3253 qator): avatar yuklash, username nusxalash, obuna badge, tema tanlash, qo‘llab-quvvatlashga o‘tish (`profile_768/1280` goldenlar o‘tdi). |
| 9 | **Darslar** | **PASS** | `lib/features/lessons/lessons_screen.dart` (982 qator), `module_lessons_screen.dart` (1328 qator), 1-2 sinf modullari (`grade1_part3`, `part4`, `grade2_part1`, `part2`) testda tasdiqlangan. |
| 10 | **Darsni boshlash** | **PASS** | `lib/features/lessons/lesson_reader_screen.dart` (3133 qator): 5 bosqichli dars, step navigation, test lock dialogi (`grade2_part2_and_test_lock_test.dart`). |
| 11 | **Matematika testlari** | **PASS** | `lib/features/practice/exercise_screen.dart` (1509 qator) + `lesson_reader_screen.dart`: `/exercises` va `/lessons/:id/test/submit` API bilan bog‘langan, `mathEngine` va `gradeTestAnswers` testlari o‘tgan. |
| 12 | **Test natijalari** | **PASS** | `test_result_widgets.dart` va `grade2_part2_and_test_lock_test.dart:174-193`: aniq `3` to‘g‘ri / `0` noto‘g‘ri ko‘rsatkichlari tekshirildi (`PASS`). |
| 13 | **Coin tizimi** | **PASS** | `student_provider.dart`, `coin_badge.dart`, backend `/api/coins` + `CoinWallet` Prisma modeli (`centralized_coins_leaderboard.test.ts` o‘tgan). |
| 14 | **Mening shahrim** | **PASS** | `lib/features/city/city_screen.dart` (1087 qator), `isometric_city_widget.dart`, backend `/api/city` bilan bog‘langan. |
| 15 | **Uy va do‘kon tizimi** | **PASS** | `lib/features/games/house_building_screen.dart` (1173 qator) + backend `house_store_items` va `/api/games` (`houseStoreAndFinance.test.ts` o‘tgan). |
| 16 | **O‘yinlar** | **PARTIAL** | `games_hub_screen.dart` (776 qator), `drift_car_game_screen.dart`, `fraction_battle_game_screen.dart` va mini-o‘yinlar API ga ulangan va widget testlari o‘tgan; lekin `game_cars`/`game_drift_scores` jadvallari Prisma migration tarixida yo‘q (`server.ts` da ham yaratilmaydi — faqat memory/seed xavfi). |
| 17 | **AI Ustoz** | **PARTIAL (P0/P1)** | `ziyo_tutor_screen.dart`, `teen_ziyo_tutor_screen.dart`, `ai.routes.ts` (RAG + offline `MathUnderstandingEngine` + Gemini 1.5 Flash) ishlaydi. **Biroq** Gemini Developer API 18+ cheklovi (`P0`) va `Test/Dirty` fayl muammosi (`P2`) bor; Chat ichidagi `"Pro"` action chipi `/payment/add` ni ochadi (`P0`). |
| 18 | **Kamera orqali misol yechish** | **PARTIAL** | `ImagePicker` + `/api/ai/chat/image` & `/solve-image` kodi mavjud (`ai_tutor_rag_vision_feedback_test.dart` da ikon tekshirilgan; lekin haqiqiy kamera/OCR sifat sinovi `NOT TESTED`). |
| 19 | **Ovozli savol berish** | **PARTIAL** | `record` (`7.2.0`), `speech_to_text` (`7.5.0`) + `/api/ai/voice` kodi va backend testlari (`voiceAndKnowledgeAi.test.ts`) bor; real mikrofon qurilmada `NOT TESTED`. |
| 20 | **AI suhbatlar tarixi** | **PASS** | Backend `ai_conversations` / `ai_messages` Prisma modellari va `/api/ai/conversations` API ulangan (`persistentDataAndAiVoiceImage.test.ts` o‘tgan). |
| 21 | **Pro va Max tariflari** | **PARTIAL (P0/P1)** | `mathcity_pro_screen.dart` (3742 qator) da Pro (`29 000` / `348 000`) va Max (`56 000` / `672 000`) hamda 7 kunlik 30% chegirma ishlaydi; **ammo** Play flavor bo‘shliqlari (`/payment/add`, qat’iy `UZS` narx taqqoslashi) va real Play Store `ProductDetails` sinovi tugallanmagan. |
| 22 | **Sozlamalar** | **PASS** | `settings_screen.dart` (1925 qator): tema, tovush, animatsiya, kunlik eslatma, ma’lumot eksporti, hisobni o‘chirish, legal havolalar `/api/settings` ga ulangan. |
| 23 | **Support** | **PARTIAL** | `support_screen.dart` (3260 qator): matn, rasm, ovozli xabar (`/support/upload-audio`), WebSocket `/ws`. **Eslatma:** Backend `support_messages` ovozli MIME fixlari `18781426` da bor, ammo Vercel `admin/index.html` bilan render backend bir xil versiyada bo‘lishi kerak. |
| 24 | **Hisobni o‘chirish** | **PARTIAL (P1)** | UI (`settings_screen.dart:610`) va API (`DELETE /api/settings/account`, `DELETE /api/me`) ishlaydi (`user.delete` cascade). **Kamchilik:** `AiQueryLog`, `PaymentRecord` (`payments`) va tashqi cloud storage (R2/S3/Supabase/Cloudinary) fayllari hisob o‘chirilganda avtomatik tozalanmaydi (`DATA_SAFETY_REPORT.md` ham buni tan olgan). |
| 25 | **Privacy Policy** | **FAIL (P1)** | Flutter `PrivacyPolicyScreen` va `web/privacy.html` bor, lekin `web/privacy.html` faqat o‘zbekcha, production `/privacy.html` esa eski fayl; `complete_profile_screen.dart:702` da esa tasdiqlanmagan *"bolalar xavfsizligi... to‘liq rioya qiladi"* kafolati saqlanib qolgan. |
| 26 | **Terms of Service** | **FAIL (P1)** | `TermsOfServiceScreen` (UZ/RU/EN) va `web/terms.html` bor (`legal_documents_test.dart` o‘tdi), lekin matn o‘zini *"yuridik ko‘rikdan o‘tmagan loyiha"* deb ataydi, majburiy rozilik oqimi yo‘q, va production `https://mathcity-ai-api.onrender.com/terms.html` hali Flutter `index.html` fallback qaytarmoqda. |
| 27 | **Dark Mode** | **PARTIAL** | `AppTheme.darkTheme` (`app_theme.dart`) va `SettingsScreen` almashtirgichi bor; biroq `MathCityProScreen` doimiy qorong‘i gradientda, `TariflarScreen` esa oq (`AppColors.kidsBackground`) fonda qattiq yozilgan. |
| 28 | **Light Mode** | **PASS** | Barcha asosiy ekranlar (`responsive_phone_golden_test`, `responsive_tablet_desktop_matrix_test`) `AppTheme.lightTheme` da overflowsiz render bo‘ladi. |
| 29 | **Telefon, planshet, kompyuter dizayni** | **PASS** | `360`, `390`, `430` (phone goldens), `768`, `834`, `834x600`, `1024`, `1280`, `1440`, `1920` px testlar (`responsive_phone_golden_test.dart`, `responsive_tablet_desktop_matrix_test.dart`, `multi_resolution_test.dart`) overflowsiz `PASS`. |

---

## 4. Flutter Testlari Mustaqil Tekshiruvi

- **`flutter doctor -v`:** **PARTIAL** — Flutter `3.47.3`, Dart `3.13.3`, Android SDK `36.0.0`, Temurin JDK `17.0.20.1`, Chrome `158` hammasi `[✓]`. Faqat Xcode `[!]` to‘liq emas (iOS/macOS build uchun to‘liq Xcode kerak; Android va Web uchun to‘sqinlik yo‘q).
- **`flutter pub get`:** **PASS** — barcha paketlar yuklandi (`44` ta paketda yangiroq versiya bor, majburiy constraint ziddiyati yo‘q).
- **`flutter analyze`:** **PASS** — `No issues found! (ran in 5.5s)`.
- **`flutter test --reporter compact`:**
  - `HEAD (c7870715)` commit holatida: **`451` ta test mavjud, `451` tasi o‘tdi, `0` ta yiqildi, `0` ta skip (`All tests passed!` 14s da)**.
  - **Hozirgi ishchi papkada qo‘shimcha topilma:** `test/ai_tutor_rag_vision_feedback_test.dart:24` (`15:34:46` dagi tahrir) alohida tekshirilganda **1 ta test yiqildi** (`Expected: "AI Ustoz • O`smirlar", Actual: found 0` — chunki UI `'O‘smirlar'` ishlatadi).
- **Test sifatini tekshirish:**
  - Oldingi testlar o‘chirilmagan (`git diff main:frontend/test HEAD:test`: faqat 15 fayl tahrir/qo‘shish, 0 o‘chirish, `skip:` = **0**).
  - **O‘zgartirilgan 5 ta golden (`login_768.png`, `pro_768.png`, `pro_1280.png`, `profile_768.png`, `profile_1280.png`):** Tasvirlar `read_file` bilan ko‘zdan kechirildi — vizual xato yashirilmagan (`login` ga `Foydalanish shartlari` havolasi, `profile` ga username nusxalash tugmasi, `pro` ga yangi `348 000` narxi tushgani uchun yangilangan).
  - **Responsive kengliklar:** `360, 390, 430` (golden + geometry), `768, 1280` (wide golden), `768, 834, 834x600, 1024, 1280, 1440, 1920` (overflow va desktop sidebar/panel testlari) barchasi **PASS**.
  - **Mini-test natijasi assertion:** `test/grade2_part2_and_test_lock_test.dart:174-193` da `To‘g‘ri javob` = `'3'` va `Noto‘g‘ri javob` = `'0'` aniq assertionlari saqlangan (**PASS**).

---

## 5. Backend Auditi (`18781426` Worktree)

| Buyruq / Tekshiruv | Holat | Haqiqiy Natija |
|---|---|---|
| `npm ci` | **PASS** | 464 paket o‘rnatildi (`21` ta zaiflik: 19 moderate, 1 high, 1 critical). |
| `npm run build` (`tsc`) | **PASS** | 0 ta TypeScript xatosi. |
| `npx jest` (DB env siz — default run) | **PARTIAL** | **48 passed, 1 skipped (49 total); 1278 passed, 6 skipped (1284 total)**. Copilotning *"0 skipped / hammasi o‘tdi"* hisoboti faqat `BILLING_TEST_DATABASE_URL` berilgan holatga tegishli! |
| `npx jest` (`BILLING_TEST_DATABASE_URL` + Postgres 18 bilan) | **PASS (Shartli)** | **49 / 49 suite, 1284 / 1284 test o‘tdi** (`billingPersistence.test.ts` va `googlePlayBilling.test.ts` real PostgreSQL serializable tranzaksiyalari bilan). **Zaiflik:** `tests/leaderboardContestAndAnnouncements.test.ts:70,120` da 2 ta test `beforeAll` muvaffaqiyatsiz bo‘lsa `console.warn('Skipping: ...')` bilan jim `PASS` qaytaradi. |
| Auth, Google Auth, JWT, Rate Limit, Admin Auth, Isolation | **PARTIAL** | Student/Admin token izolyatsiyasi (`adminAuth`), User IDOR (`securityAndIsolation.test.ts`, `userDataIsolation.test.ts`), Coin/Lesson/AI/Billing testlari o‘tgan. **Muammo:** `auth.routes.ts:694` dagi `/api/auth/refresh` muddati o‘tgan access tokenni `ignoreExpiration: true` bilan yangilaydi (`P1`); `rateLimit.ts` in-memory bo‘lib server qayta ishga tushganda nolga tushadi (`P1`). |

---

## 6. PostgreSQL va Prisma Migration Auditi (Izolyatsiyalangan Postgres 18)

| Tekshiruv | Holat | Haqiqiy Natija |
|---|---|---|
| `npx prisma validate` (DB URL bilan) | **PASS** | `The schema at prisma/schema.prisma is valid`. (DB URL siz `P1012` beradi). |
| Bo‘sh bazaga `npx prisma migrate deploy` | **PASS** | Barcha **18 ta migration** xatosiz qo‘llandi, `npx prisma migrate status` -> `Database schema is up to date!`. |
| `payments` va `announcements` migration xatosi | **PASS** | `20261120000000_ensure_legacy_finance_tables/migration.sql` `CREATE TABLE IF NOT EXISTS "payments"` va `"announcements"` yaratib oldingi xatoni tuzatgan. |
| Mavjud bazadan yangilash (ma’lumot saqlanishi) | **PASS** | `mathcity_audit_upgrade` bazasiga 16-migrationdan keyin `users`, `payments`, `announcements` ga test yozuvlari kiritilib, `20261205180730` va `20261205200000` qo‘llandi: `users_kept=1, payments_kept=1, announcements_kept=1, plans_seeded=4, old_user_discount_eligible=false` — mavjud ma’lumotlar saqlandi. |
| Foreign key va indekslar | **PASS** | `pg_constraint` tekshiruvi: `google_play_purchases`, `google_play_purchase_intents`, `google_play_events`, `payment_transactions`, `payment_events`, `subscription_history`, `user_discounts` barcha FK va `UNIQUE` indekslari to‘g‘ri yaratilgan. |
| **Schema Drift (`npx prisma migrate diff`)** | **FAIL (P1)** | Migrationlar yaratgan DB bilan `prisma/schema.prisma` solishtirilganda **exit code 2 (DRIFT!)** chiqdi: 9 ta jadval (`modules`, `game_cars`, `user_game_cars`, `game_drift_scores`, `daily_activities`, `rag_knowledge_docs`, `rag_knowledge_chunks`, `ai_query_logs`, `platform_configs`), `CoinTransactionType.CAR_PURCHASE / CAR_REPAIR` enumlari, `lessons` (12 ustun) va `questions` (4 ustun) **migration tarixida yo‘q**. Bulardan 5 tasini `server.ts` runtime’da `CREATE TABLE IF NOT EXISTS` bilan yaratadi, qolgan 5 tasi (`modules`, `game_cars`, `user_game_cars`, `game_drift_scores`, `daily_activities`) esa na migrationda, na `server.ts` da yaratiladi! |
| **Google Play migration rollback** | **FAIL (P2)** | `20261205200000_google_play_billing` uchun `down.sql` / avtomatik rollback skripti mavjud emas (`docs/BILLING_SETUP.md:88` da ham tasdiqlangan). |

---

## 7. Google Play Billing To‘liq Auditi

### Tariflar va Chegirma Tekshiruvi
- **Jadval narxlari:** `pricing.service.ts:28-33` va `20261205180730` migration (`pro_monthly=29000`, `pro_yearly=348000`, `max_monthly=56000`, `max_yearly=672000`) hamda 30% chegirma (`calculateDiscount`: `20300 / 243600 / 39200 / 470400`) **PASS**.
- **7 kunlik chegirma va soat o‘zgartirish himoyasi:** Backend `user_discounts` (`discountStartedAt`, `discountExpiresAt` = +168 soat, `discountEligible`) server UTC vaqti bilan tekshiradi (`pricing.service.ts:121-130`); Flutter `pricing_model.dart:112` `authoritativeNow = DateTime.now().add(serverOffset)` ishlatadi — telefonda soatni orqaga surish server chegirmasini uzaytirmaydi (**PASS**).

### Billing Holatlari (`googlePlay.billing.ts`, `googlePlay.routes.ts`, `mathcity_pro_screen.dart`)
| Holat | Kod Holati | Real Play Sinovi | Izoh |
|---|---|---|---|
| Purchase verification | **PASS (kod/mock)** | **BLOCKED** | Server `subscriptionsv2` API orqali tekshiradi, clientga ishonmaydi (`POST /subscriptions/purchase` = `410`). |
| Acknowledgement | **PASS (kod/mock)** | **BLOCKED** | Backend `:acknowledge` chaqiradi + `ACKNOWLEDGEMENT_FAILED` event yozadi + reconciliation job qayta urinadi; Flutter `completePurchase()` chaqiradi. |
| Restore Purchases | **PASS (kod/mock)** | **BLOCKED** | `mathcity_pro_screen.dart:366` `restorePurchases(applicationUserName)` -> `purchaseStream` -> `/verify`; `/google-play/restore` ham bor. |
| Pending payment | **PASS (kod)** | **BLOCKED** | `PurchaseStatus.pending` da obuna ochilmaydi, kutish xabari chiqadi. |
| Renewal / Grace period / Account hold / Canceled / Refund / Revocation / Expiration | **PASS (kod/mock)** | **BLOCKED** | `ENTITLED_STATES = {ACTIVE, IN_GRACE_PERIOD, CANCELED}` (`googlePlay.billing.ts:26-30`); Account Hold, Expired, Revoked bo‘lganda `resolveCandidates` foydalanuvchini `FREE` ga tushiradi. |
| RTDN & Pub/Sub | **PASS (kod/mock)** | **BLOCKED** | `/subscriptions/google-play/rtdn` Google Pub/Sub OIDC Bearer tokenni `verifyPubsubToken` bilan tekshiradi, `messageId` unique idempotency saqlaydi. |
| Token isolation / Duplicate / Race condition / Idempotency | **PASS (kod+Postgres test)** | **BLOCKED** | `token_hash` unique (`409` boshqa hisobga bog‘lashga), `SELECT ... FOR UPDATE` + `Serializable` tranzaksiya + P2034 retry (`googlePlayBilling.test.ts` Postgres’da o‘tdi). |
| **ProductDetails & Narx mosligi (XATO!)** | **FAIL (P1)** | **BLOCKED** | `mathcity_pro_screen.dart:295-302` da `product.currencyCode != 'UZS' || (product.rawPrice - expectedPrice).abs() >= 0.01` sharti qo‘yilgan. Agar Google Play foydalanuvchiga narxni USD da yoki soliq/kurs farqi bilan qaytarsa, xaridni **majburan bloklaydi**! |
| **Dinamik Google Play narxlari UI da** | **PARTIAL (P2)** | **BLOCKED** | Asosiy kartalarda `PricingProvider` (UZS) ko‘rsatiladi; `ProductDetails.price` faqat xarid tasdiqlash dialogida (`mathcity_pro_screen.dart:308`) chiqadi. |
| **1 oylik bepul sinov (Play Trial Offer)** | **PARTIAL (P2)** | **NOT TESTED** | Ilovadagi 30 kunlik lokal bepul rejim backend `FREE_TRIAL_ACTIVE` hisoblanadi; Play Store introductory free-trial offer bilan alohida integratsiya va muddat boshqaruvi (`offerId` bitta qiymat bilan cheklangan) qilinmagan. |
| **To‘lovsiz PRO/MAX olish imkonsizligi** | **PASS** | — | `POST /subscriptions/purchase` `410 Gone` qaytaradi; to‘lovsiz faqat `FREE` qoladi. |

---

## 8. Click / Payme Integratsiyasi va Play vs Standalone Ajratilishi

| Tekshiruv | Holat | Dalil |
|---|---|---|
| Username lookup / Tarif / Narx / 7 kun chegirma | **PASS (Mock/DB test)** | `/payments/username-lookup` (rate limit 10/min), server narxi `getAuthoritativeBillingPrice` orqali. |
| Click & Payme imzo va webhook himoyasi | **PASS (Mock/DB test)** | Click Prepare/Complete MD5 (`timingSafeEqual`) + `merchant_user_id` + `service_id`; Payme Basic Auth `Paycom:<key>` (`timingSafeEqual`) + `CreateTransaction` / `PerformTransaction` / `CancelTransaction` / `GetStatement`; `confirm-order` to‘lovsiz aktivatsiya qilmaydi. |
| Real merchant sandbox / Haqiqiy to‘lov | **BLOCKED / NOT TESTED** | Merchant kalitlari va `antigrativyuchun-netizen/mathcity-backend` deployi mavjud emas; haqiqiy pul ishlatilmadi. |
| **CRITICAL POLICY BUG: Play flavorda tashqi to‘lov!** | **FAIL (P0)** | `mathcity_pro_screen.dart` o‘zi `_isGooglePlayBuild` ni tekshiradi (`play_standalone_flavor_test.dart` o‘tgan). **BIROQ** `lib/features/ai_teacher/ziyo_tutor_screen.dart:2498-2499` (`if (act.contains('Pro')) context.push('/payment/add');`) va `lib/app/router.dart:339` to‘g‘ridan-to‘g‘ri **`AddPaymentScreen`** (`Click Business` tashqi to‘lovi!) ga olib boradi va `AddPaymentScreen` (`add_payment_screen.dart`) da `appFlavor == 'play'` tekshiruvi **umuman yo‘q**! Xuddi shunday `tariflar_screen.dart:23` ham `/payment/add` ga chiqadi. Bu **Google Play Payments Policy** ni buzadi va ilova reviewdan **rad etilishiga (rejection)** olib keladi. |

---

## 9. Admin Panel Auditi

| Tekshiruv | Holat | Dalil |
|---|---|---|
| Oddiy foydalanuvchi admin API ga kira oladimi? | **PASS** | `admin.routes.ts:102-115`: faqat `SUPER_ADMIN` / `ADMIN` roli o‘tadi, student JWT token `403` qaytaradi. |
| Asosiy tahlil, O‘quvchilar, Savollar, Darslar, Support, Ads | **PASS (Backend)** | `admin.routes.ts` da mavjud va `adminPanelManagement.test.ts` / `adminLessonCrudAndBlock.test.ts` o‘tgan. |
| **Moliya va Billing bo‘limi sinxronligi** | **FAIL (P1)** | `18781426:backend/src/modules/admin/admin.routes.ts:2322-2616` dagi `GET /api/admin/finance/billing` (Click/Payme va Google Play daromad/obunalarini real PostgreSQL’dan o‘qiydi) **yaxshi yozilgan**, LEKIN (1) Vercel’ga ulangan `HEAD:admin/index.html` da bu UI bo‘limi (`-298` qator) **tushib qolgan**; (2) Render’ga ulangan `mathcity-backend` remote (`b01aee0`) ham hali eski kodda. |
| Hardcoded / demo ma’lumotlar | **PARTIAL (P2)** | `paymentStore.ts:145-173` constructorida DB bo‘lmasa boshlang‘ich hardcoded `ownerCard` (`4916 •••• •••• 7821`) va 1 ta `payout-init-001` (`0 so‘m`) yozuvi qolgan (`finance/summary` DB yo‘q paytda shuni ishlatadi). |

---

## 10. Terms of Service, Privacy Policy va Veb Sahifalar

| Tekshiruv | Holat | Haqiqiy Natija |
|---|---|---|
| Flutterda sahifalar va navigatsiya | **PASS** | `/privacy-policy` va `/terms` `login_screen.dart`, `register_screen.dart`, `settings_screen.dart`, `mathcity_pro_screen.dart` dan ochiladi; `TermsOfServiceScreen` UZ/RU/EN ishlaydi (`legal_documents_test.dart` o‘tgan). |
| `web/privacy.html`, `web/terms.html`, `web/account-deletion.html` lokal web buildda | **PASS** | `flutter build web --release` (`build/web/` ichida `4.7K`, `9.5K`, `2.2K` fayllar mavjud). |
| **Production URL larda ochilishi (`mathcity-ai-api.onrender.com`)** | **FAIL (P1)** | `curl` tekshiruvi: `/privacy.html` eski `<title>Maxfiylik Siyosati — MathCity AI</title>` ni qaytaradi; **`/terms.html` va `/account-deletion.html` esa Flutter SPA fallback `index.html` (`<title>MathCity AI — Matematika ta’lim platformasi</title>`) ni qaytarmoqda!** Ya’ni productionda tashqi web link hali ishlamayapti. |
| Matn tayyorligi va yolg‘on kafolatlar | **FAIL (P1)** | `terms.html` va `terms_of_service_screen.dart` o‘zini *"yuridik ko‘rikdan o‘tmagan loyiha"* deydi; explicit `I agree` checkbox oqimi yo‘q; `privacy.html` faqat o‘zbek tilida; `support@mathcity.ai` pochtasi tasdiqlanmagan; **`complete_profile_screen.dart:702` da *"MathCity AI bolalar xavfsizligi va maxfiyligi qoidalariga to‘liq rioya qiladi"* degan tasdiqlanmagan kafolat matni saqlanib qolgan.** |

---

## 11. Bolalar Xavfsizligi va Google Play Families Policy (Rasmiy Talablar Asosida)

Google Play rasmiy hujjatlari (**Families Policy**, **AI-Generated Content Policy**, **Data Safety**, **Account Deletion**, **Gemini API Additional Terms of Service**) asosida:

1. **CRITICAL (P0 — FAIL): Gemini Developer API yosh taqiqi**  
   - **Fayl/Qator:** `backend/src/modules/ai_teacher/ai.routes.ts:54,120` (`generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent`).  
   - **Sabab:** Rasmiy **Gemini API Additional Terms of Service** (`ai.google.dev`) ga ko‘ra, API foydalanuvchisi 18+ bo‘lishi shart va API ni **18 yoshdan kichiklar uchun mo‘ljallangan yoki ular kirishi ehtimoli bo‘lgan ilovada ("directed towards or is likely to be accessed by individuals under the age of 18") ishlatish qat’iyan taqiqlanadi** — hatto ota-ona roziligi bo‘lsa ham.  
   - **Tavsiya:** Bolalar ilovasi uchun Google Vertex AI (enterprise shartnoma/DPA, zero-retention/child-appropriate boshqaruv bilan) yoki bolalar uchun ruxsat etilgan boshqa enterprise AI gateway + yuridik ko‘rikka o‘ting.

2. **CRITICAL (P0 — FAIL): AI Ustoz kontent xavfsizligi va shikoyat (Report) mexanizmi**  
   - **Fayl/Qator:** `backend/src/modules/ai_teacher/ai.routes.ts:67-82,1017` (`callGeminiIfAvailable`, `/feedback`).  
   - **Sabab:** Google Play **AI-Generated Content Policy** ilova ichida noo‘rin/zararli AI javobini darhol **shikoyat qilish (flag/report)** mexanizmini va qattiq moderatsiya/filtrlarni talab qiladi. Hozir Gemini so‘rovida `safetySettings` berilmagan, faqat system prompt bor va UI da faqat `UP/DOWN` baho mavjud.

3. **HIGH (P1 — FAIL): Ota-ona roziligi (Verifiable Parental Consent) yo‘qligi**  
   - **Fayl/Qator:** `lib/features/auth/complete_profile_screen.dart:670-709`, `backend/src/modules/auth/auth.routes.ts:70`.  
   - **Sabab:** 13 yoshdan kichik bolalar ham email/ism/tug‘ilgan sana/avatar/rasm/ovoz yuboradi va AI bilan muloqot qiladi, lekin faqat informatsion banner chiqadi — ota-ona tasdig‘i mexanizmi yo‘q.

4. **HIGH (P1 — FAIL): Account Deletion to‘liqsizligi**  
   - **Fayl/Qator:** `backend/src/utils/repository.ts:2063-2075` (`deleteUserPersisted`).  
   - **Sabab:** `prisma.user.delete` bilan relationi bo‘lmagan `AiQueryLog`, eski `payments`, hamda S3/R2/Supabase/Cloudinary media fayllari o‘chirilmay qoladi; veb-so‘rov sahifasi (`account-deletion.html`) esa productionda ochilmayapti.

5. **Tashqi SDK lar va Reklama:** `pubspec.yaml` va `build.gradle.kts` da AdMob/Firebase Analytics/tracking SDK topilmadi (`PASS`), lekin Google Sign-In, Apple Sign-In, `in_app_purchase`, `webview_flutter`, `image_picker`, `record` mavjud; Play Console **Data Safety** va **Families** shakllari hali topshirilmagan (**BLOCKED**).

---

## 12. Xavfsizlik Auditi

| Yo‘nalish | Holat | Topilma (Fayl / Qator / Daraja) |
|---|---|---|
| SQL Injection | **PASS** | Prisma ORM + parametrli `$executeRawUnsafe(..., $1, $2)` (`repository.ts:2420`); user input string concat yo‘q. |
| XSS (Admin Panel) | **PASS** | `admin/index.html` da `escapeHtml` ishlatilgan. |
| IDOR / AuthZ / Admin Privilege Escalation | **PASS** | `adminAuth` (`admin.routes.ts:102-115`), student ownership checklar (`securityAndIsolation.test.ts`, `userDataIsolation.test.ts`). |
| Payment Bypass & Race Condition | **PASS** | `/subscriptions/purchase` (`410`), Click/Payme imzo + server narxi, Google Play `Serializable` + `FOR UPDATE`. |
| **JWT Refresh Token zaifligi** | **FAIL (P1)** | `backend/src/modules/auth/auth.routes.ts:694` (`POST /api/auth/refresh`): `jwt.verify(rawToken, config.jwtSecret, { ignoreExpiration: true })` bilan muddati o‘tgan access tokenni ham `type === 'refresh'` tekshiruvisiz qabul qilib `90d` yangi token beradi; token revocation/blacklist yo‘q. |
| **Rate Limit barqarorligi** | **PARTIAL (P1)** | `backend/src/middleware/rateLimit.ts`: `RateLimitStore` faqat xotirada (restarts / multi-worker da nolga tushadi). |
| **Prompt Injection (AI)** | **PARTIAL (P2)** | `backend/src/modules/ai_teacher/ai.routes.ts:73`: system prompt va user savoli bitta `user` matniga birlashtirilgan (`systemInstruction` alohida ajratilmagan). |
| **Dependency Vulnerabilities (`npm audit`)** | **FAIL (P1)** | Backend `npm ci`: **21 ta zaiflik** (`1 critical, 1 high, 19 moderate`). |
| **Network Security (Android)** | **PASS (Shartli)** | `android/app/src/main/res/xml/network_security_config.xml`: global `cleartextTrafficPermitted="false"`, faqat `localhost/127.0.0.1/10.0.2.2` uchun `true`. |
| **Maxfiy kalitlarni almashtirish tavsiyasi** | **HIGH (P1)** | Render env screenshotda admin paroli ko‘ringan va oldin boshqa repoda tarix bo‘lgani sababli production chiqishdan oldin `ADMIN_PASSWORD`, `JWT_SECRET`, `GEMINI_API_KEY`, DB paroli va Click/Payme kalitlarini yangilash shart. |

---

## 13. Ilova Tezligi va Barqarorligi

- **Kod tekshiruvi (`PARTIAL`):** `ApiClient` (`lib/core/network/api_client.dart:24-150`) 65s timeout (Render cold-start uchun), to‘lov endpointlarini istisno qilgan holda 3 martalik exponential backoff (`2s, 4s, 8s`) retry, token auto-refresh mexanizmiga ega. `SplashScreen` avval cached profilni ko‘rsatib UI bo‘sh qolishini oldini oladi.
- **Cheklov (`NOT TESTED`):** Haqiqiy Android/iOS qurilmada FPS/frame drop, RAM memory leak, rasm yuklash hajmi, sekin 3G/offline uzilish sinovlari **o‘lchanmadi** (`100% tez` deb da’vo qilib bo‘lmaydi).

---

## 14. AAB, APK va Web Build & Signing Muammosi

| Buyruq | Holat | Natija / Fayl Hajmi |
|---|---|---|
| `flutter build web --release` | **PASS** | `24.9s` da qurildi: `build/web/main.dart.js` (**5.2 MB**), `privacy.html` (**4.7 KB**), `terms.html` (**9.5 KB**), `account-deletion.html` (**2.2 KB**). *(Wasm dry-run `flutter_secure_storage_web` va `flutter_tts` sabab o‘tmadi, JS release build muvaffaqiyatli).* |
| `flutter build appbundle --release --flavor play` | **FAIL (P0)** | `:app:validateSigningPlayRelease` yiqildi: `Keystore file '.../android/app/debug.keystore' not found for signing config 'debug'`. |
| `flutter build apk --release --flavor standalone` | **FAIL (P0)** | `:app:validateSigningStandaloneRelease` yiqildi: `Keystore file '.../android/app/debug.keystore' not found for signing config 'debug'`. |

**Signing muammosining asl sababi va Copilot xatosi:**
1. Copilot `FINAL_PRODUCTION_REPORT.md:18` da *"Production signing kaliti yaratilmagan yoki ishlatilmagan"* deb yozgan — **BU NOTO‘G‘RI**.
2. Aslida `./frontend/android/app/mathcity-release.jks` (**2.7 KB**, Nov 20), `./frontend/android/app/debug.keystore` (**2.6 KB**, Nov 16) va `./frontend/android/key.properties` (**115 B**, `keyAlias=mathcity`, `storeFile=mathcity-release.jks`) lokal diskda **mavjud**, biroq Copilot `feature/google-play-billing` branchiga o‘tganida Flutter ildiz `./` ga ko‘chgan va gitignore qilingan bu 3 ta signing fayl eski `./frontend/android/` papkasida qolib ketgan.
3. `./android/app/build.gradle.kts:76-81` da `android/key.properties` topilmagani sabab `release` build avtomatik `debug` signingga (`debug.keystore`) tushib qolgan va u ham yo‘qligi uchun Gradle build to‘xtagan. *(Eslatma: `key.properties` ichidagi parollar logga chiqarilmadi; shu sababli `mathcity-release.jks` SHA-1/SHA-256 fingerprinti `NOT TESTED` qoldirildi).*
4. **Build Metadata (`android/app/build.gradle.kts`, `pubspec.yaml`):** `applicationId = com.mathcityai.mathcity_ai`, `version = 1.0.1+2` (`versionName=1.0.1`, `versionCode=2`), `play` flavor: `minSdk = 24`, `targetSdk = 36`.

---

## 15. Google Play Console Talablariga Tayyorlik

Rasmiy Google Play Console hujjatlariga ko‘ra:
- **O‘zbekiston eligibility (`PASS`):** O‘zbekiston Developer va Merchant ro‘yxatdan o‘tish uchun rasman qo‘llab-quvvatlanadi. To‘lovlar (payout) **USD** valyutasida **Wire Transfer** orqali (kamida **\$100** yig‘ilganda) Google Payments Profile mamlakatiga mos O‘zbekiston bank hisobiga tushadi.
- **Yangi Personal Developer hisobi qoidasi (`BLOCKED`):** 2023-yil 13-noyabrdan keyin ochilgan shaxsiy hisoblarda Production track ochilishi uchun ilovani **kamida 12 ta tester bilan uzluksiz 14 kun davomida Closed Testing** dan o‘tkazish va faol foydalanishni isbotlash shart.

### Hisob ochishdan OLDIN vs KEYIN bajariladigan ishlar

**Developer hisobini ochishdan OLDIN (hozir bajarish mumkin):**
1. **P0:** `lib/features/ai_teacher/ziyo_tutor_screen.dart:2499` va `router.dart` dagi `/payment/add` (`AddPaymentScreen` — Click) yo‘lini Play flavorda (`appFlavor == 'play'`) `MathCityProScreen` ga burib, tashqi to‘lov tugmalarini 100% yo‘qotish.
2. **P0:** Bolalar (16 yoshgacha) uchun **Gemini Developer API (`generativelanguage.googleapis.com`)** masalasini hal qilish (Vertex AI + DPA ga o‘tish yoki yosh/ota-ona arxitekturasini o‘zgartirish), hamda AI `safetySettings` va in-app "Shikoyat qilish (Report)" funksiyasini qo‘shish.
3. **P0:** `./frontend/android/` dagi `key.properties`, `mathcity-release.jks`, `debug.keystore` ni `./android/` ga xavfsiz joylashtirib (`gitignore` ostida!), `flutter build appbundle --release --flavor play` va `apk --flavor standalone` ni haqiqatan muvaffaqiyatli yig‘ish hamda `standalone` release debug keystore’ga qaytmasligini ta’minlash.
4. **P1:** `18781426:backend` va `18781426:backend/public/admin/index.html` dagi billing o‘zgarishlarini `antigrativyuchun-netizen/mathcity-backend` va `mathcity-frontend` (`main` ga merge qilinadigan branch) ga to‘g‘ri sinxronlash; production `privacy.html`, `terms.html`, `account-deletion.html` ni `/terms.html` va `/account-deletion.html` sifatida to‘g‘ri ochiladigan qilish, *"yuridik ko‘rikdan o‘tmagan loyiha"* va *"to‘liq rioya qiladi"* kabi ziddiyatli matnlarni yurist bilan to‘g‘rilash.
5. **P1:** Prisma migration drift (`9` ta jadval) uchun toza migration qo‘shish, `auth.routes.ts:694` refresh token xatosini tuzatish, `deleteUserPersisted` da `AiQueryLog`/media tozalashni qo‘shish, `test/ai_tutor_rag_vision_feedback_test.dart:24` ni tuzatish va `support@mathcity.ai` pochtasini faollashtirish.

**Developer hisobini ochgandan ($25) KEYIN:**
1. Shaxsiy guvohnoma/pasport, manzil va Payments Profile (O‘zbekiston USD bank hisobi / Merchant) tasdig‘ini yakunlash.
2. Play Console da `com.mathcityai.mathcity_ai` ilovasini yaratish, Play App Signing yoqish (Upload key SHA-1 ni Google Sign-In OAuth ga qo‘shish).
3. 4 ta obuna / base plan / 7 kunlik 30% chegirma offerlarini (`pro_monthly`, `pro_yearly`, `max_monthly`, `max_yearly`) yaratish va `mathcity_pro_screen.dart:295-302` narx taqqoslashini Play Console real valyutasiga moslash.
4. Google Cloud Service Account + Android Publisher API + Pub/Sub Topic + RTDN Webhook (`POST /api/subscriptions/google-play/rtdn`) ni bog‘lash va Render env o‘zgaruvchilarini kiritish.
5. Data Safety, Content Rating, Target Audience / Families Policy deklaratsiyalarini to‘ldirish.
6. Internal Testing -> License testers bilan real Google Play xarid/bekor/tiklash/RTDN testini o‘tkazish -> 12+ tester bilan 14 kunlik Closed Testing -> Productionga chiqarish.

---

## 16. Copilot Hisobotidagi To‘g‘ri va Noto‘g‘ri Da’volar

- **To‘g‘ri da’volar:** `2c84308e` va `c7870715` commitlari `antigrativyuchun-netizen/mathcity-frontend` ga push qilingan, `origin/main` (`d29f2642`) buzilmagan, backend backup `18781426` da saqlangan, `flutter analyze` toza, `c7870715` holatida 451 ta Flutter testi va JS web build ishlagan.
- **Noto‘g‘ri / Chalg‘ituvchi da’volar:**
  1. *"Production signing kaliti yaratilmagan"* -> aslida `frontend/android/app/mathcity-release.jks` va `key.properties` mavjud.
  2. *"49 backend suite / 1284 test hammasi o‘tdi"* -> `BILLING_TEST_DATABASE_URL` siz 1 suite (6 test) skip qilinadi (`48/1278`), va `leaderboardContestAndAnnouncements.test.ts` ichida 2 test jim skip xavfi bor.
  3. Frontend `41` fayl bilan ko‘chirilganda `admin/index.html` dagi Click/Payme/Google Play billing dashboardi (`-298` qator) tushib qolgani hisobotda ko‘rsatilmagan.
  4. Play builddagi `ziyo_tutor_screen.dart:2499` -> `/payment/add` Click to‘lov sızıntısı (`P0`) va `Gemini API` <18 taqiqi (`P0`) aniqlanmagan.
  5. Prisma `migrate status` yashirgan 9 ta jadval schema drifti (`migrate diff` exit 2) ko‘rsatilmagan.

---

## 17. Umumiy Tayyorlik Foizi va Yakuniy Xulosa

### Hisoblash Usuli
Har bir asosiy yo‘nalishga mustaqil tekshiruv natijasiga ko‘ra ball berildi: **PASS = 100% (1.0)**, **PARTIAL = 50% (0.5)**, **FAIL / BLOCKED / NOT TESTED = 0% (0.0)**. Tekshirilmagan yoki hisob yo‘qligi sabab bloklangan talablar `0` ball oldi.

| # | Yo‘nalish | Holat | Ball |
|---|---|---|---|
| 1 | GitHub repo, branch, backup & backend ajratilishi | **PARTIAL** *(admin HTML & backend remote sinxron emas)* | 0.5 |
| 2 | Lokal struktura & signing fayllari joylashuvi | **FAIL** *(untracked eski `frontend/` da `.jks` qolgan)* | 0.0 |
| 3 | Flutter 29 ta funksional modul (kod + widget daraja) | **PARTIAL** *(Apple UI yo‘q, Play `/payment/add` bug)* | 0.5 |
| 4 | Flutter tahlil, unit/widget & responsive testlar | **PARTIAL** *(`HEAD` 451/451 PASS, lekin dirty test 1 FAIL)* | 0.5 |
| 5 | Backend kod, build va 49 Jest suite (Postgres bilan) | **PASS** *(DB bilan 49/49 o‘tdi; minor auth/audit eslatma bilan)* | 1.0 |
| 6 | PostgreSQL 18 migration deploy & upgrade saqlanishi | **PARTIAL** *(18 migration o‘tdi, lekin 9 jadval drifti & rollback yo‘q)* | 0.5 |
| 7 | Google Play Billing (server kod vs real Play Store sinovi) | **PARTIAL** *(server mantiqi yaxshi, real Play/narx valyuta muammosi)* | 0.5 |
| 8 | Click & Payme + Play/Standalone flavor izolyatsiyasi | **FAIL** *(Play buildda `/payment/add` -> Click chiqadi)* | 0.0 |
| 9 | Admin Panel va Moliya dashboardi | **FAIL** *(`HEAD:admin/index.html` da billing UI yo‘q, backend remote eski)* | 0.0 |
| 10 | Privacy Policy, Terms of Service & Live URL lar | **FAIL** *(production `/terms.html`, `/account-deletion.html` SPA fallback)* | 0.0 |
| 11 | Bolalar xavfsizligi, Gemini 18+ talabi & Play Families | **FAIL** *(Gemini Developer API taqiqi, parental consent/AI report yetishmaydi)* | 0.0 |
| 12 | Release AAB / APK signing va build artifactlar | **FAIL** *(AAB va APK build signing sabab yiqildi; faqat Web PASS)* | 0.0 |

- **Jami ball:** `3.5 / 12` = **29.2% (Google Play Marketga to‘liq chiqish va real pulga sotish tayyorligi)**  
- **Faqat dasturiy baza (Core App + Backend + Billing mantiqi, Console/Signing/Legal/Policy to‘siqlarisiz):** 12 ta mezon ichida texnik yadro (`1, 3, 4, 5, 6, 7` + Web build) bo‘yicha **~59%** tayyor.

**Yakuniy Xulosa:**  
MathCity AI’ning asosiy ta’lim funksiyalari, offline/RAG/math engine va Google Play/Click/Payme backend arxitekturasi jiddiy darajada qurilgan, biroq **hozirgi holatda ilova Google Play Marketga chiqarishga va real pul orqali obuna sotishga TAYYOR EMAS**. Buning uchun avval **P0 to‘siqlarni** (`ziyo_tutor_screen.dart` -> `/payment/add` Play policy xatosi, bolalar uchun Gemini API 18+ cheklovi, `android/` ga `.jks`/`key.properties` ko‘chirib AAB yig‘ish, admin HTML + backend remote sinxronizatsiyasi va legal web sahifalar) yopib, so‘ng Google Play Console ($25) hisobini ochish va 14 kunlik yopiq testni boshlash lozim.
