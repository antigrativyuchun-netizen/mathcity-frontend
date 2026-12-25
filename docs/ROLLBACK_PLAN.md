# MathCity AI — relizni to‘xtatish va tiklash

2026-12-25 · **BLOCKER**

## Hozirgi holat

Production SQL, Edge, Auth Hook, Vercel va Play relizi o‘zgartirilmagan. Rollback’ning hosted production mashqi o‘tkazilmagan. Production deploy qilinmaydi.

Staging’ga egasining tasdig‘i bilan migration’lar va `mathcity-v1` v13 yuborildi. Ikki sintetik test hisobi tozalandi. Bir modul metadata yozuvi Staging’da qoladi. 15 mavjud dars va 180 savolga tegilmadi. U module catalog ko‘rinishi uchun kiritilgan.

## Staging muammo yuz bersa

1. Xato va test hisoblarining holatini yozib oling. Private backup bilan faqat jamlanma qiymatlarni solishtiring.
2. RPC grantlari, migration jurnali va edge versiyasini read-only tekshiring. Test yozuvlari ustiga eski backup restore qilmang.
3. Yangi versiya xato bersa, amaldagi sxemaga mosligi isbotlanmasdan v12 Edge’ga qaytmang. Noaniq bo‘lsa ta’sirlangan oqimni yoping.
4. Production o‘zgarishi talab qilinsa alohida owner approval kerak. Hozirgi staging roziligi Production’ga tegishli emas.

## Old client

**FAIL** — 1.0.18+19 guest oynasida tarmoq hisoblagichi oshgan. Ilovani uninstall qilish yoki local data’ni o‘chirishni tavsiya qilmang. Eski hisob va progress saqlansin. Majburiy update siyosati hozir yoqilmagan.

## Rollback cheklovi

Production rollback va hosted Auth/Storage recovery **NOT TESTED**. Ularning muvaffaqiyatsizligini qoplaydigan xizmatlararo, ma’lumot saqlaydigan qaytish amaliyoti tasdiqlanmagan.
