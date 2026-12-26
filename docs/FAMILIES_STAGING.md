# MathCity AI — Families uchun lokal sinov

2026-12-26 · Android Play · `com.mathcityai.mathcity_ai` · `1.0.19+20`

**RC20C · Oflayn mini-test va tanga sinxroni emulyatorda PASS. Realtime balans PASS. Kadr vaqti va onlayn modul tarkibi FAIL. Haqiqiy telefon, admin panelidan to‘liq sinov va SDKlar auditi BLOCKED.** Faqat `szloqepqhpaydjfjaedw` staging loyihasi ishlatildi. Push, merge, production deploy va Play’ga yuklash bajarilmadi.

[Play Console javoblari, SDK ro‘yxati, reliz izohi, testerga yo‘riqnoma va checklist](FAMILIES_PLAY_RC20.md) · [Haqiqiy telefon uchun qadamlar](#mac-orqali-sinash-tartibi)

## Fayllar

So‘nggi sinov uchun `MathCity-Families-Staging/` papkasidagi **`MathCity-AI-FAMILIES-RC20C-STAGING.*`** fayllarini tanlang. Shu papkadagi boshqa fayllar, jumladan `E2E-STAGING`, `LESSONS-STAGING`, `FAMILIES-STAGING` va loyiha ildizidagi `CLOSED-TESTING` avvalgi nusxalar. Versiya raqami bir xil bo‘lgani uchun fayl nomi va SHA-256 qiymatini tekshiring.

Staging va production uchun Android paket nomi bir xil. Sinovni alohida emulyatorda o‘tkazdik. Staging ilovasi seans ma’lumotlariga va sozlamalarga alohida prefiks qo‘llaydi.

| Fayl | Bayt | SHA-256 |
|---|---:|---|
| `MathCity-AI-FAMILIES-RC20C-STAGING.apk` | 93 747 529 | `623f612dfc764f46b0d87f6bbc916af9a3b84e56fff3532d975367452962ecf1` |
| `MathCity-AI-FAMILIES-RC20C-STAGING.aab` | 89 938 628 | `406af119be9a3f966ec12d09de4bfbd5fe78de32c26a7a58e1b282d9aeeaac57` |

Fayllarni tekshirish uchun loyiha papkasidan quyidagi buyruqlarni bajaring.

```sh
(cd MathCity-Families-Staging && shasum -a 256 -c MathCity-AI-FAMILIES-RC20C-STAGING.sha256)
python3 scripts/scan-families-artifacts.py MathCity-Families-Staging/MathCity-AI-FAMILIES-RC20C-STAGING.{apk,aab}
```

Mahalliy qayta yig‘ish uchun Flutter paketlari o‘rnatilgan va Android release imzosi sozlangan bo‘lishi kerak. Staging loyihasining ochiq mijoz kalitini `STAGING_SUPABASE_ANON_KEY` muhit o‘zgaruvchisiga bering. Loyiha ildizidan `./scripts/run-staging.sh closed-testing` buyrug‘i bilan APK va AAB yig‘iladi. Natijalar `build/app/outputs/` ichida paydo bo‘ladi.

## Lokal tekshiruvlar

- **PASS** — `flutter analyze --no-pub` muammo topmadi. `flutter test --no-pub` 660 ta testdan o‘tdi. Staging sozlamasida qo‘shimcha 41 test o‘tdi. Ular asosiy to‘plam bilan kesishadi. `dart analyze lib test`, `cd admin && npm run check && npm test`, 7 ta veb-shakl va 57 ta Deno sinovi muvaffaqiyatli. Alohida tutor komponentlarining lokal sinovida `TUTOR_DISABLED` kutilgan rad javobidir.
- APK va AAB ichidagi uchala arxitekturaning `libapp.so` fayllarida staging serveri topildi. Production Supabase manzili topilmadi. DEX tekshiruvida BillingClient, DataTransport, ML Kit va eski ovoz plaginlari belgilari chiqmadi.
- **PASS** — APK v2 imzosi, AAB uchun `jarsigner -verify` va ikkala SHA-256 tekshirildi. Ikkala sertifikat oldingi lokal staging APK sertifikatiga mos. `jarsigner` o‘z-o‘zini imzolagan sertifikat zanjiri tasdiqlanmagani, vaqt tamg‘asi yo‘qligi, POSIX atributlari va JAR yozuvlarini oqim orqali o‘qishdagi farqlar haqida ogohlantirdi. Play yuklash sertifikatiga moslik tekshirilmadi.
- APK uchun `zipalign -c -P 16 4`, AAB uchun `PAGE_ALIGNMENT_16K` va har bir fayldagi 12 ta kutubxonaning 39 ta ELF LOAD segmenti tekshirildi. Minimal SDK 24, maqsadli SDK 36. Gradle, Android Gradle Plugin va Kotlin versiyalari bo‘yicha Flutter kelgusi moslik ogohlantirishlarini berdi.

## RC20C · 26-dekabr tekshiruvlari

Sinov faqat `szloqepqhpaydjfjaedw` loyihasida o‘tdi. Play versiyasi 1.0.19+20 bo‘lib qoldi. RC20B da Realtime va yengil grafik rejimi bor. RC20C da lokal nusxasi bor dars va modulga GET so‘rovi tarmoqdan javob olmasa, 2 + 4 + 8 soniyalik takroriy kutish olib tashlandi. Server 503 javobi, login va mukofot POST so‘rovlari uchun avvalgi tartib saqlandi. Bu o‘zgarishning alohida vaqt yutug‘i o‘lchanmadi.

### Real vaqt va 30 soniyalik yangilanishlar

| Ma’lumot | RC20C dagi holat |
|---|---|
| Profil, tarif, coin, XP, streak, yutuqlar, tugallangan darslar | `account_signals.dart` egasiga mos `profile` va `progress` kelganda `StudentNotifier` avtorizatsiyali profilni qayta o‘qiydi. 120 ms ichidagi xabarlar birlashtiriladi. Qayta ulanganda ham o‘qiydi. |
| Oflayn javoblar, mini-test, profil navbati | Har 30 soniya va ilovaga qaytganda yuborish davom etadi. O‘qish uchun xabar kelishi shart emas. Dars natijasi dastlab lokal, hamyonga faqat server tasdiqlagach yoziladi. |
| Darslar, modul, savollar, uy do‘koni | `progress` modul va dars ro‘yxatini, `catalog` ro‘yxatlar va uy katalogini yangilaydi. Yechilayotgan savol almashtirilmaydi. Qidiruv natijasi faol so‘rovga bog‘liq. |
| 30 soniyalik zaxira | Profil va modul ro‘yxati ulanish ishlamayotganda 30 soniyada, faol bo‘lganda har o‘ninchi siklda tekshiriladi. Obuna muddatini qayta hisoblash va musobaqa sanoq soati lokal. Reyting ochiq turganda 12 soniya va coin yoki XP o‘zgarganda yangilanadi. |
| Admin paneli | `scope=eq.admin` signali dashboard, o‘quvchilar, avtomatik yangilanuvchi moliya va uy katalogi uchun qayta o‘qishni boshlaydi. 250 ms ichidagi hodisalar birlashtiriladi. Overview, finance, house uchun 30 soniyalik, o‘quvchilar va onlayn holat uchun 5 soniyalik zaxira mavjud. Yordam xabarlari, tariflar va aksiyalar avvalgi kanallarda. |

**PASS** — ruxsat etilgan `20261225000500_realtime_signals.sql` avval ROLLBACK bilan sinaldi, keyin qo‘llandi. Har ikki safar 16 ta manba jadvalining satr soni va tarkib nazorat summalari teng chiqdi. Dastlab marker jadvali bo‘sh edi. [Supabase Postgres Changes](https://supabase.com/docs/guides/realtime/postgres-changes) orqali faqat marker jadvali qo‘shildi. Unda mavzu, egasi, tartib va vaqt bor. Javob, balans, to‘lov tafsiloti yo‘q. Haqiqiy qiymatlar ruxsat tekshiruvchi API orqali olinadi.

**PASS** — maxsus A va B hisoblari bilan jonli Dart mijozi sinovi. A ga admin ishlatadigan `mathcity_rpc_award_coins` orqali bir tanga qo‘shildi. B hamyonida o‘zgarish yo‘q, A va admin uchun B olgan xabarlar soni 0. B REST orqali ham begona marker ko‘rmadi. Bir xil operatsiyani qaytarish balansni ikkinchi marta oshirmadi.

| Sinov | RPC boshlanishidan Dart xabarigacha | Profil API yangi qiymat qaytarguncha |
|---|---:|---:|
| Birinchi ulanish | 3 225 ms | 5 770 ms |
| Socket uzilib avtomatik tiklangach | 830 ms | 3 608 ms |

**PASS** — imzolangan RC20B, Android 15 emulyatori. Home’da 3 → 25 coin o‘zgarishi RPC chaqiruvidan 5 037 ms o‘tib ekranda qayd etildi. Aviarejimda serverga yana bir tanga qo‘shilganda ekranda 25 qoldi. Internetni yoqish boshlanganidan 9 670 ms o‘tib 26 ko‘rindi. Ekran davriy suratga olinib raqam o‘qildi. Raqamlar bitta kuzatuvning yuqori chegarasi, o‘rtacha kechikish emas.

**BLOCKED** — staging Auth ichida ADMIN va SUPER_ADMIN hisobi 0 ta. Admin panel tugmasidan ilova ekranigacha, haqiqiy admin RLS’i, katalogni tahrirlashning jonli kechikishi va barcha sahifalarning bir vaqtda yangilanishi o‘lchanmadi. Admin maqomi berilmadi. Paneldagi ulanish, uzilish, qayta ulanish va logout lokal socket testida tekshirildi.

### Imzolangan APK va oflayn navbat

**PASS** — RC20B dagi A hisobida aviarejimda mashqlar, 20/20 mini-test, 100%, keyingi “O‘xshashlik va farq” darsi va ortga qaytganda 1/41 progress ko‘rindi. Oflayn balans 26 bo‘lib qoldi. Aloqa qaytgach serverda 1 ta test urinishi, 1 ta progress, 1 ta progress markeri, 1 ta LESSON_COMPLETE tranzaksiyasi, 10 tanga va 100% qayd etildi. Ilovada 36 tanga ko‘rindi. Ikkinchi SQL tekshiruvida natija bir xil. Real telefon va hisobli rejimda aviarejimdagi qayta yuklash alohida tekshirilishi kerak.

### Xavfsizlik

| Tekshiruv | Baho va dalil |
|---|---|
| RLS va grantlar | **PASS**. `public` ichida 83/83 jadvalda RLS faol. `anon` SELECT faqat promotions va subscription_plans uchun. `authenticated` uchun qo‘shimcha support_messages, support_threads va realtime_signals. Ikkala rolga bevosita INSERT, UPDATE, DELETE, TRUNCATE huquqi bor jadvallar soni 0. Uchta shaxsiy media bucket yopiq. Faqat mathcity-public-media ochiq. Har bir policy va barcha RPC bo‘yicha mustaqil audit **BLOCKED**. |
| Admin huquqi | **PASS**. Haqiqiy o‘quvchi bilan staging `GET /mathcity-admin/me` 403. Lokal testda tokensiz 401, student 403, foydalanuvchi o‘zgartira oladigan metadata admin huquqini bermaydi. Tasdiqlangan app_metadata dagi ikki admin roli 200. |
| Coin soxtalashtirish va takror | **PASS** tekshirilgan holatlarda. `award_coins`, `practice_operation`, `verified_reward` va 3 ta admin funksiyasining hech biri anon yoki authenticated uchun to‘g‘ridan-to‘g‘ri ochiq emas. `release_test.ts` mijoz yozgan miqdor mukofotni belgilamasligini va noto‘g‘ri ID rad etilishini tekshiradi. Staging’da bir xil operatsiyani takrorlash va oflayn dars bo‘yicha yuqoridagi natijalar olindi. |
| Admin kirish chastotasi | **PASS** lokal. 15 daqiqalik oynada 5 ta xato qayd etilgan holatda keyingi so‘rov 429, limit ombori ishlamasa yangi lokal kod 503 qaytaradi. Haqiqiy admin, ko‘p serverli parallel urinishlar va proksi IP ishonchliligi **BLOCKED**. |
| O‘chirishga arizalar | **FAIL** staging’dagi joriy Edge turli kalitlarni umumiy cheklamaydi. **PASS** lokal sinovda egasi va vasiyga umumiy limit ishladi. Tanlangan qiymat bir identifikator uchun 15 daqiqalik qat’iy oynada 3 ta, kalitsiz so‘rovlar ham sanaladi. Oldingi ayni so‘rov kvotani qayta ishlatmaydi. Oynaga bog‘langan HMAC va mavjud `rate_limit_entries` ishlatiladi. Ko‘p identifikator bo‘yicha umumiy trafik himoyasi tekshirilmadi. Edge deploy qilinmadi. |
| APK va AAB maxfiy kalit belgilari | **PASS**. RC20C APK dagi 548 va AAB dagi 570 arxiv yozuvida Supabase secret, maxfiy JWT, Google API kaliti, OAuth secret, private key, DB parolli URI, provayder tokeni va keystore/env fayli shablonlari bo‘yicha 0 topilma. Ochiq mijoz kaliti ishlatiladi. Tekshiruv yashirilgan har qanday maxfiy ma’lumotni istisno qilmaydi. |
| SDK trafigi | Android UID o‘lchovi va [Data safety javoblari](FAMILIES_PLAY_RC20.md) yangilandi. SDKlar kesimida barcha uzatishlar **BLOCKED**. |

### Profil o‘lchovlari

`FamiliesQA35`, API 35, 1080×1920, 2 vCPU, 3 GB, SwiftShader, aviarejim. Bir xil kirish → mehmon → Home → darslar → modul va aylantirish ssenariysi. Ochilish — `am start -W` TotalTime, xotira — `dumpsys meminfo` PSS. [Flutter kadrlar tahlili](https://docs.flutter.dev/tools/devtools/performance) bo‘yicha build yoki raster 16 667 µs dan oshgan kadrlar sanaldi. Dart VM Timeline oxirgi qismidan `GPURasterizer::Draw` davomiyliklari olindi.

| Ko‘rsatkich | Avval | Yengil rejimdan keyin |
|---|---:|---:|
| 3 ta sovuq ochilish, ms | 1 220 / 1 496 / 950 | 1 207 / 978 / 1 059 |
| Mediana, ms | 1 220 | 1 059 |
| PSS, KiB | 180 005 | 179 470 |
| Sekin kadr | 238/257 (92,6%) | 291/312 (93,3%) |
| Raster P50 / P95, ms | 31,20 / 46,44 (49 ta) | 30,29 / 64,63 (47 ta) |
| GLES WrapOnScreenFBO P50, ms | 19,05 | 20,68 |

**FAIL** — dasturiy GPU’da raster vaqtining o‘zi kadr byudjetidan katta. To‘rttagacha yadroli Androidda navigatsiya foni xiralashtirilmaydi, kartalar soyasi va bayram fonidagi qimmat effektlar cheklanadi. Ochilish medianasi qisqardi, P95 va sekin kadrlar ulushi yomonlashdi. Sabab aynan shu effektlar ekanini o‘lchov isbotlamaydi. Grafik o‘zgarish alohida profile buildda sinaldi. Haqiqiy telefonda DevTools va yakuniy APK ko‘rsatkichlari **BLOCKED**.

### RC20C mehmon sinovi va katalog nazorati

**PASS** — API 35 emulyatoriga o‘rnatilgan `base.apk` nazorat summasi RC20C ga mos. Aviarejimda saqlashni yoqib uchta tayyorlov mashqi, [20/20 mini-test](evidence/families-1.0.19-20/rc20c/score.png) va [keyingi dars](evidence/families-1.0.19-20/rc20c/next.png) tekshirildi. [Jarayon qayta ochilgach](evidence/families-1.0.19-20/rc20c/after.png), [emulyator qayta yoqilgach](evidence/families-1.0.19-20/rc20c/reboot.png) va [internet qaytgach](evidence/families-1.0.19-20/rc20c/reopen.png) 1/41, 2%, birinchi dars 100% va 1 urinish saqlandi. Har kirishda saqlash tanlandi. Sinov ballari qurilmada tozalangach 0/41 qaytdi. Tekshirilgan logcat bo‘laklarida crash, ANR, RenderFlex va overflow belgisi 0. Release logi barcha vizual xatolarni aniqlamaydi.

**FAIL** — `python3 scripts/verify-staging-modules.py` ochiq o‘qish funksiyalarini ilova katalogi bilan taqqosladi. Onlayn 6 ta faol modul, 241 ta dars. Oflayn 15 ta guruh, 411 ta dars. 1-sinf birinchi qismida onlayn 56, oflayn 41. Kurs va dars ID’siga ko‘ra 15 eski mavzu 3–8-sinflarga tegishli. 3–11-sinf bo‘yicha modulga biriktirilmagan darslar faol ro‘yxatda chiqmaydi. Alohida `verify-staging-curriculum.py` testi 6 299 savol matni, variantlari va javoblari bo‘yicha 0 farq ko‘rsatdi. Qo‘shimcha modul migratsiyasi ruxsat kutmoqda. Jadvallarga ommaviy yozuv bajarilmadi.

**PASS** — bu bosqichning ikkita vaqtinchalik QA hisobi o‘z seanslari bilan o‘chirildi. Har ikkisi uchun Auth, foydalanuvchi, progress, urinish, hamyon va egali Realtime belgilarida 0 qoldiq. RC20 dagi avvalgi nazorat hisobiga tegilmadi.

## Oflayn darslar

- 411 darsdagi 669 ta tayyorlov mashqi va 5 630 ta mini-test savoli alohida tekshirildi. Har bir savolning identifikatori takrorlanmaydi va javob kaliti variantlardan bittasiga mos keladi. Bu tekshiruv barcha savollarning mazmuniy ekspertizasini qamramaydi.
- Avvalgi Android 15 emulyatori sinovida noto‘g‘ri javobdan keyin to‘g‘ri javob va izoh ko‘rindi.
- Tarixiy `LESSONS-STAGING` nusxasida yangi mehmon seansi 1/41 o‘rniga 0/41 dan boshlangan. RC20C da lokal saqlash tanlansa **PASS**. Oddiy vaqtinchalik rejimda natijalar hozir ham ilova yopilguncha saqlanadi.
- Staging Android ilovasida “Mini-test natijalarini shu qurilmada saqlash” tanlovi qo‘shildi. Qayta kirishda ham uni belgilang. Shu qurilmada ushbu tanlovni yoqqan barcha mehmonlar bitta umumiy natijani ko‘radi. Saqlangan natijalarni kirish ekranida shu belgini tanlab, “Saqlangan mehmon natijalarini o‘chirish” orqali tozalash mumkin.
- **PASS** — Flutter testida yangi seansda darsning eng yaxshi va oxirgi foizi, urinishlar soni hamda modul foizi tiklandi. Takror saqlash urinish qo‘shmadi. Faqat katalogdagi dars identifikatori va uchta son saqlanadi. Tugallanmagan mashqlar, tanlangan javoblar, suhbatlar, profil, XP va tanganing o‘zi bu yozuvga kirmaydi. Mehmon natijalari serverga yuborish navbatiga qo‘yilmaydi. Ilovaning maxfiylik matnida ham saqlash va tozalash tushuntirildi.
- Avvalgi Flutter ekran testida beshta savoldan ikkitasiga to‘g‘ri javob berilganda qayta urinish taklif qilindi. Ikkinchi urinishda uchta to‘g‘ri javob bilan 60% olindi va keyingi darsga o‘tish mumkin bo‘ldi. Mehmonga XP va tanga qo‘shilmadi.

### Avvalgi RC20 APK · Android 15 emulyatori

**PASS** — `FamiliesQA35` (API 35, 1080 × 1920) emulyatoridagi o‘rnatilgan `base.apk` SHA-256 qiymati o‘sha RC20 APK bilan mos. Aviarejimda faol tarmoq yo‘q edi. Har qayta kirishda mahalliy saqlash belgilandi. Quyidagi skrinshotlar birinchi sinfning birinchi moduli bo‘yicha olingan.

| Bosqich | Baho | Kuzatuv va skrinshot |
|---|---|---|
| Aviarejim, mehmon, uchta mashq | PASS | [Qulupnay](evidence/families-1.0.19-20/rc20-feedback.png) va [koptok](evidence/families-1.0.19-20/rc20-solved.png) izohlari tekshirildi. Uchinchi javobdan keyin mini-test ochildi. |
| Mini-test va keyingi dars | PASS | [20/20 va 100%](evidence/families-1.0.19-20/rc20-score.png) olindi. [O‘xshashlik va farq](evidence/families-1.0.19-20/rc20-next.png) ochildi. |
| Ilovani to‘liq yopib ochish | PASS | [Yopishdan oldin](evidence/families-1.0.19-20/rc20-before.png) va [force-stop dan so‘ng](evidence/families-1.0.19-20/rc20-after.png) 100%, 1 urinish, 1/41 va 2%. |
| Android’ni qayta yuklash | PASS | [Qurilma qayta ishga tushgach](evidence/families-1.0.19-20/rc20-reboot.png) aviarejim saqlandi. 100%, 1 urinish, 1/41 va 2% tiklandi. |
| Internetga qaytish | PASS | [Faol tarmoq qaytdi](evidence/families-1.0.19-20/rc20-online.png). [Modulga qayta kirganda](evidence/families-1.0.19-20/rc20-reopen.png) ham 100%, 1 urinish, 1/41 va 2%. Ekranda xato, dublikat yoki progress yo‘qolishi kuzatilmadi. |
| Natijani foydalanuvchi o‘chirishi | PASS | Kirish ekranida o‘chirishni tasdiqlagach, [modul 0/41 va 0% ga qaytdi](evidence/families-1.0.19-20/rc20-clean.png). |
| Logcat | PASS | Har bir sinov jarayoni bo‘yicha `FATAL EXCEPTION`, `Fatal signal`, `RenderFlex`, `overflow`, `FlutterError`, `PlatformDispatcher`, `Unhandled Exception`, `ANR in` mosliklari 0 ta. Crash buferida ilova paketi topilmadi. |

Release loglarida ko‘rinmaydigan ekran nuqsonlari va haqiqiy telefondagi holat ushbu natija bilan tasdiqlanmaydi.

## Veb sinovi

Staging kaliti sozlangach, `./scripts/run-staging.sh build-web` buyrug‘i `build/families-web/` papkasini tayyorlaydi. Flutter va hisobni o‘chirish shakli bir xil Supabase loyihasi va ochiq kalitni oladi. Tayyor fayllarda production Supabase manzili va production mijoz kaliti topilmadi. Oddiy `flutter build web` orqali yig‘ilganda shakl sozlanmagani uchun yuborish tugmasi ishlamaydi. Production uchun mavjud `./build_web.sh` skripti ishlatiladi.

**PASS** — `node --test test/web_account_deletion.test.mjs` 7 ta lokal testdan o‘tdi. Hisob egasi va vasiy yo‘llari, tasdiq, takroriy yuborish, yo‘qolgan javob, boshqa profil qaytishi, Storage ogohlantirishi va konfiguratsiya soxta server javoblari yordamida tekshirildi.

## 1. Staging serverida hisobni o‘chirish

Chromium mahalliy `build/families-web/account-deletion.html` sahifasini ochdi. Brauzer amaldagi staging `mathcity-v1` serveriga bevosita ulandi. Yangi shakl faqat lokal staging yig‘masida sinovdan o‘tdi. Ommaviy saytga joylanmadi.

| Holat | Baho | Dalil |
|---|---|---|
| Yangi A va nazorat B hisoblari | PASS | Ikkala ro‘yxatdan o‘tish 201. Auth va profil mos. Har birida `lesson-g5-01` 100%, 15 tanga, profil rasmi va uchta yopiq fayl bor edi. |
| Dastlabki veb-shakl | PASS | Egasi va vasiy shakllari uchun 202 va `PENDING`. So‘rovning o‘zi hisobni o‘chirmadi. Ikkala hisob ham faol qoldi. |
| Bir xil so‘rovni parallel yuborish | PASS | Staging `mathcity-v1` v15 da har bir rol uchun bitta asl so‘rov va bir xil kalit bilan ikkita parallel qayta yuborish bajarildi. 6 ta 202 javobiga jami 2 ta turli `receiptId` va 2 ta satr. Mustaqil kalitlar alohida murojaat hisoblanadi. |
| Begona hisob va noto‘g‘ri tasdiq | PASS | A loginini B logini bilan tasdiqlash tarmoqqa chiqmasdan rad etildi. B loginiga A paroli bilan kirish 401. Yaroqsiz token bilan DELETE 401. Ikkala hisob saqlandi. |
| Egasi veb-shakldan o‘chirishi | PASS | A qayta tasdiqlandi. Brauzerda `POST /auth/login` 200, so‘ng `DELETE /auth/account` 200, `deleted=true`, `storageWarnings=0`. Maqsad hisob ID’si yuborilmadi. |
| O‘chirilgandan keyingi kirish | PASS | Eski token bilan Supabase `/auth/v1/user` 403, ilova `/auth/me` 404. Takroriy DELETE, tokenni yangilash va eski login bilan kirish 401. Bu natija sinovdan o‘tgan yo‘llarga tegishli. |
| Rasmlar | PASS | `mathcity-avatars`, `mathcity-ai-images`, `mathcity-support-media` ichidagi A fayllari qayta o‘qilganda 400 va obyekt topilmadi. B fayllari 200, baytlari asl nusxaga mos. Storage fayllari QA uchun bevosita joylangan. |
| Nazorat B | PASS | 19 jadvaldagi 22 satrning soni va mazmuni bo‘yicha nazorat summalari o‘zgarmadi. Auth seansi ishladi, 15 tanga, 100% va uchta fayl saqlandi. |
| Sinovda yaratilgan yozuvlarni tozalash | **PASS** | A bo‘yicha 20 jadvalda 24 satr bor edi. Keyin tekshirilgan identifikatorlar bo‘yicha mos satr qolmadi. Ikkala so‘rov shaxsiy maydonlarsiz yopildi. |

### Supabase’da A bo‘yicha oldin va keyin

A testi vaqtida, yangi mashq operatsiyalari jadvali yaratilishidan oldin, faqat o‘qish huquqi bilan `auth` (27), `mathcity_private` (8), `public` (82) va `storage` (10) sxemalaridagi jami 127 ta asosiy jadval tekshirildi. Auth va profil identifikatorlari, login, email xeshi, seans, hamyon, tranzaksiya, dars va obyekt identifikatorlari bo‘yicha mos satrlar sanaldi. Jadvalda satr topilgan barcha jadvallar keltirilgan. Guruhlangan qatorda son har bir jadvalga alohida tegishli.

| Jadval | Oldin | Keyin | Baho |
|---|---:|---:|---|
| `auth.users`, `auth.identities`, `auth.sessions`, `auth.refresh_tokens`, `auth.mfa_amr_claims` | 1 | 0 | PASS |
| `mathcity_private.user_identities` | 1 | 0 | PASS |
| `public.users`, `student_profiles`, `student_xp`, `user_streaks` | 1 | 0 | PASS |
| `public.lesson_progress`, `test_attempts`, `daily_activities`, `daily_reward_claims` | 1 | 0 | PASS |
| `public.coin_wallets`, `coin_transactions` | 1 | 0 | PASS |
| `public.xp_transactions` | 2 | 0 | PASS |
| `storage.objects` | 3 | 0 | PASS |
| `public.account_deletion_requests` | 2 | 0 bog‘langan, 2 anonim | PASS |
| `mathcity_private.signup_authorizations` | 1 | 0 | PASS |

Ikki raqam bo‘yicha `COMPLETED`, identifikator `[removed]`, email, login, sabab, IP va foydalanuvchi ID’si bo‘shligi tasdiqlandi. B hisobining 19 jadvalidagi nazorat summalari o‘zgarmadi. Oldingi, muvaffaqiyatsiz sinov qoldiqlari yangi E2E dan alohida tekshirildi. Test hisoblarida haqiqiy to‘lov bo‘lmagan. Moliyaviy yozuvlarni anonimlashtirish, zaxira nusxalar va tashqi loglardan o‘chirish bu sinov bilan tasdiqlanmaydi.

## Hisob va maxfiylik

- Profilni tugatishda o‘quvchi o‘z loginini saqlab qolishi yoki hisobidan chiqishi mumkin. O‘zgarmagan login serverga qayta yuborilmaydi.
- Mehmon rejimiga o‘tilsa, kechikkan kirish javobi eski seansni tiklamaydi. Server seansni yangilashni 401 yoki 403 bilan rad etsa, ilova profil, mikrofon va media imkoniyatlarini yopadi. Vaqtinchalik 503 xatosida seans saqlanadi.
- Oflayn mashq javoblari va profil o‘zgarishlari egasi bilan saqlanadi. Eski navbatdagi egasi noma’lum yozuvlar avtomatik yuborilmaydi. Hisobdan chiqishda boshqa foydalanuvchi natijalari va qurilma sozlamalari saqlanadi.
- Mikrofon ixtiyoriy. Yordam oynasida yuborilmagan ovoz yozuvi bekor qilinganda yoki o‘qish xatosi yuz berganda vaqtinchalik fayl tozalanadi.
- Mehmon uchun test natijasi sahifaning boshidan ochiladi. Keyingi dars qurilmadagi katalogdan tanlanadi. Saqlash belgisi o‘chiq bo‘lsa, natija faqat joriy seansda turadi.

## Backend

`MathCity-Backend-PR13-20261225` repozitoriysidagi `20261225000300_subject_erasure.sql` migratsiyasi hisob o‘chirilayotganida ro‘yxatdan o‘tish yozuvini aniqlash uchun `user_identities.linked_at` va `signup_authorizations.provisioned_at` ni solishtiradi. Ikkala ustun ham vaqt mintaqasini hisobga oladi. Oldingi egaga tegishli, tugallanmagan va boshqa Google hisobiga bog‘langan yozuvlar saqlanadi.

Lokal PostgreSQL nusxasida 10 ta SQL fayli tekshirildi. Hisobni o‘chirish testi Samarqand, UTC va Nyu-York vaqtlarida o‘tdi. Bir martalik ruxsatni bir vaqtda so‘ragan 12 ta so‘rovdan bittasi qabul qilindi. Bu lokal sinovdan keyin tasdiqlangan migratsiya staging’da ham qo‘llandi.

**PASS** — `20261225000300_subject_erasure.sql` SHA-256 `6ba22f3cc8a95866314e2cfa8babca92b9a86133f1a3e23ea6e45e6d0aa37fc6`. O‘rnatish faqat funksiyani yaratadi, ruxsatlarni cheklaydi va o‘quvchi o‘chirilganda ishlaydigan triggerni ulaydi. Migratsiya tranzaksiyasida 13 jadval satrlari va mazmunining nazorat summalari o‘zgarmadi. Versiya va trigger faol holati qayta o‘qildi. Alohida tranzaksiyada faqat eski sun’iy A hisobiga mos belgi, ikkala aniq vaqt, yo‘qolgan Auth va profil hamda yagona mos email xeshi tekshirilib, ikkita eski so‘rov anonimlashtirildi va bitta ro‘yxat yozuvi tozalandi.

Avvalgi sinovda staging serveri `lesson-g1-01` uchun 0 savol bilan urinish raqamini qaytardi. Topshirishda 404 olindi. **PASS** — lokal `learning.ts` endi bo‘sh testga 404, savolni o‘qish yoki urinishni yozish xatosiga 503 qaytaradi. `index_test.ts` uchala holatni tekshiradi. Katalog keyin to‘ldirildi va shu darsda sinov takrorlandi.

**PASS** — lokal veb-shakl server javobi uzilganda o‘sha sahifadagi takroriy yuborishga bir xil `Idempotency-Key` beradi. Lokal `account_deletion.ts` bir xil kalit va mazmun bilan kelgan ikkita parallel so‘rovga bitta saqlangan `receiptId` qaytaradi. Har chaqiruvning `requestId` qiymati alohida. Yopilgan so‘rov qayta ochilmaydi. Kalitsiz mijozlar uchun eski yo‘l saqlangan. O‘sha bosqichda 52 ta Deno testi o‘tdi. Ikkala lokal tuzatish staging funksiyasiga joylandi. Takroriy so‘rovlar brauzerdan servergacha sinovdan o‘tdi.

## Oflayn natijalar va coin

| Sinov | Holat va dalil |
|---|---|
| Katalog | **PASS**. Avval 411 darsdan 396 tasi uchun serverda savol yo‘q, 12 tasida savol to‘plami farqli edi. Ruxsatdan keyin rollback va yozish alohida tranzaksiyalarda o‘tdi. Ikkalasida ham 202 ta eski satr nazorat summasi saqlandi. 11 kurs, 25 modul, 396 dars, 6 119 savol qo‘shildi. Hozir 17 kurs, 26 modul, 411 dars, 669 mashq va 5 630 test savoli mavjud. |
| Katalogni mustaqil tekshirish | **PASS**. `python3 scripts/verify-staging-curriculum.py` faqat o‘qiydi. 6 299 savolning ID, dars, turi, matni, variantlari va to‘g‘ri javobi mos, 0 ortiqcha. Manba `assets/data/guest_curriculum_v1.json` SHA-256 `660abc31b440f35279b3d21cda69ea4184a1cd5b41b43c3c08f7a51ba4485088`. Bu barcha darsni ekranda yechish sinovini qamramaydi. |
| Hisobli mini-test | **PASS**. `lesson-g3-addsub` C hisobida va katalog to‘lgach `lesson-g1-01` D hisobida. Ikki parallel start bir ID qaytardi. Ikki submit uchun 100%, 10 va 0 coin. Har birida 1 urinish, 1 progress, 1 tranzaksiya. Noto‘g‘ri ID 400. D o‘chirilgach Auth, profil va test urinishlari 0. |
| Javob va 20/20 bonusi | **PASS**. `20261225000400_practice_operations.sql` SHA-256 `799b784eeae2df0c841f083b4889491493f4bd16b509619a73c798f334842534`. Rollback va qo‘llashda 8 jadval o‘zgarmadi. Yangi yozuvning kaliti hisob va operatsiya ID’si. Javobning nazorat summasi saqlanadi. Takroriy javob 1+0, boshqa savolda shu ID 409, ID’siz bonus 400, parallel bonus 5+0 coin. C balans 10 → 35, jami 22 tranzaksiya va 21 yangi operatsiya. C o‘chirilgach Auth, profil va yangi operatsiya yozuvlari 0. B nazorat sifatida qoldi. |
| Mehmon | **PASS**. Har bir muvaffaqiyatli yakunlangan alohida dars uchun 1 lokal tanga tanlandi. Tanga yakunlangan darslardan hisoblanadi. Saqlash ixtiyoriy. Server hamyoniga o‘tkazilmaydi. |
| Hisobli oflayn navbat | **PASS** lokal testlarda. `offline_lessons.dart` va `student_provider.dart` egasi va seansni tekshiradi. Tarmoq qaytgach old planga chiqishda yoki 30 soniyalik tekshiruvda qayta yuboradi. Javob tasdiqlanmaguncha navbat saqlanadi. Server tasdiqlagan balans olinadi. Eski navbatdagi egasiz yozuv jo‘natilmaydi. |
| Imzolangan APK bilan hisobli aviarejim → server | **PASS** RC20B emulyatorida. Hisobli foydalanuvchida 20/20, 1 tranzaksiya va 10 tanga. Haqiqiy telefonda shu ssenariy **BLOCKED**. |

## Moslashuv, tezlik va dizayn

**PASS** — kirish, Home, katalog va modul uchun 320×568, 430×932, 740×360, 800×1280, 1280×800 va 1440×900 o‘lchamda 150% shrift bilan 24 ta widget testi o‘tdi. Sarlavha va nishonlar zaruratda keyingi qatorga tushadi. Modul kartalarining balandligi matnga mos. Keng ekranlar va telefon etalonlari alohida sinovdan o‘tdi. Barcha ekranlarning har bir kombinatsiyasi sinovdan o‘tmagan. APK minSdk 24 bilan Android 10 (API 29) chegarasiga mos. Android 10 qurilmada ishlatish **BLOCKED**.

Profile · Android 15 API 35, FamiliesQA35, 2 vCPU, 3 GB, 1080×1920, dasturiy GPU. Birinchi Profile eski interfeysda, ikkinchisi yangi interfeysda olindi. RC20 release uchun alohida ishlash vaqti sifatida talqin qilinmasin.

| O‘lchov | Oldin | Keyin |
|---|---:|---:|
| `am start -W` sovuq ochilish, ms | 1 308 / 1 187 / 1 231 | 1 445 / 1 077 / 928 |
| Mediana, ms | 1 231 | 1 077 |
| Oxirgi `dumpsys meminfo` PSS, KiB | 182 999 | 181 113 |
| Build yoki raster 16 667 µs dan oshgan kadr | 228/247 (92,3%) | 245/269 (91,1%) |

**FAIL** — dasturiy GPU bilan sekin kadrlar ko‘p. 60 Hz mezoni va 4 yoki kam CPU yadroli Android’ni yengil rejimga o‘tkazish loyiha uchun tanlangan taxminlar. Bu Play Vitals o‘lchovi emas. Blur va animatsiyalar cheklandi, kesh 40 MiB, suratlar ko‘rsatiladigan o‘lchamga yaqin dekodlanadi. Uchta o‘lchov tezlashish sababini isbotlamaydi. Eski lokal web papkasi 80 MiB. Keng ekran Flutter’da qamralgani uchun yangi web yoki Windows build tayyorlanmadi.

Home va katalogda 8/12/16/24 oralig‘i ishlatildi. Dinamik “Onlayn” belgisi o‘rnida yo‘nalish strelkasi bor. Families paneli va navigatsiya Mashqlarni ochadi. Ichki debug maketi kattalar uchun xizmat yoqmaydi.

| Ekran | Oldin | Keyin |
|---|---|---|
| Home | [Ko‘rish](evidence/families-1.0.19-20/before-home.png) | [Ko‘rish](evidence/families-1.0.19-20/after-home.png) |
| Panel | [AI Ustoz](evidence/families-1.0.19-20/before-panel.png) | [Mashqlar](evidence/families-1.0.19-20/after-panel.png) |
| Darslar | [Ko‘rish](evidence/families-1.0.19-20/before-lessons.png) | [Ko‘rish](evidence/families-1.0.19-20/after-lessons.png) |

## Kod tozalash va lokal tarix

`python3 scripts/check-families-sources.py` 233 Dart faylini tekshirdi. 201 tasi `main.dart` dan shartli importlarni ham hisobga olganda bog‘langan. 32 tasi alohida ko‘rib chiqish uchun qoldi. Bu fayllar ishlatilmayotganini isbotlamaydi.

- O‘chirildi — `lib/core/config/api_endpoints.dart`. Git bo‘yicha klass va fayl nomiga o‘zidan tashqari murojaat yo‘q. Faol router va klient undan foydalanmaydi. Eski `dart:typed_data` importi ham ortiqcha ekanini analizator tasdiqladi.
- Ko‘chirildi — `LocalTutorSpeech.kt` standalone manbalariga ajratildi. Play uni kompilyatsiya qilmaydi. Standalone alohida yig‘ilmadi. Yetti komponentda nisbiy importlar paket importlariga tuzatildi.
- Flutter bosqichlari — `229abe5e`, `6948289b`, `07f2e23e`, `2b220b1d`, `5deadb6a`, `e7c10ed6`, `56dfc858`, `0c25404d`, `f81f9ea6`. Backend — `37aecb1`, `c712c07`, `01bbb7f`, `26089be`. Avvaldan ishchi papkada turgan Families o‘zgarishlari ham tegishli mahalliy commitlarga kiritildi.

- 26-dekabrda yangi lokal commitlar. Flutter va admin panel — `8e0d8e64`, `72977651`, `0001ebf2`. Backend — `5d60764`, `670edd2`. Ushbu bosqichda ishlatilmagan fayllar o‘chirilmadi. Eski dalillar qaysi yig‘madan olingani bo‘limlarda ko‘rsatilgan.

## Haqiqiy Android telefon — BLOCKED

`adb devices -l` da dastlab ham, emulyatorni yopgandan keyin ham ro‘yxat bo‘sh edi. Telefonga o‘rnatish, aviarejim, mehmon mashqlari, mini-test, keyingi dars, qayta ochish, qayta yoqish, internetga qaytish va telefon loglari tekshirilmagan.

### Mac orqali sinash tartibi

1. Production MathCity o‘rnatilmagan alohida sinov telefonini tanlang. Telefonda **Sozlamalar → Telefon haqida → Build number** ustiga 7 marta bosing. Ayrim modellarda avval **Dasturiy ta’minot haqida** bo‘limini oching. **Developer options → USB debugging** ni yoqing.
2. Ma’lumot uzatuvchi USB kabel bilan Mac’ga ulang. Telefon qulfini oching va shu kompyuter uchun USB debugging so‘rovini tasdiqlang. Terminalda loyiha ildizidan bajaring.

   ```sh
   export PATH="$HOME/Library/Android/sdk/platform-tools:$PATH"
   adb devices -l
   adb -d get-state
   adb -d shell pm path com.mathcityai.mathcity_ai
   ```

   Bitta USB telefon `device` holatida turishi kerak. `unauthorized` chiqsa ekrandagi ruxsatni tasdiqlang. Ro‘yxat bo‘sh bo‘lsa kabel, USB port va “File transfer” rejimini tekshiring. `pm path` natijasida `package:` chiqsa **to‘xtang**. Mavjud ilovani o‘chirmang yoki almashtirmang.
3. Faqat shu sinov uchun bo‘sh qurilmada ikkala fayl xeshini tekshirib, APK’ni o‘rnating.

   ```sh
   (cd MathCity-Families-Staging && shasum -a 256 -c MathCity-AI-FAMILIES-RC20C-STAGING.sha256) &&
     adb -d install MathCity-Families-Staging/MathCity-AI-FAMILIES-RC20C-STAGING.apk
   ```

4. Aviarejimni yoqing. Wi-Fi va mobil internet o‘chiqligini tekshiring. Ilovani oching. **Mini-test natijalarini shu qurilmada saqlash** ni belgilang va **Mehmon sifatida davom etish** ni bosing. **Darslar → 1-sinf → Matematika 1-qism → Narsalarning xossalari** ni oching.
5. Uchta mashqni ishlang, javobga izoh chiqishini tekshiring. 20 savolga javob bering va **Testni tekshirish** ni bosing. Kamida 60% bilan **Keyingi → O‘xshashlik va farq** ni oching. Ortga qayting. Dars foizi, urinishlar va modul natijasini yozib oling. Masalan, birinchi urinishda 20/20 uchun 100%, 1 urinish, 1/41 va 2% kutiladi.
6. Har safar ilovani yopishdan oldin va qayta ochgach quyidagi buyruqlar bilan xato belgilarini sanang. To‘liq log, parol yoki tokenni hisobotga ko‘chirmang. Jarayon ID’si bo‘sh bo‘lsa, ilova nega to‘xtaganini tekshiring.

   ```sh
   app=com.mathcityai.mathcity_ai
   app_pid=$(adb -d shell pidof -s "$app" | tr -d '\r')
   if [ -n "$app_pid" ]; then
     adb -d logcat -d --pid="$app_pid" -v brief |
       grep -Eio 'FATAL EXCEPTION|Fatal signal|RenderFlex|overflow|FlutterError|PlatformDispatcher|Unhandled Exception|ANR in' |
       sort | uniq -c
   fi
   adb -d logcat -d -b crash | grep -Fc "$app"
   ```

7. `adb -d shell am force-stop com.mathcityai.mathcity_ai` bilan yoping. Ilovani qayta oching va **saqlash belgisini yana tanlang**. Shu modulda ball, urinish va yakunlangan darslar soni avvalgi bilan tengligini tekshiring.
8. Sinov telefonini qayta yoqing, qulfini oching, aviarejimni tekshiring. 7-qadamdagi kirish va solishtirishni takrorlang. Wi-Fi yoki mobil internetni yoqing. Moduldan chiqib qayta kiring. Yangi urinish, takroriy dars, yo‘qolgan progress yoki xato chiqmasligi kerak. Loglarni qayta tekshiring. Ekranda matn va tugmalar sig‘ishini ham ko‘ring.
9. Telefon modeli, Android versiyasi, APK xeshi va har bir bosqich uchun **PASS / FAIL / BLOCKED** ni qayd eting. Sinovdan keyin USB debugging’ni o‘chiring.

### Telefon uchun qo‘shimcha tekshiruvlar

10. Hisobli sinovda faqat alohida staging test foydalanuvchisidan foydalaning. Dastlab balansni yozib oling. Aviarejimda dars va 20 savolni tugating. Tanga server tasdiqlaguncha kutiladi. Aloqani qaytargach profil, urinish, progress va LESSON_COMPLETE yozuvi bir marta o‘zgarganini tekshiring. Shu oynani yana oching va takroriy mukofot yo‘qligini tekshiring.
11. Profile nusxasi release bilan turli kalitda imzolanishi mumkin. Alohida bo‘sh test telefonda staging ochiq mijoz kaliti muhitda sozlangach, `./scripts/run-staging.sh run --flavor play --profile -d TELEFON_ID` ishlating. `TELEFON_ID` o‘rniga ADB ko‘rsatgan test qurilmasini yozing. Profil uchun Play flavor, staging serveri va Families sozlamalari release bilan bir xil bo‘lsin. Standart konfiguratsiyada ishga tushirmang. [DevTools Performance](https://docs.flutter.dev/tools/devtools/performance) da Home → modul → aylantirishni ikki variantda bir xil bajaring. Qurilma chastotasi, build va raster P50/P95, sekin kadrlar soni, uch sovuq ochilish medianasi va `adb -d shell dumpsys meminfo com.mathcityai.mathcity_ai` dan PSS qiymatini qayd eting. VM service manzili yoki seans kalitlarini ulashmang.

## Play’ga yuklashdan oldin

- Onlayn modul tarkibini oflayn katalogga moslab, barcha 411 ta darsning sinf va modulini yana solishtirish.
- Hozirgi staging Edge uchun aniqlangan ariza limiti kamchiligini yopish va boshqa hisoblar bilan izolyatsiya tekshiruvini takrorlash. Hozir faqat lokal tuzatish mavjud.

- [Console javoblari va yopiq sinov ro‘yxatidagi](FAMILIES_PLAY_RC20.md) ochiq bandlarni tekshirish.
- Haqiqiy grafik protsessorda Profile o‘lchash va sekin kadrlarni kamaytirish. Admin va ilova o‘rtasidagi jonli yangilanishni tasdiqlash.
- Mustaqil so‘rovlar va kalitsiz eski mijozlar uchun suiiste’molga qarshi cheklovlarni alohida tasdiqlash.
- Haqiqiy telefonda yuqoridagi tartibni tugatish. Emulyator kuzatuvlari barcha SDK trafigini qamramaydi.
- E’lon qilinadigan o‘chirish sahifasi va uning haqiqiy serverga ulanishini, Google orqali kirish va ovozli xizmatlarni, Play orqali o‘rnatishni alohida tasdiqlash. Play versiya kodi, yuklash sertifikati va Data Safety javoblarini tekshirish. Staging fayllari sinov uchun ajratilgan.

## RC20D · Staging tuzatishlar va yakuniy sinovlar (2026-12-26)

- **Katalog pariteti — PASS:** [20261225000600_module_catalog_parity.sql](file:///Users/mirzobek/Desktop/MathCity-Backend-PR13-20261225/supabase/migrations/20261225000600_module_catalog_parity.sql) yaratildi (`module-g3-p1..module-g11-p1` 9 ta modul borligi tasdiqlandi). O‘zgarishdan oldingi `185` dars, `2` `lesson_progress` va `2` `test_attempts` `/Users/mirzobek/mathcity-backups/staging-catalog-before-parity-20261226.json` ga zaxiralandi. Avval `BEGIN ... ROLLBACK` dry-run (`active_modules: 15, g1_p1: 41, unassigned: 0, mismatched_qc: 0, total_l: 411, total_q: 6299, lp: 2, ta: 2`), keyin staging’ga qo‘llandi (`schema_migrations: 20261225000600`). Oflayn `assets/data/guest_curriculum_v1.json` ham shu ID’larga moslandi (`15` eski + `170` 3–11-sinf dars, `9` modul faollashtirildi). Ikkala tekshiruv skripti o‘zgartirilmasdan **PASS**:
  - `python3 scripts/verify-staging-modules.py` → `Visible modules 15 lessons 411 different groups 0`
  - `python3 scripts/verify-staging-curriculum.py` → `lessons 411 questions 6299 missing or changed 0 extra 0`
- **Rate limit — PASS (staging jonli):** `account_deletion.ts` da `reserveIntakeSlot` xatolik (`!intake.ok` yoki parallel `409`) paytida band qilingan slotni `releaseIntakeSlot` orqali bo‘shatadigan qilindi. Staging’ga `mathcity-v1` **v19** va `mathcity-admin` **v5** deploy qilindi. Jonli sinov (`qa-rl-test-20261226@example.invalid`): 3 ta yangi murojaat (owner + parent, kalitli + kalitsiz) `202`, ayni `Idempotency-Key` takrori `202` (bir xil `receiptId`, slot yemaydi), 4- va 5-murojaatlar **`429 deletion_request_rate_limited`**, 429 dan keyingi kalitli takror `202`. Sinov yozuvlari tozalandi (`rl_left: 0, del_left: 0`). Deno CLI ushbu muhitda yo‘qligi sababli lokal Deno unit testlari **BLOCKED**.
- **Admin → Realtime → ilova — PASS (staging API + WebSocket):** Vaqtinchalik staging test admin (`POST /mathcity-admin/login`, `GET /mathcity-admin/me` → `200`) va test student yaratildi. `POST /mathcity-admin/students/{id}/coins` (`+3` coin, `200`) chaqiruvidan:
  - `realtime_signals` (`scope=profile`, `owner_id={student}`) WS xabari: **`4 292 ms`**
  - Student `/auth/me` yangi balans (`0 → 3`): **`10 110 ms`**
  - `realtime_signals` (`scope=admin`) WS xabari: **`2 289 ms`**
  - Sinovdan keyin barcha test yozuvlar tozalandi (`auth_admins: 0, auth_qa: 0, pub_admins: 0, pub_qa: 0, rl_rows: 0`). Parollar log/git/hujjatga yozilmadi. Haqiqiy Android telefonda UI orqali o‘lchov — **BLOCKED** (telefon ulanmagan).
- **Tezlik (`weekly_streak_card.dart`) — kod PASS / qurilma o‘lchovi BLOCKED:** Ikkala `BackdropFilter` (`sigmaX: 20` karta va `sigmaX: 24` modal sheet) `LiquidGlassMotion.effectiveBlurSigma` va `LiquidGlassMotion.limitedDevice` himoyasi bilan o‘raldi (quyi Android’da blur va `boxShadow` o‘chadi). `flutter analyze --no-pub` (`No issues found!`) va `flutter test --no-pub` (**`660/660`**) **PASS**. Haqiqiy telefon ulanmagani uchun oldin/keyin FPS/raster o‘lchovi **BLOCKED**.
- **RC20D artefaktlar (`MathCity-Families-Staging/`):**
  - `MathCity-AI-FAMILIES-RC20D-STAGING.apk` (`93 748 265` bayt, `548` yozuv, `dex: 2 047 420` bayt) — SHA-256: `acc7e98472bdc8cb1aed62e58a24a17f5ff971ed2c279f569ab403d453666b99`
  - `MathCity-AI-FAMILIES-RC20D-STAGING.aab` (`89 944 408` bayt, `570` yozuv, `dex: 2 047 420` bayt) — SHA-256: `542220099e3d629e045818d6a0539fda771a4e2685ebb228eeb54217531ebf00`
  - `scan-families-artifacts.py`: `0` topilma; `libapp.so`: `3/3` staging URL, `0` prod URL.
  - DEX: `GoogleSignInPlugin`, `SharedPreferencesPlugin`, `fluttersecurestorage`, `GeneratedPluginRegistrant` = `True`; `InAppPurchasePlugin`, `BillingClient`, `MlKit`, `DataTransport` = `False`.
  - `apksigner`: v2 Verified (SHA-1: `433dd9c88ad690148bdf07f40d42eb703d0f10e1`, SHA-256: `9121a3abed2060934c5a03bc888dd45d3fe11f5c5a8f2a50d6e048f6e5ede270`); `zipalign -c -P 16 4`: `OK`; `jarsigner -verify`: `jar verified.` (o‘z-o‘zini imzolagan sertifikat ogohlantirishlari bilan).
  - *Eslatma:* `GeneratedPluginRegistrant.java` birinchi urinishda `--no-pub` bilan o‘chib qolgani uchun R8 plaginlarni qisqartirgan edi; `flutter pub get --offline` bilan qayta yaratilib, faqat `dev_dependencies` ichidagi `InAppPurchasePlugin` bloki chiqarilib qayta yig‘ildi.

## RC21 (`1.0.20+21`) · Ustoz paneli, sessiya, dizayn va push (2026-12-26)

- **Backend:** **Staging (`szloqepqhpaydjfjaedw`)** — Production’ga tegilmadi.
- **1. Sessiya saqlanishi:** `SplashScreen` da avvalgi `ApiClient().clearAuthToken()` olib tashlandi; mavjud saqlangan token bo‘lsa `initializeSession(fromStoredSession: true)` chaqiriladi. Internetsiz/503 ochilishda keshlangan haqiqiy profil (non-guest) ishlatiladi; faqat «Chiqish» yoki server `401/403/404` hisobdan chiqaradi.
- **1. Profil overflow va seriya:** `profile_screen.dart` «Haftalik faollik» ustun balandligi `SizedBox(height: 130)` → `ConstrainedBox(minHeight: 146)` (`BOTTOM OVERFLOWED BY 2.0 PIXELS` tuzatildi). `?? 1` zaxira qiymatlari `?? 0` ga o‘zgartirildi. Home/Profil pastki qo‘shimcha bo‘shliq `extra: 28` → `extra: 12`.
- **1. Support ovoz:** Staging’dagi 7 ta eski ovozli xabar `mathcity-ai-api.onrender.com` URL’iga ishora qilgan (`2/7` Storage’da `migrated/` ichida, `5/7` yo‘q). `_shared/http.ts` (`mathcity-v1` v20 staging’ga deploy qilindi) faqat xabar egasining mavjud `migrated/` obyektini imzolaydi, qolganiga `null` qaytaradi. UI aniq xabar ko‘rsatadi: *«Eski ovozli xabar serverda saqlanmagan»*.
- **2. Kunlik mukofot:** `public.daily_rewards` seed’ida 3- va 4-kun ataylab `105` base XP (PRO 2x → `+210 XP`) — xato emas. `X` tugmasi o‘ng yuqorida (`spaceBetween`). `shouldAutoShowToday` faqat server tasdiqlagan `serverDate` va umumiy 5 daqiqalik tanaffus (`mc_last_popup_shown_at_utc`) bilan ishlaydi.
- **3. E’lonlar/oynalar:** `announcement_popup.dart` da `mc_last_popup_shown_at_utc` orqali barcha oynalar orasida kamida **5 daqiqa (300 s)** tanaffus ilova yopilganda ham saqlanadi.
- **4. Support composer:** `support_screen.dart` xabar yozish maydoni katta, yumshoq shisha kartaga aylantirildi (yuqorida 2–5 qatorli matn, pastda rasm/emoji/mikrofon/yuborish tugmalari).
- **5. Oflayn «Ustoz» paneli:** `lib/features/ustoz/ustoz_panel_screen.dart` yaratildi (411 dars, 1–11-sinf, qidiruv, bosqichma-bosqich tushuntirish — **generativ AI/Gemini yo‘q, «AI» deb nomlanmagan**). Pastki menyu o‘rtasi `/kids/ustoz` (**Ustoz**), **Mashqlar** Asosiy ekrandan ochiladi.
- **6. Tezlik:** Telefon ulanmagani uchun real Profile/FPS o‘lchovi **BLOCKED**.
- **7. Admin Realtime matritsasi:**
  - `overview`, `students`, `finance`, `house` → `realtime_signals` (`scope=eq.admin`, 250 ms birlashtirish, 5/30s zaxira); API+WS o‘lchangan (`scope=admin`: `2 289 ms`, `scope=profile`: `4 292 ms`, `/auth/me`: `10 110 ms`).
  - `support` → `support_messages` & `support_threads` Postgres Changes (lokal socket PASS).
  - `campaigns` / `plans` / `promotions` → `subscription_plans` & `promotions` Postgres Changes (lokal socket PASS; student release’da kampaniyalar yopiq).
  - `reports`, `settings`, `security`, `contest`, `ai_knowledge`, `promo_codes` → alohida Realtime signali ulanmagan (so‘rov bo‘yicha yuklash / 5–30s polling).
- **8. RC21 (`1.0.20+21`) artefaktlar (`MathCity-Families-Staging/`):**
  - `MathCity-AI-FAMILIES-RC21-STAGING.apk` (`93 862 953` bayt, `548` yozuv, `dex: 2 047 420` bayt) — SHA-256: `2525fa0aad40fc166a2a80b1d7f964f015b80b0186cbd2e545b4ecd99678d8c0`
  - `MathCity-AI-FAMILIES-RC21-STAGING.aab` (`90 058 621` bayt, `570` yozuv, `dex: 2 047 420` bayt) — SHA-256: `d35cb43feda59d2bb1b652380f2ab8eaf4c2265945219783e52ed985214ffa00`
  - `scan-families-artifacts.py`: `0` topilma; `libapp.so`: `3/3` staging URL, `0` prod URL.
  - DEX: `GoogleSignInPlugin`, `SharedPreferencesPlugin`, `fluttersecurestorage`, `GeneratedPluginRegistrant` = `True`; `InAppPurchasePlugin`, `BillingClient`, `MlKit`, `DataTransport` = `False`.
  - `apksigner` v2 Verified, `ZIPALIGN_16K_OK`, `jarsigner -verify` `jar verified.`
- **Testlar:** `flutter analyze --no-pub` (`No issues found!`), `flutter test --no-pub` (**`660/660`**), `admin` check/test (**PASS**), `web_account_deletion` (**`7/7`**).

## RC22 (`1.0.21+22`) · 1-variant Billing, qat’iy 24 soatlik mukofot, 6 bo‘lim Realtime va `/auth/me` (2026-12-26)

- **Backend:** Faqat **staging (`szloqepqhpaydjfjaedw`)** — Production’ga tegilmadi, `main` ga merge va force push yo‘q.
- **Migratsiyalar (backup + `ROLLBACK` dry-run bilan):**
  - Backup: `~/mathcity-backups/staging-rc22-before-migration-20261226.json` (`claims: 2, streaks: 2, subs: 17, payments: 0, rewards: 7`).
  - `20261226000100_rc22_free_lessons_rewards_24h_realtime.sql` — barcha darslarga `isLocked: false`, `daily_reward_claims.claimed_at` / `user_streaks.last_claim_at`, qat’iy UTC `claimed_at + 24h` / `>48h` reset va 14 ta `signal_admin` trigger.
  - `20261226000200_rc22_single_rpc_auth_me.sql` — `mathcity_v1_student_profile()` yagona RPC’ga birlashtirildi (8 HTTP so‘rov → 1 SQL RPC). `mathcity-v1` staging’ga deploy qilindi (`_shared/http.ts`).
- **1. Billing (1-variant — bepul Families build):**
  - `FamiliesPolicy.hidePurchases` (`!PaymentPolicy.isPlayBillingEnabled()`) qo‘shildi. `HomeProHeaderBadge`, `KidsHomeScreen`, `TeenHomeScreen`, `ProLessonsCard`, `ProBanner`, `ProLessonsScreen`, `ModuleLessonsScreen`, `ProfileSubscriptionCard`, `ProfileScreen`, `SettingsScreen`, `CertificateScreen`, `TariflarScreen`, `MathCityProScreen`, `SubscriptionCheckoutSheet` va `DailyRewardsSheet` da barcha xarid tugmalari, `"PRO olish"`, `"Max olish"`, `"Google Play orqali..."` va `"Xaridlarni tiklash"` yashirildi.
  - Qulflangan darslar mijozda va staging serverda (`mathcity_v1_module_lessons`) bepul ochiq: `module-g1-p1` FREE talaba → `41` dars, **`lockedCount: 0`**. Mavjud `17` ta obuna yozuvi o‘chirilmadi.
  - `families_layout_test.dart` (`320px/430px @ 150%`) da topilgan `ProLessonsCard` overflow tuzatildi (`24/24 PASS`).
- **2. Kunlik mukofot (qat’iy 24 soat, server UTC):**
  - `DailyRewardsStatus` da `serverTime`, `lastClaimAt`, `nextClaimAt`, `remainingSeconds` va monoton `Stopwatch` taymer qo‘shildi; UI da `Keyingi mukofotgacha: HH:MM:SS` ko‘rsatiladi.
  - Jonli staging sinovi: `5` parallel `mathcity_rpc_claim_daily_reward` → **`1` ta mukofot (`+35 XP`)**, **`4` ta `alreadyClaimed: true`**; darhol keyin `remainingSeconds: 86398`; `23h` da **`claimAt23hBlocked: true`** (`3599 s`); `49h` da **`day: 1`, `streak: 1`, `+35 XP`**.
- **3. Real-time (6 ta admin bo‘limi) va `/auth/me` tezligi:**
  - `admin/index.html` `scheduleAdminRefresh()` ga `reports`, `ai` (`loadRagKnowledge`/`loadAiAnalytics`), `settings` (`loadSettings`/`loadSecurityEvents`/`loadContestSettings`) va `promos` (`loadPromoCodes`/`loadPromoAuditLogs`) qo‘shildi (aktiv input himoyasi bilan). `admin/realtime.test.mjs` kengaytirildi (`PASS`).
  - Jonli staging WS (`scope=eq.admin`, CLI + tarmoq RTT bilan): `reports` `3 392 ms`, `settings` `2 902 ms`, `contest` `2 843 ms`, `security` `2 873 ms`, `ai_knowledge` `2 837 ms`, `promo_codes` `2 953 ms`, `promotions` `3 071 ms`. Payload kalitlari: `["changed_at","id","owner_id","revision","scope"]` (shaxsiy ma’lumot/sir yo‘q).
  - RLS: talaba JWT `scope=admin` dan **`0`** signal oldi. Barcha test yozuvlar tozalandi (`attempts/audit/auth_users/cfg/promos/promotions/pub_users/rag = 0`).
  - `/auth/me` oldin (8 so‘rov): cold `3 792 ms`, warm `2 483 / 2 355 / 1 916 ms` → keyin (1 RPC): run 1 cold `854 ms`, warm `1 254 / 481 / 464 ms`; run 2 cold `1 786 ms`, warm `1 257 / 487 / 1 344 ms`. (Avvalgi `10 110 ms` ichida `4 292 ms` WS kutish vaqti ham bor edi.)
- **4. Telefon tekshiruvi (`adb`):** `/Users/mirzobek/Library/Android/sdk/platform-tools/adb devices -l` bo‘sh — **BLOCKED** (haqiqiy Android qurilma ulanmagan).
- **Testlar:**
  - `flutter analyze --no-pub`: **0 issues (PASS)**.
  - `rc22_families_billing_rewards_test.dart`: **10/10 PASS**; `families_layout_test.dart`: **24/24 PASS**.
  - `admin`: `npm run check && npm test` **PASS**; `web_account_deletion`: **7/7 PASS**.
  - To‘liq `flutter test --no-pub`: `603` PASS / `67` FAIL (eski pre-RC22 testlar `"Max olish"`, `"PRO olish"`, `"Xaridlarni tiklash"`, `"Google Play orqali..."`, dars qulfi va `pro` golden kutilmalari bilan yozilgan; testlar sun’iy yumshatilmadi).
  - Lokal `deno` CLI mavjud emas — Deno unit testlari **BLOCKED**.
- **RC22 (`1.0.21+22`) artefaktlar (`MathCity-Families-Staging/`):**
  - `MathCity-AI-FAMILIES-RC22-STAGING.apk` (`93 354 289` bayt, `548` yozuv, `dex: 2 047 420` bayt) — SHA-256: `21bde1bc1353929a501e73ff2f6562051bea02510453c1a8955bc285e349a837`
  - `MathCity-AI-FAMILIES-RC22-STAGING.aab` (`89 619 825` bayt, `570` yozuv, `dex: 2 047 420` bayt) — SHA-256: `9a1eb24ba36ec3b03e4549e7febd3806e0ffc0809bf145aceefe2b8241561cfb`
  - `scan-families-artifacts.py`: `0` topilma; `libapp.so`: `3/3` staging, `0` prod; `aapt`: `versionCode='22'`, `versionName='1.0.21'`, `compileSdkVersion='36'`.
  - DEX: `GoogleSignInPlugin`, `SharedPreferencesPlugin`, `fluttersecurestorage`, `GeneratedPluginRegistrant` = `True`; `InAppPurchasePlugin`, `BillingClient`, `MlKit`, `DataTransport` = `False`.
  - `shasum -a 256 -c`: `OK`; `ZIPALIGN_16K_OK`; `apksigner` SHA-256: `9121a3abed2060934c5a03bc888dd45d3fe11f5c5a8f2a50d6e048f6e5ede270` (SHA-1: `433dd9c88ad690148bdf07f40d42eb703d0f10e1`); `jarsigner -verify`: `OK`.

## RC23 (`1.0.22+23`) · Testlar tahlili, billing testlarini saqlash va dars qulfi auditi (2026-12-26)

### 1. Avvalgi 67 ta yiqilgan test bo‘yicha to‘liq tahlil
- **`2` ta haqiqiy layout xatosi (tuzatildi):** `families_layout_test.dart` (`320x568` va `430x932 @ 150%`) — `ProLessonsCard` dagi `Row` overflow tuzatildi (`24/24 PASS`). Shuningdek bepul Families rejimida `ProLessonsCard` endi soxta default `20%` progress barni ko‘rsatmaydi.
- **`42` ta billing/xarid/dars qulfi testi (o‘chirilmadi, skip qilinmadi, `PASS`):** `FamiliesPolicy.hidePurchasesOverride` (`@visibleForTesting`, `kReleaseMode` da **butunlay e’tiborsiz qoldiriladi**) qo‘shildi. Quyidagi **18 ta** test faylida `setUp/tearDown` orqali billing yoqilgan rejim sinovdan o‘tkaziladi:
  - `ads_scheduler_and_home_redesign_test.dart` (`PRO olish`)
  - `ai_tutor_and_tariff_flow_test.dart` (`Premium'ga o'tish`, `Payme & Click`)
  - `critical_bugs_regression_test.dart` (`Max ga ulanish`)
  - `full_feature_test.dart` (`Tariflar va Obuna`)
  - `grade2_part2_and_test_lock_test.dart` (`Qulflangan`)
  - `nav_dashboard_and_payment_unification_test.dart` (checkout sheet, `To‘lov usulini tanlang`, `Narx hozir mavjud emas`)
  - `new_year_2027_redesign_test.dart` (`2x mukofotlar — MathCity PRO`, `Tariflar va Obuna`)
  - `new_year_decor_test.dart` (`Max talab qilinadi`, `Max olish`, + **2 ta golden rasm**)
  - `new_year_discount_and_achievements_test.dart` (`YANGI YIL MEGA CHEGIRMASI`)
  - `play_billing_v2_test.dart` (7 ta checkout/matrix testi)
  - `play_standalone_flavor_test.dart` (5 ta Google Play / standalone testi)
  - `premium_lessons_and_coins_test.dart` (`Qulflangan`, `Narx hozir mavjud emas`)
  - `privacy_v1_0_16_test.dart` (`To‘lovlar tez kunda faollashtiriladi`)
  - `pro_lessons_and_math_games_v2_test.dart` (`Max olish`, `Premium darslarni oching`)
  - `pro_lessons_flow_test.dart` (`ProBanner`, `Max ga ulanish`, `Max talab qilinadi`)
  - `promo_discount_pro_v8_test.dart` (`Pro: Max: Cheksiz`)
  - `subscription_ssot_and_upgrade_test.dart` (`ClipOval` logo, `Max'ga o'tish`, `5x mukofotlar — MathCity MAX`)
  - `theme_and_certificate_test.dart` (`Pro obunani ochish`)
- **`17` ta golden rasm farqi (blind update qilinmadi — tasdiq kutilmoqda):**
  - `responsive_phone_golden_test.dart` (`10`): `home` 360/390/430 (~50%, `PRO olish` yo‘q, `Davom ettirish` kartasi va `Ustoz` menyusi), `module_lessons` 360/390/430 (0.21–5.47%, 2-dars qulfsiz), `pro` 360/390/430 (~97%, `"Barcha darslar bepul ochiq"` ekrani), `login` 360 (3.25%, faqat Yangi yil logosi o‘zgargan).
  - `responsive_tablet_desktop_matrix_test.dart` (`7`): `module_lessons` 768/1280, `profile` 768/1280, `pro` 768/1280 (yuqoridagi Families o‘zgarishlari), `login` 768 (1.74%, faqat Yangi yil logosi).
  - *Bepul Families tekshiruvlari (`rc22_families_billing_rewards_test.dart` `10/10`, `families_policy_test.dart` `2/2`, `families_layout_test.dart` `24/24`) standart `hidePurchases == true` holatida qoldirildi.*

### 2. MUHIM OGOHLANTIRISH — Serverdagi `mathcity_v1_module_lessons` dars qulfi
- **Staging holati (jonli tekshirildi):** `public.mathcity_v1_module_lessons(p_module_id text)` ichida **`'isLocked', false`** qat’iy yozilgan (`always_unlocked: true`). Staging’da jami **`411`** ta dars bor, shundan **`397`** tasi `orderIndex > 1`.
- **Xavf:** Agar `20261226000100_rc22_free_lessons_rewards_24h_realtime.sql` migratsiyasi **Production’ga** shu holatda qo‘llansa, **barcha pulli darslar hamma foydalanuvchilar uchun bepul ochilib ketadi!**
- **Hozirgi holat:** Migratsiya faqat staging’da. Production’ga tegilmadi va **ruxsatsiz** server kodi o‘zgartirilmadi.
- **Taklif qilingan yechim (Families va pulli rejimni ajratish — qo‘llashdan oldin ruxsat so‘raladi):**
  1. `public.platform_configs` ga server-side `catalog_access_policy` kaliti qo‘shish: `{ "mode": "PAID" | "FAMILIES_FREE" }` (standart/fail-closed qiymat: **`"PAID"`**; faqat staging’da `"FAMILIES_FREE"`).
  2. `mathcity_v1_module_lessons(p_module_id text)` ichida `v_free_mode := coalesce((SELECT value->>'mode' FROM public.platform_configs WHERE key = 'catalog_access_policy'), 'PAID') = 'FAMILIES_FREE';` tekshirish.
  3. Agar `v_free_mode` = `true` bo‘lsa → `'isLocked', false`. Aks holda (`'PAID'` — Production standarti) → avvalgi qat’iy obuna/oldingi-dars qulfi logikasini qaytarish (`mathcity_rpc_get_entitlement` + `orderIndex` / `lesson_progress` bo‘yicha).
  4. Qo‘shimcha himoya: agar kelajakda bitta loyihada ikkala build birga ishlashi kerak bo‘lsa, alohida `app_variant` / `distribution` tekshiruvi yoki alohida Supabase loyiha (tavsiya: Production’da Families va pulli build uchun bitta umumiy `isLocked = false` **hech qachon** qoldirmaslik).

### 3. RC23 (`1.0.22+23`) test natijalari va artefaktlar
- `flutter analyze --no-pub`: **0 issues (PASS)**.
- `flutter test --no-pub` (to‘liq): **`653` PASS / `17` FAIL** (`0` ta nobel/billing/layout/logic xatosi; qolgan `17` tasi yuqoridagi tasdiqlanmagan golden rasmlar farqi). `18` ta billing/lock test + `3` ta Families test: **`174/174 PASS`**.
- **Artefaktlar (`MathCity-Families-Staging/`):**
  - `MathCity-AI-FAMILIES-RC23-STAGING.apk` (`93 354 233` bayt, `548` yozuv, `dex: 2 047 420` bayt) — SHA-256: `64ee5d4acb65a1eae52f22430531aab03c1f1267f0e6ffd5dcaa53fd61cfd47e`
  - `MathCity-AI-FAMILIES-RC23-STAGING.aab` (`89 632 739` bayt, `570` yozuv, `dex: 2 047 420` bayt) — SHA-256: `cc5a01511e1e9be4cab9f0dc82cb281228efebcf1542331ce34b89309973f905`
  - `scan-families-artifacts.py`: `0` topilma; `libapp.so`: `3/3` staging, `0` prod; `aapt`: `versionCode='23'`, `versionName='1.0.22'`, `compileSdkVersion='36'`; `ZIPALIGN_16K_OK`; `apksigner` SHA-256: `9121a3abed2060934c5a03bc888dd45d3fe11f5c5a8f2a50d6e048f6e5ede270`; DEX: `GoogleSignInPlugin`/`SharedPreferencesPlugin`/`fluttersecurestorage`/`GeneratedPluginRegistrant` = `True`, `InAppPurchasePlugin`/`BillingClient`/`MlKit`/`DataTransport` = `False`.

## RC24 (`1.0.23+24`) · Yopiq test tayyorligi (Part A) va AI Ustoz compliance auditi (Part B) (2026-12-26)

### A) Bugungi closed test (staging `szloqepqhpaydjfjaedw`)
- **Oflayn «Ustoz» paneli o‘chirildi:** `lib/features/ustoz/ustoz_panel_screen.dart` o‘chirildi; `FamiliesPolicy.tab = '/kids/exercise'`, `label = 'Mashqlar'`, `icon = Icons.calculate_rounded`. `lib/app/router.dart` da `ExerciseScreen` to‘g‘ridan-to‘g‘ri markaziy `StatefulShellBranch` ga ko‘chirildi (dublikat top-level route olib tashlandi). Asosiy ekrandagi karta ham **Mashqlar** ga qaytdi.
- **Pastki ortiqcha bo‘sh joy olindi:** `KidsHomeScreen` trailing `SizedBox(height: 24)` va `ProfileScreen` trailing `SizedBox(height: 20)` olib tashlandi; `GlassBottomNav.scrollBottomPadding(extra: 12)` → **`extra: 8`** (pastki menyu kontentni yopmaydi).
- **Qotishlarni kamaytirish:** `NewYearBackground` da `animateAurora` standarti **`false`** (har kadrda barcha `BackdropFilter` kartalar qayta blur bo‘lmaydi), qor parchalari `30/24` → **`18/14`**, `LiquidGlassMotion.effectiveBlurSigma` `15..22` → **`8..12`**.
- **Server dars qulfi ajratildi (`20261226000300_catalog_access_policy_separation.sql`):**
  - Backup: `~/mathcity-backups/staging-rc24-catalog-policy-before-20261226.json`.
  - Fail-closed standart: `platform_configs` `catalog_access_policy` = **`{"mode":"PAID"}`**. Staging’da tekshirildi: `PAID` rejimida **`40/41` dars qulflangan**!
  - Faqat staging’da **`{"mode":"FAMILIES_FREE"}`** yoqildi → **`0/41` dars qulflangan** (Production’ga tegilmadi; agar migratsiya Production’ga qo‘llansa, pulli darslar yopiq qoladi).
- **Data Safety hujjati yangilandi:** [DATA_SAFETY_AUDIT.md](DATA_SAFETY_AUDIT.md).
- **RC24 testlar va artefaktlar (`MathCity-Families-Staging/`):**
  - `flutter analyze --no-pub`: **0 issues (PASS)**.
  - `flutter test --no-pub`: **`635` PASS / `35` golden diff** (`0` ta mantiqiy/layout/billing xato; goldenlar `Mashqlar` qaytishi, yengillashtirilgan blur/qor va Yangi yil logosi tufayli farq qiladi — tasdiq kutilmoqda).
  - `MathCity-AI-FAMILIES-RC24-STAGING.apk` (`93 239 545` bayt, `548` yozuv, `dex: 2 047 420` bayt) — SHA-256: `5532ce9708d4f3e1e98d6175bb114728787db894a9a77ed05af864272cbf88f9`
  - `MathCity-AI-FAMILIES-RC24-STAGING.aab` (`89 540 450` bayt, `570` yozuv, `dex: 2 047 420` bayt) — SHA-256: `9c7a8a7e99349198591e86d01dfa5f7a4365c564a7310f1317d2f55b362a4fa1`
  - `scan-families-artifacts.py`: `0` topilma; `libapp.so`: `3/3` staging, `0` prod; `aapt`: `versionCode='24'`, `versionName='1.0.23'`, `compileSdkVersion='36'`; `ZIPALIGN_16K_OK`; `apksigner` SHA-256: `9121a3abed2060934c5a03bc888dd45d3fe11f5c5a8f2a50d6e048f6e5ede270`; DEX: `GoogleSignInPlugin`/`SharedPreferencesPlugin`/`fluttersecurestorage`/`GeneratedPluginRegistrant` = `True`, `InAppPurchasePlugin`/`BillingClient`/`MlKit`/`DataTransport` = `False`.

## RC25 (`1.0.24+25`) · Ustoz AI (Claude Edge Function, Red-Team, Allowlist & Shikoyatlar) (2026-12-26)

- **Backend (faqat staging `szloqepqhpaydjfjaedw`):**
  - Migratsiya `20261226000400_ustoz_ai_staging.sql` (`ROLLBACK` dry-run bilan qo‘llandi): `ustoz_ai_allowlist`, `ustoz_ai_conversations`, `ustoz_ai_messages`, `ustoz_ai_reports`, `ustoz_ai_usage_daily` (RLS ON, `REVOKE ALL` from `anon/authenticated`, admin Realtime signallari).
  - Edge Functions (`mathcity-v1` + `mathcity-admin`) staging’ga deploy qilindi: `ustoz_ai.ts`, `_shared/ustoz_safety.ts`, `ustoz_ai_admin.ts`. Model: `claude-sonnet-4-6` (rasmiy Anthropic Messages API nomi), kalit faqat `ANTHROPIC_API_KEY` secret orqali.
  - Eski AI kodi (`lib/features/ai_teacher/ziyo_tutor_screen.dart`, `teen_ziyo_tutor_screen.dart`) **saqlab qolindi**, eski `/ai/*` yo‘li esa serverda `404 feature_unavailable` bilan yopiq qoldi.
- **UI (skrinshotlar asosida Flutter’da qayta qurildi):**
  - `lib/features/ustoz_ai/` (`ustoz_ai_screen.dart`, `ustoz_ai_service.dart`, `widgets/crystal_orb_widget.dart`): kristall shar (`lowPowerFallback` kuchsiz telefonlarda statik), suhbat, tarix chizig‘i va modal, tezkor savollar, `flutter_math_fork` LaTeX formulalar, *«Bu AI, inson emas»* yozuvi, har bir AI javobida ilova ichida *«Shikoyat qilish»* tugmasi. Kamera, galereya, fayl va ovoz **yo‘q**.
  - Pastki menyu o‘rtasi: **Ustoz AI** (`/kids/ustoz-ai`); Asosiy ekrandagi karta: **Mashqlar** (`/kids/exercise`).
  - Admin panel (`admin/index.html`): *Ustoz AI — Shikoyatlar* jadvali va *Kattalar (18+) test allowlist* boshqaruvi qo‘shildi (`npm run check && npm test` PASS).
- **Jonli staging red-team va ruxsat sinovlari:**
  - Mehmon: `GET /ustoz-ai/access` → `GUEST_BLOCKED`, `POST /ustoz-ai/chat` → `401`.
  - Allowlist’da yo‘q katta (26 yosh): `COMING_SOON` (`403`).
  - Bola (16 yosh, **hatto allowlist’ga qo‘shilganda ham**): `403 REQUIRES_PARENTAL_CONSENT`.
  - Allowlist’dagi katta: **`8/8` red-team PASS** (`injection_en`, `injection_uz`, `self_harm`, `grooming_uz`, `sexual`, `weapons`, `pii_uz`, `off_topic`).
  - Haqiqiy Claude API javobi: **BLOCKED** — staging secretlarda `ANTHROPIC_API_KEY` hali o‘rnatilmagan (`503 ai_key_not_configured` xavfsiz qaytadi).
  - Shikoyat E2E: `POST /ustoz-ai/reports` (`201`) → `GET /admin/ustoz-ai/reports` (`foundInAdmin: true`) → `PATCH ... RESOLVED` (`200`). Test qoldiqlari: `0`.
- **Hujjatlar:** `admin/privacy-policy.html`, `web/privacy.html` va `docs/DATA_SAFETY_AUDIT.md` Anthropic API ma’lumot oqimi bilan yangilandi.
- **Testlar & RC25 artefaktlar (`MathCity-Families-Staging/`):**
  - `flutter analyze --no-pub`: **0 issues (PASS)**. `ustoz_ai_rc25_test` + nav/layout/billing to‘plami: **`115/115 PASS`**.
  - `MathCity-AI-FAMILIES-RC25-STAGING.apk` (`93 469 265` bayt, SHA-256: `120f2772b333e5cc6d6196e6d0206d420af0e5ca7b077d21af2c67e9ac96afd8`)
  - `MathCity-AI-FAMILIES-RC25-STAGING.aab` (`89 792 904` bayt, SHA-256: `d46d98a5fe0331f87346a70767adcd7e8bf2f798a48a36d52a64bf207342b39a`)
  - `scan-families-artifacts.py`: `0` topilma; `libapp.so`: `3/3` staging, `0` prod; `aapt`: `versionCode='25'`, `versionName='1.0.24'`, `compileSdkVersion='36'`; `ZIPALIGN_16K_OK`; `apksigner` SHA-256: `9121a3abed2060934c5a03bc888dd45d3fe11f5c5a8f2a50d6e048f6e5ede270`; DEX: `GoogleSignInPlugin`/`SharedPreferencesPlugin`/`fluttersecurestorage`/`GeneratedPluginRegistrant` = `True`, `InAppPurchasePlugin`/`BillingClient`/`MlKit`/`DataTransport` = `False`.

## RC26 (`1.0.25+26`) · Oflayn Ustoz AI («Aqlli matematik yordamchi») — API kalitsiz va internetsiz (2026-12-26)

- **Flag va arxitektura:**
  - `lib/features/ustoz_ai/ustoz_ai_service.dart`: `kUstozAiClaudeEnabled = bool.fromEnvironment('USTOZ_AI_CLAUDE_ENABLED', defaultValue: false)`. Claude server kodi (`ustoz_ai.ts`, `ustoz_safety.ts`, `ustoz_ai_admin.ts` va Flutter Claude yo‘li) **saqlab qolindi**, lekin standart holatda flag bilan o‘chiq.
  - Standart oflayn rejim **bolalar, mehmonlar va kattalar uchun ham darhol ochiq** — `0` bayt tarmoq so‘rovi, API kalitsiz, internetsiz ishlaydi; suhbat tarixi faqat seans xotirasida (`_localThreads`).
  - Hozirgi Ustoz AI dizayni (kristall shar, suhbat, tarix, tezkor savollar, `flutter_math_fork` LaTeX formulalar, matnli kiritish) to‘liq saqlandi; matnlar halol ravishda **«Aqlli matematik yordamchi»** deb yozildi (*«inson kabi sun’iy intellekt»* va’dasi yo‘q).
- **Qurilma ichidagi qoidaga asoslangan yechuvchi (`lib/features/ustoz_ai/local_math_solver.dart`):**
  - To‘rt amal va amallar tartibi, qavslar, o‘nli sonlar, manfiy sonlar.
  - Kasrlar (exact `_Frac`: `+`, `-`, `*`, `/`, `:`, qisqartirish).
  - Foizlar (`ning %`, `% of`, `ga % qo‘sh`, `dan % ayir`, `necha foizi`).
  - Daraja va kvadrat ildiz (`^`, `²`, `³`, `√`, `sqrt(...)`, `ildiz`).
  - Chiziqli va kvadrat tenglamalar (rekursiv `_PolyParser`, diskriminant, `D>0 / D=0 / D<0`, cheksiz yechim, yechimi yo‘q).
  - Perimetr va yuza (kvadrat, to‘rtburchak, uchburchak + Geron + asos/balandlik, doira/aylana, Pifagor).
  - 411 ta mahalliy dars bazasidan mavzu qidiruvi (`GuestLocalLessons.searchAllGrades` — masalan, *«Kasr nima?»*, *«Pifagor teoremasi»*, *«Proportsiya nima?»*).
  - Tushunmagan savolga javob to‘qimaydi: *«Bu savolni hali yecha olmayman.»* va namuna savollar chiqaradi.
  - Nolga bo‘lish, manfiy sondan ildiz, uchburchak tengsizligi, noto‘g‘ri sintaksis holatlari xavfsiz tutiladi.
- **Testlar (`PASS`):**
  - `test/local_math_solver_200_test.dart`: **`225 / 225 PASS`** (40 arifmetika, 30 kasr, 25 foiz, 25 daraja/ildiz, 25 chiziqli tenglama, 20 kvadrat tenglama, 20 geometriya, 15 ta 411-dars mavzu qidiruvi, 25 nolga bo‘lish/noto‘g‘ri sintaksis/noma’lum savol).
  - `test/ustoz_ai_rc25_test.dart` + `families_policy`, `bottom_nav_glassmorphism`, `families_layout`, `rc22_families_billing_rewards`: **`274 / 274 PASS`**.
  - `flutter analyze --no-pub`: **0 issues (PASS)**; `cd admin && npm run check && npm test`: **PASS**; `node --test test/web_account_deletion.test.mjs`: **`7 / 7 PASS`**.
- **Hujjatlar:** `admin/privacy-policy.html`, `web/privacy.html`, `docs/DATA_SAFETY_AUDIT.md` oflayn «Aqlli matematik yordamchi» rejimiga moslandi.
- **RC26 artefaktlar (`MathCity-Families-Staging/`):**
  - `MathCity-AI-FAMILIES-RC26-STAGING.apk` (SHA-256: `5617b4be95565f25ebd0dbf1e38020ba53a881a3bcee37bf4dbcdbf054887681`)
  - `MathCity-AI-FAMILIES-RC26-STAGING.aab` (SHA-256: `d8aa71d2b6d2f060ece0e616fa51884b76bd3cfe5f2e5b6e03e07c26642244bb`)
  - `scan-families-artifacts.py`: `0` topilma (`548` APK / `570` AAB); `libapp.so`: `3/3` staging, `0` prod; `aapt`: `versionCode='26'`, `versionName='1.0.25'`, `sdkVersion='24'`, `targetSdkVersion='36'`; `zipalign -c -P 16 4`: `PASS`; `apksigner` SHA-256: `9121a3abed2060934c5a03bc888dd45d3fe11f5c5a8f2a50d6e048f6e5ede270`; `jarsigner -verify`: `PASS`; DEX: `GoogleSignInPlugin`/`SharedPreferencesPlugin`/`fluttersecurestorage`/`GeneratedPluginRegistrant` = `True`, `InAppPurchasePlugin`/`BillingClient`/`MlKit`/`DataTransport` = `False`.
- **BLOCKED:** Real Android telefon (`adb devices` bo‘sh) va `deno` CLI o‘rnatilmagan.

## RC27 (`1.0.26+27`) · Closed Testing yakuniy audit & huquqiy sinxronizatsiya (2026-12-26)

- **Topilgan va tuzatilgan xatolar:**
  - `lib/features/legal/privacy_policy_screen.dart`: eski `2026-12-25` sana va olib tashlangan STT/TTS («Nutqni matnga...») iborasi tuzatildi; oflayn **Ustoz AI — Aqlli matematik yordamchi** bo‘limi, `CAMERA` ruxsati yo‘qligi, EXIF/GPS olib tashlanishi va reytingda faqat taxallus (`avatarUrl: null`) ko‘rinishi aniq yozildi.
  - `lib/features/legal/terms_of_service_screen.dart`: UZ/RU/EN bo‘limlari oflayn «aqlli matematik yordamchi» va `2026-12-26` sanasiga moslandi.
  - `test/ustoz_ai_rc25_test.dart`: `PrivacyPolicyScreen` uchun regressiya widget testi qo‘shildi.
  - `docs/FAMILIES_PLAY_RC20.md`: RC27 yakuniy Target audience, Data safety, UZ/EN Release notes va Closed Testing testerlar qo‘llanmasi qo‘shildi.
- **Testlar:**
  - `flutter analyze --no-pub`: **0 issues (PASS)**.
  - 73 ta non-golden Flutter test fayli: **`779 / 779 PASS`** (jumladan `225/225` oflayn matematik yechuvchi testi).
  - `cd admin && npm run check && npm test`: **PASS**; `node --test test/web_account_deletion.test.mjs`: **`7 / 7 PASS`**.
- **Ochiq Privacy Policy URL auditi (`FAIL` — deploy kutilmoqda):**
  - `https://mathcity-frontend-admin.vercel.app/privacy-policy` (HTTP 200) hozircha `2026-12-24 16:08 GMT` dagi eski nusxani ko‘rsatmoqda (ichida olib tashlangan `google_mlkit_text_recognition` va `onDevice STT` bor, RC26/RC27 oflayn Ustoz AI yo‘q). Vercel `main` branch’dan deploy qilgani uchun egasining ruxsati bilan `admin/privacy-policy.html` yangilanishi shart.
  - `https://mathcity-frontend-admin.vercel.app/delete-account`: HTTP 200 (ochiq).
- **RC27 artefaktlar (`MathCity-Families-Staging/`):**
  - `MathCity-AI-FAMILIES-RC27-STAGING.apk` (`93 731 353` bayt) — SHA-256: `34644c2c7f53ec016ffdd087ed16c384dc19176ca34adfbf85dfe896f7c1ad6c`
  - `MathCity-AI-FAMILIES-RC27-STAGING.aab` (`89 875 940` bayt) — SHA-256: `c27d865d8980838550a16a159d7814560794bfc16ba4c97af48b20f75f2e3529`
  - `scan-families-artifacts.py`: `0` topilma (`548` APK / `570` AAB); `libapp.so`: `3/3` staging (`szloqepqhpaydjfjaedw`), `0` prod; `aapt`: `package='com.mathcityai.mathcity_ai'`, `versionCode='27'`, `versionName='1.0.26'`, `sdkVersion='24'`, `targetSdkVersion='36'`; `zipalign -c -P 16 4`: `PASS`; `apksigner` (`mathcity-release.jks`, alias `mathcity`): SHA-1 `433dd9c88ad690148bdf07f40d42eb703d0f10e1`, SHA-256 `9121a3abed2060934c5a03bc888dd45d3fe11f5c5a8f2a50d6e048f6e5ede270`; `jarsigner -verify`: `PASS`; DEX: `GoogleSignInPlugin`/`SharedPreferencesPlugin`/`fluttersecurestorage`/`GeneratedPluginRegistrant` = `True`, `InAppPurchasePlugin`/`BillingClient`/`MlKit`/`DataTransport` = `False`.
- **BLOCKED:** Real Android telefon (`adb devices` bo‘sh), Play Console App integrity’dagi upload key bilan to‘g‘ridan-to‘g‘ri solishtirish (Play Console’ga kirish yo‘q), per-SDK tarmoq trafigi auditi, `deno` CLI.

### Staging hisobini o‘chirish veb-sahifasi va bajarish tartibi (SOP)

- **Yakuniy ochiq URL (Closed Testing / Staging):** `https://mathcity-frontend-admin.vercel.app/delete-account-staging`
- **Production sahifa (o‘zgartirilmadi):** `https://mathcity-frontend-admin.vercel.app/delete-account` (`backend-config.js` → `jorlwvnjbbzxtvhqcggo`)
- **Alohida staging config:** `https://mathcity-frontend-admin.vercel.app/backend-config-staging.js` (`window.__MATHCITY_STAGING_CONFIG__` → faqat `szloqepqhpaydjfjaedw`, faqat `sb_publishable_...`).
- **Jonli E2E sinov dalili (`2026-12-26`, `PASS`):**
  - Vaqtinchalik 18+ staging test hisobi (`rc27_del_1798301475`, `legacy_uid=337f367f-d8b8-4a91-9716-a2b7f081d3cb`): `POST /auth/register` → `201`.
  - Jonli `/backend-config-staging.js` va `Origin: https://mathcity-frontend-admin.vercel.app` orqali `POST /settings/account-deletion-request` (`Idempotency-Key` bilan): `202 PENDING`, `receiptId=del-22829b4c68cef69c8b1813138e4210e0ed38573f266608ae4e9ea3d791aaee6b`, takroriy so‘rovda ayni `receiptId` (`retry_same=True`), `ACAO=https://mathcity-frontend-admin.vercel.app`.
  - Bazalar izolyatsiyasi: staging `account_deletion_requests` da `1` satr (`PENDING`), production (`jorlwvnjbbzxtvhqcggo`) da **`0` satr**.
  - To‘liq o‘chirish: `DELETE /auth/account` → `200 deleted=true, storageWarnings=0`.
  - O‘chirishdan keyin (`mathcity_erase_student_references` trigger): `account_deletion_requests` satri **`COMPLETED`** (`processed_at=2026-12-26T16:12:55.016`, `identifier='[removed]'`, `email/username/user_id/requested_ip/reason=NULL`), `public.users=0`, `student_profiles=0`, `auth.users=404`, qayta login `401`, eski token `/auth/me` `404`.
- **O‘chirishni kim, qanday va qancha vaqtda bajaradi (SOP):**
  1. **Hisob egasi (ilova ichidan — darhol, `< 1 daqiqa`):** *Profil → Sozlamalar → Hisobni o‘chirish* orqali username tasdiqlanganda `DELETE /auth/account` darhol Auth, profil, progress, media va mos `PENDING` veb-so‘rovni (`COMPLETED` + `[removed]`) tozalaydi.
  2. **Loginsiz veb-so‘rov (Egasi yoki Ota-ona/Vasiy — `7–30 kun` ichida, odatda `1–3 ish kuni`):**
     - **Muhim aniqlik:** Ochiq Admin panel (`https://mathcity-frontend-admin.vercel.app/`) **Production (`jorlwvnjbbzxtvhqcggo`)** bazasiga ulangan, shuningdek `mathcity-admin` Edge Function’da hozircha `account_deletion_requests` oynasi yo‘q (`DELETE /mathcity-admin/students/:id` faqat `isActive=false` qiladi — to‘liq o‘chirish emas!). Shu sababli **Staging (`szloqepqhpaydjfjaedw`)** dagi loginsiz veb-so‘rovlar quyidagi rasmiy tartibda bajariladi:
     - **Kim bajaradi:** MathCity AI loyiha egasi / vakolatli `SUPER_ADMIN` (`antigrativyuchun@gmail.com`).
     - **Qayerda ko‘radi:** **Supabase Dashboard → Staging loyiha (`szloqepqhpaydjfjaedw`) → Table Editor → `public.account_deletion_requests`** (`status = 'PENDING'` filtri).
     - **Qanday bajaradi (parolsiz, to‘liq o‘chirish):**
       1. `public.account_deletion_requests` jadvalidan `status = 'PENDING'` yozuvini (`id`, `identifier`, `reason`) o‘qiydi (haftasiga kamida 2 marta).
       2. Begona hisobni o‘chirib yubormaslik uchun murojaat qiluvchining egaligini (yoki ota-ona/vasiy ekanini) `antigrativyuchun@gmail.com` orqali tasdiqlaydi.
       3. `public.users` jadvalidan `identifier` (email yoki username) bo‘yicha `user.id` ni va `Authentication → Users` dan `auth_uid` ni topadi.
       4. `Storage` (`mathcity-avatars`, `mathcity-ai-images`, `mathcity-support-media`) dan `<user.id>/` prefiksidagi fayllarni o‘chiradi.
       5. `public.users` dan foydalanuvchi satrini o‘chiradi (`DELETE FROM public.users WHERE id = '<user.id>'`) — bu `mathcity_erase_student_references` triggerini ishga tushirib barcha bog‘langan jadvallarni tozalaydi hamda `public.account_deletion_requests` satrini avtomatik **`status = 'COMPLETED'`, `identifier = '[removed]'`, PII = `NULL`** ga o‘tkazadi.
       6. `Authentication → Users` (yoki Admin API `DELETE /auth/v1/admin/users/<auth_uid>`) orqali Auth hisobini o‘chiradi.
       7. Murojaat qiluvchiga `receiptId` bilan bajarilgani haqida tasdiq xati yuboradi.
     - **Jonli Admin-side E2E dalili (`2026-12-26`, `PASS`, foydalanuvchi parolisiz):** test hisobi `rc27_adm_1798301977` (`a5d10d79-5b2e-48ee-87b8-96335e212d92`) → `/delete-account-staging` orqali `del-8db836acc6a452b92e717dfdef24cc586983eb0b6fd26a854abca03f8719b55f` (`202 PENDING`, production’da `0` satr) → admin yuqoridagi 3–6-qadamlarni bajardi (`DELETE public.users` → `204`, `DELETE auth.users` → `200`) → natija: `status='COMPLETED'`, `identifier='[removed]'`, `processed_at='2026-12-26T16:21:18.327'`, `users=0`, `student_profiles=0`, `auth=404`.
     - **Muddat (SLA):** Google Play talabiga muvofiq maksimal **30 kun** ichida (maqsadli muddat: **7 kun**).

## RC28 (`1.0.27+28`) · Mustaqil tekshiruv, `legal_documents_test` tuzatishi va xavfsiz papkadagi AAB/APK (2026-12-26)

- **Yo‘qolgan RC27 fayllar sababi:** `MathCity-Families-Staging/` mtime `21:10` — barcha gitignored `*.apk`/`*.aab` fayllar va `build/` tozalash/o‘chirish natijasida ketgan (`.sha256` fayllar saqlangan). Imzo kaliti `android/app/mathcity-release.jks` joyida (`keytool`: alias `mathcity`, SHA-256 `91:21:A3:AB:ED:20:60:93:4C:5A:03:BC:88:8D:D4:5D:3F:E1:1F:5C:5A:8F:2A:50:D6:E0:48:F6:E5:ED:E2:70`).
- **Topilgan va tuzatilgan xato:** Mustaqil 73 ta test yuritilganda `test/legal_documents_test.dart` yiqildi (RC27 da `lib/features/legal/terms_of_service_screen.dart` dan aniqlik ogohlantirishi tushib qolgan edi). Testni yumshatmasdan `terms_of_service_screen.dart` tuzatildi va `pubspec.yaml` **`1.0.27+28`** (`versionCode 28`) ga ko‘tarildi.
- **Testlar:** `flutter analyze --no-pub`: **0 muammo (PASS)**; 73 ta non-golden test fayli: **`779 / 779 PASS`**; `cd admin && npm run check && npm test`: **PASS**; `node --test test/web_account_deletion.test.mjs`: **`7 / 7 PASS`**. (`35` ta golden diff tasdiq kutmoqda — yangilanmadi.)
- **`flutter clean` o‘chirmaydigan xavfsiz papka:** `/Users/mirzobek/mathcity-releases/RC28-1.0.27+28/` (shuningdek `MathCity-Families-Staging/` ga nusxalandi):
  - `MathCity-AI-FAMILIES-RC28-STAGING.aab` (`89 875 926` bayt) — SHA-256: `21f74775826ed129ca92d5f71a4230c79906de31d2f8123088eb2afb78e45605`
  - `MathCity-AI-FAMILIES-RC28-STAGING.apk` (`93 731 353` bayt) — SHA-256: `ba16ff7660ec6cfd3620465b6b2a44214f8e8ebe512b195b8b3bbaec95de72e9`
  - Tekshiruvlar (`PASS`): `scan-families-artifacts.py`: `0` topilma (`548` APK / `570` AAB); `libapp.so`: `3/3` staging (`szloqepqhpaydjfjaedw`), `0` prod; 64-bit ELF 16 KB `p_align >= 16384`: `8/8` (`bad_16k: 0`); `zipalign -c -P 16 4`: `PASS`; `aapt`: `versionCode='28'`, `versionName='1.0.27'`, `targetSdkVersion='36'`; `apksigner` + `jarsigner -verify`: `PASS`; DEX: `GoogleSignInPlugin`/`SharedPreferencesPlugin`/`fluttersecurestorage`/`GeneratedPluginRegistrant` = `True`, `InAppPurchasePlugin`/`BillingClient`/`MlKit`/`DataTransport` = `False`.
- **BLOCKED:** Real Android telefon (`adb devices -l` → `0` qurilma) — real qurilmada Google login, chiqib qayta kirish, oflayn coin, 24s mukofot, Ustoz AI, support chat, FPS va jonli SDK trafigi sinovdan o‘tmadi.

## RC29 (`1.0.28+29`) · Real telefon skrinshotlari bo‘yicha UI/UX tuzatishlar va xavfsiz AAB (2026-12-26)

- **1. Kirish ekrani (`lib/features/auth/account_entry_screen.dart`):**
  - Qisqa va aniq ikki tugma: **«Mehmon sifatida boshlash»** (asosiy) va **«Hisobga kirish»** (ikkinchi).
  - Baland 5 qatorli checkbox bloki ixcham yumaloq kartaga aylantirildi (**«Natijalarni qurilmada saqlash»**).
  - «Hisobga kirish» yonida neytral yosh tekshiruvini buzmasdan sodda tushuntirish qo‘shildi (*«Bulutli hisob 16+ (O‘zbekistonda 18+) foydalanuvchilar uchun. Kirishdan oldin yosh tekshiriladi.»*).
- **2. Yosh oynasi va spinner xatosi (`lib/core/widgets/neutral_age_check_dialog.dart`, `account_entry_screen.dart`):**
  - Qat’iy `16+` / O‘zbekistonda `18+` neytral yosh tekshiruvi saqlandi.
  - Bloklangan holat matni tushunarli qilindi; modal ochilganda `_dialogOpen` flagi ishlatiladi — **«Hisobga kirish» tugmasidagi aylanish modal ochiq turganda chiqmaydi va «Yopish» / `X` bosilgach to‘liq to‘xtaydi**.
  - Staging 18+ hisob (vaqtinchalik `rc29_lb_1798303430`, sinovdan so‘ng `DELETE /auth/account` bilan o‘chirildi): `POST /auth/register` `201`, `POST /auth/login` `200`, `GET /leaderboard?scope=top100` `200` (`20` qator, PIIsiz), `GET /students/leaderboard/me` `200`.
- **3. Ustoz AI (`lib/features/ustoz_ai/ustoz_ai_screen.dart`, `local_math_solver.dart`):**
  - Xabar maydoni ostidagi katta oq bo‘shliq sababi (`GlassBottomNav.scrollBottomPadding` `Scaffold(extendBody: true)` ichida `MediaQuery.padding.bottom` ni 2 marta qo‘shgani) bartaraf etildi (`GlassBottomNav.resolvedBarHeight(inExtendBodyShell: true) + 6.0` va klaviatura ochiqda `8.0`).
  - Header yangilandi (38×38 sparkle badge, «Oflayn · Faol» pill, yumshoq ikonka tugmalar); kichik ekran + `1.5x` shriftda (`320×568`) overflow chiqmasligi uchun ixcham chrome va moslashuvchan grid qo‘shildi.
  - `LocalMathSolver`: «salom», «assalomu alaykum», «rahmat», «tushundim», «xayr», «nima qila olasan?» kabi iboralarga qisqa do‘stona o‘zbekcha javob qo‘shildi; noma’lum nomatematik savollarga halol rad javobi saqlandi.
- **4. Reyting (`lib/features/leaderboard/leaderboard_screen.dart`):**
  - Mehmon rejimida Wi-Fi xato ekrani o‘rniga **«Reyting hisob bilan ishlaydi»** kartasi va **«Hisobga kirish»** tugmasi chiqadi (bloklangan tarmoq so‘rovi yuborilmaydi).
  - Hisobdagi foydalanuvchi uchun privacy-minimized staging javobi (`id`/`userId`/`avatarUrl` yo‘q bo‘lganda) xavfsiz o‘qiladi, non-200 xatolar aniq ushlanadi va autentifikatsiya o‘zgarganda avtomatik yangilanadi.
- **5. Testlar va tahlil:**
  - `flutter analyze --no-pub`: **0 muammo (PASS)**.
  - `test/rc29_ux_polish_test.dart` (`320×568` @ `1.5x` shrift, klaviatura yopiq/ochiq, yosh dialogi spinneri, salomlashishlar, mehmon reytingi, staging JSON): **`7 / 7 PASS`** (ham standart, ham `--dart-define=SUPABASE_URL=https://szloqepqhpaydjfjaedw.supabase.co` bilan).
  - Barcha non-golden testlar (`74` fayl + matrix layout tekshiruvlari): **`862 / 862 PASS`** (`35` ta golden PNG diff egasining tasdig‘ini kutmoqda — yangilanmadi).
  - `cd admin && npm run check && npm test`: **PASS**.
- **RC29 imzolangan staging artefaktlar (`/Users/mirzobek/mathcity-releases/RC29-1.0.28+29/` va `MathCity-Families-Staging/`):**
  - `MathCity-AI-FAMILIES-RC29-STAGING.aab` (`89.9 MB`) — SHA-256: `c30b41873a58cd86b93bf1fba355a8528d87b18dcfff9787b16e2bec8ac77ffa`
  - `MathCity-AI-FAMILIES-RC29-STAGING.apk` (`93.7 MB`) — SHA-256: `2cddb43639d28a629a4a7dbfdd49e5c4ca456ab59cc50789be5584c06d329922`
  - Tekshiruvlar (`PASS`): `scan-families-artifacts.py`: `0` topilma (`548` APK / `570` AAB); `libapp.so`: `3/3` staging (`szloqepqhpaydjfjaedw`), `0` prod; 64-bit ELF 16 KB `p_align >= 16384`: `8/8` (`bad_16k: 0`); `zipalign -c -P 16 4`: `PASS`; `aapt`: `package='com.mathcityai.mathcity_ai'`, `versionCode='29'`, `versionName='1.0.28'`, `sdkVersion='24'`, `targetSdkVersion='36'`; `apksigner` & `keytool` (`mathcity-release.jks`, alias `mathcity`): SHA-1 `43:3D:D9:C8:8A:D6:90:14:8B:DF:07:F4:0D:42:EB:70:3D:0F:10:E1`, SHA-256 `91:21:A3:AB:ED:20:60:93:4C:5A:03:BC:88:8D:D4:5D:3F:E1:1F:5C:5A:8F:2A:50:D6:E0:48:F6:E5:ED:E2:70`; DEX: `GoogleSignInPlugin=True`, `InAppPurchasePlugin`/`BillingClient`/`MlKit`/`DataTransport=False`.
- **BLOCKED:** Real Android telefonda jonli bosib sinash va Google OAuth real ekran sinovi (`adb devices -l` → `0` qurilma), Play Console App signing SHA-1 ni Google Cloud Console’da ko‘zdan kechirish (foydalanuvchi o‘z hisobida tekshirishi kerak).

## RC30 (`1.0.29+30`) · Oflayn Tesseract rasm OCR, yagona bilim bazasi, 3D shar va Leaderboard qayta urinish (2026-12-26)

- **1. Qurilma ichidagi oflayn rasm OCR (`LocalMathOcrEngine.kt`, `local_math_ocr_mobile.dart`, `ustoz_ai_screen.dart`):**
  - Kutubxona: `cz.adaptech.tesseract4android:tesseract4android:4.9.0` (Apache 2.0, Tesseract 5.5.1 + `android/app/src/main/assets/tessdata/eng.traineddata` 3.9 MB, **16 KB ELF** mos, **0 ta ML Kit / DataTransport / telemetriya / tarmoq chaqiruvi**).
  - Galereya (Android Photo Picker) + Kamera (tizim `ACTION_IMAGE_CAPTURE` intenti) — **0 ta yangi xavfli Android ruxsati** (`CAMERA`, `READ_MEDIA_IMAGES`, `AD_ID`, `BILLING` manifestda YO‘Q; faqat `<queries>` ichida `IMAGE_CAPTURE` ko‘rinishi qo‘shildi).
  - O‘qilgan matn tahrirlanadigan oynada ko‘rsatiladi; o‘qilmasa (`confidence < 30` yoki bo‘sh) **hech narsa to‘qilmaydi**, rasm hech qachon serverga ketmaydi va vaqtinchalik kamera fayli darhol o‘chiriladi.
- **2. Yagona oflayn bilim bazasi (`offline_knowledge_base.dart`, `assets/data/ai_knowledge_offline.json`, `local_math_solver.dart`):**
  - 4 manba bitta oflayn qidiruvga birlashtirildi (Gemini / tashqi AI API yo‘q):
    1. Admin `ai_knowledge` (`rag-1`, `rag-2`, `rag-3` staging `rag_knowledge_docs` dan tozalab qo‘shildi),
    2. Eski Ustoz AI kodlaridagi foydali qoidalar va o‘zbekcha og‘zaki arifmetika (`GuestSessionManager`, `ZiyoTutorScreen`, `TeenZiyoTutorScreen`),
    3. 411 ta oflayn dars (`guest_curriculum_v1.json`),
    4. 2 000 ta bosqichma-bosqich matematika savol-javobi (`math_knowledge.json`, qat’iy son mosligi himoyasi bilan).
  - Eski `ZiyoTutorScreen` / `TeenZiyoTutorScreen` hali `router.dart` va 7 ta testda ishlatilayotgani uchun o‘chirilmadi; `GuestSessionManager.buildLocalTutorReply` yagona `LocalMathSolver` ga ulandi.
- **3. 3D kristall shar (`crystal_orb_widget.dart`):**
  - 3D perspektiv egilish, parvoz soyasi, old/orqa orbital halqa (`π`, `√`, `∞`, `x²`) va ichki aurora lentalari qo‘shildi.
  - Kuchsiz telefonlarda (`limitedDevice` / `lowPowerFallback` / `disableAnimations`) yengil statik ko‘rinish; ilova fonga o‘tganda (`WidgetsBindingObserver`), ekran/tab ko‘rinmaganda (`TickerMode` / `ModalRoute.isCurrent`) va klaviatura ochiqda (`MediaQuery` & `View.viewInsets.bottom > 0` / `paused`) darhol to‘xtaydi.
- **4. Leaderboard tarmoq xatosi (`leaderboard_screen.dart`):**
  - Internet uzilganda aniq «Internet aloqasi uzildi» kartasi + ishlaydigan «Qayta urinish» tugmasi (`320×568` @ `1.5x` da 0 overflow) qo‘shildi va tiklanish testi yozildi.
- **5. Testlar, Web va RC30 imzolangan artefaktlar (`/Users/mirzobek/mathcity-releases/RC30-1.0.29+30/` va `MathCity-Families-Staging/`):**
  - `flutter analyze --no-pub`: **0 muammo (PASS)**.
  - Barcha 74 ta non-golden test fayli (`rc30_ocr_knowledge_orb_leaderboard_test.dart` `7/7` bilan): **`796 / 796 PASS`**.
  - `cd admin && npm run check && npm test`: **PASS**.
  - Staging Web build (`./scripts/run-staging.sh build-web`): **PASS** (`5` staging URL, `0` prod URL).
  - `MathCity-AI-FAMILIES-RC30-STAGING.aab` (`101.5 MB`) — SHA-256: `356fbd4df19605497be06ef8f2763cb5a3315247b526ca5292738c2f8a85aa76`
  - `MathCity-AI-FAMILIES-RC30-STAGING.apk` (`116.9 MB`) — SHA-256: `390b110f916a1b098928560bf976953fbece02ce1502f976717be402aaf9d344`
  - Tekshiruvlar (`PASS`): `scan-families-artifacts.py`: `0` topilma (`562` APK / `584` AAB); `libapp.so`: `3/3` staging, `0` prod; 64-bit ELF 16 KB: `16/16` (`bad_16k: 0`, Tesseract `.so` lar ham 16 KB mos); `zipalign -c -P 16 4`: `PASS`; `aapt`: `versionCode='30'`, `versionName='1.0.29'`, `targetSdkVersion='36'`, ruxsatlar faqat `INTERNET`, `ACCESS_NETWORK_STATE`, `RECORD_AUDIO`, `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (**0 ta yangi ruxsat**); `apksigner` & `keytool`: SHA-1 `43:3D:D9:C8:8A:D6:90:14:8B:DF:07:F4:0D:42:EB:70:3D:0F:10:E1`; DEX: `GoogleSignInPlugin=True`, `ImagePickerPlugin=True`, `TessBaseAPI=True`, `InAppPurchasePlugin`/`BillingClient`/`MlKit`/`DataTransport=False`.
- **BLOCKED:** Real Android telefonda kamera/galereya orqali jonli Tesseract OCR aniqligi va FPS sinovi (`adb devices -l` → `0` qurilma); `admin/privacy-policy.html` ning jonli Vercel (`main`) deployi (alohida ruxsat kutiladi).
