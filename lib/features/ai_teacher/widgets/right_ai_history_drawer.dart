import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AiHistoryEntry {
  final String id;
  final String title;
  final String preview;
  final int messageCount;
  final String updatedAt;
  final bool isPinned;
  final bool hasFormula;

  const AiHistoryEntry({
    required this.id,
    required this.title,
    required this.preview,
    required this.messageCount,
    required this.updatedAt,
    this.isPinned = false,
    this.hasFormula = false,
  });

  AiHistoryEntry copyWith({
    String? title,
    String? preview,
    int? messageCount,
    String? updatedAt,
    bool? isPinned,
    bool? hasFormula,
  }) {
    return AiHistoryEntry(
      id: id,
      title: title ?? this.title,
      preview: preview ?? this.preview,
      messageCount: messageCount ?? this.messageCount,
      updatedAt: updatedAt ?? this.updatedAt,
      isPinned: isPinned ?? this.isPinned,
      hasFormula: hasFormula ?? this.hasFormula,
    );
  }

  factory AiHistoryEntry.fromJson(Map<String, dynamic> json) {
    return AiHistoryEntry(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Yangi suhbat').toString(),
      preview: (json['preview'] ?? '').toString(),
      messageCount: (json['messageCount'] as num?)?.toInt() ?? 0,
      updatedAt: (json['updatedAt'] ?? '').toString(),
      isPinned: json['isPinned'] == true || json['is_pinned'] == true,
      hasFormula: json['hasFormula'] == true,
    );
  }
}

/// Opens the modern right-hand slide-over AI conversation history drawer inspired
/// by ChatGPT & Gemini with frosted blur, pinned chats, date groups, topic icons,
/// 3-dot contextual menus (Rename / Pin / Delete), search, and clear-all confirm.
Future<void> showRightAiHistoryDrawer({
  required BuildContext context,
  required List<AiHistoryEntry> conversations,
  required String? activeConversationId,
  required bool isDark,
  required void Function(String conversationId) onSelectConversation,
  required VoidCallback onNewConversation,
  required Future<bool> Function(List<String> ids) onDeleteConversations,
  Future<bool> Function(String id, String newTitle)? onRenameConversation,
  Future<bool> Function(String id, bool isPinned)? onTogglePinConversation,
  Future<bool> Function()? onClearAllConversations,
  Future<List<AiHistoryEntry>> Function(String query, int offset)? onFetchPage,
  bool hasMore = false,
}) {
  final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Suhbatlar tarixi',
    barrierColor: Colors.black.withValues(alpha: 0.44),
    transitionDuration:
        disableAnim ? Duration.zero : const Duration(milliseconds: 300),
    pageBuilder: (ctx, animation, secondaryAnimation) {
      return _RightAiHistoryDrawerHost(
        initialConversations: conversations,
        activeConversationId: activeConversationId,
        isDark: isDark,
        reduceMotion: disableAnim,
        onSelectConversation: onSelectConversation,
        onNewConversation: onNewConversation,
        onDeleteConversations: onDeleteConversations,
        onRenameConversation: onRenameConversation,
        onTogglePinConversation: onTogglePinConversation,
        onClearAllConversations: onClearAllConversations,
        onFetchPage: onFetchPage,
        initialHasMore: hasMore,
      );
    },
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      if (disableAnim) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return Stack(
        children: [
          FadeTransition(
            opacity: curved,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
              child: const SizedBox.expand(),
            ),
          ),
          SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1.0, 0.0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        ],
      );
    },
  );
}

class _RightAiHistoryDrawerHost extends StatefulWidget {
  final List<AiHistoryEntry> initialConversations;
  final String? activeConversationId;
  final bool isDark;
  final bool reduceMotion;
  final void Function(String conversationId) onSelectConversation;
  final VoidCallback onNewConversation;
  final Future<bool> Function(List<String> ids) onDeleteConversations;
  final Future<bool> Function(String id, String newTitle)? onRenameConversation;
  final Future<bool> Function(String id, bool isPinned)? onTogglePinConversation;
  final Future<bool> Function()? onClearAllConversations;
  final Future<List<AiHistoryEntry>> Function(String query, int offset)?
      onFetchPage;
  final bool initialHasMore;

  const _RightAiHistoryDrawerHost({
    required this.initialConversations,
    required this.activeConversationId,
    required this.isDark,
    required this.reduceMotion,
    required this.onSelectConversation,
    required this.onNewConversation,
    required this.onDeleteConversations,
    this.onRenameConversation,
    this.onTogglePinConversation,
    this.onClearAllConversations,
    required this.onFetchPage,
    required this.initialHasMore,
  });

