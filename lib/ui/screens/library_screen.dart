import 'package:flutter/material.dart';

import '../../models/novel.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/book_cover.dart';
import 'novel_detail_screen.dart';
import 'reader_screen.dart';

enum ShelfFilter {
  all('All'),
  webNovels('Web Novels'),
  books('Books'),
  series('Series'),
  reading('Reading'),
  completed('Completed'),
  uncategorized('Uncategorized');

  const ShelfFilter(this.label);
  final String label;
}

enum ShelfSort {
  custom('Manual Order'),
  recent('Recent'),
  title('Title'),
  progress('Progress');

  const ShelfSort(this.label);
  final String label;
}

enum ShelfViewMode { grid, list, compact }

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  ShelfFilter _filter = ShelfFilter.all;
  ShelfSort _sort = ShelfSort.custom;
  ShelfViewMode _viewMode = ShelfViewMode.grid;
  String? _categoryFilter;
  String _query = '';
  bool _searching = false;
  bool _multiSelect = false;
  final Set<String> _selectedIds = {};
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _categoryFilter = widget.controller.settings.startupCategoryId;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_ShelfEntry> _buildShelfEntries() {
    final c = widget.controller;
    final hiddenCatIds =
        c.categories.where((cat) => cat.isHidden).map((cat) => cat.id).toSet();
    final q = _query.trim().toLowerCase();

    var items = c.activeNovels.where((n) {
      if (_categoryFilter == null &&
          n.categoryId != null &&
          hiddenCatIds.contains(n.categoryId)) {
        return false;
      }
      if (_categoryFilter != null && n.categoryId != _categoryFilter) {
        return false;
      }
      switch (_filter) {
        case ShelfFilter.all:
          break;
        case ShelfFilter.webNovels:
          if (n.sourceKind != SourceKind.webNovel) return false;
        case ShelfFilter.books:
          if (n.sourceKind == SourceKind.webNovel) return false;
        case ShelfFilter.series:
          if (n.seriesId == null) return false;
        case ShelfFilter.reading:
          if (n.status != ReadingStatus.reading) return false;
        case ShelfFilter.completed:
          if (n.status != ReadingStatus.completed) return false;
        case ShelfFilter.uncategorized:
          if (n.categoryId != null) return false;
      }
      if (q.isNotEmpty) {
        final inMeta = n.title.toLowerCase().contains(q) ||
            n.author.toLowerCase().contains(q) ||
            n.tags.any((t) => t.toLowerCase().contains(q)) ||
            (n.translatedTitle?.toLowerCase().contains(q) ?? false);
        final inChapters = n.chapters.any(
          (ch) =>
              ch.title.toLowerCase().contains(q) ||
              ch.paragraphs.any((p) => p.toLowerCase().contains(q)),
        );
        if (!inMeta && !inChapters) return false;
      }
      return true;
    }).toList();

    switch (_sort) {
      case ShelfSort.custom:
        items.sort((a, b) => a.customOrder.compareTo(b.customOrder));
      case ShelfSort.recent:
        items.sort(
          (a, b) => (b.lastReadAt ?? DateTime(1970))
              .compareTo(a.lastReadAt ?? DateTime(1970)),
        );
      case ShelfSort.title:
        items.sort((a, b) =>
            a.displayTitle.toLowerCase().compareTo(b.displayTitle.toLowerCase()));
      case ShelfSort.progress:
        items.sort((a, b) => b.progress.compareTo(a.progress));
    }

    if (q.isNotEmpty) {
      return items.map((n) => _ShelfEntry(primary: n, volumes: [n])).toList();
    }

    final seriesBuckets = <String, List<Novel>>{};
    final entries = <_ShelfEntry>[];
    for (final n in items) {
      final sid = n.seriesId;
      if (sid == null) {
        entries.add(_ShelfEntry(primary: n, volumes: [n]));
      } else {
        seriesBuckets.putIfAbsent(sid, () => []).add(n);
      }
    }
    for (final group in seriesBuckets.values) {
      group.sort((a, b) => a.volumeNumber.compareTo(b.volumeNumber));
      entries.add(_ShelfEntry(primary: group.first, volumes: group));
    }
    if (_sort == ShelfSort.custom) {
      entries.sort(
        (a, b) => a.primary.customOrder.compareTo(b.primary.customOrder),
      );
    }
    return entries;
  }

  void _openNovel(Novel novel) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NovelDetailScreen(
          controller: widget.controller,
          novelId: novel.id,
        ),
      ),
    );
  }

  void _openReader(Novel novel) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(
          controller: widget.controller,
          novelId: novel.id,
        ),
      ),
    );
  }

  void _showSeriesSheet(List<Novel> volumes) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                volumes.first.seriesTitle ?? 'Series Volumes',
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              for (final vol in volumes)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: BookCover(
                    novel: vol,
                    width: 42,
                    height: 60,
                    showBadge: false,
                  ),
                  title: Text('Vol. ${vol.volumeNumber} · ${vol.displayTitle}'),
                  subtitle: Text(
                    '${vol.chapters.length} chapters · ${(vol.progress * 100).round()}%',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openNovel(vol);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNotificationsSheet() {
    final updates =
        widget.controller.activeNovels.where((n) => n.hasNewChapters).toList();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Chapter updates',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      final added = widget.controller.checkAllWebUpdates();
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            added > 0
                                ? 'Found $added new chapter(s).'
                                : 'All web novels are up to date.',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.refresh, size: 17),
                    label: const Text('Check all'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (updates.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Text('No unread chapter alerts. Tap "Check all" to fetch updates.'),
                )
              else
                for (final n in updates)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.fiber_new_rounded),
                    title: Text(n.displayTitle),
                    subtitle: Text('${n.chapters.length} chapters available'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _openNovel(n);
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }

  void _showHistorySheet() {
    final removed = widget.controller.removedNovels;
    final all = widget.controller.allNovels
        .where((n) => n.lastReadAt != null || n.isRemoved)
        .toList()
      ..sort((a, b) => (b.lastReadAt ?? DateTime(1970))
          .compareTo(a.lastReadAt ?? DateTime(1970)));

    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reading History (${removed.length} removed)',
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              if (all.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No reading history yet.'),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: all.length,
                    itemBuilder: (_, i) {
                      final n = all[i];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(n.displayTitle),
                        subtitle: Text(
                          'Ch. ${n.lastChapterIndex + 1}/${n.chapters.length}'
                          '${n.isRemoved ? " · Removed" : ""}',
                        ),
                        trailing: n.isRemoved
                            ? TextButton(
                                onPressed: () {
                                  widget.controller.restoreNovel(n.id);
                                  Navigator.pop(ctx);
                                },
                                child: const Text('Restore'),
                              )
                            : const Icon(Icons.open_in_new, size: 18),
                        onTap: n.isRemoved
                            ? null
                            : () {
                                Navigator.pop(ctx);
                                _openReader(n);
                              },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showArrangeSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final items = widget.controller.activeNovels;
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.65,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Arrange shelf',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Drag titles into your preferred manual order.',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ReorderableListView.builder(
                      itemCount: items.length,
                      onReorderItem: (oldIndex, newIndex) {
                        widget.controller.reorderNovels(
                          oldIndex,
                          newIndex > oldIndex ? newIndex + 1 : newIndex,
                        );
                        setSheetState(() {});
                      },
                      itemBuilder: (_, i) {
                        final n = items[i];
                        return ListTile(
                          key: ValueKey(n.id),
                          leading: const Icon(Icons.drag_handle),
                          title: Text(n.displayTitle),
                          subtitle: Text(n.author),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showCategoryAssignDialog(Iterable<String> novelIds) {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Assign category'),
        children: [
          SimpleDialogOption(
            onPressed: () {
              widget.controller.assignCategory(novelIds, null);
              setState(() {
                _multiSelect = false;
                _selectedIds.clear();
              });
              Navigator.pop(ctx);
            },
            child: const Text('Uncategorized'),
          ),
          for (final cat in widget.controller.categories)
            SimpleDialogOption(
              onPressed: () {
                widget.controller.assignCategory(novelIds, cat.id);
                setState(() {
                  _multiSelect = false;
                  _selectedIds.clear();
                });
                Navigator.pop(ctx);
              },
              child: Text(cat.name),
            ),
        ],
      ),
    );
  }

  Widget _circleAction({
    required IconData icon,
    required ReaderThemePalette palette,
    required VoidCallback onTap,
    required String tooltip,
    bool active = false,
    String? badgeText,
  }) {
    return Semantics(
      label: tooltip,
      button: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.surface,
                border: Border.all(
                  color: active ? palette.accent : palette.border,
                ),
              ),
              child: Icon(
                icon,
                size: 20,
                color: active ? palette.accent : palette.text,
              ),
            ),
          ),
          if (badgeText != null)
            Positioned(
              top: -4,
              right: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: palette.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    color: palette.accent.computeLuminance() > 0.35
                        ? const Color(0xFF1A1510)
                        : Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _shelfToolIcon({
    required IconData icon,
    required String tooltip,
    required ReaderThemePalette palette,
    required VoidCallback onTap,
    bool active = false,
  }) =>
      IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        padding: const EdgeInsets.all(5),
        style: IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          minimumSize: const Size(30, 30),
          backgroundColor: active
              ? palette.accent.withValues(alpha: 0.22)
              : palette.surface,
          side: BorderSide(color: active ? palette.accent : palette.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        icon: Icon(
          icon,
          size: 16,
          color: active ? palette.accent : palette.mutedText,
        ),
        onPressed: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final palette = ReaderThemePalette.resolve(
      c.settings,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );
    final entries = _buildShelfEntries();
    final recent = c.mostRecentNovel;
    final updatesCount = c.unreadUpdatesCount;

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Reference-style Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 18, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top circular utility row (Lamp, Search, Notifications)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (c.settings.showReadingLamp) ...[
                          _circleAction(
                            icon: c.isLampLitToday
                                ? Icons.light_mode_rounded
                                : Icons.light_mode_outlined,
                            tooltip: c.isLampLitToday
                                ? 'Lamp lit today'
                                : 'Light daily reading lamp',
                            palette: palette,
                            active: c.isLampLitToday,
                            onTap: () {
                              c.lightReadingLamp();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Daily reading lamp lit.'),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 8),
                        ],
                        _circleAction(
                          icon: _searching ? Icons.close : Icons.search_rounded,
                          tooltip: 'Search library',
                          palette: palette,
                          active: _searching,
                          onTap: () {
                            setState(() {
                              _searching = !_searching;
                              if (!_searching) {
                                _query = '';
                                _searchController.clear();
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        _circleAction(
                          icon: Icons.notifications_none_rounded,
                          tooltip: 'Chapter updates',
                          palette: palette,
                          badgeText: updatesCount > 0 ? '$updatesCount' : null,
                          onTap: _showNotificationsSheet,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Sub-header row: Library · N titles + History/Sort
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Library · ${c.activeNovels.length} titles',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontFamily: 'monospace',
                              fontSize: 12,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        _shelfToolIcon(
                          icon: Icons.history_rounded,
                          tooltip: 'Reading history',
                          palette: palette,
                          onTap: _showHistorySheet,
                        ),
                        const SizedBox(width: 6),
                        PopupMenuButton<ShelfSort>(
                          tooltip: 'Sort shelf',
                          onSelected: (v) => setState(() => _sort = v),
                          itemBuilder: (_) => [
                            for (final s in ShelfSort.values)
                              PopupMenuItem(value: s, child: Text(s.label)),
                          ],
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: palette.border),
                            ),
                            child: Icon(
                              Icons.sort_rounded,
                              size: 16,
                              color: palette.mutedText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    // "Continue reading" serif + italic accent title
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Continue ',
                          style: TextStyle(
                            color: palette.text,
                            fontFamily: 'serif',
                            fontFamilyFallback: const [
                              'Liberation Serif',
                              'DejaVu Serif',
                              'Noto Serif',
                              'Georgia',
                              'Times New Roman',
                            ],
                            fontSize: 33,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          'reading',
                          style: TextStyle(
                            color: palette.accent,
                            fontFamily: 'serif',
                            fontFamilyFallback: const [
                              'Liberation Serif',
                              'DejaVu Serif',
                              'Noto Serif',
                              'Georgia',
                              'Times New Roman',
                            ],
                            fontSize: 33,
                            fontWeight: FontWeight.w500,
                            fontStyle: FontStyle.italic,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                    if (_searching)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: TextField(
                          controller: _searchController,
                          autofocus: true,
                          onChanged: (v) => setState(() => _query = v),
                          decoration: InputDecoration(
                            hintText: 'Search titles, authors, tags, or chapter text...',
                            prefixIcon: const Icon(Icons.search),
                            filled: true,
                            fillColor: palette.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            isDense: true,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Source switcher icon + All pill + Category count pills with warm dot
            SliverToBoxAdapter(
              child: SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    PopupMenuButton<ShelfFilter>(
                      tooltip: 'Filter by type',
                      onSelected: (f) => setState(() {
                        _filter = f;
                        _categoryFilter = null;
                      }),
                      itemBuilder: (_) => [
                        for (final f in ShelfFilter.values)
                          PopupMenuItem(
                            value: f,
                            child: Row(
                              children: [
                                if (_filter == f && _categoryFilter == null)
                                  Icon(Icons.check, size: 16, color: palette.accent)
                                else
                                  const SizedBox(width: 16),
                                const SizedBox(width: 8),
                                Text(f.label),
                              ],
                            ),
                          ),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.auto_stories_outlined,
                                size: 16, color: palette.text),
                            const SizedBox(width: 2),
                            Icon(Icons.unfold_more,
                                size: 14, color: palette.mutedText),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(width: 1, height: 22, color: palette.border, margin: const EdgeInsets.symmetric(vertical: 9)),
                    const SizedBox(width: 8),
                    _categoryPill(
                      label: 'All',
                      selected: _categoryFilter == null && _filter == ShelfFilter.all,
                      palette: palette,
                      onTap: () => setState(() {
                        _categoryFilter = null;
                        _filter = ShelfFilter.all;
                      }),
                    ),
                    if (_filter != ShelfFilter.all && _categoryFilter == null) ...[
                      const SizedBox(width: 8),
                      _categoryPill(
                        label: _filter.label,
                        selected: true,
                        palette: palette,
                        dot: true,
                        onTap: () => setState(() => _filter = ShelfFilter.all),
                      ),
                    ],
                    for (final cat in c.categories.where((x) => !x.isHidden)) ...[
                      const SizedBox(width: 8),
                      _categoryPill(
                        label: cat.name,
                        count: c.activeNovels
                            .where((n) => n.categoryId == cat.id)
                            .length,
                        dot: true,
                        selected: _categoryFilter == cat.id,
                        palette: palette,
                        onTap: () => setState(() {
                          _categoryFilter =
                              _categoryFilter == cat.id ? null : cat.id;
                        }),
                      ),
                    ],
                    const SizedBox(width: 8),
                    _categoryPill(
                      label: 'Books',
                      count: c.activeNovels
                          .where((n) => n.sourceKind != SourceKind.webNovel)
                          .length,
                      selected: _filter == ShelfFilter.books && _categoryFilter == null,
                      palette: palette,
                      onTap: () => setState(() {
                        _categoryFilter = null;
                        _filter = _filter == ShelfFilter.books
                            ? ShelfFilter.all
                            : ShelfFilter.books;
                      }),
                    ),
                  ],
                ),
              ),
            ),

            // Multi-select batch toolbar
            if (_multiSelect)
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.accent),
                  ),
                  child: Row(
                    children: [
                      Text('${_selectedIds.length} selected'),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: _selectedIds.isEmpty
                            ? null
                            : () => _showCategoryAssignDialog(_selectedIds),
                        icon: const Icon(Icons.folder_outlined, size: 18),
                        label: const Text('Category'),
                      ),
                      TextButton.icon(
                        onPressed: _selectedIds.isEmpty
                            ? null
                            : () {
                                c.batchRemoveNovels(_selectedIds);
                                setState(() {
                                  _multiSelect = false;
                                  _selectedIds.clear();
                                });
                              },
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Remove'),
                      ),
                    ],
                  ),
                ),
              ),

            // Featured "PICKING UP WHERE YOU LEFT OFF" hero card
            if (recent != null && !_searching)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _openReader(recent),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: palette.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PICKING UP WHERE YOU LEFT OFF',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              BookCover(
                                novel: recent,
                                width: 88,
                                height: 128,
                                showProgress: false,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'CH ${recent.lastChapterIndex + 1} / ${recent.chapters.length}',
                                      style: TextStyle(
                                        color: palette.accent,
                                        fontFamily: 'monospace',
                                        fontSize: 11.5,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      recent.displayTitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'serif',
                                        fontSize: 20,
                                        fontWeight: FontWeight.w500,
                                        height: 1.18,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      recent.author,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: palette.mutedText,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(4),
                                            child: LinearProgressIndicator(
                                              value: recent.progress,
                                              minHeight: 3.5,
                                              backgroundColor: palette.border,
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                palette.accent,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${(recent.progress * 100).round()}%',
                                          style: TextStyle(
                                            color: palette.mutedText,
                                            fontFamily: 'monospace',
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton.icon(
                                      onPressed: () => _openReader(recent),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: palette.accent,
                                        foregroundColor:
                                            palette.accent.computeLuminance() >
                                                    0.35
                                                ? const Color(0xFF1A1510)
                                                : Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 9,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Resume reading'),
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
              ),

            // "YOUR SHELF" toolbar row + 3-way view mode toggle
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Row(
                  children: [
                    Text(
                      'YOUR SHELF',
                      style: TextStyle(
                        color: palette.mutedText,
                        fontFamily: 'monospace',
                        fontSize: 11,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const Spacer(),
                    _shelfToolIcon(
                      icon: Icons.casino_outlined,
                      tooltip: 'Pick for me',
                      palette: palette,
                      onTap: () {
                        final picked = c.pickRandomNovel();
                        if (picked != null) _openNovel(picked);
                      },
                    ),
                    const SizedBox(width: 5),
                    _shelfToolIcon(
                      icon: Icons.open_with_rounded,
                      tooltip: 'Arrange shelf order',
                      palette: palette,
                      onTap: _showArrangeSheet,
                    ),
                    const SizedBox(width: 5),
                    _shelfToolIcon(
                      icon: Icons.checklist_rounded,
                      tooltip: 'Select multiple',
                      palette: palette,
                      active: _multiSelect,
                      onTap: () => setState(() {
                        _multiSelect = !_multiSelect;
                        _selectedIds.clear();
                      }),
                    ),
                    const SizedBox(width: 5),
                    _shelfToolIcon(
                      icon: Icons.auto_awesome_mosaic_outlined,
                      tooltip: 'Find series',
                      palette: palette,
                      onTap: () {
                        final grouped = c.autoDetectSeries();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              grouped == 0
                                  ? 'No new multi-volume patterns found.'
                                  : 'Grouped $grouped books into series.',
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    // 3-way segmented view switcher (Grid / List / Compact)
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _viewBtn(ShelfViewMode.grid, Icons.grid_view_rounded, palette),
                          _viewBtn(ShelfViewMode.list, Icons.view_list_rounded, palette),
                          _viewBtn(ShelfViewMode.compact, Icons.view_headline_rounded, palette),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Shelf Content
            if (entries.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                    child: Text(
                      'No matching titles on this shelf.\nTap + to import a link, EPUB, or TXT.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            else if (_viewMode == ShelfViewMode.grid)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 170),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 148,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.57,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) =>
                        _gridTile(entries[index], palette),
                    childCount: entries.length,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 170),
                sliver: SliverList.builder(
                  itemCount: entries.length,
                  itemBuilder: (_, i) => _listTile(entries[i], palette),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _categoryPill({
    required String label,
    int? count,
    bool dot = false,
    required bool selected,
    required ReaderThemePalette palette,
    required VoidCallback onTap,
  }) =>
      InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? palette.accent.withValues(alpha: palette.isDark ? 0.16 : 0.2)
                : palette.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? palette.accent : palette.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dot) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: palette.accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? (palette.isDark ? palette.accent : palette.text)
                      : palette.text,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: TextStyle(
                    color: palette.mutedText,
                    fontFamily: 'monospace',
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ),
      );

  Widget _viewBtn(
    ShelfViewMode mode,
    IconData icon,
    ReaderThemePalette palette,
  ) {
    final selected = _viewMode == mode;
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: () => setState(() => _viewMode = mode),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: selected ? palette.surfaceElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(
          icon,
          size: 16,
          color: selected ? palette.text : palette.mutedText,
        ),
      ),
    );
  }

  Widget _gridTile(_ShelfEntry entry, ReaderThemePalette palette) {
    final novel = entry.primary;
    final isSelected = _selectedIds.contains(novel.id);
    final unread = (novel.chapters.length - novel.readChaptersCount).clamp(0, 999);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onLongPress: () => setState(() {
        _multiSelect = true;
        _selectedIds.add(novel.id);
      }),
      onTap: () {
        if (_multiSelect) {
          setState(() {
            if (isSelected) {
              _selectedIds.remove(novel.id);
            } else {
              _selectedIds.add(novel.id);
            }
          });
        } else if (entry.volumes.length > 1) {
          _showSeriesSheet(entry.volumes);
        } else {
          _openNovel(novel);
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: BookCover(
                    novel: novel,
                    width: 124,
                    height: 178,
                    seriesCount: entry.volumes.length,
                    showBadge: !(unread > 0 &&
                            novel.sourceKind == SourceKind.webNovel) &&
                        novel.status != ReadingStatus.completed &&
                        (entry.volumes.length > 1 ||
                            novel.sourceFormat != 'WEB'),
                  ),
                ),
                // Top-right unread amber badge matching reference screenshot
                if (unread > 0 && novel.sourceKind == SourceKind.webNovel)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: palette.accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$unread',
                        style: TextStyle(
                          color: palette.accent.computeLuminance() > 0.35
                              ? const Color(0xFF1A1510)
                              : Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  )
                else if (novel.status == ReadingStatus.completed)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Full',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                if (_multiSelect)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Icon(
                      isSelected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: palette.accent,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            entry.volumes.length > 1
                ? (novel.seriesTitle ?? novel.displayTitle)
                : novel.displayTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textDirection: novel.rtl ? TextDirection.rtl : TextDirection.ltr,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.18,
            ),
          ),
          Text(
            entry.volumes.length > 1
                ? '${entry.volumes.length} volumes'
                : '${novel.lastChapterIndex + 1}/${novel.chapters.length}',
            style: TextStyle(
              color: palette.mutedText,
              fontFamily: 'monospace',
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _listTile(_ShelfEntry entry, ReaderThemePalette palette) {
    final novel = entry.primary;
    final compact = _viewMode == ShelfViewMode.compact;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        dense: compact,
        leading: compact
            ? null
            : BookCover(
                novel: novel,
                width: 40,
                height: 56,
                showBadge: false,
                showProgress: false,
              ),
        title: Text(
          entry.volumes.length > 1
              ? '${novel.seriesTitle ?? novel.displayTitle} (${entry.volumes.length} vol)'
              : novel.displayTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${novel.author} · Ch. ${novel.lastChapterIndex + 1}/${novel.chapters.length} · ${(novel.progress * 100).round()}%',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => entry.volumes.length > 1
            ? _showSeriesSheet(entry.volumes)
            : _openNovel(novel),
      ),
    );
  }
}

class _ShelfEntry {
  const _ShelfEntry({required this.primary, required this.volumes});
  final Novel primary;
  final List<Novel> volumes;
}
