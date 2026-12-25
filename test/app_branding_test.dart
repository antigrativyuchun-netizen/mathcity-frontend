@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/branding/app_branding.dart';
import 'package:mathcity_ai/core/widgets/mathcity_logo.dart';

void main() {
  test('AppBranding maps seasonal and legacy logo assets centrally', () {
    expect(AppBranding.logoFor(isNewYear: true), AppBranding.newYearLogo);
    expect(AppBranding.logoFor(isNewYear: false), AppBranding.legacyLogo);
    expect(AppBranding.markFor(isNewYear: true), AppBranding.newYearMark);
    expect(AppBranding.markFor(isNewYear: false), AppBranding.legacyMark);
  });

  for (final isNewYear in [true, false]) {
    for (final showText in [true, false]) {
      testWidgets(
        'MathCityLogo loads the ${isNewYear ? 'seasonal' : 'legacy'} ${showText ? 'wordmark' : 'mark'}',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: RepaintBoundary(
                  key: const ValueKey('brand-logo'),
                  child: Center(
                    child: MathCityLogo(
                      size: 120,
                      showText: showText,
                      seasonalOverride: isNewYear,
                    ),
                  ),
                ),
              ),
            ),
          );
          final asset = showText
              ? AppBranding.logoFor(isNewYear: isNewYear)
              : AppBranding.markFor(isNewYear: isNewYear);
          await tester.runAsync(
            () => precacheImage(
              AssetImage(asset),
              tester.element(find.byType(MaterialApp)),
            ),
          );
          await tester.pump();

          final image = tester.widget<Image>(find.byType(Image).first);
          expect(image.image, isA<AssetImage>());
          expect(
            (image.image as AssetImage).assetName,
            asset,
          );
          await tester.pump(const Duration(milliseconds: 100));
          if (!showText) {
            await expectLater(
              find.byKey(const ValueKey('brand-logo')),
              matchesGoldenFile(
                'goldens/branding/mark_${isNewYear ? 'newyear' : 'legacy'}.png',
              ),
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  test('all brand image files are present in the Flutter asset bundle',
      () async {
    for (final asset in [
      AppBranding.newYearLogo,
      AppBranding.newYearMark,
      AppBranding.legacyLogo,
      AppBranding.legacyMark,
    ]) {
      expect((await rootBundle.load(asset)).lengthInBytes, greaterThan(0),
          reason: asset);
    }
  });
}
