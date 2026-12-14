# MathCity AI — Render Backend 24/7 Doimiy Ishlash va PostgreSQL Saqlash Qo‘llanmasi

Ushbu hujjat Render’dagi `mathcity-ai-api` (Docker, Frankfurt) va `mathcity-ai-db` (PostgreSQL 18) servislarini uyqu rejimisiz (**always-on**), ma’lumotlar yo‘qolish xavfisiz hamda Google Play Billing / RTDN talablariga mos holda yuritish bo‘yicha bosqichma-bosqich qo‘llanmadir.

---

## ⚠️ OGOHLANTIRISH: Bepul Render PostgreSQL 30 kunlik muddati

Render **Free PostgreSQL** tarifida quyidagi qat’iy cheklovlar mavjud:
1. **30 kunlik muddat:** Bepul baza yaratilgandan keyin **30 kun** o‘tgach avtomatik to‘xtatiladi (`suspended`).
2. **14 kunlik qo‘shimcha imkoniyat (grace period):** To‘xtatilgandan so‘ng taxminan **14 kun** ichida pullik tarifga o‘tkazmasangiz yoki dump olmasangiz, baza **butunlay va tiklab bo‘lmaydigan tarzda o‘chiriladi**.
3. **Avtomatik snapshot/backup yo‘q:** Bepul rejada Render kunlik zaxira nusxa (snapshot) olmaydi. Baza o‘chirilsa, barcha foydalanuvchilar, coin balanslari, obunalar va xarid yozuvlari yo‘qoladi.

> **Qoida:** Render bazasi muddati tugashidan kamida **7 kun oldin** quyidagi **Variant A** yoki **Variant B** ni bajaring va `scripts/backup_db.sh` bilan tashqi backup oling.

---

## Variant A (Tavsiya etiladi): Render pullik doimiy (Always-On) tarif

Production ilova (ayniqsa Google Play obunalari va 5–16 yoshli o‘quvchilar) uchun eng barqaror yechim.

