# MathCity AI — Supabase migratsiyasi holat hisoboti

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
| Supabase schema/data import | **PASS** | PostgreSQL 17.12; 42 legacy jadval/487 row; checksum’da 42 shared table bo‘yicha 0 farq. Boshlang‘ich importda 67 public jadval va 15,775,411 bayt; curriculum sync’dan keyingi DB 18,626,227 bayt. |
| Record count va asosiy balanslar | **PASS** | 17 legacy student, 17 wallet, 1,616 coin, 17 purchase event. Snapshot’da legacy `payments` jadvali bo‘sh. Static content alohida additive sync qilindi. |
| Static curriculum sync | **PASS** | 16/26/411/638/6,179 source ID’lari mavjud; 7,184 yangi row INSERT-only qo‘shildi va checksum bilan tekshirildi. Jami hosted jadval soni 17/26/411/650/6,299; source’da bo‘lmagan 1 course, 12 section, 120 question saqlandi. 15 old darsdagi 151 farqli maydon o‘zgartirilmadi. |
| Authentication identities | **BLOCKED** | 16 bcrypt user import/mapping 16/16 ID/email/hash bilan mos. Email tasdiqlanmagan; bitta Google-only user xavfsiz subject verification’siz bog‘lanmagan. |
| Auth login/refresh/logout | **PASS** | Vaqtinchalik sintetik user flow o‘tdi; signup yopiq; temp user o‘chirildi. Real account recovery va Google OAuth test qilinmadi. |
| Edge Function deploy | **PASS** | `mathcity-v1` ACTIVE. `/health` 200; module catalog RPC va function deploy qilindi; `/modules` 26, grade 1 4 modul, module lesson list 56, `/lessons` total 411. Invalid grade 400, missing module 404, javob kalitlari chiqmaydi. |
| Backend API parity | **BLOCKED** | Amaldagi Edge’da 11 route pattern; Express inventory’da 359 route/alias. Static dars va module catalog ishlaydi, lekin dars progress/quiz, coin reward write, subscription, admin, notification va billing parity yo‘q. |
| RLS / client isolation | **PASS** | 67/67 public table RLS; anon/authenticated direct grants yo‘q; local policy/RPC tests va hosted protected route auth checks o‘tdi. |
| Admin backend va authorization | **BLOCKED** | Barcha admin endpoint’lar, MFA, server-side role enforcement Supabase’da mavjud emas. |
| Admin production hosting | **BLOCKED** | Vercel preview check fail/metadata 403; Netlify preview check fail. Muvofiq bepul production host tasdiqlanmagan. |
| Flutter Supabase migration | **BLOCKED** | 499/499 mavjud Flutter testlari PASS va analyze toza (amaldagi Render kodi). Supabase Auth/API/repository parity va yangi release build yo‘q. |
| AI Ustoz Gemini | **BLOCKED** | History saqlangan, ammo Gemini Edge function, camera/voice upload, entitlement, quota va abuse controls to‘liq ko‘chmagan. |
| Google Play billing | **BLOCKED** | Billing kodi saqlanadi, ammo Supabase verifier/RTDN/renewal/refund parity va real sandbox E2E tugallanmagan. |
| Click/Payme | **BLOCKED** | Live flow yoqilmagan; server verification/webhook cutover yo‘q. |
| Free plan sig‘imi | **PASS** | Read-only SQL o‘lchovi 18,626,227 bayt (~18.6 MB, 500 MB limitining ~3.7%); Storage object 0. Bandwidth, function invocation, MAU va Realtime usage dashboard’dan o‘lchanmagan. |
| Supabase Free pause/recovery | **PASS** | Free project bir hafta past faollikdan keyin pauza bo‘lishi mumkin; manual dashboard resume runbook talab qilinadi. |
| CI / test natijalari | **PASS** | Backend code commit `c25fb04` va hosted sync report commit `2afb3b5` uchun push/PR GitHub Actions tekshiruvlari PASS. Frontend report commit `6d1c853` testlari tekshiruv paytida hali ishlayotgan edi. CI PASS hosted production cutover tayyorligini anglatmaydi. |
| Mobile release artifact | **NOT TESTED** | Mavjud APK: `build/app/outputs/flutter-apk/app-play-release.apk` (81 MB); AAB: `build/app/outputs/bundle/playRelease/app-play-release.aab` (78 MB); web: `build/web/`. Bular Supabase-ga ulangan release emas. Yangi Supabase APK/AAB chiqarilmadi. Android real device/emulator va iOS Xcode tekshirilmagan. |
| Prod final sync, switch va smoke | **BLOCKED** | Cutover approval olinmagan va parity gate’lar yopilmagan. |
| Render decommission | **BLOCKED** | Render service/database saqlangan; traffic dependency cutover vaqtida qayta tasdiqlanishi kerak. |
| Xarid/paid service | **PASS** | Supabase Free ishlatilgan. Vercel paid upgrade yoki boshqa purchase bajarilmagan. |

## Test va resurs tafsiloti

