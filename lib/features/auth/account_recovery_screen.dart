import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/auth_design_tokens.dart';
import '../../core/widgets/mathcity_logo.dart';
import '../../core/widgets/neutral_age_check_dialog.dart';

class ReviewExpired implements Exception {
  const ReviewExpired();
}

Future<String> requestAccountReview(
    String proof, DateTime dob, String country) async {
  try {
    final response = await ApiClient().dio.post<Object?>(
      '/auth/recovery',
      options: Options(followRedirects: false),
      data: {
        'proof': proof,
        'dateOfBirth': RegionalConsentPolicy.calendarDate(dob),
        'countryCode': country,
      },
    );
    final body = response.data;
    if (response.statusCode == 202 &&
        body is Map &&
        body['success'] == true &&
        body['status'] == 'PENDING') {
      final id = body['caseId'];
      if (id is String &&
          RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$').hasMatch(id)) {
        return id;
      }
    }
    throw const FormatException();
  } on DioException catch (e) {
    if (e.response?.statusCode == 410) throw const ReviewExpired();
    rethrow;
  }
}

class AccountRecoveryScreen extends StatefulWidget {
  const AccountRecoveryScreen({
    super.key,
    required this.submit,
    this.hideTechnicalReceipt = false,
    this.allowGuestAction = true,
  });
  final Future<String> Function(DateTime, String) submit;
  final bool hideTechnicalReceipt;
  final bool allowGuestAction;

  @override
  State<AccountRecoveryScreen> createState() => _AccountRecoveryScreenState();
}

class _AccountRecoveryScreenState extends State<AccountRecoveryScreen> {
  static const _support = 'antigrativyuchun@gmail.com';
  int? _day, _month, _year;
  String? _country, _error, _receipt;
  bool _busy = false, _expired = false;

  void _update(VoidCallback change) => setState(() {
        change();
        _error = null;
      });

