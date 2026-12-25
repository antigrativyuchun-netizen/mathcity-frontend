import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../../core/constants/app_colors.dart';
import '../../core/network/api_client.dart';
import '../../core/pricing/payment_policy.dart';
import '../../core/session/guest_session_manager.dart';
import '../../core/widgets/plan_widgets.dart';
import '../../shared/providers/student_provider.dart';
import 'widgets/ai_limit_sheet.dart';
import 'widgets/right_ai_history_drawer.dart';

class TeenZiyoTutorScreen extends ConsumerStatefulWidget {
  const TeenZiyoTutorScreen({super.key});

  @override
  ConsumerState<TeenZiyoTutorScreen> createState() => _TeenZiyoTutorScreenState();
}

class _TeenZiyoTutorScreenState extends ConsumerState<TeenZiyoTutorScreen> {
  final _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final ImagePicker _picker = ImagePicker();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  bool _speechAvailable = false;
  bool _isLoading = false;
  String? _activeConversationId;
  Uint8List? _selectedImageBytes;

  // Quota & Conversation History
  int _remainingQuota = 5;
  int _usedQuota = 0;
  int _dailyLimit = 5;
  bool _isUnlimited = false;
  String _planTier = 'FREE';
  bool get _isGuest =>
      ref.read(studentProvider).student?.isGuest == true ||
      GuestSessionManager.instance.isActive;

  bool get _isQuotaExhausted =>
      !_isGuest && !_isUnlimited && _planTier != 'MAX' && _remainingQuota <= 0;
  List<AiHistoryEntry> _conversations = [];
  bool _hasMoreConversations = false;

  @override
  void initState() {
    super.initState();
    _fetchQuotaStatus();
    _fetchConversations();
  }

  void _applyServerQuotaSnapshot(Map<String, dynamic> data) {
    if (data['isUnlimited'] == true || _planTier == 'MAX') {
      _isUnlimited = true;
      _dailyLimit = 0;
      _remainingQuota = 999999;
      if (data['usedQuota'] != null) {
        _usedQuota = (data['usedQuota'] as num).toInt();
      }
      return;
    }
    if (data['dailyLimit'] != null) {
      _dailyLimit = (data['dailyLimit'] as num).toInt();
    }
    if (data['usedQuota'] != null) {
      _usedQuota = (data['usedQuota'] as num).toInt();
    }
    if (data['remainingQuota'] != null) {
      _remainingQuota = (data['remainingQuota'] as num).toInt();
      if (data['usedQuota'] == null) {
        _usedQuota = (_dailyLimit - _remainingQuota).clamp(0, _dailyLimit);
      }
    }
  }

  Future<void> _fetchQuotaStatus() async {
    if (_isGuest) {
      if (mounted) {
        setState(() {
          _planTier = 'GUEST';
          _isUnlimited = true;
          _dailyLimit = 0;
          _usedQuota = 0;
          _remainingQuota = 999999;
        });
      }
      return;
    }
    try {
      final res = await ApiClient().dio.get('/ai/quota');
      if (!mounted) return;
      if (res.data['success'] == true) {
        final d = res.data['data'];
        final plan = (d['plan'] ?? 'FREE').toString().toUpperCase();
        final unlim = d['isUnlimited'] == true || plan == 'MAX';
        final limit = unlim
            ? 0
            : ((d['limit'] as num?)?.toInt() ?? (plan == 'PRO' ? 50 : 5));
        final used = (d['used'] as num?)?.toInt() ?? 0;
        final rem = unlim
            ? 999999
            : ((d['remaining'] as num?)?.toInt() ?? (limit - used).clamp(0, limit));
        setState(() {
          _planTier = plan;
          _isUnlimited = unlim;
          _dailyLimit = limit;
          _usedQuota = used;
          _remainingQuota = rem;
        });
      }
    } catch (_) {
      if (!mounted) return;
      final plan = ref.read(studentProvider).effectivePlan;
      final unlim = plan == 'MAX';
      setState(() {
        _planTier = plan;
        _isUnlimited = unlim;
        _dailyLimit = unlim ? 0 : (plan == 'PRO' ? 50 : 5);
        if (unlim) _remainingQuota = 999999;
      });
    }
  }

