# Xavfsizlik auditi

- **PASS** — Supabase SQL public jadvallarda RLS’ni yoqadi. Anonymous va authenticated rollardan direct table, sequence va routine ruxsatlari olib tashlangan. Bitta maxsus profil RPC cheklangan `search_path` va authenticated grant bilan ishlaydi.
- **PASS** — Hosted Security Advisor critical topilma chiqarmadi. Profil va AI tarixini o‘qish RPC’lari uchun authenticated SECURITY DEFINER warning qaytdi. Ikkala funksiya aniq egani tekshiradi va anonymous role’da execute huquqi yopiq.
- **PASS** — Mahalliy fixture sinovida boshqa o‘quvchining profili, bevosita coin o‘zgartirish, payment jadvallarini va identity map’ni o‘qish bloklandi. RPC private email, telefon, tug‘ilgan sana va password hash’ni chiqarmaydi.
- **PASS** — Edge origin allowlist, request ID, no-store va RPC timeout bilan ishlaydi. Anonim profil so‘rovi 401. Backend production dependency audit 0 advisory qaytardi.
- **FAIL** — Backend remote main tarixini to‘liq skanerlashda 11 ta generic-api-key nomzodi chiqdi. Ayrimlari test yoki demo backup’larida. Mavjud credential ekanini aniqlash va haqiqiy qiymatlar bo‘lsa rotatsiya qilish kerak. Migratsiya diff skanida nomzod topilmadi.
- **FAIL** — Legacy parol tekshiruvi bcrypt bo‘lmagan qiymatga literal taqqoslash fallback’ini saqlaydi. Source’da shunday yozuv borligi **NOT TESTED**. Variantlarni qiymatlarni chiqarmasdan sanang. Bcrypt’ni format/cost va qo‘llab-quvvatlanadigan Auth import orqali tekshiring. Qolgan hisoblar uchun verified recovery talab qiling.
- **PASS** — Backend migratsiya branchida OAuth test yo‘llari test muhitiga cheklangan. Google/Apple login provayder imzosini, Apple audience va jo‘natilgan nonce’ni tekshiradi. Production Render’da bu commit joylashtirilmagan.
- **BLOCKED** — Auth import, Google/Apple subject mapping, mavjud sessiyalarni bekor qilish yoki almashish, Android SHA va OAuth redirectlar. Tasdiqlanmagan email bo‘yicha avtomatik bog‘lashga yo‘l qo‘yilmaydi.
- **PASS** — Migratsiya branchidagi admin karta formasi va backend API to‘liq PAN o‘rniga faqat oxirgi to‘rtta raqam va tanlangan brendni qabul qiladi. UI shakli saqlangan. Eski formani almashtirish uchun backend va admin build’ni birga chiqarish kerak.
- **BLOCKED** — Admin MFA va role parity. Admin login legacy muhitida server-side konfiguratsiyaga bog‘liq. Admin hisobini o‘quvchi Auth roli bilan birlashtirmang.
- **NOT TESTED** — Hosted Auth isolation end-to-end, Realtime kanal siyosati, Storage signed URL, age/consent deletion, AI data retention va production webhook tekshiruvlari.

Privacy/terms/account deletion public sahifalarining amaldagi manzillari saqlanadi. AI tarixiga ega foydalanuvchi uchun o‘chirish, export va retention bo‘yicha mavjud talablarni qamrab oluvchi alohida, tasdiqlangan siyosat kerak. Migratsiya jarayonida mavjud AI tarixini avtomatik o‘chirish rejalashtirilmagan.

## AI tarixini saqlash

Migratsiya nusxasi mavjud suhbat va xabar vaqtlarini saqlaydi. Private bucket va tarixga faqat egasi yoki tekshirilgan server operatsiyasi kira oladi. Media retention va backup lifecycle’ni amaldagi maxfiylik siyosati, consent, hisob o‘chirish talablari va qonuniy moliya saqlov muddati bilan kelishtiring. Production AI yozuvlarini o‘chirish yoki muddati tugagan obyektlarni tozalash jarayoni saqlash jadvali tasdiqlangandan keyin yoqiladi.
