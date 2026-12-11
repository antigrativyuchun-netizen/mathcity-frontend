# Production cutover

**BLOCKED.** Joriy APK/AAB, Render trafik va webhooklar amaldagi serverga ulangan. Yangi `mathcity-v1` hamma API shartnomasini qamramaydi.

1. Render database va media inventarini yakunlang. Shifrlangan snapshot yarating va lokal/izolyatsiyalangan restore mashqini tasdiqlang.
2. Supabase Free sig‘imi va actual schema drift’ni tekshiring. Application data import, ID/FK, checksum, coin, payment va Auth mappingni imzolangan jurnalga yozing.
3. Edge/RPC, Auth, Storage, Realtime, schedule, Google Play/Click/Payme va AI testlarini barcha muhim yo‘llarda yakunlang. Ruxsatli admin preview, Flutter regression, release imzosi, security CI va rollback rehearsal’dan o‘ting.
4. O‘rnatilgan eski ilovada hardcoded Render manzil bo‘lgani uchun old client traffic’ni o‘lchang. Yangilanishning zarur minimal versiyasi yoki bir muddat Render’dagi mas’ul adapter tajribada tasdiqlanadi. Adapter retire qilingandan keyin Render’ni uzish mumkin.
5. Operatorga oyna, downtime, migration SHA, rollback egasi va health qabul mezonlari bilan cutover rejasini bering. **Trafik o‘zgarishi uchun aniq tasdiq oling.** Google Play publish alohida tasdiqlanadi.
6. Ma’qullangan oynada yozuvchi API va ishlarni vaqtincha to‘xtating. Yakuniy export/import, webhook backlog, media delta, 100% checksum/financial reconciliation va read/write smoke’dan keyin bitta maqsad DB’ga trafikni yo‘naltiring.
7. Monitoring bilan HTTP 5xx, login, quiz/coins, Gemini, billing va admin orqali yakuniy tekshiruv. Queue lag yoki ma’lumot farqi xavfsiz chegaradan chiqsa rollback.

Rollback paytida Supabase’da yozuvlarni bloklang. Cutover’dan keyingi o‘zgargan rekordlar, payment event va tokenlar, coin ledger va media deltani alohida shifrlangan snapshotga oling. Replay’dan avval event idempotency va maqsad DB holatini solishtiring. Source yozuvlari buzilmagan va ikki tomon reconciliation tasdiqlangan bo‘lsa, API routing va provider hook manzillarini avvalgi qiymatga qaytaring. Bitta authoritative writer tamoyilini saqlang.
