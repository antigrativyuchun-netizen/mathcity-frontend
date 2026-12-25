import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mathcity_ai/core/network/api_client.dart';
import 'package:mathcity_ai/core/session/guest_session_manager.dart';
import 'package:mathcity_ai/core/theme/app_theme.dart';
import 'package:mathcity_ai/features/auth/account_entry_screen.dart';
import 'package:mathcity_ai/features/home/kids_home_screen.dart';
import 'package:mathcity_ai/features/lessons/guest_local_lessons.dart';
import 'package:mathcity_ai/features/lessons/lessons_screen.dart';
import 'package:mathcity_ai/features/lessons/module_lessons_screen.dart';
import 'package:mathcity_ai/shared/providers/student_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(GuestLocalLessons.ensureLoaded);
  for (final size in const [
    Size(320, 568),
    Size(430, 932),
    Size(740, 360),
    Size(800, 1280),
    Size(1280, 800),
    Size(1440, 900)
  ]) {
    for (final entry in const <String, Widget>{
      'entry': AccountEntryScreen(),
      'home': KidsHomeScreen(),
      'catalog': LessonsScreen(),
      'module': ModuleLessonsScreen(moduleId: 'module-g1-p1'),
    }.entries) {
      testWidgets(
          'Families ${entry.key} ${size.width} x ${size.height} at 150%',
          (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        GoogleFonts.config.allowRuntimeFetching = false;
        SharedPreferences.setMockInitialValues({});
        final scope = ProviderContainer();
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          scope.dispose();
          GuestSessionManager.instance.endSession();
          ApiClient.setGuestMode(false);
        });
        if (entry.key != 'entry') {
          scope.read(studentProvider.notifier).enterGuestMode();
        }
        await tester.pumpWidget(UncontrolledProviderScope(
            container: scope,
            child: MaterialApp(
                theme: AppTheme.lightTheme,
                home: MediaQuery(
                    data: MediaQueryData(
                        size: size, textScaler: const TextScaler.linear(1.5)),
                    child: TickerMode(enabled: false, child: entry.value)))));
        await tester.pump(const Duration(milliseconds: 500));
      });
    }
  }
}
