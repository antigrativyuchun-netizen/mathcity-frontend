# MathCity AI — Supabase migratsiyasi holat hisoboti

> Tarixiy migratsiya snapshoti. Keyingi Vercel va release dalillari [FINAL_OPTIMIZATION_REPORT.md](FINAL_OPTIMIZATION_REPORT.md) da.

**Hisobot sanasi:** 2026-12-11 (Asia/Samarkand)
**Holat:** migratsiya qisman bajarilgan; production cutover qilinmagan.

## Muhim natija

Render production backend va database faol qolmoqda. Supabase’ga production snapshot ko‘chirilib, legacy Auth’dagi 16 bcrypt akkaunt Auth’ga import qilindi. Bu production cutover yoki to‘liq backend parity degani emas. Flutter, admin, 359 legacy API route, AI generation va billing flow’lari Supabase’da to‘liq tayyor emas. Render ma’lumotlari va xizmatlari o‘chirilmagan; production traffic o‘zgartirilmagan.

## Talablar holati

| Talab | Holat | Dalil / cheklov |
| --- | --- | --- |
| Supabase Free project | **PASS** | `MathCity AI`, Frankfurt `eu-central-1`, project ref `jorlwvnjbbzxtvhqcggo`, `ACTIVE_HEALTHY`; Free org. |
| Supabase project URL | **PASS** | `https://jorlwvnjbbzxtvhqcggo.supabase.co` |
| Render source va writer rotation | **PASS** | Yangi default writer credential qo‘llanib deploy Live; old credential rollback uchun faol. |
| Render read-only ulanish | **PASS** | `mathcity-render-ro`, verify-full TLS, `transaction_read_only=on`, 42 jadval SELECT, 0 write grant; credential fayllari 0600, katalog 0700. |
| Shifrlangan production DB backup/restore | **PASS** | Age arxiv 512,739 bayt; Keychain kaliti; PostgreSQL 18 restore va PG18→17 rehearsal tekshirilgan. Backup repo tashqarisida. |
| Source snapshot | **PASS** | PostgreSQL 18.7, 42 jadval, 39 FK, 9 Prisma migration yozuvi; snapshot hajmi 11,605,695 bayt. |
| Supabase schema/data import | **PASS** | PostgreSQL 17.12; 42 legacy jadval/487 row; checksum’da 42 shared table bo‘yicha 0 farq. Destination’da 67 public jadval, 15,775,411 bayt. |
| Record count va asosiy balanslar | **PASS** | 17 legacy student, 17 wallet, 1,616 coin, 17 purchase event. Snapshot’da legacy `payments` jadvali bo‘sh. |
| Authentication identities | **BLOCKED** | 16 bcrypt user import/mapping 16/16 ID/email/hash bilan mos. Email tasdiqlanmagan; bitta Google-only user xavfsiz subject verification’siz bog‘lanmagan. |
| Auth login/refresh/logout | **PASS** | Vaqtinchalik sintetik user flow o‘tdi; signup yopiq; temp user o‘chirildi. Real account recovery va Google OAuth test qilinmadi. |
| Edge Function deploy | **PASS** | `mathcity-v1` ACTIVE; `/health` 200; protected routes anon uchun 401. `GET /lessons` katalog endpoint’i ham deploy qilindi. |
| Backend API parity | **BLOCKED** | Amaldagi Edge’da 6 route pattern; Express inventory’da 359 route/alias. `GET /lessons` 15 hosted qator qaytardi, kanonik kodda 411 dars bor; static import hali login talab qilgani uchun bajarilmadi. Dars progress/quiz, coin reward write, subscription, admin, notification va billing parity yo‘q. |
| RLS / client isolation | **PASS** | 67/67 public table RLS; anon/authenticated direct grants yo‘q; local policy/RPC tests va hosted protected route auth checks o‘tdi. |
| Admin backend va authorization | **BLOCKED** | Barcha admin endpoint’lar, MFA, server-side role enforcement Supabase’da mavjud emas. |
| Admin production hosting | **BLOCKED** | Vercel preview check fail/metadata 403; Netlify preview check fail. Muvofiq bepul production host tasdiqlanmagan. |
| Flutter Supabase migration | **BLOCKED** | 499/499 mavjud Flutter testlari PASS va analyze toza (amaldagi Render kodi). Supabase Auth/API/repository parity va yangi release build yo‘q. |
| AI Ustoz Gemini | **BLOCKED** | History saqlangan, ammo Gemini Edge function, camera/voice upload, entitlement, quota va abuse controls to‘liq ko‘chmagan. |
| Google Play billing | **BLOCKED** | Billing kodi saqlanadi, ammo Supabase verifier/RTDN/renewal/refund parity va real sandbox E2E tugallanmagan. |
| Click/Payme | **BLOCKED** | Live flow yoqilmagan; server verification/webhook cutover yo‘q. |
| Free plan sig‘imi | **PASS** | Database taxminan 15.8 MB / 500 MB (~3.2%); Storage object 0. Boshqa joriy usage metrikalari dashboard’dan olinmagan. |
| Supabase Free pause/recovery | **PASS** | Free project bir hafta past faollikdan keyin pauza bo‘lishi mumkin; manual dashboard resume runbook talab qilinadi. |
| CI / test natijalari | **BLOCKED** | Oxirgi lokal backend run: build PASS; 50/51 suite (1 skip), 1,291 PASS, 6 skip. Oltita billing DB testi `BILLING_TEST_DATABASE_URL` yo‘qligi sabab skip; CI workflow ularni alohida Postgres service bilan ishga tushiradi. Flutter 499/499 pass (joriy branch’ning avvalgi CI’si). |
| Mobile release artifact | **NOT TESTED** | Mavjud APK: `build/app/outputs/flutter-apk/app-play-release.apk` (81 MB); AAB: `build/app/outputs/bundle/playRelease/app-play-release.aab` (78 MB); web: `build/web/`. Bular Supabase-ga ulangan release emas. Yangi Supabase APK/AAB chiqarilmadi. Android real device/emulator va iOS Xcode tekshirilmagan. |
| Prod final sync, switch va smoke | **BLOCKED** | Cutover approval olinmagan va parity gate’lar yopilmagan. |
| Render decommission | **BLOCKED** | Render service/database saqlangan; traffic dependency cutover vaqtida qayta tasdiqlanishi kerak. |
| Xarid/paid service | **PASS** | Supabase Free ishlatilgan. Vercel paid upgrade yoki boshqa purchase bajarilmagan. |

