# MathCity AI — zaxira va tiklash holati

2026-12-25 · **BLOCKER**

## Tekshirilgan

- **PASS** — Production bazasining private lokal nusxasi PostgreSQL’ga tiklandi. 28/28 fayl checksum’lari mos. Besh sxema va oltita migration ishlatildi. 19 asosiy jamlanma qiymat migration’dan oldin va keyin mos.
- **PASS** — Production Storage’ga tegishli 15 binary obyekt qayta yuklandi. Hajm va SHA-256 avvalgi nusxaga mos, jami 1 588 248 bayt.
- **PASS** — Uchta Production Edge source alohida private nusxaga olindi.
- **PASS** — Staging uchun alohida SQL nusxa va joriy Edge versiyasi saqlandi. Staging reset qilinmadi.

Backup joylashuvi, obyekt yo‘llari, SQL fayllari va shaxsiy jadval tarkibi ommaviy hujjatga kiritilmagan.

## Ochiq tiklash to‘sig‘i

**BLOCKER** — Himoyalangan managed recovery project’da Auth login/refresh, Google identity bog‘lanishi, Storage binary qayta upload, RLS va grantlar to‘liq tiklanishi amalda sinalmagan. Managed backup ro‘yxatida hech narsa ko‘rinmagani boshqa nusxa yo‘qligini isbotlamaydi. Xarajatli xizmat ochilmadi.

## Egasi tasdiqlaydigan navbat

Supabase Dashboard’da alohida recovery project va xizmatlarni yoqish xarajat talab qilishi mumkin. Har qanday pullik xizmatdan oldin egasining aniq tasdig‘i kerak. Keyin private backup’dan alohida project’ga tiklang. Production ustiga yozmang. Storage obyektini hash bilan solishtirib, Auth login va ruxsat sinovlarini yakunlang. Amaldagi dalillar [release report](RELEASE_REPORT.md) da.
