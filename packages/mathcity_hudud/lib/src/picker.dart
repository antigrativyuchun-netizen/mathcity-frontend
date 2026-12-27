// Keep compatibility with Flutter versions that predate material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'catalog.dart';
import 'skyline.dart';

const _purple = Color(0xff6843e9);
const _ink = Color(0xff201f40);
const _muted = Color(0xff666781);
const _bg = Color(0xfff8f8ff);
const _aqua = Color(0xff008b89);
const _orange = Color(0xffc05a17);
const _titles = ['Viloyat yoki respublika', 'Tuman yoki shahar', 'Mahalla'];
const _colors = [_purple, _aqua, _orange];
const _icons = [Icons.map_rounded, Icons.apartment_rounded, Icons.home_rounded];
const _tints = [Color(0xffeee9ff), Color(0xffdef7f3), Color(0xffffeddc)];
TextStyle _txt(double size,
        {int weight = 600, Color color = _ink, double height = 1.28}) =>
    TextStyle(
        fontFamily: 'Manrope',
        package: 'mathcity_hudud',
        fontSize: size,
        color: color,
        fontVariations: [FontVariation('wght', weight.toDouble())],
        height: height,
        letterSpacing: size >= 22 ? -.7 : 0);
Widget _round(IconData icon, String label, VoidCallback action) =>
    IconButton.filled(
        tooltip: label,
        onPressed: action,
        style: IconButton.styleFrom(
            backgroundColor: const Color(0xebffffff),
            foregroundColor: _ink,
            minimumSize: const Size.square(46)),
        icon: Icon(icon, size: 22));

/// Returns null on Back or Skip. This does not remove a previous selection.
Future<HududChoice?> showHududPicker(
  BuildContext context, {
  HududChoice? initial,
  bool allowCustomName = true,
  HududCatalog? catalog,
}) =>
    Navigator.of(context).push<HududChoice>(MaterialPageRoute(
        builder: (_) => HududPage(
            initial: initial,
            catalog: catalog,
            allowCustomName: allowCustomName)));

class HududPage extends StatefulWidget {
  const HududPage(
      {super.key, this.initial, this.catalog, this.allowCustomName = true});
  final HududChoice? initial;
  final HududCatalog? catalog;
  final bool allowCustomName;
  @override
  State<HududPage> createState() => _HududPageState();
}

