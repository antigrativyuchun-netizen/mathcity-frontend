import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _prefix = 'packages/mathcity_hudud/';
bool _registered = false;
void registerHududLicenses() {
  if (_registered) return;
  _registered = true;
  LicenseRegistry.addLicense(() async* {
    for (final name in ['UZ-DATA-LICENSE', 'Manrope-OFL']) {
      final license = await rootBundle.loadString('${_prefix}docs/$name.txt');
      yield LicenseEntryWithLineBreaks(['mathcity_hudud / $name'], license);
    }
  });
}

String hududKey(String raw) {
  const tr = <String, String>{
    'а': 'a',
    'б': 'b',
    'в': 'v',
    'г': 'g',
    'д': 'd',
    'е': 'e',
    'ё': 'yo',
    'ж': 'j',
    'з': 'z',
    'и': 'i',
    'й': 'y',
    'к': 'k',
    'л': 'l',
    'м': 'm',
    'н': 'n',
    'о': 'o',
    'п': 'p',
    'р': 'r',
    'с': 's',
    'т': 't',
    'у': 'u',
    'ф': 'f',
    'х': 'x',
    'ц': 's',
    'ч': 'ch',
    'ш': 'sh',
    'щ': 'sh',
    'ы': 'i',
    'э': 'e',
    'ю': 'yu',
    'я': 'ya',
    'қ': 'q',
    'ҳ': 'h',
    'ғ': 'g',
    'ў': 'o',
    'ә': 'a',
    'ө': 'o',
    'ү': 'u',
    'ң': 'n',
    'á': 'a',
    'ó': 'o',
    'ú': 'u',
    'ń': 'n',
    'ı': 'i',
    'ǵ': 'g',
  };
  return raw
      .toLowerCase()
      .split('')
      .map((c) => tr[c] ?? c)
      .join()
      .replaceAll(RegExp('[^a-z0-9]'), '');
}

String? hududNameError(String value) {
  final s = value.trim();
  if (s.length < 2 ||
      s.length > 64 ||
      !RegExp(r'[a-zA-ZА-Яа-яёЁЎўҚқҒғҲҳÁáÓóÚúŃńǴǵӘәҮүӨөҢң]').hasMatch(s)) {
    return 'Mahalla nomini kiriting';
  }
  if (!RegExp(r"""^[a-zA-ZА-Яа-яёЁЎўҚқҒғҲҳÁáÓóÚúŃńǴǵӘәҮүӨөҢң0-9 .‘’ʼʻ`'()-]+$""")
          .hasMatch(s) ||
      s.replaceAll(RegExp(r'\D'), '').length > 4 ||
      RegExp(r"(^|\s)(uy|xonadon|ko[ʻʼ‘’']?cha(si)?|tel|telefon)([\s.-]|$)",
              caseSensitive: false)
          .hasMatch(s)) {
    return 'Faqat mahalla nomini yozing. Uy yoki telefon raqamini kiritmang.';
  }
  return null;
}

@immutable
abstract class HududItem {
  final String name;
  final String? id;
  final String search;
  HududItem(this.id, this.name, [String alias = ''])
      : search = '${hududKey(name)} ${hududKey(alias)}';
}

class Mahalla extends HududItem {
  final List<String> sourceIds;
  Mahalla._(String name, List<String> ids)
      : sourceIds = List.unmodifiable(ids),
        super(ids.length == 1 ? ids.first : null, name);
  bool get isCustom => sourceIds.isEmpty;
  bool get isAmbiguous => sourceIds.length > 1;
}

class HududDistrict extends HududItem {
  final List<Mahalla> mahallas;
  HududDistrict._(String id, String name, List<Mahalla> values)
      : mahallas = List.unmodifiable(values),
        super(
            id,
            name,
            const {
                  'Toyloq tumani': 'Tayloq',
                  'Sergeli tumani': 'Sirg‘ali',
                  'Jalaquduq tumani': 'Jalolquduq',
                  'Qo‘shko‘pir tumani': 'Qo‘shko‘prik',
                  'Marhamat tumani': 'Marxamat',
                  'Shahrixon tumani': 'Shaxrixon',
                  'Shayxontohur tumani': 'Shayxontoxur',
                  'Buvayda tumani': 'Buvaydo',
                  'Hazorasp tumani': 'Xazorasp',
                  'Piskent tumani': 'Pskent'
                }[name] ??
                '');
  Mahalla matchOrCreate(String text) {
    final s = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final error = hududNameError(s);
    if (error != null) throw FormatException(error);
    final k = hududKey(s);
    for (final m in mahallas) {
      if (hududKey(m.name) == k) return m;
    }
    return Mahalla._(s, []);
  }
}

class HududRegion extends HududItem {
  final List<HududDistrict> districts;
  HududRegion._(String id, String name, List<HududDistrict> values)
      : districts = List.unmodifiable(values),
        super(id, name);
}

/// A value can only be created for a consistent path in the catalogue.
@immutable
class HududChoice {
  final HududRegion region;
  final HududDistrict district;
  final Mahalla mahalla;
  String get countryCode => 'UZ';
  String get label => [region.name, district.name, mahalla.name].join(' · ');
  HududChoice(this.region, this.district, this.mahalla) {
    if (!region.districts.contains(district) ||
        (!mahalla.isCustom && !district.mahallas.contains(mahalla))) {
      throw ArgumentError('Hududlar bir-biriga mos kelmaydi.');
    }
  }
}

class HududCatalog {
  final List<HududRegion> regions;
  HududCatalog._(List<HududRegion> rows) : regions = List.unmodifiable(rows);
  static HududCatalog? _cache;
  static Future<HududCatalog> load() async {
    registerHududLicenses();
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('${_prefix}assets/uz.json');
    final ready = await compute(parse, raw, debugLabel: 'MathCity hudud');
    return _cache ??= ready;
  }

  static HududCatalog parse(String raw) {
    final data = jsonDecode(raw) as Map<String, dynamic>;
    if (data['country'] != 'UZ' || data['schema'] != 1)
      throw const FormatException('UZ katalogi kerak.');
    final ids = <String>{};
    String readId(dynamic x) {
      if (x is! String || x.isEmpty || !ids.add(x))
        throw const FormatException('Identifikator xato.');
      return x;
    }

    String label(dynamic x) {
      if (x is! String || x.trim().isEmpty)
        throw const FormatException('Nomi bo‘sh.');
      return x;
    }

    final regions = <HududRegion>[];
    for (final reg in data['regions'] as List) {
      final districts = <HududDistrict>[];
      for (final dis in reg['districts'] as List) {
        final items = <Mahalla>[];
        for (final x in dis['items'] as List) {
          final itemsIds = (x[1] as List).map(readId).toList();
          if (itemsIds.isEmpty)
            throw const FormatException('Mahalla ID si yo‘q.');
          items.add(Mahalla._(label(x[0]), itemsIds));
        }
        if (items.isEmpty) throw const FormatException('Mahallalar yo‘q.');
        districts
            .add(HududDistrict._(readId(dis['id']), label(dis['name']), items));
      }
      if (districts.isEmpty) throw const FormatException('Tumanlar yo‘q.');
      regions
          .add(HududRegion._(readId(reg['id']), label(reg['name']), districts));
    }
    if (regions.length != 14)
      throw const FormatException('Hududlar soni xato.');
    return HududCatalog._(regions);
  }
}
