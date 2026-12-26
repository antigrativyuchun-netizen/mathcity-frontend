import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/core/supabase/account_signals.dart';
import 'package:realtime_client/realtime_client.dart';

void main() {
  test('only current owner markers and shared catalog can refresh a student',
      () {
    for (final scope in ['profile', 'progress']) {
      AccountChange? parse(String? owner) => AccountSignals.classify(
            {'scope': scope, 'owner_id': owner},
            'student',
          );
      expect(parse('student')?.name, scope);
      expect(parse('other'), isNull);
      expect(parse(null), isNull);
    }
    expect(AccountSignals.classify({'scope': 'catalog'}, 'student'),
        AccountChange.catalog);
    for (final row in <Map<String, dynamic>>[
      {},
      {'scope': 'admin'},
      {'scope': 'catalog', 'owner_id': 'other'},
      {'scope': 'admin', 'owner_id': 'student'},
    ]) {
      expect(AccountSignals.classify(row, 'student'), isNull);
    }
  });

  test('no channel without an owner or a client', () {
    final client = RealtimeClient('wss://example.invalid/realtime/v1');
    final signals = AccountSignals((_) => fail('unexpected refresh'));
    signals.bind(client, null);
    signals.bind(client, '');
    signals.bind(null, 'former-student');
    signals.clear();
    expect(signals.connected, isFalse);
    expect(client.channels, isEmpty);
  });
}