class _HududPageState extends State<HududPage> {
  HududCatalog? catalog;
  HududRegion? region;
  HududDistrict? district;
  Mahalla? mahalla;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = widget.catalog ?? await HududCatalog.load();
      if (!mounted) return;
      final old = widget.initial;
      final r = data.regions.where((v) => v.id == old?.region.id).firstOrNull;
      final d = r?.districts.where((v) => v.id == old?.district.id).firstOrNull;
      Mahalla? m;
      if (d != null && old != null) {
        if (old.mahalla.isCustom) {
          if (widget.allowCustomName) m = d.matchOrCreate(old.mahalla.name);
        } else {
          m = d.mahallas
              .where((v) => v.sourceIds.any(old.mahalla.sourceIds.contains))
              .firstOrNull;
        }
      }
      setState(() {
        catalog = data;
        region = r;
        district = d;
        mahalla = m;
        failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void _leave() {
    Navigator.of(context).maybePop();
  }

  Future<void> _open(int i) async {
    final all = catalog;
    if (all == null) return;
    if ((i == 1 && region == null) || (i == 2 && district == null)) return;
    final items = <List<HududItem>>[
      all.regions,
      region?.districts ?? [],
      district?.mahallas ?? []
    ][i];
    final selected = [region, district, mahalla][i];
    final result = await showModalBottomSheet<HududItem>(
        context: context,
        backgroundColor: Colors.transparent,
        barrierColor: const Color(0x76211943),
        useSafeArea: true,
        isScrollControlled: true,
        builder: (context) => _ChoiceSheet(
            index: i,
            items: items,
            selected: selected,
            parent: [
              'O‘zbekiston',
              region?.name ?? '',
              district?.name ?? ''
            ][i],
            manual: i == 2 && widget.allowCustomName ? district : null));
    if (!mounted || result == null || result == selected) return;
    setState(() {
      if (result is HududRegion) {
        region = result;
        district = null;
        mahalla = null;
      }
      if (result is HududDistrict) {
        district = result;
        mahalla = null;
      }
      if (result is Mahalla) mahalla = result;
    });
  }

  void _confirm() {
    final value = HududChoice(region!, district!, mahalla!);
    Navigator.of(context).pop(value);
  }

  Widget _row(int i) {
    final entry = [region, district, mahalla][i];
    final enabled = i == 0 || (i == 1 ? region != null : district != null);
    final next = enabled && entry == null;
    final hint =
        ['Viloyatni tanlang', 'Tumanni tanlang', 'Mahallani tanlang'][i];
    final label = enabled
        ? hint
        : (i == 1 ? 'Avval viloyatni tanlang' : 'Avval tumanni tanlang');
    return Semantics(
        button: true,
        enabled: enabled,
        label: '${_titles[i]}, ${entry?.name ?? label}',
        onTap: enabled ? () => _open(i) : null,
        excludeSemantics: true,
        child: Container(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(21),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x0852388a),
                      blurRadius: 16,
                      offset: Offset(0, 4))
                ]),
            child: Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                    side: BorderSide(
                        color: next
                            ? const Color(0xff8c6bf8)
                            : const Color(0xffe8e6f6),
                        width: next ? 1.6 : 1),
                    borderRadius: BorderRadius.circular(21)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    key: ValueKey('field$i'),
                    onTap: enabled ? () => _open(i) : null,
                    child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 14),
                        child: Row(children: [
                          _IconBlock(i),
                          const SizedBox(width: 13),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(_titles[i],
                                    style: _txt(12,
                                        weight: 700,
                                        color: next ? _purple : _muted)),
                                const SizedBox(height: 4),
                                Text(entry?.name ?? label,
                                    style: _txt(enabled ? 16 : 14,
                                        weight: entry == null ? 600 : 800,
                                        color: entry != null
                                            ? _ink
                                            : (enabled
                                                ? const Color(0xff524c70)
                                                : _muted))),
                              ])),
                          const SizedBox(width: 6),
                          Icon(
                              enabled
                                  ? Icons.keyboard_arrow_down_rounded
                                  : Icons.lock_outline_rounded,
                              size: enabled ? 24 : 17,
                              color: next ? _purple : const Color(0xff8887a3)),
                        ]))))));
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final sky = height < 620
        ? 105.0
        : height < 730
            ? 132.0
            : 177.0;
    return Scaffold(
        backgroundColor: _bg,
        body: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 530),
                child: SafeArea(
                    top: false,
                    child: CustomScrollView(slivers: [
                      SliverToBoxAdapter(
                          child: DecoratedBox(
                              decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                    Color(0xffe9e6ff),
                                    Color(0xffd2d1ff),
                                    Color(0xffffe1d7)
                                  ])),
                              child: Column(children: [
                                SafeArea(
                                    bottom: false,
                                    child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            14, 5, 14, 0),
                                        child: Row(children: [
                                          _round(Icons.arrow_back_rounded,
                                              'Orqaga', _leave),
                                          Expanded(
                                              child: Text('Hududim',
                                                  textAlign: TextAlign.center,
                                                  style:
                                                      _txt(18, weight: 800))),
                                          _round(Icons.refresh_rounded,
                                              'Tanlovni tozalash', () {
                                            setState(() {
                                              region = null;
                                              district = null;
                                              mahalla = null;
                                            });
                                          })
                                        ]))),
                                Stack(
                                    alignment: Alignment.bottomCenter,
                                    children: [
                                      SizedBox(
                                          height: sky,
                                          width: double.infinity,
                                          child: const CustomPaint(
                                              painter: HududSky())),
                                      Container(
                                          height: 21,
                                          decoration: const BoxDecoration(
                                              color: _bg,
                                              borderRadius:
                                                  BorderRadius.vertical(
                                                      top:
                                                          Radius.circular(32))))
                                    ]),
                              ]))),
                      SliverFillRemaining(
                          hasScrollBody: false,
                          child: Padding(
                              padding: const EdgeInsets.fromLTRB(21, 5, 21, 12),
                              child: failed
                                  ? Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                          Text('Hududlar ro‘yxati ochilmadi',
                                              textAlign: TextAlign.center,
                                              style: _txt(18)),
                                          TextButton(
                                              onPressed: () {
                                                setState(() => failed = false);
                                                _load();
                                              },
                                              child:
                                                  const Text('Qayta urinish')),
                                          TextButton(
                                              onPressed: _leave,
                                              child: const Text('Keyinroq'))
                                        ])
                                  : catalog == null
                                      ? const Center(
                                          child: CircularProgressIndicator(
                                              color: _purple))
                                      : Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                              Wrap(
                                                  alignment: WrapAlignment
                                                      .spaceBetween,
                                                  runSpacing: 10,
                                                  crossAxisAlignment:
                                                      WrapCrossAlignment.center,
                                                  children: [
                                                    Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                                horizontal: 10,
                                                                vertical: 6),
                                                        decoration: BoxDecoration(
                                                            color: const Color(
                                                                0xffebe7ff),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        30)),
                                                        child: Row(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              const Icon(
                                                                  Icons
                                                                      .public_rounded,
                                                                  size: 16,
                                                                  color:
                                                                      _purple),
                                                              const SizedBox(
                                                                  width: 5),
                                                              Flexible(
                                                                  child: Text(
                                                                      'O‘zbekiston',
                                                                      style: _txt(
                                                                          12,
                                                                          weight:
                                                                              800,
                                                                          color:
                                                                              const Color(0xff5637be)))),
                                                            ])),
                                                    Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          for (int i = 0;
                                                              i < 3;
                                                              i++)
                                                            AnimatedContainer(
                                                                duration:
                                                                    const Duration(
                                                                        milliseconds:
                                                                            170),
                                                                margin:
                                                                    const EdgeInsets
                                                                        .only(
                                                                        left:
                                                                            5),
                                                                height: 5,
                                                                width: 22,
                                                                decoration: BoxDecoration(
                                                                    borderRadius:
                                                                        BorderRadius
                                                                            .circular(
                                                                                6),
                                                                    color: [
                                                                              region,
                                                                              district,
                                                                              mahalla
                                                                            ][
                                                                                i] !=
                                                                            null
                                                                        ? _purple
                                                                        : const Color(
                                                                            0xffdedbf1)))
                                                        ]),
                                                  ]),
                                              const SizedBox(height: 10),
                                              Text('Hududingizni tanlang',
                                                  style: _txt(25, weight: 800)),
                                              const SizedBox(height: 18),
                                              _row(0),
                                              const SizedBox(height: 12),
                                              _row(1),
                                              const SizedBox(height: 12),
                                              _row(2),
                                              const SizedBox(height: 16),
                                              Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    const Icon(
                                                        Icons.shield_outlined,
                                                        size: 17,
                                                        color: _aqua),
                                                    const SizedBox(width: 6),
                                                    Flexible(
                                                        child: Text(
                                                            'Tanlovingiz faqat shu qurilmada qoladi.',
                                                            style: _txt(12,
                                                                color:
                                                                    _muted))),
                                                  ]),
                                              const SizedBox(height: 20),
                                              const Spacer(),
                                              _Button(
                                                  text: 'Tasdiqlash',
                                                  onTap: mahalla == null
                                                      ? null
                                                      : _confirm),
                                              TextButton(
                                                  key: const ValueKey('skip'),
                                                  onPressed: _leave,
                                                  child: Text('Keyinroq',
                                                      style: _txt(14,
                                                          weight: 800,
                                                          color: _purple))),
                                            ])))
                    ])))));
  }
}

