# Google Play Console va Billing Sozlash Qo‘llanmasi (MathCity AI)

> **Muhim eslatma:** Hozircha Google Play Developer akkaunti ochilmagan. Quyidagi barcha Console amallari `BLOCKED` holatda bo‘lib, akkaunt ochilgandan so‘ng ketma-ket bajarilishi kerak.

---

## 1. Google Play Console akkauntini ochish

1. Google Play Console ([https://play.google.com/console/](https://play.google.com/console/)) sahifasida **Organization (Tashkilot)** yoki **Personal** akkaunt yarating.
2. Tashkilot sifatida ro‘yxatdan o‘tishda **D-U-N-S raqami**, shaxsni tasdiqlovchi hujjat va rasmiy veb-sayt (`https://mathcity-ai-api.onrender.com` yoki asosiy domen) talab qilinadi.
3. \$25 bir martalik ro‘yxatdan o‘tish to‘lovini amalga oshiring va shaxsiy/tashkilot verifikatsiyasidan o‘ting.

## 2. Payments Profile va bank hisobini tasdiqlash

1. Play Console → **Setup → Payments profile** bo‘limida rasmiy Google Payments profilini ulang.
2. Yuridik/bank hisob ma’lumotlarini (SWIFT / mahalliy valyuta shartlari) va soliq (tax) shakllarini to‘ldiring.
3. Google test o‘tkazmasini tasdiqlang.
   - **Eslatma (UZS valyutasi):** Google Play’da UZS narx qo‘llab-quvvatlanishi va mahalliy bank hisobiga pul tushish shartlari mamlakat hamda akkaunt sozlamalariga bog‘liq. **TEKSHIRILMAGAN: Console ochilgach tasdiqlanadi.**

## 3. Ilovani yaratish va Play App Signing

1. Play Console → **Create app**:
   - App name: `MathCity AI`
   - Default language: Uzbek / Russian / English
   - Package / Application ID: **`com.mathcityai.mathcity_ai`** (qattiq saqlansin!)
   - Target audience: 5–16 yosh (Families Policy talablari bilan).
2. **Play App Signing** ni yoqing (`flutter build appbundle --release --flavor play` AAB faylini yuklashdan oldin mavjud `mathcity-release.jks` kaliti bilan imzolanganini tekshiring; yangi keystore yaratmang).

## 4. Subscription Products, Base Plans va Offers yaratish

Play Console → **Monetize → Products → Subscriptions** bo‘limida quyidagi **2 ta product** va har biri uchun **2 tadan base plan** yarating:

| Subscription Product ID | Base Plan ID | Davriylik | Referens narx (Console sozlamasi uchun) |
|---|---|---|---|
| `mathcity_pro` | `monthly` | 1 oy (`P1M`), Auto-renewing | 29 000 UZS |
| `mathcity_pro` | `yearly` | 1 yil (`P1Y`), Auto-renewing | 348 000 UZS |
| `mathcity_max` | `monthly` | 1 oy (`P1M`), Auto-renewing | 56 000 UZS |
| `mathcity_max` | `yearly` | 1 yil (`P1Y`), Auto-renewing | 672 000 UZS |

### 7 kunlik 30% chegirma Offer’i

Har bir Base Plan ichida birinchi to‘lov chegirmasi sifatida Offer yarating:
- Offer ID: **`new-user-30`**
- Eligibility: **Developer determined** (yoki Play Console qo‘llab-quvvatlagan yangi foydalanuvchi eligibility siyosati; backend ro‘yxatdan o‘tgan vaqtni server soati bo‘yicha 7 kun tekshiradi va takroriy chegirma suiiste’molini `409` bilan bloklaydi).
- Faza 1 (birinchi to‘lov):
  - Pro 1 oy: **20 300 UZS** (1 davr)
  - Pro 1 yil: **243 600 UZS** (1 davr)
  - Max 1 oy: **39 200 UZS** (1 davr)
  - Max 1 yil: **470 400 UZS** (1 davr)
- Faza 2: oddiy yangilanish narxi (29 000 / 348 000 / 56 000 / 672 000 UZS).
- Grace period: kamida 3–7 kun yoqing.

## 5. Google Cloud Project va Google Play Developer API

1. Play Console → **Setup → API access** orqali yangi yoki mavjud **Google Cloud Project** ni ulang.
2. Google Cloud Console’da **Google Play Android Developer API** (`androidpublisher.googleapis.com`) xizmatini **Enable** qiling.

## 6. Service Account yaratish va huquq berish

1. Google Cloud → **IAM & Admin → Service Accounts → Create Service Account** (masalan, `mathcity-play-billing`).
2. JSON kalitini yuklab oling (**hech qachon Git’ga, chatga yoki frontendga joylashtirmang!**).
3. Play Console → **Users and permissions** (yoki API access) bo‘limida ushbu service account’ga quyidagi ruxsatlarni bering:
   - *View app information and download bulk reports*
   - *View financial data, orders, and cancellation survey responses*
   - *Manage orders and subscriptions*

## 7. Pub/Sub Topic, Subscription va RTDN sozlash

1. Google Cloud → **Pub/Sub → Topics → Create Topic** (masalan, `mathcity-play-rtdn`).
2. Topic Permissions bo‘limida `google-play-developer-notifications@system.gserviceaccount.com` ga **Pub/Sub Publisher** rolini bering.
3. Yangi **Push Subscription** yarating:
   - Endpoint URL: `https://mathcity-ai-api.onrender.com/api/subscriptions/google-play/rtdn`
   - **Enable authentication (OIDC)** ni yoqing:
     - Service account: RTDN push tekshiruvi uchun ajratilgan Google service account.
     - Audience: `GOOGLE_PLAY_RTDN_AUDIENCE` env qiymati bilan bir xil bo‘lsin.
4. Play Console → **Monetize → Monetization setup** bo‘limida Pub/Sub Topic nomini (`projects/<project-id>/topics/mathcity-play-rtdn`) kiriting va **Send test notification** orqali HTTP 200 javobini tekshiring.

## 8. License Testers, Internal Testing va Closed Testing

1. Play Console → **Setup → License testing**: sinovchi Gmail hisoblarini qo‘shing (`testPurchase` xaridlar real pul yechmaydi).
2. **Testing → Internal testing** ga `--flavor play` AAB ni yuklang va to‘lov oqimini tekshiring.
3. Agar Personal akkaunt bo‘lsa, Production chiqishidan oldin **Closed testing**: kamida **12 ta tester**, **14 kun uzluksiz** sinov talabini bajaring (rasmiy Play Console Help’dan joriy talabni tekshiring).

## 9. Play Billing Lab bilan End-to-End Testlar

Google Play Billing Lab ilovasi (yoki real sinov qurilmasi) orqali barcha holatlarni tekshiring:
1. Yangi xarid (`mathcity_pro` / `monthly`) → backend `/verify` → `completePurchase`.
2. 30% `new-user-30` chegirma bilan xarid va keyingi davr narxi ko‘rinishi.
3. Avtomatik yangilanish (`SUBSCRIPTION_RENEWED`).
4. **Pro → Max upgrade** (`ReplacementMode.withTimeProration` va `linkedPurchaseToken` orqali eski Pro yopilishi).
5. **Grace period** → to‘lov usuli xatosi (foydalanuvchi Pro/Max da qoladi).
6. **Account hold** → Pro/Max yopilishi va to‘lov tiklanganda `SUBSCRIPTION_RECOVERED`.
7. **Cancel** (tugash sanasigacha aktiv) → muddat tugagach `SUBSCRIPTION_EXPIRED` → `FREE`.
8. **Refund / Revoke** → darhol `FREE` ga tushirish.
9. Ilovani o‘chirib qayta o‘rnatish → **Xaridlarni tiklash (`restore`)**.
10. To‘lov paytida internet uzilishi → qayta ochilganda avtomatik tiklash.

## 10. SHA-1 Fingerprint’larni Google Cloud’ga qo‘shish (Google Sign-In)

1. Google Cloud Console → **APIs & Services → Credentials** dagi Android OAuth Client ID larga quyidagi **3 ta SHA-1** ni qo‘shing:
   - Debug keystore SHA-1
   - Local Release (`mathcity-release.jks`) SHA-1
   - **Play App Signing** SHA-1 (Play Console → App integrity dan olinadi!)

## 11. Backend Environment O‘zgaruvchilari Ro‘yxati (qiymatlarsiz)

Render (`mathcity-ai-api`) Environment sozlamalariga qo‘shiladigan nomlar:

- `GOOGLE_PLAY_BILLING_ENABLED` (`true` Console tayyor bo‘lgach)
- `GOOGLE_PLAY_PACKAGE_NAME` (`com.mathcityai.mathcity_ai`)
- `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` (yoki `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON_BASE64`)
- `GOOGLE_PLAY_OBFUSCATION_SECRET`
- `GOOGLE_PLAY_RTDN_PUBSUB_AUDIENCE`
- `GOOGLE_PLAY_RTDN_SERVICE_ACCOUNT_EMAIL`
- `GOOGLE_PLAY_RTDN_VERIFICATION_TOKEN` (ixtiyoriy qo‘shimcha himoya)
- `GOOGLE_PLAY_RECONCILE_INTERVAL_MINUTES`
- `PREMIUM_LESSONS_MIN_TIER` (`max` — standart)

## 12. Play Store Tavsifi va Tarif Imkoniyatlari Qoidasi

- **Pro tarifi:** AI Ustoz kunlik kengaytirilgan limiti (50 ta savol), 2x Coin/XP mukofoti, 1–11-sinf darslari, reklamasiz muhit. **SAT & Mental arifmetika ("Premium darslar") Pro tarifiga kirmaydi.**
- **Max tarifi:** **Premium darslar** (SAT tayyorlov va Mental arifmetika modullari), cheksiz AI Ustoz, 5x Coin/XP mukofoti, reklamasiz muhit.
- *Grandfathering:* Bu o‘zgarishdan oldin sotib olingan faol Pro obunachilar joriy obuna muddati tugaguncha (`premium_lessons_grandfathered_until`) Premium darslardan foydalanish huquqini saqlab qoladi.
