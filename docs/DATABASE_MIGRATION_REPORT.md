# PostgreSQL migratsiyasi hisoboti

| O‘lchov | Holat | Dalil |
| --- | --- | --- |
| Render source access, versiya va hajm | PASS | TLS 1.3 va `verify-full`, PostgreSQL 18.7. Snapshot ishida bazaning kuzatilgan hajmi 11 605 695 bayt. |
| Source metadata va destination drift | PASS | Source’da 42 ta jadval, 39 FK va 9 ta Prisma migration yozuvi. Destination’da 67 ta jadval. Shared table qo‘shimchalari va nullability farqlari alohida tekshirildi. |
| Prisma tarixidan bo‘sh DB yaratish | PASS | Audit PR bilan `prisma migrate deploy`, mahalliy izolyatsiyalangan PostgreSQL. |
| Hosted Supabase sxemasi | PASS | PostgreSQL 17.12. To‘rtta migratsiya, 67 public jadval va barchasida RLS. Hajm 14 251 699 bayt. Auth, application users, payment tranzaksiyalari va Storage obyektlari 0. |
| Supabase SQL va RLS rehearsal | PASS | Mahalliy PostgreSQL’da Auth/Storage struktura fixture’lari bilan 67 ta public jadval RLS’i va profil izolatsiyasi. |
| Shifrlangan backup va tiklash | PASS | Faqat sintetik lokal PostgreSQL ma’lumoti bilan. ID, FK va sequence tiklandi. Balans o‘zgarishi checksum orqali topildi. |
| Production backup va restore rehearsal | PASS | 2026-12-11 UTC snapshot, 512 739 bayt age arxiv. macOS Keychain’dagi age kaliti va shifrlangan APFS volume bilan PostgreSQL 18 restore. Source snapshot va restore count, SHA-256, ustunlar, constraint, indeks va sequence taqqoslovi o‘tdi. |
| PostgreSQL 18 → 17 compatibility rehearsal | PASS | Bo‘sh Supabase sxemasining lokal nusxasida barcha constraint’lar yoqilgan holda 42 jadval va 487 yozuv tiklandi. Barcha manba ustunlari SHA-256 taqqoslovidan o‘tdi. |
| Supabase dastlabki snapshot importi | PASS | TLS session pooler, bitta tranzaksiya, bo‘sh target va RLS grant tekshiruvi. 42 jadval/487 yozuv va barcha eski ustunlar SHA-256 orqali commit’dan oldin tasdiqlandi. Supabase hajmi 15 619 763 bayt. |
| Production delta va Auth | BLOCKED | Trafik Render’da. Yakuniy write-freeze va delta reconciliation cutover oynasida. Supabase Auth user soni 0. |
| Source coin va payment agregatlari | PASS | Restore snapshot’da 1 616 coin. Legacy `payments` jadvali bo‘sh, `purchase_events` jadvalida 17 ta yozuv. Storage obyektlari va yakuniy delta alohida tekshiriladi. |

## Mahalliy ulanish va credential rotation

Read-only PostgreSQL login `mathcity_migration_ro` Render’ning amaldagi application credential’idan alohida. `~/.config/mathcity-migration/pg_service.conf` dagi `mathcity-render-ro` `verify-full` va `sslrootcert=system` bilan ishlaydi. Service fayli va `~/.config/mathcity-migration/pgpass` 0600, ota katalog 0700. Sessiya read-only, database CREATE yo‘q, yozish huquqli schema/ustunlar soni 0 va rol a’zoliklari 0 deb tekshirildi.

