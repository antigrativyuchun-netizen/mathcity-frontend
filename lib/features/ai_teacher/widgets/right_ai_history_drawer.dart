import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';

class AiHistoryEntry {
  final String id;
  final String title;
  final String preview;
  final int messageCount;
  final String updatedAt;

  const AiHistoryEntry({
    required this.id,
    required this.title,
    required this.preview,
    required this.messageCount,
    required this.updatedAt,
  });

  factory AiHistoryEntry.fromJson(Map<String, dynamic> json) {
    return AiHistoryEntry(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Yangi suhbat').toString(),
      preview: (json['preview'] ?? '').toString(),
      messageCount: (json['messageCount'] as num?)?.toInt() ?? 0,
      updatedAt: (json['updatedAt'] ?? '').toString(),
    );
  }
}

/// Opens the modern right-hand slide-over AI conversation history drawer with
/// blur backdrop, swipe-to-dismiss, date grouping, search, and batch deletion.
Future<void> showRightAiHistoryDrawer({
  required BuildContext context,
  required List<AiHistoryEntry> conversations,
  required String? activeConversationId,
  required bool isDark,
  required void Function(String conversationId) onSelectConversation,
  required VoidCallback onNewConversation,
  required Future<bool> Function(List<String> ids) onDeleteConversations,
  Future<List<AiHistoryEntry>> Function(String query, int offset)? onFetchPage,
  bool hasMore = false,
}) {
  final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Suhbatlar tarixi',
    barrierColor: Colors.black.withValues(alpha: 0.42),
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
              filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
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
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};
  bool _isDeleting = false;
  bool _isLoadingMore = false;
  late bool _hasMore;
  Timer? _searchDebounce;
  double _dragDeltaX = 0;

  @override
  void initState() {
    super.initState();
    _items = List<AiHistoryEntry>.from(widget.initialConversations);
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
    _searchDebounce = Timer(const Duration(milliseconds: 280), () async {
      if (!mounted) return;
      try {
        final res = await widget.onFetchPage!(_searchQuery, 0);
        if (mounted) {
          setState(() {
            _items = res;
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
    final parsed = DateTime.tryParse(entry.updatedAt)?.toUtc();
    if (parsed == null) return 'Oldinroq';
    // Tashkent UTC+5 boundary calculation
    final nowTash = DateTime.now().toUtc().add(const Duration(hours: 5));
    final itemTash = parsed.add(const Duration(hours: 5));
    final nowDay = DateTime.utc(nowTash.year, nowTash.month, nowTash.day);
    final itemDay = DateTime.utc(itemTash.year, itemTash.month, itemTash.day);
    final diffDays = nowDay.difference(itemDay).inDays;
    if (diffDays <= 0) return 'Bugun';
    if (diffDays == 1) return 'Kecha';
    if (diffDays <= 7) return 'Shu hafta';
    return 'Oldinroq';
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
            fontWeight: FontWeight.w800,
            color: widget.isDark ? Colors.white : const Color(0xFF141838),
          ),
        ),
        content: Text(
          '“${conv.title}” suhbati o‘chiriladi.',
          style: TextStyle(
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
    await _runDelete([conv.id]);
  }

  Future<void> _confirmBatchDelete() async {
    final count = _selectedIds.length;
    if (count == 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.isDark ? const Color(0xFF171C36) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'Suhbatlarni o‘chirish',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: widget.isDark ? Colors.white : const Color(0xFF141838),
          ),
        ),
        content: Text(
          '$count ta suhbat o‘chiriladi. Bu amalni qaytarib bo‘lmaydi.',
          style: TextStyle(
            color: widget.isDark
                ? Colors.white.withValues(alpha: 0.78)
                : const Color(0xFF5C6286),
            height: 1.4,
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
    await _runDelete(_selectedIds.toList());
  }

  Future<void> _runDelete(List<String> ids) async {
    if (ids.isEmpty) return;
    setState(() => _isDeleting = true);
    final ok = await widget.onDeleteConversations(ids);
    if (!mounted) return;
    setState(() {
      _isDeleting = false;
      if (ok) {
        final idSet = ids.toSet();
        _items.removeWhere((e) => idSet.contains(e.id));
        _selectedIds.removeAll(idSet);
        if (_items.isEmpty || _selectedIds.isEmpty) {
          _selectionMode = false;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screenW = media.size.width;
    final isWide = screenW >= 600;
    final drawerWidth = isWide
        ? 400.0
        : (screenW * 0.88).clamp(280.0, 400.0);

    final bgColor = widget.isDark ? const Color(0xFF12162B) : Colors.white;
    final surfaceColor =
        widget.isDark ? const Color(0xFF1B213D) : const Color(0xFFF5F6FC);
    final borderColor =
        widget.isDark ? const Color(0xFF2B3258) : const Color(0xFFE6E9F6);
    final textPrimary =
        widget.isDark ? const Color(0xFFEEF0FF) : const Color(0xFF141838);
    final textSecondary =
        widget.isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const accent = Color(0xFF5B4CF0);

    final visible = _filteredItems;
    final grouped = <String, List<AiHistoryEntry>>{};
    const order = ['Bugun', 'Kecha', 'Shu hafta', 'Oldinroq'];
    for (final k in order) {
      grouped[k] = [];
    }
    for (final item in visible) {
      grouped[_dateGroupFor(item)]!.add(item);
    }

    final allVisibleIds = visible.map((e) => e.id).toSet();
    final allSelected =
        allVisibleIds.isNotEmpty && _selectedIds.containsAll(allVisibleIds);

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
        child: Material(
          color: bgColor,
          elevation: 24,
          borderRadius: const BorderRadius.horizontal(left: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: drawerWidth,
            height: double.infinity,
            child: SafeArea(
              child: Column(
                children: [
                  // Drawer Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 12, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(11),
                            color: accent.withValues(alpha: 0.14),
                          ),
                          child: const Icon(
                            Icons.history_rounded,
                            color: accent,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _selectionMode
                                ? '${_selectedIds.length} ta tanlandi'
                                : 'Suhbatlar tarixi',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Yangi suhbat',
                          constraints: const BoxConstraints(
                              minWidth: 44, minHeight: 44),
                          icon: const Icon(Icons.add_rounded,
                              color: accent, size: 24),
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onNewConversation();
                          },
                        ),
                        IconButton(
                          tooltip: 'Yopish',
                          constraints: const BoxConstraints(
                              minWidth: 44, minHeight: 44),
                          icon: Icon(Icons.close_rounded,
                              color: textSecondary, size: 22),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),

                  // Search Field
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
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
                          fontSize: 13.5,
                          color: textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Suhbatlardan qidirish...',
                          hintStyle:
                              TextStyle(color: textSecondary, fontSize: 13),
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

                  // Scrollable Date-Grouped List
                  Expanded(
                    child: visible.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.forum_outlined,
                                    size: 46,
                                    color: textSecondary.withValues(alpha: 0.5),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Hali suhbatlar yo‘q',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Yangi savol berib AI Ustoz bilan suhbat boshlang.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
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
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
                            children: [
                              for (final group in order)
                                if (grouped[group]!.isNotEmpty) ...[
                                  Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(6, 8, 6, 6),
                                    child: Text(
                                      group,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: textSecondary,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                  for (final conv in grouped[group]!)
                                    _buildConversationTile(
                                      conv: conv,
                                      isActive:
                                          conv.id == widget.activeConversationId,
                                      isChecked:
                                          _selectedIds.contains(conv.id),
                                      surfaceColor: surfaceColor,
                                      borderColor: borderColor,
                                      textPrimary: textPrimary,
                                      textSecondary: textSecondary,
                                      accent: accent,
                                    ),
                                ],
                              if (_isLoadingMore)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 14),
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

                  // Bottom Footer Controls (Tarixni tozalash OR Selection Mode Bar)
                  if (_items.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        border: Border(top: BorderSide(color: borderColor)),
                      ),
                      child: _selectionMode
                          ? Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              runSpacing: 8,
                              children: [
                                SizedBox(
                                  height: 44,
                                  child: TextButton(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10),
                                    ),
                                    onPressed: _isDeleting
                                        ? null
                                        : () {
                                            setState(() {
                                              if (allSelected) {
                                                _selectedIds
                                                    .removeAll(allVisibleIds);
                                              } else {
                                                _selectedIds
                                                    .addAll(allVisibleIds);
                                              }
                                            });
                                          },
                                    child: Text(
                                      allSelected ? 'Yechish' : 'Hammasi',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: 44,
                                  child: TextButton(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10),
                                    ),
                                    onPressed: _isDeleting
                                        ? null
                                        : () => setState(() {
                                              _selectionMode = false;
                                              _selectedIds.clear();
                                            }),
                                    child: Text(
                                      'Bekor qilish',
                                      style: TextStyle(color: textSecondary),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: 44,
                                  child: ElevatedButton(
                                    onPressed: (_selectedIds.isEmpty ||
                                            _isDeleting)
                                        ? null
                                        : _confirmBatchDelete,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          const Color(0xFFEF4444),
                                      foregroundColor: Colors.white,
                                      disabledBackgroundColor:
                                          const Color(0xFFEF4444)
                                              .withValues(alpha: 0.35),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(13),
                                      ),
                                    ),
                                    child: _isDeleting
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child:
                                                CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Text(
                                            'Tozalash (${_selectedIds.length})',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            )
                          : SizedBox(
                              width: double.infinity,
                              height: 44,
                              child: OutlinedButton.icon(
                                onPressed: () => setState(() {
                                  _selectionMode = true;
                                  _selectedIds.clear();
                                }),
                                icon: const Icon(Icons.delete_sweep_rounded,
                                    color: Color(0xFFEF4444), size: 19),
                                label: const Text(
                                  'Tarixni tozalash',
                                  style: TextStyle(
                                    color: Color(0xFFEF4444),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: const Color(0xFFEF4444)
                                        .withValues(alpha: 0.4),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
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
    );
  }

  Widget _buildConversationTile({
    required AiHistoryEntry conv,
    required bool isActive,
    required bool isChecked,
    required Color surfaceColor,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required Color accent,
  }) {
    final cardBorder = _selectionMode && isChecked
        ? accent
        : (isActive ? accent : borderColor);
    final cardBg = (_selectionMode && isChecked) || isActive
        ? accent.withValues(alpha: widget.isDark ? 0.2 : 0.09)
        : surfaceColor;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            if (_selectionMode) {
              setState(() {
                if (isChecked) {
                  _selectedIds.remove(conv.id);
                } else {
                  _selectedIds.add(conv.id);
                }
              });
            } else {
              Navigator.of(context).pop();
              widget.onSelectConversation(conv.id);
            }
          },
          onLongPress: () {
            if (!_selectionMode) {
              setState(() {
                _selectionMode = true;
                _selectedIds.add(conv.id);
              });
            }
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 58),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: cardBorder,
                width: isActive || (_selectionMode && isChecked) ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                if (_selectionMode)
                  AnimatedContainer(
                    duration: widget.reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    width: 24,
                    height: 24,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      color: isChecked ? accent : Colors.transparent,
                      border: Border.all(
                        color: isChecked ? accent : textSecondary,
                        width: 1.8,
                      ),
                    ),
                    child: isChecked
                        ? const Icon(Icons.check_rounded,
                            color: Colors.white, size: 16)
                        : null,
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: isActive ? accent : textSecondary,
                      size: 19,
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        conv.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              isActive ? FontWeight.w800 : FontWeight.w700,
                          color: isActive ? accent : textPrimary,
                        ),
                      ),
                      if (conv.preview.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          conv.preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!_selectionMode)
                  IconButton(
                    tooltip: 'O‘chirish',
                    constraints:
                        const BoxConstraints(minWidth: 44, minHeight: 44),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFFEF4444),
                      size: 19,
                    ),
                    onPressed: _isDeleting
                        ? null
                        : () => _confirmSingleDelete(conv),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
