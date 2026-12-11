# Zaxira va favqulodda tiklash

```sh
scripts/backup-db.sh mathcity-render-ro AGE_PUBLIC_RECIPIENT /approved/encrypted-volume/snapshot.dump.age
TMPDIR=/approved/encrypted-volume scripts/restore-db.sh /approved/encrypted-volume/snapshot.dump.age /approved/identity /path/to/local/socket 55432
scripts/verify-migration.sh source-snapshot local-rehearsal
```

PostgreSQL service parametrlari va parollarni 0600 huquqli, repo tashqarisidagi fayllar yoki vakolatli vault orqali uzating. `pg_dump` major manba versiyasiga teng yoki undan yangi bo‘lsin. Manzilga tiklashda PostgreSQL versiyasi, extension, encoding va collation kompatibelligini tekshiring. PG restore trafikchasi uchun testga ajratilgan local socket va new scratch database ishlatiladi. `restore-db.sh` vaqtinchalik plaintext dump yaratadi. Production rehearsal’da `TMPDIR` shifrlangan va tegishli operatorlargagina ochiq volume bo‘lishi kerak. Faqat kelib chiqishi tasdiqlangan arxivlarni tiklang.

`backup-db.sh` public schema arxivini age bilan shifrlaydi va mavjud faylga yozmaydi. Auth va Storage’ni alohida rasmiy, vakolatli eksport bilan zaxiralang. Boshqa source schema yoki diskdagi ma’lumot topilsa, snapshot qamroviga alohida qo‘shing. Auth user ID, identity mapping va provayder konfiguratsiyasini huquq bilan cheklang. Storage manifestida bucket, object key, SHA-256, size va owner bo‘lsin. Shifrlash private identity’ni backup obyektlaridan alohida saqlang. Secrets qiymatlarini Git’dan tashqarida saqlang, Edge va SQL SHA’larini backup manifestiga kiriting.

Restore’dan keyin count, digest, column, constraint, index va sequence holatini taqqoslang. Snapshotlar bir xil write freeze’da olinishi kerak. Moliyaviy jami, coin ledger, FK, Storage checksum, Auth login va webhook duplicate replay alohida tekshirilsin. Verification tartiblangan row checksumlarini hash prefiksi bo‘yicha hisoblab, oxirida bitta jadval digestiga birlashtiradi. Katta jadvallar bo‘lsa rehearsal’da sarfini o‘lchab diapazonlarga bo‘ling. Hash versiya va schema drift’ga sezgir, shuning uchun maqsad PostgreSQL versiyasida tekshiring.

Free rejada o‘z zaxira jadvalingizni saqlang va restore rehearsal o‘tkazing. Source va destination backup uchun alohida huquq va audit yozuvi belgilansin. [Supabase backup ma’lumotlari](https://supabase.com/docs/guides/platform/backups)

## Izchil jonli snapshot

Production rehearsal’da read-only REPEATABLE READ tranzaksiyasidan eksport qilingan snapshot identifikatori `MATHCITY_BACKUP_SNAPSHOT` orqali backup va source verification skriptlariga uzatiladi. `pg_dump` va SHA-256 hisoboti aynan bir xil MVCC snapshot’ni ko‘radi. Snapshot egasi tekshiruv tugashi bilan yopiladi. Sequence qiymatlari MVCC snapshot’ga kirmaydi, shuning uchun yakuniy reconciliation write freeze oynasida bajaring.

2026-12-11 production backup arxivi mahalliy vakolatli backup katalogida 0600 rejimida. Age identity shu snapshot identifikatori bilan macOS Keychain’da. Restore faqat shifrlangan APFS volume ichida bajarildi.