Render bosh credential rotatsiyasi uchun Dashboard → bazaning **Info → Credential Rotation** bo‘limida **New default credential** yaratiladi. Bu amaldagi credential’ni bekor qilmaydi, lekin keyingi Blueprint sync’da bazaga bog‘langan `DATABASE_URL` yangilanishi mumkin. Avval backend va boshqa writer’larni inventarizatsiya qiling. Yangi credential’ni TLS bilan alohida sinab, boshqariladigan deploy’dan keyin readiness va xavfsiz writer flow’ni tekshiring. Rollback uchun old credential’ni faol saqlang. Eski credential bekor qilinishi alohida tasdiqdan keyin. [Render credential rotation](https://render.com/docs/postgresql-credentials)

Rotatsiya davomida API, worker, schedule, migratsiya va monitoring ulanishlarining qaysi biri Blueprint orqali va qaysi biri qo‘lda boshqarilishini yozib chiqing. Oldingi deploy identifikatori va amaldagi secret versiyasini vakolatli vault’da belgilang. Yangi credential bilan baza ulanishi, jadval va sequence grantlari hamda kerakli tranzaksiyani rollback bilan sinang. Har bir servisni boshqariladigan tartibda redeploy qiling va `/health/ready`, login, coin, billing hamda fon vazifalarini kuzating.

Readiness yoki biznes operatsiyasi xato bersa, oldingi secret versiyasini tiklang va ishlagan deploy’ga qayting. Yangi credential’ga o‘tgan servislar ro‘yxati, tekshiruv dalillari va eski login bilan qolgan sessiyalar sonini qayd eting. Eski login bo‘yicha faol sessiyalar tugagach, uni bekor qilish uchun alohida tasdiq oling.

## Manbaga ulanish va taqqoslash

Render Dashboard → PostgreSQL `mathcity-ai-db` → **Connect → External**. Vakolatli operator kuchli TLS tekshiruvli ulanishni `PGSERVICEFILE` orqali `mathcity-render-ro` xizmatiga sozlaydi va parolni 0600 `PGPASSFILE` yoki vakolatli vault’da saqlaydi. Ulanish satri va parolni chatga yoki repozitoriyga yubormang. Agar Render external access IP allowlist bilan yopilgan bo‘lsa, tasdiqlangan operator ishlayotgan tarmoqni vaqt bilan cheklab ruxsat bering.

Read-only inventar uchun `psql -Xw "service=mathcity-render-ro" -f scripts/inspect-db.sql` buyrug‘ini vakolatli terminalda ishlating. Buyruq credential va shaxsiy yozuvlarni chop etmaydi. Source’da PostgreSQL major, `pg_database_size`, `pg_total_relation_size`, `pg_class`, `pg_constraint`, `pg_indexes`, `pg_extension`, `pg_trigger`, `pg_proc`, `pg_sequence`, `information_schema.views` va `public._prisma_migrations` tekshiriladi. Parol hashlarini chiqarmasdan algoritm bo‘yicha agregat sanaladi. Disk/object Storage va DB media alohida jami hajm va checksum bilan tekshiriladi.

Source eksportidan oldin Prisma DDL bilan real drift taqqoslanadi. Supabase’ning `auth`, `storage` va boshqa managed sxemalari platforma tomonidan boshqariladi. Faqat tasdiqlangan application obyektlarining data-only arxivi yangi bo‘sh destination’ga qo‘llanadi. Seed yoki default yozuvlar bilan to‘qnashuvdan oldin reja tuziladi. Stable snapshot davomida source yozuvlari muzlatilib, `verify-migration.sh` ishlatiladi, so‘ng moliya turi/status bo‘yicha summalar, coin wallet va ledger, FK’lar, foydalanuvchi mapping va media checksum alohida tasdiqlanadi. [Rasmiy PostgreSQL migratsiya tartibi](https://supabase.com/kb/guides/migrate-from-postgres)

## PG18 → PG17 import tekshiruvi

Supabase’dagi barcha 67 public jadval avval bo‘shligi va RLS grantlari tekshirildi. Legacy 42 jadval TOC yozuvlari maqsad foreign key bog‘liqliklariga ko‘ra tartiblandi. Faqat table data va sequence state kiritildi. Sxema obyektlari qayta yaratilmagan. `lessons.courseId` va `questions.hint` nullability farqlari mavjud ma’lumotlarni saqlashga to‘sqinlik qilmadi. Yangi schema ustunlari default qiymatlar bilan qoldi. `auth.users` o‘zgarmadi. Source’dagi 16 ta bcrypt qiymati va bitta Google identifikatori bo‘yicha hisoblar agregat ko‘rinishda tekshirildi. Auth migration uchun verified identity mapping alohida kerak.

Importdan keyingi mustaqil read-only tekshiruvda Render va Supabase’da 42 ta umumiy jadval bo‘yicha 487 tadan yozuv topildi. SHA-256 farqi 0. Render writer’lari faol qolishi mumkin, shuning uchun yakuniy cutover’da write freeze va reconciliation qayta bajariladi.
