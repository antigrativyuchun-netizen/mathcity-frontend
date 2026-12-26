# MathCity AI Families · Play Console uchun javob loyihasi

2026-12-26 · Android Play · 1.0.19+20 · RC20C · faqat staging. Formaga hech narsa yuborilmadi. **BLOCKED** bo‘lgan javobni Console’da tasdiqlamang. Quyidagi yo‘llar Flutter loyihasi ildiziga nisbatan berilgan. Server manbalari qo‘shni `MathCity-Backend-PR13-20261225/supabase/functions/` ichida.

## Target audience and content

[Google’ning savol bo‘limlari](https://support.google.com/googleplay/android-developer/answer/9285070?hl=en) hamda [Families talablari](https://support.google.com/googleplay/android-developer/answer/9893335?hl=en) asosida tuzildi. Console tanlovga qarab qo‘shimcha savol berishi mumkin. Faol Play Console va do‘kon kartochkasi ko‘rilmagan.

| Savol | Taklif va dalil |
|---|---|
| Kim uchun ishlab chiqilgan? | 5 va kichik — yo‘q. 6–8, 9–12, 13–15, 16–17 — ha. 1–11-sinf darslari, bolalar va o‘smirlar ekranlari mavjud. 18+ ni faqat kattalar ham mo‘ljallangan auditoriya ekani tasdiqlansa belgilang. `lib/features/legal/privacy_policy_screen.dart` 6+ va kattalarni tilga oladi. Hisob ochishga ruxsatning o‘zi 18+ auditoriya uchun yetarli dalil emas. |
| Bolalar uchun jozibador kontent bormi? | Ha. `lib/features/home/kids_home_screen.dart`, o‘yinlar, rangli kartalar va boshlang‘ich sinf savollari. “Bolalar uchun emas” degan belgi mos kelmaydi. |
| Asosiy maqsad va yoshga moslik | Matematika o‘rganish, test va o‘yinlar. Barcha 411 dars matnini yosh bo‘yicha tahririy baholash, IARC javoblari va do‘kon rasmlari **BLOCKED**. |
| Kirish majburiymi? | Yo‘q. `lib/features/auth/account_entry_screen.dart` mehmon yo‘lini taklif qiladi. Bulutli hisobda tug‘ilgan sana va hudud tanlanadi. `RegionalConsentPolicy` va server `_shared/http.ts` kamida 16, UZ va KZ uchun 18 yoshni qo‘llaydi. |
| Yoshni neytral aniqlash bormi? | Ha, hisob yo‘lida. Sana va hudud tanlovi `lib/core/widgets/neutral_age_check_dialog.dart` ichida. Noma’lum yosh uchun mehmon rejimi. Yoshni mustaqil hujjat bilan tekshirish yoki ota-ona roziligini yig‘ish mexanizmi tasdiqlanmagan. |
| Bolalarning shaxsiy yoki maxfiy ma’lumoti olinadimi? | Mehmon natijalari qurilmada. `ApiClient` mehmon so‘rovlarini bekor qiladi. 16–17 yoshga ruxsat berilgan joylarda hisob ma’lumoti olinishi mumkin. SDK, IP, hududiy qonun va oilaviy foydalanish tekshirilmaguncha umumiy “yo‘q” javobi **BLOCKED**. |
| Foydalanuvchilar aloqa qiladimi, kontent yuboradimi? | Xodimlarga yopiq yordam xabarlari, foto va ovoz bor. Reytingda ism/taxallus va ball chiqishi mumkin. Ochiq foydalanuvchilararo chat tasdiqlanmadi. `features/support/support_screen.dart`, `features/leaderboard/` va `mathcity-v1/auth.ts`. Taxallus, avatar, moderatsiya va ijtimoiy imkoniyatlar bo‘yicha yakuniy tekshiruv **BLOCKED**. |
| Internet, tashqi havola, brauzer | Oflayn o‘qish mumkin. Hisob, sinxronlash va yordam internet talab qiladi. Uy o‘yini lokal WebView. Obunani boshqarish Play sahifasiga o‘tishi mumkin. `house_game_view_stub.dart`, `MainActivity.kt`. |
| Reklama bormi, qaysi SDK, moslashtirish bormi? | RC20C da uchinchi tomon reklamasi yo‘q, shaxsiylashtirilgan reklama yo‘q. “Contains ads” uchun dastlabki javob **No**. Kampaniyalar release’da o‘chiq. Ichki Pro/Max targ‘iboti va do‘kon tasvirlarini alohida ko‘ring. Reklama SDK sertifikati savoli ushbu yig‘maga tatbiq etilmaydi. |
| Xarid, obuna, tasodifiy sovrin | Yangi pulli xarid o‘chiq. Oldingi Pro/Max huquqlari o‘qiladi. O‘yin tangalari bor. Real pulga tasodifiy sovrin sotish yo‘li topilmadi. Console’dagi mavjud mahsulotlar **BLOCKED**. |
| Teacher Approved va Store presence | Dasturga qabul yoki sertifikat e’lon qilinmaydi. Ishtirok tanlovi egaga qoladi. “AI Ustoz”, pulli taklif yoki bolalar uchun bulutli hisob va’dalarini rasmlar va matndan chiqarish kerak. |

## SDK, API va Android ruxsatlari

[Versiyalar ro‘yxati](evidence/families-1.0.19-20/sdk-inventory.txt) Gradle `playReleaseRuntimeClasspath` va `pubspec.lock` dan olingan. 113 Android modul koordinatasi, 14 plagin loyihasi va barcha platforma hamda ishlab chiqish bog‘liqliklarini o‘z ichiga olgan 183 Dart paketi bor. Bir modulning bir necha dependency yo‘li bo‘lishi mumkin. Jadval vazifa bo‘yicha guruhlangan. Har bir versiyaning bolalar xizmatiga mosligi yozma tasdiqlangan deb hisoblanmaydi.

| Guruh | RC20C dagi dalil va qaror |
|---|---|
| Flutter, AndroidX, Kotlin, JNI, Material, Lifecycle, Relinker, Okio, Gson, Tink va yordamchi kutubxonalar | Gradle ro‘yxati. Rendering, saqlash, kodlash va platforma ko‘prigi. `flutter_riverpod`, `go_router`, `flutter_math_fork`, `fl_chart`, `intl`, `equatable`, `crypto`, `uuid`, `cupertino_icons` uchun alohida reklama chaqiruvi aniqlanmadi. `lib/main.dart` Google Fonts tarmoq yuklashini o‘chiradi. SDK tranzitivi va qurilma trafigi uchun yakuniy baho **BLOCKED**. |
| Dio, Supabase Flutter, auth, Edge, Storage, WebSocket | `lib/core/network/api_client.dart`, `core/session/authenticated_session_manager.dart`, `core/supabase/supabase_client_service.dart` va `shared/providers/`. Profil, dars, mukofot, media, yordam va tarif. Serverga HTTPS va Realtime. [Supabase xavfsizlik qo‘llanmasi](https://supabase.com/docs/guides/platform/going-into-prod) va [maxfiylik](https://supabase.com/privacy). Ishlov beruvchi shartnomasi, saqlash muddatlari, zaxiralar va loglar **BLOCKED**. |
| Google Sign-In 6.3.0, auth 21.0.0, auth-base, auth-api-phone, FIDO, base, basement, tasks | `core/auth/auth_service.dart`, `features/auth/login_screen.dart` va `AccountAccess`. Google hisob yo‘li yosh tekshiruvidan keyin. [OAuth siyosati](https://developers.google.com/identity/protocols/oauth2/policies) va [Play services ma’lumot yo‘riqnomasi](https://developers.google.com/android/guides/play-data-disclosure). Barcha kutubxonalar ushbu jadvalda qamralmagan. [Eski Google Sign-In’dan o‘tish](https://developers.google.com/identity/sign-in/android/quick-migration-guide) va haqiqiy Google kirishi alohida ish. Mehmon o‘lchovi quyida. Play services UID va identifikatorlari **BLOCKED**. |
| Apple Sign-In, app_links, url_launcher, mathcity_google_web, flutter_web_plugins | Android plagin ro‘yxati va `pubspec.yaml`. Apple uchun xizmat kodi bor, Android kirish ekranida tugma topilmadi. Web yordamchilari alohida platforma. Linklar, Play obunasi va Android intent kirishlari real qurilmada tekshirilsin. |
| SharedPreferences, Secure Storage | `core/storage/storage_service.dart`, `session_credentials.dart`, `guest_progress_store.dart`. Mahalliy progress, parametrlar va egaga bog‘langan navbat. Seans saqlash alohida. Qurilma zaxira nusxasi va eski qurilmadagi tozalashni sinash kerak. |
| Image picker, file picker, record, audioplayers | `core/widgets/media_disclosure.dart`, `features/support/support_screen.dart`, profil. Tanlovdan keyin surat pikseli qayta kodlanadi. Yordamga audio ixtiyoriy. Umumiy fayl tanlash tutor kodida, release’da yo‘l yopiq. Android [foto tanlash](https://developer.android.com/training/data-storage/shared/photopicker) va [User Data](https://support.google.com/googleplay/android-developer/answer/10144311?hl=en) bo‘yicha rad qilish, metadata va SDK trafigi real telefonda **BLOCKED**. |
| WebView Flutter | `lib/features/games/house_game_view_stub.dart` lokal `assets/house_game/index.html` faylini ochadi. JavaScript ko‘prigi bor. Tashqi sahifaga navigatsiya cheklangan. [WebView tavsiyalari](https://developer.android.com/privacy-and-security/risks/insecure-webview-native-bridges) bo‘yicha ichki resurslar va ko‘prik xabarlari alohida nazorat talab qiladi. |
| Gemini va AI Ustoz | [Gemini API shartlari](https://ai.google.dev/gemini-api/terms) dagi yosh cheklovi sabab Play’da tutor yo‘llari, topshiriqlar, tarif va ovoz kanali yopildi. Dio transportga yetkazmaydi. Staging Edge’da ham barcha `/ai/` yo‘llari yopiq. Hozir bolalarga mosligi isbotlangan tashqi AI provayderi tanlanmadi, hech biri ulanmadi. Qurilmadagi izohli misollar ishlaydi. |
| Reklama va billing | [Families reklama SDK dasturi](https://support.google.com/googleplay/android-developer/answer/12955712?hl=en), [Payments](https://support.google.com/googleplay/android-developer/answer/9858738?hl=en) va [izohlar](https://support.google.com/googleplay/android-developer/answer/10281818?hl=en). `PromotionPolicy` release’da kampaniya yoqmaydi. `PaymentPolicy` Play tashqi xarid yo‘lini to‘sadi. IAP paketlari dev ro‘yxatida. DEX’da BillingClient, ML Kit, DataTransport va reklama ID ruxsati topilmadi. Pro va Max CTA ko‘rinadi. Ular xarid kutishini uyg‘otishi mumkin. Bolalarga bosim, soxta chegirma, tashqi yo‘naltirish yoki ishlamaydigan xarid tugmasi yo‘qligini Play o‘rnatmasida tasdiqlash **BLOCKED**. |

[Android ruxsatlari](https://developer.android.com/reference/android/Manifest.permission) bo‘yicha `aapt dump badging` natijasi quyidagicha.

| Manifest | Vazifa |
|---|---|
| INTERNET | Bulutli hisob, sinxronlash va xizmatlar |
| ACCESS_NETWORK_STATE | Tarmoq mavjudligi. Ulanish holatini serverga uzatishning alohida oqimi aniqlanmadi |
| RECORD_AUDIO | Hisobli yordam xabarida ixtiyoriy ovoz. Mikrofon qurilma uchun majburiy emas |
| com.mathcityai.mathcity_ai.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION | AndroidX dinamik receiver uchun ilova darajasidagi himoya |
| Topilmagan | AD_ID, BILLING, CAMERA, aniq va taxminiy joylashuv, SMS, kontaktlar, keng xotira ruxsatlari. Tizim foto tanlagichi baribir tanlangan faylni bera oladi |

## Android tarmoq o‘lchovi

Sinov faqat Android 15 FamiliesQA35 emulyatori va staging uchun. [Android dumpsys](https://developer.android.com/tools/dumpsys) orqali `netstats --poll` dan keyin UID bo‘yicha Rx va Tx yig‘ildi. `ss -nte` bilan shu UID’ning 443-portdagi faol ulanishlari staging hostining DNS natijalari bilan taqqoslandi. Qiymatlar bir o‘lchov davridagi jami baytlar. Qayta yuklashdan keyingi davr alohida.

| Holat | Qabul / yuborish | Qaror |
|---|---:|---|
| RC20B o‘rnatilgach, internet faol, mehmon Home → modul | 0 / 0 bayt | **PASS** shu kuzatuvda paket UID’iga yozilgan trafik va ochiq socket yo‘q. |
| RC20B login va parol bilan Home | 29 958 / 20 566 bayt | Tarmoq ishlashi tasdiqlandi. 7 ta UID socketidan bittasining IP manzili staging DNS javobiga mos. Boshqa socketlar qaysi SDKga tegishli ekani noma’lum. |
| RC20B Realtime va oflayn mini-testdan so‘ng | 188 031 / 106 320 bayt | Oxirgi namunada 5/5 faol socket staging manzili va 443-portga mos. IP umumiy bo‘lishi mumkin. SQL’da test va hamyon yozuvlari tasdiqlandi. |
| RC20C qayta yuklangan emulyatorda mehmon, aviarejim → internet → dars | oldin 0 / 0, keyin 0 / 0 | **PASS** shu vaqt oralig‘ida UID bo‘yicha trafik topilmadi. |

**BLOCKED** — SDKlar kesimida to‘liq kuzatuv. Google tanlash oynasi ochildi va kirishsiz yopildi. Play services o‘z UID’ida ishlashi mumkin. Google OAuth, media va ovozli yordam, haqiqiy qurilma, Play orqali o‘rnatish va uzoq fon faoliyati bo‘yicha alohida trafik tasdiqlanmadi. TLS mazmuni va maxfiy qiymatlar olinmadi. Nolinchi hisoblagich barcha SDKlar ma’lumot yubormasligini isbotlamaydi. [Google Data safety](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en) uchinchi tomon kutubxonalarini ham qamraydi. [Families talablari](https://support.google.com/googleplay/android-developer/answer/9893335?hl=en) bo‘yicha yakuniy muvofiqlik tasdiqlanmadi.

## Data safety

[Play’ning ta’riflari va savol shakli](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en) bo‘yicha dastlabki javoblar. Har bir hudud va tarqatilayotgan boshqa versiyalardagi oqimlar ham hisobga olinadi. Boshqa buildlar yoki production tekshirilmadi.

| Savol | Javob loyihasi |
|---|---|
| Ma’lumot yig‘iladimi yoki ulashiladimi? | Ha. Hisob, test javoblari va progress uzatilishi tekshirildi. Yordam oqimi kodda bor. Ulashish qarori xizmat shartnomasi va SDK tekshiruviga bog‘liq. |
| Barcha ma’lumot tranzitda shifrlanganmi? | Staging API va media uchun HTTPS, Realtime uchun WSS. Barcha SDK trafikini tekshirmasdan “hammasi” degan javob **BLOCKED**. |
| Hisob yaratish usullari | Foydalanuvchi nomi yoki email + parol va Google OAuth. `auth/register_screen.dart`, `core/auth/auth_service.dart` va `mathcity-v1/auth.ts`. Qo‘shimcha autentifikatsiya bilan login, parolsiz telefon yoki boshqa usul Android ekranida tasdiqlanmadi. Mehmon hisob yaratmaydi. |
| Hisobni va bog‘langan ma’lumotni o‘chirish | Ha, ilovada Sozlamalar → hisobni o‘chirish. Server `DELETE /auth/account`. [Google talabi](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en) bo‘yicha tashqi havola ham zarur. Koddagi nomzod [o‘chirish sahifasi](https://mathcity-frontend-admin.vercel.app/delete-account). Jonli sahifa va uning tegishli serveri **BLOCKED**, lokal veb-shakl E2E dalili alohida. |
| Butun hisobni yopmasdan ma’lumot o‘chirish | Mehmon lokal natijalarni o‘chirishi mumkin. Serverdagi alohida ma’lumotlarni o‘chirish uchun ommaviy URL va jarayon **BLOCKED**. Avtomatik 90 kunlik o‘chirish va’dasi yo‘q. |
| Mustaqil xavfsizlik ko‘rigi, tasdiq va nishonlar | Mustaqil audit dalili yo‘q. Tasdiq belgilarini tanlamang. Families talablariga muvofiqlik deklaratsiyasi **BLOCKED**. Hisobotni faqat loyiha egasi tasdiqlashi mumkin. |

### Ma’lumot turlari

“Yo‘q” ilova kodida mazkur oqim aniqlanmaganini bildiradi. “Ixtiyoriy” mehmon bo‘lib hisob ochmasdan foydalanish mumkinligini anglatadi. Hisob ochilganda ID, yosh, hudud va tegishli faoliyat yozuvlari kerak bo‘ladi. “Saqlanadi” uchun ephemeral savoliga **No**. “—” yig‘ish aniqlanmagani uchun qo‘shimcha savol tatbiq etilmasligini anglatadi.

“Yo‘q*” javobi Supabase faqat shartnoma bo‘yicha xizmat ko‘rsatuvchi bo‘lsa va foydalanuvchi boshlagan oshkora yuborish istisnosi qo‘llansa amal qiladi. [Google ma’lumot almashish mezonlari](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en) bo‘yicha mustaqil oluvchilar va reyting ko‘rinishi tekshirilishi kerak. **BLOCKED** tasdiqlanmaguncha tegishli katakni bo‘sh qoldiring.

| Tur | Yig‘ish | Ulashish | Tanlov, vaqt va maqsad | Koddagi dalil |
|---|---|---|---|---|
| Taxminiy joylashuv | BLOCKED | BLOCKED | Hudud foydalanuvchi tanlovidan. IP dan geolokatsiya chiqarilishini tekshirish kerak | `neutral_age_check_dialog.dart`, Supabase va OAuth loglari |
| Aniq joylashuv | Yo‘q | Yo‘q | — | Manifestda GPS yo‘q, `imagePixels` qayta kodlaydi |
| Ism | Ha | BLOCKED | Ixtiyoriy, saqlanadi, profil va reyting | `student_model.dart` displayName va reyting |
| Email manzili | Ha | BLOCKED | Ixtiyoriy, saqlanadi, kirish va tiklash | `auth_service.dart` va Google OAuth |
| Foydalanuvchi ID | Ha | BLOCKED | Ixtiyoriy, saqlanadi, hisob, xizmat va xavfsizlik | Auth UID, login, student ID, reyting, egaga bog‘langan Realtime marker |
| Uy yoki pochta manzili | Yo‘q | Yo‘q | — | `register_screen.dart`, `student_model.dart` |
| Telefon | BLOCKED | BLOCKED | Ixtiyoriy eslatma faollashsa saqlanadi, aloqa | `settings_screen.dart` shartli maydon, server `settings.ts` hozir false, eski profillar mavjud bo‘lishi mumkin |
| Irq yoki etnik kelib chiqish | Yo‘q | Yo‘q | — | Ro‘yxat va profil modeli |
| Siyosiy yoki diniy qarashlar | Yo‘q | Yo‘q | — | Ro‘yxat va profil modeli |
| Jinsiy orientatsiya | Yo‘q | Yo‘q | — | Ro‘yxat va profil modeli |
| Boshqa shaxsiy ma’lumot | Ha | Yo‘q* | Ixtiyoriy, saqlanadi, hisob, yosh cheklovi va moslashtirish | Tug‘ilgan sana, hudud, sinf, rejim, `auth.ts` |
| To‘lov rekvizitlari | Yo‘q | Yo‘q | — | Play Billing o‘chiq, tashqi checkout bloklangan |
| Xarid tarixi | BLOCKED | Yo‘q* | Oldingi obuna saqlanadi, funksionallik. Qurilmadan yangi tranzaksiya ketishi tasdiqlanmadi | `subscription_service.dart`, `play_billing_service.dart`, server `commerce.ts` |
| Kredit bahosi | Yo‘q | Yo‘q | — | Profil va to‘lov modeli |
| Boshqa moliyaviy ma’lumot | Yo‘q | Yo‘q | — | Coin va XP o‘quv mukofoti, pul yechish oqimi aniqlanmadi |
| Sog‘liq | Yo‘q | Yo‘q | — | Profil va manifest |
| Fitnes | Yo‘q | Yo‘q | — | Jismoniy faollik sensori so‘ralmaydi |
| Email xabarlarining mazmuni | Yo‘q | Yo‘q | — | OAuth pochta qutisini o‘qimaydi |
| SMS yoki MMS mazmuni | Yo‘q | Yo‘q | — | Manifest, SMS eslatmasi o‘chiq |
| Ilovadagi xabarlar | Ha | Yo‘q* | Ixtiyoriy, saqlanadi, texnik yordam | `support_screen.dart`, server `support.ts` |
| Rasmlar | Ha | BLOCKED | Ixtiyoriy, saqlanadi, profil va yordam. Avatar boshqalarga ko‘rinishini tekshiring | `MediaDisclosure`, `student_provider.dart`, `support_screen.dart` |
| Videolar | Yo‘q | Yo‘q | — | Yordam foto va ovoz qabul qiladi |
| Ovoz yozuvlari | Ha | Yo‘q* | Ixtiyoriy, yuborilgani saqlanadi, yordam | `MediaUse.supportVoice`, `voice_file_helper_io.dart` |
| Musiqa fayllari | Yo‘q | Yo‘q | — | Audioplayers ijro uchun |
| Boshqa audio | Yo‘q | Yo‘q | — | Yordam mikrofoni yuqorida hisobga olindi |
| Fayl va hujjatlar | Yo‘q | Yo‘q | — | File picker tutor kodida, Play yo‘li yopiq |
| Taqvim voqealari | Yo‘q | Yo‘q | — | Manifestda taqvim huquqi yo‘q |
| Kontaktlar | Yo‘q | Yo‘q | — | Manifestda kontakt huquqi yo‘q |
| Ilovadagi o‘zaro ta’sir | Ha | Yo‘q* | Ixtiyoriy, saqlanadi, funksionallik va o‘quv tahlili | `student_provider.dart` heartbeat, lesson progress, test va o‘yin |
| Ilova ichida qidirish | Ha | Yo‘q* | Ixtiyoriy, funksionallik. Vaqtinchalik ishlov **BLOCKED**, URL loglari tekshirilsin | `lessons_screen.dart` 325–350. Mehmon lokal, hisobli so‘rovda search maydoni bor |
| O‘rnatilgan ilovalar | Yo‘q | Yo‘q | — | `MainActivity.kt` faqat o‘z o‘rnatuvchisini o‘qiydi, to‘liq ro‘yxat so‘ralmaydi |
| Foydalanuvchi yaratgan boshqa kontent | Ha | Yo‘q* | Ixtiyoriy, saqlanadi, funksionallik | Uy qurish o‘yini holati, test javoblari, `learning.ts` |
| Boshqa amallar | Ha | Yo‘q* | Ixtiyoriy, saqlanadi, mukofot va takrorni cheklash | RC20B staging’da urinish, progress, coin tranzaksiyasi va Realtime markeri. Oddiy mashq uchun `practice_operations` |
| Veb ko‘rish tarixi | Yo‘q | Yo‘q | — | O‘yin lokal WebView, tashqi navigatsiya cheklangan |
| Crash loglari | BLOCKED | BLOCKED | Ilovada Crashlytics yo‘q. Mustaqil SDK uzatishi tekshirilsin | `lib/main.dart`, Gradle inventari, lokal adb logcat |
| Diagnostika | BLOCKED | BLOCKED | SDK xatti-harakati va server loglari bo‘yicha dalil yetishmaydi | Google Play services, Supabase, Profile vaqt o‘lchovi lokal |
| Boshqa ishlash ma’lumoti | BLOCKED | BLOCKED | SDK va server kuzatuvi tekshirilsin | Profil rejimida lokal frame va PSS hisoblari |
| Qurilma yoki boshqa ID | BLOCKED | BLOCKED | AD_ID yo‘q. UID hisoblagichi SDK o‘rnatish ID’si, seans ID’si yoki IP ishlatilishini ajratmaydi | Manifest, Google auth, Supabase, `MainActivity.kt` |

Reklama, marketing yoki dasturchi xabarlari maqsadini avtomatik tanlamang. Mahsulot tahlili uchun heartbeat ishlatilishi, SMS eslatma va tarif takliflarining amaldagi maqsadi xizmat egasi bilan tekshirilsin. O‘quv tahlili va progress ko‘rsatishni Play’dagi Analytics maqsadiga moslash uchun ichki ishlatish tasdig‘i kerak.

## Closed Testing uchun matn (`1.0.20+21` · RC21)

> **Muhim:** Ushbu yopiq sinov (RC21) **`szloqepqhpaydjfjaedw` Staging** backend’iga ulangan. Production bazasiga ulanmagan.

### Reliz izohi · uz-UZ

> Darslar, mashqlar va mini-testlarni internetsiz ishlating. Pastki menyu o‘rtasiga oflayn **Ustoz** bo‘limi qaytarildi (generativ AI yo‘q — faqat tayyor bosqichma-bosqich tushuntirishlar). Hisobga kirgandan keyin ilova yopilib qayta ochilganda (internetsiz ham) hisob saqlanib qoladi — faqat «Chiqish» bosilganda chiqadi. Profil «Haftalik faollik» kesilishi tuzatildi, seriya barcha ekranlarda birxillashtirildi, e’lon va kunlik mukofot oynalari uchun 5 daqiqalik umumiy tanaffus qo‘shildi, qo‘llab-quvvatlash yozuv maydoni yangilandi. Ushbu yig‘mada yangi pulli xaridlar va tashqi AI o‘chiq.

### Google Play Families Policy · Billing qarori (egadan tasdiq kutilmoqda)

Hozir `RC21` da `in_app_purchase_android` (`InAppPurchasePlugin`) `dev_dependencies` ichida saqlangan va Play release’dan chiqarilgan (`BillingClient` va `DataTransport` DEX’da yo‘q), lekin UI’da Pro/Max «Google Play orqali obuna» tugmalari ko‘rinadi (`PLAY_BILLING_ENABLED=false` sababli disabled). Families Policy bo‘yicha ikki yo‘l:
1. **Tavsiya (yopiq sinov uchun):** Bolalar/Families closed-test yig‘masida ishlamaydigan xarid tugmalarini yashirish (barcha dars/mashq/Ustoz bepul ochiq). `BillingClient`/`DataTransport` SDK trafigi ham bo‘lmaydi.
2. **Pulli obuna yoqish:** `in_app_purchase_android` ni `dependencies` ga qaytarish, `PLAY_BILLING_ENABLED=true`, Play Console mahsulotlari + merchant hisobi + Parental Gate + `BillingClient`/`DataTransport` Data Safety deklaratsiyasi va real telefon proxy trafigi auditini yakunlash.

### Testerga yo‘riqnoma

1. Alohida test qurilmasi va sun’iy hisobdan foydalaning. O‘rnatish manbasi va versiyani yozing (`1.0.20+21`, staging APK/AAB). [Telefon bo‘yicha to‘liq qadamlar](FAMILIES_STAGING.md#mac-orqali-sinash-tartibi).
2. **Sessiya saqlanishi:** hisob bilan kiring, ilovani yopib qayta oching (onlayn va aviarejimda). Hisobdan chiqib ketmasligi kerak. Faqat **«Chiqish»** bosilganda chiqsin.
3. **Ustoz paneli:** pastki menyu o‘rtasidagi **Ustoz** bo‘limini oching (internetsiz ham). Sinfni tanlang, mavzu qidiring, bosqichma-bosqich tushuntirishlarni ko‘ring. **Mashqlar** Asosiy ekrandan ochiladi.
4. **Profil va seriya:** «Haftalik faollik» ustunlarida overflow yo‘qligini va seriya Home, Profil hamda Kunlik mukofotda bir xil ekanini tekshiring (150% shriftda ham).
5. **Kunlik mukofot va e’lonlar:** X tugmasi o‘ng yuqorida ekanini, 5 daqiqa ichida ilova qayta ochilganda qayta chiqmasligini tekshiring.
6. **Qo‘llab-quvvatlash:** yangi keng shisha yozuv maydonini (yuqorida matn, pastda rasm/emoji/mikrofon/yuborish) klaviatura ochilganda tekshiring. Yangi ovozli xabar yuborib tinglang.
7. Xatoda qurilma, Android versiyasi, vaqt, qadam, kutilgan va haqiqiy natija, **PASS / FAIL / BLOCKED** yozing. Maxfiy ma’lumot, token yoki bolaga oid haqiqiy ma’lumot yubormang.

### Yuklashdan oldingi ro‘yxat

- [x] RC21 (`1.0.20+21`) `flutter analyze`, `660/660` test, `admin` check/test, `web_account_deletion` `7/7` PASS.
- [x] Staging katalog pariteti (`15` modul, `411` dars, `6 299` savol, `0` farq) PASS.
- [x] Staging rate-limit (`mathcity-v1` v19/v20, `mathcity-admin` v5) va Admin → Realtime → student WS sinovi PASS.
- [ ] Haqiqiy Android 10 va kam quvvatli zamonaviy telefonda Profile/FPS o‘lchovi, Google kirishi, ovozli xabar yozib yuborish va per-SDK trafik auditi.
- [ ] Billing bo‘yicha yuqoridagi 1- yoki 2-qarorni tanlash.
- [ ] Ommaviy privacy policy va o‘chirish havolasi, do‘kon matni, Target audience, Ads, Data safety, IARC va App access’ni egasi ko‘rib chiqishi.
- [ ] Alohida ruxsat olmaguncha Play’ga yuklamaslik. Staging AAB’ni production sifatida ishlatmaslik.

---

## RC27 (`1.0.26+27`) · Closed Testing yakuniy to‘plami (2026-12-26)

> **Muhim eslatma:** Ushbu RC27 yig‘masi **`szloqepqhpaydjfjaedw` Staging** backend’iga ulangan. Play Console formalarini agent tasdiqlamaydi; **BLOCKED** va **FAIL** (jumladan, ochiq Privacy Policy URL’ini deploy qilish) yopilgandan so‘ng egasi o‘zi tasdiqlaydi.

### 1. Target audience & content — RC27 yakuniy javoblar loyihasi

| Play Console savoli | RC27 javobi | Izoh / Holat |
|---|---|---|
| Target age groups | **6–8, 9–12, 13–15, 16–17** (+ 18+ agar kattalar auditoriyasini ham maqsad qilsangiz) | 5 yosh va kichik — **NO**. 1–11-sinf darslari, bolalar va o‘smirlar UI mavjud. |
| Appeal to children? | **Yes** | `kids_home_screen.dart`, matematik o‘yinlar, rangli darslar. |
| Contains ads? | **No** | Reklama SDK, `AD_ID` va release kampaniyalari (`PromotionPolicy.enabled == false`) yo‘q. |
| In-app purchases? | **No (RC27 Families bepul build)** | `FamiliesPolicy.hidePurchases == true`, `PLAY_BILLING_ENABLED=false`, `InAppPurchasePlugin` va `BillingClient` DEX’da yo‘q. Barcha 411 dars, 6 299 savol va oflayn Ustoz AI bepul ochiq. |
| Login required? | **No** | Mehmon rejimi (`Hisobsiz davom etish`) majburiy loginsiz barcha darslar, o‘yinlar va oflayn Ustoz AI’ni ochadi. |
| Neutral age screen | **Yes** | Bulutli hisob yaratishdan oldin neytral tug‘ilgan sana va hudud tekshiruvi (`RegionalConsentPolicy`: kamida 16, UZ/KZ/OTHER uchun 18). |
| Generative / third-party AI | **No (RC27 oflayn rejim)** | Standart Ustoz AI **100% qurilma ichida** ishlaydigan qoidaga asoslangan «aqlli matematik yordamchi» (`USTOZ_AI_CLAUDE_ENABLED=false`, `0` bayt tashqi AI trafigi). |

### 2. Data safety — RC27 yangilangan holat

- **Uchinchi tomon AI ulashilishi:** **Yo‘q** (RC27’da Anthropic Claude API flag bilan o‘chiq — `0` bayt yuboriladi).
- **To‘lov / Billing SDK:** **Yo‘q** (`BillingClient`, `DataTransport` DEX’da yo‘q).
- **ML Kit / Reklama ID:** **Yo‘q** (`MlKit`, `AD_ID`, `CAMERA`, GPS manifest va DEX’da yo‘q).
- **Yig‘iladigan ma’lumotlar (faqat hisob ochgan 18+ UZ / 16+ foydalanuvchilar uchun, ixtiyoriy):**
  - *Personal info:* Name (displayName/taxallus), Email address, User IDs, Other info (tug‘ilgan sana, hudud, sinf).
  - *Messages / Photos / Audio:* In-app messages (faqat Support chat), Photos (ixtiyoriy profil/support rasmi — EXIF/GPS olib tashlanadi; reytingda boshqalarga `avatarUrl: null`), Voice recordings (ixtiyoriy Support ovozli xabar).
  - *App activity:* App interactions, In-app search history, Other user-generated content (dars progressi, mini-testlar, 3D uy qurish, tanga/XP).
- **Hali `BLOCKED` (egasi tasdiqlashi shart):**
  - Real Android telefonda barcha SDK’lar (xususan Google Play Services / OAuth) bo‘yicha to‘liq tarmoq trafigi auditi.
  - Ochiq Privacy Policy URL (`https://mathcity-frontend-admin.vercel.app/privacy-policy`) hozircha `2026-12-24` dagi eski nusxani ko‘rsatmoqda (Vercel `main` branch’dan ishlayapti) — Play’ga yuborishdan oldin yangilangan `admin/privacy-policy.html` ni deploy qilish shart (**FAIL**).

### 3. Release Notes — O‘zbekcha (`uz-UZ`)

> MathCity AI Families (1.0.26) — Yopiq sinov yangilanishi:
> • Yangi oflayn **Ustoz AI** — internetsiz va API kalitsiz ishlaydigan aqlli matematik yordamchi (to‘rt amal, kasr, foiz, daraja va ildiz, chiziqli/kvadrat tenglama, perimetr/yuza hamda 411 ta darsdan mavzu tushuntirishlari).
> • Barcha 1–11-sinf darslari (411 ta dars, 6 299 ta savol), mashqlar, mini-testlar va matematik o‘yinlar bepul ochiq.
> • Mehmon rejimida ro‘yxatdan o‘tmasdan o‘qish va xohishga ko‘ra mini-test natijalarini qurilmada saqlash imkoniyati.
> • Hisobga kirganda seans yopilib qayta ochilganda saqlanib qoladi, 24 soatlik kunlik mukofot va tezkor interfeys yaxshilandi.

### 4. Release Notes — English (`en-US`)

> MathCity AI Families (1.0.26) — Closed Testing Update:
> • New offline **Ustoz AI** smart math helper working 100% on-device with no internet or API key (arithmetic, fractions, percentages, powers & roots, linear/quadratic equations, perimeter & area, plus topic explanations from 411 bundled lessons).
> • All 411 lessons (Grades 1–11), 6,299 questions, practice exercises, mini-tests, and math games are open for free with no in-app purchases or ads.
> • Guest Mode lets learners study immediately without an account, with optional on-device test progress saving.
> • Improved session persistence, strict 24-hour daily rewards, updated in-app privacy documentation, and smoother UI performance.

### 5. Closed Testing — Testerlar qo‘llanmasi

1. **O‘rnatish:** Google Play Closed Testing havolasi (yoki staging APK) orqali `1.0.26+27` versiyasini o‘rnating. Haqiqiy bolaning shaxsiy hujjatlari yoki bank ma’lumotlarini kiritmang.
2. **Mehmon rejimi (internetsiz ham):** *«Hisobsiz davom etish»* ni bosing → Asosiy ekran, Darslar (1–11-sinf), Mashqlar, mini-test va o‘yinlarni sinab ko‘ring.
3. **Oflayn Ustoz AI:** Pastki menyu o‘rtasidagi **Ustoz AI** bo‘limini oching (aviarejimda ham). Quyidagilarni sinab ko‘ring: `2x + 6 = 16`, `x^2 - 5x + 6 = 0`, `3/4 + 2/5`, `250 ning 20% i`, `kvadrat tomoni 5 perimetri`, `Kasr nima?`, `10 / 0`, `Ob-havo qanday?`. Har birida aniq qadamlar, `Javob:` bloki va noma’lum savolda *«Bu savolni hali yecha olmayman»* chiqishini tekshiring.
4. **Hisob (18+ UZ / 16+ boshqa hududlar):** Google yoki Email bilan kiring, ilovani yopib qayta oching (onlayn va oflayn) — hisobdan chiqib ketmasligini tekshiring.
5. **Kunlik mukofot & Support:** 24 soatlik taymerni, Support chatda matn/rasm/ovozli xabarni va klaviatura ochilganda layout buzilmasligini tekshiring.
6. **Xato haqida xabar:** Qurilma modeli, Android versiyasi, qadam va skrinshotni `antigrativyuchun@gmail.com` ga yuboring.

---

## RC30 (`1.0.29+30`) · Oflayn rasm OCR, yagona bilim bazasi va Data Safety yangilanishi (2026-12-26)

- **Yangi Android ruxsatlari:** **0 ta yangi xavfli ruxsat!** (`CAMERA`, `READ_MEDIA_IMAGES`, `READ_EXTERNAL_STORAGE`, `AD_ID`, `BILLING` manifestda YO‘Q.)
  - Galereya: Android tizim Photo Picker (`image_picker_android`).
  - Kamera: Android tizim kamerasi `MediaStore.ACTION_IMAGE_CAPTURE` (`<queries>` ichida faqat package visibility e’lon qilingan — runtime `CAMERA` ruxsati talab qilinmaydi).
- **Oflayn OCR kutubxonasi:** `cz.adaptech.tesseract4android:tesseract4android:4.9.0` (Apache 2.0, Tesseract 5.5.1 + `tessdata_fast/eng.traineddata`, **16 KB ELF** mos, **0 ta ML Kit / DataTransport / telemetriya / tarmoq chaqiruvi**).
- **Data safety ta’siri (`Photos`):** Ustoz AI rasm OCR’da surat **faqat qurilma RAM’ida** qayta ishlanadi va **hech qaysi serverga yuborilmaydi** (ephemeral on-device processing — Data safety’da *Collected = No* for Ustoz AI OCR; `Photos` faqat hisobli foydalanuvchining ixtiyoriy profil/support rasmi uchun yig‘iladi).
- **Ochiq Privacy Policy eslatmasi:** `admin/privacy-policy.html` RC30 o‘zgarishlari bilan **`feat/families-rc21-staging`** branch’ida yangilandi; `main` / Vercel’ga chiqarish egasining alohida ruxsati bilan bajariladi.
