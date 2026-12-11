# MathCity AI migratsiya hisoboti

Supabase’da alohida xavfsiz boshlang‘ich muhit ishlayapti. Ishlab chiqarish trafikini o‘tkazish mezonlari bajarilmagan. Release’lar 1.0.1+2 versiyasida joriy Flutter kodidan yig‘ildi va legacy API’ga ulangan.

| Talab | Holat | Dalil |
| --- | --- | --- |
| Supabase Free loyiha | PASS | `MathCity AI`, Frankfurt `eu-central-1`, loyiha `jorlwvnjbbzxtvhqcggo`, `ACTIVE_HEALTHY`. |
| SQL schema deployment | PASS | To‘rtta Supabase migration, 67 public jadval, 67 RLS. Postgres 17.12, TLS majburiy. |
| Supabase Edge deployment va smoke | PASS | `mathcity-v1` health 200, profil/coin/AI history anonim so‘rov 401, yaroqsiz Bearer 401. |
| To‘liq backend parity | BLOCKED | Health, student profile, coin balance va AI history reads bor. 359 ta legacy marshrut va transportlar bo‘yicha barcha funksiyalar talab qilinadi. |
| Original Render DB hajmi, record count va user count | BLOCKED | Source PostgreSQL ulanishi mavjud emas. |
| Supabase DB hajmi va hisoblari | PASS | 14 251 699 bayt. 0 legacy user, 0 Auth user, 0 payment tranzaksiyasi, 0 Storage object. |
| Production backup, restore va import | BLOCKED | Hozirgacha 0 ta production jadval/foydalanuvchi migratsiya qilingan. 67 ta sxema jadvali yaratilgan. |
| Mahalliy backup/restore | PASS | Test ma’lumotlarida va barcha Prisma jadvalli lokal rehearsal’da age zaxirasi tiklandi. Noto‘g‘ri balans count o‘zgarmaganda aniqlandi. |
| Auth migratsiya | BLOCKED | Birga-bir identity mapping va profil RLS tayyor. Signup yopiq. Legacy credential/subject provenance, OAuth, parol recovery, MFA va sessiya almashinuvi tasdiqlanmagan. |
| AI Ustoz | BLOCKED | History list/detail isolation SQL sinovdan o‘tdi. Gemini, kamera, voice, kvota va offline assistant porti yakunlanmagan. |
| Subscriptions va Google Play/Click/Payme | BLOCKED | Legacy billing regressiya va PostgreSQL sinovi o‘tdi. Hosted verifier, RTDN, reconciliation hamda provider sandbox bilan real integration sinovi talab qilinadi. |
| Admin panel | PASS | Mavjud HTML/UI’dan environment-specific statik build yaratildi. Production parity alohida BLOCKED. |
| Vercel production URL va dashboard parity | BLOCKED | Hobby tijoriy foydalanish cheklovi. Ruxsat etilgan tarif yoki yozma loyiha tasdig‘i kerak. |
| Flutter analyze va test | PASS | 499 ta test. Analyzer xatosi yo‘q. |
| Android qurilma E2E | NOT TESTED | ADB test qurilmasi yoki emulator topmadi. |
| Flutter Supabase ulanishi va deployed app E2E | BLOCKED | Legacy API va Auth mosligi tugallanmaguncha default endpoint o‘zgarmaydi. |
| Play APK, AAB va Web | PASS | `build/app/outputs/flutter-apk/app-play-release.apk`, `build/app/outputs/bundle/playRelease/app-play-release.aab`, `build/web/`. APK va AAB imzolari mahalliy vositalar bilan tekshirildi. |
| iOS release | BLOCKED | Active developer directory’da faqat Apple Command Line Tools mavjud. To‘liq Xcode va signing talab qilinadi. |
| Render public smoke | FAIL | Ikki `/health` so‘rovi 20 s timeout. `/health/ready` va Render admin 200 qaytardi. |
| Mahalliy Supabase native full stack | FAIL | Rasmiy CLI stack owner javobida timeout. SQL fixture test va hosted smoke alohida o‘tdi. |
| Jarayon xavfsizligi | PASS | Secret values stage qilinmadi. Hosted anonymous access va moliya grantlari tekshirildi. |
| To‘liq xavfsizlik release gate | BLOCKED | Legacy history secret candidates, source credential provenance, provider sandbox, consent va admin MFA bo‘yicha tekshiruvlar qolgan. |
| Production cutover, Play publish va Render decommission | BLOCKED | Mavjud trafik, release kanali va Render resurslari o‘zgarishsiz. Alohida tasdiqlar talab qilinadi. |

