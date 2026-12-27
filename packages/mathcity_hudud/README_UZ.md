# MathCity AI · Hududim

Flutter uchun O‘zbekiston hududlarini tanlash oynasi. Katalog va Manrope shrifti paket ichida. Ilova yangi tarmoq so‘rovi, GPS, joylashuv ruxsati yoki ma’lumotlar bazasiga ehtiyoj sezmaydi.

## Tez boshlash

1. Mac’da ZIP arxivni oching. Ichidagi `MathCity_Hudud` papkasini Downloads ichida qoldirish mumkin.
2. Antigravity’da asl MathCity Ai loyihasini oching. `MathCity_Antigravity.txt` dagi matnni Gemini Neon’ga to‘liq yuboring.
3. Natijada yangi versiyaning qurilmada ishlashini, imzoni, tarmoq va maxfiylik hisobotini tekshiring. Eski RC31 AAB ichida bu funksiya yo‘q.

![Flutterda chizilgan ikkita holat](docs/MathCity_Hudud.png)

## Qo‘lda ulash

`pubspec.yaml`, `lib/`, `assets/` va butun `docs/` katalogini loyiha ichidagi `packages/mathcity_hudud/` ga nusxalang. Test va misollarni ham birga qoldirish tavsiya etiladi. Asl ilovaning `pubspec.yaml` faylida mavjud `dependencies` bo‘limiga qo‘shing.

```yaml
dependencies:
  mathcity_hudud:
    path: packages/mathcity_hudud
```

Asl ilovada `flutter: uses-material-design: true` sozlamasini saqlang. `flutter pub get` ni ilova ildizida bajaring. Flutter paketning o‘zida e’lon qilingan shrift, katalog va litsenziyalarni yuklaydi.

### Tayyor profil qatori

```dart
import 'package:mathcity_hudud/mathcity_hudud.dart';
```

Hisobning faol seansini boshqaruvchi klassda bitta nusxa yarating. Har bir `build()` ichida yangisini yaratmang.

```dart
final hudud = HududSession();
```

Yosh va hisob holati tekshirilganidan keyin tegishli foydalanuvchining profiliga shu vidjetni joylang.

```dart
HududProfileTile(session: hudud, allowCustomName: true)
```

- `hudud.choice?.label` tanlovni ko‘rsatadi. Profil qatorining o‘zi ham o‘zgarishlarni kuzatadi.
- `hudud.clear()` tanlovni o‘chiradi va ochiq oynadan kechikib kelgan javobni bekor qiladi. Akkaunt almashishi, chiqish, hisobni o‘chirish, yosh yoki huquq holati o‘zgarishida chaqiring. Eski oynani ham yoping.
- Seans egasining `dispose()` metodida `hudud.dispose()` ni chaqiring. Tanlov qayta ishga tushganda tiklanmaydi.
- `allowCustomName: false` qo‘lda nom kiritishni o‘chiradi. Filtr telefon yoki ko‘cha kabi ayrim kiritish xatolarini ushlaydi. U barcha shaxsiy ma’lumotlarni taniy olmaydi. Hech qaysi tanlovni server, analitika, log yoki reytingga yubormang.
- Modulning o‘zi yoshni bilmaydi. MathCity’da faqat yosh talabi bajarilgan UZ kattalar profilida ko‘rsatish tavsiya etilgan. Mehmon, yoshi noma’lum foydalanuvchi yoki boladan yashash mahallasini so‘ramang.

### Mavjud profil dizayni uchun alohida oyna

Quyidagi variantni tayyor qator o‘rniga ishlatish mumkin. Null natija avvalgi qiymatni saqlab qoladi.

```dart
final result = await showHududPicker(context, initial: currentChoice);
if (!context.mounted || result == null) return;
// Shu foydalanuvchining seansi hanuz faol ekanini tekshiring.
setState(() => currentChoice = result);
```

Profilni tayyor qator bilan ulashda bu ikkinchi usul kerak emas. Ekrandagi aylana strelka joriy formani tozalaydi. Profil qatoridagi savatcha tasdiqlangan qiymatni o‘chiradi.

## Katalog

| Ko‘rsatkich | Soni |
|---|---:|
| Respublika, viloyatlar va Toshkent shahri | 14 |
| Tumanlar va shaharlar | 208 |
| Ochiq manbada mahalla yozuvlari | 9 039 |
| Bitta tuman ichidagi bir xil nomlar birlashtirilgandan keyin | 9 034 |
| Urgut tumani | 116 |
| Statistika jadvalidagi mahallalar | 8 992 |
| Tanlovlar soni statistikaga mos kelmagan tuman yoki shahar | 21 |

Tanlash uchun ochiq ma’lumotlar ishlatilgan. Hozirgi rasmiy nomlarning to‘liq mosligi tasdiqlanmagan. Farq qilgan sonlar eski nomlar, birlashtirish yoki ma’lumotlar yangilangan vaqt bilan bog‘liq bo‘lishi mumkin. Sonlar mosligi ham har bir nomning to‘g‘riligini kafolatlamaydi. Foydalanuvchi kerakli nomni topmasa, «Mahallam ro‘yxatda yo‘q» tugmasidan foydalanishi mumkin. Yangi nom umumiy katalogga qo‘shilmaydi.

