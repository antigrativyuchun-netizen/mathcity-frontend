# Supabase sozlamalari

- Loyiha `MathCity AI`, public project ref `jorlwvnjbbzxtvhqcggo`. Frankfurt `eu-central-1` eski Render blueprint bilan bir hududda. O‘zbekiston klientlaridan regional latency o‘lchovi cutover checklistida.
- Tashkilot Free ekani Management API orqali tekshirildi. Supabase CLI 3.6.0 bilan loyiha ochildi. DB paroli mahalliy macOS Keychain’da `MathCity AI Supabase database` nomi bilan saqlandi.
- Backend branchida `supabase/migrations`, `functions` va SQL testlar bor. Cleanup yoki reset faqat shunga mo‘ljallangan lokal baza doirasida. Production targetni aniq project ref bilan tanlash kerak.
- Hosted Postgres uchun maintenance/restore va migration’da direct yoki session pooler ishlatiladi. Stateless xizmatlarga kerak bo‘lsa transaction pooler ishlatiladi. Parollar va connection strings server secret manager’da saqlanadi.
- Auth config Google/Apple provider secretlari, verified SHA va redirectlar tasdiqlangandan keyin qo‘llanadi. Hosted konfiguratsiya qayta tekshirildi: yangi signup yopiq va DB TLS majburiy. Admin TOTP/MFA va mustaqil role mapping sinovi release darvozasi.
- `MATHCITY_ALLOWED_ORIGINS` serverdagi vergul bilan ajratilgan origin ro‘yxati. Flutter va admin frontend public URL/kalit bilan ishlashi mumkin. Gemini, billing, DB va service-role secretlari Edge secrets’da saqlanadi.
- AI bucket private. Media access va signed URLs faqat source inventory va owner mapping sinovidan o‘tgach yoqiladi. Realtime uchun private kanallar va faqat zarur eventlar.

Free limitlari tekshirildi. 500 MB DB, 1 GB Storage, 5 GB uncached va 5 GB cached egress, 50 000 MAU, oyiga 500 000 Edge chaqiruvi, 200 peak Realtime ulanishi va oyiga 2 mln Realtime xabar. Edge worker 256 MB xotira, 2 soniya CPU, Free rejada 150 soniya worker umri. Haqiqiy DB ulanish, egress va Storage qiymatlarini Dashboard Usage’da kuzating. Oylik limitlarning 70% va 85% darajalarida ko‘rib chiqish nuqtalarini belgilang. [Narxlar](https://supabase.com/pricing) · [Billing limitlari](https://supabase.com/docs/guides/platform/billing-on-supabase) · [Edge limits](https://supabase.com/docs/guides/functions/limits)

Free loyiha yetti kun faoliyatsizlikdan keyin pauzaga tushishi mumkin. Dashboard’da loyiha holatini tekshirib, restore/resume amalini qo‘lda boshlang. So‘ng liveness, DB readiness, Auth va Storage smoke testlarini qayta o‘tkazing. Eski snapshot kerak bo‘lsa [tiklash tartibiga](DISASTER_RECOVERY.md) amal qiling. [Pauza va tiklash](https://supabase.com/docs/guides/platform/free-project-pausing)

[Rasmiy Supabase hujjatlari](https://supabase.com/docs) · [Edge Functions](https://supabase.com/docs/guides/functions)
