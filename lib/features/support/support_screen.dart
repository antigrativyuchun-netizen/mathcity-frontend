import '../../core/widgets/media_disclosure.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide MultipartFile;
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../core/config/app_config.dart';
import '../../core/config/families_policy.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/storage_service.dart';
import '../../core/supabase/supabase_client_service.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/providers/student_provider.dart';
import '../../shared/providers/support_provider.dart';
import 'widgets/voice_file_helper.dart';

String _decodeHtmlEntities(String input) {
  return input
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&#x27;', "'");
}

class SupportMessageItem {
  final String id;
  final String senderType; // 'USER' or 'ADMIN' or 'SYSTEM'
  final String senderName;
  final String text;
  final String type; // 'text' | 'image' | 'voice' | 'system'
  final String? attachmentUrl;
  final int? attachmentWidth;
  final int? attachmentHeight;
  final double? durationSec;
  final List<double> waveform;
  final String? replyToId;
  final String? replyToText;
  final String? replyToSender;
  final String status; // 'SENT' | 'DELIVERED' | 'READ'
  final DateTime createdAt;

  SupportMessageItem({
    required this.id,
    required this.senderType,
    required this.senderName,
    required this.text,
    this.type = 'text',
    this.attachmentUrl,
    this.attachmentWidth,
    this.attachmentHeight,
    this.durationSec,
    this.waveform = const [],
    this.replyToId,
    this.replyToText,
    this.replyToSender,
    this.status = 'SENT',
    required this.createdAt,
  });

  bool get isAdmin => senderType == 'ADMIN';
  bool get isVoice => type == 'voice';
  bool get hasAttachment => attachmentUrl != null && attachmentUrl!.isNotEmpty;

  SupportMessageItem copyWith({String? status}) {
    return SupportMessageItem(
      id: id,
      senderType: senderType,
      senderName: senderName,
      text: text,
      type: type,
      attachmentUrl: attachmentUrl,
      attachmentWidth: attachmentWidth,
      attachmentHeight: attachmentHeight,
      durationSec: durationSec,
      waveform: waveform,
      replyToId: replyToId,
      replyToText: replyToText,
      replyToSender: replyToSender,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }

  String? get fullAttachmentUrl {
    if (attachmentUrl == null || attachmentUrl!.isEmpty) return null;
    final raw = attachmentUrl!;
    final uri = Uri.tryParse(raw);
    if (uri == null) return null;
    if (uri.hasScheme || uri.hasAuthority) {
      return MediaDisclosure.trustedRemote(raw) ? raw : null;
    }
    final base = ApiClient().dio.options.baseUrl.replaceAll(RegExp(r'/api/?$'), '');
    final url = '$base${raw.startsWith('/') ? raw : '/$raw'}';
    return MediaDisclosure.trustedRemote(url) ? url : null;
  }

  factory SupportMessageItem.fromJson(Map<String, dynamic> json) {
    final sender = (json['senderType'] ??
            json['senderRole'] ??
            json['sender_type'] ??
            json['sender_role'] ??
            'USER')
        .toString()
        .toUpperCase();
    final rawMedia = json['url']?.toString() ??
        json['attachmentUrl']?.toString() ??
        json['imageUrl']?.toString() ??
        json['image_url']?.toString();
    final rawText = json['text']?.toString() ??
        json['message']?.toString() ??
        json['body']?.toString() ??
        '';
    final rawDur = json['durationSec'] ?? json['duration_sec'] ?? json['duration'];
    final durVal = rawDur is num ? rawDur.toDouble() : double.tryParse(rawDur?.toString() ?? '');
    List<double> waveList = const [];
    dynamic rawWave = json['waveform'];
    if (rawWave == null && json['waveform_json'] is String) {
      try {
        rawWave = jsonDecode(json['waveform_json'] as String);
      } catch (_) {}
    }
    if (rawWave is List) {
      waveList = rawWave
          .map((v) => v is num ? v.toDouble() : (double.tryParse(v.toString()) ?? 0.25))
          .map((v) => v > 1.0 ? (v / 100.0).clamp(0.08, 1.0) : v.clamp(0.08, 1.0))
          .toList();
    }
    final readAtRaw = json['readAt'] ?? json['read_at'];
    final deliveredAtRaw = json['deliveredAt'] ?? json['delivered_at'];
    final createdAtRaw = json['createdAt'] ?? json['created_at'];
    final replyId = json['replyToId'] ?? json['reply_to_id'];
    final replyText = json['replyToText'] ?? json['reply_to_text'];
    final replySender = json['replyToSender'] ?? json['reply_to_sender'];
    return SupportMessageItem(
      id: json['id']?.toString() ?? '',
      senderType: sender,
      senderName: _decodeHtmlEntities(
        (json['senderName'] ?? json['sender_name'])?.toString() ??
            (sender == 'ADMIN' ? 'MathCity Support' : 'Foydalanuvchi'),
      ),
      text: _decodeHtmlEntities(rawText),
      type: json['type']?.toString().toLowerCase() ?? (rawMedia != null && rawMedia.isNotEmpty ? 'image' : 'text'),
      attachmentUrl: rawMedia,
      attachmentWidth: (json['attachmentWidth'] ?? json['attachment_width']) is int
          ? (json['attachmentWidth'] ?? json['attachment_width']) as int
          : null,
      attachmentHeight: (json['attachmentHeight'] ?? json['attachment_height']) is int
          ? (json['attachmentHeight'] ?? json['attachment_height']) as int
          : null,
      durationSec: durVal,
      waveform: waveList,
      replyToId: replyId?.toString(),
      replyToText: replyText != null ? _decodeHtmlEntities(replyText.toString()) : null,
      replyToSender: replySender != null ? _decodeHtmlEntities(replySender.toString()) : null,
      status: (json['status']?.toString().toUpperCase() == 'READ' ||
              (readAtRaw != null && readAtRaw.toString().isNotEmpty))
          ? 'READ'
          : (json['status']?.toString().toUpperCase() == 'DELIVERED' ||
                  (deliveredAtRaw != null && deliveredAtRaw.toString().isNotEmpty))
              ? 'DELIVERED'
              : (json['status']?.toString() ?? 'SENT').toUpperCase(),
      createdAt: createdAtRaw != null
          ? DateTime.tryParse(createdAtRaw.toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen>
    with TickerProviderStateMixin {
  static const Color _primaryColor = AtelierColors.teal;
  static const Color _gradEnd = AtelierColors.teal;
  static const Color _bgLight = AtelierColors.bgLight;
  static const Color _textDark = AtelierColors.inkLight;
  static const Color _onlineGreen = AtelierColors.tealLight;

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  final List<SupportMessageItem> _messages = [];
  final Set<String> _animatedMsgIds = <String>{};

  late final AnimationController _headerAnimController;
  late final AnimationController _ringsAnimController;
  late final AnimationController _pulseAnimController;
  late final AnimationController _typingAnimController;

  WebSocketChannel? _wsChannel;
  StreamSubscription? _wsSubscription;
  RealtimeChannel? _supabaseRealtimeChannel;
  Timer? _wsRetryTimer;
  Timer? _pollTimer;
  Timer? _typingHideTimer;
  int _wsRetryDelaySec = 2;
  bool _isLoading = true;
  bool _isSending = false;
  bool _isConnected = false;
  bool _isAdminTyping = false;
  bool _isInputFocused = false;
  bool _reduceMotion = false;
  String? _errorMessage;

  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;
  SupportUnreadNotifier? _unreadNotifier;

  // Telegram-style UX state (Reply, Emoji, Scroll-FAB, Pagination, Upload progress)
  SupportMessageItem? _replyingTo;
  bool _showEmojiPicker = false;
  bool _showScrollDownBtn = false;
  int _newBelowCount = 0;
  String? _nextCursor;
  bool _hasMoreOlder = false;
  bool _isLoadingOlder = false;
  double? _uploadProgress;
  bool _isAdminOnline = true;
  Timer? _userTypingTimer;
  DateTime _lastTypingSent = DateTime.fromMillisecondsSinceEpoch(0);
  bool _hasTextInInput = false;

  // Voice recording & single active audio player
  AudioRecorder? _voiceRecorder;
  String? _recordingPath;
  Timer? _recTimer;
  Timer? _recAmpTimer;
  int _recSeconds = 0;
  bool _isRecording = false;
  bool _recCancelled = false;
  final List<double> _recWaveSamples = <double>[];
  Uint8List? _voiceDraftBytes;
  double _voiceDraftDuration = 0;
  List<double> _voiceDraftWaveform = const [];
  String _voiceDraftMime = 'audio/m4a';
  double _holdStartGlobalX = 0;

  AudioPlayer? _voicePlayer;
  StreamSubscription<Duration>? _playerPosSub;
  StreamSubscription<Duration>? _playerDurSub;
  StreamSubscription<void>? _playerDoneSub;
  String? _activeVoiceMsgId;
  bool _isPlayingVoice = false;
  Duration _voicePos = Duration.zero;
  Duration _voiceTotalDur = Duration.zero;
  double _voiceSpeed = 1.0;
  final Set<String> _listenedVoiceIds = <String>{};
  final Map<String, GlobalKey> _messageKeys = <String, GlobalKey>{};
  String? _highlightedMsgId;

  final List<String> _quickPrompts = const [
    'Savolim bor',
    'Muammo yuz berdi',
    'Rahmat!',
  ];

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _unreadNotifier = ref.read(supportUnreadProvider.notifier);
    final nextReduce = MediaQuery.disableAnimationsOf(context);
    if (nextReduce != _reduceMotion) {
      _reduceMotion = nextReduce;
      _syncAnimationLoops();
    }
  }

  void _syncAnimationLoops() {
    if (_reduceMotion || _isTestEnv) {
      _headerAnimController.value = 1.0;
      _ringsAnimController.stop();
      _pulseAnimController.stop();
      _typingAnimController.stop();
      return;
    }
    if (!_headerAnimController.isCompleted) {
      _headerAnimController.forward();
    }
    if (!_ringsAnimController.isAnimating) {
      _ringsAnimController.repeat();
    }
    if (!_pulseAnimController.isAnimating) {
      _pulseAnimController.repeat();
    }
    if (_isAdminTyping && !_typingAnimController.isAnimating) {
      _typingAnimController.repeat();
    } else if (!_isAdminTyping && _typingAnimController.isAnimating) {
      _typingAnimController.stop();
    }
  }

  @override
  void initState() {
    super.initState();
    _headerAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _ringsAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 40),
    );
    _pulseAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _typingAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _inputFocusNode.addListener(_handleFocusChange);
    _textController.addListener(_handleInputTextChanged);
    _scrollController.addListener(_handleMessageScroll);
    if (!ref.read(studentProvider).isAuthenticated) return;
    _loadListenedVoices();

    if (!_isTestEnv) {
      _headerAnimController.forward();
      _ringsAnimController.repeat();
      _pulseAnimController.repeat();
    } else {
      _headerAnimController.value = 1.0;
    }

    Future.microtask(() {
      if (!mounted) return;
      _unreadNotifier?.setScreenActive(true);
    });
    _loadMessages();
    _connectWebSocket();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (!mounted) return;
      if (AppConfig.backend == BackendProvider.supabase &&
          _supabaseRealtimeChannel == null) {
        _connectSupabaseRealtime();
      }
      if (!_isConnected || timer.tick % 3 == 0) {
        _loadMessages(silent: true);
      }
    });
  }