class _IconBlock extends StatelessWidget {
  final int index;
  const _IconBlock(this.index);
  @override
  Widget build(BuildContext context) => Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
          color: _tints[index], borderRadius: BorderRadius.circular(15)),
      child: Icon(_icons[index], size: 24, color: _colors[index]));
}

class _Button extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  const _Button({required this.text, this.onTap});
  @override
  Widget build(BuildContext context) => Container(
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(19),
          gradient: onTap == null
              ? null
              : const LinearGradient(
                  colors: [Color(0xff794ef6), Color(0xff5c35da)]),
          boxShadow: onTap == null
              ? null
              : const [
                  BoxShadow(
                      color: Color(0x336640e4),
                      blurRadius: 16,
                      offset: Offset(0, 6))
                ]),
      child: FilledButton(
          key: const ValueKey('confirm'),
          onPressed: onTap,
          style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              backgroundColor: Colors.transparent,
              disabledBackgroundColor: const Color(0xffe3e1f3),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(19))),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Flexible(
                child: Text(text,
                    textAlign: TextAlign.center,
                    style: _txt(16,
                        weight: 800,
                        color: onTap == null ? _muted : Colors.white))),
            const SizedBox(width: 9),
            Icon(Icons.check_rounded,
                size: 22, color: onTap == null ? _muted : Colors.white)
          ])));
}

