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
              'Версия 2026-12-06. Условия применяются при регистрации и использовании сервиса; до публикации требуется финальное подтверждение оператора.',
          sections: const [
            (
              '1. Сервис',
              'MathCity AI предоставляет учебные материалы, упражнения, игры и функции AI-помощника. Это образовательный инструмент, а не замена учителю или профессиональной консультации. Ответы AI могут содержать ошибки.',
            ),
            (
              '2. Аккаунт и несовершеннолетние',
              'Предоставляйте корректные данные аккаунта и сохраняйте конфиденциальность данных для входа. Несовершеннолетним рекомендуется пользоваться сервисом вместе с родителем или законным представителем. Порядок родительского согласия и возрастной проверки должен быть дополнительно подтверждён оператором.',
            ),
            (
              '3. Материалы и AI',
              'Не отправляйте пароли, документы и другие чувствительные персональные данные в запросах. Текст, изображения или аудио, отправленные в AI-функцию, могут обрабатываться внешним AI-провайдером и сохраняться согласно фактической конфигурации сервиса. Проверяйте ответы AI перед использованием.',
            ),
            (
              '4. Тарифы и оплата',
              'Доступные способы оплаты зависят от сборки приложения: Google Play — для сборки Play, Click/Payme — для standalone-сборки. До подтверждения заказа проверьте сумму, период, автопродление и условия в интерфейсе соответствующего платёжного провайдера. Подписки и цифровой доступ активируются после подтверждения платежа сервером. Отмена и возврат регулируются правилами магазина или платёжного провайдера; актуальные условия нужно проверить у них.',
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
              'В приложении доступен раздел поддержки. Адрес support@mathcity.ai указан в исходном коде, но его работоспособность не была независимо подтверждена.',
            ),
          ],
        ),
      2 => (
          title: 'MathCity AI Terms of Service',
          notice:
              'Version 2026-12-06. These terms govern registration and service usage; final operator verification is required prior to store release.',
          sections: const [
            (
              '1. Service',
              'MathCity AI provides educational materials, exercises, games, and AI-assisted learning features. It is an educational aid, not a substitute for a teacher or professional advice. AI responses can be inaccurate.',
            ),
            (
              '2. Accounts and minors',
              'Provide accurate account details and keep sign-in credentials private. Minors should use the service with a parent or legal guardian. The operator must separately confirm its parental-consent and age-assurance processes.',
            ),
            (
              '3. User content and AI',
              'Do not include passwords, identity documents, or other sensitive personal data in prompts. Text, images, or audio submitted to an AI feature may be processed by an external AI provider and retained according to the service configuration. Review AI answers before relying on them.',
            ),
            (
              '4. Plans and payments',
              'Payment methods depend on the app build: Google Play is intended for the Play build; Click/Payme are intended for the standalone build. Before confirming a purchase, review the amount, billing period, renewal, and terms shown by the applicable store or payment provider. Digital access is activated only after server-side payment confirmation. Cancellation and refunds follow the applicable store or provider rules; verify current terms with them.',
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
              'An in-app support section is available. The source code lists support@mathcity.ai, but the mailbox has not been independently verified.',
            ),
          ],
        ),
      _ => (
          title: 'MathCity AI foydalanish shartlari',
          notice:
              'Versiya 2026-12-06. Ushbu shartlar ro‘yxatdan o‘tish va xizmatdan foydalanishda qo‘llanadi; nashr oldidan operator tomonidan yakuniy yuridik tasdiqlash talab etiladi.',
          sections: const [
            (
              '1. Xizmat',
              'MathCity AI o‘quv materiallari, mashqlar, o‘yinlar va AI yordamidagi ta’lim funksiyalarini taqdim etadi. Xizmat o‘qituvchi yoki professional maslahat o‘rnini bosmaydi. AI javoblarida xato bo‘lishi mumkin.',
            ),
            (
              '2. Hisob va voyaga yetmaganlar',
              'Hisob ma’lumotlarini to‘g‘ri kiriting va kirish ma’lumotlarini sir saqlang. Voyaga yetmaganlar xizmatdan ota-ona yoki qonuniy vasiy bilan foydalanishi tavsiya etiladi. Ota-ona roziligi va yoshni tekshirish jarayonlari operator tomonidan alohida tasdiqlanishi kerak.',
            ),
            (
              '3. Foydalanuvchi kontenti va AI',
              'So‘rovlarga parol, shaxsni tasdiqlovchi hujjat yoki boshqa maxfiy shaxsiy ma’lumotlarni kiritmang. AI funksiyasiga yuborilgan matn, rasm yoki ovoz tashqi AI provayderi tomonidan qayta ishlanishi va xizmat sozlamalariga muvofiq saqlanishi mumkin. AI javobini ishlatishdan oldin tekshiring.',
            ),
            (
              '4. Tarif va to‘lovlar',
              'To‘lov usuli ilova build’iga bog‘liq: Play build uchun Google Play, standalone build uchun Click/Payme mo‘ljallangan. Xaridni tasdiqlashdan oldin tegishli do‘kon yoki provayder ko‘rsatgan summa, davr, avtomatik yangilanish va shartlarni tekshiring. Raqamli kirish server to‘lovni tasdiqlagandan keyin faollashadi. Bekor qilish va refund tegishli do‘kon yoki provayder qoidalariga bog‘liq; amaldagi shartlarni ulardan tekshiring.',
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
              'Ilova ichida Qo‘llab-quvvatlash bo‘limi mavjud. Manba kodida support@mathcity.ai ko‘rsatilgan, lekin pochta qutisi mustaqil tekshirilmagan.',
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
              context.go('/welcome');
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