  @override
  State<_RightAiHistoryDrawerHost> createState() =>
      _RightAiHistoryDrawerHostState();
}

class _RightAiHistoryDrawerHostState extends State<_RightAiHistoryDrawerHost> {
  late List<AiHistoryEntry> _items;
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  String _searchQuery = '';
  bool _isBusy = false;
  bool _isLoadingMore = false;
  late bool _hasMore;
  Timer? _searchDebounce;
  double _dragDeltaX = 0;

  @override
  void initState() {
    super.initState();
    _items = List<AiHistoryEntry>.from(widget.initialConversations);
    _sortItems();
    _hasMore = widget.initialHasMore;
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _sortItems() {
    _items.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
  }

  void _onScroll() {
    if (!_hasMore || _isLoadingMore || widget.onFetchPage == null) return;
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 140) {
      _loadNextPage();
    }
  }

  Future<void> _loadNextPage() async {
    if (widget.onFetchPage == null) return;
    setState(() => _isLoadingMore = true);
    try {
      final more = await widget.onFetchPage!(_searchQuery, _items.length);
      if (!mounted) return;
      setState(() {
        final existing = _items.map((e) => e.id).toSet();
        for (final entry in more) {
          if (!existing.contains(entry.id)) {
            _items.add(entry);
          }
        }
        _sortItems();
        _hasMore = more.length >= 25;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  void _onSearchChanged(String val) {
    setState(() => _searchQuery = val.trim());
    if (widget.onFetchPage == null) return;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 260), () async {
      if (!mounted) return;
      try {
        final res = await widget.onFetchPage!(_searchQuery, 0);
        if (mounted) {
          setState(() {
            _items = res;
            _sortItems();
            _hasMore = res.length >= 25;
          });
        }
      } catch (_) {}
    });
  }

  List<AiHistoryEntry> get _filteredItems {
    if (_searchQuery.isEmpty) return _items;
    final q = _searchQuery.toLowerCase();
    return _items
        .where((c) =>
            c.title.toLowerCase().contains(q) ||
            c.preview.toLowerCase().contains(q))
        .toList();
  }

  String _dateGroupFor(AiHistoryEntry entry) {
    if (entry.isPinned) return 'Mahkamlangan';
    final parsed = DateTime.tryParse(entry.updatedAt)?.toUtc();
    if (parsed == null) return 'Avvalgi suhbatlar';
    final nowTash = DateTime.now().toUtc().add(const Duration(hours: 5));
    final itemTash = parsed.add(const Duration(hours: 5));
    final nowDay = DateTime.utc(nowTash.year, nowTash.month, nowTash.day);
    final itemDay = DateTime.utc(itemTash.year, itemTash.month, itemTash.day);
    final diffDays = nowDay.difference(itemDay).inDays;
    if (diffDays <= 0) return 'Bugun';
    if (diffDays == 1) return 'Kecha';
    if (diffDays <= 7) return 'Shu hafta';
    if (diffDays <= 30) return 'Shu oy';
    return 'Avvalgi suhbatlar';
  }

  String _relativeTimeFor(AiHistoryEntry entry) {
    final parsed = DateTime.tryParse(entry.updatedAt)?.toUtc();
    if (parsed == null) return '';
    final diff = DateTime.now().toUtc().difference(parsed);
    if (diff.inMinutes < 1) return 'Hozir';
    if (diff.inMinutes < 60) return '${diff.inMinutes} daq';
    if (diff.inHours < 24) return '${diff.inHours} soat';
    if (diff.inDays < 7) return '${diff.inDays} kun';
    final local = parsed.add(const Duration(hours: 5));
    return '${local.day.toString().padLeft(2, '0')}.${local.month.toString().padLeft(2, '0')}';
  }

  IconData _iconForTopic(AiHistoryEntry entry) {
    final combined = '${entry.title} ${entry.preview}'.toLowerCase();
    if (combined.contains('rasm') || combined.contains('kamera') || combined.contains('foto')) {
      return Icons.photo_camera_rounded;
    }
    if (entry.hasFormula ||
        RegExp(r'[+\-*/=^√π∫÷×]|hisob|tenglama|kasr|foiz|burchak|yuz|perimetr')
            .hasMatch(combined)) {
      return Icons.calculate_rounded;
    }
    if (combined.contains('funksiya') ||
        combined.contains('geometr') ||
        combined.contains('uchburchak')) {
      return Icons.functions_rounded;
    }
    return Icons.chat_bubble_rounded;
  }

  Color _iconColorForTopic(AiHistoryEntry entry, Color accent) {
    final combined = '${entry.title} ${entry.preview}'.toLowerCase();
    if (combined.contains('rasm') || combined.contains('kamera')) {
      return const Color(0xFF0EA5E9);
    }
    if (entry.hasFormula ||
        RegExp(r'[+\-*/=^√π]|hisob|tenglama|kasr|foiz').hasMatch(combined)) {
      return accent;
    }
    if (combined.contains('uchburchak') || combined.contains('geometr')) {
      return const Color(0xFF10B981);
    }
    return const Color(0xFF8B5CF6);
  }

  Future<void> _showRenameDialog(AiHistoryEntry conv) async {
    final ctrl = TextEditingController(text: conv.title);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.isDark ? const Color(0xFF171C36) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'Nomini o‘zgartirish',
          style: TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w900,
            color: widget.isDark ? Colors.white : const Color(0xFF141838),
          ),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 80,
          decoration: InputDecoration(
            hintText: 'Suhbat nomi',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Bekor qilish'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6C47FF),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Saqlash'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newTitle == null || newTitle.isEmpty || newTitle == conv.title) return;
    if (widget.onRenameConversation != null) {
      final ok = await widget.onRenameConversation!(conv.id, newTitle);
      if (ok && mounted) {
        setState(() {
          final idx = _items.indexWhere((e) => e.id == conv.id);
          if (idx >= 0) _items[idx] = _items[idx].copyWith(title: newTitle);
        });
      }
    }
  }

  Future<void> _togglePin(AiHistoryEntry conv) async {
    final nextPinned = !conv.isPinned;
    HapticFeedback.selectionClick();
    if (widget.onTogglePinConversation != null) {
      final ok = await widget.onTogglePinConversation!(conv.id, nextPinned);
      if (!ok || !mounted) return;
    }
    setState(() {
      final idx = _items.indexWhere((e) => e.id == conv.id);
      if (idx >= 0) {
        _items[idx] = _items[idx].copyWith(isPinned: nextPinned);
        _sortItems();
      }
    });
  }

  Future<void> _confirmSingleDelete(AiHistoryEntry conv) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.isDark ? const Color(0xFF171C36) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'Suhbat o‘chirilsinmi?',
          style: TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w900,
            color: widget.isDark ? Colors.white : const Color(0xFF141838),
          ),
        ),
        content: Text(
          '“${conv.title}” suhbati butunlay o‘chiriladi.',
          style: TextStyle(
            fontFamily: 'Nunito',
            color: widget.isDark
                ? Colors.white.withValues(alpha: 0.78)
                : const Color(0xFF5C6286),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Bekor qilish'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('O‘chirish'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isBusy = true);
    final ok = await widget.onDeleteConversations([conv.id]);
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      if (ok) _items.removeWhere((e) => e.id == conv.id);
    });
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.isDark ? const Color(0xFF171C36) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Barcha suhbatlarni o‘chirmoqchimisiz?',
          style: TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w900,
            fontSize: 17,
            color: widget.isDark ? Colors.white : const Color(0xFF141838),
          ),
        ),
        content: Text(
          'Faqat sizning barcha AI Ustoz suhbatlaringiz o‘chiriladi. Bu amalni qaytarib bo‘lmaydi.',
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 13.5,
            color: widget.isDark
                ? Colors.white.withValues(alpha: 0.78)
                : const Color(0xFF5C6286),
            height: 1.38,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Bekor qilish'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Barchasini o‘chirish'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isBusy = true);
    bool ok = false;
    if (widget.onClearAllConversations != null) {
      ok = await widget.onClearAllConversations!();
    } else {
      ok = await widget.onDeleteConversations(_items.map((e) => e.id).toList());
    }
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      if (ok) _items.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final drawerWidth =
        screenW >= 600 ? 404.0 : (screenW * 0.89).clamp(286.0, 404.0);

    final bgColor = widget.isDark
        ? const Color(0xF5111428)
        : const Color(0xF8FFFFFF);
    final surfaceColor = widget.isDark
        ? Colors.white.withValues(alpha: 0.06)
        : const Color(0xFFF6F6FC);
    final borderColor = widget.isDark
        ? Colors.white.withValues(alpha: 0.11)
        : const Color(0xFFE7E8F5);
    final textPrimary =
        widget.isDark ? const Color(0xFFF1F3FF) : const Color(0xFF141838);
    final textSecondary =
        widget.isDark ? const Color(0xFF9AA3C2) : const Color(0xFF64748B);
    const accent = Color(0xFF6C47FF);

    final visible = _filteredItems;
    const order = [
      'Mahkamlangan',
      'Bugun',
      'Kecha',
      'Shu hafta',
      'Shu oy',
      'Avvalgi suhbatlar',
    ];
    final grouped = <String, List<AiHistoryEntry>>{
      for (final k in order) k: [],
    };
    for (final item in visible) {
      grouped[_dateGroupFor(item)]!.add(item);
    }

    return Align(
      alignment: Alignment.centerRight,
      child: GestureDetector(
        onHorizontalDragUpdate: (d) {
          if (d.delta.dx > 0) _dragDeltaX += d.delta.dx;
        },
        onHorizontalDragEnd: (d) {
          if (_dragDeltaX > 72 || (d.primaryVelocity ?? 0) > 480) {
            Navigator.of(context).pop();
          }
          _dragDeltaX = 0;
        },
        child: ClipRRect(
          borderRadius:
              const BorderRadius.horizontal(left: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Material(
              color: bgColor,
              elevation: 24,
              child: SizedBox(
                width: drawerWidth,
                height: double.infinity,
                child: SafeArea(
                  child: Column(
                    children: [
                      // Premium Header with AI Ustoz Robot Avatar
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(13),
                                gradient: const LinearGradient(
                                  colors: [accent, Color(0xFF4F2EE0)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: accent.withValues(alpha: 0.34),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.smart_toy_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Suhbatlar tarixi',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                      color: textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${_items.length} ta suhbat',
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Tooltip(
                              message: 'Yangi suhbat',
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  Navigator.of(context).pop();
                                  widget.onNewConversation();
                                },
                                child: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.edit_square,
                                      color: accent, size: 19),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Tooltip(
                              message: 'Yopish',
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => Navigator.of(context).pop(),
                                child: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: surfaceColor,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Icon(Icons.close_rounded,
                                      color: textSecondary, size: 20),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Modern Search Field
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: borderColor),
                          ),
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: _onSearchChanged,
                            style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 13.5,
                              color: textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Suhbat va xabarlardan qidirish...',
                              hintStyle: TextStyle(
                                fontFamily: 'Nunito',
                                color: textSecondary,
                                fontSize: 13,
                              ),
                              prefixIcon: Icon(Icons.search_rounded,
                                  color: textSecondary, size: 19),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: Icon(Icons.clear_rounded,
                                          color: textSecondary, size: 18),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        _onSearchChanged('');
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 11),
                            ),
                          ),
                        ),
                      ),

                      Divider(height: 1, color: borderColor),

                      // Date-grouped Conversation Cards
                      Expanded(
                        child: visible.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(28),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 64,
                                        height: 64,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: accent.withValues(alpha: 0.12),
                                        ),
                                        child: Icon(
                                          _searchQuery.isNotEmpty
                                              ? Icons.search_off_rounded
                                              : Icons.forum_outlined,
                                          size: 30,
                                          color: accent,
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      Text(
                                        _searchQuery.isNotEmpty
                                            ? 'Hech narsa topilmadi'
                                            : 'Hali suhbatlar yo‘q',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: 'Nunito',
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w900,
                                          color: textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        _searchQuery.isNotEmpty
                                            ? 'Boshqa kalit so‘z bilan qidirib ko‘ring.'
                                            : 'Yangi savol berib AI Ustoz bilan suhbat boshlang.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: 'Nunito',
                                          fontSize: 12.5,
                                          color: textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : ListView(
                                controller: _scrollCtrl,
                                physics: const BouncingScrollPhysics(),
                                padding:
                                    const EdgeInsets.fromLTRB(14, 8, 14, 14),
                                children: [
                                  for (final group in order)
                                    if (grouped[group]!.isNotEmpty) ...[
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            8, 10, 8, 6),
                                        child: Row(
                                          children: [
                                            if (group == 'Mahkamlangan') ...[
                                              const Icon(
                                                Icons.push_pin_rounded,
                                                size: 13,
                                                color: accent,
                                              ),
                                              const SizedBox(width: 4),
                                            ],
                                            Text(
                                              group,
                                              style: TextStyle(
                                                fontFamily: 'Nunito',
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                color: group == 'Mahkamlangan'
                                                    ? accent
                                                    : textSecondary,
                                                letterSpacing: 0.3,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      for (final conv in grouped[group]!)
                                        _buildConversationTile(
                                          conv: conv,
                                          isActive: conv.id ==
                                              widget.activeConversationId,
                                          surfaceColor: surfaceColor,
                                          borderColor: borderColor,
                                          textPrimary: textPrimary,
                                          textSecondary: textSecondary,
                                          accent: accent,
                                        ),
                                    ],
                                  if (_isLoadingMore)
                                    const Padding(
                                      padding:
                                          EdgeInsets.symmetric(vertical: 14),
                                      child: Center(
                                        child: SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2.2),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                      ),

                      // Subtle compact Footer: Clear History
                      if (_items.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                          decoration: BoxDecoration(
                            border: Border(top: BorderSide(color: borderColor)),
                          ),
                          child: Align(
                            alignment: Alignment.center,
                            child: TextButton.icon(
                              onPressed: _isBusy ? null : _confirmClearAll,
                              icon: _isBusy
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFFEF4444),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.delete_sweep_rounded,
                                      size: 17,
                                      color: Color(0xFFEF4444),
                                    ),
                              label: const Text(
                                'Tarixni tozalash',
                                style: TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFEF4444),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConversationTile({
    required AiHistoryEntry conv,
    required bool isActive,
    required Color surfaceColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color accent,
  }) {
    final topicColor = _iconColorForTopic(conv, accent);
    final relTime = _relativeTimeFor(conv);
    final previewText = conv.preview.trim().isNotEmpty
        ? conv.preview.trim()
        : 'Suhbat hali boshlanmagan';

    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: isActive
            ? accent.withValues(alpha: widget.isDark ? 0.22 : 0.10)
            : surfaceColor,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.of(context).pop();
            widget.onSelectConversation(conv.id);
          },
          child: Container(
            padding: const EdgeInsets.fromLTRB(11, 10, 4, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isActive ? accent.withValues(alpha: 0.72) : borderColor,
                width: isActive ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                // Topic Icon
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: topicColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    _iconForTopic(conv),
                    color: topicColor,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                // Title + real preview + time
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (conv.isPinned) ...[
                            Icon(Icons.push_pin_rounded,
                                size: 12, color: accent),
                            const SizedBox(width: 3),
                          ],
                          Expanded(
                            child: Text(
                              conv.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 13.5,
                                fontWeight: isActive
                                    ? FontWeight.w900
                                    : FontWeight.w800,
                                color: isActive ? accent : textPrimary,
                              ),
                            ),
                          ),
                          if (relTime.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Text(
                              relTime,
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: textSecondary.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        previewText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12,
                          color: textSecondary,
                          fontStyle: previewText == 'Suhbat hali boshlanmagan'
                              ? FontStyle.italic
                              : FontStyle.normal,
                        ),
                      ),
                    ],
                  ),
                ),
                // 3-dot Contextual Menu (Rename / Pin / Delete)
                PopupMenuButton<String>(
                  tooltip: 'Boshqa amallar',
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: textSecondary,
                    size: 19,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  color: widget.isDark
                      ? const Color(0xFF1E2342)
                      : Colors.white,
                  onSelected: (val) {
                    if (val == 'rename') {
                      _showRenameDialog(conv);
                    } else if (val == 'pin') {
                      _togglePin(conv);
                    } else if (val == 'delete') {
                      _confirmSingleDelete(conv);
                    }
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                      value: 'rename',
                      child: Row(
                        children: [
                          Icon(Icons.edit_rounded, size: 17),
                          SizedBox(width: 9),
                          Text('Nomini o‘zgartirish'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'pin',
                      child: Row(
                        children: [
                          Icon(
                            conv.isPinned
                                ? Icons.push_pin_outlined
                                : Icons.push_pin_rounded,
                            size: 17,
                          ),
                          const SizedBox(width: 9),
                          Text(
                            conv.isPinned
                                ? 'Mahkamdan yechish'
                                : 'Yuqoriga mahkamlash',
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline_rounded,
                              size: 17, color: Color(0xFFEF4444)),
                          SizedBox(width: 9),
                          Text(
                            'O‘chirish',
                            style: TextStyle(color: Color(0xFFEF4444)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
