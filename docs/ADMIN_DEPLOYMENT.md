# Admin panel deployment

Amaldagi admin HTML, CSS, dizayn va navigatsiya saqlangan. `admin/build.mjs` build vaqtida API manzilini qo‘yib aktivlarni `admin/dist` ga chiqaradi. Script URL credential, query va fragmentni rad qiladi. `admin/vercel.json` Root Directory `admin`, Framework Other, `node build.mjs`, output `dist` va refresh fallback’ni belgilaydi. `MATHCITY_ADMIN_API_BASE_URL` to‘liq tekshirilgan HTTPS admin API bo‘lishi kerak. Service-role key yoki server secret frontend build’ga berilmaydi.

Mahalliy admin build bajarildi. Izolyatsiyalangan Chrome’da bosh sahifa va `/finance` yo‘lini bevosita ochish hamda refresh sinovi o‘tdi. GitHub Vercel statusida `mathcity-frontend-admin` preview deploy ko‘rindi, ammo check muvaffaqiyatsiz tugadi; project metadata so‘rovi HTTP 403 qaytardi. Production alias yo‘q. **Vercel production deploy: BLOCKED.**

Netlify’dagi `mathcityai` va `mathcitai` preview check’lari ham muvaffaqiyatsiz. GitHub faqat umumiy deploy xatosini qaytargan; provider log’lariga kira olmaganimiz uchun sabab aniqlanmadi. Netlify production deploy qilinmadi.

Cloudflare Pages Free hozir admin preview uchun mos deb topilmadi: Cloudflare credential/Wrangler loyiha sozlamasi yo‘q, Supabase admin API va access control parity hali yo‘q, manba panelda karta raqamining oxirgi to‘rt raqami uchun input bor. Cloudflare Free shartlaridagi karta ma’lumoti cheklovini aniqlashtirmasdan deploy qilish mumkin emas. [Pages limits](https://developers.cloudflare.com/pages/platform/limits/) · [Cloudflare terms](https://www.cloudflare.com/terms/)

Vercel Hobby shaxsiy va notijorat foydalanishga mo‘ljallangan; MathCity AI’da pullik obunalar va moliya boshqaruvi bor. Tijoriy foydalanish eligibility’si Vercel’dan tasdiqlanmagan. **Bepul Vercel production deploy: BLOCKED.** [Vercel Hobby](https://vercel.com/docs/plans/hobby) · [Fair Use](https://vercel.com/docs/limits/fair-use-guidelines) · [Vercel plans](https://vercel.com/docs/plans)

Production deploy’dan oldin provider eligibility va API access control’ni hal qiling, admin MFA/role’larni tekshiring, dashboard/finance/CRUD/media oqimlarini sinang, aniq CORS origin’larini kiriting va production hostiga mos CSP/security header’larni tekshiring. Service-role key browser’ga hech qachon chiqmasin.
