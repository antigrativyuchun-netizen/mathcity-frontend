# MathCity AI Supabase migratsiya rejasi

## Tekshirilgan arxitektura

- Faol Flutter ilovasi repo ildizida. `frontend/` ichida avvalgi yoki yaratilgan materiallar bor. Android application ID `com.mathcityai.mathcity_ai`, iOS bundle ID `com.mathcityai.mathcityAi`. Android Play va standalone flavor’lari mavjud. Web, macOS, Linux va Windows runner’lari bor.
- Flutter’dagi asosiy HTTP manzil `lib/core/config/app_config.dart` orqali `API_BASE_URL` bilan boshqariladi. Standart Render manzili tarqatilgan ilovalar bilan moslik uchun amalda. Tarmoq qatlamidagi health probe Render cold start’ni hisobga oladi.
- Admin statik `admin/index.html` va `admin/assets/`dan iborat. U REST, media, obuna/moliya, o‘quvchi, kontent, hisobot, sozlama va WebSocket orqali support bo‘limlarini ishlatadi. Backend reposidagi `public/admin` build’ining aynan qaysi reviziyasi Render’da ishlayotganini dashboard orqali tekshirish kerak.
- Backend Express/TypeScript, Prisma, PostgreSQL, JWT, Google/Apple integratsiyasi, bcrypt va faylga yoziladigan ayrim holatlardan foydalanadi. Render blueprint’da Frankfurt’dagi `mathcity-ai-api`, `mathcity-ai-db` va `mathcity-ai-admin` bor. Ochiq URL’lar `mathcity-ai-api.onrender.com` va `mathcity-ai-admin.onrender.com`. Blueprint deployment holatining to‘liq isboti sifatida ishlatilmaydi.
- Frontend’ning mahalliy billing v2 bazasi remote `main` va ochiq billing PR tarixini o‘z ichiga oladi. Backend migratsiya branchi remote `main`ga `fix/audit-remediation` tarkibini qo‘shdi. Shu PR’da Google Play verifikatsiyasi va tokenga ishlov berish, Click/Payme, Prisma drift, xavfsiz sessiya va bolalar roziligi o‘zgarishlari bor.
- [API inventarida](API_REFERENCE.md) 359 ta Express marshruti va alias bor. WebSocket, SSE, scheduler, Storage va statik frontend alohida ish oqimlari.

| Amaldagi funksiya va bog‘liqlik | Supabase bosqichi |
| --- | --- |
| Login, onboarding, username, parol tiklash, Google/Apple, hisob o‘chirish, consent | Eski UUID yoki text ID saqlanadi. Supabase Auth sub uchun yopiq birga-bir identity xaritasi mavjud. Provider subject, tasdiqlangan kanal, sessiya almashinuvi va deletion parity hali kerak. Telefon profili va SMS mavjudligi OTP login ishlashini tasdiqlamaydi. |
| Darslar, modullar, mavzular, pro dars, savollar, test, practice va exercises | Savol javoblari mijozdan yopiq qoladi. Serverdagi grade/score va reward mantiqi, XP, mission va tarix bir tranzaksiya bilan ko‘chirilishi kerak. |
| Natijalar, analytics, stats, leaderboard, streak, activity, XP, daily tasks, achievement | Privacy filter, actor authorization, bir martalik reward va vaqt zonasi parity testlari kerak. |
| Mening shahrim, uylar, drift, avtomobillar, game sessions | Buyum sotib olish, wallet debit va purchase ledger bir RPC tranzaksiyasida amalga oshirilishi kerak. |
| AI Ustoz, Gemini, RAG, lokal math engine, matn/rasm/ovoz, kvota va tarix | Backend secret, safety nazorati, atomic usage reservation, model timeout, mavjud tarixni saqlash. SQL/RPC va Edge ishlatiladi. Og‘ir math/RAG uchun Edge CPU o‘lchovi kerak. |
| Tariff, 7 kunlik eligibility, Google Play, Click, Payme | Audit PR’dagi kod va narx saqlanadi. Webhook replay/idempotency, status sync, refund, expiry va test account bilan tasdiqlash kerak. |
| Admin tahlili, savollar, Kids, O‘smirlar, darslar, foydalanuvchilar, moliya, karta konfiguratsiyasi, ads, bonus, sozlamalar va support | Vercel static build tayyor. Serverda alohida admin identity, MFA va permission tekshiriladi. RLS orqali moliya, consent va PII yopiq. |
| Media Blob, local disk, object store, Telegram voice, avatar, support | Manba DB, disk va object keys independently inventarizatsiya. Hashlar va MIME sarlavhalari, short-lived signed URLs. |
| SMS reminder, support SMS, interval ishlari va deploy-time Prisma | Cron + idempotent ishlar. Auditdan so‘ng bir vaqtning o‘zida ikki scheduler yozmasligini ta’minlash. |
| WebSocket `/ws` va lessons SSE | Private Realtime kanallari, kanalga a’zolik va JWT. Eski klientlarga mos yoki talab etiladigan yangilanish sinovdan o‘tishi kerak. |
| Web, privacy, terms va account deletion sahifalari | Joriy ommaviy URL’lar cutover paytida saqlanadi yoki sinovdan o‘tgan redirect bilan o‘zgartiriladi. |

## Bosqichlar

1. Backend PR’ini saqlash, dastlabki testlar va manba tizimlari inventari.
2. Free loyiha, deny-by-default SQL, versiyalangan Edge API va lokal rehearsal.
3. Render read-only inventar va shifrlangan backup. Supabase limitlarga sig‘ishini tasdiqlash va tekshirilgan snapshot.
4. Auth, API, Storage, scheduler, Realtime, billing va UI oqimlarining to‘liq funksional parity’si.
5. Verified build va platforma shartlariga muvofiq admin preview. End-to-end va legacy app mosligi.
6. Tasdiqdan so‘ng yozuvlarni to‘xtatib, yakuniy snapshot va reconciliatsiya. Alohida tasdiqdan so‘ng platformani o‘chirish. Mezonga qarang. [Cutover](PRODUCTION_CUTOVER.md).
