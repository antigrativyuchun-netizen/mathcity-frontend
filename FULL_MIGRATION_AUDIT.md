# MathCity AI · Render → Supabase to‘liq migratsiya auditi

2026-12-12 · faqat o‘qish rejimi · frontend `3243af19` · backend `2afb3b5`.


## 0. Xulosa

**Umumiy holat — PARTIALLY COMPLETED. Production trafikini ko‘chirish — BLOCKED. Dalil bilan qabul qilingan tayyorlik 20% (10 mezondan 2 tasi).** Bugun Supabase’dan ommaviy katalog o‘qildi. Identifikatsiya, shaxsiy yozuvlar, to‘lovlar va maxfiy media hali birgalikda ishlab turgan mijoz orqali tasdiqlanishi kerak. Render asosiy yozuvchi bo‘lib qolishi kerak.

**Ro‘yxatga olingan noyob topilmalar — CRITICAL 0, HIGH 8.** Uchta HIGH funksional/ma’lumot topilmasi va beshta HIGH xavfsizlik topilmasi bor. Ochiq, tekshirib bo‘lmagan nazoratlar bu songa qo‘shilmadi.

Foiz quyidagi o‘nta teng vaznli qabul mezoniga tegishli. Har birida faqat tasdiqlangan to‘liq natija 1 ball oladi. Bu ishlab chiqishga sarflangan vaqt foizi emas.

| # | Qabul mezoni | Holat | Dalil |
|---|---|---|---|
| 1 | Hosted public dars va modul katalogi | COMPLETED | Jonli Edge GET 200, 26 modul, darslar total=411. Jonli SQL 411 dars (E). |
| 2 | Ikki migratsiya branch’ining mavjud regression CI’i | COMPLETED | Backend 48832802121, frontend 48834150123 success. Tekshirilgan commit va buyruqlar B ilovada. |
| 3 | Migratsiya tarixi, moliyaviy delta va yakuniy sinxronlash | PARTIALLY COMPLETED | 42 umumiy jadval, faol writer, 1 tugamagan Prisma yozuvi, 1 SQL checksum farqi (E). |
| 4 | Mavjud va yangi foydalanuvchi uchun kirish, tiklash va sessiya | PARTIALLY COMPLETED | 17 legacy user / 16 Auth / 16 mapping / 0 tasdiqlangan email. Flutter legacy login (D). |
| 5 | Progress, test, XP va coin yozuvlari | PARTIALLY COMPLETED | Katalog va balance GET bor. Edge faqat GET/OPTIONS qabul qiladi (B `supabase/functions/mathcity-v1/index.ts:54`). |
| 6 | AI generatsiya, tarix va tarif limiti | PARTIALLY COMPLETED | History RPC mavjud. Gemini so‘rovini bajaradigan Edge handler inventarda yo‘q (A). |
| 7 | To‘lov verifikatsiyasi, webhook va reconciliation | PARTIALLY COMPLETED | Legacy provider handlerlari bor. A ilovada Edge ekvivalenti yo‘q. |
| 8 | Media va realtime aloqasi | PARTIALLY COMPLETED | 1 yopiq bucket, 0 obyekt, Supabase Realtime publication’da 0 public jadval. Legacy /ws ishlatiladi (A, E). |
| 9 | Xavfsiz Flutter/admin Supabase release va qurilmalararo E2E | PARTIALLY COMPLETED | Release fayllari mavjud. Standart API Render, xavfsizlik kamchiliklari ochiq (D, F, 4-bo‘lim). |
| 10 | Tasdiqlangan trafik switch va rollback repetition | BLOCKED | FE `docs/PRODUCTION_CUTOVER.md:10`. Tekshirilgan final delta, provider E2E va cutover oynasi talab qilinadi. |

**Eng katta besh xavf**

1. Dars hodisalari va AI diagnostikasi boshqa o‘quvchining ma’lumotini ajratmaydi (S-01, S-02).
2. Auth migratsiyasida bitta legacy hisob bog‘lanmagan, 16 ta email tasdiqlanmagan va legacy recovery yetkazilishi tugallanmagan (E, D-02).
3. 359 Express registratsiyasidan 12 tasigagina Edge GET yo‘li mos keladi. To‘lov, tarif, progress va admin yozuvlarini hozir almashtirish xizmat uzilishi yoki hisoblarning ajralishiga olib kelishi mumkin (A, 2-bo‘lim).
4. Prisma jurnalida tugamagan migratsiya va checksum nomuvofiqligi bor. Render yozishni davom ettiryapti (D-01, E).
5. Eski admin credential’i Git tarixida va eski lokal buildda bor. Ishlayotgan secret versiyalari va tarqatilgan artefaktlar bilan bog‘liqligi ochiq (S-05, F).

**Qaror.** Render’ni parallel saqlash, yozuvlar uchun bitta authoritative backenddan foydalanish va 7-bo‘limdagi mezonlar dalil bilan yopilgachgina alohida cutover qarorini ko‘rib chiqish tavsiya etiladi. Audit davomida xizmat sotib olinmadi, resurs yoki test foydalanuvchi yaratilmadi.

## 1. Bajarilgan ishlar

### 1.1. Git holati

| Tekshiruv | Flutter/admin · F | Backend · B |
|---|---|---|
| Joriy branch · COMPLETED | `feature/supabase-full-migration`, `3243af19` | Xuddi shu branch, `2afb3b53` |
| Lokal / remote · COMPLETED | Lokal va tracking ref mavjud. Tracking `3243af19`, GitHub’da `eadc8235`, 4 commit oldinda. Ikkinchi mavjud klonda diff faqat `docs/API_REFERENCE.md`, `docs/DATABASE_MIGRATION_REPORT.md`, `docs/FINAL_MIGRATION_REPORT.md`. | Lokal, tracking va GitHub ref `2afb3b53` bir xil. |
| main bilan ajralish va diff | Lokal `main` bilan merge-base yo‘q, so‘ralgan uch nuqtali diff **BLOCKED**. `main` ildizi `72e47745`, migratsiyaniki `2e8942eb`, shallow=false. Ikki tipni to‘g‘ridan-to‘g‘ri taqqoslash 1 394 fayl. Tegishli `origin/main` bilan ajdod `d29f2642`, +34 commit, 138 fayl, +17 172/−6 155 (COMPLETED). | **COMPLETED** · lokal main va origin/main uchun ajdod `f2b28cd8`, +14 commit. 101 fayl, +125 937/−103 116. To‘liq stat B ilovada. |
| Boshlang‘ich status · COMPLETED | 3 modified: `docs/API_REFERENCE.md`, `docs/FINAL_MIGRATION_REPORT.md`, `scripts/backup_db.sh`. 1 untracked: `MATHCITY_FINAL_DEPLOYMENT_REPORT.md`. Staged 0, stash 0. | 1 modified: `data/rag_knowledge.json`. Untracked/staged 0. `stash@{0}` ham shu faylni o‘z ichiga oladi. |
| Billing va boshqa feature’lar | `feature/google-play-billing-v2` (9/0) va `feature/google-play-billing` (28/0) HEAD ajdodlari. Bu reflarda ikki tomonlama yangi fayl o‘zgarishi 0. Click/Payme, responsive, admin-realtime, lokal backup va Netlify branchlari boshqa ildizga mansub. Oddiy uch tomonlama konflikt prognozi **BLOCKED**. | Google Play v2 va Click/Payme nomli branchlar lokal/tracking va GitHub ro‘yxatida yo‘q. `origin/fix/audit-remediation` ajdod (+12/0). Yo‘q reflar uchun overlap **BLOCKED**. |
| Branch va commit ro‘yxati · COMPLETED | B ilovada barcha lokal, tracking, GitHub live branch va so‘nggi 20 commit. | B ilovada to‘liq ro‘yxat va stash. |

### 1.2. Tasdiqlangan texnik natijalar

