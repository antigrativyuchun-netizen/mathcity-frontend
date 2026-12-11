# Xavfsizlik auditi

## Tekshirilgan nazoratlar

- **PASS** — Hosted Supabase’dagi 67/67 public jadvalda RLS yoqilgan. `anon` va `authenticated` rollarida jadvalga bevosita grant 0, public RLS policy 0. Bu deny-by-default sozlamasi.
- **PASS** — Public sxemadagi uchta `SECURITY DEFINER` funksiya cheklangan `search_path` bilan ishlaydi. Student profile va AI history RPC’lari `auth.uid()` bilan egani tekshiradi; Auth identity link RPC’ni faqat `service_role` chaqira oladi. `anon` va `authenticated` execute huquqiga ega emas.
- **PASS** — Mahalliy SQL fixture sinovlari boshqa o‘quvchi profilini ko‘rish, wallet o‘zgartirish, payment jadvali va identity mapping o‘qish hamda noto‘g‘ri Auth mapping’ni blokladi. Yangi mapping testi UUID va legacy text ID, email/hash mosligi, takroriy chaqiruv va ruxsatlarni qamrab oldi.
- **PASS** — Hosted Auth sintetik sinovida ochiq signup 422 qaytardi. Vaqtinchalik test akkaunti bilan password login, `getUser`, refresh va logout ishladi; mapping’i yo‘q test akkauntining profil so‘rovi 404 qaytardi. Test akkaunti o‘chirildi. Haqiqiy foydalanuvchi paroli ishlatilmadi.
- **PASS** — Hosted Edge health 200; token talab qiladigan profil, coin va AI history so‘rovlari anonim so‘rovda 401 qaytardi. CORS allowlist, `X-Request-Id`, `Cache-Control: no-store` va PostgREST timeout mavjud.
- **PASS** — Render `mathcity-render-ro` `verify-full` TLS bilan ulanadi; `transaction_read_only=on`, database `CREATE=false`, jadval write grant 0, 42 public jadval o‘qiladi. `PGSERVICEFILE` va `PGPASSFILE` 0600, parent directory 0700.
- **PASS** — Render Dashboard’da yangi default writer credential yaratilib, Blueprint sync/deploy Live bo‘ldi. Yangi credential TLS va 42 public jadvaldagi SELECT/INSERT/UPDATE/DELETE huquqlari bilan tekshirildi; test ma’lumot yozmadi. Eski credential rollback uchun faol qoldi.
- **PASS** — Migratsiya branchidagi admin card API faqat oxirgi 4 raqam va brand maydonini qabul qiladi; to‘liq PAN/CVV/CVC qabul qilmaydi. Click/Payme live digital purchase yo‘llari yoqilmagan.
- **PASS** — 16 bcrypt credential hash ko‘rinishida Supabase Auth’ga import qilindi. Legacy ID, email va hash mosligi 16/16. Email’lar tasdiqlanmagan, xat yuborilmadi.

## Ochiq xavflar va cheklovlar

- **BLOCKED** — Bitta Google-only akkaunt uchun OAuth provider, redirect/SHA sozlamalari, Google subject tasdig‘i va session ko‘chirish tugallanmagan. Email asosida avtomatik bog‘lanmadi.
- **BLOCKED** — Import qilingan 16 parolli akkaunt email’i tasdiqlanmagan. Kirishdan oldin tasdiqlangan email recovery/confirmation jarayoni va SMTP kerak. Production cutover qilinmagan.
- **BLOCKED** — Admin MFA, mustaqil admin role store va barcha admin CRUD/report marshrutlari Supabase’ga ko‘chirilmagan. Oddiy student Auth admin huquqi bermasligi kerak.
- **BLOCKED** — Gemini AI chat, kamera, voice, Pro/Max kvota va server-side cost/rate control Supabase’da to‘liq mavjud emas. Tashqi Gemini provider yoqilmagan.
- **BLOCKED** — Google Play purchase verifier, RTDN, renewal/cancel/refund va Click/Payme server-side tekshiruvlari Supabase’da to‘liq deploy qilinmagan. Live payment yoqilmagan.
- **FAIL** — Backend repository remote main tarixida generic API-key ko‘rinishidagi 11 satr topilgan. Qiymatlar chiqarilmadi yoki migratsiya branch’iga ko‘chirilmagan. Egasi, amal qilishi va rotatsiyasi tekshirilmaguncha secret hygiene PASS emas.
- **BLOCKED** — Edge API rate limiting barcha yo‘llarda yo‘q. Yozish va AI operatsiyalari uchun himoya hali to‘liq emas.
- **NOT TESTED** — Storage signed URL foydalanuvchi oqimi, Realtime kanal izolyatsiyasi, account deletion/parental consent avtomatik oqimi, push notification, production webhook va haqiqiy qurilmadagi kamera/mikrofon.
- **NOT TESTED** — Production’dagi eski session’larni Supabase session’iga ko‘chirish. Faol traffic o‘zgartirilmagan.

## AI tarixi va fayllar

Migratsiya davomida mavjud AI tarixi, consent va moliyaviy yozuvlar avtomatik o‘chirilmagan. Snapshot AI conversation/message matni va timestamp’larini saqlaydi. `mathcity-ai-images` private bucket; hosted object soni 0. Avtomatik tarix/object purge yoqilmagan. Retention muddatlari bolalar maxfiyligi siyosati va hisobni o‘chirish talablari bilan tasdiqlanishi kerak.
