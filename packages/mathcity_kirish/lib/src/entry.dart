part of '../mathcity_kirish.dart';

enum _Screen { welcome, login, review }

/// Use a fresh key per account. The existing app is responsible for revoking
/// stale authentication attempts on logout, scope changes or disposal.
class MathCityEntry extends StatefulWidget {
  const MathCityEntry({super.key, required this.access, this.brand});
  final MathCityAccess access;

  /// Supply the existing app icon if desired. No network-loaded images.
  final Widget? brand;
  @override
  State<MathCityEntry> createState() => _MathCityEntryState();
}

class _MathCityEntryState extends State<MathCityEntry>
    with WidgetsBindingObserver {
  final _id = TextEditingController();
  final _secret = TextEditingController();
  final _focus = FocusNode();
  _Screen screen = _Screen.welcome;
  String? message;
  String? action;
  bool revealed = false;
  Timer? _timer;
  int generation = 0;
  bool get busy => action != null;
  static const _unavailable =
      'Xizmatga ulanib bo‘lmadi. Birozdan keyin qayta urinib ko‘ring.';

  @override
  void initState() {
    super.initState();
    registerKirishLicense();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant MathCityEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.access, oldWidget.access)) {
      generation++;
      _wipe();
      screen = _Screen.welcome;
      action = null;
      message = null;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && revealed) _hide();
  }

  @override
  void dispose() {
    generation++;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _focus.dispose();
    _id.dispose();
    _secret.dispose();
    super.dispose();
  }

  void _hide() {
    _timer?.cancel();
    if (mounted && revealed) setState(() => revealed = false);
  }

  void _toggle() {
    if (revealed) {
      _hide();
      return;
    }
    setState(() => revealed = true);
    _timer = Timer(const Duration(seconds: 8), _hide);
  }

  void _wipe() {
    _timer?.cancel();
    revealed = false;
    _id.clear();
    _secret.clear();
  }

  void _back() {
    if (busy) return;
    FocusScope.of(context).unfocus();
    _wipe();
    setState(() {
      screen = _Screen.welcome;
      message = null;
    });
  }

  void _edited(String _) {
    if (message != null) setState(() => message = null);
  }

  Future<void> _perform(String name) async {
    if (busy || !mounted) return;
    if (name == 'password' &&
        (_id.text.trim().isEmpty || _secret.text.isEmpty)) {
      setState(() => message = _id.text.trim().isEmpty
          ? 'Login yoki emailni kiriting.'
          : 'Parolni kiriting.');
      return;
    }
    FocusScope.of(context).unfocus();
    _hide();
    final id = ++generation;
    final service = widget.access;
    bool current() => mounted && generation == id;
    setState(() {
      action = name;
      message = null;
    });
    try {
      switch (name) {
        case 'privacy':
          await service.privacy(context);
          return;
        case 'terms':
          await service.terms(context);
          return;
        case 'help':
          await service.support(context);
          return;
        case 'forgot':
          _secret.clear();
          await service.forgotPassword(context);
          return;
        case 'guest':
          _wipe();
          await service.guest(context);
          return;
        case 'start':
          final gate = await service.checkAge(context);
          if (!current()) return;
          switch (gate) {
            case GateResult.allowed:
              screen = _Screen.login;
              break;
            case GateResult.restricted:
              message =
                  'Bu hisob bilan kirish hozircha mumkin emas. Darslarni mehmon sifatida ochishingiz mumkin.';
              break;
            case GateResult.cancelled:
              break;
            case GateResult.unavailable:
              message =
                  'Yoshni tekshirib bo‘lmadi. Qayta urinib ko‘ring yoki mehmon sifatida davom eting.';
              break;
          }
          return;
        case 'password':
        case 'google':
          if (screen != _Screen.login) return;
          if (name == 'google') _secret.clear();
          final outcome = name == 'google'
              ? await service.google(context)
              : await service.password(context, _id.text.trim(), _secret.text);
          if (!current()) return;
          switch (outcome) {
            case LoginResult.ready:
              _wipe();
              if (!mounted) return;
              final opened = await service.enterHome(context);
              if (current() && !opened) {
                screen = _Screen.welcome;
                message = 'Seans tasdiqlanmadi. Qayta kiring.';
              }
              return;
            case LoginResult.pendingReview:
              _wipe();
              screen = _Screen.review;
              return;
            case LoginResult.restricted:
              _wipe();
              screen = _Screen.welcome;
              message =
                  'Hisobga kirish cheklangan. Mehmon sifatida davom etishingiz mumkin.';
              return;
            case LoginResult.cancelled:
              return;
            case LoginResult.invalidCredentials:
              message = name == 'google'
                  ? 'Google orqali kirish tasdiqlanmadi. Akkauntni qayta tanlang.'
                  : 'Login yoki parolni tekshiring. Google orqali ro‘yxatdan o‘tgan bo‘lsangiz, Google tugmasidan foydalaning.';
              return;
            case LoginResult.throttled:
              message =
                  'Urinishlar soni ko‘paydi. Biroz kutib, yana urinib ko‘ring.';
              return;
            case LoginResult.noNetwork:
              message =
                  'Internetga ulanishni tekshiring yoki mehmon sifatida davom eting.';
              return;
            case LoginResult.unavailable:
              message = _unavailable;
              return;
            case LoginResult.needsVerification:
              message =
                  'Kirish uchun qo‘shimcha tasdiqlash zarur. Yordam xizmatiga murojaat qilishingiz mumkin.';
              return;
            case LoginResult.profileIncomplete:
              message =
                  'Profilni to‘ldirish yakunlanmadi. Kirishni qayta boshlang.';
              return;
            case LoginResult.googleSetup:
              message =
                  'Google orqali kirish hozir ishlamayapti. Keyinroq qayta urinib ko‘ring.';
              return;
          }
        default:
          return;
      }
    } catch (_) {
      if (current()) message = _unavailable;
    } finally {
      if (current()) setState(() => action = null);
    }
  }

  Widget _button(String name, String label, IconData icon,
          {bool filled = false, bool google = false}) =>
      _Action(
          name: name,
          label: label,
          icon: icon,
          busy: action == name,
          filled: filled,
          google: google,
          onTap: busy ? null : () => _perform(name));
  Widget _link(String name, String label) => TextButton(
      key: ValueKey(name),
      onPressed: busy ? null : () => _perform(name),
      style: TextButton.styleFrom(
          foregroundColor: _violet,
          minimumSize: const Size(46, 48),
          padding: const EdgeInsets.symmetric(horizontal: 8)),
      child: Text(label,
          textAlign: TextAlign.center,
          style: _txt(13, weight: 750, color: _linkInk)));
  // Keep input elements and keyboard focus stable when an error disappears.
  Widget _notice() =>
      KeyedSubtree(key: const ValueKey('feedback'), child: _noticeBody());
  Widget _noticeBody() {
    if (message == null) return const SizedBox.shrink();
    return Semantics(
        liveRegion: true,
        child: Container(
            key: const ValueKey('notice'),
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
                color: const Color(0xfffff1ed),
                borderRadius: BorderRadius.circular(16)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline_rounded,
                  color: Color(0xff9a3624), size: 20),
              const SizedBox(width: 9),
              Expanded(
                  child: Text(message!,
                      style: _txt(13, color: const Color(0xff852817))))
            ])));
  }

  Widget _brand({bool back = false}) {
    final logo = Row(mainAxisSize: MainAxisSize.min, children: [
      SizedBox.square(
          dimension: 34,
          child: widget.brand == null
              ? const CustomPaint(painter: _Logo())
              : ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: widget.brand)),
      const SizedBox(width: 9),
      Flexible(
          child: Text.rich(
              TextSpan(text: 'MathCity ', children: [
                TextSpan(
                    text: 'AI', style: _txt(19, weight: 850, color: _violet))
              ]),
              style: _txt(19, weight: 850),
              textAlign: TextAlign.center))
    ]);
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      if (back)
        IconButton(
            key: const ValueKey('back'),
            onPressed: busy ? null : _back,
            tooltip: 'Orqaga',
            style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _ink,
                minimumSize: const Size.square(46)),
            icon: const Icon(Icons.arrow_back_rounded)),
      Expanded(child: Center(child: logo)),
      if (back) const SizedBox(width: 46),
    ]);
  }

  Widget _welcome(double height) {
    final artHeight = (height * .31).clamp(160.0, 300.0);
    return Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(children: [
            const SizedBox(height: 13),
            _brand(),
            SizedBox(
                height: artHeight,
                width: double.infinity,
                child: const CustomPaint(painter: _CityBook())),
            Text('Matematikani birga\no‘rganamiz!',
                style: _txt(30, weight: 850, height: 1.18),
                textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Text('Darslar, mini-testlar va Ustoz AI\ninternetsiz ham ishlaydi.',
                style: _txt(15, color: _muted, height: 1.45),
                textAlign: TextAlign.center),
            const SizedBox(height: 24),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Panel(children: [
              _notice(),
              _button(
                  'guest', 'Mehmon sifatida boshlash', Icons.explore_rounded,
                  filled: true),
              const SizedBox(height: 12),
              _button('start', 'Hisobga kirish', Icons.person_outline_rounded),
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.shield_outlined, color: _muted, size: 17),
                const SizedBox(width: 6),
                Flexible(
                    child: Text('O‘zbekistonda bulutli hisob 18 yoshdan.',
                        style: _txt(12, color: _muted),
                        textAlign: TextAlign.center))
              ]),
            ]),
            const SizedBox(height: 12),
            _legal(),
          ]),
        ]);
  }

  Widget _legal() => Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _link('privacy', 'Maxfiylik siyosati'),
            _link('terms', 'Foydalanish shartlari')
          ]);
  Widget _field(bool pass) {
    final label = pass ? 'Parol' : 'Login yoki email';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(label, style: _txt(14, weight: 760)),
      const SizedBox(height: 8),
      Semantics(
          label: label,
          child: TextField(
              key: ValueKey(pass ? 'pass' : 'id'),
              controller: pass ? _secret : _id,
              focusNode: pass ? _focus : null,
              readOnly: busy,
              autofillHints: [
                pass ? AutofillHints.password : AutofillHints.username
              ],
              keyboardType: pass
                  ? TextInputType.visiblePassword
                  : TextInputType.emailAddress,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              smartDashesType: SmartDashesType.disabled,
              smartQuotesType: SmartQuotesType.disabled,
              style: _txt(16, weight: 650),
              cursorColor: _violet,
              obscureText: pass && !revealed,
              textInputAction:
                  pass ? TextInputAction.done : TextInputAction.next,
              onChanged: _edited,
              onSubmitted: (_) {
                if (pass) {
                  _perform('password');
                } else {
                  _focus.requestFocus();
                }
              },
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xfff8f8fe),
                prefixIcon: Icon(
                    pass
                        ? Icons.lock_outline_rounded
                        : Icons.person_outline_rounded,
                    color: _muted,
                    size: 21),
                suffixIcon: pass
                    ? IconButton(
                        key: const ValueKey('eye'),
                        tooltip: revealed
                            ? 'Parolni yashirish'
                            : 'Parolni ko‘rsatish',
                        onPressed: busy ? null : _toggle,
                        icon: Icon(
                            revealed
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: _muted,
                            size: 21))
                    : null,
                hintText: pass ? 'Parolingiz' : 'Login yoki email manzilingiz',
                hintStyle:
                    _txt(14, color: const Color(0xff78738e), weight: 500),
                enabledBorder: _border(false),
                focusedBorder: _border(true),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 17),
              ))),
    ]);
  }

  InputBorder _border(bool focused) => OutlineInputBorder(
      borderSide: BorderSide(
          color: focused ? _violet : const Color(0xffdfdef0),
          width: focused ? 1.6 : 1),
      borderRadius: BorderRadius.circular(16));
  Widget _login() => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _brand(back: true),
            const SizedBox(height: 27),
            Text('Xush kelibsiz!',
                textAlign: TextAlign.center, style: _txt(29, weight: 840)),
            const SizedBox(height: 8),
            Text('O‘qishni qolgan joyingizdan davom ettiring.',
                style: _txt(14, color: _muted), textAlign: TextAlign.center),
            const SizedBox(height: 25),
            _Panel(children: [
              _notice(),
              _button('google', 'Google orqali kirish', Icons.login,
                  google: true),
              const SizedBox(height: 17),
              Row(children: [
                const Expanded(child: Divider(color: _line)),
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Text('yoki', style: _txt(13, color: _muted))),
                const Expanded(child: Divider(color: _line))
              ]),
              const SizedBox(height: 15),
              AutofillGroup(
                  key: const ValueKey('credentials'),
                  onDisposeAction: AutofillContextAction.cancel,
                  child: Column(children: [
                    _field(false),
                    const SizedBox(height: 17),
                    _field(true)
                  ])),
              Align(
                  alignment: Alignment.centerRight,
                  child: _link('forgot', 'Parolni unutdingizmi?')),
              const SizedBox(height: 7),
              _button('password', 'Kirish', Icons.arrow_forward_rounded,
                  filled: true),
              if (message != null)
                _link('help', 'Yordam bilan bog‘lanish')
              else
                const SizedBox.shrink()
            ]),
            const SizedBox(height: 9),
            _link('guest', 'Mehmon sifatida davom etish'),
          ]);
  Widget _review() => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _brand(back: true),
            const SizedBox(height: 32),
            _Panel(children: [
              const SizedBox(height: 16),
              const CircleAvatar(
                  radius: 37,
                  backgroundColor: Color(0xffeee8ff),
                  child: Icon(Icons.mark_email_read_rounded,
                      size: 38, color: _violet)),
              const SizedBox(height: 20),
              Text('So‘rov ko‘rib chiqilmoqda',
                  textAlign: TextAlign.center, style: _txt(24, weight: 800)),
              const SizedBox(height: 12),
              Text(
                  'Hisob bo‘yicha so‘rovingiz hali yakunlanmagan. Keyinroq qayta kiring yoki yordam xizmatiga murojaat qiling.',
                  textAlign: TextAlign.center,
                  style: _txt(15, color: _muted, height: 1.45)),
              const SizedBox(height: 24),
              _notice(),
              _button('help', 'Yordam bilan bog‘lanish',
                  Icons.support_agent_rounded,
                  filled: true),
              const SizedBox(height: 12),
              _button('guest', 'Mehmon sifatida davom etish',
                  Icons.explore_outlined),
              const SizedBox(height: 4),
              TextButton(
                  onPressed: busy ? null : _back,
                  child: Text('Kirishga qaytish',
                      style: _txt(14, color: _linkInk, weight: 750))),
            ])
          ]);
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope<Object?>(
        canPop: !busy && screen == _Screen.welcome,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && !busy && screen != _Screen.welcome) _back();
        },
        child: Theme(
            data: theme.copyWith(
                colorScheme: ColorScheme.fromSeed(
                    seedColor: _violet, brightness: Brightness.light),
                textSelectionTheme: const TextSelectionThemeData(
                    cursorColor: _violet, selectionColor: Color(0x386147ec))),
            child: Scaffold(
                backgroundColor: const Color(0xfff7f6ff),
                body: DecoratedBox(
                    decoration: const BoxDecoration(
                        gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xffeaeaff),
                        Color(0xfff9f7ff),
                        Color(0xfff3f1ff)
                      ],
                    )),
                    child:
                        SafeArea(child: LayoutBuilder(builder: (context, box) {
                      final height = box.maxHeight;
                      return Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 500),
                              child: SingleChildScrollView(
                                  key: ValueKey(screen),
                                  keyboardDismissBehavior:
                                      ScrollViewKeyboardDismissBehavior.onDrag,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 12),
                                  child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                          minHeight: math.max(0, height - 24)),
                                      child: switch (screen) {
                                        _Screen.welcome =>
                                          _welcome(math.min(height, 870)),
                                        _Screen.login => _login(),
                                        _Screen.review => _review(),
                                      }))));
                    }))))));
  }
}
