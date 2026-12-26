# MathCity AI — Data Safety va SDK auditi

> [Families sinovlari](FAMILIES_STAGING.md) yangi lokal staging versiyasini qamrab oladi. Quyidagi avvalgi kuzatuvlar va [hosting hisoboti](FINAL_OPTIMIZATION_REPORT.md) tarixiy dalil sifatida qoldirildi. Data Safety formasini loyiha egasi hali tasdiqlamagan.

2026-12-25 · **BLOCKER**

## Kuzatuv dalili

- **PASS** — Staging build guest oqimida kuzatuv vaqtida ilova UID uchun RX/TX 0/0 bo‘ldi.
- **FAIL** — Eski 1.0.18+19 Staging build mehmon oynasida UID byte counters oshdi. Hisoblagich bu trafikning manzili yoki mazmunini ko‘rsatmaydi.
- **NOT TESTED** — Google Play Services, DataTransport, Billing kutubxonasi va kechiktirilgan SDK’larning barcha so‘rovlari bo‘yicha URL, payload, shaxsiy ma’lumot va retention aniqlanmadi. Kattalar test sessiyasida tarmoq faolligi kuzatildi.

Guest 0/0 natijasi barcha SDK’lar jimligini yoki boshqa qurilma va vaqt oralig‘ida trafik bo‘lmasligini isbotlamaydi. Kamera va mikrofon permission’lari oddiy sinovda `ignore` bo‘ldi. Photo/voice yo‘llari to‘liq sinovdan o‘tmadi.

## Ochiq deklaratsiyalar

**PENDING USER ACTION** — Play Console’dagi Data Safety, Target audience, Ads va App access javoblarini amaldagi SDK hamda haqiqiy tarmoq kuzatuvi bilan solishtirib, egasi tasdiqlaydi. Mavjud subscription metadata ham ishlov berilishi mumkin. Crash analytics, AI, Google, Supabase, billing, retention va account deletion bo‘yicha dalilsiz `No` tanlamang.

## Chegara

Bu texnik tekshiruv huquqiy xulosa yoki qonunlarga muvofiqlik kafolati emas. Ochiq natijalar [reliz hisobotida](RELEASE_REPORT.md).

## RC24 (`1.0.23+24`) — Yopiq test (Families build) SDK va AI holati (2026-12-26)

| Yo‘nalish | Holat | Izoh |
|---|---|---|
| **Oflayn Ustoz paneli** | Olib tashlandi | `ustoz_panel_screen.dart` o‘chirildi. Pastki menyu o‘rtasi va Asosiy karta **Mashqlar** (`/kids/exercise`) ga qaytdi. |
| **AI Ustoz / Gemini / Claude** | **O‘CHIQ (`AI_USTOZ_ENABLED=false`)** | Bolalar build’ida hech qanday AI API so‘rovi yuborilmaydi (`FamiliesPolicy.blocksApi` `/ai/*` ni bloklaydi). |
| **In-App Purchase / BillingClient** | **DEX’da YO‘Q (`False`)** | `InAppPurchasePlugin` va `BillingClient` chiqarib tashlangan; xarid tugmalari yashirilgan (`hidePurchases == true`). |
| **ML Kit / DataTransport** | **DEX’da YO‘Q (`False`)** | `MlKit` va `DataTransport` RC24 artifactlarda mavjud emas. |
| **Auth / Storage / Prefs** | **Mavjud (`True`)** | `GoogleSignInPlugin`, `SharedPreferencesPlugin`, `fluttersecurestorage` (faqat ro‘yxatdan o‘tgan foydalanuvchi uchun Supabase staging bilan sinxron). |
| **Dars qulfi (`catalog_access_policy`)** | **Staging ajratildi** | Standart/fail-closed **`PAID`** (`40/41` qulflangan), staging’da **`FAMILIES_FREE`** (`0/41` qulflangan). |
| **Play Console Data Safety tasdig‘i** | **PENDING USER ACTION** | Formani agent tasdiqlamaydi; real Android qurilmada URL/payload kuzatuvidan keyin egasi tasdiqlaydi. |

## RC25 (`1.0.24+25`) — Ustoz AI (Anthropic Claude API) ma’lumot oqimi deklaratsiyasi (2026-12-26)

| Yo‘nalish | Holat | AI’ga yuboriladigan / yuborilmaydigan ma’lumotlar |
|---|---|---|
| **Ustoz AI (Anthropic Messages API)** | **Server-gated (18+ test allowlist)** | Faqat allowlist’dagi 18+ kattalar test hisoblari uchun: **matnli matematika savoli** va shu suhbatning oxirgi 8 ta xabari kirish filtridan so‘ng Supabase Edge Function (`mathcity-v1/ustoz-ai/chat`) orqali Anthropic Claude API (`claude-sonnet-4-6`) ga HTTPS/TLS bilan yuboriladi. |
| **Anthropic’ga YUBORILMAYDIGAN ma’lumotlar** | **Bloklangan** | Email, ism/familiya, telefon raqami, user ID, tug‘ilgan sana, rasm, kamera, fayl, ovoz/mikrofon audio. |
| **Bolalar (<18) va Mehmonlar** | **Serverda bloklangan (`403`)** | Tasdiqlanadigan ota-ona roziligi (VPC) joriy etilmaguncha `REQUIRES_PARENTAL_CONSENT` / `GUEST_BLOCKED` qaytadi — Anthropic’ga `0` bayt yuboriladi. |
| **Saqlash va shikoyatlar** | **Supabase PostgreSQL (RLS)** | Suhbatlar (`ustoz_ai_conversations`, `ustoz_ai_messages`), kunlik limit (`ustoz_ai_usage_daily`) va ilova ichidagi shikoyatlar (`ustoz_ai_reports` → Admin panelda ko‘rinadi). |
| **AI ekanini bildirish va Shikoyat** | **Majburiy UI** | Har suhbat ekranida *«Bu AI, inson emas»* yozuvi va har bir AI javobi ostida ilova ichida *«Shikoyat qilish»* tugmasi mavjud. |
| **Data Safety formasi (Play Console)** | **PENDING USER ACTION** | Ustoz AI production’da yoqilishidan oldin Play Console Data Safety’da «Messages / User-generated prompts → App functionality / Safety (shared with Anthropic as AI processor)» qismi egasi tomonidan tasdiqlanishi kerak. |

