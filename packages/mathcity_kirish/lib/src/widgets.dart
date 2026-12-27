part of '../mathcity_kirish.dart';

const _violet = Color(0xff6244ed),
    _ink = Color(0xff201c40),
    _linkInk = Color(0xff5638c4),
    _muted = Color(0xff666181),
    _line = Color(0xffe6e4f3);
TextStyle _txt(double size,
        {Color color = _ink, double weight = 600, double height = 1.28}) =>
    TextStyle(
        fontFamily: 'Manrope',
        package: 'mathcity_kirish',
        fontVariations: [FontVariation('wght', weight)],
        fontSize: size,
        color: color,
        letterSpacing: size >= 24 ? -.85 : 0,
        height: height);

class _Panel extends StatelessWidget {
  final List<Widget> children;
  const _Panel({required this.children});
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0xffedebf9)),
          boxShadow: const [
            BoxShadow(
                blurRadius: 24, offset: Offset(0, 9), color: Color(0x105342ad))
          ]),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children));
}

class _Action extends StatelessWidget {
  const _Action(
      {required this.name,
      required this.label,
      required this.icon,
      required this.onTap,
      required this.filled,
      required this.google,
      required this.busy});
  final String name, label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool filled, google, busy;
  @override
  Widget build(BuildContext context) {
    final color = filled
        ? Colors.white
        : google
            ? const Color(0xff1f1f1f)
            : _linkInk;
    final shape = BorderRadius.circular(google ? 28 : 17);
    final mark = google
        ? Image.asset('assets/google_G.png',
            package: 'mathcity_kirish',
            width: 20,
            height: 20,
            fit: BoxFit.contain,
            excludeFromSemantics: true)
        : Icon(icon, size: 22, color: color);
    final labelWidget = Flexible(
        child: Text(label,
            textAlign: TextAlign.center,
            style: google
                ? const TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: Color(0xff1f1f1f))
                : _txt(15, weight: 800, color: color)));
    return Semantics(
        button: true,
        enabled: onTap != null,
        child: Opacity(
            opacity: onTap == null && !busy ? 0.55 : 1,
            child: Container(
                decoration: BoxDecoration(
                    gradient: filled
                        ? const LinearGradient(
                            colors: [Color(0xff5741ee), Color(0xff7c44ed)])
                        : null,
                    color: filled ? null : Colors.white,
                    boxShadow: filled
                        ? const [
                            BoxShadow(
                                blurRadius: 14,
                                color: Color(0x356c37eb),
                                offset: Offset(0, 6))
                          ]
                        : null,
                    borderRadius: shape,
                    border: filled
                        ? null
                        : Border.all(
                            color: google
                                ? const Color(0xff747775)
                                : const Color(0xffbdb2fc),
                            width: google ? 1 : 1.3)),
                child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                        key: ValueKey(name),
                        borderRadius: shape,
                        onTap: onTap,
                        child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 54),
                            child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 12, horizontal: 12),
                                child: busy
                                    ? Center(
                                        child: SizedBox.square(
                                            dimension: 22,
                                            child: CircularProgressIndicator(
                                                semanticsLabel: 'Kutilmoqda',
                                                color: color,
                                                strokeWidth: 2.4)))
                                    : Row(mainAxisAlignment: MainAxisAlignment.center, children: name == 'password' ? [labelWidget, const SizedBox(width: 10), mark] : [mark, const SizedBox(width: 10), labelWidget]))))))));
  }
}