  Future<void> _submit() async {
    if (_busy || _receipt != null || _expired) return;
    if (_day == null ||
        _month == null ||
        _year == null ||
        _country == null ||
        _day! > RegionalConsentPolicy.daysInMonth(_year, _month)) {
      setState(() => _error = 'Tug‘ilgan sanangiz va hududingizni tanlang.');
      return;
    }
    final dob = DateTime.utc(_year!, _month!, _day!);
    if (!RegionalConsentPolicy.allowsAccount(dob, _country,
        now: DateTime.now().toUtc())) {
      setState(() => _error = widget.allowGuestAction
          ? RegionalConsentPolicy.underAgeMessage
          : RegionalConsentPolicy.underAgeAccountOnlyMessage);
      return;
    }
    _update(() => _busy = true);
    try {
      final receipt = await widget.submit(dob, _country!);
      if (!mounted) return;
      if (widget.hideTechnicalReceipt) {
        Navigator.of(context).pop('submitted_pending');
        return;
      }
      setState(() {
        _receipt = receipt;
        _day = _month = _year = null;
        _country = null;
      });
    } on ReviewExpired {
      if (!mounted) return;
      setState(() {
        _expired = true;
        _error =
            'So‘rov muddati tugagan yoki cheklangan. Qayta kiring yoki yordam xizmatiga murojaat qiling.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'So‘rov qabul qilingani tasdiqlanmadi. Internetni tekshirib, qayta urinib ko‘ring.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _contact() => showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Yordam xizmati'),
          content: SingleChildScrollView(
              child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SelectableText(_support),
              const SizedBox(height: 12),
              Text(_receipt == null
                  ? 'Hisobni tiklash yoki obuna haqida savol berishingiz mumkin.'
                  : 'Murojaat raqamingizni ko‘rsating. Foydalanilmagan obuna bo‘yicha ham yordam so‘rashingiz mumkin.'),
              const SizedBox(height: 8),
              const Text(
                  'Email orqali tug‘ilgan sana, parol, hujjat, tasdiqlash kodi yoki karta ma’lumotlarini yubormang.'),
            ],
          )),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Yopish')),
            TextButton(
                onPressed: () async {
                  await Clipboard.setData(const ClipboardData(text: _support));
                  if (dialog.mounted) Navigator.pop(dialog);
                },
                child: const Text('Manzilni nusxalash')),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pending = _receipt != null;
    return Scaffold(
      backgroundColor: AuthTokens.bg(context),
      appBar: AppBar(backgroundColor: AuthTokens.bg(context), elevation: 0),
      body: SafeArea(
          child: Center(
              child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AuthTokens.card(context),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: AuthTokens.line(context)),
            ),
            child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                        child: MathCityLogo(
                            size: 82, isDark: AuthTokens.isDark(context))),
                    const SizedBox(height: 20),
                    Semantics(
                        header: true,
                        liveRegion: true,
                        child: Text(
                          pending
                              ? 'So‘rovingiz qabul qilindi'
                              : 'Yoshingizni qayta tasdiqlang',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AuthTokens.ink(context)),
                        )),
                    const SizedBox(height: 10),
                    Text(
                        pending
                            ? 'Hisobingiz hali ochilmadi. Yordam xizmatiga quyidagi raqam bilan murojaat qiling. Tekshiruv yakunlangach, qayta kiring.'
                            : 'Hisobingizdagi yosh ma’lumotini tekshirish kerak. Tekshiruv davomida coin, XP va o‘qish natijalaringiz saqlanadi.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: AuthTokens.ink(context), height: 1.45)),
                    const SizedBox(height: 20),
                    if (pending) ...[
                      Icon(Icons.mark_email_read_outlined,
                          size: 36, color: AuthTokens.brand(context)),
                      const SizedBox(height: 10),
                      SelectableText(_receipt!, textAlign: TextAlign.center),
                    ] else if (!_expired) ...[
                      AbsorbPointer(
                          absorbing: _busy,
                          child: Column(children: [
                            ModernBirthDatePicker(
                              day: _day,
                              month: _month,
                              year: _year,
                              onDayChanged: (v) => _update(() => _day = v),
                              onMonthChanged: (v) => _update(() => _month = v),
                              onYearChanged: (v) => _update(() => _year = v),
                            ),
                            const SizedBox(height: 16),
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              decoration: const InputDecoration(
                                  labelText: 'Hudud',
                                  border: OutlineInputBorder()),
                              items: [
                                for (final r in RegionalConsentPolicy.regions)
                                  DropdownMenuItem(
                                      value: r.code,
                                      child: Text(r.label,
                                          overflow: TextOverflow.ellipsis))
                              ],
                              onChanged: (v) => _update(() => _country = v),
                            ),
                          ])),
                      const SizedBox(height: 12),
                      const Text(
                          'Sana faqat yosh chegarasini tekshirish uchun ishlatiladi. Hisob alohida tekshiruvdan keyin ochiladi. Hujjat yubormang.'),
                    ],
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Semantics(
                            liveRegion: true,
                            child: Text(_error!,
                                style:
                                    TextStyle(color: theme.colorScheme.error))),
                      ),
                    const SizedBox(height: 18),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: AuthTokens.brandLight,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 50)),
                      onPressed: _busy
                          ? null
                          : pending || _expired
                              ? () => Navigator.pop(context)
                              : _submit,
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  semanticsLabel: 'Yuborilmoqda'))
                          : Text(pending || _expired
                              ? 'Kirishga qaytish'
                              : 'Davom etish'),
                    ),
                    if (widget.allowGuestAction) ...[
                      const SizedBox(height: 8),
                      OutlinedButton(
                          onPressed:
                              _busy ? null : () => Navigator.pop(context, true),
                          child: const Text('Mehmon sifatida davom etish',
                              textAlign: TextAlign.center)),
                    ],
                    TextButton.icon(
                        onPressed: _contact,
                        icon: const Icon(Icons.support_agent),
                        label: const Text('Yordam bilan bog‘lanish',
                            textAlign: TextAlign.center)),
                  ],
                )),
          ),
        ),
      ))),
    );
  }
}
