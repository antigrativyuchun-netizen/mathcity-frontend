import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_hudud/mathcity_hudud.dart';

void main() {
  final raw = File('assets/uz.json').readAsStringSync();
  final catalog = HududCatalog.parse(raw);
  final districts = catalog.regions.expand((r) => r.districts);
  final mahallas = districts.expand((d) => d.mahallas);
  final samarqand =
      catalog.regions.firstWhere((r) => r.name == 'Samarqand viloyati');
  final urgut = samarqand.districts.firstWhere((d) => d.name == 'Urgut tumani');

  test('UZ catalog snapshot and ID coverage', () {
    expect(catalog.regions.length, 14);
    expect(districts.length, 208);
    expect(mahallas.length, 9034);
    expect(mahallas.where((m) => m.isAmbiguous).length, 5);
    expect(mahallas.expand((m) => m.sourceIds).toSet().length, 9039);
    expect(mahallas.where((m) => m.isAmbiguous).every((m) => m.id == null),
        isTrue);
    expect(urgut.mahallas.length, 116);
    expect(districts.every((d) => d.mahallas.isNotEmpty), isTrue);
    expect(catalog.regions.last.districts, isNotEmpty);
  });
  test('Every name is reachable with its own parent', () {
    for (final r in catalog.regions) {
      for (final d in r.districts) {
        for (final m in d.mahallas) {
          final value = HududChoice(r, d, m);
          if (value.countryCode != 'UZ' || hududKey(m.name).isEmpty)
            fail('Missing label at ${d.name} / ${m.name}');
        }
      }
    }
  });
  test('Search folds apostrophes, spaces and Uzbek Cyrillic', () {
    expect(hududKey('Ургут'), hududKey('Urgut'));
    expect(hududKey('ҒиштмачИТ'), hududKey('G‘ishtmachit'));
    expect(hududKey('Qoʻngʻirot'), hududKey("Qo'ng'irot"));
    expect(urgut.matchOrCreate(' Ипак йўли ').name, 'Ipak yo‘li');
    expect(urgut.matchOrCreate('  Ipak  yoli   ').isCustom, isFalse);
  });
  test('Custom entry has no official ID and rejects contact details', () {
    final m = urgut.matchOrCreate('Sinov  nomi');
    expect(m.isCustom, isTrue);
    expect(m.id, isNull);
    expect(m.name, 'Sinov nomi');
    for (final name in [
      '',
      '12',
      'A',
      'Test +998 990000000',
      'A ko‘chasi 12',
      'Gul 800000',
      'K@t'
    ]) {
      expect(() => urgut.matchOrCreate(name), throwsFormatException);
    }
  });
  test('Mixed paths and edits to the catalog are blocked', () {
    final other = catalog.regions.first;
    expect(() => HududChoice(other, urgut, urgut.mahallas.first),
        throwsArgumentError);
    expect(
        () =>
            HududChoice(samarqand, urgut, other.districts.first.mahallas.first),
        throwsArgumentError);
    expect(() => urgut.mahallas.clear(), throwsUnsupportedError);
  });
  test('Malformed snapshots cannot silently replace the catalog', () {
    final data = jsonDecode(raw);
    data['country'] = 'XX';
    expect(() => HududCatalog.parse(jsonEncode(data)), throwsFormatException);
    data['country'] = 'UZ';
    data['regions'][1]['id'] = data['regions'][0]['id'];
    expect(() => HududCatalog.parse(jsonEncode(data)), throwsFormatException);
  });
}
