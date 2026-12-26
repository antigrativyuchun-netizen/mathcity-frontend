import 'dart:io' show Platform;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';

enum UstozAiAccessReason {
  loading,
  allowed,
  comingSoon,
  requiresParentalConsent,
  guestBlocked,
  unavailable,
}

class UstozAiConversation {
  final String id;
  final String title;
  final String? topic;
  final DateTime updatedAt;

  const UstozAiConversation({
    required this.id,
    required this.title,
    this.topic,
    required this.updatedAt,
  });

  factory UstozAiConversation.fromJson(Map<String, dynamic> json) {
    return UstozAiConversation(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Yangi suhbat').toString(),
      topic: json['topic']?.toString(),
      updatedAt:
          DateTime.tryParse((json['updated_at'] ?? '').toString()) ??
              DateTime.now(),
    );
  }
}

class UstozAiMessage {
  final String id;
  final String role; // 'user' | 'assistant'
  final String content;
  final DateTime createdAt;
  final bool filtered;
  final bool reported;

  const UstozAiMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.filtered = false,
    this.reported = false,
  });

  bool get isUser => role == 'user';

  UstozAiMessage copyWith({bool? reported}) => UstozAiMessage(
        id: id,
        role: role,
        content: content,
        createdAt: createdAt,
        filtered: filtered,
        reported: reported ?? this.reported,
      );

  factory UstozAiMessage.fromJson(Map<String, dynamic> json) {
    return UstozAiMessage(
      id: (json['id'] ?? '').toString(),
      role: (json['role'] ?? 'assistant').toString(),
      content: (json['content'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '').toString()) ??
              DateTime.now(),
      filtered: json['filtered'] == true,
    );
  }
}

class UstozAiState {
  static const String defaultDisclosure =
      'Bu AI, inson emas — faqat matematika va o‘quv mavzularida yordam beradi.';

  final UstozAiAccessReason accessReason;
  final bool isLoadingAccess;
  final bool isSending;
  final bool keyConfigured;
  final int remainingToday;
  final int dailyLimit;
  final String aiDisclosure;
  final String? activeConversationId;
  final List<UstozAiConversation> conversations;
  final List<UstozAiMessage> messages;
  final String? errorMessage;

  const UstozAiState({
    this.accessReason = UstozAiAccessReason.loading,
    this.isLoadingAccess = false,
    this.isSending = false,
    this.keyConfigured = false,
    this.remainingToday = 20,
    this.dailyLimit = 20,
    this.aiDisclosure = defaultDisclosure,
    this.activeConversationId,
    this.conversations = const [],
    this.messages = const [],
    this.errorMessage,
  });

  bool get isAllowed => accessReason == UstozAiAccessReason.allowed;

