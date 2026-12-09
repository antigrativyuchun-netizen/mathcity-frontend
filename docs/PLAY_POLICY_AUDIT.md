# Google Play Policy va Bolalar Xavfsizligi Auditi (MathCity AI)

> **Huquqiy eslatma:** Ushbu hujjat texnik va mahsulot auditi hisoblanadi; rasmiy yuridik maslahat (legal advice) o‘rnini bosmaydi. Har bir qat’iy talab Google Play Console’dagi rasmiy **Play Console Help** sahifalari orqali ham tekshirilishi kerak.

---

## 1. Google Play Payments Policy

| Talab | Amaldagi holat (Kod) | Holat |
|---|---|---|
| Raqamli obunalar Play build’da faqat Google Play Billing orqali | `PaymentPolicy.isGooglePlayDistribution()` (`appFlavor == 'play'`) barcha router, AI Ustoz, paywall va checkout yo‘llarini Play Billing’ga yo‘naltiradi | **PASS (kod)** |
| Tashqi to‘lov (Click/Payme/QR/sayt havola/steering) yo‘qligi | Play flavor’da Click va Payme UI butunlay yashirilgan (`test/play_standalone_flavor_test.dart`); eski qora Click/Payme UI barcha kirish nuqtalaridan olib tashlangan (standalone/web build’larda faqat disabled `"Tez kunda"` kartochkasi ko‘rinadi). Backend `X-App-Flavor: play` sarlavhasi bilan `/payments/*` checkout so‘rovlarini `403 EXTERNAL_PAYMENT_BLOCKED_ON_PLAY` bilan rad etadi | **PASS (kod)** |
| Hardcoded narx bilan to‘lov qilmaslik | Play flavor’da `ProductDetails` narxi kelmasa `"Narx hozir mavjud emas"` ko‘rsatiladi va xarid tugmasi o‘chiriladi | **PASS (kod)** |
| Obuna shartlari va avtomatik yangilanish | `SubscriptionCheckoutSheet` ichida birinchi to‘lov narxi, keyingi yangilanish narxi, sana va `"Obuna har oy/yil avtomatik yangilanadi. Istalgan vaqtda Google Play'da bekor qilish mumkin."` matni ko‘rsatiladi | **PASS (kod)** |
| Rasmiy Google Play logotipi / tugma | Rasmiy Google Play emblemasi aktivi paketga qo‘shilmagani uchun Play’ning brending qoidasini buzmaslik maqsadida **matnli yozuv** (`"Google Play orqali xavfsiz to‘lov"`) ishlatilgan | **PARTIAL / Eslatma** |

---

## 2. Families Policy va Bolalar Xavfsizligi (5–16 yosh)

| Talab | Amaldagi holat | Holat |
|---|---|---|---|
| Target Audience va yosh chegarasi | Ilova 5–16 yosh bolalar va o‘smirlar uchun saqlangan; 18+ ga o‘zgartirilmagan. **Families Policy / Target audience Play Console'da to'g'ri tanlanishi kerak** | **PASS** |
| Manipulyativ dizayn / Dark Patterns yo‘qligi | Xarid oynasida yolg‘on shoshilinchlik taymeri, `"faqat bugun"` bosimi, qo‘rqitish yoki bolani xaridga undovchi agresiv animatsiyalar yo‘q | **PASS** |
| To‘lov oynasidagi ota-ona / vasiy ogohlantirishi | Mahsulot qaroriga ko‘ra `SubscriptionCheckoutSheet` dagi `"Xarid qilish uchun ota-ona yoki vasiy roziligi kerak"` UI banneri olib tashlandi; google/ota-ona xarid nazorati rasmiy Google Play Billing oqimi orqali ishlaydi. **Eslatma:** onboarding/auth (`CompleteProfileScreen`) dagi yosh/rozilik tekshiruvi saqlangan va *Families Policy / Target audience* Play Console'da to‘g‘ri tanlanishi kerak | **UPDATED (mahsulot qarori)** |
| Uchinchi tomon reklama SDK’lari | Ilovada third-party ad network SDK’lari ishlatilmaydi | **PASS** |
| AI xavfsizligi | Tashqi Gemini Developer API bolalar rejimi uchun o‘chirilgan (`CHILD_SAFE_AI_PROVIDER_APPROVED` tasdiqlanmaguncha lokal MathSolver + RAG ishlaydi) | **PASS** |

---

## 3. Privacy Policy, Terms of Service va Account Deletion

- **Ilova ichida havolalar:** `SubscriptionCheckoutSheet`, `SettingsScreen`, `CompleteProfileScreen` da `/privacy` va `/terms` sahifalariga to‘g‘ridan-to‘g‘ri havola mavjud.
- **Veb sahifalar (Render):** `https://mathcity-ai-api.onrender.com/privacy.html`, `terms.html`, `account-deletion.html`.
- **Hisobni o‘chirish va obuna ogohlantirishi:** `SettingsScreen` ichidagi hisobni o‘chirish tasdiq oynasida ham, `web/account-deletion.html` sahifasida ham hisob o‘chirilganda Google Play’dagi faol obuna avtomatik bekor bo‘lmasligi va foydalanuvchi uni Google Play → Payments & subscriptions orqali bekor qilishi kerakligi ko‘rsatilishi lozim (`SettingsScreen` da qo‘shildi).

---

## 4. Google Play Data Safety Formasi Uchun Ma’lumotlar Ro‘yxati

Console’dagi **Data safety** bo‘limini to‘ldirish uchun ilova haqiqatan yig‘adigan ma’lumotlar:

1. **Personal info:** Name / Display name, Username, Email address (Google Sign-In / Auth), Age / Grade (yosh rejimi uchun).
2. **Financial info (faqat token/purchase history):** Google Play `purchaseToken`, `orderId`, obuna holati (**hech qanday bank karta raqami, CVC yoki amal qilish muddati ilova tomonidan yig‘ilmaydi va saqlanmaydi**).
3. **App activity & Educational data:** Dars progressi, ballar (XP/coins), AI Ustoz savol-javob matnlari (moderatsiya va shikoyat loglari).
4. **Device or other IDs:** Push notification token (ixtiyoriy), obfuscated external account ID (SHA-256 HMAC hash).

---

## 5. Play Console Help’da Shaxsan Tekshirilishi Kerak Bo‘lgan Ro‘yxat

Console ochilgandan so‘ng Play Console Help (`support.google.com/googleplay/android-developer`) da quyidagilarni tasdiqlang:
1. *Google Play’s Billing System & Payments Policy* (O‘zbekiston / tanlangan mamlakat uchun ruxsatlar).
2. *Target Audience and Content / Families Policy* (5–16 yosh uchun App Content anketasi).
3. *Account Deletion Policy* (veb va ilova ichidagi o‘chirish talablari).
4. *Subscriptions & Offers Policy* (first-time / developer-determined offer divulgation qoidalari).
5. *App Testing Requirements for Personal Accounts* (agar personal akkaunt bo‘lsa: 12 tester / 14 kun qoidasi).
