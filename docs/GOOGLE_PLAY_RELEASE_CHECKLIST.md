# MathCity AI — Google Play checklist

2026-12-25 · **BLOCKER** · `com.mathcityai.mathcity_ai` · `1.0.19+20`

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
