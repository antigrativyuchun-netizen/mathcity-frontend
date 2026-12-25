import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// macOS hosted runners can rasterize curved edges and font coverage slightly
/// differently across OS and Skia/CoreText versions. Keep geometry, solid
/// fills and higher-contrast changes strict. Even at edges, cap both the
/// individual channel delta and the total error budget.
bool matchesRaster(
    Uint8List expected, Uint8List actual, int width, int height) {
  final pixels = width * height;
  if (width <= 0 ||
      height <= 0 ||
      expected.length != pixels * 4 ||
      actual.length != expected.length) {
    return false;
  }
  var changes = 0;
  var total = 0;
  final reference = Uint32List.sublistView(expected);
  final rendered = Uint32List.sublistView(actual);
  for (var i = 0; i < pixels; i++) {
    if (reference[i] == rendered[i]) continue;
    changes++;
    if (changes * 200 > pixels) return false;
    for (var c = 0; c < 4; c++) {
      final k = 4 * i + c;
      final delta = (expected[k] - actual[k]).abs();
      if (delta > 32) return false;
      total += delta;
    }
    // A mean absolute error above 0.01 of one 8-bit channel level fails.
    if (total * 100 > pixels * 4) return false;
    final x = i % width;
    final y = i ~/ width;
    var edge = false;
    for (var row = y - 2; row <= y + 2 && !edge; row++) {
      if (row < 0 || row >= height) continue;
      for (var col = x - 2; col <= x + 2; col++) {
        if (col >= 0 &&
            col < width &&
            reference[row * width + col] != reference[i]) {
          edge = true;
          break;
        }
      }
    }
    if (!edge) return false;
  }
  return true;
}

class MacRasterComparator extends LocalFileComparator {
  MacRasterComparator(super.testFile);

  static Future<({int width, int height, Uint8List bytes})> _decode(
      Uint8List png) async {
    final codec = await ui.instantiateImageCodec(png);
    try {
      final frame = await codec.getNextFrame();
      final image = frame.image;
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        return (
          width: image.width,
          height: image.height,
          bytes: Uint8List.sublistView(data!)
        );
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    if (RegExp(r'^goldens/(phone|wide|newyear)/').hasMatch(golden.path)) {
      final expected =
          await _decode(Uint8List.fromList(await getGoldenBytes(golden)));
      final actual = await _decode(imageBytes);
      if (expected.width == actual.width &&
          expected.height == actual.height &&
          matchesRaster(
              expected.bytes, actual.bytes, expected.width, expected.height)) {
        return true;
      }
    }
    // Retain the standard four failure artifacts and detailed diagnostics.
    return super.compare(imageBytes, golden);
  }
}