| Holat | Natija va dalil |
|---|---|
| COMPLETED | **Statik inventar** — avtomatik tahlilda 290 deklaratsiya, 359 HTTP registratsiya, 358 noyob method/path. A ilovada har birining auth/admin talabi, handler va aniqlangan jadval yoki muqobil ma’lumot manbasi bor. |
| COMPLETED | **Hosted katalog** — ommaviy Edge `GET /health` 200, `GET /modules` 200 va 26 yozuv, `GET /lessons?page=1&limit=1` 200 va total=411. SQL bilan natija mos. |
| COMPLETED | **Jonli DB inventari** — Render PG 18.7 va Supabase PG 17.12, read-only rejim tasdiqlangan. E ilovada 67 ta jadval uchun count, RLS, PK/FK, indeks, trigger va ta’rif farqlari. |
| COMPLETED | **Regressiya** — aynan backend `2afb3b53` uchun asosiy Jest 1 292 o‘tgan, 0 yiqilgan, 6 skipped (50 suite o‘tgan, 1 skipped). Alohida qatorda 2 suite, 7 test o‘tgan; Deno 10/10. Frontendning docs-only yangilangan SHA’sida analyzer muammosiz, Flutter test 499/499, admin workflow muvaffaqiyatli. [Backend CI](https://github.com/antigrativyuchun-netizen/mathcity-backend/actions/runs/48832802121), [frontend CI](https://github.com/antigrativyuchun-netizen/mathcity-frontend/actions/runs/48834150123). |
| COMPLETED | **Maxfiy qiymatlarni qidirish** — joriy manba, web/admin, ochilgan APK/AAB va Git tarixida tekshirildi (F). Topilgan tarixiy credential joylari maskalangan. |

## 2. Tugallanmagan ishlar

### 2.1. Backend modullari

| Modul | Holat | Backend manbasi, qolgan ish |
|---|---|---|
| a. DB va pooling | PARTIALLY COMPLETED | Prisma PostgreSQL datasource `prisma/schema.prisma:1` va PrismaClient `src/db/client.ts:10`, env `src/config/env.ts:104`. Blueprint `render.yaml:22` Render DB’ni ulaydi. Supabase’dagi Edge SQL’ga PostgREST RPC orqali kiradi (`supabase/functions/mathcity-v1/index.ts:248`). Hosted S ga SQL ishladi. Ishlayotgan Express’ning Supabase pooler max connections, TLS va concurrency E2E tekshiruvi BLOCKED. |
| b. Auth | PARTIALLY COMPLETED | Express email/password, refresh `src/modules/auth/auth.routes.ts:401`, `:606`, `:665`, Google idToken `:166`, Apple token `:329`. Username case normalizatsiyasi va live unique indeks 5-bo‘limda. Supabase Auth import va private mapping mavjud. Legacy JWT va Supabase sessiyalarini Flutter bo‘ylab almashtirish, bitta Google-only user, Apple E2E va recovery ochiq (D-02). |
| c. Gemini AI Ustoz | PARTIALLY COMPLETED | Server provider chaqiruvi `src/modules/ai_teacher/ai.routes.ts:93, :129`, kvota `:252`; Pro default 50, Max so‘rov limiti ochiq (`src/modules/admin/platformConfigStore.ts:34`, `src/modules/ai_teacher/aiQuotaStore.ts:225`). Edge faqat history o‘qiydi. Generatsiya, parallel so‘rovlarda kvota, kamera/ovoz, tarqatilgan limiter va jonli provider env BLOCKED/UNVERIFIED. Kalit qiymati olinmadi. |
| d. Progress | PARTIALLY COMPLETED | `src/utils/repository.ts:2856` urinishni ochadi, `:2863` mavjud savollar bankini oladi, `:5464` mastery, `src/modules/activity/activity.routes.ts:30` streak. Edge katalog o‘qiydi, test/step/reward write yo‘q. Hosted 20 savol barcha darslarda bajarilmagan (D-06). |
| e. Rewards | PARTIALLY COMPLETED | Legacy coin/XP, daily-task, achievement va leaderboard’ning har bir yo‘li A da. `src/utils/repository.ts:3925` reyting mukofoti; balance uchun Edge `supabase/functions/mathcity-v1/index.ts:40`. Ledger write, ikki qurilma, kun almashishi va qayta yuborishda duplicate sinovi qolgan. |
| f. Billing | PARTIALLY COMPLETED | Click imzosi va settlement `src/modules/payments/click.routes.ts:141`, `:751`. Payme credential `:934`, callback `:1656`. Google subscriptionsv2/RTDN OIDC `src/billing/googlePlay.client.ts:103, :125`, verify `src/modules/subscriptions/googlePlay.routes.ts:113`. Upgrade va eski entitlement `src/utils/repository.ts:850`; expiry/reconciliation `src/server.ts:320`. Bular Express. Supabase webhook/worker va provider sandbox E2E yo‘q. |
| g. File storage | PARTIALLY COMPLETED | Profil `src/modules/students/profile.routes.ts:290`, support voice `src/modules/support/support.routes.ts:161`, umumiy admin media A da. Provider fallback `src/utils/cloudStorage.ts:496`. Jonli private image bucketda 0 obyekt. Avatar, e’lon va ovoz uchun bucket/policy/egalik, migratsiya manifesti va playback tasdig‘i yo‘q (D-03, S-04). |
| h. Realtime | PARTIALLY COMPLETED | `src/modules/support/support.socket.ts:48` legacy WS; dars SSE `src/modules/lessons/lessons.routes.ts:9`. Leaderboard REST va legacy yangilanishlar A/D da. S Realtime publication public table 0; support, leaderboard subscribe/reconnect, xabarlar izolyatsiyasi UNVERIFIED. |
| i. Background jobs | PARTIALLY COMPLETED | `src/server.ts:320` expiry va Play reconciliation, `:377` qo‘shimcha interval. Supabase’da pg_cron mavjud emas (E). Target scheduler, lock/retry va xizmat qayta ishga tushgach backlog uchun dalil yo‘q. |
| j. Build/test | COMPLETED (joriy branch CI) | Backend workflow `.github/workflows/migration-validation.yml:29` build/Jest, `:36` alohida PostgreSQL billing suite, `:53` Deno va `:55` SQL isolation/identity. Run 48832802121 aniq SHA’ga mos, natijalar 1.2-bo‘limda. Mahalliy `npm test`/build test fixture yoki dist yozadi; mavjud CI arxivi orqali ayni commit tekshirildi. |

### 2.2. Flutter va admin

D ilovada ekran → servis → endpoint xaritasi va build dalillari keltirilgan. Flutter `lib/core/network/api_client.dart:61` dagi Dio klienti `lib/core/config/app_config.dart:3` dagi Render standartiga bog‘langan. Admin `admin/index.html:7` va `admin/build.mjs:3` dan API bazasini oladi. Supabase uchun mustaqil release, auth yangilanishi, billing, support va offline yozuvlarni qayta yuborish **PARTIALLY COMPLETED**. Ishlayotgan mijoz trafikini Edge’ga o‘tkazish **BLOCKED**.

**COMPLETED · Ekran inventari.** `lib` bo‘yicha 51 ta `Screen` klassi, GoRouter’da 54 ta literal path va Support ichidagi to‘liq ekranli rasm oynasi tekshirildi. D ilovada manba qatori va backend bog‘liqligi, shuningdek navigatsiya aliaslari bor. Katalogni o‘qiy oladigan Edge hamda hali Render’ga yuboriladigan o‘zgarishlarni A inventari bilan birga o‘qish mumkin.

**BLOCKED · main bilan aniq regressiya deltasi.** GitHub Actions’da `origin/main` (`d29f2642`) SHA’si uchun 0 run qaytdi. Saqlangan baseline va post-import loglarida 499/499, lekin lokal baseline logida SHA yo‘q. Migratsiya branch’i bo‘yicha tasdiqlangan son — 499/499. Build/analyze/test buyruqlarining lokal keshlari, dist va test fixture’lari yozilishi sabab bu auditda CI jurnallari o‘qildi.

Eng so‘nggi GitHub commit statuslarida Vercel hamda `netlify/mathcityai/deploy-preview` va `netlify/mathcitai/deploy-preview` failure; `flutter-and-admin` success. Production host va uning SHA’si **UNVERIFIED**. [Frontend commit tekshiruvlari](https://github.com/antigrativyuchun-netizen/mathcity-frontend/commit/eadc8235d181f0f427530bce804b7208d9af2e71/checks).

## 3. Aniqlangan xatolar

Holat xatoni topish daliliga tegishli. Ta’sir darajasi kod va jonli katalogga asoslangan. Ishlayotgan Render deploy’ida har bir yo‘l bilan foydalanuvchiga haqiqiy zarar yetgani aniqlanmadi.

| ID | Og‘irlik | Holat | Joylashuvi, tavsif va tuzatish mezoni |
|---|---|---|---|
| D-01 | HIGH | COMPLETED | Ikkala `_prisma_migrations` da `20261202150000_add_house_store_finance_card_bonuses` tugamagan, rollback yo‘q; Render jurnalida SQLSTATE `42P01` va yetishmagan `payments` relation izi. `20261201180000_add_support_threads_and_messages` qayd etilgan SHA diskdan farq qiladi. Render status exit 1. SQL fayllarni saqlab, alohida reconciliation rejasini bo‘sh va snapshot nusxalarida isbotlash kerak (E). |
| D-02 | HIGH | COMPLETED | Legacy recovery token yaratiladi, handler muvaffaqiyat qaytaradi. Shu yo‘lda email/SMS yetkazish chaqiruvi yo‘q. Supabase Auth real recovery ham tasdiqlanmagan. B `src/modules/auth/auth.routes.ts:730`, D, E. Qabul mezoni — egasi tasdiqlangan kanalda bir martalik linkni olib, sessiyasini tiklaydi. |
| D-03 | HIGH | COMPLETED | B `src/utils/cloudStorage.ts:501` standart `mathcity-media` ni tanlaydi, `:519` public URL qaytaradi. Jonli yagona bucket `mathcity-ai-images` private, MIME cheklovi rasmlar uchun (B `supabase/migrations/20261211000300_private_media.sql:2`). Standart sozlamalar bilan support ovozi va xususiy rasm oqimining shartnomasi mos emas. Amaldagi override va provayder UNVERIFIED. |
| D-04 | LOW | COMPLETED | Admin CSV template undan oldingi dinamik question-ID handleriga tushadi (B `src/modules/admin/admin.routes.ts:3341`, `:3408`). Qabul mezoni — shablon marshruti CSV yuboradi. |
| D-05 | LOW | COMPLETED | Avatar PATCH ikki marta ro‘yxatga olingan (B `src/modules/students/profile.routes.ts:290`, `src/app.ts:204`). Alias egasi va regressiya sinovini aniq belgilash kerak. |
| D-06 | MEDIUM | COMPLETED | Hosted 411 darsning 230 tasida 20 tadan test savoli bor, 168 tasida 5 tadan, 1 tasida 10 ta, 12 tasida 15 tadan. F `lib/features/lessons/lesson_reader_screen.dart:1378` qat’iy «20 ta» matnini ko‘rsatadi. B `src/utils/repository.ts:2863` mavjud savollar ro‘yxatini ishlatadi. Talabga tegishli darslarning test bankini to‘ldirish va UI sonini server natijasiga bog‘lash kerak. |

## 4. Xavfsizlik muammolari

Bu bo‘limda so‘ralgan `PASS / FAIL / BLOCKED / UNVERIFIED` nazorat hukmi va umumiy ish holati alohida ko‘rsatiladi. Aniqlangan xatolarning identifikatorlari 3- va 4-bo‘limlar bo‘yicha noyob.

| ID | Og‘irlik | Hukm · status | Ta’sir, dalil va tavsiya etilgan tuzatish |
|---|---|---|---|
| S-01 | HIGH | FAIL · COMPLETED | Dars SSE kuzatuvchilari yagona to‘plamda, autentifikatsiyasiz ulanadi. Broadcast’da user ID, test/progress va coin/XP ma’lumotlari bor. Ommaviy katalog o‘zgarishlarini shaxsiy hodisalardan ajratib, faqat egasining sessiyasiga yo‘naltirish kerak. B `src/modules/lessons/lessons.routes.ts:9`, `:25`, `:178`, `:246`. |
| S-02 | HIGH | FAIL · COMPLETED | AI diagnostikasi autentifikatsiyalangan o‘quvchiga umumiy so‘rovlar ro‘yxatini qaytaradi. Yozuvda user ID va matn saqlanadi. Audit ko‘rinishini serverda admin roliga cheklash va o‘quvchi so‘rovlarini minimallashtirish kerak. B `src/modules/ai_teacher/ai.routes.ts:24`, `:484`, `src/utils/repository.ts:7219`, `:7230`. |
| S-03 | HIGH | FAIL · COMPLETED | Ommaviy account-deletion arizasi egasi tasdiqlanmasdan mos account’ning parental consent holatini REVOKED qiladi. Arizani qabul qilish va rozilikni o‘zgartirishni alohida, tasdiqlangan amallarga ajrating. B `src/modules/settings/settings.routes.ts:118`, `:131`. |
| S-04 | HIGH | FAIL · COMPLETED | Umumiy multipart upload foydalanuvchini tekshirmaydi, limit 200 MB. Lokal/DB media o‘qish yo‘lida obyekt egaligi tekshirilmaydi va ommaviy cache qo‘llanadi. Shu provayderga tushgan shaxsiy fayl uchun maxfiylik va resurs sarfi xavfi bor. Obyekt egasini tekshirish, kichik turga mos limit va xususiy yuklash havolasi talab etiladi. B `src/modules/media/media.routes.ts:40`, `:72`, `:93`, `:139`. |
| S-05 | HIGH | FAIL · COMPLETED | Git tarixida admin credential’i ishlatilgan. Eski lokal admin build’da lokal konfiguratsiya bilan aniq moslik bor. Operatsion egasi oldingi credential versiyalari bekor qilinganini va tarqatilgan buildlar almashtirilganini qiymatlarsiz tasdiqlashi kerak. F ilova. Production’da qayta ishlatilishi UNVERIFIED. |
| S-06 | MEDIUM | FAIL · COMPLETED | Legacy CORS credential bilan uchinchi tomon hosting domenlaridagi keng subdomainlarni qabul qiladi. Aniq ruxsat etilgan originlar va faol konfiguratsiya inventari kerak. CORS’ning o‘zi foydalanuvchi tokenini bermaydi. B `src/config/security.ts:41`, `:59`, `:64`, `:71`. |

### Nazoratlar

| Nazorat | Hukm · status | Dalil va ochiq savol |
|---|---|---|
| service_role joriy frontend, build va Git tarixida | PASS · COMPLETED, tekshirilgan formatlar doirasida | F ilova. 8 ta APK/AAB fayli, veb JS, admin HTML/JS va ikkala Git tarixi. Qidiruv to‘liq yo‘qlikning kriptografik isboti emas. |
| Frontendda faqat anon/publishable ishlatilishi | UNVERIFIED | Amaldagi Flutter klienti legacy API bilan ishlaydi. Tekshirilgan buildlarda literal Supabase public key ham aniqlanmagan. Production uchun imzolangan Supabase build va uning konfiguratsiya manbasi kerak. F, D. |
| API kalitlar server env’da, ignore va history | FAIL · PARTIALLY COMPLETED | Joriy server env wiring va gitignore F ilovada. Eski admin credential tarixi S-05. Provider console’dagi amaldagi secret versiyalari BLOCKED. |
| Gemini klientdan bevosita chaqirilmaydi | PASS · COMPLETED (tekshirilgan kod/artefakt) | B `src/modules/ai_teacher/ai.routes.ts:93, :129`, F ilova. Hosted Edge generatsiya va jonli provider config UNVERIFIED. |
| RLS va policy | PASS · COMPLETED (S bazaviy jadvallar) | Jonli 67/67 RLS. Public/auth/storage/private policy 0, anon/authenticated public table grants 0. Shuning uchun shaxsiy o‘qish huquqi SQL funksiyalari ichida chegaralanadi. Profile uchun auth.uid() mapping, AI history uchun conversation va message user FK qo‘llanadi (B `supabase/migrations/20261211000200_student_identity.sql:33`, `20261211000400_ai_history.sql:36`). [Supabase RLS](https://supabase.com/docs/guides/database/postgres/row-level-security). |
| RPC imtiyozlari | PASS · COMPLETED (tekshirilgan 6 RPC) | Jonli has_function_privilege natijasi: uch katalog funksiyasi anon va authenticated uchun; profile/history faqat authenticated va service_role uchun; legacy identity link faqat service_role uchun (uch rol doirasida). E. |
| A/B progress, coin, profil, AI, payment, support | FAIL · PARTIALLY COMPLETED | Legacy progress/balance va AI diagnostikasi S-01/S-02. Shaxsiy profil/history uchun Supabase mapping, base table deny va CI isolation fixture bor. Payment/coin write hamda support’da Edge ekvivalenti yo‘q, owner scope/attachment oqimining end-to-end tekshiruvi BLOCKED. Jonli A/B test credential’i taqdim etilmagan; haqiqiy foydalanuvchi nomidan kirilmadi. |
| Admin va rol | PASS · COMPLETED (legacy JWT middleware); UNVERIFIED (hosted E2E) | B `src/modules/admin/admin.routes.ts:79` JWT imzosini va `:103` ADMIN/SUPER_ADMIN rolini tekshiradi. Admin login ommaviy va limitli (`:129`), har route istisnolari A da. S Edge’da admin amallari yo‘q. |
| Click, Payme, Play verification va idempotency | UNVERIFIED · PARTIALLY COMPLETED | Click sign comparison va qayta to‘lovni aniqlash (B `src/modules/payments/click.routes.ts:151`, `:751`); Payme Basic credential constant-time (`:934`); Play OIDC `src/billing/googlePlay.client.ts:103, :125`, persistence `src/billing/googlePlay.billing.ts:647`. CI fixture o‘tgan. Hosted callback, refund, renewal va takror yetkazish uchun provider sandbox kerak. |
| JWT, rate limiting va CORS | UNVERIFIED · PARTIALLY COMPLETED | Legacy access standarti 15m, refresh 30d, rotatsiya/reuse tekshiruvi (B `src/modules/auth/sessionTokens.ts:33`, `:204`); Supabase tracked jwt_expiry 3600 (`supabase/config.jsonc:195`). HTTP global limiter va targeted limitlar bor (`src/app.ts:71`, `src/middleware/rateLimit.ts:12`). Faol deploy qiymatlari va instansiyalararo limit tekshirilmagan. CORS — S-06. |
| Bucket ommaviyligi | PASS · COMPLETED (hosted metadata); FAIL (legacy access design) | Hozir 1 private, 0 obyekt, storage policy 0; yetkazish kodi public URL yaratadi (D-03), lokal/DB yo‘li S-04. |

### Foydalanuvchi ma’lumotlari bo‘yicha dalillar

| Ma’lumot | Xavfsizlik hukmi va dalil |
|---|---|
| Profil | PASS · COMPLETED (CI fixture). B `supabase/tests/student_isolation.sql:61` va `:101` ikki shaxsning natijasi hamda himoyalangan maydonlar yo‘qligini tekshiradi. Hosted ikki sessiya bilan UNVERIFIED. |
| Coin | PASS · COMPLETED (SQL fixture) individual wallet ma’lumotini rol bo‘yicha tekshiradi va oddiy student yozuvini taqiqlaydi (B `supabase/tests/student_isolation.sql:82`). Legacy SSE orqali balance tarqalishi FAIL (S-01). |
| Progress | FAIL (legacy SSE, S-01). Shaxsiy progress uchun Supabase write endpoint NOT STARTED; ikki qurilmada yozuv/konflikt BLOCKED (B-02). |
| AI chat | PASS (CI history RPC), legacy diagnostika FAIL (S-02). B `supabase/migrations/20261211000400_ai_history.sql:36` va `:43` owner bo‘yicha message va conversation’ni cheklaydi. |
| To‘lov | PASS (CI fixture direct read rad, B `supabase/tests/student_isolation.sql:87`). Legacy Play purchase owner tekshiruvi `src/billing/googlePlay.billing.ts:549`. Hosted provider + student E2E BLOCKED (B-04). |
| Support | PARTIALLY COMPLETED · UNVERIFIED (E2E). Legacy tarix/o‘qishda req.user va talab qilingan userId tekshiriladi, yozishda server foydalanuvchisi olinadi (B `src/modules/support/support.routes.ts:67`, `:106`, `:260`). Umumiy media URL bilan yetkazishda FAIL (S-04); target support RPC yo‘q. |

## 5. Supabase va Render o‘rtasidagi farqlar

| Tekshiruv | Render | Supabase | Holat va talqin |
|---|---|---|---|
| PostgreSQL · public schema | 18.7, 42 jadval, 411 ustun | 17.12, 67 jadval, 720 ustun | COMPLETED · 42 umumiy, 25 faqat S da, faqat R da 0. Barcha public jadvallar va farq qilgan ta’riflar E ilovada. |
| PK / FK / UNIQUE constraint / index | 42 / 39 / 0 / 78 | 67 / 67 / 4 / 147 | COMPLETED · alohida unique indekslar index sonida, pg_constraint dan mustaqil. |
| RLS / policy / app trigger | 0/42, 0 policy, 0 app trigger | 67/67, 0 policy, 0 app trigger; storage’da 11 | COMPLETED · auth.users triggeri 0; ilova RPC va private mapping ishlatadi. Table grants, extension, enum tafsiloti E da. |
| Qatorlar | 487 | 7 671 | COMPLETED · umumiy jadvallarda R→S: courses 6→17, lessons 15→411, questions 180→6 299, sections 18→650. Yangi modules=26. Qolgan 38 umumiy jadvalning count’i mos. |
| Moliyaviy nazorat yig‘indisi | 17 wallet, 1 616 coin | 17 wallet, 1 616 coin | COMPLETED · SELECT agregati. Ledger va individual entitlement paritetini cutover snapshotida tasdiqlash qoladi. |
| Prisma | 9 legacy yozuv, shundan 1 tugamagan; status exit 1 | Xuddi shu 9 yozuv va 8 ta mustaqil Supabase migration | PARTIALLY COMPLETED · `20261119000000_init` tugagan, steps=0, checksum mos. Hozirgi CLI P3005/P3009 qaytarmadi. Failed row jurnalida ham bu literal kodlar yo‘q, `42P01` bor. Kelajak deploy natijasi UNVERIFIED; deploy bajarilmadi. D-01, E. |
| Kontent tafovuti | Legacy snapshot | Additive curriculum import | PARTIALLY COMPLETED · Oldingi import 15 darsdagi 151 farqli maydonni saqlagan. Bugungi count katalog ko‘lamini tasdiqladi. B `docs/STATIC_CURRICULUM_SYNC.md:38`, `:49`. FE dagi eski “15 hosted lesson” matni shu sabab eskirgan. |
| Auth, vaqt va ID | Legacy text ID, 16 bcrypt prefiksli credential | Auth UUID + 16 private mapping. Auth provider agregati email=16 | PARTIALLY COMPLETED · 1 Google-only user oldingi hisobotda. O‘tkaziladigan ID qiymatini majburiy uuid cast qilish mumkin emas. Ikkala sessiya UTC; timestamp semantikasini fixture bilan tekshirish kerak. E. |
| Realtime va jobs | Node /ws, worker intervallari | supabase_realtime public jadvallari 0, pg_cron extension topilmadi | COMPLETED · katalog holati. Broadcast yoki tashqi schedulerning faol konfiguratsiyasi UNVERIFIED. |

**COMPLETED · Jonli katalog va username tekshiruvi.** `public.lessons` sinflar 1→11 bo‘yicha mos ravishda 162, 79, 21, 21, 16, 16, 16, 20, 20, 20, 20. `public.modules` bo‘yicha 1-sinf 4/4 ta ochiq, 2-sinf 2/4, 3–11-sinflarning har biri 0/2 (`comingSoon=false` asosida). `questions.kind='test'` va `lessonId` bo‘yicha taqsimot D-06 da. `lower(username)` bo‘yicha dublikat guruhlar 0, `username_lower` mos kelmagan mavjud username 0. Ikkala DB’da `users_username_lower_key` unique indeksi bor. Yangi registratsiya raqobatidagi xulq hosted E2E bilan tekshirilmagan.

E ilova birma-bir taqqoslashni beradi. Source va destination tekshiruvlari mustaqil snapshotlar. Lokal `pg_service.conf` ichida faqat Render read-only profili bor. Supabase’da CLI’ning hosted read-only tranzaksiyasi ishladi. [Supabase ulanish rejimlari](https://supabase.com/docs/guides/database/connecting-to-postgres).


## 6. Keyingi migratsiya bosqichlari

Quyidagi ishlar reja. Hajm muhandis-kunlarda qo‘pol baho. Provider tasdig‘i va store review uchun kutish vaqti kiritilmagan. Har bosqichni alohida reliz qilish va qabul mezonini saqlash mumkin.

| Bosqich va joriy holat | Bog‘liqlik, ish va hajm | Xavf, parallel ishlash va rollback |
|---|---|---|
| 1. Maxfiylik va credential · PARTIALLY COMPLETED | S-01…S-06 dalillari. Owner bilan secret versiyalari/eskirgan buildlarni inventarlash, private event/media va consent chegaralarini tuzatish. 3–6 kun. | HIGH. Amaldagi holatda Render yozuvchi. Tuzatilgan reliz uchun rollback nomzodi ham shaxsiy ma’lumotlarni izolyatsiya qilish testidan o‘tishi shart. |
| 2. DB tarixi va qayta tiklash · PARTIALLY COMPLETED | D-01, E. Immutable migrationlar va tarqatilgan tarixni solishtirish, alohida forward reconciliation hamda qaror yozuvi. Snapshot restore va UTC, ID, enum, checksum manifesti. 3–6 kun. | HIGH. Barcha ishlar izolyatsiyalangan nusxada boshlanadi. Oldingi snapshot va audit jurnali orqali qaytish. |
| 3. Auth va Flutter sessiya · PARTIALLY COMPLETED | 1, 2. Email recovery, ishonchli Google/Apple subject, redirect/fingerprint va 1 legacy mapping bo‘yicha kelishuv; username/refresh/session almashinuvi. 4–8 kun. | HIGH. Sinov guruhi va eski mijoz sessiyalari uchun alohida yo‘naltirish. Tokenlarni aralashtirmasdan legacy login’ga qaytish. |
| 4. Dars, progress, coin va o‘yinlar · PARTIALLY COMPLETED | 2, 3. A/D xaritasi asosida o‘quvchi yozuvlari, testni topshirish, ledger idempotency, leaderboard va offline konflikt qoidasi. 8–18 kun. | HIGH. Render yagona writer; shaxssizlangan parallel read taqqoslash. Kelishmovchilikda target read’ni o‘chirish. |
| 5. Storage, support va realtime · PARTIALLY COMPLETED | 1, 3. Media turlarini ajratish, obyekt inventari + checksum, owner/rol asosida qisqa muddatli signed URL, private chat va reconnect. 4–8 kun. | HIGH. Fayllarni qo‘shimcha nusxalash, manbadagi obyektlarni saqlash. Route rollback uchun obyekt mapping manifesti kerak. |
| 6. AI va provider billing/jobs · PARTIALLY COMPLETED | 2–5. Gemini entitlement/limitlar, Click/Payme/Play verifier, RTDN, expiry, dedup ledger va qayta ishlovchi job. 8–16 kun. | HIGH. Sandboxda tekshiruv, production webhook uchun bitta consumer. O‘tishda provider eventlar saqlanadi. Bekor qilishda shu ledger orqali idempotent replay. |
| 7. Admin, Flutter relizlari va kengaytirilgan E2E · PARTIALLY COMPLETED | 3–6. Rol bo‘yicha konsol, support/moliya/hisobot, dev/staging/prod manzillari, imzolangan APK/AAB/web va eski versiya mosligi. 5–10 kun. | HIGH. Admin preview va kichik guruh; amaldagi klient uchun compatibility URL saqlanadi. Relizni to‘xtatish va API routing’ni qaytarish imkoniyati. |
| 8. Yakuniy delta, trafik va kuzatuv · BLOCKED | 1–7, biznes egasi oynasi, restore sinovi va reconciliation. Sinov uchun 2–4 kun, kesish oynasi rehearsal’dan keyin belgilanadi. | HIGH. R va S parallel **o‘qiydi**. Oldin R writer, freeze + delta/backlog tekshiruvidan keyin bitta S writer. Rollback zarur bo‘lsa S yozuvlarini muzlatish, yangi payment/coin/media/auth deltalarini saqlash va R bilan solishtirish, so‘ng webhook/API’ni R ga qaytarish. Qayta yo‘naltirishning o‘zi yangi yozuvlarni ko‘chirmaydi. |

## 7. Har bosqich uchun qabul sinovlari

Joriy holat dalillar bilan berilgan. Rejadagi yozuvli sinovlar faqat alohida, sintetik staging muhitida. Quyidagi amallar audit davomida boshlanmadi.

| #, holat | Kirish sharti va mas’ul | Sinov, buyruq yoki SQL | Kutiladigan natija va PASS mezoni |
|---|---|---|---|
| 1 · PARTIALLY COMPLETED | Security/backend. Tuzatilgan branch, ikkita oldindan yaratilgan sintetik o‘quvchi, bir admin, rollar fixture’i. | CI’dagi `supabase/tests/student_isolation.sql` va `tests/securityAndIsolation.test.ts` ni izolyatsiyada ishga tushirish; private event, diagnostika, consent va media egasi uchun regressiya qo‘shish. `gitleaks git --redact`, release artefaktlarini F usulida skanlash. | Faqat egasining shaxsiy ma’lumoti ko‘rinadi, tasdiqlanmagan ariza consent’ni o‘zgartirmaydi, umumiy broadcast’da shaxsiy maydon 0. Tarqatiladigan fayllarda faol maxfiy qiymat 0; tarixiy signal uchun revokatsiya dalili bor. |
| 2 · PARTIALLY COMPLETED | DBA. R/S read-only servis, tiklangan synthetic/snapshot staging, immutable migration katalogi. | `prisma migrate status`, `SELECT migration_name,finished_at,rolled_back_at FROM public._prisma_migrations`, `SELECT count(*) FROM public.coin_wallets`; `scripts/verify-sync.sh` dagi hash/vakolat doirasini maqsadli import manifestiga moslash. | Har ikki tarixning egasi ma’lum; failed/checksum farqlari bo‘yicha tasdiqlangan reconciliation; biznes qator/ledger/sequence/mapping farqi 0. Qo‘shimcha curriculum qatorlari hujjatlashtirilgan. Restore’dan keyin nazorat summalari mos. |
| 3 · PARTIALLY COMPLETED | Auth/mobile. Tasdiqlangan staging SMTP va OAuth, Play App Signing SHA-1, Apple bundle va callback, nazoratdagi accountlar. | Oddiy UI: register/login, email recovery, Google va Apple tasdiqlash/bekor qilish, access expiry → refresh → logout, keyin ikkinchi qurilma. `flutter test test/auth_flow_test.dart` hamda `supabase/tests/auth_identity_link.sql`. | Bitta legacy ID faqat bitta Auth UID bilan, email bo‘yicha asossiz bog‘lanish 0. Case variant username ikkinchi marta ochilmaydi; eski refresh rad qilinadi. |
| 4 · PARTIALLY COMPLETED | Backend/mobile. Catalog fixture, 2 qurilma, 20 savolli mini-test, onlayn/offlayn o‘tishlar. | Modul va darsni ochish, urinishni pause/resume, 20-javobdan so‘ng topshirish, bir urinishni qaytadan yuborish, logout/login, ikkinchi qurilmada o‘qish. `flutter test test/lessons_module_v9_test.dart`, `supabase/tests/lesson_catalog_read.sql`. | Mastery/streak bir xil, server ledgerda bitta mukofot, ikki qurilmada ayni balans va progress; reconnect takroriy mukofot bermaydi. Katalog savol javoblarini oshkor qilmaydi. |
| 5 · PARTIALLY COMPLETED | Storage/support. Clonelangan private bucket, sintetik avatar/audio/e’lon va ishonchli admin. | UI orqali media va support yuborish, egasining media ko‘rishi, admin reply, reconnect va signed URL muddatini tekshirish. `SELECT id,public FROM storage.buckets`; publication jadvalini metadata orqali tekshirish. | Fayl checksum va MIME mos, private audio faqat egasi/admin uchun, public e’lon belgilangan auditoriyaga, reconnectdan so‘ng message yo‘qolmaydi va dublikat 0. |
| 6 · PARTIALLY COMPLETED | Billing/AI. Provider sandbox, test SKU, synthetic ledger va boshqariladigan vaqt. | `npm test -- tests/billingPersistence.test.ts tests/googlePlayBilling.test.ts`, Click/Payme fixture suite; rasmiy sandbox oqimida purchase→renew→plan change→expire/refund va duplicate event. AI fixture’da Pro 50/kun va keyingi so‘rov, Max, tarif tugashi va qayta ishga tushgan worker. | Faqat server tekshirgan hodisa entitlement beradi; bitta hodisa → bitta ledger yozuvi. Noto‘g‘ri provider tasdig‘i rad, summa/valyuta mos, qayta ishlashda dublyaj 0. AI provider kaliti serverda, tarif/kvota kutilgan natijaga teng. |
| 7 · PARTIALLY COMPLETED | Release/admin. Approved staging host, Play/standalone config, signing va rol fixture. | `flutter analyze --no-pub`, `flutter test --no-pub`, `flutter build web`, `flutter build apk --flavor play` va `flutter build appbundle --flavor play`. Admin staging buildda login/support/finance/ads/reports’ni tekshirish. | Build va testlar o‘tadi, signed artefaktning konfiguratsiyasi/commit SHA qayd etiladi. Staging tarmoq kuzatuvida kutilgan API/WS ishlaydi; admin va student rollari ajratiladi. |
| 8 · BLOCKED | SRE/DBA/product. Tasdiqlangan maintenance oynasi, ikkala snapshot, provayder bilan replay va fallback imkoniyati. | Rehearsal: bitta writerni muzlatish, yakuniy delta va webhook backlog’ini solishtirish, nazorat trafikini yo‘naltirish, kuzatish, keyin sinov rollback. `SELECT count(*),coalesce(sum(balance),0) FROM public.coin_wallets` hamda payment event va media checksum reconciliation. | Yo‘qolgan yoki ikki marta yozilgan payment/coin/support hodisasi 0; eski va yangi klientda kritik flow’lar o‘tadi. Qaytishdan keyingi delta ham mos. O‘lchangan RPO/RTO egasi bilan kelishiladi. |

## Ilova A. HTTP va WebSocket inventari

**COMPLETED — statik inventar.** Backend `2afb3b5` da TypeScript Compiler API orqali `src/app.ts` va u import qilgan routerlardagi `get/post/put/patch/delete/options/all` chaqiriqlari, `use` prefikslari, massiv aliaslari va `req.url` orqali qayta yo‘naltirishlar hisoblandi. 290 ta deklaratsiya → **359 ta HTTP registratsiya** → **358 ta takrorlanmaydigan metod va yo‘l andozasi**. `PATCH /api/students/avatar` `src/modules/students/profile.routes.ts:290` va `src/app.ts:204` da takrorlangan. `docs/API_REFERENCE.md:32` dagi ro‘yxatning registratsiya soni mos.

`ALL` Express ro‘yxatida bitta yozuv hisoblanadi. Implicit `HEAD`, middleware `express.static` tarqatadigan har bir fayl va Express avtomatik `OPTIONS` alohida sanalmadi. Beshta explicit health/readiness registratsiyasi, CORS preflight va web fallbacklar 359 ichida. Web fayllari `webStaticPath` mavjudligiga bog‘liq (`src/app.ts:251`). Payme yo‘li uchun `PAYME_ENDPOINT_PATH` ning standart qiymati olindi (`src/app.ts:171`). Alohida admin/web serverlaridagi `/api` proksisi shu backendga uzatadi (`src/adminServer.ts:10`, `src/webAppServer.ts:10`).

**Qamrov.** `LEGACY` — Express implementatsiyasi bor, tekshirilgan Edge routerida mos handler topilmadi. `HYBRID` — legacy handler bilan birga mos Edge GET bor yoki legacy chaqiriq zanjiri shartli Supabase Storage kodiga kirishi mumkin. Raqamlar tegishlicha **326 va 33** (12 ta GET mosligi, 21 ta shartli Storage, kesishma 0). Faqat Supabase bajaradigan (`SUPABASE`) Express registratsiyasi topilmadi. Ushbu ro‘yxatdagi `LEGACY` marshrutlarning mos Edge handlerini ko‘chirish `NOT STARTED`. Funksional tenglik, amalda ishlayotgan provider va joriy traffic marshrutlash `UNVERIFIED`.

**Supabase tomonidagi jadvallar.** `supabase/functions/mathcity-v1/index.ts:32` optional `/api` prefiksini olib tashlaydi. Manbadagi 12 Edge GET andozasidan 11 tasi legacy andozalari bilan me’yorlashtirilganda mos keladi. Legacy `/health` va `/api/health` ikkalasi ham bitta Edge andozasiga keladi. Edge’dagi `/lessons/modules/:id` uchun Express’da alohida handler topilmadi. Edge `/health` DB’ni tekshirmaydi (`index.ts:65`), Render health esa tekshiradi (`src/app.ts:75`).

| Edge GET guruhi | SQL yoki boshqa manba | Dalil (backend) |
|---|---|---|
| `/students/me`, `/coins/balance` | `mathcity_private.user_identities`, `users`, `student_profiles`, `coin_wallets` | `supabase/migrations/20261211000200_student_identity.sql:13`, `supabase/functions/mathcity-v1/index.ts:248` |
| `/ai/conversations`, `/ai/conversations/:id` | Yuqoridagi identifikatsiya hamda `ai_conversations`, `ai_messages` | `supabase/migrations/20261211000400_ai_history.sql:13` |
| `/lessons` | Shu identifikatsiya hamda `lessons`, `sections`, `lesson_progress` | `supabase/migrations/20261211000700_lesson_catalog_read.sql:15` |
| `/modules`, `/modules/:id`, `/modules/:id/lessons` hamda ularning `/lessons` prefiksli aliaslari | `mathcity_private.user_identities`, `users`, `modules`, `lessons`, `lesson_progress`, darslar variantida `subscriptions` | `supabase/migrations/20261211000800_module_catalog_read.sql:21`, `:99`, `:112` |
| `/health` | DB murojaati yo‘q | `supabase/functions/mathcity-v1/index.ts:65` |

**Metod va jadval ustunlari.** `Jnn` ushbu ilova oxiridagi PostgreSQL jadval nomlari to‘plamiga ishora qiladi. Har bir handler va TypeScript yecha olgan loyiha ichidagi funksiyalar rekursiv ko‘rildi. Prisma delegate, literal `include/select` munosabati va aniq SQL jadval nomlari `prisma/schema.prisma` dagi `@@map` bilan solishtirildi. Shartli yo‘llar, yozib qo‘yish va fallbacklar yig‘indisi berilgan. `RAM` yoki `fayl` ilova holatini ko‘rsatadi. `SQL aniqlanmadi` o‘sha biznes handlerida statik bog‘lanish topilmaganini bildiradi. Dinamik dispatch, DB triggerlari, cascade va real so‘rovlar izi `UNVERIFIED`.

JWT talab qilingan satrlarga umumiy `authMiddleware` ham qo‘shiladi. Token mavjud bo‘lganda ixtiyoriy middleware ham foydalanuvchi huquqlarini tekshiradi. Faqat shu qatlamdagi aniqlangan mumkin bo‘lgan jadvallar `users`, `subscriptions`, `subscription_plans`, `subscription_history`, `tariff_history`, `google_play_purchases` (`src/middleware/auth.ts:12`, `:89`, `src/billing/googlePlay.billing.ts:518`). Admin roli `src/modules/admin/admin.routes.ts:79` da tekshiriladi. `ochiq` mavjud sessiya talab qilinmasligini bildiradi. Payme Basic to‘lov protokoliga tegishli, handler `ALL` qabul qilib POST bo‘lmagan amaliyotni xato bilan yakunlaydi (`src/modules/payments/click.routes.ts:1622`).

| Guruh | Registratsiyalar | LEGACY | HYBRID |
|---|---:|---:|---:|
| web va CORS | 10 | 10 | 0 |
| health | 5 | 3 | 2 |
| auth | 22 | 21 | 1 |
| eligibility | 1 | 1 | 0 |
| lessons | 12 | 9 | 3 |
| modules | 3 | 0 | 3 |
| practice | 5 | 5 | 0 |
| games | 24 | 24 | 0 |
| ai | 22 | 18 | 4 |
| city | 6 | 6 | 0 |
| coins | 1 | 0 | 1 |
| xp | 1 | 1 | 0 |
| tasks | 12 | 12 | 0 |
| achievements | 2 | 2 | 0 |
| analytics | 4 | 4 | 0 |
| profile | 6 | 6 | 0 |
| activity | 4 | 4 | 0 |
| settings | 13 | 9 | 4 |
| students | 10 | 9 | 1 |
| leaderboard | 6 | 6 | 0 |
| subscriptions | 4 | 4 | 0 |
| googlePlay | 6 | 6 | 0 |
| admin | 137 | 127 | 10 |
| payments | 9 | 9 | 0 |
| billing | 1 | 1 | 0 |
| media | 3 | 2 | 1 |
| exercises | 1 | 1 | 0 |
| announcements | 12 | 12 | 0 |
| pricing | 1 | 1 | 0 |
| offer | 3 | 3 | 0 |
| promotions | 2 | 2 | 0 |
| proLessons | 3 | 3 | 0 |
| support | 8 | 5 | 3 |
| **Jami** | **359** | **326** | **33** |

### web va CORS

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| OPTIONS | `*` | `corsMiddleware (src/config/security.ts:90)` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |
| GET | `/admin` | `src/app.ts:228` | ochiq | yo‘q | fayl | LEGACY |
| GET | `/admin/*` | `src/app.ts:228` | ochiq | yo‘q | fayl | LEGACY |
| GET | `/privacy.html` | `src/app.ts:264` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |
| GET | `/privacy-policy.html` | `src/app.ts:264` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |
| GET | `/terms.html` | `src/app.ts:268` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |
| GET | `/terms-of-service.html` | `src/app.ts:268` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |
| GET | `/account-deletion.html` | `src/app.ts:272` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |
| GET | `/delete-account.html` | `src/app.ts:272` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |
| GET | `*` | `src/app.ts:277` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |

### health

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/health` | `src/app.ts:75` | ochiq | yo‘q | SQL aniqlanmadi | HYBRID · Edge GET |
| GET | `/ready` | `src/app.ts:100` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |
| GET | `/health/live` | `src/app.ts:109` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |
| GET | `/health/ready` | `src/app.ts:114` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |
| GET | `/api/health` | `src/app.ts:123` | ochiq | yo‘q | SQL aniqlanmadi | HYBRID · Edge GET |

### auth

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| POST | `/api/auth/register` | `src/modules/auth/auth.routes.ts:401` | ochiq | yo‘q | J24 | LEGACY |
| POST | `/api/auth/login` | `src/modules/auth/auth.routes.ts:606` | hisob paroli | yo‘q | J30 | LEGACY |
| POST | `/api/auth/refresh` | `src/modules/auth/auth.routes.ts:665` | refresh token | yo‘q | J30 | LEGACY |
| POST | `/api/auth/logout` | `src/modules/auth/auth.routes.ts:711` | refresh ixtiyoriy | yo‘q | J54 | LEGACY |
| POST | `/api/auth/logout-all` | `src/modules/auth/auth.routes.ts:720` | JWT | yo‘q | J54 | LEGACY |
| POST | `/api/auth/forgot-password` | `src/modules/auth/auth.routes.ts:730` | ochiq | yo‘q | J34 | LEGACY |
| POST | `/api/auth/reset-password` | `src/modules/auth/auth.routes.ts:762` | reset token | yo‘q | J31 | LEGACY |
| POST | `/api/auth/google` | `src/modules/auth/auth.routes.ts:800` | Google tasdig‘i | yo‘q | J30 | LEGACY |
| GET | `/api/auth/me` | `src/modules/auth/auth.routes.ts:977` | JWT | yo‘q | J33 | LEGACY |
| POST | `/api/auth/apple` | `src/modules/auth/auth.routes.ts:1018` | Apple tasdig‘i | yo‘q | J30 | LEGACY |
| POST | `/api/auth/apple/callback` | `src/modules/auth/auth.routes.ts:1154` | Apple tasdig‘i | yo‘q | J31 | LEGACY |
| GET | `/api/auth/username-available` | `src/modules/auth/auth.routes.ts:1425` | ochiq | yo‘q | RAM users | LEGACY |
| GET | `/api/auth/check-username` | `src/modules/auth/auth.routes.ts:1425` | ochiq | yo‘q | RAM users | LEGACY |
| GET | `/api/auth/username-suggestions` | `src/modules/auth/auth.routes.ts:1481` | ochiq | yo‘q | RAM users | LEGACY |
| POST | `/api/auth/complete-profile` | `src/modules/auth/auth.routes.ts:1497` | JWT | yo‘q | J25 | LEGACY |
| POST | `/api/auth/complete-onboarding` | `src/modules/auth/auth.routes.ts:1497` | JWT | yo‘q | J25 | LEGACY |
| DELETE | `/api/auth/account` | `src/modules/auth/auth.routes.ts:1587` | JWT | yo‘q | J02 | HYBRID · Storage |
| GET | `/api/auth/parental-consent` | `src/modules/auth/auth.routes.ts:1634` | JWT | yo‘q | J47 | LEGACY |
| POST | `/api/auth/parental-consent` | `src/modules/auth/auth.routes.ts:1646` | JWT | yo‘q | J47 | LEGACY |
| POST | `/api/auth/parental-consent/revoke` | `src/modules/auth/auth.routes.ts:1666` | JWT | yo‘q | J48 | LEGACY |
| GET | `/api/users/check-username` | `src/app.ts:188 → src/modules/auth/auth.routes.ts:1425` | ochiq | yo‘q | RAM users | LEGACY |
| GET | `/api/users/username-available` | `src/app.ts:188 → src/modules/auth/auth.routes.ts:1425` | ochiq | yo‘q | RAM users | LEGACY |

### eligibility

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| POST | `/api/eligibility/check` | `src/modules/eligibility/eligibility.routes.ts:16` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |

### lessons

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/lessons/stream` | `src/modules/lessons/lessons.routes.ts:25` | ochiq | yo‘q | SQL aniqlanmadi | LEGACY |
| GET | `/api/lessons` | `src/modules/lessons/lessons.routes.ts:45` | ixtiyoriy JWT | yo‘q | RAM lessons | HYBRID · Edge GET |
| GET | `/api/lessons/modules` | `src/modules/lessons/lessons.routes.ts:145` | ixtiyoriy JWT | yo‘q | RAM activeTestAttemptByKey, lessonStepProgress, lessons, modules, testAttempts, users | HYBRID · Edge GET |
| GET | `/api/lessons/modules/:id/lessons` | `src/modules/lessons/lessons.routes.ts:155` | ixtiyoriy JWT | yo‘q | RAM activeTestAttemptByKey, lessonStepProgress, lessons, testAttempts, users | HYBRID · Edge GET |
| POST | `/api/lessons/:id/step` | `src/modules/lessons/lessons.routes.ts:166` | JWT | yo‘q | J44 | LEGACY |
| POST | `/api/lessons/:id/test/start` | `src/modules/lessons/lessons.routes.ts:199` | JWT | yo‘q | J60 | LEGACY |
| POST | `/api/lessons/:id/test/save` | `src/modules/lessons/lessons.routes.ts:216` | JWT | yo‘q | J60 | LEGACY |
| POST | `/api/lessons/:id/test/submit` | `src/modules/lessons/lessons.routes.ts:234` | JWT | yo‘q | J19 | LEGACY |
| GET | `/api/lessons/:id` | `src/modules/lessons/lessons.routes.ts:274` | ixtiyoriy JWT | yo‘q | RAM activeTestAttemptByKey, lessonStepProgress, lessons, testAttempts, users | LEGACY |
| GET | `/api/lessons/:id/sections/:sectionId` | `src/modules/lessons/lessons.routes.ts:344` | JWT | yo‘q | RAM lessons | LEGACY |
| POST | `/api/lessons/:id/sections/:sectionId/complete` | `src/modules/lessons/lessons.routes.ts:379` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/lessons/:id/complete` | `src/modules/lessons/lessons.routes.ts:434` | JWT | yo‘q | J20 | LEGACY |

### modules

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/modules` | `src/modules/lessons/modules.routes.ts:12` | ixtiyoriy JWT | yo‘q | RAM activeTestAttemptByKey, lessonStepProgress, lessons, modules, testAttempts, users | HYBRID · Edge GET |
| GET | `/api/modules/:id` | `src/modules/lessons/modules.routes.ts:27` | ixtiyoriy JWT | yo‘q | RAM activeTestAttemptByKey, lessonStepProgress, lessons, modules, testAttempts, users | HYBRID · Edge GET |
| GET | `/api/modules/:id/lessons` | `src/modules/lessons/modules.routes.ts:47` | ixtiyoriy JWT | yo‘q | RAM activeTestAttemptByKey, lessonStepProgress, lessons, testAttempts, users | HYBRID · Edge GET |

### practice

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/practice/session` | `src/modules/practice/practice.routes.ts:38` | JWT | yo‘q | RAM req.user | LEGACY |
| GET | `/api/practice/test` | `src/modules/practice/practice.routes.ts:96` | JWT | yo‘q | RAM req.user | LEGACY |
| POST | `/api/practice/submit` | `handleAnswerSubmission (src/modules/practice/practice.routes.ts:145)` | JWT | yo‘q | J18 | LEGACY |
| POST | `/api/practice/answer` | `handleAnswerSubmission (src/modules/practice/practice.routes.ts:145)` | JWT | yo‘q | J18 | LEGACY |
| POST | `/api/practice/test/submit` | `src/modules/practice/practice.routes.ts:213` | JWT | yo‘q | J18 | LEGACY |

### games

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/games/status` | `src/modules/games/games.routes.ts:13` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/games/start` | `src/modules/games/games.routes.ts:23` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/games/:id/start` | `src/modules/games/games.routes.ts:23` | JWT | yo‘q | J34 | LEGACY |
| GET | `/api/games` | `src/modules/games/games.routes.ts:43` | JWT | yo‘q | J34 | LEGACY |
| GET | `/api/games/results/recent` | `src/modules/games/games.routes.ts:198` | JWT | yo‘q | RAM users | LEGACY |
| GET | `/api/games/house-building` | `src/modules/games/games.routes.ts:208` | JWT | yo‘q | J33 | LEGACY |
| POST | `/api/games/house-building/buy` | `src/modules/games/games.routes.ts:222` | JWT | yo‘q | J21 | LEGACY |
| POST | `/api/games/house-building/place` | `src/modules/games/games.routes.ts:248` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/games/house-building/move` | `src/modules/games/games.routes.ts:272` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/games/house-building/rotate` | `src/modules/games/games.routes.ts:294` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/games/house-building/sell` | `src/modules/games/games.routes.ts:317` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/games/house-building/build` | `src/modules/games/games.routes.ts:344` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/games/finish` | `src/modules/games/games.routes.ts:376` | JWT | yo‘q | J33 | LEGACY |
| POST | `/api/games/:key/finish` | `src/modules/games/games.routes.ts:376` | JWT | yo‘q | J33 | LEGACY |
| POST | `/api/games/:key/result` | `src/modules/games/games.routes.ts:376` | JWT | yo‘q | J33 | LEGACY |
| GET | `/api/games/kosmik-hisob/question` | `src/modules/games/games.routes.ts:407` | JWT | yo‘q | SQL aniqlanmadi | LEGACY |
| GET | `/api/games/kasrlar-jangi/question` | `src/modules/games/games.routes.ts:413` | JWT | yo‘q | SQL aniqlanmadi | LEGACY |
| POST | `/api/games/hint` | `src/modules/games/games.routes.ts:419` | JWT | yo‘q | J34 | LEGACY |
| GET | `/api/games/cars` | `src/modules/games/games.routes.ts:449` | JWT | yo‘q | RAM userCars | LEGACY |
| POST | `/api/games/cars/:key/buy` | `src/modules/games/games.routes.ts:459` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/games/cars/:key/customize` | `src/modules/games/games.routes.ts:474` | JWT | yo‘q | RAM userCars | LEGACY |
| POST | `/api/games/cars/:key/repair` | `src/modules/games/games.routes.ts:490` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/games/drift/score` | `src/modules/games/games.routes.ts:511` | JWT | yo‘q | J34 | LEGACY |
| GET | `/api/games/drift/leaderboard` | `src/modules/games/games.routes.ts:526` | JWT | yo‘q | RAM driftScores | LEGACY |

### ai

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/ai/quota` | `src/modules/ai_teacher/ai.routes.ts:325` | JWT + to‘liq profil | yo‘q | J13 | LEGACY |
| GET | `/api/ai/conversations` | `src/modules/ai_teacher/ai.routes.ts:369` | JWT + to‘liq profil | yo‘q | RAM conversations | HYBRID · Edge GET |
| GET | `/api/ai/conversations/:id` | `src/modules/ai_teacher/ai.routes.ts:396` | JWT + to‘liq profil | yo‘q | RAM conversationMessages, conversations | HYBRID · Edge GET |
| POST | `/api/ai/conversations` | `src/modules/ai_teacher/ai.routes.ts:409` | JWT + to‘liq profil | yo‘q | J08 | LEGACY |
| PATCH | `/api/ai/conversations/:id` | `src/modules/ai_teacher/ai.routes.ts:419` | JWT + to‘liq profil | yo‘q | J08 | LEGACY |
| DELETE | `/api/ai/conversations/:id` | `src/modules/ai_teacher/ai.routes.ts:436` | JWT + to‘liq profil | yo‘q | J08 | LEGACY |
| POST | `/api/ai/conversations/batch-delete` | `src/modules/ai_teacher/ai.routes.ts:454` | JWT + to‘liq profil | yo‘q | J08 | LEGACY |
| POST | `/api/ai/conversations/restore` | `src/modules/ai_teacher/ai.routes.ts:473` | JWT + to‘liq profil | yo‘q | J12 | LEGACY |
| GET | `/api/ai/unrecognized` | `src/modules/ai_teacher/ai.routes.ts:484` | JWT + to‘liq profil | yo‘q | RAM unrecognizedQueries | LEGACY |
| POST | `/api/ai/chat` | `src/modules/ai_teacher/ai.routes.ts:986` | JWT + to‘liq profil | yo‘q | J10 | LEGACY |
| POST | `/api/ai/chat/stream` | `src/modules/ai_teacher/ai.routes.ts:1023` | JWT + to‘liq profil | yo‘q | J10 | LEGACY |
| POST | `/api/ai/feedback` | `src/modules/ai_teacher/ai.routes.ts:1074` | JWT + to‘liq profil | yo‘q | J14 | LEGACY |
| POST | `/api/ai/report` | `src/modules/ai_teacher/ai.routes.ts:93, :1297` | JWT + to‘liq profil | yo‘q | J14 | LEGACY |
| POST | `/api/ai/chat/image` | `handleImageSolve (src/modules/ai_teacher/ai.routes.ts:1140)` | JWT + to‘liq profil | yo‘q | J09 | HYBRID · Storage |
| POST | `/api/ai/solve-image` | `handleImageSolve (src/modules/ai_teacher/ai.routes.ts:1140)` | JWT + to‘liq profil | yo‘q | J09 | HYBRID · Storage |
| POST | `/api/ai/chat/voice` | `handleVoiceSolve (src/modules/ai_teacher/ai.routes.ts:1443)` | JWT + to‘liq profil | yo‘q | J11 | LEGACY |
| POST | `/api/ai/solve-voice` | `handleVoiceSolve (src/modules/ai_teacher/ai.routes.ts:1443)` | JWT + to‘liq profil | yo‘q | J11 | LEGACY |
| POST | `/api/ai/voice/learn-correction` | `src/modules/ai_teacher/ai.routes.ts:1630` | JWT + to‘liq profil | yo‘q | RAM unrecognizedQueries | LEGACY |
| POST | `/api/ai/solve` | `src/modules/ai_teacher/ai.routes.ts:1660` | JWT + to‘liq profil | yo‘q | J13 | LEGACY |
| POST | `/api/ai/explain` | `src/modules/ai_teacher/ai.routes.ts:1729` | JWT + to‘liq profil | yo‘q | J13 | LEGACY |
| GET | `/api/ai/history` | `src/modules/ai_teacher/ai.routes.ts:1786` | JWT + to‘liq profil | yo‘q | RAM conversations | LEGACY |
| POST | `/api/ai/ask` | `src/modules/ai_teacher/ai.routes.ts:1817` | JWT + to‘liq profil | yo‘q | J11 | LEGACY |

### city

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/city` | `src/modules/city/city.routes.ts:8` | JWT | yo‘q | RAM buildings | LEGACY |
| GET | `/api/city/shop` | `src/modules/city/city.routes.ts:42` | JWT | yo‘q | RAM buildings | LEGACY |
| POST | `/api/city/purchase` | `src/modules/city/city.routes.ts:75` | JWT | yo‘q | RAM buildings, users | LEGACY |
| POST | `/api/city/citizens/recruit` | `src/modules/city/city.routes.ts:116` | JWT | yo‘q | RAM users | LEGACY |
| POST | `/api/city/car/upgrade` | `src/modules/city/city.routes.ts:137` | JWT | yo‘q | RAM users | LEGACY |
| POST | `/api/city/sync` | `src/modules/city/city.routes.ts:158` | JWT | yo‘q | RAM users | LEGACY |

### coins

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/coins/balance` | `src/modules/coins/coins.routes.ts:6` | JWT | yo‘q | RAM req.user | HYBRID · Edge GET |

### xp

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/xp` | `src/modules/xp/xp.routes.ts:6` | JWT | yo‘q | RAM req.user | LEGACY |

### tasks

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/tasks` | `src/modules/daily_tasks/tasks.routes.ts:11` | ixtiyoriy JWT | yo‘q | RAM dailyMissions, users | LEGACY |
| GET | `/api/tasks/today` | `src/modules/daily_tasks/tasks.routes.ts:11` | ixtiyoriy JWT | yo‘q | RAM dailyMissions, users | LEGACY |
| POST | `/api/tasks/:key/claim` | `src/modules/daily_tasks/tasks.routes.ts:33` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/tasks/missions/:key/claim` | `src/modules/daily_tasks/tasks.routes.ts:33` | JWT | yo‘q | J34 | LEGACY |
| GET | `/api/daily-tasks` | `src/modules/daily_tasks/tasks.routes.ts:11` | ixtiyoriy JWT | yo‘q | RAM dailyMissions, users | LEGACY |
| GET | `/api/daily-tasks/today` | `src/modules/daily_tasks/tasks.routes.ts:11` | ixtiyoriy JWT | yo‘q | RAM dailyMissions, users | LEGACY |
| POST | `/api/daily-tasks/:key/claim` | `src/modules/daily_tasks/tasks.routes.ts:33` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/daily-tasks/missions/:key/claim` | `src/modules/daily_tasks/tasks.routes.ts:33` | JWT | yo‘q | J34 | LEGACY |
| GET | `/api/missions` | `src/modules/daily_tasks/tasks.routes.ts:11` | ixtiyoriy JWT | yo‘q | RAM dailyMissions, users | LEGACY |
| GET | `/api/missions/today` | `src/modules/daily_tasks/tasks.routes.ts:11` | ixtiyoriy JWT | yo‘q | RAM dailyMissions, users | LEGACY |
| POST | `/api/missions/:key/claim` | `src/modules/daily_tasks/tasks.routes.ts:33` | JWT | yo‘q | J34 | LEGACY |
| POST | `/api/missions/missions/:key/claim` | `src/modules/daily_tasks/tasks.routes.ts:33` | JWT | yo‘q | J34 | LEGACY |

### achievements

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/achievements` | `src/modules/achievements/achievements.routes.ts:12` | JWT | yo‘q | J33 | LEGACY |
| POST | `/api/achievements/:key/claim` | `src/modules/achievements/achievements.routes.ts:30` | JWT | yo‘q | J33 | LEGACY |

### analytics

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/analytics` | `src/modules/analytics/analytics.routes.ts:15` | JWT | yo‘q | RAM dailyActivities, lessons, users | LEGACY |
| GET | `/api/analytics/stats` | `src/modules/analytics/analytics.routes.ts:15` | JWT | yo‘q | RAM dailyActivities, lessons, users | LEGACY |
| GET | `/api/stats` | `src/modules/analytics/analytics.routes.ts:15` | JWT | yo‘q | RAM dailyActivities, lessons, users | LEGACY |
| GET | `/api/stats/stats` | `src/modules/analytics/analytics.routes.ts:15` | JWT | yo‘q | RAM dailyActivities, lessons, users | LEGACY |

### profile

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/profile/summary` | `src/modules/profile/profile.routes.ts:20` | JWT | yo‘q | J33 | LEGACY |
| GET | `/api/profile/weekly` | `src/modules/profile/profile.routes.ts:96` | JWT | yo‘q | RAM dailyActivities, users | LEGACY |
| GET | `/api/profile/study-history` | `src/modules/profile/profile.routes.ts:109` | JWT | yo‘q | RAM dailyActivities | LEGACY |
| POST | `/api/profile/heartbeat` | `src/modules/profile/profile.routes.ts:126` | JWT | yo‘q | RAM dailyActivities, dailyMissions, users | LEGACY |
| ALL | `/api/profile/settings` | `src/modules/profile/profile.routes.ts:153` | JWT | yo‘q | J34 | LEGACY |
| ALL | `/api/profile/reminders` | `src/modules/profile/profile.routes.ts:153` | JWT | yo‘q | J34 | LEGACY |

### activity

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/activity/week` | `src/modules/activity/activity.routes.ts:13` | JWT | yo‘q | RAM dailyActivities, users | LEGACY |
| GET | `/api/activity/weekly` | `src/modules/activity/activity.routes.ts:13` | JWT | yo‘q | RAM dailyActivities, users | LEGACY |
| GET | `/api/activity/today` | `src/modules/activity/activity.routes.ts:26` | JWT | yo‘q | RAM dailyActivities, users | LEGACY |
| POST | `/api/activity/heartbeat` | `src/modules/activity/activity.routes.ts:50` | JWT | yo‘q | RAM dailyActivities, dailyMissions, users | LEGACY |

### settings

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/settings` | `src/modules/settings/settings.routes.ts:18` | JWT | yo‘q | RAM users | LEGACY |
| PATCH | `/api/settings` | `src/modules/settings/settings.routes.ts:40` | JWT | yo‘q | RAM users | LEGACY |
| GET | `/api/settings/export` | `src/modules/settings/settings.routes.ts:61` | JWT | yo‘q | RAM dailyActivities, lessons, users | LEGACY |
| GET | `/api/settings/export-data` | `src/modules/settings/settings.routes.ts:61` | JWT | yo‘q | RAM dailyActivities, lessons, users | LEGACY |
| DELETE | `/api/settings` | `src/modules/settings/settings.routes.ts:74` | JWT | yo‘q | J02 | HYBRID · Storage |
| DELETE | `/api/settings/account` | `src/modules/settings/settings.routes.ts:74` | JWT | yo‘q | J02 | HYBRID · Storage |
| POST | `/api/settings/account-deletion-request` | `src/modules/settings/settings.routes.ts:118` | ochiq | yo‘q | J03 | LEGACY |
| POST | `/api/settings/parent-delete-request` | `src/modules/settings/settings.routes.ts:118` | ochiq | yo‘q | J03 | LEGACY |
| GET | `/api/settings/account-deletion-status/:requestId` | `src/modules/settings/settings.routes.ts:159` | ochiq | yo‘q | J01 | LEGACY |
| GET | `/api/me/export` | `src/app.ts:210 → src/modules/settings/settings.routes.ts:61` | JWT | yo‘q | RAM dailyActivities, lessons, users | LEGACY |
| GET | `/api/me/export-data` | `src/app.ts:210 → src/modules/settings/settings.routes.ts:61` | JWT | yo‘q | RAM dailyActivities, lessons, users | LEGACY |
| DELETE | `/api/me` | `src/app.ts:215 → src/modules/settings/settings.routes.ts:74` | JWT | yo‘q | J02 | HYBRID · Storage |
| DELETE | `/api/users/me` | `src/app.ts:215 → src/modules/settings/settings.routes.ts:74` | JWT | yo‘q | J02 | HYBRID · Storage |

### students

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/students/profile` | `src/modules/students/profile.routes.ts:10` | JWT | yo‘q | J33 | LEGACY |
| GET | `/api/students/me` | `src/modules/students/profile.routes.ts:59` | JWT | yo‘q | J33 | HYBRID · Edge GET |
| PUT | `/api/students/profile` | `src/modules/students/profile.routes.ts:269` | JWT | yo‘q | J34 | LEGACY |
| PATCH | `/api/students/avatar` | `src/modules/students/profile.routes.ts:290` | JWT | yo‘q | J34 | LEGACY |
| GET | `/api/students/export-data` | `src/modules/students/profile.routes.ts:304` | JWT | yo‘q | RAM req.user | LEGACY |
| GET | `/api/me` | `src/app.ts:182 → src/modules/students/profile.routes.ts:59` | JWT | yo‘q | J33 | LEGACY |
| GET | `/me` | `src/app.ts:182 → src/modules/students/profile.routes.ts:59` | JWT | yo‘q | J33 | LEGACY |
| GET | `/api/users/me` | `src/app.ts:182 → src/modules/students/profile.routes.ts:59` | JWT | yo‘q | J33 | LEGACY |
| PATCH | `/api/users/me/avatar` | `src/app.ts:204 → src/modules/students/profile.routes.ts:290` | JWT | yo‘q | J34 | LEGACY |
| PATCH | `/api/students/avatar` | `src/app.ts:204 → src/modules/students/profile.routes.ts:290` · takror | JWT | yo‘q | J34 | LEGACY |

### leaderboard

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/students/leaderboard/me` | `src/modules/students/profile.routes.ts:94` | ixtiyoriy JWT | yo‘q | RAM dailyActivities, users | LEGACY |
| GET | `/api/students/leaderboard` | `src/modules/students/profile.routes.ts:168` | ixtiyoriy JWT | yo‘q | J33 | LEGACY |
| GET | `/api/leaderboard/me` | `src/app.ts:193 → src/modules/students/profile.routes.ts:94` | ixtiyoriy JWT | yo‘q | RAM dailyActivities, users | LEGACY |
| GET | `/leaderboard/me` | `src/app.ts:193 → src/modules/students/profile.routes.ts:94` | ixtiyoriy JWT | yo‘q | RAM dailyActivities, users | LEGACY |
| GET | `/api/leaderboard` | `src/app.ts:198 → src/modules/students/profile.routes.ts:168` | ixtiyoriy JWT | yo‘q | J33 | LEGACY |
| GET | `/leaderboard` | `src/app.ts:198 → src/modules/students/profile.routes.ts:168` | ixtiyoriy JWT | yo‘q | J33 | LEGACY |

### subscriptions

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/subscriptions/status` | `src/modules/subscriptions/subscriptions.routes.ts:10` | JWT | yo‘q | J33 | LEGACY |
| POST | `/api/subscriptions/purchase` | `src/modules/subscriptions/subscriptions.routes.ts:26` | JWT | yo‘q | SQL aniqlanmadi | LEGACY |
| POST | `/api/subscriptions/restore` | `src/modules/subscriptions/subscriptions.routes.ts:34` | JWT | yo‘q | J33 | LEGACY |
| POST | `/api/subscriptions/cancel` | `src/modules/subscriptions/subscriptions.routes.ts:50` | JWT | yo‘q | J33 | LEGACY |

### googlePlay

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/subscriptions/google-play/catalog` | `src/modules/subscriptions/googlePlay.routes.ts:63` | JWT | yo‘q | J56 | LEGACY |
| POST | `/api/subscriptions/google-play/intent` | `src/modules/subscriptions/googlePlay.routes.ts:77` | JWT | yo‘q | J40 | LEGACY |
| POST | `/api/subscriptions/google-play/sync` | `src/modules/subscriptions/googlePlay.routes.ts:98` | JWT | yo‘q | J42 | LEGACY |
| POST | `/api/subscriptions/google-play/verify` | `src/modules/subscriptions/googlePlay.routes.ts:112` | JWT | yo‘q | J39 | LEGACY |
| POST | `/api/subscriptions/google-play/restore` | `src/modules/subscriptions/googlePlay.routes.ts:154` | JWT | yo‘q | J39 | LEGACY |
| POST | `/api/subscriptions/google-play/rtdn` | `src/modules/subscriptions/googlePlay.routes.ts:198` | Pub/Sub OIDC | yo‘q | J41 | LEGACY |

### admin

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| POST | `/api/admin/login` | `src/modules/admin/admin.routes.ts:129` | admin hisob ma’lumoti | ha (kirish) | RAM admin, auditLogs, blockedIps, failedAttemptsByIp, lastAlertsSent, securityLogs, telegramBotToken, telegramChatId / tashqi HTTP | LEGACY |
| POST | `/api/admin/change-password` | `src/modules/admin/admin.routes.ts:197` | admin JWT | ha | SQL aniqlanmadi | LEGACY |
| POST | `/api/admin/logout` | `src/modules/admin/admin.routes.ts:204` | admin JWT | ha | RAM auditLogs | LEGACY |
| GET | `/api/admin/me` | `src/modules/admin/admin.routes.ts:214` | admin JWT | ha | RAM admin | LEGACY |
| GET | `/api/admin/dashboard` | `src/modules/admin/admin.routes.ts:234` | admin JWT | ha | J33 | LEGACY |
| GET | `/api/admin/users/growth` | `src/modules/admin/admin.routes.ts:426` | admin JWT | ha | RAM users | LEGACY |
| GET | `/api/admin/reports/plans` | `src/modules/admin/admin.routes.ts:527` | admin JWT | ha | J29 | LEGACY |
| GET | `/api/admin/students` | `src/modules/admin/admin.routes.ts:696` | admin JWT | ha | J33 | LEGACY |
| GET | `/api/admin/students/stats` | `src/modules/admin/admin.routes.ts:768` | admin JWT | ha | RAM users | LEGACY |
| GET | `/api/admin/students/:id` | `src/modules/admin/admin.routes.ts:804` | admin JWT | ha | J33 | LEGACY |
| GET | `/api/admin/users/:id` | `src/modules/admin/admin.routes.ts:804` | admin JWT | ha | J33 | LEGACY |
| POST | `/api/admin/students/:id/bonus` | `src/modules/admin/admin.routes.ts:873` | admin JWT | ha | J06 | LEGACY |
| POST | `/api/admin/students/:id/grant-plan` | `src/modules/admin/admin.routes.ts:1021` | admin JWT | ha | J04 | LEGACY |
| POST | `/api/admin/users/:id/subscription` | `src/modules/admin/admin.routes.ts:1021` | admin JWT | ha | J04 | LEGACY |
| POST | `/api/admin/students/:id/grant-coins` | `src/modules/admin/admin.routes.ts:1131` | admin JWT | ha | J07 | LEGACY |
| POST | `/api/admin/students/bulk-grant-coins` | `src/modules/admin/admin.routes.ts:1188` | admin JWT | ha | J07 | LEGACY |
| GET | `/api/admin/support/conversations` | `src/modules/admin/admin.routes.ts:1288` | admin JWT | ha | J32 | LEGACY |
| GET | `/api/admin/support/threads` | `src/modules/admin/admin.routes.ts:1288` | admin JWT | ha | J32 | LEGACY |
| GET | `/api/admin/support/unread-count` | `src/modules/admin/admin.routes.ts:1308` | admin JWT | ha | J32 | LEGACY |
| GET | `/api/admin/support/:threadId/messages` | `src/modules/admin/admin.routes.ts:1318` | admin JWT | ha | J32 | LEGACY |
| GET | `/api/admin/support/threads/:threadId/messages` | `src/modules/admin/admin.routes.ts:1318` | admin JWT | ha | J32 | LEGACY |
| GET | `/api/admin/support/threads/:threadId` | `src/modules/admin/admin.routes.ts:1318` | admin JWT | ha | J32 | LEGACY |
| POST | `/api/admin/support/upload-audio` | `src/modules/admin/admin.routes.ts:1400` | admin JWT | ha | J45 | HYBRID · Storage |
| POST | `/api/admin/support/:threadId/messages` | `src/modules/admin/admin.routes.ts:1458` | admin JWT | ha | J22 | HYBRID · Storage |
| POST | `/api/admin/support/threads/:threadId/reply` | `src/modules/admin/admin.routes.ts:1458` | admin JWT | ha | J22 | HYBRID · Storage |
| POST | `/api/admin/support/threads/:threadId/messages` | `src/modules/admin/admin.routes.ts:1458` | admin JWT | ha | J22 | HYBRID · Storage |
| DELETE | `/api/admin/support/:threadId/messages/:messageId` | `src/modules/admin/admin.routes.ts:1645` | admin JWT | ha | J57 | LEGACY |
| DELETE | `/api/admin/support/threads/:threadId/messages/:messageId` | `src/modules/admin/admin.routes.ts:1645` | admin JWT | ha | J57 | LEGACY |
| DELETE | `/api/admin/support/messages/:messageId` | `src/modules/admin/admin.routes.ts:1645` | admin JWT | ha | J57 | LEGACY |
| POST | `/api/admin/support/:threadId/read` | `src/modules/admin/admin.routes.ts:1672` | admin JWT | ha | J32 | LEGACY |
| POST | `/api/admin/support/threads/:threadId/read` | `src/modules/admin/admin.routes.ts:1672` | admin JWT | ha | J32 | LEGACY |
| PATCH | `/api/admin/support/:threadId/status` | `src/modules/admin/admin.routes.ts:1699` | admin JWT | ha | J59 | LEGACY |
| PATCH | `/api/admin/support/threads/:threadId/status` | `src/modules/admin/admin.routes.ts:1699` | admin JWT | ha | J59 | LEGACY |
| POST | `/api/admin/users/:id/coins` | `src/modules/admin/admin.routes.ts:1719` | admin JWT | ha | J34 | LEGACY |
| POST | `/api/admin/students/:id/coins` | `src/modules/admin/admin.routes.ts:1719` | admin JWT | ha | J34 | LEGACY |
| POST | `/api/admin/users/:id/xp` | `src/modules/admin/admin.routes.ts:1772` | admin JWT | ha | J34 | LEGACY |
| POST | `/api/admin/students/:id/xp` | `src/modules/admin/admin.routes.ts:1772` | admin JWT | ha | J34 | LEGACY |
| POST | `/api/admin/users/:id/gift-plan` | `src/modules/admin/admin.routes.ts:1820` | admin JWT | ha | J04 | LEGACY |
| POST | `/api/admin/students/:id/gift-plan` | `src/modules/admin/admin.routes.ts:1820` | admin JWT | ha | J04 | LEGACY |
| POST | `/api/admin/users/:id/subscription/revoke` | `src/modules/admin/admin.routes.ts:2069` | admin JWT | ha | J32 | LEGACY |
| POST | `/api/admin/students/:id/revoke-plan` | `src/modules/admin/admin.routes.ts:2069` | admin JWT | ha | J32 | LEGACY |
| GET | `/api/admin/sms-logs` | `src/modules/admin/admin.routes.ts:2105` | admin JWT | ha | J55 | LEGACY |
| POST | `/api/admin/students/:id/reset-password` | `src/modules/admin/admin.routes.ts:2114` | admin JWT | ha | J34 | LEGACY |
| DELETE | `/api/admin/students/:id` | `src/modules/admin/admin.routes.ts:2146` | admin JWT | ha | J02 | HYBRID · Storage |
| PATCH | `/api/admin/students/:id/block` | `src/modules/admin/admin.routes.ts:2185` | admin JWT | ha | RAM auditLogs, users | LEGACY |
| PATCH | `/api/admin/students/:id/unblock` | `src/modules/admin/admin.routes.ts:2207` | admin JWT | ha | RAM auditLogs, users | LEGACY |
| GET | `/api/admin/finance/overview` | `src/modules/admin/admin.routes.ts:2315` | admin JWT | ha | J33 | LEGACY |
| GET | `/api/admin/finance/summary` | `src/modules/admin/admin.routes.ts:2319` | admin JWT | ha | J33 | LEGACY |
| GET | `/api/admin/finance/billing` | `src/modules/admin/admin.routes.ts:2323` | admin JWT | ha | J38 | LEGACY |
| GET | `/api/admin/finance/subscriptions` | `src/modules/admin/admin.routes.ts:2619` | admin JWT | ha | J33 | LEGACY |
| POST | `/api/admin/finance/subscriptions/:userId/cancel` | `src/modules/admin/admin.routes.ts:2715` | admin JWT | ha | J32 | LEGACY |
| GET | `/api/admin/revenue/overview` | `src/modules/admin/admin.routes.ts:2746` | admin JWT | ha | J33 | LEGACY |
| POST | `/api/admin/revenue/transactions` | `src/modules/admin/admin.routes.ts:2766` | admin JWT | ha | J28 | LEGACY |
| POST | `/api/admin/revenue/transactions/:txId/status` | `src/modules/admin/admin.routes.ts:2829` | admin JWT | ha | J50 | LEGACY |
| GET | `/api/admin/revenue/export.csv` | `src/modules/admin/admin.routes.ts:2844` | admin JWT | ha | J33 | LEGACY |
| GET | `/api/admin/finance/transactions` | `src/modules/admin/admin.routes.ts:2996` | admin JWT | ha | J33 | LEGACY |
| GET | `/api/admin/finance/transactions/export` | `src/modules/admin/admin.routes.ts:3018` | admin JWT | ha | J33 | LEGACY |
| GET | `/api/admin/finance/transactions/:id` | `src/modules/admin/admin.routes.ts:3057` | admin JWT | ha | J33 | LEGACY |
| POST | `/api/admin/finance/transactions/:id/refund` | `src/modules/admin/admin.routes.ts:3087` | admin JWT | ha | J50 | LEGACY |
| GET | `/api/admin/finance/owner-card` | `src/modules/admin/admin.routes.ts:3115` | admin JWT | ha | RAM ownerCard, payouts | LEGACY |
| PUT | `/api/admin/finance/owner-card` | `src/modules/admin/admin.routes.ts:3125` | admin JWT | ha | J46 | LEGACY |
| GET | `/api/admin/payments/transactions` | `src/modules/admin/admin.routes.ts:3168` | admin JWT | ha | J33 | LEGACY |
| GET | `/api/admin/subscriptions` | `src/modules/admin/admin.routes.ts:3182` | admin JWT | ha | RAM users | LEGACY |
| GET | `/api/admin/questions` | `src/modules/admin/admin.routes.ts:3208` | admin JWT | ha | fayl | LEGACY |
| POST | `/api/admin/questions` | `src/modules/admin/admin.routes.ts:3270` | admin JWT | ha | RAM auditLogs | LEGACY |
| GET | `/api/admin/questions/:id` | `src/modules/admin/admin.routes.ts:3341` | admin JWT | ha | SQL aniqlanmadi | LEGACY |
| PUT | `/api/admin/questions/:id` | `src/modules/admin/admin.routes.ts:3350` | admin JWT | ha | RAM auditLogs | LEGACY |
| PATCH | `/api/admin/questions/:id/publish` | `src/modules/admin/admin.routes.ts:3368` | admin JWT | ha | SQL aniqlanmadi | LEGACY |
| PATCH | `/api/admin/questions/:id/unpublish` | `src/modules/admin/admin.routes.ts:3377` | admin JWT | ha | SQL aniqlanmadi | LEGACY |
| DELETE | `/api/admin/questions/:id` | `src/modules/admin/admin.routes.ts:3386` | admin JWT | ha | RAM auditLogs | LEGACY |
| GET | `/api/admin/questions/template.csv` | `src/modules/admin/admin.routes.ts:3408` · soyalangan | admin JWT | ha | SQL aniqlanmadi | LEGACY |
| POST | `/api/admin/questions/import` | `src/modules/admin/admin.routes.ts:3420` | admin JWT | ha | RAM auditLogs | LEGACY |
| GET | `/api/admin/lessons` | `src/modules/admin/admin.routes.ts:3569` | admin JWT | ha | RAM lessons | LEGACY |
| GET | `/api/admin/lessons/:id` | `src/modules/admin/admin.routes.ts:3610` | admin JWT | ha | RAM lessons | LEGACY |
| POST | `/api/admin/lessons` | `src/modules/admin/admin.routes.ts:3619` | admin JWT | ha | RAM auditLogs, lessons, modules | LEGACY |
| PUT | `/api/admin/lessons/:id` | `src/modules/admin/admin.routes.ts:3733` | admin JWT | ha | RAM auditLogs, lessons | LEGACY |
| PATCH | `/api/admin/lessons/:id/publish` | `src/modules/admin/admin.routes.ts:3839` | admin JWT | ha | RAM lessons | LEGACY |
| PATCH | `/api/admin/lessons/:id/unpublish` | `src/modules/admin/admin.routes.ts:3851` | admin JWT | ha | RAM lessons | LEGACY |
| DELETE | `/api/admin/lessons/:id` | `src/modules/admin/admin.routes.ts:3863` | admin JWT | ha | RAM auditLogs, lessons | LEGACY |
| GET | `/api/admin/audit-logs` | `src/modules/admin/admin.routes.ts:3886` | admin JWT | ha | RAM auditLogs | LEGACY |
| GET | `/api/admin/unrecognized-queries` | `src/modules/admin/admin.routes.ts:3898` | admin JWT | ha | RAM unrecognizedQueries | LEGACY |
| POST | `/api/admin/ads/upload-image` | `src/modules/admin/admin.routes.ts:4021` | admin JWT | ha | J45 | HYBRID · Storage |
| POST | `/api/admin/announcements/upload-image` | `src/modules/admin/admin.routes.ts:4021` | admin JWT | ha | J45 | HYBRID · Storage |
| GET | `/api/admin/announcements` | `src/modules/admin/admin.routes.ts:4064` | admin JWT | ha | RAM announcements | LEGACY |
| GET | `/api/admin/ads` | `src/modules/admin/admin.routes.ts:4064` | admin JWT | ha | RAM announcements | LEGACY |
| PUT | `/api/admin/announcements/reorder` | `src/modules/admin/admin.routes.ts:4072` | admin JWT | ha | J17 | LEGACY |
| PUT | `/api/admin/ads/reorder` | `src/modules/admin/admin.routes.ts:4072` | admin JWT | ha | J17 | LEGACY |
| POST | `/api/admin/announcements` | `src/modules/admin/admin.routes.ts:4082` | admin JWT | ha | J17 | LEGACY |
| POST | `/api/admin/ads` | `src/modules/admin/admin.routes.ts:4082` | admin JWT | ha | J17 | LEGACY |
| PUT | `/api/admin/announcements/:id` | `src/modules/admin/admin.routes.ts:4130` | admin JWT | ha | J17 | LEGACY |
| PUT | `/api/admin/ads/:id` | `src/modules/admin/admin.routes.ts:4130` | admin JWT | ha | J17 | LEGACY |
| DELETE | `/api/admin/announcements/:id` | `src/modules/admin/admin.routes.ts:4154` | admin JWT | ha | J17 | LEGACY |
| DELETE | `/api/admin/ads/:id` | `src/modules/admin/admin.routes.ts:4154` | admin JWT | ha | J17 | LEGACY |
| PATCH | `/api/admin/announcements/:id/toggle` | `src/modules/admin/admin.routes.ts:4171` | admin JWT | ha | J17 | LEGACY |
| PATCH | `/api/admin/ads/:id/toggle` | `src/modules/admin/admin.routes.ts:4171` | admin JWT | ha | J17 | LEGACY |
| GET | `/api/admin/contest` | `src/modules/admin/admin.routes.ts:4193` | admin JWT | ha | J34 | LEGACY |
| PUT | `/api/admin/contest` | `src/modules/admin/admin.routes.ts:4201` | admin JWT | ha | RAM auditLogs, leaderboardContest | LEGACY |
| POST | `/api/admin/contest/finalize` | `src/modules/admin/admin.routes.ts:4214` | admin JWT | ha | J34 | LEGACY |
| GET | `/api/admin/ai/analytics` | `src/modules/admin/admin.routes.ts:4235` | admin JWT | ha | RAM docs, logs | LEGACY |
| GET | `/api/admin/ai/logs` | `src/modules/admin/admin.routes.ts:4243` | admin JWT | ha | RAM logs | LEGACY |
| GET | `/api/admin/ai/reports` | `src/modules/admin/admin.routes.ts:4262` | admin JWT | ha | RAM reports | LEGACY |
| PATCH | `/api/admin/ai/reports/:id` | `src/modules/admin/admin.routes.ts:4272` | admin JWT | ha | J16 | LEGACY |
| GET | `/api/admin/ai/review-queue` | `src/modules/admin/admin.routes.ts:4289` | admin JWT | ha | RAM logs | LEGACY |
| POST | `/api/admin/ai/review-queue/:logId/resolve` | `src/modules/admin/admin.routes.ts:4298` | admin JWT | ha | J15 | LEGACY |
| GET | `/api/admin/ai/knowledge` | `src/modules/admin/admin.routes.ts:4334` | admin JWT | ha | RAM chunksByDocId, docs | LEGACY |
| POST | `/api/admin/ai/knowledge/upload-image` | `src/modules/admin/admin.routes.ts:4356` | admin JWT | ha | J45 | HYBRID · Storage |
| POST | `/api/admin/ai/knowledge` | `src/modules/admin/admin.routes.ts:4395` | admin JWT | ha | J52 | LEGACY |
| PUT | `/api/admin/ai/knowledge/:id` | `src/modules/admin/admin.routes.ts:4464` | admin JWT | ha | J52 | LEGACY |
| PATCH | `/api/admin/ai/knowledge/:id/toggle` | `src/modules/admin/admin.routes.ts:4534` | admin JWT | ha | J52 | LEGACY |
| POST | `/api/admin/ai/knowledge/bulk-import` | `src/modules/admin/admin.routes.ts:4545` | admin JWT | ha | J52 | LEGACY |
| POST | `/api/admin/ai/knowledge/seed-200` | `src/modules/admin/admin.routes.ts:4562` | admin JWT | ha | J52 | LEGACY |
| POST | `/api/admin/ai/knowledge/generate` | `src/modules/admin/admin.routes.ts:4571` | admin JWT | ha | tashqi HTTP | LEGACY |
| DELETE | `/api/admin/ai/knowledge/:id` | `src/modules/admin/admin.routes.ts:4581` | admin JWT | ha | J53 | LEGACY |
| GET | `/api/admin/finance/bonuses` | `src/modules/admin/admin.routes.ts:4605` | admin JWT | ha | RAM dbHydrated, records, settings | LEGACY |
| POST | `/api/admin/finance/bonuses` | `src/modules/admin/admin.routes.ts:4621` | admin JWT | ha | J05 | LEGACY |
| GET | `/api/admin/security/status` | `src/modules/admin/admin.routes.ts:4776` | admin JWT | ha | SQL aniqlanmadi | LEGACY |
| GET | `/api/admin/security/events` | `src/modules/admin/admin.routes.ts:4786` | admin JWT | ha | RAM securityLogs | LEGACY |
| GET | `/api/admin/security/blocked-ips` | `src/modules/admin/admin.routes.ts:4793` | admin JWT | ha | RAM blockedIps | LEGACY |
| POST | `/api/admin/security/block-ip` | `src/modules/admin/admin.routes.ts:4800` | admin JWT | ha | RAM blockedIps, securityLogs | LEGACY |
| POST | `/api/admin/security/unblock-ip` | `src/modules/admin/admin.routes.ts:4813` | admin JWT | ha | RAM blockedIps, failedAttemptsByIp, securityLogs | LEGACY |
| GET | `/api/admin/security/online-users` | `src/modules/admin/admin.routes.ts:4825` | admin JWT | ha | RAM dailyActivities, users | LEGACY |
| POST | `/api/admin/security/2fa/toggle` | `src/modules/admin/admin.routes.ts:4833` | admin JWT | ha | RAM auditLogs | LEGACY |
| GET | `/api/admin/settings/discount` | `src/modules/admin/admin.routes.ts:4855` | admin JWT | ha | RAM settings | LEGACY |
| PUT | `/api/admin/settings/discount` | `src/modules/admin/admin.routes.ts:4869` | admin JWT | ha | RAM auditLogs, settings | LEGACY |
| GET | `/api/admin/settings/platform` | `src/modules/admin/admin.routes.ts:4897` | admin JWT | ha | RAM settings | LEGACY |
| PUT | `/api/admin/settings/platform` | `src/modules/admin/admin.routes.ts:4904` | admin JWT | ha | J51 | LEGACY |
| GET | `/api/admin/games/house/catalog` | `src/modules/admin/admin.routes.ts:4948` | admin JWT | ha | RAM houseCatalog, settings | LEGACY |
| POST | `/api/admin/games/house/upload-model` | `src/modules/admin/admin.routes.ts:5020` | admin JWT | ha | J45 | HYBRID · Storage |
| POST | `/api/admin/games/house/upload-thumbnail` | `src/modules/admin/admin.routes.ts:5082` | admin JWT | ha | J45 | HYBRID · Storage |
| POST | `/api/admin/games/house/catalog` | `src/modules/admin/admin.routes.ts:5172` | admin JWT | ha | J43 | LEGACY |
| PUT | `/api/admin/games/house/catalog/reorder` | `src/modules/admin/admin.routes.ts:5270` | admin JWT | ha | J43 | LEGACY |
| POST | `/api/admin/games/house/catalog/bulk` | `src/modules/admin/admin.routes.ts:5290` | admin JWT | ha | J43 | LEGACY |
| GET | `/api/admin/games/house/catalog/export` | `src/modules/admin/admin.routes.ts:5320` | admin JWT | ha | RAM houseCatalog | LEGACY |
| POST | `/api/admin/games/house/catalog/import` | `src/modules/admin/admin.routes.ts:5372` | admin JWT | ha | J43 | LEGACY |
| PUT | `/api/admin/games/house/catalog/:id` | `src/modules/admin/admin.routes.ts:5462` | admin JWT | ha | J43 | LEGACY |
| POST | `/api/admin/games/house/catalog/:id/duplicate` | `src/modules/admin/admin.routes.ts:5538` | admin JWT | ha | J43 | LEGACY |
| DELETE | `/api/admin/games/house/catalog/:id` | `src/modules/admin/admin.routes.ts:5563` | admin JWT | ha | J43 | LEGACY |

### payments

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| POST | `/api/payments/username-lookup` | `src/modules/payments/click.routes.ts:197` | ochiq | yo‘q | J37 | LEGACY |
| POST | `/api/payments/create-order` | `src/modules/payments/click.routes.ts:207` | JWT | yo‘q | J27 | LEGACY |
| POST | `/api/payments/click/create-invoice` | `src/modules/payments/click.routes.ts:355` | JWT | yo‘q | J36 | LEGACY |
| POST | `/api/payments/click/prepare` | `src/modules/payments/click.routes.ts:423` | Click imzosi | yo‘q | J35 | LEGACY |
| POST | `/api/payments/click/complete` | `src/modules/payments/click.routes.ts:654` | Click imzosi | yo‘q | J26 | LEGACY |
| GET | `/api/payments/status/:orderId` | `src/modules/payments/click.routes.ts:845` | JWT | yo‘q | J49 | LEGACY |
| POST | `/api/payments/confirm-order` | `src/modules/payments/click.routes.ts:874` | JWT | yo‘q | J49 | LEGACY |
| ALL | `/api/payments/payme` | `paymeHttpHandler (src/modules/payments/click.routes.ts:1622)` | Payme Basic | yo‘q | J26 | LEGACY |
| ALL | `/api/payments/payme/webhook` | `paymeHttpHandler (src/modules/payments/click.routes.ts:1622)` | Payme Basic | yo‘q | J26 | LEGACY |

### billing

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| ALL | `/api/billing/payme` | `paymeHttpHandler (src/modules/payments/click.routes.ts:1622)` | Payme Basic | yo‘q | J26 | LEGACY |

### media

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| POST | `/api/media/upload-file` | `src/modules/media/media.routes.ts:40` | ochiq | yo‘q | J45 | HYBRID · Storage |
| GET | `/api/media/files/:filename` | `src/modules/media/media.routes.ts:93` | ochiq | yo‘q | J45 | LEGACY |
| POST | `/api/media/upload` | `src/modules/media/media.routes.ts:191` | JWT | yo‘q | RAM req.user | LEGACY |

### exercises

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/exercises` | `src/modules/exercises/exercises.routes.ts:64` | ochiq | yo‘q | fayl | LEGACY |

### announcements

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/announcements/active` | `src/modules/announcements/announcements.routes.ts:29` | ixtiyoriy JWT | yo‘q | J33 | LEGACY |
| GET | `/api/ads/active` | `src/modules/announcements/announcements.routes.ts:29` | ixtiyoriy JWT | yo‘q | J33 | LEGACY |
| POST | `/api/announcements/:id/dismiss` | `src/modules/announcements/announcements.routes.ts:60` | ixtiyoriy JWT | yo‘q | J61 | LEGACY |
| POST | `/api/ads/:id/dismiss` | `src/modules/announcements/announcements.routes.ts:60` | ixtiyoriy JWT | yo‘q | J61 | LEGACY |
| POST | `/api/announcements/:id/view` | `src/modules/announcements/announcements.routes.ts:77` | ochiq | yo‘q | J17 | LEGACY |
| POST | `/api/announcements/:id/impression` | `src/modules/announcements/announcements.routes.ts:77` | ochiq | yo‘q | J17 | LEGACY |
| POST | `/api/ads/:id/view` | `src/modules/announcements/announcements.routes.ts:77` | ochiq | yo‘q | J17 | LEGACY |
| POST | `/api/ads/:id/impression` | `src/modules/announcements/announcements.routes.ts:77` | ochiq | yo‘q | J17 | LEGACY |
| POST | `/api/announcements/:id/click` | `src/modules/announcements/announcements.routes.ts:91` | ochiq | yo‘q | J17 | LEGACY |
| POST | `/api/ads/:id/click` | `src/modules/announcements/announcements.routes.ts:91` | ochiq | yo‘q | J17 | LEGACY |
| GET | `/api/announcements/:id` | `src/modules/announcements/announcements.routes.ts:104` | ochiq | yo‘q | RAM announcements | LEGACY |
| GET | `/api/ads/:id` | `src/modules/announcements/announcements.routes.ts:104` | ochiq | yo‘q | RAM announcements | LEGACY |

### pricing

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/pricing` | `src/modules/pricing/pricing.routes.ts:15` | ixtiyoriy JWT | yo‘q | RAM settings | LEGACY |

### offer

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/user/offer` | `src/modules/pricing/offer.routes.ts:18` | ixtiyoriy JWT | yo‘q | RAM settings | LEGACY |
| GET | `/api/users/offer` | `src/modules/pricing/offer.routes.ts:18` | ixtiyoriy JWT | yo‘q | RAM settings | LEGACY |
| GET | `/user/offer` | `src/modules/pricing/offer.routes.ts:18` | ixtiyoriy JWT | yo‘q | RAM settings | LEGACY |

### promotions

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/promotions/new-user` | `src/modules/promotions/promotions.routes.ts:14` | ixtiyoriy JWT | yo‘q | RAM settings | LEGACY |
| PATCH | `/api/promotions/test-set-created-at` | `src/modules/promotions/promotions.routes.ts:71` | JWT | yo‘q | RAM req.user | LEGACY |

### proLessons

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/pro-lessons/overview` | `src/modules/lessons/pro_lessons.routes.ts:527` | JWT | yo‘q | J33 | LEGACY |
| GET | `/api/pro-lessons/lesson/:id` | `src/modules/lessons/pro_lessons.routes.ts:601` | JWT | yo‘q | J33 | LEGACY |
| POST | `/api/pro-lessons/lesson/:id/complete` | `src/modules/lessons/pro_lessons.routes.ts:635` | JWT | yo‘q | J33 | LEGACY |

### support

| Metod | Yo‘l | Handler (backend fayli:qatori) | Auth | Faqat admin | Legacy ma’lumot manbasi | Migratsiya |
|---|---|---|---|---|---|---|
| GET | `/api/support/unread-count` | `src/modules/support/support.routes.ts:66` | JWT | yo‘q | J58 | LEGACY |
| GET | `/api/support/messages` | `src/modules/support/support.routes.ts:105` | JWT | yo‘q | J58 | LEGACY |
| GET | `/api/support/thread` | `src/modules/support/support.routes.ts:105` | JWT | yo‘q | J58 | LEGACY |
| POST | `/api/support/upload-audio` | `src/modules/support/support.routes.ts:160` | JWT | yo‘q | J45 | HYBRID · Storage |
| POST | `/api/support/send` | `src/modules/support/support.routes.ts:233` | JWT | yo‘q | J23 | HYBRID · Storage |
| POST | `/api/support/messages` | `src/modules/support/support.routes.ts:233` | JWT | yo‘q | J23 | HYBRID · Storage |
| DELETE | `/api/support/messages/:messageId` | `src/modules/support/support.routes.ts:451` | JWT | yo‘q | J57 | LEGACY |
| POST | `/api/support/read` | `src/modules/support/support.routes.ts:479` | JWT | yo‘q | J58 | LEGACY |

### PostgreSQL jadval to‘plamlari

Har bir identifikator yuqoridagi bir yoki bir nechta handlerda aniqlangan biznes chaqiriqlarini ochib beradi. Jadval nomlari backend `prisma/schema.prisma:60` dan boshlangan modellar va statik SQL bo‘yicha berildi.

| Kod | Jadvallar |
|---|---|
| J01 | account_deletion_requests |
| J02 | account_deletion_requests, admin_bonuses, ai_daily_usage, ai_query_logs, ai_reports, media_attachments, media_blobs, parental_consents, payment_transactions, payments, refresh_tokens, support_messages, tariff_history, terms_acceptances, users |
| J03 | account_deletion_requests, parental_consents |
| J04 | admin_bonuses, coin_wallets, lesson_progress, owned_buildings, payments, purchase_events, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, support_messages, support_threads, tariff_history, user_discounts, users |
| J05 | admin_bonuses, coin_wallets, lesson_progress, owned_buildings, payments, purchase_events, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J06 | admin_bonuses, coin_wallets, lesson_progress, owned_buildings, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J07 | admin_bonuses, coin_wallets, lesson_progress, owned_buildings, rewarded_questions, student_achievements, student_profiles, student_xp, subscriptions, user_discounts, users |
| J08 | ai_conversations |
| J09 | ai_conversations, ai_daily_usage, ai_messages, ai_query_logs, coin_wallets, lesson_progress, media_blobs, owned_buildings, rag_knowledge_docs, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J10 | ai_conversations, ai_daily_usage, ai_messages, ai_query_logs, coin_wallets, lesson_progress, owned_buildings, rag_knowledge_docs, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J11 | ai_conversations, ai_daily_usage, ai_messages, coin_wallets, lesson_progress, owned_buildings, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J12 | ai_conversations, ai_messages |
| J13 | ai_daily_usage, coin_wallets, lesson_progress, owned_buildings, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J14 | ai_query_logs, ai_reports |
| J15 | ai_query_logs, rag_knowledge_chunks, rag_knowledge_docs |
| J16 | ai_reports |
| J17 | announcements |
| J18 | coin_wallets, daily_activities, lesson_progress, owned_buildings, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J19 | coin_wallets, daily_activities, lesson_progress, owned_buildings, rewarded_questions, student_achievements, student_profiles, student_xp, subscriptions, test_attempts, user_discounts, users |
| J20 | coin_wallets, daily_activities, lesson_progress, owned_buildings, rewarded_questions, student_achievements, student_profiles, student_xp, subscriptions, user_discounts, users |
| J21 | coin_wallets, house_store_items, lesson_progress, owned_buildings, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J22 | coin_wallets, lesson_progress, media_blobs, owned_buildings, rewarded_questions, sms_logs, student_achievements, student_profiles, student_xp, subscriptions, support_messages, support_threads, user_discounts, users |
| J23 | coin_wallets, lesson_progress, media_blobs, owned_buildings, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, support_messages, support_threads, tariff_history, user_discounts, users |
| J24 | coin_wallets, lesson_progress, owned_buildings, parental_consents, refresh_tokens, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, terms_acceptances, user_discounts, users |
| J25 | coin_wallets, lesson_progress, owned_buildings, parental_consents, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J26 | coin_wallets, lesson_progress, owned_buildings, payment_events, payment_quotes, payment_transactions, payments, purchase_events, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J27 | coin_wallets, lesson_progress, owned_buildings, payment_quotes, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J28 | coin_wallets, lesson_progress, owned_buildings, payments, purchase_events, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J29 | coin_wallets, lesson_progress, owned_buildings, purchase_events, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J30 | coin_wallets, lesson_progress, owned_buildings, refresh_tokens, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J31 | coin_wallets, lesson_progress, owned_buildings, refresh_tokens, rewarded_questions, student_achievements, student_profiles, student_xp, subscriptions, user_discounts, users |
| J32 | coin_wallets, lesson_progress, owned_buildings, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, support_messages, support_threads, tariff_history, user_discounts, users |
| J33 | coin_wallets, lesson_progress, owned_buildings, rewarded_questions, student_achievements, student_profiles, student_xp, subscription_history, subscriptions, tariff_history, user_discounts, users |
| J34 | coin_wallets, lesson_progress, owned_buildings, rewarded_questions, student_achievements, student_profiles, student_xp, subscriptions, user_discounts, users |
| J35 | coin_wallets, payment_events, payment_quotes, payment_transactions, student_profiles, student_xp, subscriptions, user_discounts, users |
| J36 | coin_wallets, payment_quotes, student_profiles, student_xp, subscriptions, user_discounts, users |
| J37 | coin_wallets, student_profiles, student_xp, subscriptions, user_discounts, users |
| J38 | google_play_events, google_play_purchase_intents, google_play_purchases, payment_events, payment_quotes, payment_transactions, subscription_plans, user_discounts, users |
| J39 | google_play_events, google_play_purchase_intents, google_play_purchases, subscription_history, subscription_plans, subscriptions, tariff_history, user_discounts, users |
| J40 | google_play_events, google_play_purchase_intents, subscriptions, users |
| J41 | google_play_events, google_play_purchases, subscription_history, subscription_plans, subscriptions, tariff_history, users |
| J42 | google_play_purchases, subscription_history, subscription_plans, subscriptions, tariff_history, users |
| J43 | house_store_items |
| J44 | lesson_progress |
| J45 | media_blobs |
| J46 | owner_card_configs |
| J47 | parental_consents |
| J48 | parental_consents, refresh_tokens |
| J49 | payment_quotes, payment_transactions |
| J50 | payments, purchase_events |
| J51 | platform_configs |
| J52 | rag_knowledge_chunks, rag_knowledge_docs |
| J53 | rag_knowledge_docs |
| J54 | refresh_tokens |
| J55 | sms_logs, users |
| J56 | subscriptions, users |
| J57 | support_messages |
| J58 | support_messages, support_threads |
| J59 | support_threads |
| J60 | test_attempts |
| J61 | user_announcement_dismissals |

### WebSocket va marshrut ustuvorligi

| Transport yoki yo‘l | Holat | Auth / admin | Manba va dalil |
|---|---|---|---|
| `WS /ws` (HTTP hisobidan tashqari) | LEGACY · Realtime ko‘chishi NOT STARTED | Upgrade ochiq. Shaxs tasdiqlanadigan xabarlar student/admin JWT bilan, admin kanali uchun rol tarmog‘i bor | `src/server.ts:27`, `src/modules/support/support.socket.ts:46`, `:111`. Support handlerlari `support_threads`, `support_messages` va repo keshiga bog‘liq (`src/utils/repository.ts:1231`). |
| `GET /api/admin/questions/template.csv` | COMPLETED · statik nuqson tasdiqlandi | admin JWT | Oldingi `GET /questions/:id` `template.csv` ni ID sifatida qabul qilib javob qaytaradi. CSV handleriga o‘tilmaydi (`src/modules/admin/admin.routes.ts:3341`, `:3408`). |
| `PATCH /api/students/avatar` | COMPLETED · dublikat tasdiqlandi | student JWT | Router `src/app.ts:166` da avval ulangan. Uning `src/modules/students/profile.routes.ts:290` dagi handleridan keyin `src/app.ts:204` da alias qayta ro‘yxatga olingan. |

## Ilova B. Buyruqlar va Git dalillari

**COMPLETED** · F = /Users/mirzobek/Desktop/MathCity Ai (mathcity-frontend), B = /private/tmp/mathcity-backend-migration-20261211. Desktop/mathcity-backend katalogida .git topilmadi. Backend ishchi nusxasi migratsiya branch’i va origin orqali tasdiqlandi. Barcha yo‘llar F yoki B ildiziga nisbatan.

### F · Git

Lokal va remote-tracking branchlar (git branch -a).

~~~text
feat/responsive-tablet-desktop
  feature/admin-realtime-update
  feature/click-payme-billing
  feature/google-play-billing
  feature/google-play-billing-v2
* feature/supabase-full-migration
  local/backup-google-play-billing-18781426
  main
  netlify-admin-deploy
  remotes/origin/HEAD -> origin/main
  remotes/origin/dependabot/github_actions/actions/checkout-7
  remotes/origin/dependabot/github_actions/actions/setup-java-5
  remotes/origin/dependabot/github_actions/actions/setup-node-7
  remotes/origin/dependabot/github_actions/docker/login-action-4
  remotes/origin/dependabot/github_actions/gitleaks/gitleaks-action-3
  remotes/origin/dependabot/npm_and_yarn/backend/dotenv-18.0.10
  remotes/origin/dependabot/npm_and_yarn/backend/prisma-7.10.1
  remotes/origin/dependabot/npm_and_yarn/backend/prisma/client-7.10.1
  remotes/origin/dependabot/npm_and_yarn/backend/types/node-26.6.6
  remotes/origin/dependabot/npm_and_yarn/backend/types/supertest-7.2.1
  remotes/origin/dependabot/pub/frontend/cupertino_icons-2.0.0
  remotes/origin/dependabot/pub/frontend/flutter_lints-6.0.0
  remotes/origin/dependabot/pub/frontend/flutter_secure_storage-11.2.0
  remotes/origin/dependabot/pub/frontend/intl-0.20.3
  remotes/origin/dependabot/pub/frontend/multi-fd6c170957
  remotes/origin/feat/responsive-tablet-desktop
  remotes/origin/feature/google-play-billing
  remotes/origin/feature/supabase-full-migration
  remotes/origin/gh-pages
  remotes/origin/main
  remotes/origin/netlify-admin-deploy
~~~

GitHub’da jonli refs (git ls-remote --heads origin).

~~~text
3713dd4e47261d374ca6812d664c904c0818edda	refs/heads/feature/google-play-billing
eadc8235d181f0f427530bce804b7208d9af2e71	refs/heads/feature/supabase-full-migration
d29f26424ea3cf30d7d94f9ce8a6d799f6b53226	refs/heads/main
~~~

Joriy ishchi nusxa, git log --oneline -20.

~~~text
3243af19 docs: record passing migration CI runs
56381bf0 docs: report Supabase migration status and blockers
78279168 Verify legacy data and Auth readiness for Supabase cutover
6b3ff3e5 Verify and document Render production snapshot migration
30eedc68 Use Node for admin build assertions in CI
672e3d0e Match Flutter golden CI to macOS 27
23e2cff0 Remove full card number input from admin panel
4c54ca68 Run Flutter goldens on macOS and record migration evidence
b46088a0 Prepare MathCity clients and production migration runbooks
f6364c28 fix(auth): distinguish cold-start 5xx/timeout from 401 and add warm-up queue + Render always-on docs
e5e99031 feat(ui,billing): fix AI Ustoz layout, refine tariff selection flow, checkout logos, and Play release readiness
8e0f6a96 fix(ui,billing): fix GlassBottomNav & dashboard layout, retire legacy payment sheet, unify Play Billing checkout & diagnostics
a553d796 fix(payment): remove parental permission notice from checkout sheet
940beabb test(goldens): capture deterministic lessons_768 baseline after shell tests
553e400a feat(nav): implement Liquid Glass bottom navigation and stateful indexed shell
8bd7ccdc fix(admin): restore page vertical scrolling, sticky sidebar, modal lock cleanup, and broken AI chart JS
93b7ae8d test(goldens): update baselines for intentional Premium darslar and ProfileSubscriptionCard UI changes
3b2c9567 fix(billing): initialize InAppPurchase.instance lazily to avoid test channel errors
57e85557 feat(practice): enforce server-authoritative coins and add Premium/Profile/Coin tests
54578132 feat(profile): redesign ProfileSubscriptionCard with 6 billing states and Play ProductDetails pricing
~~~

Stash ro‘yxati va patch nomlari.

~~~text
∅
~~~

So‘ralgan git diff --stat main...feature/supabase-full-migration.

~~~text
fatal: main...feature/supabase-full-migration: no merge base
~~~

F uchun tegishli GitHub main bilan uch nuqtali muqobil solishtirish.

~~~text
138 files changed, 17172 insertions(+), 6155 deletions(-)
~~~

### B · Git

Lokal va remote-tracking branchlar (git branch -a).

~~~text
* feature/supabase-full-migration
  main
  remotes/origin/HEAD -> origin/main
  remotes/origin/feature/supabase-full-migration
  remotes/origin/fix/audit-remediation
  remotes/origin/main
~~~

GitHub’da jonli refs (git ls-remote --heads origin).

~~~text
2afb3b530abe62cf0eef25579db5c637628d6ccb	refs/heads/feature/supabase-full-migration
4a08adab1e29f7e1f32ef2ef8adf6f8e4f1a302e	refs/heads/fix/audit-remediation
f2b28cd8ed29e9af9f602c642dd234ad4ddf0879	refs/heads/main
~~~

Joriy ishchi nusxa, git log --oneline -20.

~~~text
2afb3b5 docs: record hosted curriculum sync verification
c25fb04 feat(supabase): add safe module catalog reads
97dd1d7 feat(supabase): add safe curriculum synchronization tool
7fbdb5e feat(api): add safe Supabase lesson catalog read
b1ded64 feat(auth): migrate legacy bcrypt identities safely
0dec875 Accept Flutter API prefix on MathCity Edge read routes
d4c422c Accept only last four digits in admin card settings
abed0dd Allocate memory for backend CI regression suite
32b1acc Require verified provider credentials for social login
7e4d9ed Establish Supabase schema and scoped student APIs
e96ffb1 Merge remote-tracking branch 'origin/fix/audit-remediation' into feature/supabase-full-migration
f2b28cd hotfix(cors): allow X-App-Flavor header in CORS preflight
4a08ada fix(prisma): reconcile production migration drift and table ordering
84469be fix(security): upgrade zod to 4.6.7 to resolve high advisory
a00ea4c fix: harden backend security billing and database migrations
b01aee0 fix(env): fail closed with 503 on unconfigured admin login instead of crashing Render boot
1c7cf25 feat(sync): sync complete Finance, Ads Studio, Grade 2 Part 2, Support Voice, 512MB Render optimization & safe admin env fallback
130d645 Secure admin authentication and reset flow
9ae639a fix(support): accept and play uploaded voice messages
0db1363 fix(cors): allow Nemagov admin origin
~~~

Stash ro‘yxati va patch nomlari.

~~~text
stash@{0}: On feature/supabase-full-migration: Preserve generated baseline test files
M	data/rag_knowledge.json
~~~

So‘ralgan git diff --stat main...feature/supabase-full-migration.

~~~text
.env.example                                       |     42 +
 .github/workflows/migration-validation.yml         |     70 +
 .gitignore                                         |      5 +-
 data/rag_knowledge.json                            |   5590 +-
 docs/STATIC_CURRICULUM_SYNC.md                     |     53 +
 package-lock.json                                  |     14 +-
 package.json                                       |      3 +-
 .../migration.sql                                  |     73 +
 .../migration.sql                                  |    135 +
 .../20261205180730_add_billing_models/rollback.sql |      6 +
 .../migration.sql                                  |     72 +
 .../rollback.sql                                   |      3 +
 .../SAFE_ROLLBACK.sql                              |     15 +
 .../migration.sql                                  |    421 +
 prisma/schema.prisma                               |    620 +-
 public/admin/index.html                            |    425 +-
 public/web/account-deletion.html                   |    102 +
 .../web/assets/assets/house_game/js/itemBuilder.js |      1 -
 public/web/assets/assets/house_game/js/scene.js    |     44 +-
 public/web/assets/fonts/MaterialIcons-Regular.otf  |    Bin 41192 -> 40440 bytes
 public/web/flutter_bootstrap.js                    |      2 +-
 public/web/house_game/js/itemBuilder.js            |      1 +
 public/web/house_game/js/scene.js                  |     44 +-
 public/web/main.dart.js                            | 205207 +++++++++---------
 public/web/privacy.html                            |    362 +-
 public/web/terms.html                              |    105 +
 render.yaml                                        |      6 +-
 scripts/migrate-auth-users.py                      |    220 +
 scripts/sync_static_curriculum.cjs                 |    489 +
 src/app.ts                                         |     13 +-
 src/billing/billing.persistence.ts                 |    978 +
 src/billing/googlePlay.billing.ts                  |   1067 +
 src/billing/googlePlay.client.ts                   |    142 +
 src/billing/googlePlay.crypto.ts                   |     49 +
 src/billing/pricing.service.ts                     |    168 +
 src/config/env.ts                                  |     54 +-
 src/config/security.ts                             |     11 +-
 src/middleware/auth.ts                             |    133 +-
 src/middleware/rateLimit.ts                        |    123 +-
 src/modules/admin/admin.routes.ts                  |    362 +-
 src/modules/admin/aiAnalyticsStore.ts              |    157 +-
 src/modules/ai_teacher/ai.routes.ts                |    168 +-
 src/modules/auth/auth.routes.ts                    |    413 +-
 src/modules/auth/sessionTokens.ts                  |    437 +
 src/modules/eligibility/eligibility.routes.ts      |      2 +-
 src/modules/games/games.routes.ts                  |      2 +-
 src/modules/media/media.routes.ts                  |      4 +-
 src/modules/payments/click.routes.ts               |   1619 +-
 src/modules/payments/paymentStore.ts               |    105 +-
 src/modules/pricing/discountStore.ts               |     82 +-
 src/modules/pricing/offer.routes.ts                |     60 +-
 src/modules/pricing/pricing.routes.ts              |     67 +-
 src/modules/promotions/promotions.routes.ts        |     29 +-
 src/modules/settings/settings.routes.ts            |     96 +-
 src/modules/students/profile.routes.ts             |      4 +-
 src/modules/subscriptions/googlePlay.routes.ts     |    301 +
 src/modules/subscriptions/subscriptions.routes.ts  |    103 +-
 src/server.ts                                      |     76 +-
 src/utils/age.ts                                   |     34 +-
 src/utils/cloudStorage.ts                          |     80 +
 src/utils/repository.ts                            |    294 +-
 supabase/.env.example                              |      2 +
 supabase/.gitignore                                |     12 +
 supabase/README.md                                 |      7 +
 supabase/config.jsonc                              |    501 +
 supabase/functions/mathcity-v1/index.ts            |    335 +
 supabase/functions/mathcity-v1/index_test.ts       |    282 +
 .../migrations/20261211000100_legacy_schema.sql    |   3029 +
 .../migrations/20261211000200_student_identity.sql |     39 +
 .../migrations/20261211000300_private_media.sql    |      6 +
 supabase/migrations/20261211000400_ai_history.sql  |     94 +
 .../20261211000500_password_identity_link.sql      |     48 +
 .../20261211000600_auth_identity_mapping.sql       |     55 +
 .../20261211000700_lesson_catalog_read.sql         |    107 +
 .../20261211000800_module_catalog_read.sql         |    248 +
 supabase/supabase.lock                             |    296 +
 supabase/tests/auth_identity_link.sql              |     62 +
 supabase/tests/lesson_catalog_read.sql             |     63 +
 supabase/tests/module_catalog_read.sql             |     68 +
 supabase/tests/student_isolation.sql               |    118 +
 tests/age.test.ts                                  |     62 +-
 tests/auditRemediationSecurity.test.ts             |    275 +
 tests/authSystem.test.ts                           |     36 +-
 tests/billingPersistence.test.ts                   |    272 +
 tests/billingPricingService.test.ts                |     44 +
 tests/clickShop.test.ts                            |    347 +
 tests/discountAndPricingSystem.test.ts             |     47 +-
 tests/financeDashboard.test.ts                     |    146 +-
 tests/googlePlayBilling.test.ts                    |    153 +
 tests/helpers/clickBillingTestHelper.ts            |    105 +
 tests/houseStoreAndFinance.test.ts                 |     15 +-
 tests/leaderboardContestAndAnnouncements.test.ts   |     45 +-
 tests/paymeMerchant.test.ts                        |    372 +
 tests/plansRewardsQuotaHistory.test.ts             |     71 +-
 tests/securityAndIsolation.test.ts                 |     33 +-
 tests/securityCors.test.ts                         |     16 +-
 tests/socialAuthAndProfile.test.ts                 |      7 +-
 tests/specialOffer7Days.test.ts                    |     29 +-
 tests/staticCurriculumSync.test.js                 |     97 +
 tests/userDataIsolation.test.ts                    |     65 +-
 tests/v6Features.test.ts                           |     81 +-
 101 files changed, 125937 insertions(+), 103116 deletions(-)
~~~

### Audit amallari

| Holat | Amalda ishlatilgan usul/buyruq | Natija |
|---|---|---|
| COMPLETED | git status, branch -a, log -20, merge-base, diff --stat, stash list/show, rev-list, ls-remote --heads | Ikkala repo. Masofaviy GitHub holati bilan lokal tracking ref alohida tekshirildi. |
| COMPLETED | TypeScript compiler AST traversal, rg, git show | 359 HTTP satr, WebSocket alohida (A); Flutter chaqiruv zanjirlari (D). |
| COMPLETED | gh api .../actions/runs/{id} va .../logs | Backend 48832802121, frontend 48834150123 success. Media, release va billingning jonli provayder sinovlari bu workflowlarga kirmaydi. |
| COMPLETED | psql -XwqAt service=mathcity-render-ro, PGOPTIONS bilan transaction read-only; supabase db query --remote --read-only | Ikkalasida SELECT current_setting(transaction_read_only) → on. Katalog, constraints, indeks, trigger, policy, extension, enum, COUNT(*) hamda shaxssiz agregatlar E ilovada. CLI telemetriyasi o‘chirildi. |
| PARTIALLY COMPLETED | prisma migrate status --schema prisma/schema.prisma | R exit 1, 11 pending. S native CLI ulanishi BLOCKED, migration jurnallari SELECT orqali o‘qildi. |
| COMPLETED | git log -S, Git obyektlari, redacted scanner, arxiv ichidagi fayllar | Qamrov, topilmalar va cheklovlar F ilovada. |
| COMPLETED | git --no-optional-locks status --short; git diff --no-ext-diff; git hash-object | Boshlang‘ich/yakuniy status solishtirildi. Commit, push, checkout, fetch, deploy va DB yozuvi bajarilmadi. |

### Yakuniy ishchi daraxt tekshiruvi

**COMPLETED** · Audit boshlanishidagi status bilan yakuniy status farqi faqat F ildiziga qo‘shilgan ushbu hisobot. Oldingi besh faylning mtime’i auditdan oldingi sana, yakuniy qayta tekshiruvda ularning Git blob fingerprintlari ham saqlangan. Hisobot untracked, commit qilinmagan.

Frontend — git --no-optional-locks status --short

~~~text
 M docs/API_REFERENCE.md
 M docs/FINAL_MIGRATION_REPORT.md
 M scripts/backup_db.sh
?? FULL_MIGRATION_AUDIT.md
?? MATHCITY_FINAL_DEPLOYMENT_REPORT.md
~~~

Backend — git --no-optional-locks status --short

~~~text
 M data/rag_knowledge.json
~~~

## Ilova C. BLOCKED bandlar va ochish shartlari

| ID | Holat va bajarilmagan tekshiruv | Nima kerak |
|---|---|---|
| B-01 | BLOCKED · S uchun native `prisma migrate status` | Supabase sessiya pooler yoki direct TLS read-only DSN/pg_service. Host/parolni chatga yozmasdan himoyalangan profil sifatida sozlash. Jonli S katalogi va migration tarixini SQL bilan allaqachon o‘qidik. |
| B-02 | BLOCKED · Hosted A/B va admin E2E, qurilma va private media | Ikki oldindan yaratilgan sintetik staging o‘quvchi, alohida staging admin, ikkita test qurilma yoki emulator va test obyektlari. |
| B-03 | BLOCKED · Auth recovery, Google/Apple, release SHA tasdig‘i | Staging SMTP inbox, identifikator mapping egasi, OAuth/Apple/Play signing konfiguratsiyasiga qiymatlarni ko‘rsatmaydigan read-only access. Google-only hisob uchun verified subject va egasining ruxsati. |
| B-04 | BLOCKED · Google Play/RTDN, Click/Payme, Gemini va expiry E2E | Staging provider sandbox hisoblari/merchant, test SKU va eventlar, test kvotasi, davr va tarif uchun fixture. Jonli to‘lov yoki pullik xizmat xaridi talab qilinmaydi. |
| B-05 | BLOCKED · Production release, admin host, secret rotatsiyasi va legacy runtime provenance | Render/Vercel/Netlify/store deployment SHA, routing/host va aktiv secret versiyasi metama’lumotlari, build provenance va release-to-endpoint mosligi. Maxfiy qiymat kerak emas. |
| B-06 | BLOCKED · Reproduktiv Flutter main baseline hamda bir-biriga aloqasiz Git branch konfliktlari | Qaysi main’ni release baseline sifatida qabul qilish, o‘sha SHA’dagi analyze/test CI jurnali yoki izolyatsiyalangan, kesh yozishi mumkin bo‘lgan runner; Click/Payme kabi reflar uchun tegishli remote commit. |
| B-07 | BLOCKED · Yakuniy delta, cutover va rollback vaqti | 1–7-bosqichlar qabul dalillari va egasi belgilaydigan alohida rehearsal/cutover oynasi. Render hamda webhook routing o‘zgarishi keyingi alohida tasdiqqa bog‘liq. |

## Ilova D. Flutter va admin — ekranlar va API bog‘lanishi

**COMPLETED** · 198 Dart fayl tekshirildi. Har bir *screen.dart dagi 51 ta Screen komponenti quyida. Ekran nomi uning routerda foydalanuvchiga ochiqligini anglatmaydi. Router (lib/app/router.dart:68) navigatsiya yo‘llarini belgilaydi. Quyidagi endpointlar /api bazasiga nisbatan, WS alohida. Satrda bevosita chaqiriq yoki widget ishlatgan provider/hodisaga mansub chaqiriq beriladi. Doimiy foydalanuvchi holati barcha ekranlar uchun umumiy bo‘lishi mumkin. Runtime tarmoq trassasi UNVERIFIED.

| Ekran va dalil | Bevosita endpoint yoki provider orqali bog‘lanish |
|---|---|
| `AchievementsScreen` · `lib/features/achievements/achievements_screen.dart:12` | StudentNotifier GET /achievements, POST /achievements/:key/claim (student_provider.dart:584, :635). |
| `AccessDeniedScreen` · `lib/features/age_eligibility/access_denied_screen.dart:7` | Mahalliy rad etish sahifasi. |
| `TeenZiyoTutorScreen` · `lib/features/ai_teacher/teen_ziyo_tutor_screen.dart:19` | GET /ai/quota; GET /ai/conversations; GET /ai/conversations/:param; POST /ai/conversations/batch-delete; POST /ai/conversations/restore; POST /ai/feedback; POST /ai/report; POST /ai/chat/image; POST /ai/chat/stream; POST /ai/chat. AI chat, quota, history va fayl: Render API orqali. |
| `ZiyoTutorScreen` · `lib/features/ai_teacher/ziyo_tutor_screen.dart:147` | GET /ai/quota; GET /ai/conversations; POST /ai/conversations/batch-delete; POST /ai/conversations/restore; GET /ai/conversations/:param; DELETE /ai/conversations/:param; POST /ai/chat/voice; POST /ai/chat/image; POST /ai/chat/stream; POST /ai/chat; POST /ai/feedback; POST /ai/report. AI chat, quota, history, speech/voice/camera/gallery. ImagePicker va recorder ziyo_tutor_screen.dart:159. |
| `AnalyticsScreen` · `lib/features/analytics/analytics_screen.dart:8` | StudentNotifier GET /stats (:667). |
| `TeenAnalyticsScreen` · `lib/features/analytics/teen_analytics_screen.dart:6` | Mahalliy vizual ma’lumot. |
| `CompleteProfileScreen` · `lib/features/auth/complete_profile_screen.dart:12` | AuthService GET /auth/username-available, /auth/username-suggestions, POST /auth/complete-profile (auth_service.dart:897, :940, :992). |
| `ForgotPasswordScreen` · `lib/features/auth/forgot_password_screen.dart:7` | AuthService POST /auth/forgot-password, /auth/reset-password (auth_service.dart:676, :717). |
| `LoginScreen` · `lib/features/auth/login_screen.dart:13` | AuthService POST /auth/login yoki /auth/google (auth_service.dart:203, :406). |
| `RegisterScreen` · `lib/features/auth/register_screen.dart:10` | AuthService POST /auth/register va username tekshiruvi (auth_service.dart:514, :897). |
| `CityScreen` · `lib/features/city/city_screen.dart:13` | GET /city; POST /city/citizens/recruit; POST /city/car/upgrade. StudentNotifier city purchase (:1135). |
| `TeenCityScreen` · `lib/features/city/teen_city_screen.dart:8` | StudentProvider holati va lokal ko‘rinish. |
| `DailyTasksScreen` · `lib/features/daily_tasks/daily_tasks_screen.dart:10` | StudentNotifier GET daily missions, POST /daily-tasks/:key/claim (:538, :555). |
| `DriftCarGameScreen` · `lib/features/games/drift_car_game_screen.dart:8` | GET /games/cars; POST /games/cars/:param/buy; POST /games/cars/:param/customize; POST /games/cars/:param/repair; POST /games/drift/score |
| `EquationScaleScreen` · `lib/features/games/equation_scale/equation_scale_screen.dart:16` | POST /games/tenglama_tarozisi/start; POST /games/tenglama_tarozisi/finish |
| `FractionBattleGameScreen` · `lib/features/games/fraction_battle_game_screen.dart:9` | POST /games/hint; POST /games/kasrlar-jangi/result |
| `FractionPizzaScreen` · `lib/features/games/fraction_pizza/fraction_pizza_screen.dart:16` | POST /games/kasr_pitsa/start; POST /games/kasr_pitsa/finish |
| `GameResultScreen` · `lib/features/games/game_result_screen.dart:7` | Natija parametrlari va studentProvider holati. |
| `GamesHubScreen` · `lib/features/games/games_hub_screen.dart:15` | GET /games |
| `HouseBuildingScreen` · `lib/features/games/house_building_screen.dart:182` | GET /games/house-building; POST /games/house-building/build; POST /games/house-building/buy |
| `MathDuelScreen` · `lib/features/games/math_duel/math_duel_screen.dart:28` | POST /games/matematik_duel/start; POST /games/matematik_duel/finish |
| `MemoryCardsScreen` · `lib/features/games/memory_cards/memory_cards_screen.dart:31` | POST /games/xotira_kartalari/start; POST /games/xotira_kartalari/finish |
| `NumberMazeScreen` · `lib/features/games/number_maze/number_maze_screen.dart:28` | POST /games/raqamlar_labirinti/start; POST /games/raqamlar_labirinti/finish |
| `PatternDetectiveScreen` · `lib/features/games/pattern_detective/pattern_detective_screen.dart:16` | POST /games/qonuniyat_detektivi/start; POST /games/qonuniyat_detektivi/finish |
| `TugOfWarScreen` · `lib/features/games/screens/tug_of_war_screen.dart:14` | TugOfWarController bilan lokal o‘yin va natija (tug_of_war_controller.dart:174). Screen va controllerda HTTP literal aniqlanmadi. |
| `SpeedMathScreen` · `lib/features/games/speed_math/speed_math_screen.dart:16` | POST /games/tezkor_hisob/start; POST /games/tezkor_hisob/finish |
| `KidsDesktopScreen` · `lib/features/home/kids_desktop_screen.dart:7` | StudentProvider profil holati va navigatsiya. |
| `KidsHomeScreen` · `lib/features/home/kids_home_screen.dart:32` | GET /games/house-building. Student profil/aktivlik/missions providerlari (:388, :509, :538), child widgetlar. |
| `KidsTabletScreen` · `lib/features/home/kids_tablet_screen.dart:8` | StudentProvider profil holati, dashboard child widgetlari. |
| `TeenDesktopScreen` · `lib/features/home/teen_desktop_screen.dart:9` | StudentProvider profil holati va navigatsiya. |
| `TeenHomeScreen` · `lib/features/home/teen_home_screen.dart:12` | StudentProvider profil holati va navigatsiya. |
| `LeaderboardScreen` · `lib/features/leaderboard/leaderboard_screen.dart:102` | GET /leaderboard; GET /students/leaderboard/me |
| `PrivacyPolicyScreen` · `lib/features/legal/privacy_policy_screen.dart:6` | Lokal yuridik matn. |
| `TermsOfServiceScreen` · `lib/features/legal/terms_of_service_screen.dart:6` | Lokal yuridik matn. |
| `LessonCompleteScreen` · `lib/features/lessons/lesson_complete_screen.dart:10` | StudentNotifier refreshProfile → GET /profile/summary, alternativ /students/profile (:388, :462). |
| `LessonReaderScreen` · `lib/features/lessons/lesson_reader_screen.dart:25` | POST /lessons/:param/step; POST /lessons/:param/test/save; POST /lessons/:param/test/start; POST /lessons/:param/test/submit; GET /modules; GET /modules/:param/lessons; GET /lessons/:param; POST /lessons/:param/complete. Step, test va reward holati Render. Katalog o‘qish qismi Edge’da mavjud. |
| `LessonsScreen` · `lib/features/lessons/lessons_screen.dart:19` | GET /modules; GET /lessons. Katalog o‘qish uchun Edge ekvivalenti A da. |
| `ModuleLessonsScreen` · `lib/features/lessons/module_lessons_screen.dart:17` | GET /modules/:param/lessons; GET /modules/:param. Katalog GET uchun Edge ekvivalenti A da. |
| `TeenCourseMapScreen` · `lib/features/lessons/teen_course_map_screen.dart:6` | Lokal dars xaritasi. Navigatsiya dars o‘quvchisini ochadi. |
| `IntroScreen` · `lib/features/onboarding/intro_screen.dart:22` | Auth/register, profil onboarding provider orqali. |
| `WelcomeScreen` · `lib/features/onboarding/welcome_screen.dart:11` | AuthService POST /auth/google. |
| `AddPaymentScreen` · `lib/features/payment/add_payment_screen.dart:6` | MathCityProScreen checkout/delegat (add_payment_screen.dart:20). |
| `ExerciseScreen` · `lib/features/practice/exercise_screen.dart:19` | StudentNotifier.submitAnswer → POST /practice/submit (:789, :1075); ExerciseRepository lokal mashq faylini ham o‘qiydi. |
| `ProLessonsScreen` · `lib/features/pro_lessons/pro_lessons_screen.dart:15` | GET /pro-lessons/overview; GET /pro-lessons/lesson/:id (pro_lessons_screen.dart:353) |
| `ProfileScreen` · `lib/features/profile/profile_screen.dart:24` | GET /profile/summary, /profile/study-history, weekly activity, pricing va support unread; avatar PATCH /users/me/avatar (student_provider.dart:257, :388, :509, :528). |
| `CertificateScreen` · `lib/features/settings/certificate_screen.dart:13` | StudentProvider saqlagan profil va lokal certificate. |
| `MathCityProScreen` · `lib/features/settings/mathcity_pro_screen.dart:17` | PlayBillingService GET /subscriptions/google-play/catalog, POST /subscriptions/google-play/intent, /verify, /restore (play_billing_service.dart:287, :295, :310, :318); pricing va profil. |
| `SettingsScreen` · `lib/features/settings/settings_screen.dart:14` | StudentNotifier GET/PATCH /settings, GET /me/export, DELETE /me va logout (student_provider.dart:677, :689, :698, :709). |
| `TariflarScreen` · `lib/features/settings/tariflar_screen.dart:16` | POST /subscriptions/cancel. PlayBillingService checkout/restore ham ishlatiladi. |
| `SplashScreen` · `lib/features/splash/splash_screen.dart:11` | Saqlangan session/profile, refresh va GET /auth/me (auth_service.dart:608, :623). |
| `SupportScreen` · `lib/features/support/support_screen.dart:159` | GET /support/messages; POST /support/read; POST /support/messages; DELETE /support/messages/:param. SupportProvider unread va /ws, audio/rasm yuklash, sessiya JWT. |

### Login, offline, AI va admin

| Yo‘nalish | Holat va dalil |
|---|---|
| Login/registratsiya | PARTIALLY COMPLETED · auth_service.dart:203, :406, :514, :753, :792. Google button login_screen.dart:743. Apple servis implementatsiyasi bor. lib bo‘yicha signInWithApple chaqiruvi faqat metod deklaratsiyasida uchradi. Ulanadigan UI va real provider E2E kerak. Username qoidalari va unique indeks 5-bo‘limda. docs/GOOGLE_PLAY_SETUP.md:98 debug, release va Play imzolarini ko‘rsatadi. Console’da ro‘yxatdan o‘tgan SHA-1 BLOCKED. |
| Recovery | PARTIALLY COMPLETED · forgot_password_screen.dart:103, auth_service.dart:676, :717 aniq legacy endpointlardan foydalanadi; D-02. |
| API / flavor | PARTIALLY COMPLETED · lib/core/config/app_config.dart:3, :40, :48 Render default, dart-define va /api qo‘shish; API client :53 Play release sarlavhasi. Admin localhost:4000 HTTP/WS fallback admin/index.html:7028, :14006. |
| Progress va offline | PARTIALLY COMPLETED · lib/core/storage/storage_service.dart:94 student snapshot, :224 user+lesson saved attempt. lib/shared/providers/student_provider.dart:332, :1042, :1065, :1186 Offline answers va sync queue replay; :1411 logout cache tozalaydi. Navbat elementlaridagi owner/idempotency, parallel replay va qurilmalararo conflict resolution UNVERIFIED. |
| Darslar va AI | PARTIALLY COMPLETED · 11 sinfdagi actual dars va modul taqsimoti 5-bo‘lim, 20 savol D-06. lib/features/ai_teacher/ziyo_tutor_screen.dart:159, :683 rasm/ovoz va galereya, A da Edge history o‘qish bor. AI uchun mobil shell tab va home tugma bor (lib/core/widgets/kids_shell_layout.dart:43, lib/features/home/kids_home_screen.dart:626, lib/app/router.dart:134); barcha ekran ustidagi doimiy suzuvchi tugma UNVERIFIED. |
| Admin | PARTIALLY COMPLETED · admin/build.mjs:3 HTTPS config. Moliya admin/index.html:10163, :10188, e’lonlar :12497, tarif hisoboti :8085, AI hisoboti :10988, support WS :13991. Barchasi Express bilan bog‘langan. Vercel va Netlify preview failure (§2.2), production host BLOCKED. |
| Build va baseline | PARTIALLY COMPLETED · exact remote eadc8235 Actions 48834150123 analyze clean, 499/499 test o‘tdi. Eski /private/tmp/mathcity-flutter-baseline.log ham 499, HEAD markeri yo‘q. Lokal main boshqa ildiz; haqiqiy origin/main d29f2642 Actions ro‘yxati 0. main bilan reproduktiv delta BLOCKED. Oldingi web (build/web), Play APK/AAB (F ilova) va /private/tmp/mathcity-release-{web,apk,aab}.log mavjud. Joriy Supabase release build va real qurilma E2E UNVERIFIED. |


### Flutter router bilan o‘zaro tekshiruv

**COMPLETED** · lib/app/router.dart dagi 54 ta literal path. Ekranning HTTP amallari yuqorida. Support suratini to‘liq ekran qilish lib/features/support/support_screen.dart:1436 dagi alohida MaterialPageRoute orqali mavjud media URL’ni o‘qiydi. Pro va profil ichki navigatorlari mavjud MathCityProScreen’ni ochadi (pro_lessons_screen.dart:439, profile_subscription_card.dart:122).

| Path | Widget / yo‘naltirish | router.dart qatori |
|---|---|---:|
| `/` | SplashScreen | 68 |
| `/login` | LoginScreen | 72 |
| `/register` | RegisterScreen | 76 |
| `/auth/forgot-password` | ForgotPasswordScreen | 80 |
| `/complete-profile` | CompleteProfileScreen | 84 |
| `/onboarding/complete-profile` | CompleteProfileScreen | 88 |
| `/welcome` | WelcomeScreen | 92 |
| `/onboarding/intro` | IntroScreen | 96 |
| `/access-denied` | AccessDeniedScreen | 100 |
| `/kids/home` | KidsDesktopScreen, KidsHomeScreen, KidsTabletScreen | 111 |
| `/kids/lessons` | LessonsScreen | 124 |
| `/kids/ai-tutor` | ZiyoTutorScreen | 134 |
| `/kids/leaderboard` | LeaderboardScreen | 144 |
| `/kids/profile` | ProfileScreen | 154 |
| `/kids/lessons/module/:id` | ModuleLessonsScreen | 165 |
| `/kids/lesson/:id` | LessonReaderScreen | 171 |
| `/kids/exercise/:id` | ExerciseScreen | 177 |
| `/kids/exercise` | ExerciseScreen | 185 |
| `/kids/lesson-complete` | LessonCompleteScreen | 192 |
| `/kids/games` | GamesHubScreen | 196 |
| `/kids/house-building` | HouseBuildingScreen | 200 |
| `/kids/games/house-building` | HouseBuildingScreen | 204 |
| `/kids/games/fraction-battle` | FractionBattleGameScreen | 208 |
| `/kids/games/drift-car` | DriftCarGameScreen | 212 |
| `/games/tug-of-war` | TugOfWarScreen | 216 |
| `/kids/games/tug-of-war` | TugOfWarScreen | 224 |
| `/kids/games/speed-math` | SpeedMathScreen | 232 |
| `/kids/games/memory-cards` | MemoryCardsScreen | 236 |
| `/kids/games/number-maze` | NumberMazeScreen | 240 |
| `/kids/games/math-duel` | MathDuelScreen | 244 |
| `/kids/games/equation-scale` | EquationScaleScreen | 248 |
| `/kids/games/fraction-pizza` | FractionPizzaScreen | 252 |
| `/kids/games/pattern-detective` | PatternDetectiveScreen | 256 |
| `/kids/pro-lessons` | ProLessonsScreen | 260 |
| `/kids/games/result` | GameResultScreen | 264 |
| `/kids/city` | redirect → /kids/home | 270 |
| `/kids/daily-tasks` | DailyTasksScreen | 274 |
| `/kids/achievements` | AchievementsScreen | 278 |
| `/kids/analytics` | AnalyticsScreen | 282 |
| `/teen/home` | TeenDesktopScreen, TeenHomeScreen | 287 |
| `/teen/courses` | TeenCourseMapScreen | 294 |
| `/teen/ai-tutor` | TeenZiyoTutorScreen | 298 |
| `/teen/city` | TeenCityScreen | 302 |
| `/teen/analytics` | TeenAnalyticsScreen | 306 |
| `/settings` | SettingsScreen | 311 |
| `/support` | SupportScreen | 315 |
| `/settings/certificate` | CertificateScreen | 343 |
| `/kids/pro` | MathCityProScreen | 347 |
| `/tariflar` | MathCityProScreen | 382 |
| `/pro` | MathCityProScreen | 392 |
| `/payment/add` | MathCityProScreen | 402 |
| `/privacy-policy` | PrivacyPolicyScreen | 411 |
| `/privacy` | PrivacyPolicyScreen | 415 |
| `/terms` | TermsOfServiceScreen | 419 |

## Ilova E. Jonli PostgreSQL katalogi va jadval farqlari

**COMPLETED** · R = Render, S = Supabase. Metama’lumot so‘rovlari va har jadvalga COUNT(*). Ikkala sessiyada transaction_read_only=on va TimeZone=UTC. Bir tomondagi barcha hisoblar bitta SELECT snapshotida. Tomonlar orasida umumiy tranzaksiya yo‘q. R katalogi 2026-12-12 05:44:46.356178+00, S katalogi 2026-12-12 05:44:45.9998+00.

| Jadval (public) | Qator R / S | RLS R / S | Ustun R / S | PK, FK, UNIQUE constraint R / S | Indeks R / S | Trigger R / S |
|---|---:|---|---|---|---|---|
| `_prisma_migrations` | 9 / 9 | yo‘q / ha | 8 / 8 | 1,0,0 / 1,0,0 | 1 / 1 | 0 / 0 |
| `account_deletion_requests` | — / 0 | — / ha | — / 10 | — / 1,0,0 | — / 2 | — / 0 |
| `achievements` | 4 / 4 | yo‘q / ha | 8 / 8 | 1,0,0 / 1,0,0 | 2 / 2 | 0 / 0 |
| `admin_audit_logs` | 0 / 0 | yo‘q / ha | 8 / 8 | 1,1,0 / 1,1,0 | 1 / 1 | 0 / 0 |
| `admin_bonuses` | — / 0 | — / ha | — / 14 | — / 1,0,0 | — / 2 | — / 0 |
| `ai_conversations` | 3 / 3 | yo‘q / ha | 5 / 5 | 1,1,0 / 1,1,0 | 1 / 1 | 0 / 0 |
| `ai_daily_usage` | 3 / 3 | yo‘q / ha | 9 / 9 | 1,0,0 / 1,0,0 | 3 / 3 | 0 / 0 |
| `ai_messages` | 8 / 8 | yo‘q / ha | 8 / 8 | 1,2,0 / 1,2,0 | 1 / 1 | 0 / 0 |
| `ai_query_logs` | 4 / 4 | yo‘q / ha | 18 / 18 | 1,0,0 / 1,0,0 | 1 / 4 | 0 / 0 |
| `ai_reports` | — / 0 | — / ha | — / 13 | — / 1,1,0 | — / 3 | — / 0 |
| `ai_usage` | 0 / 0 | yo‘q / ha | 7 / 7 | 1,1,0 / 1,1,0 | 2 / 2 | 0 / 0 |
| `announcements` | 2 / 2 | yo‘q / ha | 31 / 31 | 1,0,0 / 1,0,0 | 2 / 2 | 0 / 0 |
| `auth_sessions` | 0 / 0 | yo‘q / ha | 5 / 5 | 1,1,0 / 1,1,0 | 2 / 2 | 0 / 0 |
| `building_definitions` | 11 / 11 | yo‘q / ha | 10 / 10 | 1,0,0 / 1,0,0 | 2 / 2 | 0 / 0 |
| `coin_transactions` | 0 / 0 | yo‘q / ha | 7 / 7 | 1,1,0 / 1,1,0 | 2 / 2 | 0 / 0 |
| `coin_wallets` | 17 / 17 | yo‘q / ha | 5 / 5 | 1,1,0 / 1,1,0 | 2 / 2 | 0 / 0 |
| `courses` | 6 / 17 | yo‘q / ha | 9 / 9 | 1,0,0 / 1,0,0 | 1 / 1 | 0 / 0 |
| `daily_activities` | — / 0 | — / ha | — / 9 | — / 1,1,0 | — / 3 | — / 0 |
| `daily_tasks` | 4 / 4 | yo‘q / ha | 8 / 8 | 1,0,0 / 1,0,0 | 2 / 2 | 0 / 0 |
| `exercise_attempts` | 0 / 0 | yo‘q / ha | 8 / 8 | 1,2,0 / 1,2,0 | 1 / 1 | 0 / 0 |
| `game_cars` | — / 0 | — / ha | — / 16 | — / 1,0,0 | — / 2 | — / 0 |
| `game_definitions` | 0 / 0 | yo‘q / ha | 8 / 8 | 1,0,0 / 1,0,0 | 2 / 2 | 0 / 0 |
| `game_drift_scores` | — / 0 | — / ha | — / 10 | — / 1,2,0 | — / 1 | — / 0 |
| `game_sessions` | 0 / 0 | yo‘q / ha | 7 / 7 | 1,2,0 / 1,2,0 | 1 / 1 | 0 / 0 |
| `google_play_events` | — / 0 | — / ha | — / 8 | — / 1,2,0 | — / 4 | — / 0 |
| `google_play_purchase_intents` | — / 0 | — / ha | — / 16 | — / 1,3,0 | — / 3 | — / 0 |
| `google_play_purchases` | — / 0 | — / ha | — / 18 | — / 1,2,0 | — / 5 | — / 0 |
| `house_store_items` | — / 0 | — / ha | — / 37 | — / 1,0,0 | — / 3 | — / 0 |
| `lesson_progress` | 0 / 0 | yo‘q / ha | 14 / 14 | 1,2,0 / 1,2,0 | 2 / 2 | 0 / 0 |
| `lessons` | 15 / 411 | yo‘q / ha | 14 / 26 | 1,1,0 / 1,2,0 | 1 / 1 | 0 / 0 |
| `media_attachments` | 0 / 0 | yo‘q / ha | 9 / 9 | 1,1,0 / 1,1,0 | 2 / 2 | 0 / 0 |
| `media_blobs` | 7 / 7 | yo‘q / ha | 6 / 6 | 1,0,0 / 1,0,0 | 2 / 2 | 0 / 0 |
| `modules` | — / 26 | — / ha | — / 9 | — / 1,0,0 | — / 1 | — / 0 |
| `owned_buildings` | 0 / 0 | yo‘q / ha | 7 / 7 | 1,2,0 / 1,2,0 | 2 / 2 | 0 / 0 |
| `owner_card_configs` | — / 0 | — / ha | — / 9 | — / 1,0,0 | — / 1 | — / 0 |
| `parental_consents` | — / 0 | — / ha | — / 11 | — / 1,1,0 | — / 2 | — / 0 |
| `payment_events` | — / 0 | — / ha | — / 8 | — / 1,2,0 | — / 2 | — / 0 |
| `payment_quotes` | — / 0 | — / ha | — / 12 | — / 1,2,0 | — / 2 | — / 0 |
| `payment_transactions` | — / 0 | — / ha | — / 17 | — / 1,3,2 | — / 4 | — / 0 |
| `payments` | 0 / 0 | yo‘q / ha | 20 / 23 | 1,0,0 / 1,0,1 | 3 / 4 | 0 / 0 |
| `platform_configs` | 1 / 1 | yo‘q / ha | 3 / 3 | 1,0,0 / 1,0,0 | 1 / 1 | 0 / 0 |
| `purchase_events` | 17 / 17 | yo‘q / ha | 10 / 10 | 1,1,0 / 1,1,0 | 3 / 3 | 0 / 0 |
| `questions` | 180 / 6299 | yo‘q / ha | 14 / 18 | 1,2,0 / 1,2,0 | 1 / 1 | 0 / 0 |
| `rag_knowledge_chunks` | 7 / 7 | yo‘q / ha | 6 / 6 | 1,1,0 / 1,1,0 | 1 / 2 | 0 / 0 |
| `rag_knowledge_docs` | 7 / 7 | yo‘q / ha | 17 / 17 | 1,0,0 / 1,0,0 | 1 / 2 | 0 / 0 |
| `rate_limit_entries` | — / 0 | — / ha | — / 4 | — / 1,0,0 | — / 2 | — / 0 |
| `refresh_tokens` | — / 0 | — / ha | — / 12 | — / 1,1,0 | — / 4 | — / 0 |
| `rewarded_questions` | 0 / 0 | yo‘q / ha | 4 / 4 | 1,2,0 / 1,2,0 | 2 / 2 | 0 / 0 |
| `sections` | 18 / 650 | yo‘q / ha | 5 / 5 | 1,1,0 / 1,1,0 | 1 / 1 | 0 / 0 |
| `sms_logs` | — / 0 | — / ha | — / 7 | — / 1,1,0 | — / 2 | — / 0 |
| `student_achievements` | 3 / 3 | yo‘q / ha | 4 / 4 | 1,2,0 / 1,2,0 | 2 / 2 | 0 / 0 |
| `student_daily_tasks` | 0 / 0 | yo‘q / ha | 7 / 7 | 1,2,0 / 1,2,0 | 2 / 2 | 0 / 0 |
| `student_profiles` | 17 / 17 | yo‘q / ha | 11 / 11 | 1,1,0 / 1,1,0 | 2 / 2 | 0 / 0 |
| `student_xp` | 17 / 17 | yo‘q / ha | 6 / 6 | 1,1,0 / 1,1,0 | 2 / 2 | 0 / 0 |
| `subscription_history` | — / 0 | — / ha | — / 9 | — / 1,2,0 | — / 2 | — / 0 |
| `subscription_plans` | — / 0 | — / ha | — / 8 | — / 1,0,0 | — / 2 | — / 0 |
| `subscriptions` | 17 / 17 | yo‘q / ha | 13 / 13 | 1,1,0 / 1,1,0 | 2 / 2 | 0 / 0 |
| `support_messages` | 75 / 75 | yo‘q / ha | 25 / 25 | 1,2,0 / 1,2,0 | 3 / 4 | 0 / 0 |
| `support_threads` | 12 / 12 | yo‘q / ha | 8 / 8 | 1,1,0 / 1,1,0 | 3 / 3 | 0 / 0 |
| `tariff_history` | — / 0 | — / ha | — / 12 | — / 1,0,0 | — / 4 | — / 0 |
| `terms_acceptances` | — / 0 | — / ha | — / 5 | — / 1,1,0 | — / 2 | — / 0 |
| `test_attempts` | 0 / 0 | yo‘q / ha | 11 / 11 | 1,2,0 / 1,2,0 | 1 / 1 | 0 / 0 |
| `user_announcement_dismissals` | 6 / 6 | yo‘q / ha | 4 / 4 | 1,1,0 / 1,1,0 | 3 / 3 | 0 / 0 |
| `user_discounts` | — / 0 | — / ha | — / 8 | — / 1,1,1 | — / 2 | — / 0 |
| `user_game_cars` | — / 0 | — / ha | — / 8 | — / 1,2,0 | — / 2 | — / 0 |
| `users` | 17 / 17 | yo‘q / ha | 18 / 18 | 1,0,0 / 1,0,0 | 6 / 6 | 0 / 0 |
| `xp_transactions` | 0 / 0 | yo‘q / ha | 6 / 6 | 1,1,0 / 1,1,0 | 1 / 1 | 0 / 0 |

— jadval mavjud emas. UNIQUE indekslar indeks ustunida ham hisoblangan. Faqat R da 0, faqat S da 25, umumiy 42. Jami qator R 487, S 7 671. Sonlar tengligi alohida yozuvlar tengligini tasdiqlamaydi.

### Ustun, constraint va indeks farqlari

**COMPLETED** · Faqat farqlar. + S da qo‘shilgan, − faqat R da, → ta’rif o‘zgargan. Bir xil elementlar yuqoridagi umumiy sonlarga kiradi. Ustun nomi ortidan SQL turi, NULL talabi va mavjud DEFAULT berilgan.

| Jadval | Ustun farqi | Constraint farqi | Indeks farqi |
|---|---|---|---|
| `account_deletion_requests` | + `created_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `email text NULL`<br>+ `id text NOT NULL`<br>+ `identifier text NOT NULL`<br>+ `processed_at timestamp(3) without time zone NULL`<br>+ `reason text NULL`<br>+ `requested_ip text NULL`<br>+ `status text NOT NULL DEFAULT 'PENDING'::text`<br>+ `user_id text NULL`<br>+ `username text NULL` | + `account_deletion_requests_pkey PRIMARY KEY (id)` | + `account_deletion_requests_pkey UNIQUE btree (id)`<br>+ `account_deletion_requests_status_created_at_idx btree (status, created_at)` |
| `admin_bonuses` | + `admin_id text NOT NULL DEFAULT 'admin'::text`<br>+ `admin_name text NOT NULL DEFAULT 'MathCity Admin'::text`<br>+ `bonus_type text NOT NULL DEFAULT 'COIN'::text`<br>+ `coins_granted integer NOT NULL DEFAULT 0`<br>+ `created_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `id text NOT NULL`<br>+ `is_revenue_included boolean NOT NULL DEFAULT false`<br>+ `max_days_granted integer NOT NULL DEFAULT 0`<br>+ `pro_days_granted integer NOT NULL DEFAULT 0`<br>+ `reason text NOT NULL`<br>+ `student_name text NOT NULL DEFAULT 'O‘quvchi'::text`<br>+ `student_username text NOT NULL DEFAULT '—'::text`<br>+ `user_id text NOT NULL`<br>+ `xp_granted integer NOT NULL DEFAULT 0` | + `admin_bonuses_pkey PRIMARY KEY (id)` | + `admin_bonuses_pkey UNIQUE btree (id)`<br>+ `admin_bonuses_user_created_idx btree (user_id, created_at)` |
| `ai_daily_usage` | `updated_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP` → `updated_at timestamp(3) without time zone NOT NULL` | bir xil | bir xil |
| `ai_query_logs` | bir xil | bir xil | + `ai_query_logs_feedback_idx btree (feedback)`<br>+ `ai_query_logs_from_knowledge_base_idx btree (from_knowledge_base)`<br>+ `ai_query_logs_user_id_created_at_idx btree (user_id, created_at)` |
| `ai_reports` | + `answer text NULL`<br>+ `category text NOT NULL DEFAULT 'INAPPROPRIATE_OR_WRONG'::text`<br>+ `conversation_id text NULL`<br>+ `created_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `details text NULL`<br>+ `id text NOT NULL`<br>+ `log_id text NULL`<br>+ `prompt text NULL`<br>+ `reason text NOT NULL`<br>+ `resolved_at timestamp(3) without time zone NULL`<br>+ `resolved_by text NULL`<br>+ `status text NOT NULL DEFAULT 'OPEN'::text`<br>+ `user_id text NOT NULL` | + `ai_reports_pkey PRIMARY KEY (id)`<br>+ `ai_reports_user_id_fkey FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `ai_reports_pkey UNIQUE btree (id)`<br>+ `ai_reports_status_created_at_idx btree (status, created_at)`<br>+ `ai_reports_user_id_created_at_idx btree (user_id, created_at)` |
| `announcements` | `updated_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP` → `updated_at timestamp(3) without time zone NOT NULL` | bir xil | bir xil |
| `daily_activities` | + `correctAnswers integer NOT NULL DEFAULT 0`<br>+ `createdAt timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `date text NOT NULL`<br>+ `id text NOT NULL`<br>+ `lessonsCompleted integer NOT NULL DEFAULT 0`<br>+ `level text NOT NULL DEFAULT 'NONE'::text`<br>+ `score integer NOT NULL DEFAULT 0`<br>+ `updatedAt timestamp(3) without time zone NOT NULL`<br>+ `userId text NOT NULL` | + `daily_activities_pkey PRIMARY KEY (id)`<br>+ `daily_activities_userId_fkey FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `daily_activities_pkey UNIQUE btree (id)`<br>+ `daily_activities_userId_date_key UNIQUE btree ("userId", date)`<br>+ `daily_activities_userId_idx btree ("userId")` |
| `game_cars` | + `acceleration double precision NOT NULL`<br>+ `category text NOT NULL`<br>+ `createdAt timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `defaultColor text NOT NULL DEFAULT '#E11D48'::text`<br>+ `defaultWheels text NOT NULL DEFAULT 'sport_5spoke'::text`<br>+ `description text NOT NULL`<br>+ `driftRating double precision NOT NULL`<br>+ `engineSoundType text NOT NULL`<br>+ `handling double precision NOT NULL`<br>+ `id text NOT NULL`<br>+ `isLockedByDefault boolean NOT NULL DEFAULT true`<br>+ `key text NOT NULL`<br>+ `mass integer NOT NULL`<br>+ `maxSpeed integer NOT NULL`<br>+ `name text NOT NULL`<br>+ `priceCoins integer NOT NULL DEFAULT 0` | + `game_cars_pkey PRIMARY KEY (id)` | + `game_cars_key_key UNIQUE btree (key)`<br>+ `game_cars_pkey UNIQUE btree (id)` |
| `game_drift_scores` | + `carKey text NOT NULL`<br>+ `coinsAwarded integer NOT NULL DEFAULT 0`<br>+ `createdAt timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `durationSeconds integer NOT NULL DEFAULT 60`<br>+ `id text NOT NULL`<br>+ `maxCombo integer NOT NULL DEFAULT 1`<br>+ `maxSpeedReached integer NOT NULL DEFAULT 0`<br>+ `mode text NOT NULL DEFAULT 'drift'::text`<br>+ `score integer NOT NULL`<br>+ `userId text NOT NULL` | + `game_drift_scores_carKey_fkey FOREIGN KEY ("carKey") REFERENCES game_cars(key) ON UPDATE CASCADE ON DELETE CASCADE`<br>+ `game_drift_scores_pkey PRIMARY KEY (id)`<br>+ `game_drift_scores_userId_fkey FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `game_drift_scores_pkey UNIQUE btree (id)` |
| `google_play_events` | + `created_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `event_type text NOT NULL`<br>+ `id text NOT NULL`<br>+ `message_id text NULL`<br>+ `payload jsonb NOT NULL`<br>+ `processed_at timestamp(3) without time zone NULL`<br>+ `purchase_id text NULL`<br>+ `user_id text NULL` | + `google_play_events_pkey PRIMARY KEY (id)`<br>+ `google_play_events_purchase_id_fkey FOREIGN KEY (purchase_id) REFERENCES google_play_purchases(id) ON UPDATE CASCADE ON DELETE SET NULL`<br>+ `google_play_events_user_id_fkey FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE SET NULL` | + `google_play_events_event_type_created_at_idx btree (event_type, created_at)`<br>+ `google_play_events_message_id_key UNIQUE btree (message_id)`<br>+ `google_play_events_pkey UNIQUE btree (id)`<br>+ `google_play_events_user_id_created_at_idx btree (user_id, created_at)` |
| `google_play_purchase_intents` | + `base_plan_id text NOT NULL`<br>+ `base_price_uzs integer NOT NULL`<br>+ `created_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `discount_amount_uzs integer NOT NULL DEFAULT 0`<br>+ `discount_expires_at timestamp(3) without time zone NULL`<br>+ `discount_percent integer NOT NULL DEFAULT 0`<br>+ `expires_at timestamp(3) without time zone NOT NULL`<br>+ `final_price_uzs integer NOT NULL`<br>+ `id text NOT NULL`<br>+ `offer_id text NULL`<br>+ `plan_id text NOT NULL`<br>+ `product_id text NOT NULL`<br>+ `purchase_id text NULL`<br>+ `status text NOT NULL DEFAULT 'PENDING'::text`<br>+ `updated_at timestamp(3) without time zone NOT NULL`<br>+ `user_id text NOT NULL` | + `google_play_purchase_intents_pkey PRIMARY KEY (id)`<br>+ `google_play_purchase_intents_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES subscription_plans(id) ON UPDATE CASCADE ON DELETE RESTRICT`<br>+ `google_play_purchase_intents_purchase_id_fkey FOREIGN KEY (purchase_id) REFERENCES google_play_purchases(id) ON UPDATE CASCADE ON DELETE SET NULL`<br>+ `google_play_purchase_intents_user_id_fkey FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `google_play_purchase_intents_pkey UNIQUE btree (id)`<br>+ `google_play_purchase_intents_purchase_id_key UNIQUE btree (purchase_id)`<br>+ `google_play_purchase_intents_user_id_status_expires_at_idx btree (user_id, status, expires_at)` |
| `google_play_purchases` | + `acknowledgement_state text NOT NULL`<br>+ `base_plan_id text NOT NULL`<br>+ `created_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `encrypted_token text NOT NULL`<br>+ `expires_at timestamp(3) without time zone NOT NULL`<br>+ `id text NOT NULL`<br>+ `last_verified_at timestamp(3) without time zone NOT NULL`<br>+ `latest_order_id text NULL`<br>+ `metadata jsonb NULL`<br>+ `offer_id text NULL`<br>+ `plan_id text NOT NULL`<br>+ `product_id text NOT NULL`<br>+ `started_at timestamp(3) without time zone NULL`<br>+ `subscription_state text NOT NULL`<br>+ `test_purchase boolean NOT NULL DEFAULT false`<br>+ `token_hash text NOT NULL`<br>+ `updated_at timestamp(3) without time zone NOT NULL`<br>+ `user_id text NOT NULL` | + `google_play_purchases_pkey PRIMARY KEY (id)`<br>+ `google_play_purchases_plan_id_fkey FOREIGN KEY (plan_id) REFERENCES subscription_plans(id) ON UPDATE CASCADE ON DELETE RESTRICT`<br>+ `google_play_purchases_user_id_fkey FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `google_play_purchases_last_verified_at_idx btree (last_verified_at)`<br>+ `google_play_purchases_latest_order_id_key UNIQUE btree (latest_order_id)`<br>+ `google_play_purchases_pkey UNIQUE btree (id)`<br>+ `google_play_purchases_token_hash_key UNIQUE btree (token_hash)`<br>+ `google_play_purchases_user_id_subscription_state_expires_at_idx btree (user_id, subscription_state, expires_at)` |
| `house_store_items` | + `available_colors jsonb NULL`<br>+ `badge text NULL`<br>+ `category text NOT NULL DEFAULT 'extras'::text`<br>+ `created_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `default_color text NULL`<br>+ `dependency_label text NOT NULL DEFAULT '—'::text`<br>+ `depth integer NOT NULL DEFAULT 1`<br>+ `description text NOT NULL DEFAULT ''::text`<br>+ `discount_ends_at timestamp(3) without time zone NULL`<br>+ `discount_percent integer NULL`<br>+ `height double precision NOT NULL DEFAULT 1.0`<br>+ `id text NOT NULL`<br>+ `is_active boolean NOT NULL DEFAULT true`<br>+ `is_deleted boolean NOT NULL DEFAULT false`<br>+ `is_special boolean NOT NULL DEFAULT false`<br>+ `model_lod_url text NULL`<br>+ `model_url text NULL`<br>+ `name text NOT NULL`<br>+ `pos_x double precision NOT NULL DEFAULT 0.0`<br>+ `pos_y double precision NOT NULL DEFAULT 0.0`<br>+ `pos_z double precision NOT NULL DEFAULT 0.0`<br>+ `prerequisite text NULL`<br>+ `prerequisites_json jsonb NULL`<br>+ `price integer NOT NULL DEFAULT 50`<br>+ `rot_x double precision NOT NULL DEFAULT 0.0`<br>+ `rot_y double precision NOT NULL DEFAULT 0.0`<br>+ `rot_z double precision NOT NULL DEFAULT 0.0`<br>+ `scale double precision NOT NULL DEFAULT 1.0`<br>+ `sold_count integer NOT NULL DEFAULT 0`<br>+ `sort_order integer NOT NULL DEFAULT 0`<br>+ `stage_number integer NOT NULL DEFAULT 1`<br>+ `thumbnail_url text NULL`<br>+ `tier_restriction text NOT NULL DEFAULT 'ALL'::text`<br>+ `updated_at timestamp(3) without time zone NOT NULL`<br>+ `width integer NOT NULL DEFAULT 1`<br>+ `xp_reward integer NOT NULL DEFAULT 10`<br>+ `zone text NOT NULL DEFAULT 'any'::text` | + `house_store_items_pkey PRIMARY KEY (id)` | + `house_store_items_active_idx btree (is_active, is_deleted)`<br>+ `house_store_items_category_stage_sort_idx btree (category, stage_number, sort_order)`<br>+ `house_store_items_pkey UNIQUE btree (id)` |
| `lessons` | + `chapterTitle text NULL`<br>+ `coinReward integer NULL DEFAULT 10`<br>`contentMd text NOT NULL` → `contentMd text NOT NULL DEFAULT ''::text`<br>`courseId text NOT NULL` → `courseId text NULL`<br>`description text NOT NULL` → `description text NOT NULL DEFAULT ''::text`<br>+ `emoji text NULL`<br>+ `estMinutes integer NULL DEFAULT 7`<br>+ `grade integer NOT NULL DEFAULT 1`<br>+ `intro text NULL`<br>+ `keyPoints text NULL`<br>+ `miniExample text NULL`<br>+ `moduleId text NULL`<br>+ `questionCount integer NULL DEFAULT 5`<br>`rewardXP integer NOT NULL DEFAULT 50` → `rewardXP integer NOT NULL DEFAULT 100`<br>+ `shortDesc text NULL`<br>`topicKey text NOT NULL` → `topicKey text NOT NULL DEFAULT 'general'::text`<br>+ `xpReward integer NULL DEFAULT 100` | + `lessons_moduleId_fkey FOREIGN KEY ("moduleId") REFERENCES modules(id) ON UPDATE CASCADE ON DELETE CASCADE` | bir xil |
| `modules` | + `comingSoon boolean NOT NULL DEFAULT false`<br>+ `createdAt timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `grade integer NOT NULL DEFAULT 1`<br>+ `id text NOT NULL`<br>+ `orderIndex integer NOT NULL DEFAULT 1`<br>+ `part integer NOT NULL DEFAULT 1`<br>+ `subject text NOT NULL DEFAULT 'Matematika'::text`<br>+ `title text NOT NULL`<br>+ `updatedAt timestamp(3) without time zone NOT NULL` | + `modules_pkey PRIMARY KEY (id)` | + `modules_pkey UNIQUE btree (id)` |
| `owner_card_configs` | + `brand text NOT NULL DEFAULT 'HUMO'::text`<br>+ `holder_name text NOT NULL DEFAULT 'MathCity AI'::text`<br>+ `id text NOT NULL DEFAULT 'primary'::text`<br>+ `is_verified boolean NOT NULL DEFAULT true`<br>+ `last4 text NOT NULL DEFAULT '7821'::text`<br>+ `masked_card text NOT NULL`<br>+ `provider_token text NULL`<br>+ `updated_at timestamp(3) without time zone NOT NULL`<br>+ `updated_by text NOT NULL DEFAULT 'MathCity Admin'::text` | + `owner_card_configs_pkey PRIMARY KEY (id)` | + `owner_card_configs_pkey UNIQUE btree (id)` |
| `parental_consents` | + `consent_version text NOT NULL DEFAULT '2026-12-06'::text`<br>+ `consented_at timestamp(3) without time zone NULL`<br>+ `created_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `guardian_email text NULL`<br>+ `guardian_name text NULL`<br>+ `id text NOT NULL`<br>+ `ip_address text NULL`<br>+ `revoked_at timestamp(3) without time zone NULL`<br>+ `status text NOT NULL DEFAULT 'PENDING'::text`<br>+ `updated_at timestamp(3) without time zone NOT NULL`<br>+ `user_id text NOT NULL` | + `parental_consents_pkey PRIMARY KEY (id)`<br>+ `parental_consents_user_id_fkey FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `parental_consents_pkey UNIQUE btree (id)`<br>+ `parental_consents_user_id_key UNIQUE btree (user_id)` |
| `payment_events` | + `createdAt timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `id text NOT NULL`<br>+ `ipAddress text NULL`<br>+ `method text NOT NULL`<br>+ `payload jsonb NOT NULL`<br>+ `provider text NOT NULL`<br>+ `transactionId text NULL`<br>+ `userId text NULL` | + `payment_events_pkey PRIMARY KEY (id)`<br>+ `payment_events_transactionId_fkey FOREIGN KEY ("transactionId") REFERENCES payment_transactions(id) ON UPDATE CASCADE ON DELETE SET NULL`<br>+ `payment_events_userId_fkey FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE SET NULL` | + `payment_events_pkey UNIQUE btree (id)`<br>+ `payment_events_provider_createdAt_idx btree (provider, "createdAt")` |
| `payment_quotes` | + `baseAmountUzs integer NOT NULL`<br>+ `checkoutUrl text NULL`<br>+ `createdAt timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `discountAmountUzs integer NOT NULL`<br>+ `discountExpiresAt timestamp(3) without time zone NULL`<br>+ `expiresAt timestamp(3) without time zone NOT NULL`<br>+ `finalAmountUzs integer NOT NULL`<br>+ `id text NOT NULL`<br>+ `planId text NOT NULL`<br>+ `provider text NOT NULL`<br>+ `status text NOT NULL DEFAULT 'PENDING'::text`<br>+ `userId text NOT NULL` | + `payment_quotes_pkey PRIMARY KEY (id)`<br>+ `payment_quotes_planId_fkey FOREIGN KEY ("planId") REFERENCES subscription_plans(id) ON UPDATE CASCADE ON DELETE RESTRICT`<br>+ `payment_quotes_userId_fkey FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `payment_quotes_pkey UNIQUE btree (id)`<br>+ `payment_quotes_userId_expiresAt_idx btree ("userId", "expiresAt")` |
| `payment_transactions` | + `amountUzs integer NOT NULL`<br>+ `baseAmountUzs integer NOT NULL`<br>+ `createdAt timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `currency text NOT NULL DEFAULT 'UZS'::text`<br>+ `discountAmountUzs integer NOT NULL DEFAULT 0`<br>+ `discountPercent integer NOT NULL DEFAULT 0`<br>+ `expiresAt timestamp(3) without time zone NULL`<br>+ `id text NOT NULL`<br>+ `metadata jsonb NULL`<br>+ `paidAt timestamp(3) without time zone NULL`<br>+ `planId text NOT NULL`<br>+ `provider text NOT NULL`<br>+ `providerTransactionId text NOT NULL`<br>+ `quoteId text NULL`<br>+ `status text NOT NULL`<br>+ `updatedAt timestamp(3) without time zone NOT NULL`<br>+ `userId text NULL` | + `payment_transactions_pkey PRIMARY KEY (id)`<br>+ `payment_transactions_planId_fkey FOREIGN KEY ("planId") REFERENCES subscription_plans(id) ON UPDATE CASCADE ON DELETE RESTRICT`<br>+ `payment_transactions_provider_providerTransactionId_key UNIQUE (provider, "providerTransactionId")`<br>+ `payment_transactions_quoteId_fkey FOREIGN KEY ("quoteId") REFERENCES payment_quotes(id) ON UPDATE CASCADE ON DELETE SET NULL`<br>+ `payment_transactions_quoteId_key UNIQUE ("quoteId")`<br>+ `payment_transactions_userId_fkey FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE SET NULL` | + `payment_transactions_pkey UNIQUE btree (id)`<br>+ `payment_transactions_provider_providerTransactionId_key UNIQUE btree (provider, "providerTransactionId")`<br>+ `payment_transactions_quoteId_key UNIQUE btree ("quoteId")`<br>+ `payment_transactions_userId_status_idx btree ("userId", status)` |
| `payments` | + `refund_reason text NULL`<br>+ `refunded_at timestamp(3) without time zone NULL`<br>+ `refunded_by text NULL`<br>`updated_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP` → `updated_at timestamp(3) without time zone NOT NULL` | + `payments_transaction_id_key UNIQUE (transaction_id)` | + `payments_user_id_status_idx btree (user_id, status)` |
| `platform_configs` | `updated_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP` → `updated_at timestamp(3) without time zone NOT NULL` | bir xil | bir xil |
| `questions` | + `correctIndex integer NULL`<br>`hint text NOT NULL` → `hint text NULL`<br>+ `options text NULL`<br>+ `step integer NOT NULL DEFAULT 5`<br>+ `text text NULL` | bir xil | bir xil |
| `rag_knowledge_chunks` | bir xil | `rag_knowledge_chunks_doc_id_fkey FOREIGN KEY (doc_id) REFERENCES rag_knowledge_docs(id) ON DELETE CASCADE` → `rag_knowledge_chunks_doc_id_fkey FOREIGN KEY (doc_id) REFERENCES rag_knowledge_docs(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `rag_knowledge_chunks_doc_id_idx btree (doc_id)` |
| `rag_knowledge_docs` | `updated_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP` → `updated_at timestamp(3) without time zone NOT NULL` | bir xil | + `rag_knowledge_docs_category_is_active_idx btree (category, is_active)` |
| `rate_limit_entries` | + `count integer NOT NULL DEFAULT 1`<br>+ `key text NOT NULL`<br>+ `reset_at timestamp(3) without time zone NOT NULL`<br>+ `updated_at timestamp(3) without time zone NOT NULL` | + `rate_limit_entries_pkey PRIMARY KEY (key)` | + `rate_limit_entries_pkey UNIQUE btree (key)`<br>+ `rate_limit_entries_reset_at_idx btree (reset_at)` |
| `refresh_tokens` | + `created_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `expires_at timestamp(3) without time zone NOT NULL`<br>+ `family_id text NOT NULL`<br>+ `id text NOT NULL`<br>+ `ip_address text NULL`<br>+ `replaced_by_token_hash text NULL`<br>+ `revoked_at timestamp(3) without time zone NULL`<br>+ `revoked_reason text NULL`<br>+ `token_hash text NOT NULL`<br>+ `used_at timestamp(3) without time zone NULL`<br>+ `user_agent text NULL`<br>+ `user_id text NOT NULL` | + `refresh_tokens_pkey PRIMARY KEY (id)`<br>+ `refresh_tokens_user_id_fkey FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `refresh_tokens_expires_at_idx btree (expires_at)`<br>+ `refresh_tokens_pkey UNIQUE btree (id)`<br>+ `refresh_tokens_token_hash_key UNIQUE btree (token_hash)`<br>+ `refresh_tokens_user_id_family_id_idx btree (user_id, family_id)` |
| `sms_logs` | + `created_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `id text NOT NULL`<br>+ `message text NOT NULL`<br>+ `phone text NOT NULL`<br>+ `provider_response text NULL`<br>+ `status text NOT NULL`<br>+ `user_id text NOT NULL` | + `sms_logs_pkey PRIMARY KEY (id)`<br>+ `sms_logs_user_id_fkey FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `sms_logs_pkey UNIQUE btree (id)`<br>+ `sms_logs_user_id_idx btree (user_id)` |
| `subscription_history` | + `createdAt timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `expiresAt timestamp(3) without time zone NOT NULL`<br>+ `id text NOT NULL`<br>+ `metadata jsonb NULL`<br>+ `planId text NOT NULL`<br>+ `source text NOT NULL`<br>+ `startedAt timestamp(3) without time zone NOT NULL`<br>+ `status text NOT NULL`<br>+ `userId text NOT NULL` | + `subscription_history_pkey PRIMARY KEY (id)`<br>+ `subscription_history_planId_fkey FOREIGN KEY ("planId") REFERENCES subscription_plans(id) ON UPDATE CASCADE ON DELETE RESTRICT`<br>+ `subscription_history_userId_fkey FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `subscription_history_pkey UNIQUE btree (id)`<br>+ `subscription_history_userId_createdAt_idx btree ("userId", "createdAt")` |
| `subscription_plans` | + `basePriceUzs integer NOT NULL`<br>+ `billingCycle text NOT NULL`<br>+ `createdAt timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `discountPercent integer NOT NULL DEFAULT 30`<br>+ `id text NOT NULL`<br>+ `isActive boolean NOT NULL DEFAULT true`<br>+ `tier "Plan" NOT NULL`<br>+ `updatedAt timestamp(3) without time zone NOT NULL` | + `subscription_plans_pkey PRIMARY KEY (id)` | + `subscription_plans_pkey UNIQUE btree (id)`<br>+ `subscription_plans_tier_billingCycle_key UNIQUE btree (tier, "billingCycle")` |
| `support_messages` | bir xil | bir xil | + `support_messages_user_role_read_idx btree (user_id, sender_role, read_at)` |
| `support_threads` | `updated_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP` → `updated_at timestamp(3) without time zone NOT NULL` | bir xil | bir xil |
| `tariff_history` | + `activated_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `created_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `expires_at timestamp(3) without time zone NOT NULL`<br>+ `id text NOT NULL`<br>+ `order_id text NULL`<br>+ `period text NOT NULL DEFAULT 'MONTHLY'::text`<br>+ `plan text NOT NULL`<br>+ `reason text NULL`<br>+ `source text NOT NULL DEFAULT 'PAYMENT'::text`<br>+ `status text NOT NULL DEFAULT 'ACTIVE'::text`<br>+ `updated_at timestamp(3) without time zone NOT NULL`<br>+ `user_id text NOT NULL` | + `tariff_history_pkey PRIMARY KEY (id)` | + `tariff_history_one_active_per_user_idx UNIQUE btree (user_id) WHERE (status = 'ACTIVE'::text)`<br>+ `tariff_history_pkey UNIQUE btree (id)`<br>+ `tariff_history_status_expires_at_idx btree (status, expires_at)`<br>+ `tariff_history_user_id_status_idx btree (user_id, status)` |
| `terms_acceptances` | + `accepted_at timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `id text NOT NULL`<br>+ `ip_address text NULL`<br>+ `user_id text NOT NULL`<br>+ `version text NOT NULL` | + `terms_acceptances_pkey PRIMARY KEY (id)`<br>+ `terms_acceptances_user_id_fkey FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `terms_acceptances_pkey UNIQUE btree (id)`<br>+ `terms_acceptances_user_id_accepted_at_idx btree (user_id, accepted_at)` |
| `user_discounts` | + `createdAt timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `discountEligible boolean NOT NULL DEFAULT false`<br>+ `discountExpiresAt timestamp(3) without time zone NOT NULL`<br>+ `discountPercent integer NOT NULL DEFAULT 30`<br>+ `discountStartedAt timestamp(3) without time zone NOT NULL`<br>+ `id text NOT NULL`<br>+ `updatedAt timestamp(3) without time zone NOT NULL`<br>+ `userId text NOT NULL` | + `user_discounts_pkey PRIMARY KEY (id)`<br>+ `user_discounts_userId_fkey FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE`<br>+ `user_discounts_userId_key UNIQUE ("userId")` | + `user_discounts_pkey UNIQUE btree (id)`<br>+ `user_discounts_userId_key UNIQUE btree ("userId")` |
| `user_game_cars` | + `carKey text NOT NULL`<br>+ `condition integer NOT NULL DEFAULT 100`<br>+ `id text NOT NULL`<br>+ `isFavorite boolean NOT NULL DEFAULT false`<br>+ `purchasedAt timestamp(3) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP`<br>+ `selectedColor text NOT NULL DEFAULT '#E11D48'::text`<br>+ `selectedWheels text NOT NULL DEFAULT 'sport_5spoke'::text`<br>+ `userId text NOT NULL` | + `user_game_cars_carKey_fkey FOREIGN KEY ("carKey") REFERENCES game_cars(key) ON UPDATE CASCADE ON DELETE CASCADE`<br>+ `user_game_cars_pkey PRIMARY KEY (id)`<br>+ `user_game_cars_userId_fkey FOREIGN KEY ("userId") REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE` | + `user_game_cars_pkey UNIQUE btree (id)`<br>+ `user_game_cars_userId_carKey_key UNIQUE btree ("userId", "carKey")` |

### RLS, policy, saqlash va funksiyalar

**COMPLETED** · pg_policies public, auth, storage, mathcity_private doirasida ikkala tomonda 0 siyosat qaytardi. S public bazaviy jadvallarida anon/authenticated hisoblari uchun SELECT, INSERT, UPDATE yoki DELETE grantiga ega (jadval, rol) juftliklari 0. USING (true) topilmadi. Mijoz amallari alohida RPC orqali o‘tadi. auth.users, mathcity_private.user_identities, storage.buckets va storage.objects da RLS yoqilgan. Yagona bucket `mathcity-ai-images` private, obyektlar 0. Render’da Supabase Storage sxemasi yo‘q.

| Doira | Render | Supabase |
|---|---|---|
| Sxemalar | `public` | `auth`<br>`extensions`<br>`graphql`<br>`graphql_public`<br>`mathcity_private`<br>`public`<br>`realtime`<br>`storage`<br>`supabase_migrations`<br>`vault` |
| Extension va versiya | `plpgsql 1.0` | `pg_stat_statements 1.11`<br>`pgcrypto 1.3`<br>`plpgsql 1.0`<br>`supabase_vault 0.3.2`<br>`uuid-ossp 1.1` |
| Ilova/Auth funksiyasi | 0 | `auth.email() invoker`<br>`auth.jwt() invoker`<br>`auth.role() invoker`<br>`auth.uid() invoker`<br>`public.mathcity_admin_link_legacy_password_identity(p_auth_user_id uuid, p_legacy_user_id text) SECURITY DEFINER`<br>`public.mathcity_v1_ai_history(conversation_id text, page_size integer, page_offset integer, search_text text) SECURITY DEFINER`<br>`public.mathcity_v1_list_lessons(p_grade integer, p_search text, p_category text, p_page integer, p_page_size integer) SECURITY DEFINER`<br>`public.mathcity_v1_list_modules(p_grade integer, p_module_id text) SECURITY DEFINER`<br>`public.mathcity_v1_module_lessons(p_module_id text) SECURITY DEFINER`<br>`public.mathcity_v1_student_profile() SECURITY DEFINER` |
| Ichki FK triggerlaridan tashqari triggerlar¹ | 0 | `storage.buckets · enforce_bucket_name_length_trigger`<br>`storage.buckets · enforce_versioning_status_transition`<br>`storage.buckets · protect_active_lifecycle_states`<br>`storage.buckets · protect_bucket_control_insert`<br>`storage.buckets · protect_bucket_control_update`<br>`storage.buckets · protect_bucket_control_update_role`<br>`storage.buckets · protect_buckets_delete`<br>`storage.buckets · wake_lifecycle_on_policy_write`<br>`storage.buckets · wake_lifecycle_on_versioning_enable`<br>`storage.objects · protect_objects_delete`<br>`storage.objects · update_objects_updated_at` |
| Enum qiymatlari | `public.CoinTransactionType (LESSON_COMPLETE, EXERCISE_CORRECT, GAME_REWARD, DAILY_TASK, ACHIEVEMENT_REWARD, BUILDING_PURCHASE, SYSTEM_GRANT)`<br>`public.Mode (KIDS)`<br>`public.Plan (FREE, PRO, MAX)`<br>`public.QuestionType (MULTIPLE_CHOICE, NUMERICAL_INPUT, FRACTION_MATCH, EQUATION_SOLVE, PATTERN_RECOGNITION)`<br>`public.Role (STUDENT)`<br>`public.SubscriptionStatus (FREE_TRIAL_ACTIVE, FREE_TRIAL_EXPIRED, PRO_ACTIVE, PRO_EXPIRED)`<br>`public.XPTransactionType (LESSON_COMPLETE, EXERCISE_CORRECT, GAME_REWARD, DAILY_TASK, ACHIEVEMENT)` | `auth.aal_level (aal1, aal2, aal3)`<br>`auth.code_challenge_method (s256, plain)`<br>`auth.factor_status (unverified, verified)`<br>`auth.factor_type (totp, webauthn, phone, recovery_code)`<br>`auth.oauth_authorization_status (pending, approved, denied, expired)`<br>`auth.oauth_client_type (public, confidential)`<br>`auth.oauth_registration_type (dynamic, manual)`<br>`auth.oauth_response_type (code)`<br>`auth.one_time_token_type (confirmation_token, reauthentication_token, recovery_token, email_change_token_new, email_change_token_current, phone_change_token)`<br>`public.CoinTransactionType (LESSON_COMPLETE, EXERCISE_CORRECT, GAME_REWARD, DAILY_TASK, ACHIEVEMENT_REWARD, BUILDING_PURCHASE, SYSTEM_GRANT, CAR_PURCHASE, CAR_REPAIR)`<br>`public.Mode (KIDS)`<br>`public.Plan (FREE, PRO, MAX)`<br>`public.QuestionType (MULTIPLE_CHOICE, NUMERICAL_INPUT, FRACTION_MATCH, EQUATION_SOLVE, PATTERN_RECOGNITION)`<br>`public.Role (STUDENT)`<br>`public.SubscriptionStatus (FREE_TRIAL_ACTIVE, FREE_TRIAL_EXPIRED, PRO_ACTIVE, PRO_EXPIRED)`<br>`public.XPTransactionType (LESSON_COMPLETE, EXERCISE_CORRECT, GAME_REWARD, DAILY_TASK, ACHIEVEMENT)`<br>`storage.buckettype (STANDARD, ANALYTICS, VECTOR)` |

¹ Triggerlar uchun public/auth/mathcity_private/storage tekshirildi. auth.users va public jadvallarda ichki FK triggerlaridan boshqa trigger 0.

### Prisma va Supabase migration jurnallari

**COMPLETED** · Ikkala _prisma_migrations jurnali uchun yakunlash/rollback belgilari va diskdagi SQL bilan SHA-256 mosligi tekshirildi. S dagi ushbu jadval legacy snapshot tarkibidan kelgan. Supabase platformasining mustaqil migration versiyalari `20261211000100`, `20261211000200`, `20261211000300`, `20261211000400`, `20261211000500`, `20261211000600`, `20261211000700`, `20261211000800`.

| Prisma SQL | Render | Supabase legacy jadvali | Disk SHA-256 bilan mosligi R / S |
|---|---|---|---|
| `20261119000000_init` | tugagan, rollback yo‘q, steps=0 | tugagan, rollback yo‘q, steps=0 | ha / ha |
| `20261120000000_ensure_legacy_finance_tables` | yozuv yo‘q | yozuv yo‘q | — / — |
| `20261123100000_remove_teen_mode` | tugagan, rollback yo‘q, steps=1 | tugagan, rollback yo‘q, steps=1 | ha / ha |
| `20261126190000_add_username_lower_unique` | tugagan, rollback yo‘q, steps=1 | tugagan, rollback yo‘q, steps=1 | ha / ha |
| `20261126193000_add_new_user_discount_and_announcement_dismissals` | tugagan, rollback yo‘q, steps=1 | tugagan, rollback yo‘q, steps=1 | ha / ha |
| `20261127110000_add_test_attempts_and_curriculum` | tugagan, rollback yo‘q, steps=1 | tugagan, rollback yo‘q, steps=1 | ha / ha |
| `20261127130000_add_is_review_to_lessons` | tugagan, rollback yo‘q, steps=1 | tugagan, rollback yo‘q, steps=1 | ha / ha |
| `20261201180000_add_support_threads_and_messages` | tugagan, rollback yo‘q, steps=1 | tugagan, rollback yo‘q, steps=1 | YO‘Q / YO‘Q |
| `20261202150000_add_house_store_finance_card_bonuses` | tugamagan, rollback yo‘q, steps=0 | tugamagan, rollback yo‘q, steps=0 | ha / ha |
| `20261202171000_single_active_tariff_and_fix_oversized` | yozuv yo‘q | yozuv yo‘q | — / — |
| `20261202180000_ai_daily_usage_counter` | yozuv yo‘q | yozuv yo‘q | — / — |
| `20261202183000_ensure_support_messages_read_at` | yozuv yo‘q | yozuv yo‘q | — / — |
| `20261203120000_add_test_saved_answers` | yozuv yo‘q | yozuv yo‘q | — / — |
| `20261203190000_support_telegram_voice_media` | yozuv yo‘q | yozuv yo‘q | — / — |
| `20261203200000_finance_dashboard_fields` | yozuv yo‘q | yozuv yo‘q | — / — |
| `20261204000000_ads_studio_fields` | yozuv yo‘q | yozuv yo‘q | — / — |
| `20261204190000_support_voice_metadata` | tugagan, rollback yo‘q, steps=1 | tugagan, rollback yo‘q, steps=1 | ha / ha |
| `20261205180730_add_billing_models` | yozuv yo‘q | yozuv yo‘q | — / — |
| `20261205200000_google_play_billing` | yozuv yo‘q | yozuv yo‘q | — / — |
| `20261206000000_reconcile_drift_and_security` | yozuv yo‘q | yozuv yo‘q | — / — |

**PARTIALLY COMPLETED** · Render’da prisma migrate status --schema prisma/schema.prisma exit 1, 11 migration hali qo‘llanmagan. S uchun CLI **BLOCKED** — libpq service va passfile faqat Render hisobiniki. Supabase Management API read-only SQL ishladi. Prisma CLI uchun Supabase TLS read-only PostgreSQL DSN/service kerak.

**PARTIALLY COMPLETED** · Ikkala public.users da jami 17, shundan 16 bcrypt prefiksli va 16 UUIDv4 formatli ID. S auth.users da 16 ta, email tasdiqlanganlari 0. Private mapping 16. Legacy text ID, Auth UUID va FK bog‘lanishlarini saqlash kerak (BE prisma/schema.prisma:61, supabase/migrations/20261211000600_auth_identity_mapping.sql:12). Oldingi import Google-only bitta account verified subject kutayotganini qayd qilgan (FE docs/DATABASE_MIGRATION_REPORT.md:14). Vaqt zonasi ikkala sessiyada UTC. Timestamp without time zone ustunlarida ilgari yozilgan vaqtlarning hududiy ma’nosi aniqlanmadi.


### Namunaviy o‘qish so‘rovlari

**COMPLETED** · Jonli so‘rovlarda katalog metadata va agregatlar olindi. Quyida auditdagi hisoblash usulining qisqa reproduktiv ko‘rinishi keltirilgan.

~~~sql
SELECT current_setting('transaction_read_only'), current_setting('server_version_num');

SELECT c.relname, c.relrowsecurity
FROM pg_catalog.pg_class AS c
JOIN pg_catalog.pg_namespace AS n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind IN ('r','p')
ORDER BY c.relname;

SELECT schemaname, tablename, policyname, roles, cmd, qual, with_check
FROM pg_catalog.pg_policies
WHERE schemaname IN ('public','mathcity_private','auth','storage');

SELECT migration_name, finished_at IS NOT NULL AS finished,
       rolled_back_at IS NOT NULL AS rolled_back, applied_steps_count
FROM public._prisma_migrations
ORDER BY started_at;

SELECT n, count(*) AS lessons FROM (
  SELECT l.id, count(q.id) AS n
  FROM public.lessons l LEFT JOIN public.questions q
    ON q."lessonId"=l.id AND lower(q.kind)='test'
  GROUP BY l.id
) AS tests_per_lesson GROUP BY n ORDER BY n;
~~~

Jadval sonlarida katalogdan olingan har bir nom identifikator sifatida quote qilindi. Bir tomondagi har bir `SELECT count(*) FROM public."<jadval>"` `UNION ALL` bilan bitta statement ichida bajarildi. Strukturaviy taqqoslashda `pg_attribute` + `pg_attrdef`, `pg_constraint`, `pg_indexes`, `pg_trigger`, `pg_proc`, `pg_type` + `pg_enum` va `pg_extension` o‘qildi. Live Supabase `pg_publication_tables` public jadvallar uchun bo‘sh; platforma funksiya ruxsatlari `has_function_privilege` orqali uchta rol bo‘yicha tekshirildi.

## Ilova F. Maxfiy qiymatlar tekshiruvi

**COMPLETED — statik tekshiruv.** F `3243af19` va B `2afb3b5` ning barcha mahalliy reachable ref’lari (stash va remote-tracking ref’lar mavjud bo‘lsa, ular ham), joriy tracked va ignore qilinmagan fayllari, lokal mobil/web buildlar ko‘rildi. Git obyektlari va ZIP a’zolari xotirada o‘qildi. Maxfiy qiymatlar tashqi xizmatga yuborilmadi. Quyidagi PASS faqat tekshirilgan nusxa va aniqlovchi andozalar doirasida. Obfuskatsiya, runtime injection, boshqa klonlar hamda do‘konga aynan qaysi build yuborilgani `UNVERIFIED`.

| Tekshiruv | Natija | Dalil |
|---|---|---|
| Supabase privileged qiymatlari, Git tarixi | PASS | `git rev-list --objects --all` + `git cat-file --batch` B 1 043 blob (137 565 008 bayt), F 3 159 blob (327 686 346 bayt). Literal JWT payloadlari Base64URL dekodlanib role tekshirildi. `service_role` yoki `supabase_admin` roli yoxud `sb_secret_` andozasiga mos kalit topilmadi. Google API key, Google OAuth secret va PEM private key andozalari bo‘yicha ham natija 0. |
| Kalit nomi yoki qiymati | PASS | `git log --all -S SUPABASE_SERVICE_ROLE_KEY --name-only` B da 3 commit (`src/utils/cloudStorage.ts`), F da 6 commit (eski `backend/src/utils/cloudStorage.ts`); bu server env nomi. `git log --all -S sb_secret_` ikkala repoda ham 0. `SUPABASE_ANON_KEY` B da 4, F da 6 commitda uchradi. |
| Frontend, admin HTML/JS va Flutter Web artefaktlarida privileged kalit yoki to‘g‘ridan-to‘g‘ri Gemini | PASS | F `lib`, `web`, `admin/index.html`, `admin/dist/index.html`, `admin/build.mjs`, `build/web/main.dart.js`, eski `frontend/build/web/main.dart.js`, `.dart_tool` JS keshlar, B `public/admin/index.html` va `public/web/main.dart.js` tekshirildi. Klient kodida Gemini host/SDK yoki literal Supabase kaliti topilmadi. Frontendda anon/publishable kalit amalda ishlatilishi **UNVERIFIED**. B Edge’da `SUPABASE_ANON_KEY` faqat env’dan olinadi (`supabase/functions/mathcity-v1/index.ts:332`). |
| APK va AAB | PASS | To‘rtta APK yo‘li va to‘rtta AAB yo‘lining **4 582** ZIP fayl-a’zosi ochilib, jami **1 521 495 595** siqilmagan bayt tekshirildi. Bir xil mazmundagi nusxalar ham alohida sanaldi. Privileged Supabase kaliti/JWT, Google API key yoki Gemini host/SDK belgisi topilmadi. |
| Gemini, Click, Payme va Google Play server konfiguratsiyasi | PASS (joriy manba) / UNVERIFIED (prod qiymatlari) | B `src/modules/ai_teacher/ai.routes.ts:53`, `:93`, `src/modules/admin/ragKnowledgeStore.ts:672`, `src/modules/payments/click.routes.ts:102`, `:113`, `src/config/env.ts:41`, `src/billing/googlePlay.client.ts:48`. Joriy klientda ushbu providerlarning server kaliti topilmadi. Provider console’dagi haqiqiy qiymat, cheklovlar va rotatsiya holati uchun redacted konfiguratsiya yoki administrator tasdig‘i kerak. |
| .env ignore va commit tarixi | PASS (.env fayllari), FAIL (tarixdagi alohida literal qiymatlar) | F `.gitignore:44`, B `.gitignore:8`. `git check-ignore --no-index` bilan root/admin/backend/supabase .env va .env.local yo‘llari tekshirildi. `git log --all --name-only` faqat .env.example turidagi yo‘llarni qaytardi. F lokal ignore qilingan `backend/.env` mavjud. Git tarixidagi config, HTML va kod orqali pastdagi qiymatlar tarqalgan. |
| Admin kirish qiymatlari va lokal JWT siri | **FAIL · HIGH** | B tarixida `76213fc2c3:src/modules/admin/adminStore.ts:96` hardcoded parolni production shartisiz qabul qilgan; `d3af07cbad:src/modules/admin/adminStore.ts:126` parol o‘zgartirishda ham literalni qabul qilgan. F lokal ignore qilingan `backend/.env` dagi ADMIN_PASSWORD qiymati F eski `backend/dist/public/admin/index.html:100` dagi to‘liq literalga va tarixdagi HTML ga mos keldi. Shu env’dagi ADMIN_API_KEY ham tarixiy admin/config, JWT_SECRET esa eski config va .env.example bilan mos. Hozirgi B `src/modules/admin/adminStore.ts:73` va `:85` konfiguratsiya hamda bcrypt ishlatadi. Faol credential qayta ishlatilganligi **UNVERIFIED**. Tavsiya — faol deployment reviziyasi hamda rotatsiya vaqtlarini maxfiy qiymatlarni ko‘rsatmasdan solishtirish, mos faol credentialni almashtirish va eski admin artefaktini tarqatish yo‘lidan chiqarish. |

**COMPLETED — Gitleaks tasnifi.** B 78 va F 403 reachable commit bo‘yicha `gitleaks git --redact=100 --log-opts='--all --full-history' --ignore-gitleaks-allow --report-format=json --report-path=-` (8.30.1) har ikkala repoda exit 1 berdi. Faqat `generic-api-key` qoidasi ishladi. B dagi 11 signalning 6 tasi demo kontent/topicKey, 2 tasi tarixiy admin tekshiruvlari, 3 tasi testlarda parol. F dagi 36 signalning 15 tasi topicKey, 6 tasi monorepodagi tarixiy admin tekshiruvlari, 15 tasi test parollari. Bir xil tarix yoki credential bir necha marta sanalishi mumkin. Test parollarini mustaqil production credential deb baholash uchun dalil yo‘q. Demo mavzu identifikatorlari noto‘g‘ri ijobiy natijalar.

| Mobil fayl (F ildizidan) | Ochilgan fayl-a’zolar |
|---|---:|
| `build/app/outputs/apk/play/release/app-play-release.apk` | 522 |
| `build/app/outputs/flutter-apk/app-play-release.apk` | 522 |
| `build/app/outputs/bundle/playRelease/app-play-release.aab` | 544 |
| `build/app/intermediates/intermediary_bundle/playRelease/packagePlayReleaseBundle/intermediary-bundle.aab` | 541 |
| `frontend/build/app/intermediates/intermediary_bundle/playRelease/packagePlayReleaseBundle/intermediary-bundle.aab` | 540 |
| `frontend/build/app/intermediates/intermediary_bundle/release/packageReleaseBundle/intermediary-bundle.aab` | 517 |
| `frontend/build/app/outputs/apk/standalone/debug/app-standalone-debug.apk` | 698 |
| `frontend/build/app/outputs/flutter-apk/app-standalone-debug.apk` | 698 |
