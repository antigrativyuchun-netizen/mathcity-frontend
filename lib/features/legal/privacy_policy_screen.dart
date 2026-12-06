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
      'AI Ustozga yuborilgan savol matni, javob va ayrim foydalanish metama’lumotlari serverda qayd etilishi mumkin. Rasm yoki ovoz yuborish funksiyasini tanlasangiz, shu fayl/matn so‘rovni bajarish uchun AI xizmatiga uzatilishi mumkin. AI javobi xato bo‘lishi mumkin; unga muhim qarorlar uchun yagona manba sifatida tayanmang. Parol, shaxsiy hujjat yoki boshqa maxfiy ma’lumotlarni savolga kiritmang.',
    ),
    (
      Icons.mic_none_rounded,
      'Kamera, galereya va mikrofon',
      'Kamera, rasm tanlash va ovoz yozish ruxsatlari faqat foydalanuvchi tegishli AI yoki qo‘llab-quvvatlash funksiyasini tanlaganda kerak bo‘ladi. Ruxsat va platforma xatti-harakati qurilmaga qarab farq qilishi mumkin. Yuklangan media qaysi server/storage provayderida va qancha muddat saqlanishi joylashtirish sozlamalariga bog‘liq; aniq saqlash muddati ushbu kod tekshiruvida tasdiqlanmadi.',
    ),
    (
      Icons.payment_outlined,
      'To‘lovlar',
      'To‘lov usuli build turiga bog‘liq: Google Play build Google Play Billing’dan, standalone build esa Click/Payme’dan foydalanishga mo‘ljallangan. Server obuna holati uchun provayder tranzaksiya identifikatori, holati, tarif va summa kabi ma’lumotlarni qayta ishlashi mumkin. Ko‘rilgan ma’lumotlar bazasi sxemasida to‘liq karta raqami yoki CVV maydoni yo‘q; bu holat uchinchi tomon provayderlarining alohida siyosatini almashtirmaydi.',
    ),
    (
      Icons.share_outlined,
      'Tashqi xizmatlar',
      'Kodda Google va Apple autentifikatsiyasi, Google Gemini AI so‘rovlari, Google Play Billing hamda standalone to‘lov provayderlari bilan integratsiyalar bor. Media saqlash konfiguratsiyasi S3/R2, Supabase Storage, Cloudinary yoki PostgreSQL fallback’ini qo‘llashi mumkin. Qaysi provayderlar amalda yoqilgani, ularning saqlash hududi va shartlari server sozlamalari bilan tasdiqlanishi kerak.',
    ),
    (
      Icons.lock_outline_rounded,
      'Saqlash va xavfsizlik',
      'Hisob va o‘quv ma’lumotlari backend hamda PostgreSQL’da qayta ishlanadi. Tarmoq so‘rovlari HTTPS endpoint’lariga mo‘ljallangan. Saqlash hududi, zaxira nusxalarining muddati, saqlanayotgan ma’lumotlarni shifrlash tafsilotlari va to‘liq retention jadvali koddan tasdiqlanmadi; shu sababli bu sahifa aniq muddat yoki sertifikat kafolatlamaydi.',
    ),
    (
      Icons.delete_outline_rounded,
      'Ma’lumotlarni ko‘rish va hisobni o‘chirish',
      'Ilovadagi Sozlamalar bo‘limida ma’lumot eksporti va hisobni o‘chirish oqimi mavjud. O‘chirish serverdagi hisobga bog‘langan ma’lumotlarga ta’sir qiladi, ammo tashqi media provayderlaridagi nusxalar va zaxira nusxalarining to‘liq o‘chirilishi ushbu kod tekshiruvida tasdiqlanmadi. Ilovadan tashqari hisob o‘chirish so‘rovini yuboradigan mustaqil veb-sahifa hozircha tasdiqlanmagan.',
    ),
    (
      Icons.child_care_rounded,
      'Bolalar va vasiylar',
      'Ilova o‘quvchilar, jumladan voyaga yetmaganlar tomonidan ishlatilishi mumkin va profil yaratishda yosh/sinf ma’lumotlari qayta ishlanadi. Ota-ona roziligi, yosh tekshiruvi, Families Policy hamda bolalarga mo‘ljallangan SDK’lar bo‘yicha muvofiqlik mustaqil audit va Play Console ko‘rigidan o‘tmagan. Vasiylar farzand bilan birga maxfiylik va AI funksiyalaridan foydalanish shartlarini ko‘rib chiqishi kerak.',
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
              context.go('/welcome');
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
                  title: 'MathCity AI maxfiyligi haqida',
                  content:
                      'Ushbu sahifa kodda ko‘rilgan ma’lumotlar oqimining qisqa tavsifi. Bu to‘liq yuridik xulosa yoki Google Play Data Safety deklaratsiyasi emas. Tashqi xizmatlar, production sozlamalari, saqlash muddatlari va voyaga yetmaganlar bo‘yicha amaliy jarayonlar alohida tasdiqlanishi kerak.',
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
