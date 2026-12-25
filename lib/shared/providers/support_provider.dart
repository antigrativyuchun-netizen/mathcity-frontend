import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../app/router.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/storage_service.dart';
import '../../core/supabase/supabase_client_service.dart';
import '../../core/widgets/popup_manager.dart';
import 'student_provider.dart';

/// Global scaffold messenger key used to surface real-time support reply
/// snackbars regardless of which route is currently active.
final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

class SupportUnreadState {
  final int unreadCount;
  final bool isScreenActive;
  final bool isConnected;
  final String? lastPreview;

  const SupportUnreadState({
    this.unreadCount = 0,
    this.isScreenActive = false,
    this.isConnected = false,
    this.lastPreview,
  });

  SupportUnreadState copyWith({
    int? unreadCount,
    bool? isScreenActive,
    bool? isConnected,
    String? lastPreview,
  }) {
    return SupportUnreadState(
      unreadCount: unreadCount ?? this.unreadCount,
      isScreenActive: isScreenActive ?? this.isScreenActive,
      isConnected: isConnected ?? this.isConnected,
      lastPreview: lastPreview ?? this.lastPreview,
    );
  }
}

class SupportUnreadNotifier extends StateNotifier<SupportUnreadState> {
  final Ref _ref;
  SupportUnreadNotifier(this._ref) : super(const SupportUnreadState());