## Test va resurs tafsiloti

- Flutter: `flutter test` 499/499; `flutter analyze` muammosiz. Bular amaldagi Render integratsiyali frontend testlari, Supabase E2E emas.
- Backend: `npm run build` PASS. Oxirgi to‘liq `npm test`: 50 suite PASS, 1 suite skip; 1,291 test PASS, 6 skip. Olti billing DB testi `BILLING_TEST_DATABASE_URL` talab qiladi; CI workflow alohida Postgres service bilan billing testlarini bajaradi. Yangi curriculum importer uchun focused Jest 7/7 PASS.
- Auth identity SQL: PostgreSQL 18 synthetic test PASS; Python import script syntax/dry-run PASS; production import aggregate tekshiruvi 16/16 mos.
- Static curriculum importer: izolyatsiyalangan PostgreSQL 18’da 12 ta INSERT chunk ikki marta qo‘llandi; 16 kurs, 26 modul, 411 dars, 638 bo‘lim, 6,179 savol checksum bilan mos va ikkinchi apply idempotent. Bu hosted Supabase import emas.
- Hosted curriculum dry-run: **BLOCKED**; joriy sessiyada Supabase CLI token yo‘q. `supabase login` tugagach `npm run supabase:sync-curriculum`, natijani tekshirib, keyin `--apply` bajarish kerak. Render yozuvlari va production trafik o‘zgartirilmagan.
- Deno Edge testlari: 6/6 pass.
- Frontend GitHub Actions run **PASS**: Flutter analyze/test, admin build va secret scan; [run 48811557824](https://github.com/antigrativyuchun-netizen/mathcity-frontend/actions/runs/48811557824). Provider preview deploy check’lari alohida **FAIL**.
- Backend GitHub Actions avvalgi **PASS**: legacy build/Jest, billing testlari, npm audit, Deno format/check/tests, Supabase schema start, student isolation va Auth identity SQL tests, secret scan; [run 48814880575](https://github.com/antigrativyuchun-netizen/mathcity-backend/actions/runs/48814880575). Curriculum importer commit’i uchun yangi run: [48825072686](https://github.com/antigrativyuchun-netizen/mathcity-backend/actions/runs/48825072686) va PR validation [48825080518](https://github.com/antigrativyuchun-netizen/mathcity-backend/actions/runs/48825080518) — tekshiruv paytida biri in progress, biri queued; PASS deb hisoblanmagan.
- Database: taxminan 15.8 MB / Free 500 MB. Storage object 0. Hozirgi bandwidth, function invocation, MAU va Realtime usage dashboard o‘lchovi olinmagan.
- Operating cost: Supabase Free hozir $0; migration uchun paid service olinmagan. AI/payment usage cost forecast qilinmagan.

## Branch va pull request

- Frontend branch: `feature/supabase-full-migration`; draft PR: https://github.com/antigrativyuchun-netizen/mathcity-frontend/pull/2
- Backend branch: `feature/supabase-full-migration`, latest curriculum sync commit `97dd1d7`; draft PR: https://github.com/antigrativyuchun-netizen/mathcity-backend/pull/2
- `main` ga merge va force push qilinmagan. CI Auth migration test bilan remote’da tasdiqlanmaguncha PR draft qoladi.

## Kerakli keyingi ishlar

1. Supabase CLI’da owner login’ini yakunlab, statik curriculum dry-run natijasini tekshirish; `preservedExistingDifferences` soni ko‘rib chiqilgandan keyin 16 kurs/26 modul/411 dars/638 bo‘lim/6,179 savolni additive sync qilish.
2. 16 user uchun email tasdiqlanganini ishonchli belgilaydigan recovery/confirmation oqimi va SMTP’ni tanlash; tasdiqlanmagan manzilga avtomatik link yubormaslik.
3. Google-only user bilan provider subject’ini xavfsiz tasdiqlab link qilish; email bo‘yicha avtomatik bog‘lamaslik. OAuth redirect/package/SHA sozlamalarini tekshirish.
4. 359 route’ni funksiya bo‘yicha ko‘chirish; API contract, RLS/RPC, validation, rate limit, admin role, billing/AI security va bolalar maxfiyligi testlarini yakunlash.
5. Mos admin host va API access control parity’ni aniqlash; Vercel Hobby production eligibility tasdiqlanmagan.
6. Eski versiyadagi hardcoded Render URL, OAuth, Google Play RTDN va boshqa webhook compatibility’ni sinash.
7. Critical gates hamda rollback dalillarini jamlab, cutover rejasini alohida tasdiqqa tayyorlash. Hozir production traffic’ni almashtirmang.

## Rollback va cutover

Cutover hali bajarilmagan: API traffic va DB write Render’da qoladi. Hozirgi amaliy rollback — Render konfiguratsiyasida davom etish. Render’dagi old writer credential rollback uchun faol. Supabase import snapshot’i production write source emas. Keyingi cutover’da write freeze/maintenance, yakuniy delta, count/checksum/financial reconciliation, sequence tekshiruvi, smoke test va rollback qaror nuqtasi talab etiladi. Delta tasdiqlanmaguncha Supabase’dan Render’ga re-write yoki ikki tomonlama write qilmang.

### Rasmiy hujjatlar

Supabase Free limits va inactivity pause: [pricing](https://supabase.com/pricing), [project pausing](https://supabase.com/docs/guides/platform/free-project-pausing). Edge Functions: [guide](https://supabase.com/docs/guides/functions), [limits](https://supabase.com/docs/guides/functions/limits). PostgreSQL migration: [guide](https://supabase.com/kb/guides/migrate-from-postgres). Vercel: [plans](https://vercel.com/docs/plans), [terms](https://vercel.com/legal/terms).