  UstozAiState copyWith({
    UstozAiAccessReason? accessReason,
    bool? isLoadingAccess,
    bool? isSending,
    bool? keyConfigured,
    int? remainingToday,
    int? dailyLimit,
    String? aiDisclosure,
    String? activeConversationId,
    bool clearConversation = false,
    List<UstozAiConversation>? conversations,
    List<UstozAiMessage>? messages,
    String? errorMessage,
    bool clearError = false,
  }) {
    return UstozAiState(
      accessReason: accessReason ?? this.accessReason,
      isLoadingAccess: isLoadingAccess ?? this.isLoadingAccess,
      isSending: isSending ?? this.isSending,
      keyConfigured: keyConfigured ?? this.keyConfigured,
      remainingToday: remainingToday ?? this.remainingToday,
      dailyLimit: dailyLimit ?? this.dailyLimit,
      aiDisclosure: aiDisclosure ?? this.aiDisclosure,
      activeConversationId: clearConversation
          ? null
          : (activeConversationId ?? this.activeConversationId),
      conversations: conversations ?? this.conversations,
      messages: messages ?? this.messages,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class UstozAiNotifier extends StateNotifier<UstozAiState> {
  UstozAiNotifier({UstozAiState? initialState})
      : super(initialState ?? const UstozAiState());

  static bool get _isFlutterTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  static UstozAiAccessReason _parseReason(String? raw, bool allowed) {
    if (allowed) return UstozAiAccessReason.allowed;
    switch ((raw ?? '').toUpperCase()) {
      case 'REQUIRES_PARENTAL_CONSENT':
        return UstozAiAccessReason.requiresParentalConsent;
      case 'GUEST_BLOCKED':
        return UstozAiAccessReason.guestBlocked;
      case 'COMING_SOON':
        return UstozAiAccessReason.comingSoon;
      default:
        return UstozAiAccessReason.comingSoon;
    }
  }

  Future<void> checkAccessAndLoad() async {
    if (ApiClient.isGuestModeActive) {
      state = state.copyWith(
        accessReason: UstozAiAccessReason.guestBlocked,
        isLoadingAccess: false,
      );
      return;
    }
    if (_isFlutterTest && state.accessReason != UstozAiAccessReason.loading) {
      return;
    }
    state = state.copyWith(isLoadingAccess: true, clearError: true);
    try {
      final res = await ApiClient().dio.get(
            '/ustoz-ai/access',
            options: Options(
              validateStatus: (code) => code != null && code < 500,
              sendTimeout: const Duration(seconds: 8),
              receiveTimeout: const Duration(seconds: 8),
            ),
          );
      if (res.statusCode == 200 &&
          res.data is Map &&
          res.data['success'] == true &&
          res.data['data'] is Map) {
        final d = Map<String, dynamic>.from(res.data['data'] as Map);
        final allowed = d['allowed'] == true;
        final reason = _parseReason(d['reason']?.toString(), allowed);
        state = state.copyWith(
          accessReason: reason,
          isLoadingAccess: false,
          keyConfigured: d['keyConfigured'] == true,
          remainingToday: (d['remainingToday'] as num?)?.toInt() ?? 20,
          dailyLimit: (d['dailyLimit'] as num?)?.toInt() ?? 20,
          aiDisclosure: d['aiDisclosure']?.toString() ??
              UstozAiState.defaultDisclosure,
        );
        if (allowed) {
          await loadConversations();
        }
        return;
      }
      if (res.statusCode == 403 && res.data is Map) {
        final errCode = res.data['error']?['code']?.toString();
        state = state.copyWith(
          accessReason: _parseReason(errCode, false),
          isLoadingAccess: false,
        );
        return;
      }
    } catch (_) {}
    state = state.copyWith(
      accessReason: UstozAiAccessReason.comingSoon,
      isLoadingAccess: false,
    );
  }

  Future<void> loadConversations() async {
    try {
      final res = await ApiClient().dio.get(
            '/ustoz-ai/conversations',
            options: Options(validateStatus: (c) => c != null && c < 500),
          );
      if (res.statusCode == 200 &&
          res.data is Map &&
          res.data['data'] is List) {
        final list = (res.data['data'] as List)
            .whereType<Map>()
            .map((e) =>
                UstozAiConversation.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        state = state.copyWith(conversations: list);
      }
    } catch (_) {}
  }

  Future<void> openConversation(String convId) async {
    state = state.copyWith(
      activeConversationId: convId,
      messages: const [],
      clearError: true,
    );
    try {
      final res = await ApiClient().dio.get(
            '/ustoz-ai/conversations/$convId',
            options: Options(validateStatus: (c) => c != null && c < 500),
          );
      if (res.statusCode == 200 &&
          res.data is Map &&
          res.data['data'] is List) {
        final msgs = (res.data['data'] as List)
            .whereType<Map>()
            .map((e) => UstozAiMessage.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        state = state.copyWith(messages: msgs);
      }
    } catch (_) {}
  }

  Future<void> deleteConversation(String convId) async {
    try {
      await ApiClient().dio.delete(
            '/ustoz-ai/conversations/$convId',
            options: Options(validateStatus: (c) => c != null && c < 500),
          );
    } catch (_) {}
    final next = state.conversations.where((c) => c.id != convId).toList();
    state = state.copyWith(
      conversations: next,
      clearConversation: state.activeConversationId == convId,
      messages: state.activeConversationId == convId ? const [] : state.messages,
    );
  }

  void startNewChat() {
    state = state.copyWith(
      clearConversation: true,
      messages: const [],
      clearError: true,
    );
  }

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || state.isSending || !state.isAllowed) return;

    final optimistic = UstozAiMessage(
      id: 'local_u_${DateTime.now().microsecondsSinceEpoch}',
      role: 'user',
      content: text,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(
      isSending: true,
      clearError: true,
      messages: [...state.messages, optimistic],
    );

    try {
      final res = await ApiClient().dio.post(
            '/ustoz-ai/chat',
            data: {
              'message': text,
              if (state.activeConversationId != null)
                'conversationId': state.activeConversationId,
            },
            options: Options(
              validateStatus: (c) => c != null && c < 600,
              sendTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

      if (res.statusCode == 200 &&
          res.data is Map &&
          res.data['success'] == true &&
          res.data['data'] is Map) {
        final d = Map<String, dynamic>.from(res.data['data'] as Map);
        final reply = (d['reply'] ?? '').toString();
        final convId = d['conversationId']?.toString() ?? state.activeConversationId;
        final msgId = (d['messageId'] ??
                'local_a_${DateTime.now().microsecondsSinceEpoch}')
            .toString();
        final assistantMsg = UstozAiMessage(
          id: msgId,
          role: 'assistant',
          content: reply,
          createdAt: DateTime.now(),
          filtered: d['filtered'] == true,
        );
        state = state.copyWith(
          isSending: false,
          activeConversationId: convId,
          remainingToday:
              (d['remainingToday'] as num?)?.toInt() ?? state.remainingToday,
          dailyLimit: (d['dailyLimit'] as num?)?.toInt() ?? state.dailyLimit,
          messages: [...state.messages, assistantMsg],
        );
        if (d['filtered'] != true) {
          await loadConversations();
        }
        return;
      }

      final errMsg = res.data is Map
          ? (res.data['error']?['message']?.toString() ??
              'Ustoz AI hozir javob bera olmadi.')
          : 'Ustoz AI hozir javob bera olmadi.';
      state = state.copyWith(isSending: false, errorMessage: errMsg);
    } catch (_) {
      state = state.copyWith(
        isSending: false,
        errorMessage: 'Tarmoq xatosi. Internet aloqangizni tekshiring.',
      );
    }
  }

  Future<bool> reportMessage({
    required UstozAiMessage message,
    required String reason,
    String? details,
  }) async {
    try {
      final res = await ApiClient().dio.post(
            '/ustoz-ai/reports',
            data: {
              'conversationId': state.activeConversationId,
              'messageId': message.id.startsWith('local_') ? null : message.id,
              'reason': reason,
              'details': details,
              'messageExcerpt': message.content.length > 350
                  ? message.content.substring(0, 350)
                  : message.content,
            },
            options: Options(validateStatus: (c) => c != null && c < 500),
          );
      if (res.statusCode == 200 || res.statusCode == 201) {
        state = state.copyWith(
          messages: state.messages
              .map((m) => m.id == message.id ? m.copyWith(reported: true) : m)
              .toList(),
        );
        return true;
      }
    } catch (_) {}
    return false;
  }
}

final ustozAiProvider =
    StateNotifierProvider<UstozAiNotifier, UstozAiState>((ref) {
  return UstozAiNotifier();
});
