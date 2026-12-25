# Admin panel deployment

Amaldagi admin HTML, CSS, dizayn va navigatsiya saqlangan. `admin/build.mjs` build vaqtida API manzilini qo‘yib aktivlarni `admin/dist` ga chiqaradi. Script URL credential, query va fragmentni rad qiladi. `admin/vercel.json` Root Directory `admin`, Framework Other, `node build.mjs`, output `dist` va refresh fallback’ni belgilaydi. `MATHCITY_ADMIN_API_BASE_URL` to‘liq tekshirilgan HTTPS admin API bo‘lishi kerak. Service-role key yoki server secret frontend build’ga berilmaydi.

Local Admin typecheck, release tests va build PASS. Vercel’dagi `/`, `/privacy-policy`, `/delete-account` va `/backend-config.js` GET so‘rovlari HTTP 200 qaytardi; public config Production Supabase project’iga qaraydi. Bu login, CRUD yoki o‘chirish oqimining ishlashini isbotlamaydi. Preview env alohida tekshirilmagan.

2026-12-25 holatida frontend repodan Netlify manifesti, build skripti va preview-only kalit shabloni olib tashlandi. GitHub’da oldingi Netlify checklari tashqi integration sabab ko‘rinishda davom etmoqda. Repo webhook ro‘yxati bo‘sh, `main` branch’da branch protection va required-check ruleset yo‘q. Netlify dashboard/installed GitHub App ruxsati bu sessiyadan boshqarilmadi; ikki eski loyihani uzish va o‘chirish egasining dashboard amali bo‘lib qoldi.

Backend Express’ning eski `/admin` static route’i branch’da olib tashlandi, Render Admin host CORS ruxsati bekor qilindi. `mathcity-ai-admin.onrender.com` hozir 503 qaytardi. Backend o‘zgarishi Production’ga deploy qilinmadi; Production server va Render environment’ga tegishli yakuniy holat owner tomonidan tasdiqlanishi kerak.

**PENDING USER ACTION** — Vercel plan eligibility va Hobby usage limitlarini account egasi tekshiradi. Bu hisobot yangi Vercel deploy yubormadi. [Vercel Hobby](https://vercel.com/docs/plans/hobby) · [Fair Use](https://vercel.com/docs/limits/fair-use-guidelines)

Vercel Preview’da Staging env ishlatilishini tasdiqlang. Vercel production uchun narx/eligibility va access control’ni, admin MFA/role’larni, dashboard/finance/CRUD/media oqimlarini owner tekshirsin. Service-role key browser’ga hech qachon chiqmasin. Joriy release holati [yakuniy hisobotda](FINAL_OPTIMIZATION_REPORT.md).
