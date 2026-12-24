import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/auth_design_tokens.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const _sections = [
    (
      Icons.folder_shared_outlined,
      'Hisob va profil ma’lumotlari',
      'Hisob uchun email va foydalanuvchi nomi ishlatiladi. Parol ochiq matn sifatida emas, xesh ko‘rinishida saqlanadi. Google yoki Apple orqali kirilganda tegishli provayder identifikatori va kirish uchun kerakli profil ma’lumotlari olinishi mumkin. Profilingizda ism, tug‘ilgan sana/yosh, sinf, rejim, avatar va ixtiyoriy telefon raqami bo‘lishi mumkin.',
    ),
    (
      Icons.school_outlined,
      'O‘quv faoliyati',
      'Darslar, mashqlar, testlar, o‘yinlar, coin/XP, yutuqlar va obuna holati foydalanuvchi hisobiga bog‘langan holda qayd etiladi. Reyting yoki boshqa umumiy ko‘rinadigan joylarda qanday ma’lumot chiqishini ilova ichidagi tegishli sahifada tekshiring.',
    ),
    (
      Icons.psychology_outlined,
      'AI Ustoz va yuborilgan kontent',
      'AI Ustozga yuborilgan savol matni, javob va kunlik kvota metama’lumotlari Supabase serverida saqlanadi. Hozirgi production sozlamalarida savollar MathCity AI’ning o‘z ichki matematik yechuvchi dvigateli va tasdiqlangan bilimlar bazasi (RAG) orqali qayta ishlanadi; tashqi Gemini yoki ChatGPT API lariga uzatilmaydi. Foydalanuvchi ilova ichida suhbatlarni o‘chirishi va AI javoblariga shikoyat (report) yuborishi mumkin. Parol, shaxsiy hujjat yoki karta ma’lumotlarini savolga kiritmang.',
    ),
    (
      Icons.mic_none_rounded,
      'Kamera, galereya va mikrofon',
      'Kamera, rasm tanlash va ovoz yozish ruxsatlari faqat foydalanuvchi AI Ustoz, profil rasmi yoki Qo‘llab-quvvatlash funksiyasini tanlaganda so‘raladi. Yuklangan media fayllari Supabase Storage’dagi cheklangan kirishli (private) bo‘limlarda (mathcity-avatars, mathcity-ai-images, mathcity-support-media) saqlanadi. Joylashuv (GPS), kontaktlar, SMS yoki reklama identifikatori (AD_ID) so‘ralmaydi.',
    ),
    (
      Icons.payment_outlined,
      'To‘lovlar va obunalar',
      'Google Play versiyasida raqamli obunalar (MathCity PRO va MathCity MAX) faqat rasmiy Google Play Billing orqali amalga oshiriladi. Server obuna holati uchun mahsulot ID si, tarif, amal qilish muddati va Google Play xarid tokenini tekshiradi. MathCity AI bank karta raqami, muddati yoki CVV/CVC kodini ko‘rmaydi, yig‘maydi va saqlamaydi.',
    ),
    (
      Icons.share_outlined,
      'Tashqi xizmatlar',
      'Production infratuzilmasi sifatida Supabase (PostgreSQL, Auth, Storage, Edge Functions, Realtime), kirish uchun Google Sign-In va qo‘llab-quvvatlanadigan qurilmalarda Sign in with Apple, hamda to‘lovlar uchun Google Play Billing ishlatiladi. Uchinchi tomon reklama SDK lari va kuzatuv tahlil (tracking analytics) SDK lari ulanmagan.',
    ),
    (
      Icons.lock_outline_rounded,
      'Saqlash va xavfsizlik',
      'Barcha tarmoq so‘rovlari HTTPS/TLS orqali shifrlangan kanallar bilan uzatiladi. Parollar Supabase Auth’da xeshlangan holda saqlanadi. Android ilovasida android:allowBackup="false" yoqilgan va ma’lumotlar bazasi Row Level Security (RLS) siyosatlari bilan himoyalangan. Reytingda email, parol, telefon raqami yoki tug‘ilgan sana ko‘rsatilmaydi.',
    ),
    (
      Icons.delete_outline_rounded,
      'Ma’lumotlarni ko‘rish va hisobni o‘chirish',
      'Ilovadagi Sozlamalar bo‘limida ma’lumotlarni eksport qilish va hisobni o‘chirish (faoliyatini to‘xtatish) imkoniyati mavjud. Ilovaga kirmasdan hisob va shaxsiy ma’lumotlarni to‘liq o‘chirish so‘rovini https://mathcity-frontend-admin.vercel.app/delete-account sahifasi orqali yuborish mumkin. Qonunchilik talabiga ko‘ra moliyaviy tranzaksiya yozuvlari anonim shaklda saqlanishi mumkin.',
    ),
    (
      Icons.verified_user_outlined,
      'Bolalar, o‘smirlar va kattalar (6+)',
      'Ilova 6 yoshdan boshlab bolalar, o‘smirlar va kattalar uchun mo‘ljallangan. Google Sign-In yoki ro‘yxatdan o‘tishdan OLDIN ixcham, neytral tug‘ilgan sana va hudud tekshiruvi chiqadi; raqamli rozilik yoshi mijoz va server darajasida tekshiriladi (AQSh/UK: 13, ES/IT/AT: 14, FR/CZ: 15, UZ/KZ/DE/NL/PL va standart: 16). Hudud ko‘rsatilmasa, server xavfsizlik uchun 16+ standartini qo‘llaydi. «Hisobsiz davom etish» (Guest Mode) da barcha 411 dars, 26 modul, 6 299 savol, o‘yinlar, lokal ML Kit OCR, lokal STT (onDevice) va matematik solver RAM ichida ishlaydi; shaxsiy natija disk yoki serverda saqlanmaydi. Voyaga yetmaganlar uchun Google Play xaridlarida Ota-onalar tekshiruvi (Parental Gate) mavjud.',
    ),
    (
      Icons.document_scanner_outlined,
      'On-device OCR (Google ML Kit) telemetriyasi',
      'Android/iOS da rasm orqali matematik misollarni o‘qish uchun Google ML Kit Text Recognition (com.google.mlkit:text-recognition:16.0.1) ishlatiladi. Rasmlar va o‘qilgan matn faqat qurilmaning o‘zida qayta ishlanadi, serverga yuklanmaydi va vaqtinchalik fayllar darhol o‘chiriladi. Rasmiy Google hujjatlariga ko‘ra, ML Kit SDK diagnostika va foydalanish tahlili uchun qurilma modeli/OS versiyasi, ilova paketi/versiyasi, ML apparat tezlatgichi va (thin feature bo‘lsa) o‘rnatish identifikatorini HTTPS orqali shifrlangan holda yig‘adi va uchinchi tomonlarga bermaydi. Tashqi shrift yuklash (GoogleFonts runtime fetching) va 3D o‘yin WebView ichidagi tashqi CDN skriptlari o‘chirilgan.',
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
                  title: 'MathCity AI maxfiyligi haqida (Versiya 2026-12-24)',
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
                      'Ilova ichidagi Qo‘llab-quvvatlash bo‘limidan murojaat yuboring. Manba kodida support@mathcity.ai manzili ko‘rsatilgan, lekin uning ishlashi mustaqil tasdiqlanmagan.',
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