## Haqiqiy test natijalari

- Backend main baseline 44 to‘plam, 1 263 test. Audit PR bilan migratsiya bazasi 49 to‘plam, 1 284 test, 6 opt-in test skipped. Alohida test yugurishida PostgreSQL billing va Google Play testlari 7/7.
- OAuth hardening’dan keyingi to‘liq backend suite’da 1 285 test o‘tdi. TypeScript build muvaffaqiyatli. Deno typecheck va 5/5 test muvaffaqiyatli. PostgreSQL RLS’da student, anon, unlinked, disabled, wallet yozuvi, moliyaviy rekordlar va AI xabar egasi tekshirildi.
- Production npm audit 0 ta advisory qaytardi. Migratsiya staged diff’ida secret candidate yo‘q. Dastlabki Ubuntu CI’da 48 ta Flutter golden piksel testi farq qildi. macOS 26 runner’da ham 48 ta golden farqi qoldi, eng kattasi 53 piksel. Baseline bilan bir major OS’dagi macOS 27 runner’da qat’iy taqqoslash saqlandi. Netlify va Vercel avtomatik preview check’lari xato berdi. Backend remote main tarixida 11 ta generic candidate topildi. [Audit tafsilotlari](SECURITY_AUDIT.md)

## Havolalar, xarajat va davom ettirish

- Supabase API `https://jorlwvnjbbzxtvhqcggo.supabase.co`. [Dashboard](https://supabase.com/dashboard/project/jorlwvnjbbzxtvhqcggo) · [Edge health](https://jorlwvnjbbzxtvhqcggo.supabase.co/functions/v1/mathcity-v1/health)
- Branch har ikkala ruxsatli repoda `feature/supabase-full-migration`. [Backend draft PR #2](https://github.com/antigrativyuchun-netizen/mathcity-backend/pull/2) · [Frontend draft PR #2](https://github.com/antigrativyuchun-netizen/mathcity-frontend/pull/2)
- Hozirgi Supabase bazasi 500 MB limitning taxminan 2,85%ini ishlatadi. Storage obyektlari va Auth foydalanuvchilari 0. Dashboard egress, invocations va Realtime sarfi bu hisobotda **NOT TESTED**. Supabase Free $0/oy. Gemini, SMS, payment provider va kelajak hosting sarfi integratsiya va tarif tanlanganidan keyin aniqlanadi.
- Render Dashboard’da `mathcity-ai-db` read-only PostgreSQL service’ni sozlang. Production sirlarini chatga joylamang. Shu service bilan inventar, hajm, encrypted backup va restore mashqi bajariladi. [DB hisoboti](DATABASE_MIGRATION_REPORT.md) · [Tiklash](DISASTER_RECOVERY.md)
- Vercel Hobby bo‘yicha yozma tasdiq yoki boshqacha ruxsatli reja kerak. Mahalliy Vercel seansi project metadata so‘roviga HTTP 403 qaytardi. Rollback uchun birinchi navbatda destination yozuvlarini muzlatish, post-cutover delta zaxirasini olish va manba bilan reconciliation qilish kerak. [Admin deploy](ADMIN_DEPLOYMENT.md) · [Cutover/rollback](PRODUCTION_CUTOVER.md)