class _ChoiceSheet extends StatefulWidget {
  final int index;
  final String parent;
  final List<HududItem> items;
  final HududItem? selected;
  final HududDistrict? manual;
  const _ChoiceSheet(
      {required this.index,
      required this.items,
      required this.parent,
      required this.selected,
      this.manual});
  @override
  State<_ChoiceSheet> createState() => _ChoiceSheetState();
}

class _ChoiceSheetState extends State<_ChoiceSheet> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final focus = FocusNode();
  String q = '';
  bool manual = false;
  String? error;
  @override
  void dispose() {
    focus.dispose();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _change(String s) {
    setState(() {
      error = null;
      q = hududKey(s);
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void _save() {
    final message = hududNameError(input.text);
    if (message != null) {
      setState(() => error = message);
      return;
    }
    Navigator.of(context).pop(widget.manual!.matchOrCreate(input.text));
  }

  Widget _entry(HududItem it) {
    final yes = it == widget.selected;
    return Semantics(
        selected: yes,
        button: true,
        child: Material(
            color: yes ? const Color(0xfff1edff) : Colors.white,
            borderRadius: BorderRadius.circular(15),
            child: InkWell(
                onTap: () => Navigator.of(context).pop(it),
                borderRadius: BorderRadius.circular(15),
                child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 13, vertical: 16),
                    child: Row(children: [
                      Icon(
                          widget.index == 2
                              ? Icons.home_outlined
                              : _icons[widget.index],
                          color: yes ? _purple : _colors[widget.index],
                          size: 21),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text(it.name,
                              style: _txt(15,
                                  weight: yes ? 800 : 650,
                                  color: yes ? _purple : _ink))),
                      const SizedBox(width: 6),
                      Icon(
                          yes
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          size: 21,
                          color: yes ? _purple : const Color(0xffcecbdb))
                    ])))));
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final kids = widget.items.where((x) => x.search.contains(q)).toList();
    final field = TextField(
        key: const ValueKey('search'),
        controller: input,
        focusNode: focus,
        onChanged: _change,
        style: _txt(16),
        cursorColor: _purple,
        autocorrect: false,
        enableIMEPersonalizedLearning: false,
        maxLength: manual ? 64 : 80,
        enableSuggestions: false,
        textInputAction: manual ? TextInputAction.done : TextInputAction.search,
        onSubmitted: (_) {
          if (manual) _save();
        },
        decoration: InputDecoration(
            counterText: '',
            errorMaxLines: 4,
            errorText: error,
            errorStyle: _txt(12, color: const Color(0xffb23045)),
            fillColor: const Color(0xfff5f4fc),
            filled: true,
            prefixIcon: Icon(
                manual ? Icons.edit_outlined : Icons.search_rounded,
                color: _purple),
            suffixIcon: input.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Tozalash',
                    onPressed: () {
                      input.clear();
                      _change('');
                      focus.requestFocus();
                    },
                    icon: const Icon(Icons.cancel_rounded, color: _muted)),
            hintText: manual
                ? 'Mahalla nomi'
                : [
                    'Viloyatni qidirish',
                    'Tuman yoki shaharni qidirish',
                    'Mahallani qidirish'
                  ][widget.index],
            hintStyle: _txt(14, color: _muted),
            contentPadding: const EdgeInsets.all(14),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(17),
                borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(17),
                borderSide: const BorderSide(color: _purple, width: 1.5))));
    final head = Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
          height: 5,
          width: 42,
          margin: const EdgeInsets.only(top: 10, bottom: 6),
          decoration: BoxDecoration(
              color: const Color(0xffdcd9ec),
              borderRadius: BorderRadius.circular(3))),
      Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.parent,
              style: _txt(12, weight: 800, color: _purple),
              overflow: TextOverflow.ellipsis),
          Text(manual ? 'Nomini kiriting' : _titles[widget.index],
              style: _txt(21, weight: 800))
        ])),
        _round(manual ? Icons.arrow_back_rounded : Icons.close_rounded,
            manual ? 'Orqaga' : 'Yopish', () {
          if (manual) {
            setState(() {
              manual = false;
              error = null;
            });
          } else {
            Navigator.pop(context);
          }
        })
      ]),
      const SizedBox(height: 14),
      field,
      const SizedBox(height: 10),
    ]);
    final custom = TextButton.icon(
        key: const ValueKey('custom'),
        onPressed: () {
          setState(() => manual = true);
          focus.requestFocus();
        },
        icon: const Icon(Icons.add_circle_outline_rounded, color: _purple),
        label: Text('Mahallam ro‘yxatda yo‘q',
            style: _txt(14, color: _purple, weight: 750)));
    return Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 530),
            child: Container(
                decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(29))),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                height: h * .82,
                child: SafeArea(
                    top: false,
                    child: LayoutBuilder(builder: (ctx, limits) {
                      if (manual) {
                        return SingleChildScrollView(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                              head,
                              Text(
                                  'Faqat mahalla nomini yozing. Ko‘cha, uy raqami yoki telefonni kiritmang.',
                                  style: _txt(14, color: _muted)),
                              const SizedBox(height: 20),
                              _Button(text: 'Tanlash', onTap: _save),
                              const SizedBox(height: 20),
                            ]));
                      }
                      final compact = limits.maxHeight < 360 ||
                          MediaQuery.textScalerOf(context).scale(16) > 22;
                      final resultList = ListView.separated(
                          controller: scroll,
                          padding: EdgeInsets.zero,
                          itemCount: kids.length +
                              (kids.isEmpty ? 1 : 0) +
                              (compact ? 1 : 0) +
                              (compact && widget.manual != null ? 1 : 0),
                          separatorBuilder: (_, i) => const Divider(
                              color: Color(0xffefedf7), height: 1, indent: 45),
                          itemBuilder: (_, i) {
                            if (compact && i == 0) return head;
                            final j = i - (compact ? 1 : 0);
                            if (kids.isEmpty && j == 0)
                              return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 28),
                                  child: Text('Mos nom topilmadi',
                                      style: _txt(15, color: _muted),
                                      textAlign: TextAlign.center));
                            if (j >= kids.length) return custom;
                            return _entry(kids[j]);
                          });
                      return Column(children: [
                        if (!compact) head,
                        Expanded(child: resultList),
                        if (!compact && widget.manual != null) ...[
                          const Divider(height: 1, color: Color(0xffeceaf6)),
                          custom
                        ],
                      ]);
                    })))));
  }
}
