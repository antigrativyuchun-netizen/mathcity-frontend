# MathCity AI

Flutter o‘quv ilovasining faol kodi `lib/` katalogida. Mavjud statik admin paneli `admin/` katalogida. Express, Prisma, PostgreSQL sxemasi va Supabase migratsiyalari [backend repozitoriysida](https://github.com/antigrativyuchun-netizen/mathcity-backend).

```sh
flutter pub get
flutter analyze
flutter test
```

Sinovli, to‘liq mos REST API uchun Flutter’da `--dart-define=API_BASE_URL=https://api.example.invalid`, admin build’da esa `MATHCITY_ADMIN_API_BASE_URL` ishlatiladi. Supabase `mathcity-v1` funksiyasi health, o‘quvchi profili, coin balansi va AI suhbat tarixini o‘qish yo‘llarini beradi.

**Migratsiya holati:** Supabase loyihasi va dastlabki snapshot faol, ammo barcha API’lar va foydalanuvchi autentifikatsiyasi ko‘chirilmagan. Production trafik Render’da qoladi; Supabase endpoint’lariga production almashtiruvi qilinmagan. Batafsil holat [yakuniy migratsiya hisobotida](docs/FINAL_MIGRATION_REPORT.md).

- [Migratsiya rejasi](docs/SUPABASE_MIGRATION_PLAN.md)
- [Supabase sozlamalari](docs/SUPABASE_SETUP.md)
- [API inventari va shartnomasi](docs/API_REFERENCE.md)
- [Sinovlar, bajarilgan ishlar va bloklovchilar](docs/FINAL_MIGRATION_REPORT.md)