### 1. Backend servisini (`mathcity-ai-api`) Starter tarifiga o‘tkazish
1. [Render Dashboard](https://dashboard.render.com/) ga kiring.
2. `mathcity-ai-api` servisini oching.
3. Chap menyudan **Settings** → **Instance Type** bo‘limiga o‘ting.
4. **Starter** (always-on, uyquga ketmaydi) rejasini tanlang va **Save** bosing.
   - *Eslatma:* Joriy narxlarni har doim rasmiy [Render Pricing](https://render.com/pricing) sahifasidan tekshiring (taxminiy ko‘rsatkichlar vaqt o‘tishi bilan o‘zgarishi mumkin).

### 2. PostgreSQL bazasini (`mathcity-ai-db`) pullik tarifga o‘tkazish
1. Baza muddati tugashidan **OLDIN** avval `scripts/backup_db.sh` yordamida lokal zaxira nusxa oling (xavfsizlik kafolati).
2. Render Dashboard → `mathcity-ai-db` → **Settings** → **Plan / Upgrade** bo‘limiga kiring.
3. Doimiy saqlash va avtomatik zaxira nusxalar yoqilgan pullik Postgres tarifini tanlang (narxni `https://render.com/pricing` dan tekshiring).
4. O‘tkazilgandan keyin `https://mathcity-ai-api.onrender.com/health/db` manzilidan `"db": "connected"` qaytishini tekshiring.

---

## Variant B (Vaqtinchalik bepul yechim): Warm-up Ping + Tashqi Muddatsiz Baza (Neon)

Agar hozircha pullik tarifga o‘tilmasa, quyidagi vaqtinchalik choradan foydalanish mumkin:

### 1. Backendni uyg‘oq saqlash (UptimeRobot / cron-job.org)
- Render Free Web Service 15 daqiqa so‘rovsiz qolsa uxlab qoladi.
- Bepul hisob oyiga **750 instance soat** beradi (1 ta web servis 31 kun × 24 soat = **744 soat** → bitta web servis uchun oy davomida yetadi; agar boshqa Free web servislar ham ishlayotgan bo‘lsa, soatlar bo‘lishiladi).
- **Sozlash:**
  1. [UptimeRobot](https://uptimerobot.com/) yoki [cron-job.org](https://cron-job.org/) da bepul monitor yarating.
  2. Monitor turi: **HTTP(s) GET**
  3. URL: `https://mathcity-ai-api.onrender.com/health` *(Eslatma: `/health` DB’ga bog‘liq emas va darhol 200 qaytaradi; kerak bo‘lsa DB holatini alohida `/health/db` dan kuzating).*
  4. Interval: **har 5–10 daqiqa**.
- **Cheklovlar:**
  - Render infratuzilmasi bepul servislarni istalgan paytda qayta ishga tushirishi (restart/rebalance) mumkin.
  - Ephemeral disk: konteyner qayta ishga tushganda lokal yuklangan vaqtinchalik fayllar o‘chadi (barcha muhim ma’lumotlar PostgreSQL’da saqlanishi shart).
  - SLA kafolati yo‘q.

### 2. Bazani muddatsiz bepul Postgres’ga (masalan, Neon) ko‘chirish tartibi
Agar `mathcity-ai-db` Free muddati tugayotgan bo‘lsa, ma’lumotlarni saqlab qolish uchun:

1. **Tayyorgarlik (Downtime yo‘q):**
   - [Neon](https://neon.tech/) da yangi bepul PostgreSQL loyihasi yarating (Frankfurt region `eu-central-1` tavsiya etiladi — `mathcity-ai-api` bilan bir hududda).
   - Neon connection string’ini (`postgresql://...?sslmode=require`) xavfsiz joyda saqlang (GitHub’ga qo‘ymang).
2. **Production backup olish:**
   ```bash
   export BACKUP_DATABASE_URL="<RENDER_EXTERNAL_DATABASE_URL>"
   ./scripts/backup_db.sh
   ```
3. **Neon bazaga restore qilish (2–5 daqiqa rejalashtirilgan tanaffus):**
   - Render `mathcity-ai-api` da yangi yozuvlar tushmasligi uchun vaqtinchalik texnik tanaffus vaqtida:
   ```bash
   pg_restore --no-owner --no-privileges --clean --if-exists \
     -d "<NEON_DATABASE_URL>" \
     ~/.mathcity-backups/production/mathcity_ai_<SANA>.dump
   ```
   - Qatorlar sonini (foydalanuvchilar, coinlar, obunalar) tekshiring.
4. **Prisma migration holatini tekshirish:**
   ```bash
   DATABASE_URL="<NEON_DATABASE_URL>" npx prisma migrate status
   ```
5. **Render Env yangilash:**
   - Render Dashboard → `mathcity-ai-api` → **Environment** → `DATABASE_URL` qiymatini Neon URL’iga almashtiring (`connection_limit=10&pool_timeout=15` backend kodi tomonidan avtomatik qo‘shiladi, agar URL’da yo‘q bo‘lsa).
   - **Save Changes** → avtomatik qayta deploy tugagach `https://mathcity-ai-api.onrender.com/health/db` dan `"db": "connected"` va `"repositorySynced": true` ekanini tekshiring.
6. **Qaytish (Rollback) yo‘li:**
   - Agar muammo chiqsa, eski Render `DATABASE_URL` qiymatini darhol qayta qo‘yib saqlang (eski Render bazasi o‘chirilmagunicha barcha ma’lumotlar joyida turadi).

---

## Backup va Lokal Restore Sinovi (`scripts/backup_db.sh`)

Skript maxfiy kalitni **faqat** `BACKUP_DATABASE_URL` muhit o‘zgaruvchisidan oladi, repozitoriy ichiga hech qachon fayl yozmaydi (`~/.mathcity-backups/production` ga saqlaydi) va fayl huquqini `chmod 600` qiladi.

> **Muhim:** Production bazaga qarshi ushbu buyruqlarni faqat o‘zingizning xavfsiz mahalliy terminaldan ishga tushiring.

### Backup olish:
```bash
read -s -p "BACKUP_DATABASE_URL: " BACKUP_DATABASE_URL && echo
export BACKUP_DATABASE_URL
./scripts/backup_db.sh
unset BACKUP_DATABASE_URL
```

### Bo‘sh lokal PostgreSQL bazasida restore sinovi:
```bash
createdb mathcity_restore_test
pg_restore --no-owner --no-privileges -d mathcity_restore_test ~/.mathcity-backups/production/mathcity_ai_*.dump
psql -d mathcity_restore_test -c "SELECT count(*) AS users FROM users;"
dropdb mathcity_restore_test
```

---

## Render Konfiguratsiyasi Tekshiruv Ro‘yxati (`mathcity-ai-api`)

- **Runtime:** Docker (`Dockerfile`, `0.0.0.0:$PORT` tinglanadi)
- **Health Check Path:** `/health` *(DB’siz tezkor HTTP 200)*
- **DB Readiness Endpoint:** `/health/db` *(PostgreSQL ulanishi va user cache sinxronizatsiyasi tayyor bo‘lsa 200, aks holda 503 `DB_UNAVAILABLE`)*
- **Auto-Deploy:** `Yes` (`main` branch’ga merge qilinganda)
- **Muhim Environment O‘zgaruvchilari (faqat nomlari):**
  - `NODE_ENV` (`production`)
  - `PORT` (Render avtomatik beradi, masalan `10000`)
  - `DATABASE_URL`
  - `JWT_SECRET`
  - `ADMIN_LOGIN`
  - `ADMIN_PASSWORD_HASH`
  - `ALLOWED_ORIGINS`
  - `APP_BASE_URL`
  - `GOOGLE_CLIENT_ID`, `GOOGLE_WEB_CLIENT_ID`, `GOOGLE_ANDROID_CLIENT_ID`, `GOOGLE_IOS_CLIENT_ID`, `GOOGLE_ALLOWED_CLIENT_IDS`
  - `PLAY_BILLING_ENABLED`, `PLAY_ALLOW_TEST_PURCHASES`, `GOOGLE_PLAY_PACKAGE_NAME`, `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`, `GOOGLE_PLAY_TOKEN_ENCRYPTION_KEY`, `GOOGLE_PLAY_TOKEN_HASH_KEY`, `GOOGLE_PLAY_ACCOUNT_ID_KEY`, `GOOGLE_PLAY_PUBSUB_AUDIENCE`, `GOOGLE_PLAY_PUBSUB_SERVICE_ACCOUNT_EMAIL`
  - `PREMIUM_LESSONS_MIN_TIER` (`max`)
  - `CHILD_SAFE_AI_PROVIDER_APPROVED` (`false`)

> **Prisma `migrate deploy` eslatmasi:** Runtime start’da `prisma migrate deploy` ishlayotgan bo‘lsa, agar oldingi migratsiyadan unresolved `P3009` qatori qolgan bo‘lsa u xatolik beradi (shu sababli production migratsiyalar alohida tekshiruvdan keyin qo‘llanishi shart). Yangi kodda foydalanuvchilar `migrate deploy` dan OLDIN darhol xotiraga yuklanadi (`server.ts`), shuning uchun login sovuq uyg‘onishda bloklanmaydi.

---

## 🔔 Google Play RTDN (Real-Time Developer Notifications) Eslatmasi

Google Cloud Pub/Sub orqali keladigan obuna yangilanishlari (`RENEWED`, `CANCELED`, `ON_HOLD`, `REVOKED`) ishonchli yetib kelishi uchun `https://mathcity-ai-api.onrender.com/api/subscriptions/google-play/rtdn` webhook manzili **doim erishiladigan (always-on)** bo‘lishi zarur. Free rejada server uxlab qolsa Pub/Sub push so‘rovlari kechikishi yoki timeout’ga tushishi mumkin — Play Store relizidan oldin **Variant A (Starter)** ga o‘tish tavsiya etiladi.