  void _handleFocusChange() {
    if (!mounted) return;
    if (_isInputFocused != _inputFocusNode.hasFocus) {
      setState(() => _isInputFocused = _inputFocusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    Future.microtask(() => _unreadNotifier?.setScreenActive(false));
    _typingHideTimer?.cancel();
    _userTypingTimer?.cancel();
    _recTimer?.cancel();
    _recAmpTimer?.cancel();
    _pollTimer?.cancel();
    _pollTimer = null;
    _disconnectWebSocket();
    _disposeAudioResources();
    _inputFocusNode.removeListener(_handleFocusChange);
    _inputFocusNode.dispose();
    _headerAnimController.dispose();
    _ringsAnimController.dispose();
    _pulseAnimController.dispose();
    _typingAnimController.dispose();
    _textController.removeListener(_handleInputTextChanged);
    _textController.dispose();
    _scrollController.removeListener(_handleMessageScroll);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadListenedVoices() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList('mc_user_listened_voices') ?? [];
      if (mounted && saved.isNotEmpty) {
        setState(() => _listenedVoiceIds.addAll(saved));
      }
    } catch (_) {}
  }

  Future<void> _markVoiceListened(String msgId) async {
    if (_listenedVoiceIds.contains(msgId)) return;
    setState(() => _listenedVoiceIds.add(msgId));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
          'mc_user_listened_voices', _listenedVoiceIds.take(300).toList());
    } catch (_) {}
  }

  void _disposeAudioResources() {
    try {
      _playerPosSub?.cancel();
      _playerDurSub?.cancel();
      _playerDoneSub?.cancel();
      _voicePlayer?.dispose();
    } catch (_) {}
    unawaited(_discardRecording(dispose: true));
  }

  Future<void> _discardRecording({bool dispose = false}) async {
    final recorder = _voiceRecorder;
    final path = _recordingPath;
    _recordingPath = null;
    if (dispose) _voiceRecorder = null;
    if (path != null) {
      // Recorder disposal alone stops the capture but keeps the file.
      try {
        await recorder?.cancel();
      } catch (_) {}
    }
    if (dispose) {
      try {
        await recorder?.dispose();
      } catch (_) {}
    }
    if (path != null) await discardRecordedVoice(path);
  }

  void _handleInputTextChanged() {
    final hasText = _textController.text.trim().isNotEmpty;
    if (hasText != _hasTextInInput && mounted) {
      setState(() => _hasTextInInput = hasText);
    }
    if (hasText) {
      final now = DateTime.now();
      if (now.difference(_lastTypingSent).inMilliseconds > 1800) {
        _lastTypingSent = now;
        _sendTypingEvent(true);
      }
      _userTypingTimer?.cancel();
      _userTypingTimer = Timer(const Duration(milliseconds: 2500), () {
        _sendTypingEvent(false);
      });
    }
  }

  void _sendTypingEvent(bool isTyping) {
    try {
      if (_wsChannel != null && _isConnected) {
        _wsChannel!.sink.add(jsonEncode({
          'type': 'typing',
          'isTyping': isTyping,
        }));
      }
    } catch (_) {}
  }

  void _handleMessageScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final distFromBottom = pos.maxScrollExtent - pos.pixels;
    final shouldShow = distFromBottom > 140;
    if (shouldShow != _showScrollDownBtn && mounted) {
      setState(() {
        _showScrollDownBtn = shouldShow;
        if (!shouldShow) _newBelowCount = 0;
      });
    }
    if (pos.pixels < 60 && _hasMoreOlder && !_isLoadingOlder && _nextCursor != null) {
      _loadOlderMessages();
    }
  }

  Future<void> _loadOlderMessages() async {
    if (_isLoadingOlder || _nextCursor == null || _isTestEnv) return;
    setState(() => _isLoadingOlder = true);
    final prevMax = _scrollController.hasClients ? _scrollController.position.maxScrollExtent : 0.0;
    final prevOffset = _scrollController.hasClients ? _scrollController.position.pixels : 0.0;
    try {
      final res = await ApiClient().dio.get(
        '/support/messages',
        queryParameters: {'cursor': _nextCursor, 'limit': 40},
      );
      if (res.statusCode == 200 && res.data?['success'] == true) {
        final list = res.data['data'] as List<dynamic>? ?? [];
        final older = list
            .map((e) => SupportMessageItem.fromJson(e as Map<String, dynamic>))
            .toList();
        if (mounted && older.isNotEmpty) {
          final existingIds = _messages.map((m) => m.id).toSet();
          final fresh = older.where((m) => !existingIds.contains(m.id)).toList();
          setState(() {
            _messages.insertAll(0, fresh);
            _nextCursor = res.data['nextCursor']?.toString();
            _hasMoreOlder = res.data['hasMore'] == true;
            _isLoadingOlder = false;
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollController.hasClients) {
              final delta = _scrollController.position.maxScrollExtent - prevMax;
              _scrollController.jumpTo(prevOffset + delta);
            }
          });
          return;
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoadingOlder = false);
  }

  Future<void> _loadMessages({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final res = await ApiClient().dio.get(
        '/support/messages',
        queryParameters: silent ? null : {'limit': 60},
        options: Options(
          validateStatus: (status) => true,
          sendTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 20),
        ),
      );
      if (res.statusCode == 200 && res.data != null && res.data['success'] == true) {
        final list = res.data['data'] as List<dynamic>? ?? [];
        final parsed = list
            .map((item) =>
                SupportMessageItem.fromJson(item as Map<String, dynamic>))
            .toList();

        if (mounted) {
          final hadNew = parsed.length > _messages.length;
          final adminOnline = res.data['adminOnline'];
          setState(() {
            if (_messages.isEmpty) {
              _messages.addAll(parsed);
            } else {
              for (final m in parsed) {
                final idx = _messages.indexWhere((x) => x.id == m.id);
                if (idx >= 0) {
                  _messages[idx] = m;
                } else {
                  _messages.add(m);
                }
              }
              _messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
            }
            if (!silent) {
              _nextCursor = res.data['nextCursor']?.toString();
              _hasMoreOlder = res.data['hasMore'] == true;
            }
            if (adminOnline is bool) _isAdminOnline = adminOnline;
            if (AppConfig.backend == BackendProvider.supabase) {
              _isConnected = true;
            }
            _isLoading = false;
            _errorMessage = null;
          });
          _unreadNotifier?.clearUnread();
          if (!silent || (hadNew && !_showScrollDownBtn)) _scrollToBottom();
        }
        return;
      } else if (!silent && _messages.isEmpty) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = res.data is Map && res.data['error'] != null
                ? res.data['error'].toString()
                : 'Xabarlarni yuklashda xatolik yuz berdi (${res.statusCode ?? ""})';
          });
        }
      } else if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (!silent && _messages.isEmpty && mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Internetga ulanib bo‘lmadi. Qayta urinib ko‘ring.';
        });
      } else if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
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

  Future<void> _connectSupabaseRealtime() async {
    if (_isTestEnv || !mounted || !ref.read(studentProvider).isAuthenticated) return;
    final client = SupabaseClientService.clientOrNull;
    if (client == null) { _retryWebSocket(); return; }
    final studentId = ref.read(studentProvider).student?.id ??
        (await StorageService.getUserData())['id']?.toString() ??
        client.auth.currentUser?.id;
    if (studentId == null || studentId.isEmpty || !mounted) return;

    try {
      final channel = client.channel('support-screen:$studentId');
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'support_messages',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: studentId,
        ),
        callback: (payload) {
          if (!mounted || !identical(channel, _supabaseRealtimeChannel) ||
              ref.read(studentProvider).student?.id != studentId) {
            return;
          }
          if (payload.eventType == PostgresChangeEvent.delete) {
            final delId = payload.oldRecord['id']?.toString();
            if (delId != null) {
              setState(() => _messages.removeWhere((m) => m.id == delId));
            }
            return;
          }
          if (payload.newRecord['is_deleted'] == true) {
            final delId = payload.newRecord['id']?.toString();
            if (delId != null) {
              setState(() => _messages.removeWhere((m) => m.id == delId));
            }
            return;
          }
          final newMsg = SupportMessageItem.fromJson(payload.newRecord);
          final nearBottom = !_showScrollDownBtn;
          setState(() {
            if (newMsg.isAdmin) _isAdminTyping = false;
            final existingIdx = _messages.indexWhere((m) => m.id == newMsg.id);
            if (existingIdx >= 0) {
              _messages[existingIdx] = newMsg;
            } else {
              _messages.add(newMsg);
              if (!nearBottom) _newBelowCount++;
            }
          });
          _syncAnimationLoops();
          if (nearBottom || !newMsg.isAdmin) _scrollToBottom();
          if (newMsg.isAdmin || newMsg.senderType == 'SYSTEM') {
            _unreadNotifier?.clearUnread();
            unawaited(
              ApiClient()
                  .dio
                  .post('/support/read')
                  .then<void>((_) {}, onError: (_) {}),
            );
          }
          if (newMsg.hasAttachment &&
              (newMsg.attachmentUrl?.contains('/authenticated/') ?? false)) {
            unawaited(_loadMessages(silent: true));
          }
        },
      );
      _supabaseRealtimeChannel = channel;
      channel.subscribe((status, [error]) {
        if (!mounted || !identical(channel, _supabaseRealtimeChannel) ||
            ref.read(studentProvider).student?.id != studentId) {
            return;
          }
        final connected = status == RealtimeSubscribeStatus.subscribed;
        setState(() => _isConnected = connected);
        if (connected) {
          _wsRetryTimer?.cancel();
          _wsRetryDelaySec = 2;
          unawaited(_loadMessages(silent: true));
        } else {
          _retryWebSocket();
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isConnected = false);
        _retryWebSocket();
      }
    }
  }

  Future<void> _connectWebSocket() async {
    try {
      await _disconnectWebSocket();
      if (!mounted || !ref.read(studentProvider).isAuthenticated) return;

      if (AppConfig.backend == BackendProvider.supabase) {
        await _connectSupabaseRealtime();
        return;
      }

      final token = await StorageService.getAuthToken();
      if (token == null || token.isEmpty || !mounted) return;

      final baseUri = Uri.parse(ApiClient().dio.options.baseUrl);
      final wsScheme = baseUri.scheme == 'https' ? 'wss' : 'ws';
      final portStr = baseUri.hasPort ? ':${baseUri.port}' : '';
      final wsUrl =
          '$wsScheme://${baseUri.host}$portStr/ws?token=${Uri.encodeComponent(token)}';

      final channel = WebSocketChannel.connect(Uri.parse(wsUrl));
      _wsChannel = channel;

      // Handle handshake readiness or error gracefully without rethrowing
      channel.ready.then((_) {
        if (mounted && _wsChannel == channel) {
          _wsRetryDelaySec = 2; // Reset backoff on success
          setState(() => _isConnected = true);
        }
      }).catchError((dynamic _) {
        if (mounted && _wsChannel == channel) {
          setState(() => _isConnected = false);
        }
        _retryWebSocket();
      });

      _wsSubscription = channel.stream.listen(
        (data) {
          try {
            final json = jsonDecode(data.toString()) as Map<String, dynamic>;
            final type = json['type']?.toString();

            if (type == 'support:new_message' ||
                type == 'support:reply' ||
                type == 'new_support_message' ||
                type == 'support_reply' ||
                type == 'support_message') {
              final rawMsg = json['message'] ?? json['data'];
              if (rawMsg is Map<String, dynamic> && mounted) {
                final newMsg = SupportMessageItem.fromJson(rawMsg);
                final nearBottom = !_showScrollDownBtn;
                setState(() {
                  if (newMsg.isAdmin) _isAdminTyping = false;
                  final existingIdx = _messages.indexWhere((m) => m.id == newMsg.id);
                  if (existingIdx >= 0) {
                    _messages[existingIdx] = newMsg;
                  } else {
                    _messages.add(newMsg);
                    if (!nearBottom) _newBelowCount++;
                  }
                });
                _syncAnimationLoops();
                if (nearBottom || !newMsg.isAdmin) _scrollToBottom();
                if (newMsg.isAdmin || newMsg.senderType == 'SYSTEM') {
                  _unreadNotifier?.clearUnread();
                  unawaited(
                    ApiClient()
                        .dio
                        .post('/support/read')
                        .then<void>((_) {}, onError: (_) {}),
                  );
                }
              }
            } else if (type == 'support:message_deleted') {
              final deletedId = json['messageId']?.toString();
              if (deletedId != null && mounted) {
                setState(() {
                  _messages.removeWhere((m) => m.id == deletedId);
                });
              }
            } else if (type == 'support:admin_presence') {
              if (mounted) {
                setState(() => _isAdminOnline = json['isOnline'] == true);
              }
            } else if (type == 'support:messages_delivered') {
              if (mounted) {
                setState(() {
                  for (var i = 0; i < _messages.length; i++) {
                    if (!_messages[i].isAdmin && _messages[i].status == 'SENT') {
                      _messages[i] = _messages[i].copyWith(status: 'DELIVERED');
                    }
                  }
                });
              }
            } else if (type == 'support:typing' || type == 'typing') {
              final isTyping = json['isTyping'] == true || json['typing'] == true;
              final fromAdmin =
                  (json['senderRole'] ?? json['senderType'] ?? 'ADMIN')
                          .toString()
                          .toUpperCase() ==
                      'ADMIN';
              if (fromAdmin && mounted) {
                _typingHideTimer?.cancel();
                setState(() => _isAdminTyping = isTyping);
                _syncAnimationLoops();
                if (isTyping) {
                  if (!_showScrollDownBtn) _scrollToBottom();
                  _typingHideTimer = Timer(const Duration(seconds: 4), () {
                    if (!mounted) return;
                    setState(() => _isAdminTyping = false);
                    _syncAnimationLoops();
                  });
                }
              }
            } else if (type == 'messages_read' ||
                type == 'support:messages_read' ||
                type == 'read') {
              if (mounted) {
                setState(() {
                  for (var i = 0; i < _messages.length; i++) {
                    if (!_messages[i].isAdmin && _messages[i].status != 'READ') {
                      _messages[i] = _messages[i].copyWith(status: 'READ');
                    }
                  }
                });
              }
            } else if (type == 'auth_ok' || type == 'authenticated') {
              if (mounted) {
                setState(() {
                  _isConnected = true;
                  if (json['adminOnline'] is bool) {
                    _isAdminOnline = json['adminOnline'] == true;
                  }
                });
                _loadMessages(silent: true);
              }
            } else if (type == 'user_updated' ||
                type == 'plan_granted' ||
                type == 'plan_updated' ||
                type == 'subscription_revoked' ||
                type == 'plan_revoked' ||
                type == 'subscription_expired') {
              // Real-time plan grant, revoke, or coin update pushed by Admin!
              ref.read(studentProvider.notifier).refreshProfile();
              if (type == 'plan_granted' && mounted) {
                final notice = json['message']?.toString() ?? 'Tarifingiz yangilandi!';
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(notice),
                    backgroundColor: const Color(0xFF10B981),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              } else if ((type == 'subscription_revoked' ||
                      type == 'plan_revoked') &&
                  mounted) {
                final notice = json['message']?.toString() ??
                    'Tarifingiz admin tomonidan bekor qilindi';
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(notice),
                    backgroundColor: const Color(0xFFE11D48),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            }
          } catch (_) {}
        },
        onError: (_) {
          if (mounted) setState(() => _isConnected = false);
          _retryWebSocket();
        },
        onDone: () {
          if (mounted) setState(() => _isConnected = false);
          _retryWebSocket();
        },
        cancelOnError: true,
      );
    } catch (_) {
      if (mounted) setState(() => _isConnected = false);
      _retryWebSocket();
    }
  }

  void _retryWebSocket() {
    _wsRetryTimer?.cancel();
    if (!mounted || _isConnected) return;

    final delay = Duration(seconds: _wsRetryDelaySec);
    _wsRetryDelaySec = (_wsRetryDelaySec * 2).clamp(2, 30); // Exponential backoff

    _wsRetryTimer = Timer(delay, () {
      if (mounted && !_isConnected) {
        _connectWebSocket();
      }
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    final st = ref.read(studentProvider).student;
    if (st == null || st.isGuest || !MediaDisclosure.available) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Support chatida rasm yuborish uchun hisobingizga kiring.'),
          backgroundColor: Color(0xFF6A4CFF),
        ),
      );
      return;
    }
    if (!await MediaDisclosure.confirm(context, MediaUse.supportPhoto) || !mounted) return;
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (picked != null) {
        final bytes = await MediaDisclosure.imagePixels(await picked.readAsBytes());
        if (!mounted || !MediaDisclosure.available) return;
        setState(() {
          _selectedImage = picked;
          _selectedImageBytes = bytes;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Rasmni ochib bo‘lmadi. Boshqa rasmni tanlang.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showImagePickerSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E1F2B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Rasm biriktirish',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6C47FF).withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.photo_library_rounded,
                      color: Color(0xFF6C47FF), size: 22),
                ),
                title: const Text('Galereyadan tanlash',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.camera_alt_rounded,
                      color: Color(0xFF10B981), size: 22),
                ),
                title: const Text('Kamera orqali suratga olish',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImage(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _clearSelectedImage() {
    setState(() {
      _selectedImage = null;
      _selectedImageBytes = null;
    });
  }

  Future<void> _sendMessage({String? quickText}) async {
    final st = ref.read(studentProvider).student;
    if (st == null || st.isGuest || !MediaDisclosure.available) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Qo‘llab-quvvatlash xizmatiga yozish uchun avval hisobingizga kiring.'),
          backgroundColor: Color(0xFF6A4CFF),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final text = (quickText ?? _textController.text).trim();
    final hasImage = _selectedImage != null && _selectedImageBytes != null;

    if (text.isEmpty && !hasImage) return;
    if (_isSending) return;

    HapticFeedback.lightImpact();
    _sendTypingEvent(false);
    setState(() {
      _isSending = true;
      _uploadProgress = hasImage ? 0.05 : null;
      _showEmojiPicker = false;
    });
    if (quickText == null) _textController.clear();

    final replyTarget = _replyingTo;
    final imageToSend = _selectedImage;
    final imageBytesToSend = _selectedImageBytes;
    _clearSelectedImage();
    if (mounted) setState(() => _replyingTo = null);

    try {
      Response res;
      if (hasImage && imageToSend != null && imageBytesToSend != null) {
        final formData = FormData.fromMap({
          'mediaConsent': 'support-media-v1',
          'image': MultipartFile.fromBytes(
            imageBytesToSend,
            filename: 'attachment.png',
            contentType: DioMediaType.parse('image/png'),
          ),
          if (text.isNotEmpty) 'body': text,
          if (text.isNotEmpty) 'message': text,
          if (replyTarget != null) 'replyToId': replyTarget.id,
        });
        res = await ApiClient().dio.post(
          '/support/messages',
          data: formData,
          options: Options(contentType: 'multipart/form-data'),
          onSendProgress: (sent, total) {
            if (total > 0 && mounted) {
              setState(() => _uploadProgress = (sent / total).clamp(0.05, 1.0));
            }
          },
        );
      } else {
        res = await ApiClient().dio.post(
          '/support/messages',
          data: {
            'message': text,
            'body': text,
            if (replyTarget != null) 'replyToId': replyTarget.id,
          },
        );
      }

      if (res.data != null && res.data['success'] == true) {
        final newMsg = SupportMessageItem.fromJson(
            res.data['data'] as Map<String, dynamic>);
        if (mounted) {
          setState(() {
            if (!_messages.any((m) => m.id == newMsg.id)) {
              _messages.add(newMsg);
            }
          });
          _scrollToBottom();
        }
      } else {
        final err = res.data?['error']?.toString() ?? 'Xabar yuborilmadi';
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(err),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } on DioException catch (e) {
      debugPrint(
          '❌ [Support] HTTP ${e.response?.statusCode} | body: ${e.response?.data}');
      final serverMsg = e.response?.data is Map
          ? (e.response!.data as Map)['error']?.toString()
          : null;
      final displayMsg =
          serverMsg ?? ApiClient.getErrorMessage(e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(displayMsg),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ [Support] Kutilmagan xato: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Xabar yuborishda xatolik yuz berdi.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
          _uploadProgress = null;
        });
      }
    }
  }

  // ---- Voice Recording (Web Opus & Mobile AAC, tap or hold-to-record, max 2 min) ----
  Future<void> _startVoiceRecording() async {
    if (_isRecording || _isSending || _isTestEnv) return;
    final st = ref.read(studentProvider).student;
    if (st == null || st.isGuest || !MediaDisclosure.available) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Ovozli xabar yuborish uchun avval hisobingizga kiring.'),
          backgroundColor: Color(0xFF6A4CFF),
        ),
      );
      return;
    }
    if (!await MediaDisclosure.confirm(context, MediaUse.supportVoice) || !mounted) return;
    try {
      _voiceRecorder ??= AudioRecorder();
      final allowed = await _voiceRecorder!.hasPermission();
      if (!mounted || !MediaDisclosure.available) return;
      if (!allowed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Mikrofon ruxsati berilmadi. Sozlamalardan mikrofonga ruxsat bering.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      final path = await createTempVoicePath();
      if (!mounted || !MediaDisclosure.available || _recordingPath != null) return;
      final cfg = kIsWeb
          ? const RecordConfig(encoder: AudioEncoder.opus)
          : const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100);
      _recordingPath = path;
      await _voiceRecorder!.start(cfg, path: path);
      if (!mounted) return;
      if (!MediaDisclosure.available) {
        await _discardRecording();
        return;
      }

      _recWaveSamples.clear();
      _recCancelled = false;
      setState(() {
        _isRecording = true;
        _recSeconds = 0;
        _voiceDraftBytes = null;
        _showEmojiPicker = false;
      });

      _recTimer?.cancel();
      _recTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted || !_isRecording) {
          t.cancel();
          return;
        }
        setState(() => _recSeconds++);
        if (_recSeconds >= 120) {
          _stopVoiceRecording();
        }
      });

      _recAmpTimer?.cancel();
      _recAmpTimer = Timer.periodic(const Duration(milliseconds: 120), (t) async {
        if (!mounted || !_isRecording || _voiceRecorder == null) {
          t.cancel();
          return;
        }
        try {
          final amp = await _voiceRecorder!.getAmplitude();
          final norm = ((amp.current + 55.0) / 55.0).clamp(0.1, 1.0);
          if (mounted && _isRecording) {
            setState(() {
              _recWaveSamples.add(norm);
            });
          }
        } catch (_) {}
      });
    } catch (e) {
      await _discardRecording();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Mikrofonni ishga tushirib bo‘lmadi.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  List<double> _normalizeWaveform(List<double> raw, {int target = 28}) {
    if (raw.isEmpty) return List<double>.filled(target, 0.35);
    return List<double>.generate(target, (i) {
      final idx = ((i / target) * raw.length).floor().clamp(0, raw.length - 1);
      return raw[idx].clamp(0.12, 1.0);
    });
  }

  Future<void> _stopVoiceRecording() async {
    _recTimer?.cancel();
    _recAmpTimer?.cancel();
    final path = _recordingPath;
    if (!_isRecording || _voiceRecorder == null || path == null) return;
    _recordingPath = null;
    final dur = math.max(1, _recSeconds).toDouble();
    final wave = _normalizeWaveform(_recWaveSamples);

    String? recordedPath;
    try {
      recordedPath = await _voiceRecorder!.stop();
    } catch (_) {
      try {
        await _voiceRecorder?.cancel();
      } catch (_) {}
    }

    if (path != recordedPath) await discardRecordedVoice(path);
    if (mounted) setState(() => _isRecording = false);
    if (recordedPath == null || recordedPath.isEmpty) return;
    if (!mounted || _recCancelled || !MediaDisclosure.available) {
      await discardRecordedVoice(recordedPath);
      return;
    }
    final bytes = await readRecordedVoiceBytes(recordedPath);
    if (bytes == null || bytes.isEmpty || !mounted || _recCancelled ||
        !MediaDisclosure.available) {
      return;
    }
    if (bytes.length > 5 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ovozli xabar hajmi 5 MB dan oshmasligi kerak.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _voiceDraftBytes = bytes;
      _voiceDraftDuration = dur;
      _voiceDraftWaveform = wave;
      _voiceDraftMime = kIsWeb ? 'audio/webm' : 'audio/m4a';
    });

    // The draft is sent only by a separate tap after recording has stopped.
  }

  Future<void> _cancelVoiceRecording() async {
    _recCancelled = true;
    _recTimer?.cancel();
    _recAmpTimer?.cancel();
    await _discardRecording();
    if (mounted) {
      setState(() {
        _isRecording = false;
        _recSeconds = 0;
        _recWaveSamples.clear();
      });
    }
  }

  void _discardVoiceDraft() {
    _stopActiveAudio();
    setState(() {
      _voiceDraftBytes = null;
      _voiceDraftDuration = 0;
      _voiceDraftWaveform = const [];
    });
  }

  Future<void> _sendVoiceDraft() async {
    if (!MediaDisclosure.available || !ref.read(studentProvider).isAuthenticated) return;
    final bytes = _voiceDraftBytes;
    if (bytes == null || bytes.isEmpty || _isSending) return;
    final dur = _voiceDraftDuration;
    final wave = _voiceDraftWaveform;
    final mimeType = _voiceDraftMime;
    final ext = mimeType.contains('webm')
        ? 'webm'
        : mimeType.contains('ogg')
            ? 'ogg'
            : mimeType.contains('mpeg') || mimeType.contains('mp3')
                ? 'mp3'
                : mimeType.contains('mp4')
                    ? 'mp4'
                    : 'm4a';
    final replyTarget = _replyingTo;

    setState(() {
      _isSending = true;
      _uploadProgress = 0.05;
    });

    try {
      final fd = FormData.fromMap({
        'message': '',
        'mediaConsent': 'support-media-v1',
        'audio': MultipartFile.fromBytes(
          bytes,
          filename: 'voice.$ext',
          contentType: DioMediaType.parse(mimeType),
        ),
        'duration': dur.toString(),
        'waveform': jsonEncode(wave),
        if (replyTarget != null) 'replyToId': replyTarget.id,
      });
      final res = await ApiClient().dio.post(
        '/support/messages',
        data: fd,
        onSendProgress: (sent, total) {
          if (total > 0 && mounted) {
            setState(() => _uploadProgress = (sent / total).clamp(0.05, 1.0));
          }
        },
      );
      final responseData = res.data;
      if (responseData is Map && responseData['success'] == true && mounted) {
        final newMsg = SupportMessageItem.fromJson(
          responseData['data'] as Map<String, dynamic>,
        );
        _discardVoiceDraft();
        setState(() {
          _replyingTo = null;
          if (!_messages.any((m) => m.id == newMsg.id)) {
            _messages.add(newMsg);
          }
        });
        _scrollToBottom();
      } else if (mounted) {
        final error = responseData is Map
            ? responseData['error']?.toString()
            : null;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error?.isNotEmpty == true ? error! : 'Ovoz yuborilmadi',
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        String errText = 'Ovozli xabar yuborishda xatolik yuz berdi.';
        if (e is DioException) {
          final responseData = e.response?.data;
          if (responseData is Map) {
            final srv = (responseData['error'] ?? responseData['message'])
                ?.toString();
            if (srv != null && srv.isNotEmpty) errText = srv;
          } else if (responseData is String && responseData.trim().isNotEmpty) {
            errText = responseData.trim();
          }
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errText),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
          _uploadProgress = null;
        });
      }
    }
  }

  AudioPlayer _ensureVoicePlayer() {
    if (_voicePlayer == null) {
      final p = AudioPlayer();
      _voicePlayer = p;
      _playerPosSub = p.onPositionChanged.listen((pos) {
        if (mounted) setState(() => _voicePos = pos);
      });
      _playerDurSub = p.onDurationChanged.listen((dur) {
        if (mounted) setState(() => _voiceTotalDur = dur);
      });
      _playerDoneSub = p.onPlayerComplete.listen((_) {
        if (mounted) {
          setState(() {
            _isPlayingVoice = false;
            _voicePos = Duration.zero;
          });
        }
      });
    }
    return _voicePlayer!;
  }

  Future<void> _stopActiveAudio() async {
    try {
      await _voicePlayer?.stop();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isPlayingVoice = false;
        _voicePos = Duration.zero;
      });
    }
  }

  Future<void> _togglePlayVoice(String id, {String? url, Uint8List? bytes, double? knownDuration}) async {
    if (_isTestEnv) return;
    final player = _ensureVoicePlayer();
    if (_activeVoiceMsgId == id) {
      if (_isPlayingVoice) {
        await player.pause();
        if (mounted) setState(() => _isPlayingVoice = false);
      } else {
        await player.setPlaybackRate(_voiceSpeed);
        await player.resume();
        if (mounted) setState(() => _isPlayingVoice = true);
      }
      return;
    }

    await _markVoiceListened(id);
    await player.stop();
    setState(() {
      _activeVoiceMsgId = id;
      _isPlayingVoice = true;
      _voicePos = Duration.zero;
      _voiceTotalDur = knownDuration != null
          ? Duration(milliseconds: (knownDuration * 1000).round())
          : Duration.zero;
    });
    try {
      await player.setPlaybackRate(_voiceSpeed);
      if (bytes != null) {
        await player.play(BytesSource(bytes));
      } else if (url != null && url.isNotEmpty) {
        await player.play(UrlSource(url));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isPlayingVoice = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ovozli faylni ijro etib bo‘lmadi.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _cycleVoiceSpeed() async {
    final next = _voiceSpeed == 1.0 ? 1.5 : (_voiceSpeed == 1.5 ? 2.0 : 1.0);
    setState(() => _voiceSpeed = next);
    try {
      await _voicePlayer?.setPlaybackRate(next);
    } catch (_) {}
  }

  String _formatClock(num seconds) {
    final s = math.max(0, seconds.floor());
    final m = s ~/ 60;
    final rem = (s % 60).toString().padLeft(2, '0');
    return '$m:$rem';
  }

  void _setReplyTarget(SupportMessageItem msg) {
    HapticFeedback.selectionClick();
    setState(() => _replyingTo = msg);
    _inputFocusNode.requestFocus();
  }

  void _jumpToMessage(String msgId) {
    final key = _messageKeys[msgId];
    if (key?.currentContext != null) {
      Scrollable.ensureVisible(
        key!.currentContext!,
        duration: const Duration(milliseconds: 300),
        alignment: 0.4,
      );
      setState(() => _highlightedMsgId = msgId);
      Timer(const Duration(milliseconds: 1200), () {
        if (mounted && _highlightedMsgId == msgId) {
          setState(() => _highlightedMsgId = null);
        }
      });
    }
  }

  Future<void> _deleteOwnMessage(SupportMessageItem msg) async {
    try {
      final res = await ApiClient().dio.delete('/support/messages/${msg.id}');
      if (res.data?['success'] == true && mounted) {
        setState(() => _messages.removeWhere((m) => m.id == msg.id));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Xabarni o‘chirishda xatolik yuz berdi.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showMessageActions(SupportMessageItem msg) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E1F2B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply_rounded, color: _primaryColor),
              title: const Text('Javob berish', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () {
                Navigator.of(ctx).pop();
                _setReplyTarget(msg);
              },
            ),
            if (msg.text.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.copy_rounded, color: _primaryColor),
                title: const Text('Nusxa olish', style: TextStyle(fontWeight: FontWeight.w700)),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await Clipboard.setData(ClipboardData(text: msg.text));
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Matn nusxalandi'),
                        duration: Duration(seconds: 2),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
              ),
            if (msg.senderType == 'USER')
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                title: const Text('O‘chirish',
                    style: TextStyle(fontWeight: FontWeight.w700, color: Colors.redAccent)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _deleteOwnMessage(msg);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _openImageFullScreen(BuildContext context, String imageUrl) {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.white, size: 24),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ),
          body: Center(
            child: InteractiveViewer(
              panEnabled: true,
              minScale: 0.5,
              maxScale: 4.0,
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.broken_image_rounded,
                  color: Colors.white54,
                  size: 48,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  TextStyle _nunito(
    double size, {
    FontWeight weight = FontWeight.w600,
    Color? color,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: 'Nunito',
      fontFamilyFallback: const ['Noto Sans', 'Noto Color Emoji', 'sans-serif'],
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  String _datePillLabel(DateTime dt) {
    final now = DateTime.now();
    final dOnly = DateTime(dt.year, dt.month, dt.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(dOnly).inDays;
    if (diff == 0) return 'Bugun';
    if (diff == 1) return 'Kecha';
    return '${dt.day.toString().padLeft(2, '0')}.${dt.month.toString().padLeft(2, '0')}.${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(studentProvider).isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Yordam')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: SelectableText(
              'Yordam uchun antigrativyuchun@gmail.com manziliga murojaat qiling. '
              'Bolalar ota-onasi yoki vasiysi orqali murojaat qilishi mumkin.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final student = ref.watch(studentProvider).student;
    final bgColor = isDark ? AtelierColors.bgDark : _bgLight;
    final cardBg = isDark ? AtelierColors.cardDark : AtelierColors.cardLight;
    final textPrimary = isDark ? AtelierColors.inkDark : _textDark;
    final textSecondary =
        isDark ? AtelierColors.mutedDark : AtelierColors.mutedLight;

    final chatContent = Column(
      children: [
        // Animated Gradient Header (drops from top, 500ms easeOutCubic)
        SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, -0.35),
            end: Offset.zero,
          ).animate(
            CurvedAnimation(
              parent: _headerAnimController,
              curve: Curves.easeOutCubic,
            ),
          ),
          child: FadeTransition(
            opacity: CurvedAnimation(
              parent: _headerAnimController,
              curve: Curves.easeOut,
            ),
            child: _buildSupportHeader(student),
          ),
        ),

        // Message Stream with floating scroll-down button
        Expanded(
          child: Stack(
            children: [
              _buildBodyStream(isDark, textPrimary, textSecondary),
              if (_showScrollDownBtn)
                Positioned(
                  right: 14,
                  bottom: 12,
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _newBelowCount = 0);
                      _scrollToBottom();
                    },
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: cardBg,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.16),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                            border: Border.all(
                                color: _primaryColor.withOpacity(0.18)),
                          ),
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: _primaryColor,
                            size: 26,
                          ),
                        ),
                        if (_newBelowCount > 0)
                          Positioned(
                            top: -5,
                            right: -3,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: _primaryColor,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '$_newBelowCount',
                                style: _nunito(10,
                                    weight: FontWeight.w800,
                                    color: Colors.white),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),

        if (_uploadProgress != null)
          LinearProgressIndicator(
            value: _uploadProgress,
            minHeight: 3,
            backgroundColor: _primaryColor.withOpacity(0.12),
            valueColor: const AlwaysStoppedAnimation<Color>(_primaryColor),
          ),

        // Reply quote preview bar
        if (_replyingTo != null)
          _buildReplyPreviewBar(isDark, textPrimary, textSecondary),

        // Selected image banner
        if (_selectedImageBytes != null)
          _buildAttachmentPreview(isDark, textPrimary, textSecondary),

        // Voice recorded draft preview (before sending)
        if (_voiceDraftBytes != null)
          _buildVoiceDraftPreviewBar(isDark, textPrimary),

        // Emoji picker
        if (_showEmojiPicker) _buildEmojiPickerPanel(isDark, cardBg),

        // Quick Reply Chips + Bottom Composer
        _buildQuickRepliesRow(isDark, textPrimary),
        _buildBottomComposer(isDark, cardBg, textPrimary, textSecondary),
      ],
    );

    final screenW = MediaQuery.of(context).size.width;
    final bodyChild = screenW < 600
        ? chatContent
        : Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: screenW >= 1024 ? 760 : 680,
              ),
              child: Container(
                margin:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: _primaryColor.withValues(alpha: isDark ? 0.30 : 0.16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.14),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: chatContent,
                ),
              ),
            ),
          );

    return Scaffold(
      backgroundColor: bgColor,
      resizeToAvoidBottomInset: true,
      body: bodyChild,
    );
  }

  Widget _buildSupportHeader(dynamic student) {
    final topPad = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AtelierColors.tealDeep, AtelierColors.teal],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: AtelierColors.tealDeep.withValues(alpha: 0.24),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -36,
            top: -22,
            child: IgnorePointer(
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.05),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(14, topPad + 12, 16, 18),
            child: Row(
              children: [
                _TapScaleButton(
                  onTap: () => context.pop(),
                  reduceMotion: _reduceMotion,
                  minSize: 40,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.20),
                      ),
                    ),
                    child: const Icon(
                      Icons.chevron_left_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.headset_mic_outlined,
                        color: AtelierColors.teal,
                        size: 22,
                      ),
                    ),
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: _buildPulsingOnlineDot(size: 13),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'MathCity Support',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _nunito(
                                16.5,
                                weight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          if (student?.isMax == true) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AtelierColors.copperSoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'MAX',
                                style: _nunito(
                                  9.5,
                                  weight: FontWeight.w900,
                                  color: AtelierColors.copper,
                                ),
                              ),
                            ),
                          ] else if (student?.isPro == true) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'PRO',
                                style: _nunito(
                                  9.5,
                                  weight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          _buildPulsingOnlineDot(size: 8),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _isAdminTyping
                                  ? 'yozmoqda...'
                                  : (_isConnected
                                      ? (_isAdminOnline
                                          ? 'Admin onlayn • ~2 daq'
                                          : 'Admin oflayn • xabar qoldiring')
                                      : (_isLoading
                                          ? 'Ulanmoqda...'
                                          : 'Qayta ulanmoqda...')),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _nunito(
                                12,
                                weight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.86),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Text(
                    '24/7',
                    style: _nunito(
                      11,
                      weight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPulsingOnlineDot({required double size}) {
    final dotColor = _isConnected ? _onlineGreen : const Color(0xFFFFC01F);
    if (_reduceMotion || _isTestEnv || !_isConnected) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: dotColor,
          shape: BoxShape.circle,
          border: size > 10 ? Border.all(color: _primaryColor, width: 2) : null,
        ),
      );
    }
    return AnimatedBuilder(
      animation: _pulseAnimController,
      builder: (_, __) {
        final t = _pulseAnimController.value;
        final halo = 1.0 + math.sin(t * math.pi) * 0.45;
        return Stack(
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: halo,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: dotColor.withOpacity(0.35 * (1.0 - t * 0.7)),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
                border:
                    size > 10 ? Border.all(color: _primaryColor, width: 2) : null,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBodyStream(
      bool isDark, Color textPrimary, Color textSecondary) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: _primaryColor,
          strokeWidth: 2.5,
        ),
      );
    }
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_off_rounded, size: 48, color: textSecondary),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: _nunito(13.5, weight: FontWeight.w600, color: textSecondary),
              ),
              const SizedBox(height: 16),
              _TapScaleButton(
                onTap: _loadMessages,
                reduceMotion: _reduceMotion,
                minSize: 44,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_primaryColor, _gradEnd],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'Qayta urinish',
                    style: _nunito(13.5,
                        weight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_messages.isEmpty && !_isAdminTyping) {
      final border = AtelierColors.border(isDark);
      final surface = AtelierColors.card(isDark);
      final mintBg = AtelierColors.tealSoftFor(isDark);
      final accent = AtelierColors.tealAccent(isDark);
      final now = DateTime.now();
      final clock =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

      final topics = <(String, IconData, Color, Color)>[
        (
          'Darslar va misollar',
          Icons.menu_book_outlined,
          accent,
          mintBg,
        ),
        (
          FamiliesPolicy.hidePurchases ? 'Profil va hisob' : 'Pro va Max obuna',
          Icons.workspace_premium_outlined,
          AtelierColors.copperFor(isDark),
          AtelierColors.copperSoftFor(isDark),
        ),
        (
          'Texnik yordam',
          Icons.build_outlined,
          accent,
          mintBg,
        ),
      ];

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: mintBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Bugun',
                  style: _nunito(
                    11.5,
                    weight: FontWeight.w700,
                    color: isDark ? AtelierColors.mutedDark : AtelierColors.tealDeep,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: mintBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.headset_mic_outlined,
                    size: 16,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(18),
                        topRight: Radius.circular(18),
                        bottomLeft: Radius.circular(6),
                        bottomRight: Radius.circular(18),
                      ),
                      border: Border.all(color: border),
                      boxShadow: AtelierColors.cardShadow(isDark),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Assalomu alaykum! Qaysi mavzu bo‘yicha yordam kerak?',
                          style: _nunito(
                            14,
                            weight: FontWeight.w600,
                            color: textPrimary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            clock,
                            style: _nunito(
                              10.5,
                              weight: FontWeight.w700,
                              color: textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            Text(
              'MAVZUNI TANLANG',
              style: _nunito(
                11,
                weight: FontWeight.w800,
                color: textSecondary,
                letterSpacing: 0.9,
              ),
            ),
            const SizedBox(height: 10),
            for (final topic in topics)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _isSending
                        ? null
                        : () => _sendMessage(quickText: topic.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: border),
                        boxShadow: AtelierColors.cardShadow(isDark),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: topic.$4,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              topic.$2,
                              color: topic.$3,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              topic.$1,
                              style: _nunito(
                                14,
                                weight: FontWeight.w800,
                                color: textPrimary,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: textSecondary,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final itemCount = _messages.length + (_isAdminTyping ? 1 : 0);
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (_isAdminTyping && index == _messages.length) {
          return _TypingDotsBubble(
            animation: _typingAnimController,
            isDark: isDark,
            reduceMotion: _reduceMotion || _isTestEnv,
          );
        }

        final msg = _messages[index];
        final prevMsg = index > 0 ? _messages[index - 1] : null;
        final nextMsg = index + 1 < _messages.length ? _messages[index + 1] : null;
        final msgDay = DateTime(
            msg.createdAt.year, msg.createdAt.month, msg.createdAt.day);
        final prevDay = prevMsg == null
            ? null
            : DateTime(prevMsg.createdAt.year, prevMsg.createdAt.month,
                prevMsg.createdAt.day);
        final nextDay = nextMsg == null
            ? null
            : DateTime(nextMsg.createdAt.year, nextMsg.createdAt.month,
                nextMsg.createdAt.day);
        final showDatePill = prevDay == null || msgDay != prevDay;

        final isSys = msg.type == 'system' || msg.senderType == 'SYSTEM';
        final prevSys = prevMsg != null && (prevMsg.type == 'system' || prevMsg.senderType == 'SYSTEM');
        final nextSys = nextMsg != null && (nextMsg.type == 'system' || nextMsg.senderType == 'SYSTEM');
        final samePrev = !isSys && !prevSys && prevMsg != null && prevMsg.senderType == msg.senderType && prevDay == msgDay;
        final sameNext = !isSys && !nextSys && nextMsg != null && nextMsg.senderType == msg.senderType && nextDay == msgDay;

        final animateThis =
            !_reduceMotion && !_isTestEnv && _animatedMsgIds.add(msg.id);
        final staggerMs = math.min(index, 6) * 80;

        final bubbleKey = _messageKeys.putIfAbsent(msg.id, () => GlobalKey());

        final bubble = Column(
          key: bubbleKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showDatePill)
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 6, bottom: 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: AtelierColors.tealSoftFor(isDark),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _datePillLabel(msg.createdAt),
                    style: _nunito(
                      11.5,
                      weight: FontWeight.w700,
                      color: isDark
                          ? AtelierColors.mutedDark
                          : AtelierColors.tealDeep,
                    ),
                  ),
                ),
              ),
            _buildMessageBubble(
              msg,
              isDark,
              textPrimary,
              samePrev: samePrev,
              sameNext: sameNext,
            ),
          ],
        );

        if (!animateThis) return bubble;
        return _AnimatedMessageEntrance(
          key: ValueKey('anim_${msg.id}'),
          delayMs: staggerMs,
          child: bubble,
        );
      },
    );
  }

  Widget _buildAttachmentPreview(
      bool isDark, Color textPrimary, Color textSecondary) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF221E42) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _primaryColor.withOpacity(0.22)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(
              _selectedImageBytes!,
              width: 44,
              height: 44,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Rasm biriktirildi',
                  style: _nunito(12.5,
                      weight: FontWeight.w800, color: textPrimary),
                ),
                Text(
                  _selectedImage?.name ?? 'image.jpg',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _nunito(11, weight: FontWeight.w600, color: textSecondary),
                ),
              ],
            ),
          ),
          _TapScaleButton(
            onTap: _clearSelectedImage,
            reduceMotion: _reduceMotion,
            minSize: 44,
            child: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickRepliesRow(bool isDark, Color textPrimary) {
    final border = isDark ? AtelierColors.borderDark : AtelierColors.borderLight;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      child: Row(
        children: _quickPrompts.map((prompt) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _TapScaleButton(
              onTap: _isSending ? null : () => _sendMessage(quickText: prompt),
              reduceMotion: _reduceMotion,
              minSize: 40,
              child: Container(
                constraints: const BoxConstraints(minHeight: 38),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AtelierColors.card(isDark),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: border),
                  boxShadow: AtelierColors.cardShadow(isDark),
                ),
                alignment: Alignment.center,
                child: Text(
                  prompt,
                  style: _nunito(
                    12.5,
                    weight: FontWeight.w800,
                    color: AtelierColors.tealAccent(isDark),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildReplyPreviewBar(
      bool isDark, Color textPrimary, Color textSecondary) {
    final target = _replyingTo!;
    final senderLabel = target.isAdmin ? 'MathCity Support' : 'Siz';
    final snippet = target.isVoice
        ? '🎤 Ovozli xabar'
        : (target.hasAttachment && target.text.isEmpty ? '📷 Rasm' : target.text);
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF221E42) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _primaryColor.withOpacity(0.22)),
      ),
      child: Row(
        children: [
          Container(width: 3, height: 32, decoration: BoxDecoration(color: _primaryColor, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(senderLabel, style: _nunito(11.5, weight: FontWeight.w800, color: _primaryColor)),
                Text(snippet, maxLines: 1, overflow: TextOverflow.ellipsis, style: _nunito(12, weight: FontWeight.w600, color: textSecondary)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: () => setState(() => _replyingTo = null),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceDraftPreviewBar(bool isDark, Color textPrimary) {
    final isPlayingDraft = _activeVoiceMsgId == 'draft_voice' && _isPlayingVoice;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF221E42) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _primaryColor.withOpacity(0.28)),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
            onPressed: _discardVoiceDraft,
            tooltip: 'O‘chirish',
          ),
          IconButton(
            icon: Icon(
              isPlayingDraft ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
              color: _primaryColor,
              size: 32,
            ),
            onPressed: () => _togglePlayVoice(
              'draft_voice',
              bytes: _voiceDraftBytes,
              knownDuration: _voiceDraftDuration,
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: _voiceDraftWaveform.take(18).map((v) {
                return Container(
                  width: 3,
                  height: (v * 20).clamp(4.0, 20.0),
                  decoration: BoxDecoration(
                    color: _primaryColor.withOpacity(0.75),
                    borderRadius: BorderRadius.circular(2),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            _formatClock(_voiceDraftDuration),
            style: _nunito(12, weight: FontWeight.w800, color: textPrimary),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: _sendVoiceDraft,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _primaryColor,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmojiPickerPanel(bool isDark, Color cardBg) {
    const emojis = [
      '😊','👍','👏','🎉','❤️','🙏','✅','🔥',
      '🚀','💡','📚','🧮','✏️','💯','⭐','🏆',
      '🤝','👋','🤔','😅','👌','🎯','🎁','👑',
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _primaryColor.withOpacity(0.2)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: emojis.map((em) {
          return InkWell(
            onTap: () {
              final cur = _textController.text;
              _textController.text = '$cur$em';
              _textController.selection = TextSelection.fromPosition(
                TextPosition(offset: _textController.text.length),
              );
            },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Text(em, style: const TextStyle(fontSize: 22)),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBottomComposer(
      bool isDark, Color cardBg, Color textPrimary, Color textSecondary) {
    final hasSendable = _hasTextInInput || _selectedImageBytes != null;

    final border = AtelierColors.border(isDark);
    final iconBg = AtelierColors.tealSoftFor(isDark);
    final accent = AtelierColors.tealAccent(isDark);

    return Container(
      padding: EdgeInsets.fromLTRB(
        10,
        6,
        10,
        10 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: AtelierColors.bg(isDark),
      ),
      child: _isRecording
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _cancelVoiceRecording,
                    icon: const Icon(Icons.delete_outline_rounded,
                        color: Colors.redAccent),
                    tooltip: 'Bekor qilish',
                  ),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatClock(_recSeconds),
                    style: _nunito(13.5,
                        weight: FontWeight.w800, color: Colors.redAccent),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      reverse: true,
                      child: Row(
                        children: (_recWaveSamples.isEmpty
                                ? [0.25, 0.4, 0.3]
                                : _recWaveSamples.take(28).toList())
                            .map((v) => Container(
                                  width: 3,
                                  height: (v * 22).clamp(4.0, 22.0),
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 1.5),
                                  decoration: BoxDecoration(
                                    color: _primaryColor,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ))
                            .toList(),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _stopVoiceRecording(),
                    icon: const Icon(Icons.stop_circle_outlined,
                        color: _primaryColor, size: 28),
                    tooltip: 'To‘xtatish',
                  ),
                  InkWell(
                    onTap: () => _stopVoiceRecording(),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AtelierColors.tealDeep, AtelierColors.teal],
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.send_rounded,
                          color: Colors.white, size: 19),
                    ),
                  ),
                ],
              ),
            )
          : Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: _isInputFocused ? AtelierColors.teal : border,
                  width: _isInputFocused ? 1.5 : 1.0,
                ),
                boxShadow: AtelierColors.cardShadow(isDark),
              ),
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _textController,
                    focusNode: _inputFocusNode,
                    style: _nunito(14, weight: FontWeight.w600, color: textPrimary),
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.newline,
                    decoration: InputDecoration(
                      hintText: _selectedImage != null
                          ? 'Rasmga izoh yozing...'
                          : 'Savolingiz yoki xabaringizni yozing...',
                      hintStyle: _nunito(13.5,
                          weight: FontWeight.w600,
                          color: textSecondary.withValues(alpha: 0.85)),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 6),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _TapScaleButton(
                        onTap: _showImagePickerSheet,
                        reduceMotion: _reduceMotion,
                        minSize: 38,
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: iconBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.add_photo_alternate_outlined,
                            color: accent,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _TapScaleButton(
                        onTap: () =>
                            setState(() => _showEmojiPicker = !_showEmojiPicker),
                        reduceMotion: _reduceMotion,
                        minSize: 38,
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: _showEmojiPicker
                                ? AtelierColors.teal.withValues(alpha: 0.18)
                                : iconBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.emoji_emotions_outlined,
                            size: 20,
                            color: _showEmojiPicker
                                ? AtelierColors.teal
                                : textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onLongPressStart: (details) {
                          _holdStartGlobalX = details.globalPosition.dx;
                          _startVoiceRecording();
                        },
                        onLongPressMoveUpdate: (details) {
                          if (_isRecording &&
                              _holdStartGlobalX - details.globalPosition.dx >
                                  60) {
                            _cancelVoiceRecording();
                          }
                        },
                        onLongPressEnd: (_) {
                          if (_isRecording && !_recCancelled) {
                            _stopVoiceRecording();
                          }
                        },
                        child: _TapScaleButton(
                          onTap: _isSending ? null : _startVoiceRecording,
                          reduceMotion: _reduceMotion,
                          minSize: 38,
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: iconBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.mic_rounded,
                              color: accent,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      _TapScaleButton(
                        onTap: (_isSending || !hasSendable)
                            ? null
                            : () => _sendMessage(),
                        reduceMotion: _reduceMotion,
                        minSize: 40,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: hasSendable
                                ? AtelierColors.teal
                                : AtelierColors.teal.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                            boxShadow: hasSendable
                                ? [
                                    BoxShadow(
                                      color: AtelierColors.teal
                                          .withValues(alpha: 0.30),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: _isSending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.2,
                                    ),
                                  )
                                : Icon(
                                    Icons.send_rounded,
                                    color: hasSendable
                                        ? Colors.white
                                        : AtelierColors.teal,
                                    size: 18,
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildMessageBubble(
    SupportMessageItem msg,
    bool isDark,
    Color textPrimary, {
    bool samePrev = false,
    bool sameNext = false,
  }) {
    final isAdmin = msg.isAdmin;
    final isSystem = msg.type == 'system' || msg.senderType == 'SYSTEM';
    final timeStr =
        '${msg.createdAt.hour.toString().padLeft(2, '0')}:${msg.createdAt.minute.toString().padLeft(2, '0')}';
    final isVoice = msg.isVoice && msg.fullAttachmentUrl != null;
    final hasImg = !isVoice && msg.hasAttachment && msg.fullAttachmentUrl != null;
    final isHighlighted = _highlightedMsgId == msg.id;

    if (isSystem) {
      return Center(
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.86,
          ),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2B2416) : const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFFF59E0B).withOpacity(0.45),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                msg.text,
                textAlign: TextAlign.center,
                style: _nunito(
                  13,
                  weight: FontWeight.w700,
                  color: isDark
                      ? const Color(0xFFFDE68A)
                      : const Color(0xFF92400E),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                timeStr,
                style: _nunito(
                  10,
                  weight: FontWeight.w600,
                  color: isDark ? Colors.white54 : const Color(0xFFB45309),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final bubbleWidget = GestureDetector(
      onLongPress: () => _showMessageActions(msg),
      child: Align(
        alignment: isAdmin ? Alignment.centerLeft : Alignment.centerRight,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: EdgeInsets.only(bottom: sameNext ? 3 : 10),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          padding: const EdgeInsets.fromLTRB(13, 9, 13, 8),
          decoration: BoxDecoration(
            color: isAdmin ? AtelierColors.card(isDark) : null,
            gradient: isAdmin
                ? null
                : const LinearGradient(
                    colors: [AtelierColors.tealDeep, AtelierColors.teal],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(isAdmin && samePrev ? 8 : 18),
              topRight: Radius.circular(!isAdmin && samePrev ? 8 : 18),
              bottomLeft: Radius.circular(isAdmin ? (sameNext ? 8 : 4) : 18),
              bottomRight: Radius.circular(isAdmin ? 18 : (sameNext ? 8 : 4)),
            ),
            border: isHighlighted
                ? Border.all(color: AtelierColors.copper, width: 2)
                : (isAdmin
                    ? Border.all(color: AtelierColors.border(isDark))
                    : null),
            boxShadow: [
              BoxShadow(
                color: isAdmin
                    ? AtelierColors.tealDeep
                        .withValues(alpha: isDark ? 0.20 : 0.05)
                    : AtelierColors.tealDeep.withValues(alpha: 0.20),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment:
                isAdmin ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            children: [
              if (isAdmin && !samePrev) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: _primaryColor.withOpacity(isDark ? 0.28 : 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'ADMIN',
                        style: _nunito(
                          9.5,
                          weight: FontWeight.w900,
                          color: isDark ? const Color(0xFFBDB4FF) : _primaryColor,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'MathCity Support',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _nunito(
                          11.5,
                          weight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
              ],

              if (msg.replyToId != null && msg.replyToId!.isNotEmpty)
                GestureDetector(
                  onTap: () => _jumpToMessage(msg.replyToId!),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: isAdmin
                          ? _primaryColor.withOpacity(isDark ? 0.22 : 0.08)
                          : Colors.white.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border(
                        left: BorderSide(
                          color: isAdmin ? _primaryColor : Colors.white,
                          width: 2.5,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          msg.replyToSender ?? 'Javob',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _nunito(
                            10.5,
                            weight: FontWeight.w800,
                            color: isAdmin ? _primaryColor : Colors.white,
                          ),
                        ),
                        Text(
                          msg.replyToText ?? 'Xabar',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _nunito(
                            11.5,
                            weight: FontWeight.w600,
                            color: isAdmin ? textPrimary.withOpacity(0.8) : Colors.white.withOpacity(0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              if (hasImg)
                Padding(
                  padding: EdgeInsets.only(bottom: msg.text.isNotEmpty ? 8 : 2),
                  child: GestureDetector(
                    onTap: () => _openImageFullScreen(context, msg.fullAttachmentUrl!),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxHeight: 220,
                          maxWidth: 250,
                        ),
                        child: Image.network(
                          msg.fullAttachmentUrl!,
                          fit: BoxFit.cover,
                          loadingBuilder: (ctx, child, progress) {
                            if (progress == null) return child;
                            return Container(
                              height: 140,
                              width: 200,
                              color: Colors.black12,
                              child: const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _primaryColor,
                                ),
                              ),
                            );
                          },
                          errorBuilder: (ctx, err, stack) {
                            return Container(
                              height: 100,
                              width: 180,
                              color: Colors.black12,
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.broken_image_rounded,
                                        color: Colors.grey, size: 24),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Rasmni ochib bo‘lmadi',
                                      style: _nunito(10.5,
                                          weight: FontWeight.w600,
                                          color: Colors.grey),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),

              if (isVoice)
                _buildVoicePlayerTile(msg, isAdmin, isDark, textPrimary)
              else if (msg.isVoice && !isVoice)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.mic_off_rounded,
                      size: 16,
                      color: isAdmin ? textPrimary.withOpacity(0.75) : Colors.white70,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        msg.text.isNotEmpty
                            ? msg.text
                            : 'Eski ovozli xabar serverda saqlanmagan',
                        style: _nunito(
                          13,
                          weight: FontWeight.w600,
                          color: isAdmin ? textPrimary.withOpacity(0.85) : Colors.white.withOpacity(0.9),
                        ),
                      ),
                    ),
                  ],
                )
              else if (!hasImg && msg.type == 'image' && msg.text.isEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.image_not_supported_rounded,
                      size: 16,
                      color: isAdmin ? textPrimary.withOpacity(0.75) : Colors.white70,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Rasm yuklanmadi',
                      style: _nunito(
                        13,
                        weight: FontWeight.w600,
                        color: isAdmin ? textPrimary.withOpacity(0.85) : Colors.white.withOpacity(0.9),
                      ),
                    ),
                  ],
                )
              else if (!hasImg && msg.text.isEmpty)
                Text(
                  'Media xabar',
                  style: _nunito(
                    13,
                    weight: FontWeight.w600,
                    color: isAdmin ? textPrimary.withOpacity(0.75) : Colors.white.withOpacity(0.85),
                  ),
                ),

              if (!isVoice && msg.text.isNotEmpty)
                Text(
                  msg.text,
                  style: _nunito(
                    14,
                    weight: FontWeight.w600,
                    color: isAdmin ? textPrimary : Colors.white,
                    height: 1.38,
                  ),
                ),

              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    timeStr,
                    style: _nunito(
                      10.5,
                      weight: FontWeight.w600,
                      color: isAdmin
                          ? (isDark
                              ? const Color(0xFFA9A4CF)
                              : const Color(0xFF8C86AD))
                          : Colors.white.withOpacity(0.82),
                    ),
                  ),
                  if (!isAdmin) ...[
                    const SizedBox(width: 4),
                    Icon(
                      msg.status == 'SENT'
                          ? Icons.done_rounded
                          : Icons.done_all_rounded,
                      size: 14,
                      color: msg.status == 'READ'
                          ? const Color(0xFF38BDF8)
                          : Colors.white.withOpacity(0.85),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (_isTestEnv) return bubbleWidget;

    return Dismissible(
      key: ValueKey('swipe_${msg.id}'),
      direction: DismissDirection.startToEnd,
      confirmDismiss: (_) async {
        _setReplyTarget(msg);
        return false;
      },
      background: const Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.only(left: 16),
          child: Icon(Icons.reply_rounded, color: _primaryColor),
        ),
      ),
      child: bubbleWidget,
    );
  }

  Widget _buildVoicePlayerTile(
      SupportMessageItem msg, bool isAdmin, bool isDark, Color textPrimary) {
    final isActive = _activeVoiceMsgId == msg.id;
    final playing = isActive && _isPlayingVoice;
    final totalMs = _voiceTotalDur.inMilliseconds > 0 && isActive
        ? _voiceTotalDur.inMilliseconds
        : ((msg.durationSec ?? 1.0) * 1000).round().clamp(500, 300000);
    final posMs = isActive ? _voicePos.inMilliseconds.clamp(0, totalMs) : 0;
    final progress = totalMs > 0 ? (posMs / totalMs).clamp(0.0, 1.0) : 0.0;
    final bars = msg.waveform.isNotEmpty
        ? msg.waveform.take(24).toList()
        : const [0.3, 0.55, 0.8, 0.45, 0.9, 0.7, 0.4, 0.65, 0.85, 0.5, 0.75, 0.6, 0.45, 0.8, 0.55, 0.7, 0.4, 0.6];
    final isUnlistened = isAdmin && !_listenedVoiceIds.contains(msg.id);

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 205, maxWidth: 250),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => _togglePlayVoice(
              msg.id,
              url: msg.fullAttachmentUrl,
              knownDuration: msg.durationSec,
            ),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isAdmin ? _primaryColor : Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: isAdmin ? Colors.white : _primaryColor,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 24,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: List.generate(bars.length, (i) {
                      final activeBar = (i / bars.length) <= progress;
                      return Container(
                        width: 3,
                        height: (bars[i] * 22).clamp(4.0, 22.0),
                        decoration: BoxDecoration(
                          color: isAdmin
                              ? (activeBar ? _primaryColor : _primaryColor.withOpacity(0.24))
                              : (activeBar ? Colors.white : Colors.white.withOpacity(0.38)),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isActive
                          ? '${_formatClock(_voicePos.inSeconds)} / ${_formatClock(totalMs / 1000)}'
                          : _formatClock(msg.durationSec ?? 0),
                      style: _nunito(
                        10.5,
                        weight: FontWeight.w700,
                        color: isAdmin ? textPrimary.withOpacity(0.7) : Colors.white.withOpacity(0.88),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isUnlistened)
                          Container(
                            width: 7,
                            height: 7,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: const BoxDecoration(
                              color: Color(0xFF38BDF8),
                              shape: BoxShape.circle,
                            ),
                          ),
                        InkWell(
                          onTap: _cycleVoiceSpeed,
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isAdmin
                                  ? _primaryColor.withOpacity(0.12)
                                  : Colors.white.withOpacity(0.22),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${_voiceSpeed == 1.0 ? '1' : _voiceSpeed}x',
                              style: _nunito(
                                10,
                                weight: FontWeight.w800,
                                color: isAdmin ? _primaryColor : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TapScaleButton extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;
  final bool reduceMotion;
  final double minSize;

  const _TapScaleButton({
    required this.onTap,
    required this.child,
    this.reduceMotion = false,
    this.minSize = 44,
  });

  @override
  State<_TapScaleButton> createState() => _TapScaleButtonState();
}

class _TapScaleButtonState extends State<_TapScaleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _pressed = false),
      onTapCancel: () {
        if (_pressed) setState(() => _pressed = false);
      },
      onTap: widget.onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: widget.minSize,
          minHeight: widget.minSize,
        ),
        child: AnimatedScale(
          scale: (_pressed && !widget.reduceMotion) ? 0.92 : 1.0,
          duration: widget.reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}

class _AnimatedMessageEntrance extends StatefulWidget {
  final Widget child;
  final int delayMs;

  const _AnimatedMessageEntrance({
    super.key,
    required this.child,
    this.delayMs = 0,
  });

  @override
  State<_AnimatedMessageEntrance> createState() =>
      _AnimatedMessageEntranceState();
}

class _AnimatedMessageEntranceState extends State<_AnimatedMessageEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    if (widget.delayMs <= 0) {
      _ctrl.forward();
    } else {
      _delayTimer = Timer(Duration(milliseconds: widget.delayMs), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, child) {
        final v = Curves.easeOutBack.transform(_ctrl.value.clamp(0.0, 1.0));
        return Opacity(
          opacity: _ctrl.value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1.0 - v) * 20),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

class _TypingDotsBubble extends StatelessWidget {
  final AnimationController animation;
  final bool isDark;
  final bool reduceMotion;

  const _TypingDotsBubble({
    required this.animation,
    required this.isDark,
    required this.reduceMotion,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1A3B) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1C1648).withOpacity(0.07),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            if (reduceMotion) {
              return Container(
                width: 7,
                height: 7,
                margin: EdgeInsets.only(right: i < 2 ? 5 : 0),
                decoration: BoxDecoration(
                  color: const Color(0xFF4C2FD1).withOpacity(0.65),
                  shape: BoxShape.circle,
                ),
              );
            }
            return AnimatedBuilder(
              animation: animation,
              builder: (_, __) {
                final phase = ((animation.value + i * 0.22) % 1.0);
                final lift = math.sin(phase * math.pi * 2);
                final dy = lift > 0 ? -lift * 4.0 : 0.0;
                return Transform.translate(
                  offset: Offset(0, dy),
                  child: Container(
                    width: 7,
                    height: 7,
                    margin: EdgeInsets.only(right: i < 2 ? 5 : 0),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4C2FD1)
                          .withOpacity(0.45 + (lift > 0 ? lift * 0.55 : 0)),
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              },
            );
          }),
        ),
      ),
    );
  }
}
