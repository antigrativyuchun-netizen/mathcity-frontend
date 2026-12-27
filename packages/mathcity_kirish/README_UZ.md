# MathCity AI · Kirish

Flutter paketi boshlang‘ich sahifa, kirish formasi va haqiqiy murojaat holatini chizadi. Google, login, email, yosh, mehmon darslari, yordam, parol tiklash va huquqiy sahifalarni asosiy loyihadagi servislar bilan ulash uchun `MathCityAccess` kerak. Bu papkada foydalanuvchilar bazasi, server, tayyor sessiya yoki APK mavjud emas.

## Mac’da boshlash

1. Arxivni oching. Antigravity’da asosiy `MathCity Ai` loyihasini oching.
2. `MathCity_Kirish_Gemini.txt` matnini to‘liq Gemini Neon’ga yuboring. Arxiv boshqa papkada bo‘lsa, chiqarilgan papkaning yo‘lini ham yozing. Skrinshotdagi parol yoki haqiqiy hisobga oid ma’lumotlarni yubormang.
3. Antigravity asosiy kodga modulni ulab, server va autentifikatsiyani sinashi kerak. U tayyorlagan `CHATGPT_UCHUN_KIRISH.txt` faylini ulashishdan avval unda sirlar yo‘qligini tekshiring.

## Flutter loyihasiga ulash

Paketdagi `pubspec.yaml`, `assets/` va `lib/` ni `packages/mathcity_kirish/` ichiga ko‘chiring. Asosiy `pubspec.yaml` ichidagi mavjud bo‘limlarga qo‘shing.

```yaml
dependencies:
  mathcity_kirish:
    path: packages/mathcity_kirish

flutter:
  uses-material-design: true
```

```dart
import 'package:mathcity_kirish/mathcity_kirish.dart';

Widget entryScreen(MathCityAccess adapter) => MathCityEntry(access: adapter);
```

Asosiy ilovada `Widget` uchun Flutter importi ham kerak. `adapter` ni build ichida qayta yaratmang. Akkaunt almashganda avvalgi urinishni bekor qiling. Zarur bo‘lsa `brand` parametrida ilovadagi asl logotipni yuboring. Matnlar O‘zbekiston uchun o‘zbek tilida berilgan. Mavjud boshqa tillar va hududlarda loyihaning asl tarjima hamda yosh siyosatini ishlating. Oflayn dars va Ustoz AI matnini real buildga moslang.

## Haqiqiy kirish

| Metod | Asosiy loyihada nima bajariladi |
| --- | --- |
| checkAge | Login ochilishidan oldin neytral tekshiruv. Noma’lum holatga ruxsat bermang. |
| google | Native Google tanlovi, server tasdig‘i, faol sessiya va shu profilni yuklash. |
| password | Login yoki email hamda o‘zgartirilmagan MathCity paroli bilan serverga kirish. |
| enterHome | Joriy sessiya va ruxsatni qayta tekshirish, bitta navigatsiya. |
| guest | Hisob yoki GPS so‘ramaydigan mahalliy mehmon rejimi. |
| forgotPassword | Xavfsiz parol tiklash va amaldagi havolani qabul qilish. |
| support | Mavjud yordam kanali. Avtomatik murojaat yubormang. |
| privacy, terms | Tekshirilgan siyosat va shartlar sahifalari. |

Ruxsatli hisobdan kutilgan natija `LoginResult.ready`. Bu qiymatni faqat haqiqiy autentifikatsiya va server ruxsatidan keyin qaytaring. Akkaunt tanlanganining o‘zi yetarli bo‘lmaydi. Parol bilan kirishda ham ayni profil va ruxsat tekshirilsin. `pendingReview` faqat egasi tekshirilgan, ochiq murojaat borligini server tasdiqlagan holatga mos. Profilni to‘ldirish va qayta tasdiqlash mumkin bo‘lsa, avval shu jarayonni mavjud oqimda tugating. Internet yoki boshqa noma’lum xato uchun muvaffaqiyat qaytarmang.

### Hisob almashtirishdagi kechikkan javoblar

`EntrySessionGuard` mijozdagi navigatsiyani tartiblaydi. Serverdagi ruxsat tekshiruvlari saqlanadi. Har bir yangi autentifikatsiya urinishini avvalgisidan ajrating. Eski so‘rov yangi sessiyani almashtirmasligini auth servisida ham ta’minlang.

- Adapterda `EntrySession? active` va `late final guard = EntrySessionGuard(() => active)` saqlang. Har bir yangi urinishda, revocation, logout va dispose vaqtida `guard.invalidate()` chaqiring, eski belgini olib tashlang.
- Auth provayder haqiqiy sessiyani tasdiqlaganida va aynan shu urinish dolzarb bo‘lsa `final owner = EntrySession()` yarating va `active = owner` qiling. Ushbu belgi ichida identifikator yoki token saqlanmaydi.
- `return guard.resolve(owner, loadCurrentProfile)` shaklida ayni hisob profilini kuting. `loadCurrentProfile` turini `ProfileCheck` bo‘yicha yozing. Qaytgan profilni sessiya egasi bilan solishtiring. Barcha tekshiruvlar muvaffaqiyatli tugagandagina `ProfileDecision.allowed` qaytaring. Eski javobni providerga yozmang. Server javobini nomiga yoki interfeys matniga qarab taxmin qilmang.
- `enterHome` ichida barcha asinxron ishlarni yakunlang. Kontekst hali faol va server bergan ruxsat haqiqiyligini tekshiring. `guard.takeHome(stillEligible: canEnterNow)` false bo‘lsa yo‘naltirmang. True bo‘lsa qo‘shimcha kutmasdan darhol bitta route almashtiring. Bu huquq bir marta ishlatiladi.
- Auth klient, server va routerda bir xil hisob hamda muhit ishlatilishi kerak. Parol, token, shaxsiy profil va texnik sessiya qiymatlarini logga chiqarmang.

## Sinov

Flutter 3.47.3 va Dart 3.13.3 muhitida `dart analyze lib example/test` xatosiz yakunlandi. 23 ta mahalliy test o‘tdi. 17 tasi forma, tugmalar, xato holatlari va ekran o‘lchamlariga, 5 tasi sessiyaga, 1 tasi ko‘rinish tasviriga tegishli. `example/test` haqiqiy xizmat o‘rniga faqat sinov javoblarini beradi. Natija Google OAuth, Supabase yoki Play orqali o‘rnatilgan RC32 tekshiruvini qamramaydi.

Paket ildizidan ishga tushiring.

```sh
flutter pub get
cd example
flutter pub get
flutter test -r expanded
cd ..
dart analyze lib example/test
```

Rasmni qayta olish uchun `example/` ichida `KIRISH_PREVIEW="$PWD/preview.png" flutter test test/preview_test.dart` buyrug‘ini bajaring. Tayyor tasvir `docs/MathCity_Kirish.png` da. Sinov fayllari va suratni release assetlariga qo‘shmang.

## Resurslar

Kitob va shahar chizmasi Flutter CustomPainter bilan chizilgan. [Manrope](https://github.com/google/fonts/tree/main/ofl/manrope) litsenziyasi `assets/OFL.txt` ichida. [Google belgisi](https://developers.google.com/static/identity/images/g-logo.png) faqat Google orqali kirish uchun ishlatilgan. [Google dizayn ko‘rsatmalari](https://developers.google.com/identity/branding-guidelines).
