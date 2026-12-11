# PostgreSQL migratsiyasi hisoboti

| O‘lchov | Holat | Dalil |
| --- | --- | --- |
| Render source access, versiya va hajm | BLOCKED | `DATABASE_URL` ruxsatli Render dashboard’da. Mahalliy backend `.env` faylida DB ulanishi yo‘q. |
| Render schema, Prisma tarixi, extension, indeks, trigger va sequence drift | BLOCKED | Source PostgreSQL sessiyasi kerak. |
| Prisma tarixidan bo‘sh DB yaratish | PASS | Audit PR bilan `prisma migrate deploy`, mahalliy izolyatsiyalangan PostgreSQL. |
| Hosted Supabase sxemasi | PASS | PostgreSQL 17.12. To‘rtta migratsiya, 67 public jadval va barchasida RLS. Hajm 14 251 699 bayt. Auth, application users, payment tranzaksiyalari va Storage obyektlari 0. |
| Supabase SQL va RLS rehearsal | PASS | Mahalliy PostgreSQL’da Auth/Storage struktura fixture’lari bilan 67 ta public jadval RLS’i va profil izolatsiyasi. |
| Shifrlangan backup va tiklash | PASS | Faqat sintetik lokal PostgreSQL ma’lumoti bilan. ID, FK va sequence tiklandi. Balans o‘zgarishi checksum orqali topildi. |
| Production backup va restore rehearsal | BLOCKED | Source xizmatiga ruxsat kerak. |
| Ko‘chirilgan jadval va rekordlar | BLOCKED | Production import boshlanmagan. Source va destination count reconciliation mavjud emas. |
| Coin va payment summalari, Storage checksum | NOT TESTED | Source inventar va yakuniy sinxronizatsiya kerak. |

## Manbaga ulanish va taqqoslash

Render Dashboard → PostgreSQL `mathcity-ai-db` → **Connect → External**. Vakolatli operator kuchli TLS tekshiruvli ulanishni `PGSERVICEFILE` orqali `mathcity-render-ro` xizmatiga sozlaydi va parolni 0600 `PGPASSFILE` yoki vakolatli vault’da saqlaydi. Ulanish satri va parolni chatga yoki repozitoriyga yubormang. Agar Render external access IP allowlist bilan yopilgan bo‘lsa, tasdiqlangan operator ishlayotgan tarmoqni vaqt bilan cheklab ruxsat bering.

Read-only inventar uchun `psql -Xw "service=mathcity-render-ro" -f scripts/inspect-db.sql` buyrug‘ini vakolatli terminalda ishlating. Buyruq credential va shaxsiy yozuvlarni chop etmaydi. Source’da PostgreSQL major, `pg_database_size`, `pg_total_relation_size`, `pg_class`, `pg_constraint`, `pg_indexes`, `pg_extension`, `pg_trigger`, `pg_proc`, `pg_sequence`, `information_schema.views` va `public._prisma_migrations` tekshiriladi. Parol hashlarini chiqarmasdan algoritm bo‘yicha agregat sanaladi. Disk/object Storage va DB media alohida jami hajm va checksum bilan tekshiriladi.

Source eksportidan oldin Prisma DDL bilan real drift taqqoslanadi. Supabase’ning `auth`, `storage` va boshqa managed sxemalari platforma tomonidan boshqariladi. Faqat tasdiqlangan application obyektlarining data-only arxivi yangi bo‘sh destination’ga qo‘llanadi. Seed yoki default yozuvlar bilan to‘qnashuvdan oldin reja tuziladi. Stable snapshot davomida source yozuvlari muzlatilib, `verify-migration.sh` ishlatiladi, so‘ng moliya turi/status bo‘yicha summalar, coin wallet va ledger, FK’lar, foydalanuvchi mapping va media checksum alohida tasdiqlanadi. [Rasmiy PostgreSQL migratsiya tartibi](https://supabase.com/kb/guides/migrate-from-postgres)
