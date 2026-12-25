# MathCity AI — Google Play checklist

2026-12-25 · **BLOCKER** · `com.mathcityai.mathcity_ai` · `1.0.19+20`

Joriy Closed Testing Staging APK/AAB va checksum uchun [FINAL_OPTIMIZATION_REPORT.md](FINAL_OPTIMIZATION_REPORT.md) ni ko‘ring. Eski production artifact’lar pastdagi tarixiy jadvalda qolgan; yangi AAB Play Console’ga yuklanmagan.

## Lokal fayllar

| Artefakt | SHA-256 |
|---|---|
| `MathCity-AI-PlayMarket-v1.0.19.apk` | `13c2aa94f96b461a4220af3edb997740ae78345cd79ce51cfbe2cdd674a4b8b8` |
| `MathCity-AI-PlayMarket-v1.0.19.aab` | `c7444eb39dabc8e4d54feec37bf02e0c8c0004b4025e991dd9907b55748185ad` |
| `MathCity-AI-STAGING-v1.0.19.apk` | `95431df01db755a032ed66d71e31c83ce986a7004127ebeb1b16ef00db572580` |

**PASS** — Local release signature va 16 KB native alignment tekshirildi. Play Console’dagi versionCode 20 va upload-key mosligi tasdiqlanmagan. Production AAB upload qilinmadi.

## Konsol egasi bajaradigan ish

1. **PENDING USER ACTION** — Play Console → Test and release → Latest releases and bundles’da code 20 mavjudligini tekshiring. Agar ishlatilgan bo‘lsa keyingi bo‘sh kod bilan qayta build kerak.
2. **PENDING USER ACTION** — Play App Signing’dagi upload certificate SHA-256’ni local sertifikat bilan solishtiring.
3. **PENDING USER ACTION** — App content’da Privacy policy, Target audience and content, Ads, App access, Data safety va account deletion ma’lumotlarini tekshiring.
4. **NOT TESTED** — Closed testing, tester feedback, 14 kunlik talab va Production access jarayoni.

## Qat’iy chegaralar

**BLOCKER** — Haqiqiy qurilma va Play’dan o‘rnatilgan nusxa bilan yakuniy test bajarilmagan. Production Auth Hook va billing OFF. Deklaratsiyalarni egasi tasdiqlamaguncha va ochiq blockerlar yopilmaguncha release yuklamang.

## Closed Testing manual runbook

1. **Version va imzo:** Test and release → Latest releases and bundles’da versionCode 20 band emasligini tekshiring. App integrity → App signing’da upload certificate SHA-256’ni lokal artefakt bilan solishtiring.
2. **Target audience:** App content → Target audience and content’da haqiqiy auditoriya uchun 6–8, 9–12, 13–15, 16–17 va 18+ guruhlarini belgilang. 5 va undan kichik yoshni hozircha qo‘shmang. Bolalarga mo‘ljallangan app sifatida Families savollarini dalil bilan to‘ldiring.
3. **App content:** Privacy policy va account deletion URL’lari mos ekanini tekshiring. Ads, App access va Data safety deklaratsiyalarini SDK/data-flow audit bilan solishtiring. Test reviewer login talab qilsa, shaxsiy ma’lumot ishlatmaydigan synthetic test hisobni Play Console’da ko‘rsating. Data Safety hozir yakuniy emas.
4. **Testerlar:** Test and release → Testing → Closed testing’ga kiring. Boshlang‘ich closed track bo‘lsa undan foydalaning; yo‘q bo‘lsa Create track. Testers bo‘limida email list yarating va 15–18 tester qo‘shing; kamida 12 nafari uzluksiz opt-in qolishi kerak. Minor testerlar uchun ota-ona/vasiy roziligini oling. Countries/regions’da test qiluvchi Google Play account’lari mavjud hududlargina tanlansin.
5. **AAB va release:** Create new release’ni oching, MathCity-AI-CLOSED-TESTING.aab’ni yuklang. Release name’ni “MathCity AI 1.0.19+20 — Staging Closed Test” deb qo‘ying. Release notes’da Staging backend, guest/offline, dars va mini-testni sinash ko‘rsatilsin; Production ma’lumoti yo‘qligini aniq ayting. Preview and confirm’da warning va artifact version’ni tekshiring. Upload/publish tugmasini faqat egasi bosing.
6. **Tester linki:** Track’da Copy link/Share link orqali opt-in URL’ni testerlar bilan ulashing. Tester Google account’i email list’da bo‘lsin va Play sahifasida opt-in tugmasini bosib ilovani Play’dan o‘rnatsin.
7. **14 kunlik feedback:** Har kuni opt-in sonini tekshiring; kamida 12 tester 14 kun uzluksiz opt-in qolishi kerak. 15–18 tester zaxira reja bo‘lsin. Feedback’da app version, telefon modeli, Android versiyasi, takrorlash qadamlari va screenshot so‘rang; email, ism, bola rasmi/ovozini chatga yubormang. 1-kun install/login/guest, 2–4 dars va test/progress, 5–7 offline/slow network, 8–10 AI matn va ruxsatlar, 11–13 uzoq sessiya/memory, 14-kun yakuniy crash/feedback tekshiruvi.

Google test talabi personal developer account’lar uchun 12 testerning oldingi 14 kun davomida uzluksiz opt-in bo‘lishini talab qiladi. [Testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465) · [Track setup va tester link](https://support.google.com/googleplay/android-developer/answer/9845334).
