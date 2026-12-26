import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/auth_design_tokens.dart';

class TermsOfServiceScreen extends StatefulWidget {
  const TermsOfServiceScreen({super.key});

  @override
  State<TermsOfServiceScreen> createState() => _TermsOfServiceScreenState();
}

class _TermsOfServiceScreenState extends State<TermsOfServiceScreen> {
  int _language = 0;

  ({String title, String notice, List<(String, String)> sections})
      get _content {
    return switch (_language) {
      1 => (
          title: 'Условия использования MathCity AI',
          notice:
              'Версия 2026-12-26. Условия применяются для пользователей 6+ (дети, подростки и взрослые).',
          sections: const [
            (
              '1. Сервис',
              'MathCity AI предоставляет учебные материалы, упражнения, игры и офлайн-помощник по математике Ustoz AI (на основе правил и локальной базы уроков). Это образовательный инструмент, а не замена учителю. Ответы AI могут содержать ошибки.',
            ),
            (
              '2. Аккаунт и несовершеннолетние',
              'Предоставляйте корректные данные аккаунта и сохраняйте конфиденциальность данных для входа. Несовершеннолетним рекомендуется пользоваться сервисом вместе с родителем или законным представителем. Порядок родительского согласия и возрастной проверки должен быть дополнительно подтверждён оператором.',
            ),
            (
              '3. Обращения',
              'Не отправляйте пароли, документы или данные карт в службу поддержки.',
            ),
            (
              '4. Тарифы и оплата',
              'В этой версии нет новых покупок. Доступ по действующей подписке сохраняется до конца её срока.',
            ),
            (
              '5. Допустимое использование',
              'Используйте сервис для обучения и не пытайтесь нарушать работу приложения, получать несанкционированный доступ, вмешиваться в оплату или загружать незаконные и вредоносные материалы.',
            ),
            (
              '6. Доступность и документы',
              'Функции могут меняться или быть временно недоступны. Обработка данных описана в Политике конфиденциальности. Этот текст не прошёл юридическую проверку и не заменяет обязательные условия, которые должны быть показаны перед покупкой.',
            ),
            (
              '7. Контакт',
              'В приложении доступен раздел поддержки. Также вы можете написать на antigrativyuchun@gmail.com.',
            ),
          ],
        ),
      2 => (
          title: 'MathCity AI Terms of Service',
          notice:
              'Version 2026-12-26. These terms apply to MathCity AI users aged 6+ (children, teens, and adults).',
          sections: const [
            (
              '1. Service',
              'MathCity AI provides educational materials, exercises, games, and the offline rule-based Ustoz AI smart math helper. It is an educational aid, not a human teacher or professional advice. AI responses can be inaccurate.',
            ),
            (
              '2. Accounts and minors',
              'Provide accurate account details and keep sign-in credentials private. Minors should use the service with a parent or legal guardian. The operator must separately confirm its parental-consent and age-assurance processes.',
            ),
            (
              '3. Support messages',
              'Do not send passwords, identity documents or card details to support.',
            ),
            (
              '4. Plans and payments',
              'New purchases are disabled in this build. Existing subscriptions remain available until expiry.',
            ),
            (
              '5. Acceptable use',
              'Use the service for learning. Do not disrupt the app, seek unauthorized access, interfere with payments, or upload unlawful or harmful material.',
            ),
            (
              '6. Availability and documents',
              'Features may change or become temporarily unavailable. Data handling is described in the Privacy Policy. This draft has not received legal review and does not replace purchase terms that must be shown before checkout.',
            ),
            (
              '7. Contact',
              'An in-app support section is available. You can also reach us at antigrativyuchun@gmail.com.',
            ),
          ],
        ),
      _ => (
          title: 'MathCity AI foydalanish shartlari',
          notice:
              'Versiya 2026-12-26. Ushbu shartlar 6 yoshdan boshlab bolalar, o‘smirlar va kattalar uchun qo‘llanadi.',
          sections: const [
            (
              '1. Xizmat',
              'MathCity AI o‘quv materiallari, mashqlar, o‘yinlar hamda qurilma ichida oflayn ishlaydigan Ustoz AI aqlli matematik yordamchisini taqdim etadi. Xizmat o‘qituvchi yoki professional maslahat o‘rnini bosmaydi. Javoblarda xato bo‘lishi mumkin.',
            ),
            (
              '2. Hisob va voyaga yetmaganlar',
              'Hisob ma’lumotlarini to‘g‘ri kiriting va kirish ma’lumotlarini sir saqlang. Voyaga yetmaganlar xizmatdan ota-ona yoki qonuniy vasiy bilan foydalanishi tavsiya etiladi. Ota-ona roziligi va yoshni tekshirish jarayonlari operator tomonidan alohida tasdiqlanishi kerak.',
            ),
            (
              '3. Yordam xabarlari',
              'Yordam xabarlariga parol, shaxsiy hujjat yoki karta ma’lumotlarini kiritmang.',
            ),
            (
              '4. Tarif va to‘lovlar',
              'Bu versiyada yangi xaridlar o‘chirilgan. Amaldagi obuna muddati tugaguncha saqlanadi.',
            ),
            (
              '5. Ruxsat etilgan foydalanish',
              'Xizmatdan ta’lim maqsadida foydalaning. Ilova ishiga xalaqit bermang, ruxsatsiz kirishga urinmang, to‘lov jarayoniga aralashmang va noqonuniy yoki zararli material yuklamang.',
            ),
            (
              '6. Mavjudlik va hujjatlar',
              'Funksiyalar o‘zgarishi yoki vaqtincha ishlamasligi mumkin. Ma’lumotlar bilan ishlash Maxfiylik siyosatida bayon qilingan. Ushbu loyiha yuridik ko‘rikdan o‘tmagan va xariddan oldin ko‘rsatilishi kerak bo‘lgan shartlarning o‘rnini bosmaydi.',
            ),
            (
              '7. Aloqa',
              'Ilova ichida Qo‘llab-quvvatlash bo‘limi mavjud. Shuningdek, antigrativyuchun@gmail.com email manziliga murojaat qilishingiz mumkin.',
            ),
          ],
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AuthTokens.isDark(context);
    final size = MediaQuery.sizeOf(context);
    final content = _content;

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
          content.title,
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 17,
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
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('O‘zbekcha')),
                    ButtonSegment(value: 1, label: Text('Русский')),
                    ButtonSegment(value: 2, label: Text('English')),
                  ],
                  selected: {_language},
                  onSelectionChanged: (value) {
                    setState(() => _language = value.first);
                  },
                ),
                const SizedBox(height: 16),
                _buildCard(
                  context,
                  title: content.title,
                  text: content.notice,
                ),
                for (final section in content.sections)
                  _buildCard(
                    context,
                    title: section.$1,
                    text: section.$2,
                  ),
                Center(
                  child: TextButton(
                    onPressed: () => context.push('/privacy-policy'),
                    child: Text(
                      switch (_language) {
                        1 => 'Политика конфиденциальности',
                        2 => 'Privacy Policy',
                        _ => 'Maxfiylik siyosati',
                      },
                    ),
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
    required String title,
    required String text,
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
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: AuthTokens.brand(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            text,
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