  WebSocketChannel? _wsChannel;
  StreamSubscription? _wsSubscription;
  RealtimeChannel? _supabaseRealtimeChannel;
  Timer? _wsRetryTimer;
  Timer? _pollTimer;
  int _wsRetryDelaySec = 3;
  String? _activeUserId;
  final Set<String> _seenMessageIds = <String>{};

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// Synchronizes background WebSocket + polling lifecycle with the signed-in user.
  void syncUser(String? userId) {
    final normalized = (userId ?? '').trim();
    if (normalized.isEmpty || normalized == 'local_guest' || ApiClient.isGuestModeActive) {
      if (_activeUserId != null) {
        _activeUserId = null;
        _stopConnections();
        state = const SupportUnreadState();
      }
      return;
    }
    if (_activeUserId == normalized) return;
    _seenMessageIds.clear();
    state = const SupportUnreadState();
    _activeUserId = normalized;
    if (_isTestEnv) return;

    refreshUnreadCount();
    if (AppConfig.backend == BackendProvider.supabase) {
      _connectSupabaseRealtime();
    } else {
      _connectWebSocket();
    }
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (!state.isConnected && _activeUserId != null) {
        refreshUnreadCount();
      }
    });
  }

  void setScreenActive(bool active) {
    if (!mounted) return;
    if (active) {
      state = state.copyWith(isScreenActive: true, unreadCount: 0);
    } else {
      state = state.copyWith(isScreenActive: false);
    }
  }

  void clearUnread() {
    if (!mounted) return;
    if (state.unreadCount != 0) {
      state = state.copyWith(unreadCount: 0);
    }
  }

  Future<void> refreshUnreadCount() async {
    if (_isTestEnv || _activeUserId == null) return;
    final uid = _activeUserId;
    final revision = ApiClient().sessionRevision;
    try {
      final token = await StorageService.getAuthToken();
      if (token == null || token.isEmpty) return;

      final res = await ApiClient().dio.get(
            '/support/unread-count',
            options: Options(
              validateStatus: (_) => true,
              sendTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
            ),
          );
      if (res.statusCode == 200 &&
          res.data is Map &&
          res.data['success'] == true) {
        final rawCount = res.data['unreadCount'] ??
            res.data['unreadByUser'] ??
            (res.data['data'] is Map ? res.data['data']['unreadCount'] : null);
        final count = rawCount is int
            ? rawCount
            : int.tryParse(rawCount?.toString() ?? '') ?? 0;
        if (mounted && uid == _activeUserId && revision == ApiClient().sessionRevision) {
          state = state.copyWith(
            unreadCount: state.isScreenActive ? 0 : count,
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _connectSupabaseRealtime() async {
    if (_isTestEnv || _activeUserId == null) return;
    final client = SupabaseClientService.clientOrNull;
    if (client == null) {
      _scheduleReconnect();
      return;
    }
    final uid = _activeUserId;
    try {
      await _disconnectWebSocket();
      if (uid != _activeUserId) return;
      if (uid == null || !mounted || ApiClient.isGuestModeActive) return;
      final channel = client.channel('support:$uid');
      channel.onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'support_messages',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: uid,
        ),
        callback: (payload) {
          if (!mounted || uid != _activeUserId || !identical(channel, _supabaseRealtimeChannel)) {
            return;
          }
          _handleWsPayload(jsonEncode({
            'type': 'support_message',
            'message': payload.newRecord,
          }));
        },
      );
      _supabaseRealtimeChannel = channel;
      channel.subscribe((status, [error]) {
        if (!mounted || uid != _activeUserId ||
            !identical(channel, _supabaseRealtimeChannel)) {
            return;
          }
        final connected = status == RealtimeSubscribeStatus.subscribed;
        state = state.copyWith(isConnected: connected);
        if (connected) {
          _wsRetryTimer?.cancel();
          _wsRetryDelaySec = 3;
          unawaited(refreshUnreadCount());
        } else {
          _scheduleReconnect();
        }
      });
    } catch (_) {
      if (!mounted || uid != _activeUserId) return;
      state = state.copyWith(isConnected: false);
      _scheduleReconnect();
    }
  }

  Future<void> _connectWebSocket() async {
    if (_isTestEnv || _activeUserId == null) return;
    if (AppConfig.backend == BackendProvider.supabase) {
      await _connectSupabaseRealtime();
      return;
    }
    try {
      await _disconnectWebSocket();
      final token = await StorageService.getAuthToken();
      if (token == null || token.isEmpty || _activeUserId == null) return;

      final baseUri = Uri.parse(ApiClient().dio.options.baseUrl);
      final wsScheme = baseUri.scheme == 'https' ? 'wss' : 'ws';
      final portStr = baseUri.hasPort ? ':${baseUri.port}' : '';
      final wsUrl =
          '$wsScheme://${baseUri.host}$portStr/ws?token=${Uri.encodeComponent(token)}';

      final channel = WebSocketChannel.connect(Uri.parse(wsUrl));
      _wsChannel = channel;

      channel.ready.then((_) {
        if (mounted && _wsChannel == channel) {
          _wsRetryDelaySec = 3;
          state = state.copyWith(isConnected: true);
        }
      }).catchError((dynamic _) {
        if (mounted && _wsChannel == channel) {
          state = state.copyWith(isConnected: false);
        }
        _scheduleReconnect();
      });

      _wsSubscription = channel.stream.listen(
        _handleWsPayload,
        onError: (_) {
          if (mounted) state = state.copyWith(isConnected: false);
          _scheduleReconnect();
        },
        onDone: () {
          if (mounted) state = state.copyWith(isConnected: false);
          _scheduleReconnect();
        },
        cancelOnError: true,
      );
    } catch (_) {
      if (mounted) state = state.copyWith(isConnected: false);
      _scheduleReconnect();
    }
  }

  void _handleWsPayload(dynamic rawData) {
    try {
      final decoded = jsonDecode(rawData.toString());
      if (decoded is! Map<String, dynamic>) return;
      final type = decoded['type']?.toString() ?? '';

      if (type == 'auth_ok' || type == 'authenticated') {
        if (mounted) state = state.copyWith(isConnected: true);
        return;
      }

      if (type == 'ads:updated') {
        unawaited(PopupManager.forceRefreshAndEvaluate());
        return;
      }

      if (type == 'plan_updated' ||
          type == 'subscription_updated' ||
          type == 'plan_granted' ||
          type == 'user_updated' ||
          type == 'balance_updated' ||
          type == 'subscription_expired' ||
          type == 'subscription_revoked' ||
          type == 'plan_revoked') {
        unawaited(_ref.read(studentProvider.notifier).refreshProfile());
        if ((type == 'subscription_revoked' || type == 'plan_revoked') &&
            !state.isScreenActive) {
          final notice = decoded['message']?.toString() ??
              'Tarifingiz admin tomonidan bekor qilindi';
          rootScaffoldMessengerKey.currentState?.showSnackBar(
            SnackBar(
              content: Text(notice),
              backgroundColor: const Color(0xFFE11D48),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      if (type == 'support:new_message' ||
          type == 'support:reply' ||
          type == 'new_support_message' ||
          type == 'support_reply' ||
          type == 'support_message') {
        final rawMsg = decoded['message'] ?? decoded['data'];
        if (rawMsg is! Map<String, dynamic>) return;

        final sender = (rawMsg['senderType'] ??
                rawMsg['senderRole'] ??
                rawMsg['sender_type'] ??
                rawMsg['sender_role'] ??
                '')
            .toString()
            .toUpperCase();
        if (sender != 'ADMIN' && sender != 'SYSTEM') return;

        final msgId = rawMsg['id']?.toString() ?? '';
        if (msgId.isNotEmpty) {
          if (_seenMessageIds.contains(msgId)) return;
          _seenMessageIds.add(msgId);
          if (_seenMessageIds.length > 200) {
            _seenMessageIds.remove(_seenMessageIds.first);
          }
        }

        final preview = _decodeHtmlEntities(
          rawMsg['text']?.toString() ??
              rawMsg['message']?.toString() ??
              (rawMsg['type']?.toString() == 'voice'
                  ? '🎤 Ovozli xabar'
                  : ((rawMsg['imageUrl'] ?? rawMsg['image_url']) != null
                      ? '📷 Rasm yuborildi'
                      : 'Yangi xabar')),
        );

        if (!state.isScreenActive && mounted) {
          state = state.copyWith(
            unreadCount: state.unreadCount + 1,
            lastPreview: preview,
          );
          _showIncomingSnackbar(
            isSystem: sender == 'SYSTEM',
            preview: preview,
          );
        }
      }
    } catch (_) {}
  }

  void _showIncomingSnackbar({
    required bool isSystem,
    required String preview,
  }) {
    final messenger = rootScaffoldMessengerKey.currentState;
    if (messenger == null) return;
    final clean = preview.trim().isEmpty ? 'Yangi xabar keldi' : preview.trim();
    final clipped = clean.length > 90 ? '${clean.substring(0, 87)}...' : clean;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
        backgroundColor:
            isSystem ? const Color(0xFFD97706) : const Color(0xFF4F46E5),
        content: Text(
          isSystem ? clipped : 'Support javobi: $clipped',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        action: SnackBarAction(
          label: 'Ochish',
          textColor: const Color(0xFFFDE68A),
          onPressed: () {
            appRouter.push('/support');
          },
        ),
      ),
    );
  }

  String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&#x27;', "'");
  }

  void _scheduleReconnect() {
    _wsRetryTimer?.cancel();
    if (_isTestEnv || _activeUserId == null || !mounted || state.isConnected) {
      return;
    }
    final delay = Duration(seconds: _wsRetryDelaySec);
    _wsRetryDelaySec = (_wsRetryDelaySec * 2).clamp(3, 30);
    _wsRetryTimer = Timer(delay, () {
      if (mounted && _activeUserId != null && !state.isConnected) {
        if (AppConfig.backend == BackendProvider.supabase) {
          _connectSupabaseRealtime();
        } else {
          _connectWebSocket();
        }
      }
    });
  }

  Future<void> _disconnectWebSocket() async {
    _wsRetryTimer?.cancel();
    _wsRetryTimer = null;
    final previous = _supabaseRealtimeChannel;
    _supabaseRealtimeChannel = null;
    if (previous != null) {
      try {
        await SupabaseClientService.clientOrNull?.removeChannel(previous);
      } catch (_) {}
    }
    try {
      await _wsSubscription?.cancel();
    } catch (_) {}
    _wsSubscription = null;
    try {
      await _wsChannel?.sink.close();
    } catch (_) {}
    _wsChannel = null;
  }

  void _stopConnections() {
    _pollTimer?.cancel();
    _pollTimer = null;
    unawaited(_disconnectWebSocket());
  }

  @override
  void dispose() {
    _stopConnections();
    super.dispose();
  }
}

final supportUnreadProvider =
    StateNotifierProvider<SupportUnreadNotifier, SupportUnreadState>(
  (ref) => SupportUnreadNotifier(ref),
);
