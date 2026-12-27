// Keep compatibility with Flutter versions that predate material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'catalog.dart';
import 'picker.dart';

/// Keep one instance per eligible profile session. Clear it before any change
/// of account or eligibility and dispose it with the owner of the session.
class HududSession extends ChangeNotifier {
  HududChoice? _choice;
  int _generation = 0;
  bool _editing = false;
  bool _disposed = false;
  HududChoice? get choice => _choice;

  Future<void> edit(BuildContext context, {bool allowCustomName = true}) async {
    if (_disposed || _editing) return;
    final generation = _generation;
    _editing = true;
    try {
      final result = await showHududPicker(context,
          initial: _choice, allowCustomName: allowCustomName);
      if (_disposed ||
          generation != _generation ||
          !context.mounted ||
          result == null) return;
      _choice = result;
      notifyListeners();
    } finally {
      _editing = false;
    }
  }

  /// Also invalidates results from an already-open route.
  void clear() {
    if (_disposed) return;
    _generation++;
    if (_choice == null) return;
    _choice = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _choice = null;
    super.dispose();
  }
}

/// Optional, in-memory profile control. The host controls who can open it.
class HududProfileTile extends StatelessWidget {
  const HududProfileTile(
      {super.key, required this.session, this.allowCustomName = true});
  final HududSession session;
  final bool allowCustomName;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: session,
      builder: (ctx, _) {
        final value = session.choice;
        const purple = Color(0xff6843e9);
        final theme = Theme.of(ctx);
        final foreground = theme.colorScheme.onSurface;
        return Material(
            color: theme.colorScheme.surface,
            shape: RoundedRectangleBorder(
                side: BorderSide(color: theme.colorScheme.outlineVariant),
                borderRadius: BorderRadius.circular(20)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                key: const ValueKey('open'),
                onTap: () =>
                    session.edit(ctx, allowCustomName: allowCustomName),
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 16, 10, 16),
                    child: Row(children: [
                      Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                              color: const Color(0xffeee9ff),
                              borderRadius: BorderRadius.circular(14)),
                          child: const Icon(Icons.map_rounded, color: purple)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text('Hududim',
                                style: theme.textTheme.titleMedium?.copyWith(
                                    color: foreground,
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text(value?.label ?? 'O‘zbekiston · Ixtiyoriy',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant)),
                            const SizedBox(height: 5),
                            Text(
                                value == null
                                    ? 'Hududni tanlash'
                                    : 'O‘zgartirish',
                                style: theme.textTheme.labelLarge?.copyWith(
                                    color: theme.brightness == Brightness.light
                                        ? purple
                                        : const Color(0xffcfc2ff))),
                          ])),
                      if (value == null)
                        Icon(Icons.chevron_right_rounded, color: foreground)
                      else
                        IconButton(
                            tooltip: 'Tanlovni o‘chirish',
                            onPressed: session.clear,
                            icon: const Icon(Icons.delete_outline_rounded)),
                    ]))));
      });
}