- Flutter: `flutter test` 499/499; `flutter analyze` muammosiz. Bular amaldagi Render integratsiyali frontend testlari, Supabase E2E emas.
- Backend: `npm run build` PASS. Oxirgi to‘liq `npm test`: 50 suite PASS, 1 suite skip; 1,291 test PASS, 6 skip. Olti billing DB testi `BILLING_TEST_DATABASE_URL` talab qiladi; CI workflow alohida Postgres service bilan billing testlarini bajaradi. Yangi curriculum importer uchun focused Jest 7/7 PASS.
- Auth identity SQL: PostgreSQL 18 synthetic test PASS; Python import script syntax/dry-run PASS; production import aggregate tekshiruvi 16/16 mos.
- Static curriculum: isolated PostgreSQL rehearsal 12 INSERT chunk uchun idempotent PASS; hosted Supabase’da 7,184 missing ID INSERT qilindi, source count/ID/content checksum verification **PASS**. 15 old darsdagi 151 field disagreement va source’da yo‘q 133 row saqlandi.
- Module catalog migration: `20261211000800_module_catalog_read.sql` remote dry-run’da bitta migration ko‘rsatdi; apply PASS, function deploy PASS. Hosted smoke: `/health` 200; modules 26; grade 1 modules 4; `module-g1-p1` lessons 56; lesson total 411; invalid grade 400; missing module 404; answer-key exposure yo‘q. Render DB yozilmagan, production traffic o‘zgartirilmagan.
- Deno Edge: format va type-check PASS; 10/10 test PASS. `npm run build` PASS.
- Frontend GitHub Actions run **PASS**: Flutter analyze/test, admin build va secret scan; [run 48811557824](https://github.com/antigrativyuchun-netizen/mathcity-frontend/actions/runs/48811557824). Provider preview deploy check’lari alohida **FAIL**.
- Backend GitHub Actions `c25fb04`: push [48829153917](https://github.com/antigrativyuchun-netizen/mathcity-backend/actions/runs/48829153917), PR [48829163688](https://github.com/antigrativyuchun-netizen/mathcity-backend/actions/runs/48829163688) — **PASS**. Hosted sync report commit `2afb3b5`: push [48832802121](https://github.com/antigrativyuchun-netizen/mathcity-backend/actions/runs/48832802121), PR [48832790942](https://github.com/antigrativyuchun-netizen/mathcity-backend/actions/runs/48832790942) — **PASS**. Frontend report commit `6d1c853`: push [48833204714](https://github.com/antigrativyuchun-netizen/mathcity-frontend/actions/runs/48833204714) va PR [48833218610](https://github.com/antigrativyuchun-netizen/mathcity-frontend/actions/runs/48833218610) — oxirgi tekshiruvda `flutter test` davom etayotgan edi.
- Database: 18,626,227 bayt / 500 MB Free limit (~3.7%). Storage object 0. Bandwidth, function invocation, MAU va Realtime metrikalari dashboard’dan olinmagan.
- Operating cost: Supabase Free hozir $0; migration uchun paid service olinmagan. AI/payment usage cost forecast qilinmagan.

## Branch va pull request

- Frontend branch: `feature/supabase-full-migration`; draft PR: https://github.com/antigrativyuchun-netizen/mathcity-frontend/pull/2
- Backend branch: `feature/supabase-full-migration`, latest hosted curriculum report commit `2afb3b5`; draft PR: https://github.com/antigrativyuchun-netizen/mathcity-backend/pull/2
- `main` ga merge va force push qilinmagan. CI Auth migration test bilan remote’da tasdiqlanmaguncha PR draft qoladi.

## Kerakli keyingi ishlar

1. 16 legacy account uchun tasdiqlangan email recovery/confirmation jarayoni va SMTP’ni sozlash; tasdiqlanmagan manzilni avtomatik tasdiqlamaslik, real login/recovery’ni tekshirish.
2. Google-only user’ning provider subject’ini xavfsiz tekshirib bog‘lash; OAuth redirect, Android SHA fingerprints va package/bundle identifikatorlarini tasdiqlash.
3. Qolgan 359 Express route’ni funksiya bo‘yicha ko‘chirish; progress/quiz/reward, admin, AI, subscription, notification va payment security testlarini yakunlash.
4. Admin frontend’ni Vercel’da mos va ruxsatli deployment qilish; server-side admin authorization, CSP/CORS, analytics parity’ni tekshirish.
5. Release Flutter client, old hardcoded Render URL compatibility, OAuth va Google Play RTDN/webhook flow’larini sinash.
6. Yangi app va admin release’ni productionga chiqarish uchun parity, rollback, maintenance window va final delta reconciliation gate’larini yopish; traffic switch alohida approval talab qiladi.
7. Render xizmatlari productionda qoladi. Cutover’dan keyin traffic va rollback shartlari mustaqil tasdiqlanmaguncha Render resurslarini o‘chirmaslik.

## Rollback va cutover

Cutover hali bajarilmagan: API traffic va DB write Render’da qoladi. Hozirgi amaliy rollback — Render konfiguratsiyasida davom etish. Render’dagi old writer credential rollback uchun faol. Supabase import snapshot’i production write source emas. Keyingi cutover’da write freeze/maintenance, yakuniy delta, count/checksum/financial reconciliation, sequence tekshiruvi, smoke test va rollback qaror nuqtasi talab etiladi. Delta tasdiqlanmaguncha Supabase’dan Render’ga re-write yoki ikki tomonlama write qilmang.

### Rasmiy hujjatlar

Supabase Free limits va inactivity pause: [pricing](https://supabase.com/pricing), [project pausing](https://supabase.com/docs/guides/platform/free-project-pausing). Edge Functions: [guide](https://supabase.com/docs/guides/functions), [limits](https://supabase.com/docs/guides/functions/limits). PostgreSQL migration: [guide](https://supabase.com/kb/guides/migrate-from-postgres). Vercel: [plans](https://vercel.com/docs/plans), [terms](https://vercel.com/legal/terms).
