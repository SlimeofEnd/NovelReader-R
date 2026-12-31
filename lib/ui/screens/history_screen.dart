import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/novel.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/book_cover.dart';
import '../widgets/pill_app_bar.dart';
import 'reader_screen.dart';

/// Dedicated Reading History screen with search, All/Removed pills,
/// chronological grouping (THIS WEEK / THIS MONTH / EARLIER), and restore.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _removedOnly = false;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _dateLabel(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt).inDays;
    if (diff < 7) return DateFormat('EEE').format(dt).toUpperCase();
    return DateFormat('MMM d').format(dt).toUpperCase();
  }

  String _groupFor(DateTime? dt) {
    if (dt == null) return 'EARLIER';
    final diff = DateTime.now().difference(dt).inDays;
    if (diff < 7) return 'THIS WEEK';
    if (diff < 31) return 'THIS MONTH';
    return 'EARLIER';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final palette = ReaderThemePalette.resolve(
          widget.controller.settings,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );
        final q = _query.trim().toLowerCase();
        final filtered = widget.controller.allNovels.where((n) {
          if (_removedOnly && !n.isRemoved) return false;
          if (!_removedOnly && n.lastReadAt == null && !n.isRemoved) {
            return false;
          }
          if (q.isNotEmpty) {
            final hay =
                '${n.displayTitle} ${n.author} ${n.tags.join(' ')}'.toLowerCase();
            if (!hay.contains(q)) return false;
          }
          return true;
        }).toList()
          ..sort((a, b) => (b.lastReadAt ?? DateTime(1970))
              .compareTo(a.lastReadAt ?? DateTime(1970)));

        final grouped = <String, List<Novel>>{};
        for (final n in filtered) {
          grouped.putIfAbsent(_groupFor(n.lastReadAt), () => []).add(n);
        }
        final orderedKeys = ['THIS WEEK', 'THIS MONTH', 'EARLIER']
            .where((k) => grouped.containsKey(k))
            .toList();

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PillAppBar(
                  title: 'History',
                  palette: palette,
                  trailing: PopupMenuButton<String>(
                    tooltip: 'History actions',
                    onSelected: (v) {
                      if (v == 'restore_all') {
                        widget.controller.restoreAllRemovedNovels();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Restored all removed titles.'),
                          ),
                        );
                      } else if (v == 'clear_history') {
                        widget.controller.clearHistoryTimestamps();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Cleared reading history timestamps.'),
                          ),
                        );
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'restore_all',
                        child: Text('Restore all removed'),
                      ),
                      PopupMenuItem(
                        value: 'clear_history',
                        child: Text('Clear history timestamps'),
                      ),
                    ],
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: palette.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.border),
                      ),
                      child: Icon(
                        Icons.more_horiz_rounded,
                        color: palette.text,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: 'Search history',
                          prefixIcon: const Icon(Icons.search_rounded),
                          filled: true,
                          fillColor: palette.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: palette.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: palette.border),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _filterPill('All', !_removedOnly, palette, () {
                            setState(() => _removedOnly = false);
                          }),
                          const SizedBox(width: 8),
                          _filterPill('Removed', _removedOnly, palette, () {
                            setState(() => _removedOnly = true);
                          }),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Text(
                            _removedOnly
                                ? 'No removed titles.'
                                : 'No reading history yet.',
                            style: TextStyle(color: palette.mutedText),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                          children: [
                            for (final key in orderedKeys) ...[
                              SubscreenSectionLabel(key, palette: palette),
                              for (final n in grouped[key]!)
                                _historyRow(context, n, palette),
                              const SizedBox(height: 12),
                            ],
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _filterPill(
    String label,
    bool selected,
    ReaderThemePalette palette,
    VoidCallback onTap,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? palette.accent.withValues(alpha: palette.isDark ? 0.22 : 0.2)
              : palette.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? palette.accent.withValues(alpha: 0.45)
                : palette.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected
                ? (palette.isDark ? palette.accent : palette.text)
                : palette.mutedText,
          ),
        ),
      ),
    );
  }

  Widget _historyRow(
    BuildContext context,
    Novel novel,
    ReaderThemePalette palette,
  ) {
    final chNum = novel.lastChapterIndex + 1;
    final total = novel.chapters.length;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: novel.isRemoved
          ? null
          : () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ReaderScreen(
                    controller: widget.controller,
                    novelId: novel.id,
                  ),
                ),
              ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            BookCover(
              novel: novel,
              width: 48,
              height: 62,
              showBadge: false,
              showProgress: false,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    novel.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: palette.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    novel.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.mutedText, fontSize: 12.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'CH $chNum/$total${novel.isRemoved ? " · REMOVED" : ""}',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      color: palette.mutedText,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (novel.isRemoved)
              TextButton(
                onPressed: () => widget.controller.restoreNovel(novel.id),
                child: const Text('Restore'),
              )
            else if (novel.lastReadAt != null)
              Text(
                _dateLabel(novel.lastReadAt!),
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: palette.mutedText,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
