# MathCity AI — yakuniy optimizatsiya va Closed Testing holati

> **Yangilanish, 2026-12-25.** [Families sinovlari va yangi staging fayllari](FAMILIES_STAGING.md) so‘nggi lokal holatni ko‘rsatadi. Quyidagi C bo‘limidagi `CLOSED-TESTING` fayllari va ularning nazorat summalari avvalgi yig‘ilmaga tegishli.

**Sana:** 2026-12-25 · **Branch:** `fix/remove-mlkit-and-staging-oauth-helper` · **Qaror:** lokal Staging artefakti tayyor; Play Console amallari egasida.

## A. Hosting va Netlify

| Tekshiruv | Holat | Dalil |
|---|---|---|
| Frontend konfiguratsiyasi | PASS | `netlify.toml`, `scripts/netlify-preview.sh`, va faqat shu skript ishlatgan `scripts/staging-public.json` olib tashlandi. |
| Backend konfiguratsiyasi | PASS | CLI dependency, deploy workflow yoki faol source config topilmadi. |
| Vercel routelari | PASS | `/`, `/privacy-policy`, `/delete-account`, `/backend-config.js` HTTP 200; config Production Supabase hostiga qaraydi. Key log qilinmadi. |
| Vercel Preview Staging env | PENDING USER ACTION | Dashboard env tekshirilmagan. Preview Staging Supabase ishlatishini tasdiqlang. |
| Eski Netlify loyihalarini uzish/o‘chirish | PENDING USER ACTION | Dashboard/App settings’iga kira olmadim; PR #19’da eski checklar qizil. |
| GitHub webhook va branch protection | PASS | Frontend repo webhook ro‘yxati bo‘sh; main’da protection va required-check ruleset yo‘q. |

PR #19’da `Header rules`, `Pages changed`, `Redirect rules` checklari `mathcitai` va `mathcityai` uchun FAILURE; `Vercel Preview Comments` PASS. Repo fayllarini o‘chirish provider integration’ni avtomatik uzmadi.

PR #13 checklarida Netlify `mathcity-backend` va `mathcity-admin-nemagov` preview’lari ham uchradi: deploy-preview checklari PASS, Header/Pages/Redirect checklari SKIPPED. Bular dastlab berilgan `mathcitai`/`mathcityai` ro‘yxatidan tashqari. Dashboard’da repo/domain/redirect ishlatilishini tekshirmasdan o‘chirmadim; faqat shu workspace’dagi MathCity project ekanini tasdiqlasangiz, tegishli repo linkini uzing.