- `docs/coverage.csv` barcha 208 tuman va shaharning solishtirma jadvali. Farq tanlov sonidan statistik sonni ayirish orqali hisoblangan.
- `docs/duplicates.csv` bitta tuman ichida bir xil nom bilan kelgan besh juft yozuv. Ularning asl identifikatorlari saqlangan.
- `Mahalla.id` bitta aniq manba yozuvi uchun to‘ldiriladi. Bir xil nomli yozuvlarda `isAmbiguous` rost va barcha ID lar `sourceIds` ichida. Qo‘lda kiritilgan nomda `isCustom` rost, ID yo‘q. Bu ID larni rasmiy SOATO kodi sifatida ishlatmang.
- Lotin, turli apostroflar va o‘zbek kirill harflari bo‘yicha qidirish mumkin. Qidiruv matnni soddalashtirib solishtiradi. Imlo variantlarining barchasini avtomatik tuzatmaydi.

## Takroriy tekshirish

Flutter 3.50.4 va Dart 3.14.4 muhitida 6 ta katalog hamda 10 ta integratsion vidjet va rasm testi o‘tdi. Statik tahlil xato topmadi. Sinovlar 320 × 568, 390 × 844, 640 × 360, 800 × 1024 ekranlarni, 150% shriftni, klaviatura ochilishini, mahalla kiritishni, avvalgi tanlovni bekor qilishni va seansni tozalashni qamrab oladi. Rasm 390 × 816 ko‘rinishdagi ikki Flutter kadridan yig‘ilgan. Sinovlar asl MathCity APK yoki AAB’da bajarilmagan.

```sh
flutter pub get
(cd example && flutter pub get)
dart analyze lib test example/lib example/test
flutter test test
(cd example && flutter test)
```

Rasmni yangi joyga qayta yaratish uchun `example` katalogida quyidagini bajaring.

```sh
HUDUD_PREVIEW="$PWD/hudud.png" flutter test test/preview_test.dart
```

Misol `example/lib/main.dart` ichida. U Flutter testlari orqali platforma fayllarisiz ishlaydi. Telefonda alohida demo ishga tushirish uchun modulning alohida nusxasida `example` papkasiga kirib, platforma fayllarini yarating. Buni asl MathCity ildizida bajarmang.

```sh
flutter create --platforms=android,ios --project-name hudud_demo --no-pub .
flutter pub get
flutter run
```

## Manbalar va yangilash

1. [Uzbekistan Regions contributors, MIT](https://github.com/AkhmedovBotir/Uzbekistan-All-Regions-Viloyat-Tuman-MFY-/tree/9105070ba96a87dd092d1c011b77d121e619956b). [Manba JSON](https://raw.githubusercontent.com/AkhmedovBotir/Uzbekistan-All-Regions-Viloyat-Tuman-MFY-/9105070ba96a87dd092d1c011b77d121e619956b/regions.json). Litsenziya `docs/UZ-DATA-LICENSE.txt`. Mahalla nomlari shu manbadan olinib, yozuv uslubi va apostroflar birxillashtirilgan.
2. [Milliy statistika qo‘mitasi, 2026-yilgi ro‘yxatga olish](https://stat.uz/census2026/index.html), [1.35.1–1.35.14 jadvallari bo‘lgan JSON](https://stat.uz/census2026/data/census-data.fcca4a077088.json). Hudud va tuman nomlari lotin yozuviga o‘tkazilgan. Jadvallar sonlarni tekshirish uchun ishlatilgan.
3. [Manrope, SIL OFL](https://github.com/google/fonts/tree/main/ofl/manrope). Litsenziya `docs/Manrope-OFL.txt`. Manzara Flutter CustomPainter yordamida chiziladi.
4. [Google Play’da sinov mamlakatlarini tanlash](https://support.google.com/googleplay/android-developer/answer/7550024?hl=en). Tarqatish hududini Play Console’da alohida belgilang.

Ikkala JSON kerak bo‘lsa ularni alohida yuklab, mos ravishda `regions.json` va `census.json` deb saqlang. Paket tayyor katalog bilan keladi. Ilova ishlayotganida manbalarga ulanmaydi.

```sh
python3 tool/build_data.py regions.json census.json
```

Bu buyruq `assets/uz.json` va ikki CSV faylni qayta yaratadi. Skript Python 3.10+ uchun. Keyingi ma’lumotlar to‘plami tuzilishi yoki sonlar o‘zgarsa, avval farqlarni tekshiring, keyin kutilgan qiymatlarni yangilang. Dastlabki nusxalarning SHA-256 qiymatlari quyida.

```text
1e2ce1d498b8104161074361029c639258c6026ebb307beab9d10321c3bc75d4  regions.json
fcca4a07708805224fffb0f2bfdd55257a2081c8abaf69fee65c3fa850c836ec  census.json
27e6b7298d27580730d6a0a5f1e3f9d18a8fbfb7b7026a0dbccc264d28fe049c  assets/uz.json
```
