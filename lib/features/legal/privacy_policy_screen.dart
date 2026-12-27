import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/auth_design_tokens.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const _sections = [
    (
      Icons.folder_shared_outlined,
      'Hisob va profil ma’lumotlari',
      'Bulutli hisobga login yoki email va parol bilan kirish mumkin. Parolni Supabase Auth xesh ko‘rinishida saqlaydi. Google orqali kirsangiz, Google hisob identifikatori, email, ism va profil surati olinishi mumkin. Profilga tug‘ilgan sana, hisob ochishda tanlangan mamlakat kodi (masalan, UZ), sinf, rejim, avatar va eski hisoblarda ixtiyoriy telefon raqami kirishi mumkin.',
    ),
    (
      Icons.school_outlined,
      'O‘quv faoliyati',
      'Hisobingiz bo‘lsa, dars, mashq, test va o‘yin natijalari, coin, XP, yutuqlar va obuna holati saqlanadi. Reytingda boshqalarga faqat taxallus (username) va daraja ko‘rinadi — boshqa o‘quvchilarning haqiqiy ismi, sinfi va profil surati ko‘rsatilmaydi. Taxallusga haqiqiy ismingizni yozmang.',
    ),
    (
      Icons.auto_awesome_outlined,
      'Ustoz AI — Aqlli matematik yordamchi (Oflayn)',
      'Ustoz AI standart holatda qurilma ichida oflayn ishlaydigan, qoidaga asoslangan aqlli matematik yordamchidir (API kalitsiz va internetsiz, bolalar hamda mehmonlar uchun ham ochiq). Misol yechish, 411 ta mahalliy dars va oflayn bilim bazasidan qidirish hamda galereya/kameradan rasmdagi matnni o‘qish (ochiq kodli Apache 2.0 Tesseract OCR) to‘liq qurilmada bajariladi; rasmlar va savollar hech qaysi serverga yuborilmaydi va saqlanmaydi. Suhbat tarixi faqat joriy seans xotirasida turadi.',
    ),
    (
      Icons.help_outline_rounded,
      'Yordam xabarlari',
      'Yordam xizmatiga yuborgan xabaringiz va ilovalaringizni vakolatli xodimlar ko‘rishi mumkin. Shaxsiy hujjat, parol yoki karta ma’lumotlarini yubormang.',
    ),
    (
      Icons.mic_none_rounded,
      'Galereya, kamera va mikrofon',
      'Android Play versiyasida CAMERA hamda READ_MEDIA_IMAGES ruxsatlari e’lon qilinmagan. Ustoz AI uchun galereya (tizim foto tanlagichi) yoki tizim kamerasi orqali olingan rasm faqat qurilma xotirasida oflayn o‘qiladi va darhol o‘chiriladi — serverga yuborilmaydi. Profil rasmi yoki yordamga rasm/ovozli xabar faqat hisobli foydalanuvchi o‘zi tanlaganda yuboriladi; yuklanadigan rasmlardan EXIF va GPS metama’lumotlari olib tashlanadi.',
    ),
    (
      Icons.payment_outlined,
      'To‘lovlar va obunalar',
      'Bu versiyada Google Play orqali yangi xaridlar o‘chirilgan. Mavjud Pro va Max imkoniyatlarini aniqlash uchun server tarif, obuna muddati va oldingi xaridning tasdiqlanish holatidan foydalanishi mumkin. Ilova karta ma’lumotlarini so‘ramaydi.',
    ),
    (
      Icons.share_outlined,
      'Tashqi xizmatlar',
      'Hisob va ma’lumotlarni saqlashda Supabase, Google orqali kirishda Google xizmatlari ishlatiladi. Ulanish vaqtida xizmatlar IP manzil va so‘rov vaqti kabi texnik ma’lumotlarni olishi mumkin.',
    ),
    (
      Icons.lock_outline_rounded,
      'Saqlash va xavfsizlik',
      'Hisobingiz faol ekanida o‘quv natijalari, profil va suhbat tarixi saqlanadi. Ilova Supabase serveriga HTTPS orqali ulanadi. Shaxsiy fayllarga kirish cheklangan. Boshqalarga parolingizni va kirish kodingizni bermang.',
    ),
    (
      Icons.delete_outline_rounded,
      'Ma’lumotlarni ko‘rish va hisobni o‘chirish',
      'Profil → Sozlamalar bo‘limida ma’lumotlarni eksport qilish yoki hisobni o‘chirishni tanlang. Ilovaga kira olmasangiz, https://mathcity-frontend-admin.vercel.app/delete-account orqali so‘rov yuboring. Veb-so‘rovda kimligingizni tekshirish uchun email yoki login va ixtiyoriy izoh saqlanadi. Qonun talab qilsa, moliyaviy yozuvlar saqlanishi mumkin.',
    ),
    (
      Icons.verified_user_outlined,
      'Bolalar, o‘smirlar va kattalar (6+)',
      'MathCity AI qoidalariga ko‘ra, O‘zbekistonda bulutli hisob ochish yoki unga kirish uchun foydalanuvchi kamida 18 yoshda bo‘lishi kerak. Bu qoida Google orqali kirishga ham tegishli. 6–17 yoshdagi foydalanuvchilar hisob ochmasdan mehmon rejimida oflayn darslar, mashqlar va qurilmada ishlaydigan matematik yordamchidan foydalanishi mumkin. Boshqa mamlakatlarda bulutli hisob uchun kamida 16 yosh (yoki tegishli hudud uchun yuqoriroq chegara) qo‘llanadi. Ro‘yxatdan o‘tish yoki Google orqali kirishdan oldin tug‘ilgan sana va mamlakat avval qurilmada tekshiriladi; davom etishga ruxsat berilgandagina serverga yuboriladi.',
    ),
    (
      Icons.map_outlined,
      '«Hududim» — ixtiyoriy profil funksiyasi (O‘zbekiston)',
      '«Hududim» — O‘zbekistondagi 18 yoshga to‘lgan, tizimga kirgan va yosh hamda mamlakat tekshiruvidan o‘tgan foydalanuvchilar uchun ixtiyoriy profil funksiyasi. Viloyat, Qoraqalpog‘iston Respublikasi yoki Toshkent shahrini, so‘ng tuman yoki shahar va mahallani tanlashingiz mumkin. Ro‘yxatda bo‘lmasa, faqat mahalla nomini kiriting. Ko‘cha, uy raqami va telefon raqamini yozmang. Tanlovni o‘zgartirish, o‘chirish yoki o‘tkazib yuborish mumkin. Katalog va qidiruv internetsiz ishlaydi. Bu funksiya GPS yoki joylashuv ruxsatini so‘ramaydi. Tanlov faqat joriy seans davomida qurilma xotirasida saqlanadi. Hisobdan chiqqanda yoki hisob almashganda u o‘chadi. MathCity AI bu tanlovni serverga yubormaydi va reytingda ko‘rsatmaydi. Bu tanlov yoshni tasdiqlash yoki hisobga kirish shartlarini o‘zgartirmaydi.',
    ),
    (
      Icons.document_scanner_outlined,
      'Mehmon rejimi va Android xizmatlari',
      'Mehmon rejimida bulutli hisob ochilmaydi. Ilova reklama identifikatori uchun ruxsat so‘ramaydi. '
          'Kirish ekranida mini-test natijalarini saqlashni tanlasangiz, dars raqami, oxirgi va eng yaxshi ball hamda urinishlar soni faqat shu qurilmada qoladi. Bu tanlovni yoqqan boshqa mehmonlar ham natijalarni ko‘ra oladi. Ularni o‘chirish uchun kirish ekranida saqlashni belgilang va “Saqlangan mehmon natijalarini o‘chirish”ni bosing.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = AuthTokens.isDark(context);
    final size = MediaQuery.sizeOf(context);

    return Scaffold(
      backgroundColor: AuthTokens.bg(context),
      appBar: AppBar(
        backgroundColor: AuthTokens.card(context),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: AuthTokens.ink(context)),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/kids/home');
            }
          },
        ),
        title: Text(
          'Maxfiylik siyosati',
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AuthTokens.ink(context),
          ),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            color: isDark ? AuthTokens.lineDark : AuthTokens.lineLight,
            height: 1,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: size.width > 800 ? 760 : double.infinity,
            ),
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: size.width > 800 ? 32 : 20,
                vertical: 24,
              ),
              children: [
                _buildCard(
                  context,
                  icon: Icons.verified_user_outlined,
                  title: 'MathCity AI maxfiyligi haqida (Versiya 2026-12-27)',
                  content:
                      'Ushbu sahifa MathCity AI (6+ bolalar, o‘smirlar va kattalar) ilovasi va Supabase backend’idagi amaldagi ma’lumot oqimlarini tushuntiradi. To‘liq veb-versiya: https://mathcity-frontend-admin.vercel.app/privacy-policy',
                ),
                for (final section in _sections)
                  _buildCard(
                    context,
                    icon: section.$1,
                    title: section.$2,
                    content: section.$3,
                  ),
                _buildCard(
                  context,
                  icon: Icons.contact_support_outlined,
                  title: 'Savol yoki o‘chirish so‘rovi',
                  content:
                      'Ilova ichidagi Qo‘llab-quvvatlash bo‘limidan yoki antigrativyuchun@gmail.com email manzili orqali murojaat yuborishingiz mumkin.',
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: () => context.push('/terms'),
                    child: const Text('Foydalanish shartlari'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String content,
  }) {
    final isDark = AuthTokens.isDark(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AuthTokens.card(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AuthTokens.lineDark : AuthTokens.lineLight,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AuthTokens.brand(context), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AuthTokens.ink(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            content,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 14,
              height: 1.5,
              color: AuthTokens.ink(context),
            ),
          ),
        ],
      ),
    );
  }
}