  Future<void> _fetchConversations() async {
    if (_isGuest) {
      if (mounted) {
        setState(() {
          _conversations = const [];
          _hasMoreConversations = false;
        });
      }
      return;
    }
    try {
      final res = await ApiClient().dio.get(
            '/ai/conversations',
            queryParameters: {'limit': 25, 'offset': 0},
          );
      if (!mounted) return;
      if (res.data['success'] == true && res.data['data'] is List) {
        final list = (res.data['data'] as List)
            .map((e) => AiHistoryEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        final total = (res.data['total'] as num?)?.toInt() ?? list.length;
        setState(() {
          _conversations = list;
          _hasMoreConversations = total > list.length;
        });
      }
    } catch (_) {}
  }

  Future<List<AiHistoryEntry>> _fetchConversationPage(
      String query, int offset) async {
    final res = await ApiClient().dio.get(
          '/ai/conversations',
          queryParameters: {
            if (query.trim().isNotEmpty) 'search': query.trim(),
            'limit': 25,
            'offset': offset,
          },
        );
    if (res.data['success'] == true && res.data['data'] is List) {
      return (res.data['data'] as List)
          .map((e) => AiHistoryEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    return const [];
  }

  Future<void> _loadConversation(String convId) async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiClient().dio.get('/ai/conversations/$convId');
      if (!mounted) return;
      if (res.data['success'] == true && res.data['data'] != null) {
        final msgs = res.data['data']['messages'] as List<dynamic>? ?? [];
        setState(() {
          _activeConversationId = convId;
          _messages.clear();
          for (final m in msgs) {
            _messages.add({
              'id': m['id']?.toString() ??
                  'm_${DateTime.now().microsecondsSinceEpoch}',
              'role': m['role']?.toString() ?? 'assistant',
              'text': m['text']?.toString() ?? '',
              'formula': m['formulaLatex']?.toString(),
              'actions': const ['Yana tushuntir', 'O‘xshash misol ber'],
            });
          }
          _isLoading = false;
        });
        _scrollDown();
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<bool> _batchDeleteConversations(List<String> ids) async {
    if (ids.isEmpty) return false;
    try {
      final res = await ApiClient().dio.post(
            '/ai/conversations/batch-delete',
            data: {'ids': ids},
          );
      if (!mounted) return false;
      if (res.data['success'] == true) {
        final idSet = ids.toSet();
        final snapshot = res.data['data']?['snapshot'];
        final deletedCount =
            (res.data['data']?['deletedCount'] as num?)?.toInt() ?? ids.length;
        if (_activeConversationId != null &&
            idSet.contains(_activeConversationId)) {
          setState(() {
            _activeConversationId = null;
            _messages.removeRange(1, _messages.length);
          });
        }
        setState(() {
          _conversations.removeWhere((c) => idSet.contains(c.id));
        });
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            behavior: SnackBarBehavior.floating,
            content: Text('$deletedCount ta suhbat o‘chirildi'),
            action: (snapshot is List && snapshot.isNotEmpty)
                ? SnackBarAction(
                    label: 'Qaytarish',
                    onPressed: () async {
                      try {
                        await ApiClient().dio.post(
                              '/ai/conversations/restore',
                              data: {'snapshot': snapshot},
                            );
                        _fetchConversations();
                      } catch (_) {}
                    },
                  )
                : null,
          ),
        );
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> _openPlanUpgrade({bool preferMax = false}) async {
    final route = preferMax ? '/kids/pro?plan=MAX' : '/kids/pro';
    await context.push(route);
    if (!mounted) return;
    await ref.read(studentProvider.notifier).refreshProfile();
    _fetchQuotaStatus();
  }

  void _showLimitSheet() {
    final effective = ref.read(studentProvider).effectivePlan;
    final activePlan = effective == 'MAX' ? 'MAX' : _planTier;
    showAiLimitExhaustedBottomSheet(
      context: context,
      currentPlan: activePlan,
      limit: _dailyLimit,
      isDark: true,
      onUpgradeTap: () => _openPlanUpgrade(preferMax: activePlan == 'PRO'),
    );
  }

  void _openHistoryDrawer() {
    showRightAiHistoryDrawer(
      context: context,
      conversations: _conversations,
      activeConversationId: _activeConversationId,
      isDark: true,
      onSelectConversation: _loadConversation,
      onNewConversation: () {
        setState(() {
          _activeConversationId = null;
          _messages.removeRange(1, _messages.length);
          _selectedImageBytes = null;
        });
      },
      onDeleteConversations: _batchDeleteConversations,
      onFetchPage: _fetchConversationPage,
      hasMore: _hasMoreConversations,
    );
  }

  final List<Map<String, dynamic>> _messages = [
    {
      'id': 'welcome',
      'role': 'assistant',
      'text':
          'Assalomu alaykum! Men AI Ustozman — o‘smirlar uchun ilg‘or matematika maslahatchisi. Tenglamalar, geometriya isbotlari yoki oliy matematika masalalarini yechishda hamda rasm orqali masala tahlilida yordam beraman.',
      'formula': 'f(x) = \\int x^2 dx = \\frac{x^3}{3} + C',
      'actions': [
        'Kvadrat tenglamani yechish',
        'Hosila qoidasi',
        'Pifagor isboti',
      ],
    },
  ];

  void _showImagePickerSheet() {
    if (_isLoading) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.teenSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Masala rasmini yuklash',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded,
                    color: AppColors.teenPrimaryLime),
                title: const Text('Kameradan olish',
                    style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded,
                    color: AppColors.teenPrimaryLime),
                title: const Text('Galereyadan tanlash',
                    style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleVoiceInput() async {
    if (_isGuest) return;
    if (_isListening) {
      try {
        await _speech.stop();
      } catch (_) {}
      if (mounted) setState(() => _isListening = false);
      return;
    }
    try {
      if (!_speechAvailable) {
        _speechAvailable = await _speech.initialize();
      }
      if (!_speechAvailable) {
        _showSnack(
          'Mikrofon yoki ovozdan matnga (STT) xizmati bu qurilmada mavjud emas.',
          isError: true,
        );
        return;
      }
      if (mounted) setState(() => _isListening = true);
      await _speech.listen(
        onResult: (res) {
          if (!mounted) return;
          setState(() {
            _controller.text = res.recognizedWords;
          });
          if (res.finalResult) {
            setState(() => _isListening = false);
          }
        },
        localeId: 'uz_UZ',
        listenOptions: stt.SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          onDevice: _isGuest ||
              (ref.read(studentProvider).student?.parentalConsentRequired ??
                  true) ||
              ((ref.read(studentProvider).student?.age ?? 0) < 16),
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
      _showSnack(
        'Mikrofon ruxsati berilmadi. Sozlamalardan mikrofonga ruxsat bering.',
        isError: true,
      );
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_isGuest) return;
    try {
      if (kIsWeb && source == ImageSource.gallery) {
        final result =
            await FilePicker.pickFiles(type: FileType.image, withData: true);
        if (!mounted || result == null || result.files.isEmpty) return;
        final bytes = result.files.first.bytes;
        if (bytes != null) {
          if (bytes.lengthInBytes > 5 * 1024 * 1024) {
            _showSnack('Rasm hajmi 5 MB dan oshmasligi kerak.', isError: true);
            return;
          }
          setState(() => _selectedImageBytes = bytes);
          return;
        }
      }

      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (!mounted || image == null) return;
      final fileBytes = await image.readAsBytes();
      if (fileBytes.lengthInBytes > 5 * 1024 * 1024) {
        _showSnack('Rasm hajmi 5 MB dan oshmasligi kerak.', isError: true);
        return;
      }
      setState(() => _selectedImageBytes = fileBytes);
    } catch (e) {
      final errStr = e.toString().toLowerCase();
      final isPermission = errStr.contains('permission') ||
          errStr.contains('denied') ||
          errStr.contains('camera_access') ||
          errStr.contains('photo_access');
      _showSnack(
        isPermission
            ? (source == ImageSource.camera
                ? 'Kamera ruxsati berilmadi. Sozlamalardan kameraga ruxsat bering.'
                : 'Galereya ruxsati berilmadi. Sozlamalardan rasmlarga ruxsat bering.')
            : 'Rasm tanlashda xatolik yuz berdi.',
        isError: true,
      );
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? const Color(0xFFDC2626) : AppColors.teenPrimaryLime,
      ),
    );
  }

  Future<void> _submitFeedback(Map<String, dynamic> msg, String rating) async {
    final logId = msg['logId']?.toString();
    if (logId == null || logId.isEmpty) return;
    setState(() {
      msg['feedback'] = rating;
    });
    try {
      await ApiClient().dio.post('/ai/feedback', data: {
        'logId': logId,
        'rating': rating,
      });
    } catch (_) {}
  }

  Future<void> _reportAiMessage(Map<String, dynamic> msg) async {
    final logId = msg['logId']?.toString();
    if (logId == null || logId.isEmpty) return;
    const reasons = [
      'Noo‘rin yoki bolalarga mos bo‘lmagan kontent',
      'Noto‘g‘ri matematik javob',
      'Shaxsiy ma’lumot yoki xavfsizlik muammosi',
      'Boshqa sabab',
    ];
    String selectedReason = reasons.first;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('AI javobi bo‘yicha shikoyat'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: reasons
                .map(
                  (r) => RadioListTile<String>(
                    value: r,
                    groupValue: selectedReason,
                    dense: true,
                    title: Text(r, style: const TextStyle(fontSize: 13)),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedReason = v);
                    },
                  ),
                )
                .toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Bekor qilish'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Yuborish'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      msg['feedback'] = 'REPORTED';
    });
    try {
      await ApiClient().dio.post('/ai/report', data: {
        'logId': logId,
        'reason': selectedReason,
      });
    } catch (_) {
      try {
        await ApiClient().dio.post('/ai/feedback', data: {
          'logId': logId,
          'rating': 'REPORT',
          'reason': selectedReason,
        });
      } catch (_) {}
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Shikoyat qabul qilindi va ko‘rib chiqishga yuborildi.'),
        ),
      );
    }
  }

  void _send(String message, {String action = 'chat', Uint8List? retryImage}) async {
    if (_isQuotaExhausted) {
      _showLimitSheet();
      return;
    }
    final trimmed = message.trim();
    final imageToSend = retryImage ?? _selectedImageBytes;
    final hasImage = imageToSend != null;

    if (trimmed.isEmpty) {
      if (hasImage) _showSnack('Rasmdagi misolni matn shaklida yozing.', isError: true);
      return;
    }

    if (retryImage == null) {
      _controller.clear();
      setState(() {
        _selectedImageBytes = null;
      });
    }

    setState(() {
      _messages.add({
        'id': 'u_${DateTime.now().microsecondsSinceEpoch}',
        'role': 'user',
        'text': trimmed.isNotEmpty ? trimmed : '📷 Masala rasmi yuborildi',
        'imageBytes': imageToSend,
      });
      _isLoading = true;
    });

    _scrollDown();

    // Guest mode: skip ML Kit OCR to avoid SDK diagnostics telemetry for minors/guests.
    if (_isGuest) {
      final queryForSolver = trimmed;
      final reply = (hasImage && queryForSolver.isEmpty)
          ? 'Maxfiylik sababli rasm skaneri (OCR) ushbu versiyada o‘chirilgan — rasmingiz va qurilma ma’lumotlaringiz hech qayerga yuborilmaydi. Misolni matn ko‘rinishida yozing!'
          : GuestSessionManager.instance.buildLocalTutorReply(
              queryForSolver,
              hasImage: hasImage,
            );
      GuestSessionManager.instance.appendAiMessage({
        'role': 'user',
        'text': trimmed.isNotEmpty ? trimmed : '📷 Masala rasmi yuborildi',
      });
      GuestSessionManager.instance.appendAiMessage({
        'role': 'assistant',
        'text': reply,
      });
      if (mounted) {
        setState(() {
          _messages.add({
            'id': 'a_${DateTime.now().microsecondsSinceEpoch}',
            'role': 'assistant',
            'text': reply,
            'actions': const ['Yana tushuntir', 'O‘xshash misol ber'],
          });
          _isLoading = false;
        });
        _scrollDown();
      }
      return;
    }

    try {
      final reqOpts = Options(
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
      );

      if (hasImage) {
        // Only send the user's text. The backend has no image processor.
        final res = await ApiClient().dio.post(
          '/ai/chat/image',
          data: {
            'prompt': trimmed.isNotEmpty ? trimmed : null,
            'current_question': trimmed.isNotEmpty ? trimmed : null,
            'conversationId': _activeConversationId,
          },
          options: reqOpts,
        );

        if (!mounted) return;
        if (res.data['success'] == true) {
          final data = res.data['data'];
          if (data['conversationId'] != null) {
            _activeConversationId = data['conversationId'].toString();
          }
          final solution = data['solution'];
          setState(() {
            _messages.add({
              'id': 'a_${DateTime.now().microsecondsSinceEpoch}',
              'role': 'assistant',
              'text': data['reply'] ?? 'Javob olinmadi. Qayta urinib ko‘ring.',
              'formula': solution != null ? solution['formulaLatex'] : null,
              'logId': data['logId']?.toString(),
              'actions': const ['Yana tushuntir', 'O‘xshash misol ber'],
            });
            if (data is Map) {
              _applyServerQuotaSnapshot(Map<String, dynamic>.from(data));
            }
            _isLoading = false;
          });
        }
      } else {
        bool streamHandled = false;
        try {
          final streamRes = await ApiClient().dio.post<ResponseBody>(
            '/ai/chat/stream',
            data: {
              'message': trimmed,
              'current_question': trimmed,
              'action': action,
              'mode': 'TEEN',
              'conversationId': _activeConversationId,
            },
            options: Options(
              responseType: ResponseType.stream,
              sendTimeout: const Duration(seconds: 30),
              receiveTimeout: const Duration(seconds: 30),
              headers: {'Accept': 'text/event-stream'},
            ),
          );

          final bodyStream = streamRes.data?.stream;
          if (bodyStream != null) {
            final msgId = 'a_${DateTime.now().microsecondsSinceEpoch}';
            bool added = false;
            final StringBuffer buf = StringBuffer();
            String carry = '';

            await for (final chunk in bodyStream.cast<List<int>>().transform(utf8.decoder)) {
              if (!mounted) break;
              carry += chunk;
              final lines = carry.split('\n');
              carry = lines.removeLast();
              for (final raw in lines) {
                final l = raw.trim();
                if (!l.startsWith('data:')) continue;
                final jsonPart = l.substring(5).trim();
                if (jsonPart.isEmpty) continue;
                try {
                  final parsed = jsonDecode(jsonPart) as Map<String, dynamic>;
                  if (parsed['done'] == true && parsed['data'] is Map) {
                    final d = Map<String, dynamic>.from(parsed['data'] as Map);
                    if (d['conversationId'] != null) {
                      _activeConversationId = d['conversationId'].toString();
                    }
                    final nextMsg = {
                      'id': msgId,
                      'role': 'assistant',
                      'text': (d['reply'] ?? buf.toString()).toString(),
                      'formula': d['formulaLatex'],
                      'actions': d['suggestedActions'] ?? ['Yana tushuntir', 'O‘xshash misol ber'],
                      'logId': d['logId']?.toString(),
                    };
                    if (mounted) {
                      setState(() {
                        final idx = _messages.indexWhere((m) => m['id'] == msgId);
                        if (idx >= 0) {
                          _messages[idx] = nextMsg;
                        } else {
                          _messages.add(nextMsg);
                        }
                        _applyServerQuotaSnapshot(d);
                        _isLoading = false;
                      });
                    }
                    streamHandled = true;
                  } else if (parsed['delta'] != null) {
                    buf.write(parsed['delta'].toString());
                    if (mounted) {
                      setState(() {
                        _isLoading = false;
                        if (!added) {
                          _messages.add({
                            'id': msgId,
                            'role': 'assistant',
                            'text': buf.toString(),
                          });
                          added = true;
                        } else {
                          final idx = _messages.indexWhere((m) => m['id'] == msgId);
                          if (idx >= 0) _messages[idx]['text'] = buf.toString();
                        }
                      });
                      _scrollDown();
                    }
                    streamHandled = true;
                  }
                } catch (_) {}
              }
            }
          }
        } catch (streamErr) {
          if (streamErr is DioException &&
              (streamErr.type == DioExceptionType.receiveTimeout ||
                  streamErr.type == DioExceptionType.connectionTimeout ||
                  streamErr.response?.statusCode == 401 ||
                  streamErr.response?.statusCode == 403 ||
                  streamErr.response?.statusCode == 429)) {
            rethrow;
          }
        }

        if (!streamHandled) {
          final res = await ApiClient().dio.post(
            '/ai/chat',
            data: {
              'message': trimmed,
              'current_question': trimmed,
              'action': action,
              'mode': 'TEEN',
              'conversationId': _activeConversationId,
            },
            options: reqOpts,
          );

          if (!mounted) return;
          if (res.data['success'] == true) {
            final data = res.data['data'];
            if (data['conversationId'] != null) {
              _activeConversationId = data['conversationId'].toString();
            }
            setState(() {
              _messages.add({
                'id': 'a_${DateTime.now().microsecondsSinceEpoch}',
                'role': 'assistant',
                'text': data['reply'],
                'formula': data['formulaLatex'],
                'logId': data['logId']?.toString(),
                'actions': data['suggestedActions'] ?? ['Yana tushuntir', 'O‘xshash misol ber'],
              });
              if (data is Map) {
                _applyServerQuotaSnapshot(Map<String, dynamic>.from(data));
              }
              _isLoading = false;
            });
          }
        }
      }
      _fetchQuotaStatus();
      _fetchConversations();
    } catch (e) {
      final is403 = e is DioException && e.response?.statusCode == 403;
      if (is403 && mounted) {
        final localReply =
            GuestSessionManager.instance.buildLocalTutorReply(trimmed);
        setState(() {
          _messages.add({
            'id': 'local_${DateTime.now().microsecondsSinceEpoch}',
            'role': 'assistant',
            'text':
                'Bulutli AI Ustoz bu hisob uchun ota-ona roziligi tasdiqlanmaguncha cheklangan. '
                'Qurilmadagi lokal matematik yechuvchi javobi:\n\n$localReply',
            'actions': const ['Yana misol yechish'],
          });
          _isLoading = false;
        });
        _scrollDown();
        return;
      }
      final is429 = e is DioException && e.response?.statusCode == 429;
      final serverData = e is DioException && e.response?.data is Map
          ? e.response?.data as Map
          : null;
      final serverErr = serverData?['error']?.toString();
      final code = serverData?['code']?.toString();
      if (is429 &&
          !_isUnlimited &&
          _planTier != 'MAX' &&
          (code == 'AI_QUOTA_EXCEEDED' ||
              code == 'AI_PRO_LIMIT_EXCEEDED' ||
              code == 'AI_IMAGE_LIMIT_EXCEEDED' ||
              code == 'AI_IMAGE_QUOTA_EXCEEDED')) {
        setState(() {
          _remainingQuota = 0;
          _usedQuota = _dailyLimit;
        });
        _showLimitSheet();
      }
      final isTimeout = e is DioException &&
          (e.type == DioExceptionType.receiveTimeout ||
              e.type == DioExceptionType.connectionTimeout);

      if (mounted) {
        setState(() {
          _messages.add({
            'id': 'err_${DateTime.now().microsecondsSinceEpoch}',
            'role': 'assistant',
            'text': is429 && serverErr != null
                ? serverErr
                : (isTimeout
                    ? 'So‘rov 30 soniyadan oshdi. Qayta urinib ko‘ring.'
                    : 'Server bilan bog‘lanib bo‘lmadi. Qayta urinib ko‘ring.'),
            'isError': true,
            'retryText': trimmed,
            'retryAction': action,
            'retryImage': imageToSend,
          });
          _isLoading = false;
        });
      }
    }

    _scrollDown();
  }

  void _scrollDown() {
    Future.delayed(const Duration(milliseconds: 120), () {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(
      studentProvider.select(
        (s) => '${s.effectivePlan}:${s.student?.planExpiresAt ?? ''}',
      ),
      (prev, next) {
        if (prev != next && mounted) {
          _fetchQuotaStatus();
        }
      },
    );
    final student = ref.watch(studentProvider).student;
    final effectivePlan = student?.effectivePlan ?? _planTier;

    return Scaffold(
      backgroundColor: AppColors.teenBackground,
      appBar: AppBar(
        backgroundColor: AppColors.teenSurface,
        elevation: 0,
        leading: IconButton(
          icon:
              const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Row(
          children: [
            Icon(Icons.psychology_rounded,
                color: AppColors.teenPrimaryLime, size: 22),
            SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI Ustoz • O‘smirlar',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    'LaTeX, Vision & RAG Tahlil',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.teenPrimaryLime,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Center(
            child: PlanBadge(
              plan: effectivePlan,
              compact: true,
              showFree: effectivePlan == 'FREE',
              onTap: () => _openPlanUpgrade(),
            ),
          ),
          const SizedBox(width: 6),
          Center(
            child: AiLimitIndicator(
              used: _usedQuota,
              limit: _dailyLimit,
              isUnlimited: _isUnlimited || effectivePlan == 'MAX',
              plan: effectivePlan,
              isDark: true,
              onTap: _showLimitSheet,
            ),
          ),
          IconButton(
            tooltip: 'Yangi suhbat',
            icon: const Icon(Icons.edit_square, color: Colors.white, size: 20),
            onPressed: () {
              setState(() {
                _activeConversationId = null;
                _messages.clear();
              });
            },
          ),
          IconButton(
            tooltip: 'Suhbatlar tarixi',
            icon: const Icon(Icons.history_rounded, color: Colors.white),
            onPressed: _openHistoryDrawer,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                final isUser = msg['role'] == 'user';
                final formula = msg['formula'] as String?;
                final actions = msg['actions'] as List<dynamic>?;
                final imgBytes = msg['imageBytes'] as Uint8List?;
                final logId = msg['logId']?.toString();
                final feedback = msg['feedback']?.toString();
                final isError = msg['isError'] == true;

                return Align(
                  alignment:
                      isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.85,
                    ),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isUser
                          ? AppColors.teenPrimaryLime
                          : AppColors.teenSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isUser
                            ? AppColors.teenPrimaryLime
                            : (isError
                                ? const Color(0xFFEF4444)
                                : AppColors.teenBorder),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (imgBytes != null) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(
                              imgBytes,
                              height: 150,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Text(
                          msg['text'] ?? '',
                          style: TextStyle(
                            color: isUser
                                ? AppColors.teenLimeTextDark
                                : Colors.white,
                            fontSize: 14,
                            height: 1.4,
                            fontWeight:
                                isUser ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                        if (formula != null && formula.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0D1220),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Math.tex(
                                formula,
                                textStyle: const TextStyle(
                                  color: AppColors.teenPrimaryLime,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (!isUser &&
                            (isError ||
                                (logId != null && logId.isNotEmpty) ||
                                (actions != null && actions.isNotEmpty))) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              if (isError)
                                ActionChip(
                                  backgroundColor: const Color(0xFF3F1D24),
                                  side: const BorderSide(
                                      color: Color(0xFFEF4444)),
                                  avatar: const Icon(Icons.replay_rounded,
                                      size: 14, color: Colors.white),
                                  label: const Text(
                                    'Qayta urinish',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  onPressed: () => _send(
                                    (msg['retryText'] ?? '').toString(),
                                    action: (msg['retryAction'] ?? 'chat').toString(),
                                    retryImage: msg['retryImage'] as Uint8List?,
                                  ),
                                ),
                              if (logId != null && logId.isNotEmpty) ...[
                                ActionChip(
                                  backgroundColor: feedback == 'UP'
                                      ? const Color(0xFF14532D)
                                      : const Color(0xFF1E273D),
                                  side: BorderSide(
                                    color: feedback == 'UP'
                                        ? const Color(0xFF22C55E)
                                        : AppColors.teenBorder,
                                  ),
                                  label: Text(
                                    feedback == 'UP' ? '👍 Foydali' : '👍',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  onPressed: () => _submitFeedback(msg, 'UP'),
                                ),
                                ActionChip(
                                  backgroundColor: feedback == 'DOWN'
                                      ? const Color(0xFF7F1D1D)
                                      : const Color(0xFF1E273D),
                                  side: BorderSide(
                                    color: feedback == 'DOWN'
                                        ? const Color(0xFFEF4444)
                                        : AppColors.teenBorder,
                                  ),
                                  label: Text(
                                    feedback == 'DOWN' ? '👎 Yoqmadi' : '👎',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  onPressed: () => _submitFeedback(msg, 'DOWN'),
                                ),
                                ActionChip(
                                  backgroundColor: feedback == 'REPORTED'
                                      ? const Color(0xFF78350F)
                                      : const Color(0xFF1E273D),
                                  side: BorderSide(
                                    color: feedback == 'REPORTED'
                                        ? const Color(0xFFF59E0B)
                                        : AppColors.teenBorder,
                                  ),
                                  label: Text(
                                    feedback == 'REPORTED'
                                        ? '⚑ Shikoyat yuborildi'
                                        : '⚑ Shikoyat',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  onPressed: () => _reportAiMessage(msg),
                                ),
                              ],
                              if (actions != null)
                                ...actions.map((a) {
                                  final label = a.toString();
                                  return ActionChip(
                                    backgroundColor: const Color(0xFF1E273D),
                                    side: const BorderSide(
                                        color: AppColors.teenBorder),
                                    label: Text(
                                      label,
                                      style: const TextStyle(
                                        color: AppColors.teenPrimaryLime,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    onPressed: () {
                                      if (label.contains('Pro') ||
                                          label.contains('Max')) {
                                        PaymentPolicy.openBilling(
                                          context,
                                          plan: label.contains('Max')
                                              ? 'MAX'
                                              : 'PRO',
                                        );
                                      } else {
                                        _send(label);
                                      }
                                    },
                                  );
                                }),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.teenPrimaryLime,
                  ),
                ),
              ),
            ),
          if (_selectedImageBytes != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: const Color(0xFF0F1629),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      _selectedImageBytes!,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Rasm qurilmada qoladi. Misolni yozing, faqat matn yuboriladi.',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    onPressed: () => setState(() => _selectedImageBytes = null),
                  ),
                ],
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            color: AppColors.teenSurface,
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isQuotaExhausted)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.lock_clock_rounded,
                              color: Color(0xFFFCA5A5), size: 17),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _planTier == 'PRO'
                                  ? "Bugungi $_dailyLimit ta limit tugadi. Ertaga yangilanadi yoki Max'ga o'ting"
                                  : 'Bugungi limit tugadi. Ertaga 00:00 da yangilanadi.',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _showLimitSheet,
                            child: Text(
                              _planTier == 'PRO' ? "Max'ga o'tish" : 'Tariflar',
                              style: const TextStyle(
                                color: AppColors.teenPrimaryLime,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      if (!_isGuest) IconButton(
                        tooltip: 'Rasm yuklash (Kamera / Galereya)',
                        icon: const Icon(Icons.camera_alt_rounded,
                            color: AppColors.teenPrimaryLime),
                        onPressed: _isQuotaExhausted
                            ? _showLimitSheet
                            : _showImagePickerSheet,
                      ),
                      if (!_isGuest) IconButton(
                        key: const Key('teen_tutor_mic_button'),
                        tooltip: 'Ovozli savol (lokal STT)',
                        icon: Icon(
                          _isListening ? Icons.stop_circle_rounded : Icons.mic_rounded,
                          color: _isListening
                              ? const Color(0xFFEF4444)
                              : AppColors.teenPrimaryLime,
                        ),
                        onPressed: _isQuotaExhausted
                            ? _showLimitSheet
                            : _toggleVoiceInput,
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: _isQuotaExhausted ? _showLimitSheet : null,
                          child: TextField(
                            controller: _controller,
                            enabled: !_isQuotaExhausted,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              hintText: _isQuotaExhausted
                                  ? 'Bugungi limit tugadi...'
                                  : 'Tenglama yoki savol kiriting...',
                              hintStyle: const TextStyle(
                                  color: AppColors.teenMutedText),
                              filled: true,
                              fillColor: const Color(0xFF101526),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            onSubmitted: (val) => _send(val),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: _isQuotaExhausted
                              ? Colors.white24
                              : AppColors.teenPrimaryLime,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          icon: Icon(
                            Icons.arrow_upward_rounded,
                            color: _isQuotaExhausted
                                ? Colors.white54
                                : AppColors.teenLimeTextDark,
                          ),
                          onPressed: _isQuotaExhausted
                              ? _showLimitSheet
                              : () => _send(_controller.text),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
