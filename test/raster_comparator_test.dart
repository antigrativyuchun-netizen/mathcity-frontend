import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'raster_comparator.dart';

void main() {
  const side = 100;
  final base = Uint8List(side * side * 4);
  for (var row = 0; row < side; row++) {
    base.fillRange(row * side * 4, (row * side + 50) * 4, 255);
  }
  bool matches(Uint8List data) => matchesRaster(base, data, side, side);

  test('Raster comparison accepts sparse coverage rounding at an edge', () {
    expect(matches(base), isTrue);
    final data = Uint8List.fromList(base);
    data[50 * 4] = 2;
    expect(matches(data), isTrue);
  });
  test(
      'Reject solid fill changes, missing bytes, large deltas and shifted boundaries',
      () {
    expect(matches(Uint8List(8)), isFalse);
    final data = Uint8List.fromList(base);
    data[0]--;
    expect(matches(data), isFalse);
    data[0]++;
    data[50 * 4] = 40;
    expect(matches(data), isFalse);
    for (var i = 0; i < side; i++) {
      data[(side * i + 50) * 4] = 255;
    }
    expect(matches(data), isFalse);
  });
  test('A repeated edge change fails either the area or total channel budget',
      () {
    final data = Uint8List.fromList(base);
    for (var i = 0; i < side; i++) {
      data[(side * i + 50) * 4] = 1;
    }
    expect(matches(data), isFalse);
    data.setAll(0, base);
    for (var i = 0; i < 25; i++) {
      data[(side * i + 50) * 4] = 25;
    }
    expect(matches(data), isFalse);
  });
}