Netlify dashboard’da `mathcitai` va `mathcityai` loyihalarining har birida avval **Project configuration → Domain management**’dan primary/custom domain va DNS’ni tekshiring. OAuth callback, Supabase Auth redirect/CORS, Privacy Policy, Account Deletion, API yoki Storage undan foydalanmayotganini tasdiqlang. So‘ng **Project configuration → Developer settings → Continuous deployment → Repository → Manage repository → Unlink current repository** ni tanlang. Faqat shundan keyin **Project configuration → Configuration → Danger zone → Delete project** orqali o‘chiring va tasdiqlash oynasidagi so‘rovni bajaring. Yangi Netlify interfeysida **Manage** ichidan `Danger zone` sozlamasini qidiring. Tashkilot bo‘yicha GitHub App’ni uninstall qilmang; faqat ushbu MathCity repo ruxsatini olib tashlang. [Repo unlink tartibi](https://docs.netlify.com/build/git-workflows/repo-permissions-linking/) · [Project settings va o‘chirish](https://docs.netlify.com/manage/projects/overview/) · [Domain boshqaruvi](https://docs.netlify.com/manage/domains/get-started-with-domains/).

Backend branch’da eski Express `/admin` static route olib tashlandi, Render Admin origin CORS allowlist’dan chiqarildi. `npm run admin` o‘rniga `npm run admin:local` faqat 127.0.0.1’ga bind qiladi. `mathcity-ai-admin.onrender.com` HTTP 503 qaytardi. Backend Production deploy qilinmagani uchun deployed route va Render env hali owner tomonidan tekshirilishi kerak.

## B. Android performance

Profil build Staging config bilan Android 15/API 35, Pixel 2 AVD, 1080×1920, 2 vCPU, headless SwiftShader renderer’da o‘lchandi. AVD Mac host CPU/GPU ishlatadi; real past quvvatli telefon emas.

| AVD guest RAM | Cold start, 3 marta (ms) | Median (ms) | PSS 5s dan keyin (KB) | RSS (KB) | Warm resume (ms) |
|---:|---:|---:|---:|---:|---:|
| 2 GB (2,532,240 KB) | 1348 / 1124 / 1224 | 1224 | 162325 | 261096 | 237 |
| 3 GB (3,047,312 KB) | 1314 / 1008 / 1303 | 1303 | 152952 | 278480 | 182; state UNKNOWN |
| 4 GB (4,015,292 KB) | 1288 / 1080 / 1360 | 1288 | 156084 | 280324 | 253 |

`dumpsys gfxinfo` har AVD’da bitta birinchi frame qaytardi (101–300 ms); bu scroll/FPS ko‘rsatkichi emas. ADB screenshot/UI hierarchy osilib, lesson/mini-test navigatsiyasini sinab bo‘lmadi.

**Optimization: NOT TESTED.** Trace kod bottleneckini ajratmadi, shuning uchun tasodifiy UI o‘zgarishi kiritilmadi. 3 GB 182 ms faqat intent foreground wait; Android LaunchState UNKNOWN edi. Peak RAM/CPU, scroll, API latency, offline reconnect, battery, AI voice/image, crash/ANR soak va fizik 2/3/4 GB telefonlar NOT TESTED. AAB’dagi yirik asset’lar: NotoColorEmoji 4,742,308 B; New Year logo PNG 1,955,160 B; guest curriculum JSON 1,791,312 B. Sifat yoki offline darslarni buzmaslik uchun ular o‘zgartirilmadi.

## C. Closed Testing APK/AAB

| Fayl | Hajmi | SHA-256 |
|---|---:|---|
| `MathCity-AI-CLOSED-TESTING.apk` | 95,754,500 B | `95431df01db755a032ed66d71e31c83ce986a7004127ebeb1b16ef00db572580` |
| `MathCity-AI-CLOSED-TESTING.aab` | 91,916,698 B | `56264fef596cf123e072ba558aabd06f03b7ea44b1cf74a540a9b6bf153dfa6e` |


AAB ichida Staging host `szloqepqhpaydjfjaedw.supabase.co` bor, Production host `jorlwvnjbbzxtvhqcggo.supabase.co` yo‘q. Play Console upload qilinmadi. VersionCode 20 bo‘shligi va fingerprint upload cert’ga mosligi PENDING USER ACTION.

## D. Bolalar maxfiyligi va Data Safety

| Talab | Holat |
|---|---|
| Neutral age screen va Guest Mode source yo‘li | PASS — oldingi source/unit test va Staging dalillari bor. |
| Guest barcha SDK trafiki jimligi | NOT TESTED — avvalgi 1.0.19 UID counters 0/0, ammo DataTransport/delayed SDK payload tekshirilmagan. |
| AD_ID / ML Kit | PASS — yakuniy APK’da AD_ID yo‘q; ML Kit oldingi source o‘zgarishida olib tashlangan. |
| Google Play Billing | PASS — Play build’da OFF. |
| Data Safety yakuniy formasi | BLOCKER — SDK/data flow/retention/deletion to‘liq sign-off yo‘q; dalilsiz `No` tanlamang. |
| Target audience | PENDING USER ACTION — ko‘zlangan guruhlar: 6–8, 9–12, 13–15, 16–17, 18+; Console attestatsiyasi kiritilmagan. |
| Privacy Policy / Account Deletion URL | PASS — HTTP 200; authenticated deletion E2E bajarilmagan. |

Families policy, SDK, webview, AI/photo/voice flow, eski artifact va delete behavior’ni dalil bilan solishtiring. [Families](https://support.google.com/googleplay/android-developer/answer/9893335) · [Data Safety](https://support.google.com/googleplay/android-developer/answer/10787469) · [Target audience](https://support.google.com/googleplay/android-developer/answer/9867159).

## E. Testlar, backup, CI

| Tekshiruv | Natija |
|---|---|
| Flutter analyze | PASS — 0 issue |
| Flutter unit/UI tests | PASS — 467 non-golden + 136 golden = 603; assertion o‘chirilmagan |
| Admin check/test/build | PASS |
| Backend Jest | PASS — 1324, 6 skipped |
| Backend TypeScript build | PASS |
| DB integration Jest | NOT TESTED — DATABASE_URL yo‘q; oldingi private restore sinovidagi 7/7 alohida dalil |
| Production backup/local restore | PASS — 28 checksum, 6 migration, 19 aggregate; 15 Storage object SHA/size mos |
| Managed Auth/Storage recovery | BLOCKER — hosted restore sinovi yo‘q |
| Staging | PASS — ruxsatli 14 migration, mathcity-v1 v13; sintetik test account’lar tozalangan |
| Production | PASS — bu ishda migration, Hook, deploy yoki ma’lumot yozish qilinmadi |
| GitHub Actions | PASS — PR #19 head `71fa36f1`, run `51774319234`: Ubuntu Flutter/Admin/secrets PASS; macOS golden 136/136 va iOS unsigned compile PASS. Build/publish jobs PR’da SKIP. PR #13 head `6edaf1c3`, run `51770792660`: legacy build/test/audit, secrets, Deno va local SQL PASS; migration/Edge deploy jobs PR’da SKIP. Netlify provider check’lari PR #19’da alohida FAIL. |

Jest testlari synthetic RAG fixture qoldirdi; faqat test yaratgan fixture diff va .DS_Store boshlang‘ich Git holatiga qaytarildi.

## F. Egasi bajaradigan Closed Testing amallari

1. Play Console → Test and release → Latest releases and bundles: versionCode 20 va upload certificate’ni tekshiring.
2. App content → Target audience and content: haqiqiy auditoriyani tanlab Families savollarini dalil bilan belgilang.
3. App content → Data safety / Ads / App access / Privacy policy / Account deletion’ni real flow bilan moslang. Data Safety hozir yakuniy emas.
4. Test and release → Testing → Closed testing → Create track: country, email tester list, Staging AAB, release notes. Egasi preview/confirm/upload tugmasini o‘zi bajarsin.
5. 15–18 tester taklif qiling; 12+ tester opt-in bo‘lib qolganini har kuni tekshiring. 14 kun uzluksiz opt-in talabini uzmang, kundalik feedback va crash’larni qayd eting. [Google test talabi](https://support.google.com/googleplay/android-developer/answer/14151465).

## G. Tuzatilgan va tekshirilgan nuqtalar

| Holat | Ish | Dalil |
|---|---|---|
| PASS | Netlify manifesti va preview build script olib tashlandi | Frontend git diff; netlify-only staging config ham olib tashlandi. |
| PASS | Backend Express `/admin` static portal route olib tashlandi; legacy Render Admin origin CORS’dan chiqarildi | `tests/securityCors.test.ts`: Vercel/API allow, eski Render Admin reject va `/admin` 404 testlari. |
| PASS | Backend local Admin preview faqat `127.0.0.1` ga bind qiladi | `src/adminServer.ts`; command `admin:local` deb nomlandi. |
| PASS | Admin release test’i cwd’dan qat’i nazar o‘z fixture’larini topadi | Admin check, test, build local PASS. |
| PASS | Pixel/golden testlar CI’da saqlanadi, Linux’dan mustaqil macOS job’ga ajratildi | 467 non-golden + 136 golden = 603 local PASS. |
| PASS | macOS golden raster farqini tuzatish | Run `51770794971` macOS 15’da 55/136 baseline’da faqat chekka/font antialias farqini topdi. `MacRasterComparator` har macOS runner’da ishlaydigan qilindi; 0.5% pixel cap, 32/channel cap, edge-only va jami xato limiti saqlanadi. Local 136 golden va run `51774319234` macOS 136 golden PASS; baseline rasmlari o‘zgarmadi. |
| NOT TESTED | Flutter runtime performance “fix” | ADB frame trace bottleneck ajratmadi; tahminsiz performance code o‘zgartirilmadi. |

### Auth va shaxsiy ma’lumotlar xavfsizligi

| Nazorat | Holat |
|---|---|
| Neutral age check’dan oldin OAuth/account yaratish | PASS — Flutter source yo‘li login va register’dan oldin tekshiradi. |
| 16+ cloud account policy | PASS — app/server source talabi mavjud; Production Auth Hook o‘chiq bo‘lgani sabab Production enforce holati BLOCKER. |
| Guest cloud AI | PASS — guest tutor lokal javob yo‘lidan foydalanadi; staging Guest’da kuzatuvdagi UID network counter 0/0. Barcha SDK va delayed trafik jimligi NOT TESTED. |
| Production’dagi 22 yoshi tasdiqlanmagan profil, shu jumladan 4 Pro/Max | BLOCKER — to‘lov huquqi va yosh dalili hal bo‘lmaguncha ommaviy o‘zgarish/o‘chirish qilinmadi. |
| Account deletion | PENDING — URL 200 va endpoint source mavjud, lekin authenticated E2E, media retention va barcha processor o‘chirishlari tasdiqlanmagan. |

### Data Safety draft — tasdiqlanmagan javoblar

Bu jadval Play Console’ga kiritilgan yakuniy javob emas. `PENDING` bo‘lsa dalil yetishmaydi; bu joylarda `No` tanlamang.

| Data turi | Source va oqim bo‘yicha topilma | Guest/required/purpose | Share, shifrlash, retention va deletion |
|---|---|---|---|
| Ism, username va profil | `student_model.dart` va profile/account API: account profili mavjud. | Account ixtiyoriy emas; profilni yaratish va o‘quv natijasini bog‘lash. Guest’da account profili yo‘q. | Backend/Supabase recipient va processor classification’i PENDING; HTTPS yo‘li bor. Retention va deletion to‘liq E2E PENDING. |
| Email va user ID | `auth_service.dart`: email/Google identity va account ID ishlatiladi. | Cloud sign-in uchun kerak; Guest’da login yo‘q. | Identity provider/backend processor tafsiloti PENDING; transit TLS. Retention/delete cross-system PENDING. |
| Tug‘ilgan sana, yosh, hudud | `auth_service.dart`, `register_screen.dart`: yosh eligibility uchun DOB/hudud login oldidan olinadi va cloud signup bilan uzatiladi. | Account ochish eligibility maqsadi; Guest tanlaganda account signup bo‘lmaydi. | DOB qayerda saqlanishi va qancha saqlanishi, server loglari va deletion holati PENDING. |
| Telefon | `student_model.dart` schema’da optional `phone` bor; Play build’da real UI/API collection holati to‘liq tekshirilmagan. | PENDING. | PENDING. |
| Rasm/foto | AI Teacher image picker va `/ai/chat/image`; Support rasm attachment yuboradi. | Foydalanuvchi tanloviga bog‘liq, optional; AI/support funksiyasi. | API va ehtimol AI/support processor’ga yuboriladi; processor identity/retention/delete PENDING. TLS endpoint ishlatiladi. |
| Ovoz | Support’da record + multipart upload; AI’da speech-to-text/microphone library mavjud. | Optional, foydalanuvchi bosganda. Guest AI offline yo‘li cloudga yubormaydi; OS speech SDK oqimi ayrıca tekshirilmagan. | Backend, OS speech va processor retention/share bo‘yicha PENDING; support upload TLS. |
| AI yozishmalari | AI chat/history endpointlari serverdan conversation/message’larni o‘qiydi, yuboradi va o‘chiradi. | Optional feature; guest local tutor. | Backend/AI vendor recipient’i, saqlash muddati, report feedback va cascade deletion PENDING. |
| Dars progressi, javoblar, coin/XP va o‘yinlar | `student_provider.dart`, lesson/progress API va local Guest session. | Guest’da qurilmada saqlanadi; signed-in account’da sync qilinadi. O‘quv funksiyasi. | Account-linked sync va server side retention/deletion PENDING; cloud transport HTTPS. |
| Purchase/subscription/entitlement | Ushbu Play flavor’da Billing OFF; eski account va boshqa tarqatilgan 1.0.18+19 holatida entitlement data mavjud. | Joriy build’da yangi Play purchase yo‘q; existing account entitlement tekshiruvi bo‘lishi mumkin. | Play form barcha tarqatilgan versiyani qamrashi kerak; purchase/entitlement data classification va processor PENDING. |
| App interactions/support | Support messages, AI interactions va o‘quv oqimlari endpoint orqali qayd qilinishi mumkin. | Feature ishlatilganda; Guest’da support/cloud AI yo‘li ham alohida tekshirilsin. | Server log/DB, retention, deletion va processor list PENDING. |
| Diagnostika/crash | Direct dependency ro‘yxatida maxsus crash analytics SDK topilmadi; Play Services/DataTransport va kechikkan SDK trafik to‘liq ko‘rilmagan. | PENDING, barcha build/SDK’lar bo‘yicha. | Tarmoq payload va diagnostika retention PENDING. |
| Device identifier | Final APK’da `AD_ID` permission yo‘q; ML Kit build artefaktida yo‘q. | Tracking yo‘qligini butun SDK traffic auditisiz tasdiqlab bo‘lmaydi. | SDK va Android system ID recipient classification PENDING. |

**Qolgan blockerlar:** Netlify dashboard unlink/delete; Render’dagi legacy `mathcity-ai-admin` service/environment tekshiruvi; Vercel Preview’ning Staging env’i; fizik qurilma E2E; Data Safety/Families attestatsiyasi; versionCode/upload-certificate mosligi; managed recovery. Production merge/deploy va Play publish qilinmadi.

### Dashboard amallari

1. **Netlify:** `mathcitai` va `mathcityai` uchun yuqoridagi verified domain/OAuth/API checklist’ni tekshirgach, har biridan repository’ni Unlink qiling, so‘ng Danger zone → Delete project. PR #13’da ko‘ringan `mathcity-backend` va `mathcity-admin-nemagov`’ni ham Netlify dashboard’da MathCity-owned ekanini va aktiv domain/redirect/API vazifasi yo‘qligini tekshiring; faqat shunday bo‘lsa repository’ni unlink qiling, so‘ng loyiha o‘chirishni hal qiling. MathCity frontend/backend repo access’ini zarur bo‘lsa alohida olib tashlang; organization-wide Netlify GitHub App’ni uninstall qilmang.
2. **Render:** Dashboard → `mathcity-ai-admin` web service → **Settings** → sahifa pastidagi **Delete Web Service**. Faqat Vercel Admin va API aloqalari tasdiqlangach shu xizmatni o‘chiring; `mathcity-ai-api`, `mathcity-ai-web`, database yoki boshqa resource’ni tanlamang. Hozir Render URL 503 qaytardi; bu uning service/env holatini yakka o‘zi aniqlamaydi. [Render Dashboard](https://render.com/docs/render-dashboard) · [Render service deletion](https://render.com/docs/cli-reference).
