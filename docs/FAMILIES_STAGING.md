# MathCity AI — Families uchun lokal sinov

2026-12-25 · Android Play · `com.mathcityai.mathcity_ai` · `1.0.19+20`

**RC20 · Hisob o‘chirish PASS. Katalog mosligi PASS. Profil kadr vaqti FAIL. Haqiqiy telefon va Play tasdig‘i BLOCKED.** Faqat `szloqepqhpaydjfjaedw` staging loyihasi ishlatildi. Push, merge, production deploy va Play’ga yuklash bajarilmadi.

[Play Console javoblari, SDK ro‘yxati, reliz izohi, testerga yo‘riqnoma va checklist](FAMILIES_PLAY_RC20.md) · [Haqiqiy telefon uchun qadamlar](#mac-orqali-sinash-tartibi)

## Fayllar

So‘nggi sinov uchun `MathCity-Families-Staging/` papkasidagi **`MathCity-AI-FAMILIES-RC20-STAGING.*`** fayllarini tanlang. Shu papkadagi boshqa fayllar, jumladan `E2E-STAGING`, `LESSONS-STAGING`, `FAMILIES-STAGING` va loyiha ildizidagi `CLOSED-TESTING` avvalgi nusxalar. Versiya raqami bir xil bo‘lgani uchun fayl nomi va SHA-256 qiymatini tekshiring.

Staging va production uchun Android paket nomi bir xil. Sinovni alohida emulyatorda o‘tkazdik. Staging ilovasi seans ma’lumotlariga va sozlamalarga alohida prefiks qo‘llaydi.

| Fayl | Bayt | SHA-256 |
|---|---:|---|
| `MathCity-AI-FAMILIES-RC20-STAGING.apk` | 93 649 225 | `76bdb51620b502461ab8b2705e15d4b991afe5045db8d7493ef67a259a60fb63` |
| `MathCity-AI-FAMILIES-RC20-STAGING.aab` | 89 879 371 | `97fd78f1b0a6587137011b1f2bc1e1ae62669409db676a01f73e9803df8478ce` |

Fayllarni tekshirish uchun loyiha papkasidan quyidagi buyruqlarni bajaring.

```sh
(cd MathCity-Families-Staging && shasum -a 256 -c MathCity-AI-FAMILIES-RC20-STAGING.sha256)
```

Mahalliy qayta yig‘ish uchun Flutter paketlari o‘rnatilgan va Android release imzosi sozlangan bo‘lishi kerak. Staging loyihasining ochiq mijoz kalitini `STAGING_SUPABASE_ANON_KEY` muhit o‘zgaruvchisiga bering. Loyiha ildizidan `./scripts/run-staging.sh closed-testing` buyrug‘i bilan APK va AAB yig‘iladi. Natijalar `build/app/outputs/` ichida paydo bo‘ladi.

## Lokal tekshiruvlar

- **PASS** — `flutter analyze --no-pub` muammo topmadi. `flutter test --no-pub` 657 ta testdan o‘tdi. Staging sozlamasida qo‘shimcha 37 test o‘tdi. Ular asosiy to‘plam bilan kesishadi. `dart analyze lib test`, `cd admin && npm run check && npm test`, 7 ta veb-shakl va 53 ta Deno sinovi muvaffaqiyatli. Alohida tutor komponentlarining lokal sinovida `TUTOR_DISABLED` kutilgan rad javobidir.
- APK va AAB ichidagi uchala arxitekturaning `libapp.so` fayllarida staging serveri topildi. Production Supabase manzili topilmadi. DEX tekshiruvida BillingClient, DataTransport, ML Kit va eski ovoz plaginlari belgilari chiqmadi.
- **PASS** — APK v2 imzosi, AAB uchun `jarsigner -verify` va ikkala SHA-256 tekshirildi. Ikkala sertifikat oldingi lokal staging APK sertifikatiga mos. `jarsigner` o‘z-o‘zini imzolagan sertifikat zanjiri tasdiqlanmagani, vaqt tamg‘asi yo‘qligi, POSIX atributlari va JAR yozuvlarini oqim orqali o‘qishdagi farqlar haqida ogohlantirdi. Play yuklash sertifikatiga moslik tekshirilmadi.
- APK uchun `zipalign -c -P 16 4`, AAB uchun `PAGE_ALIGNMENT_16K` va har bir fayldagi 12 ta kutubxonaning 39 ta ELF LOAD segmenti tekshirildi. Minimal SDK 24, maqsadli SDK 36. Gradle, Android Gradle Plugin va Kotlin versiyalari bo‘yicha Flutter kelgusi moslik ogohlantirishlarini berdi.

## Oflayn darslar

- 411 darsdagi 669 ta tayyorlov mashqi va 5 630 ta mini-test savoli alohida tekshirildi. Har bir savolning identifikatori takrorlanmaydi va javob kaliti variantlardan bittasiga mos keladi. Bu tekshiruv barcha savollarning mazmuniy ekspertizasini qamramaydi.
- Avvalgi Android 15 emulyatori sinovida noto‘g‘ri javobdan keyin to‘g‘ri javob va izoh ko‘rindi.
- **FAIL** — avvalgi `LESSONS-STAGING` nusxasida yangi mehmon seansi 1/41 o‘rniga 0/41 dan boshlangan. Oddiy vaqtinchalik rejimda natijalar hozir ham ilova yopilguncha saqlanadi.
- Staging Android ilovasida “Mini-test natijalarini shu qurilmada saqlash” tanlovi qo‘shildi. Qayta kirishda ham uni belgilang. Shu qurilmada ushbu tanlovni yoqqan barcha mehmonlar bitta umumiy natijani ko‘radi. Saqlangan natijalarni kirish ekranida shu belgini tanlab, “Saqlangan mehmon natijalarini o‘chirish” orqali tozalash mumkin.
- **PASS** — Flutter testida yangi seansda darsning eng yaxshi va oxirgi foizi, urinishlar soni hamda modul foizi tiklandi. Takror saqlash urinish qo‘shmadi. Faqat katalogdagi dars identifikatori va uchta son saqlanadi. Tugallanmagan mashqlar, tanlangan javoblar, suhbatlar, profil, XP va tanganing o‘zi bu yozuvga kirmaydi. Mehmon natijalari serverga yuborish navbatiga qo‘yilmaydi. Ilovaning maxfiylik matnida ham saqlash va tozalash tushuntirildi.
- Flutter ekran testida beshta savoldan ikkitasiga to‘g‘ri javob berilganda qayta urinish taklif qilindi. Ikkinchi urinishda uchta to‘g‘ri javob bilan 60% olindi va keyingi darsga o‘tish mumkin bo‘ldi. Mehmonga XP va tanga qo‘shilmadi.

### RC20 APK · Android 15 emulyatori

**PASS** — `FamiliesQA35` (API 35, 1080 × 1920) emulyatoridagi o‘rnatilgan `base.apk` SHA-256 qiymati yuqoridagi APK bilan mos. Aviarejimda faol tarmoq yo‘q edi. Har qayta kirishda mahalliy saqlash belgilandi. Quyidagi skrinshotlar birinchi sinfning birinchi moduli bo‘yicha olingan.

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
| Imzolangan APK bilan hisobli aviarejim → server | **BLOCKED**. Mehmon qurilmada, hisobli navbat testda, server mukofotlari staging API bilan tekshirildi. Barcha qismlar bir fizik telefonda hali sinalmagan. |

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

## Xavfsizlik va real vaqt

- **PASS** — staging’da `public` sxemasidagi 82/82 jadvalda RLS faol. `anon` SELECT faqat `promotions` va `subscription_plans` jadvallarida. `authenticated` qo‘shimcha ravishda `support_messages`, `support_threads` uchun egasi yoki admin siyosati bilan o‘qiydi. Jadval darajasida UPDATE 0. Yopiq Storage siyosatida egasi yoki admin tekshiruvi bor. Barcha RPC va har bir policy bo‘yicha mustaqil xavfsizlik auditi **BLOCKED**.
- **PASS** kod tekshiruvi — `mathcity-admin/handler.ts` tasdiqlangan Auth metama’lumotidagi ADMIN yoki SUPER_ADMIN rolini tekshiradi. Admin kirishida urinishlar cheklovi bor. Xizmat kalitlari ilova konfiguratsiyasiga qo‘yilmaydi. Ikkala artefaktning DEX va uchala `libapp.so` faylida tekshirilgan maxfiy kalit shakllari, tutor API manzillari va “AI Ustoz” belgisi topilmadi. Bu barcha sirlarni topish kafolati emas.
- **PASS** — server identifikator, format, uzunlik, egasi va operatsiya ID’sini tekshiradi. `/ai/quota` staging’da 404 `feature_unavailable`, health 200. Mahalliy handler sinovida tutor chaqiruvlari tashqi xizmatga chiqmagan. **BLOCKED** — turli kalitli yoki kalitsiz murojaatlar uchun umumiy rate limit va real admin sessiyasi tekshiruvi. Takrorni birlashtirish chastotani cheklashdan alohida.
- **PASS** — ochiq tariflar uchun staging WebSocket va Postgres kanaliga ikki marta muvaffaqiyatli ulanildi. Adminning lokal sun’iy soket sinovida hodisalar jamlandi, 1,5 va 2,4 soniyadan keyin qayta ulanish, logout va taymerlar to‘xtashi tekshirildi. Ilovada Realtime faol tokenni oladi, support va pricing kanal tasdig‘ini kutadi, qayta ulanishda yangilaydi.
- **FAIL** — barcha server ma’lumotlari darhol kelmaydi. `supabase_realtime` faqat ad_likes, announcements, promotions, subscription_plans, support_messages va support_threads jadvallarini e’lon qiladi. Profil va balans uchun 30 soniyalik qayta o‘qish mavjud. Adminning ayrim sahifalari 5–30 soniyada yangilanadi. Xususiy jadvallar ruxsati kengaytirilmadi. **BLOCKED** — haqiqiy admin o‘zgarishini ikki jonli seansda kuzatish. Admin panel lokal, deploy qilinmadi.

## Kod tozalash va lokal tarix

`python3 scripts/check-families-sources.py` 232 Dart faylini tekshirdi. 200 tasi `main.dart` dan shartli importlarni ham hisobga olganda bog‘langan. 32 tasi alohida ko‘rib chiqish uchun qoldi. Bu fayllar ishlatilmayotganini isbotlamaydi.

- O‘chirildi — `lib/core/config/api_endpoints.dart`. Git bo‘yicha klass va fayl nomiga o‘zidan tashqari murojaat yo‘q. Faol router va klient undan foydalanmaydi. Eski `dart:typed_data` importi ham ortiqcha ekanini analizator tasdiqladi.
- Ko‘chirildi — `LocalTutorSpeech.kt` standalone manbalariga ajratildi. Play uni kompilyatsiya qilmaydi. Standalone alohida yig‘ilmadi. Yetti komponentda nisbiy importlar paket importlariga tuzatildi.
- Flutter bosqichlari — `229abe5e`, `6948289b`, `07f2e23e`, `2b220b1d`, `5deadb6a`, `e7c10ed6`, `56dfc858`, `0c25404d`, `f81f9ea6`. Backend — `37aecb1`, `c712c07`, `01bbb7f`, `26089be`. Avvaldan ishchi papkada turgan Families o‘zgarishlari ham tegishli mahalliy commitlarga kiritildi.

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
   (cd MathCity-Families-Staging && shasum -a 256 -c MathCity-AI-FAMILIES-RC20-STAGING.sha256) &&
     adb -d install MathCity-Families-Staging/MathCity-AI-FAMILIES-RC20-STAGING.apk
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

## Play’ga yuklashdan oldin

- [Console javoblari va yopiq sinov ro‘yxatidagi](FAMILIES_PLAY_RC20.md) ochiq bandlarni tekshirish.
- Haqiqiy grafik protsessorda Profile o‘lchash va sekin kadrlarni kamaytirish. Admin va ilova o‘rtasidagi jonli yangilanishni tasdiqlash.

- Mustaqil so‘rovlar va kalitsiz eski mijozlar uchun suiiste’molga qarshi cheklovlarni alohida tasdiqlash.
- Haqiqiy telefonda yuqoridagi tartibni tugatish. Emulyator kuzatuvlari barcha SDK trafigini qamramaydi.
- E’lon qilinadigan o‘chirish sahifasi va uning haqiqiy serverga ulanishini, Google orqali kirish va ovozli xizmatlarni, Play orqali o‘rnatishni alohida tasdiqlash. Play versiya kodi, yuklash sertifikati va Data Safety javoblarini tekshirish. Staging fayllari sinov uchun ajratilgan.
