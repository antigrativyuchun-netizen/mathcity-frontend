# MathCity AI — Production’ga tayyorgarlik

> Joriy Android profiling, hosting va Closed Testing build dalili [FINAL_OPTIMIZATION_REPORT.md](FINAL_OPTIMIZATION_REPORT.md) da. Jadval ostidagi eski release to‘siqlari o‘z snapshot sanasiga tegishli.

2026-12-25 · **BLOCKER** · 1.0.19+20

Production release yoki merge qilinmaydi. Code va PR’lar:

- Frontend [PR #19](https://github.com/antigrativyuchun-netizen/mathcity-frontend/pull/19) — source testlari avval PASS. Joriy source o‘zgarishlari uchun yangi CI kutiladi; tashqi deploy checklari hanuz qizil, repo kodi va preview konfiguratsiyasi olib tashlandi.
- Backend [PR #13](https://github.com/antigrativyuchun-netizen/mathcity-backend/pull/13) — `8047736` yuborilgan, CI PASS. Production deploy job’lari skip.

## Gate

| Talab | Holat | Dalil |
|---|---|---|
| Flutter local | PASS | Analyze 0, test 603/603 |
| Backend local | PASS | Deno 46/46, 9 SQL regression, Jest 1323 pass, DB test 7/7 |
| Frontend GitHub Actions | PASS | [Run 51752111536](https://github.com/antigrativyuchun-netizen/mathcity-frontend/actions/runs/51752111536), secret, analyze, Flutter test va iOS compile PASS |
| Legacy external deploy checks | PENDING USER ACTION | GitHub statuslari saqlanmoqda; repo webhook yo‘q, branch protection yo‘q. Dashboard’dan MathCity’ga tegishli ikkita app unlink/delete qilinishi kerak |
| Backend GitHub | PASS | [PR #13 CI](https://github.com/antigrativyuchun-netizen/mathcity-backend/actions/runs/51745866533) |
| SQL backup va local restore | PASS | 28 checksum, oltita migration, 19 ta jamlanma taqqoslandi |
| Auth/Storage managed recovery | BLOCKER | Alohida hosted tiklash sinovi tugamagan |
| Staging | PASS | Ruxsat berilgan project’da migrations va Edge v13. Test hisoblari o‘chirildi |
| Real device E2E | NOT TESTED | Google/email, Play install, pullik hisoblar va voice/photo oqimi yo‘q |
| Play declarations | PENDING USER ACTION | Console version code, Data Safety va audience egasi tomonidan tekshiriladi |

## Zudlik bilan to‘xtatish sabablari

22 eski profilning yoshi tasdiqlanmagan va cloud cheklovi bor. 2 Pro va 2 Max ham shu guruhda. Production Hook OFF. Play Billing OFF. Eski klient guest trafik ko‘rsatgan. Full SDK attribution bajarilmagan. VPC va retention bo‘yicha huquqiy baho yo‘q.

## Staging sinovi

1.0.18+19 va 1.0.19+20 APK’lar alohida Android 35 emulatorida sintetik FREE hisob bilan tekshirildi. 15 dars va 20 savollik test ochildi. Bir javob 1/20 holatida yangilanishdan keyin saqlandi. Ikki boshlang‘ich savol mazmunan takror va nomuvofiq. Haqiqiy Play install, Google sign-in, email verify, password recovery, purchase, camera va microphone **NOT TESTED**.

## Keyingi qadamlar

1. Netlify dashboard’da har bir eski MathCity project’ning domain va OAuth/API ishlatilishini tekshir, repo link’ini uz, keyin faqat MathCity project’larini o‘chir. GitHub App access’ni boshqa project’lar uchun saqla.
2. Dedicated hosted recovery environment’da Auth, Google mapping, Storage va RLS sinovi bajariladi. Pullik infra yoqishdan oldin owner approval olinsin.
3. Final PR CI, haqiqiy qurilmadagi E2E va SDK paket kuzatuvi tugatiladi.
4. Egasi va huquqiy maslahatchi yosh dalili, support, pullik hisoblar va retention tartibini belgilaydi.
5. Play Console’dagi versiya, imzo va deklaratsiyalarni egasi tekshiradi.

Production merge, deployment va Play publish uchun final owner approval talab qilinadi.
