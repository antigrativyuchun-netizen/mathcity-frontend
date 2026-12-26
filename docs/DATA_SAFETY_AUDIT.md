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
