import 'dart:async';

import 'package:realtime_client/realtime_client.dart';

enum AccountChange { profile, progress, catalog }

/// Realtime carries invalidations only. No row value becomes an award or plan.
class AccountSignals {
  final void Function(Set<AccountChange>) onRefresh;
  final _pending = <AccountChange>{};
  RealtimeClient? _client;
  RealtimeChannel? _channel;
  String? _owner;
  Timer? _batch;
  Timer? _retry;
  bool _ready = false;
  int _attempts = 0;

  AccountSignals(this.onRefresh);

  bool get connected => _ready && _client?.isConnected == true;

  void bind(RealtimeClient? client, String? owner) {
    if (client == _client && owner == _owner) return;
    clear();
    if (client == null || owner == null || owner.isEmpty) return;
    _owner = owner;
    _client = client;
    _join(client, owner);
  }

  void _join(RealtimeClient client, String owner) {
    final channel = client.channel('account-signals');
    _channel = channel;
    void ready() {
      if (_channel != channel || _ready) return;
      _ready = true;
      _retry?.cancel();
      _retry = null;
      _attempts = 0;
      // Reconcile writes committed while the WebSocket was disconnected.
      _queue(AccountChange.values);
    }

    for (final filter in [
      PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'owner_id',
        value: owner,
      ),
      const PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'scope',
        value: 'catalog',
      ),
    ]) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'realtime_signals',
        filter: filter,
        callback: (event) {
          if (_channel != channel) return;
          final change = classify(event.newRecord, owner);
          if (change != null) _queue([change]);
        },
      );
    }
    channel.onSystemEvents((payload) {
      if (payload is Map &&
          payload['extension'] == 'postgres_changes' &&
          payload['status'] == 'ok') {
        ready();
      }
    }).subscribe((status, error) {
      if (_channel != channel) return;
      if (status == RealtimeSubscribeStatus.subscribed) return;
      _ready = false;
      // The SDK normally rejoins automatically. Recreate a channel if the
      // server rejected replication after the initial successful join.
      _retry ??= Timer(Duration(seconds: 4 << _attempts), () {
        _retry = null;
        if (_channel != channel || _ready) return;
        if (_attempts < 3) _attempts++;
        _channel = null;
        unawaited(_remove(client, channel));
        _join(client, owner);
      });
    });
  }

  static AccountChange? classify(Map<String, dynamic> row, String owner) {
    if (row['scope'] == 'catalog' && row['owner_id'] == null) {
      return AccountChange.catalog;
    }
    if (row['owner_id'] != owner || owner.isEmpty) return null;
    return switch (row['scope']) {
      'progress' => AccountChange.progress,
      'profile' => AccountChange.profile,
      _ => null,
    };
  }

  void _queue(Iterable<AccountChange> changes) {
    _pending.addAll(changes);
    _batch ??= Timer(const Duration(milliseconds: 120), () {
      _batch = null;
      final batch = Set<AccountChange>.unmodifiable(_pending);
      _pending.clear();
      onRefresh(batch);
    });
  }

  Future<void> _remove(RealtimeClient client, RealtimeChannel channel) async {
    try {
      await client.removeChannel(channel);
    } catch (_) {
      // The session may already have disposed its socket.
    }
  }

  void clear() {
    _retry?.cancel();
    _retry = null;
    _attempts = 0;
    _batch?.cancel();
    _batch = null;
    _pending.clear();
    _ready = false;
    final old = _channel;
    _channel = null;
    if (old != null) unawaited(_remove(_client!, old));
    _client = null;
    _owner = null;
  }
}