## RC26 (`1.0.25+26`) — Oflayn Ustoz AI («Aqlli matematik yordamchi») ma’lumot oqimi deklaratsiyasi (2026-12-26)

| Yo‘nalish | Holat | Haqiqiy ma’lumot oqimi (RC26) |
|---|---|---|
| **Standart Ustoz AI rejimi** | **100% qurilma ichida (Oflayn)** | `USTOZ_AI_CLAUDE_ENABLED=false` (default). `LocalMathSolver` + 411 ta mahalliy dars bazasi (`GuestLocalLessons`) to‘liq qurilmada ishlaydi: **0 bayt** tarmoq trafigi, **0 ta API kalit**, internetsiz ishlaydi. |
| **Bolalar va Mehmonlar** | **Ochiq (xavfsiz oflayn)** | Hech qanday shaxsiy ma’lumot, savol yoki tarix serverga yoki tashqi AI provayderga yuborilmaydi. Suhbat tarixi faqat seans davomida RAM’da saqlanadi. |
| **Claude server kodi** | **Saqlangan, flag bilan o‘chiq** | Serverdagi `ustoz_ai.ts` va Flutter Claude kodi o‘chirilmadi, lekin flag (`USTOZ_AI_CLAUDE_ENABLED=false`) orqali o‘chiq. Faqat kelajakda flag yoqilsa 18+ allowlist va VPC talab qilinadi. |
| **Do‘kon va UI matni** | **Halol tavsif** | «Inson kabi sun’iy intellekt» va’dasi yo‘q; **«Aqlli matematik yordamchi»** sifatida ko‘rsatiladi va bilmagan savolga *«Bu savolni hali yecha olmayman»* javobi chiqadi. |
| **Data Safety ta’siri (RC26)** | **Anthropic ulashilishi YO‘Q** | Standart RC26 build’da Anthropic API’ga ma’lumot uzatilmaydi, shuning uchun Data Safety’da uchinchi tomon AI provayderi bilan bo‘lishish talab qilinmaydi (Play Console tasdig‘i egasida qoladi). |

## RC27 (`1.0.26+27`) — SDK va Domenlar trafigi jadvali (2026-12-26)

| Rejim | Domen / Xizmat | Nima ketadi | Dalil va Holat |
|---|---|---|---|
| **Mehmon rejimi (Guest Mode)** | **0 ta tashqi domen** (411 dars, mini-test, o‘yinlar, oflayn Ustoz AI) | `0` bayt — `ApiClient` mehmon so‘rovlarini bloklaydi, `GoogleFonts.allowRuntimeFetching = false`, 3D WebView lokal HTML. | **PASS** (statik kod + API 35 emulyator UID `0/0` bayt). Real fizik telefonda per-SDK paket tutish **BLOCKED** (`adb` bo‘sh). |
| **Hisob rejimi — Backend (Staging)** | `szloqepqhpaydjfjaedw.supabase.co` (HTTPS/WSS 443) | Auth token, profil (18+ UZ / 16+), dars/test progressi, coin/XP, 24s mukofot, ixtiyoriy Support rasm/ovoz (EXIF tozalangan). | **PASS** (statik kod + staging API + emulyator 443-port kuzatuvi). |
| **Hisob rejimi — Google Sign-In** | Google Play Services / OAuth (`google_sign_in`) | Faqat foydalanuvchi Google tugmasini bosganda (18+ UZ / 16+ tekshiruvidan keyin): OAuth token, email, ism. | **BLOCKED** (real Android telefonda Google Play Services UID trafigi alohida o‘lchanmadi). |
| **Ochiq huquqiy sahifalar** | `mathcity-frontend-admin.vercel.app` (`/privacy-policy`, `/delete-account-staging`) | Faqat foydalanuvchi brauzerda ochganda (HTTPS). | **PASS** (jonli HTTP 200 va staging E2E tasdiqlangan). |
| **Yo‘q qilingan / Bloklangan SDK domenlari** | AdMob, Analytics, Crashlytics, ML Kit, BillingClient, DataTransport, Anthropic, Gemini, Render | `0` bayt — DEX/manifest’da yo‘q yoki flag bilan o‘chiq (`USTOZ_AI_CLAUDE_ENABLED=false`, `PLAY_BILLING_ENABLED=false`). | **PASS** (statik kod + RC27 DEX audit). |
