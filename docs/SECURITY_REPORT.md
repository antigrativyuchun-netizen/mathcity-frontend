# MathCity AI — Google Play Billing Xavfsizlik Hisoboti

## 1. Himoya Mexanizmlari (Implementatsiya Qilingan)

1. **Server-side Purchase Verification (Zero Trust):**
   - Frontend backend’ga faqat `purchaseToken` (va ixtiyoriy `intentId`) yuboradi; tarif, narx, chegirma va holatni Google Play Developer API (`purchases.subscriptionsv2.get`) javobidan faqat backend belgilaydi.
   - `Verify-before-Acknowledge`: Flutter `PlayBillingService` avval backend `/subscriptions/google-play/verify` dan tasdiq oladi, keyin `completePurchase` (acknowledge) chaqiradi. Backend tasdiqlamaguncha foydalanuvchi Pro/Max olmaydi.

2. **Token Egasi va Takroriy Foydalanishdan Himoya:**
   - `obfuscatedExternalAccountId`: foydalanuvchi ID’sidan SHA-256 HMAC hash hosil qilinadi (hech qanday shaxsiy PII Google’ga uzatilmaydi).
   - `purchaseTokenHash` PostgreSQL `google_play_purchases` jadvalida `UNIQUE` cheklovga ega: boshqa foydalanuvchi tokenini ishlatishga urinish HTTP `409 Conflict` bilan rad etiladi va xavfsizlik hodisasi loglanadi.
   - `linkedPurchaseTokenHash` indekslangan ustuni Pro → Max almashishida eski tokenni atomik tarzda yopadi.

3. **RTDN Webhook & Replay Attack Himoyasi:**
   - `/api/subscriptions/google-play/rtdn` endpointi Google Cloud Pub/Sub OIDC tokenini (`audience` va `serviceAccountEmail`) hamda ixtiyoriy tekshiruv tokenini verifikatsiya qiladi.
   - `google_play_notifications.messageId` `UNIQUE` cheklovi orqali qayta kelgan xabarlar (`replay`) idempotent tarzda o‘tkazib yuboriladi.
   - RTDN kelganda server baribir Google API’dan joriy holatni qayta so‘raydi.

4. **7 Kunlik 30% Chegirma Anti-Abuse:**
   - Chegirma oynasi foydalanuvchining serverda yaratilgan vaqti bo‘yicha hisoblanadi; qurilma soatini orqaga surish ta’sir qilmaydi.
   - Agar foydalanuvchi muddati tugagan yoki allaqachon ishlatilgan `new-user-30` offer bilan xarid yuborsa, backend `409 Conflict` qaytaradi.

5. **Play Flavor Tashqi To‘lov Blokirovkasi:**
   - Android `--flavor play` ilovasi barcha HTTP so‘rovlarga `X-App-Flavor: play` sarlavhasini qo‘shadi (`ApiClient`).
   - Backend `/api/payments/create-order` va `/api/payments/click/create-invoice` endpointlari `play` flavor’dan kelgan so‘rovni `403 EXTERNAL_PAYMENT_BLOCKED_ON_PLAY` bilan rad etadi (server-to-server Click/Payme webhook callback’lariga ta’sir qilmaydi).
   - Flutter darajasida `PaymentPolicy` `/payment/add`, `AddPaymentScreen`, Click/Payme URI va deep link’larni `MathCityProScreen` / yagona `SubscriptionCheckoutSheet` oqimiga yo‘naltiradi; eski qora Click/Payme to‘lov oynasi butunlay olib tashlangan va ilovada birorta bank karta formasi mavjud emas.

6. **Rate Limiting va Maxfiy Kalitlar:**
   - Google Play `/intent`, `/verify`, `/restore` endpointlari persistent rate limiting bilan himoyalangan.
   - `.gitignore` `.env`, `*.jks`, `key.properties`, `google-play-service-account*.json`, backup fayllarini GitHub’dan chiqarib tashlaydi.

---

## 2. Qolgan Xavf va Cheklovlar (`BLOCKED`)

- Google Play Console akkaunti ochilmagani sababli `subscriptionsv2.get` va real Pub/Sub OIDC imzosi production Google serverlariga qarshi sinovdan o‘tkazilmagan (faqat Jest unit/integration testlarda `GooglePlayClient` interfeysi orqali tekshirildi).
- UZS narxlari Google Play tomonidan mahalliy hisobda qanday konvertatsiya qilinishi Console ochilgach tekshiriladi.
