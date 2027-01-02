import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/novel.dart';
import '../../services/epub_exporter.dart';
import '../../services/gamification_service.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/book_cover.dart';
import '../widgets/category_picker_sheet.dart';
import '../widgets/import_sheet.dart';
import '../widgets/public_domain_sheet.dart';
import 'comic_reader_screen.dart';
import 'history_screen.dart';
import 'in_app_browser_screen.dart';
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
  recent('Last read', Icons.history_rounded),
  dateAdded('Date added', Icons.calendar_today_outlined),
  title('Title', Icons.sort_by_alpha_rounded),
  chapters('Number of chapters', Icons.format_list_numbered_rounded),
  source('Source', Icons.dns_outlined),
  custom('Custom order', Icons.drag_indicator_rounded);

  const ShelfSort(this.label, this.icon);
  final String label;
  final IconData icon;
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
  bool _scopeSwitcherExpanded = false;
  bool _multiSelect = false;
  bool _downloadedOnly = false;
  bool _hideFinished = false;
  final Set<ReadingStatus> _statusFilter = {};
  final Set<String> _sourceFilter = {};
  final Set<String> _selectedIds = {};
  final TextEditingController _searchController = TextEditingController();

  String _sourceKeyFor(Novel n) {
    final uri = n.sourceUrl != null ? Uri.tryParse(n.sourceUrl!) : null;
    if (uri != null && uri.host.isNotEmpty) return uri.host;
    final name = n.sourceName;
    if (name != null && name.isNotEmpty) return name;
    return n.sourceFormat;
  }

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

  List<_ShelfEntry> _buildShelfEntries({
    ShelfFilter? filterOverride,
    bool? downloadedOnlyOverride,
    bool? hideFinishedOverride,
    Set<ReadingStatus>? statusOverride,
    bool? mergeDuplicatesOverride,
    bool? stackSeriesOverride,
  }) {
    final c = widget.controller;
    final filter = filterOverride ?? _filter;
    final downloadedOnly = downloadedOnlyOverride ?? _downloadedOnly;
    final hideFinished = hideFinishedOverride ?? _hideFinished;
    final statuses = statusOverride ?? _statusFilter;
    final mergeDuplicates =
        mergeDuplicatesOverride ?? c.settings.mergeDuplicateNovels;
    final stackSeries = stackSeriesOverride ?? c.settings.stackSeries;

    final hiddenCatIds =
        c.categories.where((cat) => cat.isHidden).map((cat) => cat.id).toSet();
    final q = _query.trim().toLowerCase();

    var items = c.activeNovels.where((n) {
      if (_categoryFilter == null &&
          n.effectiveCategoryIds.any((id) => hiddenCatIds.contains(id))) {
        return false;
      }
      if (_categoryFilter != null && !n.isInCategory(_categoryFilter!)) {
        return false;
      }
      if (downloadedOnly && !n.chapters.any((ch) => ch.isDownloaded)) {
        return false;
      }
      if (hideFinished && n.status == ReadingStatus.completed) {
        return false;
      }
      if (statuses.isNotEmpty && !statuses.contains(n.status)) {
        return false;
      }
      if (_sourceFilter.isNotEmpty && !_sourceFilter.contains(_sourceKeyFor(n))) {
        return false;
      }
      switch (filter) {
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
          if (n.effectiveCategoryIds.isNotEmpty) return false;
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

    if (mergeDuplicates) {
      final seenTitles = <String>{};
      items = items.where((n) {
        final key = n.displayTitle.trim().toLowerCase();
        return seenTitles.add(key);
      }).toList();
    }

    switch (_sort) {
      case ShelfSort.custom:
        items.sort((a, b) => a.customOrder.compareTo(b.customOrder));
      case ShelfSort.recent:
        items.sort(
          (a, b) => (b.lastReadAt ?? DateTime(1970))
              .compareTo(a.lastReadAt ?? DateTime(1970)),
        );
      case ShelfSort.dateAdded:
        items.sort((a, b) => b.id.compareTo(a.id));
      case ShelfSort.title:
        items.sort((a, b) =>
            a.displayTitle.toLowerCase().compareTo(b.displayTitle.toLowerCase()));
      case ShelfSort.chapters:
        items.sort((a, b) => b.chapters.length.compareTo(a.chapters.length));
      case ShelfSort.source:
        items.sort((a, b) => (a.sourceName ?? a.sourceFormat)
            .toLowerCase()
            .compareTo((b.sourceName ?? b.sourceFormat).toLowerCase()));
    }

    if (q.isNotEmpty || !stackSeries) {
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
    if (novel.sourceKind == SourceKind.comic) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ComicReaderScreen(
            controller: widget.controller,
            novel: novel,
          ),
        ),
      );
      return;
    }
    if (novel.sourceKind == SourceKind.audiobook &&
        novel.sourceUrl != null &&
        novel.sourceUrl!.isNotEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => InAppBrowserScreen(
            controller: widget.controller,
            initialUrl: novel.sourceUrl!,
            sourceName: novel.sourceName ?? 'LibriVox',
          ),
        ),
      );
      return;
    }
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
    if (novel.sourceKind == SourceKind.comic ||
        novel.sourceKind == SourceKind.audiobook) {
      _openNovel(novel);
      return;
    }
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
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HistoryScreen(controller: widget.controller),
      ),
    );
  }

  void _showArrangeSheet() {
    final palette = ReaderThemePalette.resolve(
      widget.controller.settings,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );
    final ordered = List<Novel>.from(widget.controller.activeNovels)
      ..sort((a, b) => a.customOrder.compareTo(b.customOrder));
    int? swapIndex;

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final darkOnAccent = palette.accent.computeLuminance() > 0.35
              ? const Color(0xFF1A1510)
              : Colors.white;
          void swap(int a, int b) {
            if (a == b || a < 0 || b < 0 || a >= ordered.length || b >= ordered.length) {
              return;
            }
            final tmp = ordered[a];
            ordered[a] = ordered[b];
            ordered[b] = tmp;
          }

          return Dialog(
            backgroundColor: palette.surface,
            insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: palette.border.withValues(alpha: 0.6)),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 460,
                maxHeight: MediaQuery.of(ctx).size.height * 0.84,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Arrange shelf',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 22,
                              fontWeight: FontWeight.w500,
                              color: palette.text,
                            ),
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accent,
                            foregroundColor: darkOnAccent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          onPressed: () {
                            widget.controller.setCustomNovelOrder(
                              ordered.map((n) => n.id).toList(),
                            );
                            setState(() => _sort = ShelfSort.custom);
                            Navigator.pop(ctx);
                          },
                          child: const Text(
                            'Done',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Hold a cover and drag it, or tap two covers to swap them. New additions go to the top.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.mutedText,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: ordered.isEmpty
                          ? Center(
                              child: Text(
                                'No books on your shelf yet.',
                                style: TextStyle(color: palette.mutedText),
                              ),
                            )
                          : GridView.builder(
                              itemCount: ordered.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 12,
                                childAspectRatio: 0.67,
                              ),
                              itemBuilder: (_, i) {
                                final n = ordered[i];
                                final isSwapSelected = swapIndex == i;
                                final coverTile = AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSwapSelected
                                          ? palette.accent
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        BookCover(
                                          novel: n,
                                          width: 110,
                                          height: 160,
                                          showBadge: false,
                                          showProgress: false,
                                          showRibbon: false,
                                        ),
                                        Positioned(
                                          left: 5,
                                          bottom: 5,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black
                                                  .withValues(alpha: 0.78),
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                            ),
                                            child: Text(
                                              '${i + 1}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );

                                return DragTarget<int>(
                                  onAcceptWithDetails: (details) {
                                    setDialogState(() {
                                      final from = details.data;
                                      final moved = ordered.removeAt(from);
                                      ordered.insert(i, moved);
                                      swapIndex = null;
                                    });
                                  },
                                  builder: (_, candidateData, _) =>
                                      LongPressDraggable<int>(
                                    data: i,
                                    feedback: SizedBox(
                                      width: 96,
                                      height: 142,
                                      child: Material(
                                        color: Colors.transparent,
                                        elevation: 10,
                                        child: Opacity(
                                          opacity: 0.9,
                                          child: coverTile,
                                        ),
                                      ),
                                    ),
                                    childWhenDragging: Opacity(
                                      opacity: 0.3,
                                      child: coverTile,
                                    ),
                                    child: GestureDetector(
                                      onTap: () => setDialogState(() {
                                        if (swapIndex == null) {
                                          swapIndex = i;
                                        } else if (swapIndex == i) {
                                          swapIndex = null;
                                        } else {
                                          swap(swapIndex!, i);
                                          swapIndex = null;
                                        }
                                      }),
                                      child: AnimatedScale(
                                        scale:
                                            candidateData.isNotEmpty ? 1.05 : 1,
                                        duration:
                                            const Duration(milliseconds: 120),
                                        child: coverTile,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showCategoryAssignDialog(Iterable<String> novelIds) {
    final palette = ReaderThemePalette.resolve(
      widget.controller.settings,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );
    showAddToCategorySheet(
      context: context,
      controller: widget.controller,
      novelIds: novelIds,
      palette: palette,
      onSaved: () {
        if (!mounted) return;
        setState(() {
          _multiSelect = false;
          _selectedIds.clear();
        });
      },
    );
  }

  Future<void> _saveNovelAsEpub(Novel novel) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = const EpubExporter().exportToBytes(novel);
      final safeName = novel.displayTitle
          .replaceAll(RegExp(r'[^a-zA-Z0-9._\- ]+'), '')
          .trim()
          .replaceAll(RegExp(r'\s+'), '_');
      final fileName = '${safeName.isEmpty ? "novel" : safeName}.epub';
      final savedUri = await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: 'application/epub+zip',
        dialogTitle: 'Save as EPUB',
      );
      if (!mounted) return;
      if (savedUri != null) {
        messenger.showSnackBar(
          SnackBar(content: Text('Saved "$fileName"')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Could not export EPUB: $e')),
      );
    }
  }

  Future<void> _downloadAllForNovel(Novel novel) async {
    final messenger = ScaffoldMessenger.of(context);
    final pending = novel.chapters
        .where(
          (c) =>
              (c.sourceUrl?.startsWith('http://') == true ||
                  c.sourceUrl?.startsWith('https://') == true) &&
              (!c.isDownloaded || c.paragraphs.isEmpty),
        )
        .length;
    if (pending == 0) {
      messenger.showSnackBar(
        const SnackBar(content: Text('All chapters are already saved offline.')),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Downloading $pending chapter(s) for "${novel.displayTitle}"...',
        ),
      ),
    );
    final res = await widget.controller.downloadChaptersBatch(
      novel.id,
      all: true,
    );
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          res.downloaded > 0
              ? 'Downloaded ${res.downloaded} chapter(s) for "${novel.displayTitle}".'
              : (res.lastError ??
                  'Could not download chapters right now. Check the source page.'),
        ),
      ),
    );
  }

  void _showFolderSheet(Novel novel, ReaderThemePalette palette) {
    final existingFolders = <String, String>{};
    for (final n in widget.controller.activeNovels) {
      if (n.seriesId != null && n.seriesTitle != null && n.seriesTitle!.isNotEmpty) {
        existingFolders[n.seriesId!] = n.seriesTitle!;
      }
    }
    final nameCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 18,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: palette.mutedText.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                'Add to folder',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 21,
                  fontWeight: FontWeight.w500,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 10),
              if (novel.seriesId != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.folder_off_outlined, color: palette.mutedText),
                  title: const Text('Remove from current folder'),
                  subtitle: Text(novel.seriesTitle ?? ''),
                  onTap: () {
                    widget.controller.updateNovel(novel.copyWith(clearSeriesId: true));
                    Navigator.pop(ctx);
                  },
                ),
              for (final entry in existingFolders.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.folder_outlined,
                    color: novel.seriesId == entry.key
                        ? palette.accent
                        : palette.mutedText,
                  ),
                  title: Text(entry.value),
                  trailing: novel.seriesId == entry.key
                      ? Icon(Icons.check_rounded, color: palette.accent)
                      : null,
                  onTap: () {
                    widget.controller.updateNovel(
                      novel.copyWith(
                        seriesId: entry.key,
                        seriesTitle: entry.value,
                      ),
                    );
                    Navigator.pop(ctx);
                  },
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        hintText: 'New folder name...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: palette.accent.computeLuminance() > 0.35
                          ? const Color(0xFF1A1510)
                          : Colors.white,
                    ),
                    onPressed: () {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      final id = 'folder-${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}';
                      widget.controller.updateNovel(
                        novel.copyWith(seriesId: id, seriesTitle: name),
                      );
                      Navigator.pop(ctx);
                    },
                    child: const Text('Create'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(nameCtrl.dispose);
  }

  void _editNovelDetailsDialog(Novel novel) {
    final titleCtrl = TextEditingController(text: novel.title);
    final authorCtrl = TextEditingController(text: novel.author);
    final synCtrl = TextEditingController(text: novel.synopsis);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: authorCtrl,
                decoration: const InputDecoration(labelText: 'Author'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: synCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Synopsis'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final nextTitle = titleCtrl.text.trim();
              final nextAuthor = authorCtrl.text.trim();
              widget.controller.updateNovel(
                novel.copyWith(
                  title: nextTitle.isEmpty ? novel.title : nextTitle,
                  author: nextAuthor.isEmpty ? novel.author : nextAuthor,
                  synopsis: synCtrl.text.trim(),
                ),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ).whenComplete(() {
      titleCtrl.dispose();
      authorCtrl.dispose();
      synCtrl.dispose();
    });
  }

  /// Long-press book context sheet matching Screenshot 1
  /// (`photo-20270102-114035-mqtoqe.jpg`).
  void _showNovelOptionsSheet(Novel novel, ReaderThemePalette palette) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => ListenableBuilder(
        listenable: widget.controller,
        builder: (ctx, _) {
          final fresh = widget.controller.novelById(novel.id) ?? novel;
          final bookmarkCount = widget.controller.bookmarks
              .where((b) => b.novelId == fresh.id)
              .length;
          final hlCount = widget.controller.highlights
              .where((h) => h.novelId == fresh.id)
              .length;
          final noteCount = widget.controller.chapterNotes
              .where((n) => n.novelId == fresh.id)
              .length;

          final statusChips = <(ReadingStatus, String, IconData, Color)>[
            (
              ReadingStatus.reading,
              'Reading',
              Icons.play_arrow_rounded,
              const Color(0xFF4F9B66),
            ),
            (
              ReadingStatus.marinating,
              'Marinate',
              Icons.hourglass_bottom_rounded,
              const Color(0xFFD1873A),
            ),
            (
              ReadingStatus.planToRead,
              'Plan',
              Icons.schedule_rounded,
              const Color(0xFF5A80B8),
            ),
            (
              ReadingStatus.completed,
              'Finished',
              Icons.check_rounded,
              const Color(0xFFD4A36A),
            ),
            (
              ReadingStatus.dropped,
              'Dropped',
              Icons.close_rounded,
              const Color(0xFFC15550),
            ),
            (
              ReadingStatus.none,
              'None',
              Icons.remove_rounded,
              const Color(0xFFC9C4BC),
            ),
          ];

          Widget actionRow({
            required IconData icon,
            required String label,
            required VoidCallback onTap,
          }) {
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
                child: Row(
                  children: [
                    Icon(icon, size: 21, color: palette.accent),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 15.5,
                          color: palette.text,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: palette.mutedText.withValues(alpha: 0.42),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  // Header row: thumbnail, title, chapters count, share icon
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: BookCover(
                          novel: fresh,
                          width: 44,
                          height: 62,
                          showBadge: false,
                          showProgress: false,
                          showRibbon: false,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fresh.displayTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'serif',
                                fontSize: 16.5,
                                fontWeight: FontWeight.w500,
                                height: 1.25,
                                color: palette.text,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${fresh.chapters.length} Chapters',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: palette.mutedText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Share',
                        icon: Icon(
                          Icons.ios_share_rounded,
                          size: 20,
                          color: palette.mutedText,
                        ),
                        onPressed: () {
                          final text =
                              '${fresh.displayTitle} by ${fresh.author}'
                              '${fresh.sourceUrl != null ? '\n${fresh.sourceUrl}' : ''}';
                          Clipboard.setData(ClipboardData(text: text));
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Copied book info to clipboard.'),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // 2-column Bento row: Bookmarks + Notebook
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 4,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              Navigator.pop(ctx);
                              _openNovel(fresh);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: palette.surfaceElevated,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: palette.border.withValues(alpha: 0.55),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Icon(
                                        Icons.bookmark_outline_rounded,
                                        color: palette.accent,
                                        size: 20,
                                      ),
                                      Text(
                                        '$bookmarkCount',
                                        style: TextStyle(
                                          color: palette.mutedText,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Bookmarks',
                                    style: TextStyle(
                                      color: palette.text,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 6,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              Navigator.pop(ctx);
                              _openNovel(fresh);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: palette.surfaceElevated,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: palette.border.withValues(alpha: 0.55),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Icon(
                                    Icons.menu_book_outlined,
                                    color: palette.accent,
                                    size: 20,
                                  ),
                                  const SizedBox(height: 12),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Notebook',
                                        style: TextStyle(
                                          color: palette.text,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$hlCount highlights · $noteCount chapter notes',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: palette.mutedText,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // READING STATUS card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: palette.border.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'READING STATUS',
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w600,
                            color: palette.mutedText,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final item in statusChips)
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    widget.controller.updateNovel(
                                      fresh.copyWith(status: item.$1),
                                    );
                                  },
                                  child: Column(
                                    children: [
                                      AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 140),
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: fresh.status == item.$1
                                              ? item.$4
                                              : item.$4.withValues(alpha: 0.16),
                                        ),
                                        child: Icon(
                                          item.$3,
                                          size: 20,
                                          color: fresh.status == item.$1
                                              ? const Color(0xFF1A1510)
                                              : item.$4,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        item.$2,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: fresh.status == item.$1
                                              ? FontWeight.w700
                                              : FontWeight.w400,
                                          color: fresh.status == item.$1
                                              ? palette.text
                                              : palette.mutedText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  actionRow(
                    icon: Icons.checklist_rtl_rounded,
                    label: 'Select',
                    onTap: () {
                      Navigator.pop(ctx);
                      setState(() {
                        _multiSelect = true;
                        _selectedIds.add(fresh.id);
                      });
                    },
                  ),
                  actionRow(
                    icon: Icons.open_with_rounded,
                    label: 'Arrange...',
                    onTap: () {
                      Navigator.pop(ctx);
                      _showArrangeSheet();
                    },
                  ),
                  actionRow(
                    icon: Icons.done_all_rounded,
                    label: 'Mark all read',
                    onTap: () {
                      Navigator.pop(ctx);
                      widget.controller.updateNovel(
                        fresh.copyWith(
                          chapters: fresh.chapters
                              .map((c) => c.copyWith(isRead: true))
                              .toList(),
                          status: ReadingStatus.completed,
                        ),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Marked all chapters as read.'),
                        ),
                      );
                    },
                  ),
                  actionRow(
                    icon: Icons.cloud_download_outlined,
                    label: 'Download all',
                    onTap: () {
                      Navigator.pop(ctx);
                      _downloadAllForNovel(fresh);
                    },
                  ),
                  actionRow(
                    icon: Icons.menu_book_outlined,
                    label: 'Save as EPUB',
                    onTap: () {
                      Navigator.pop(ctx);
                      _saveNovelAsEpub(fresh);
                    },
                  ),
                  actionRow(
                    icon: Icons.bookmark_border_rounded,
                    label: 'Add to category',
                    onTap: () {
                      Navigator.pop(ctx);
                      showAddToCategorySheet(
                        context: context,
                        controller: widget.controller,
                        novelIds: [fresh.id],
                        palette: palette,
                      );
                    },
                  ),
                  actionRow(
                    icon: Icons.create_new_folder_outlined,
                    label: 'Add to folder...',
                    onTap: () {
                      Navigator.pop(ctx);
                      _showFolderSheet(fresh, palette);
                    },
                  ),
                  actionRow(
                    icon: Icons.edit_outlined,
                    label: 'Edit details',
                    onTap: () {
                      Navigator.pop(ctx);
                      _editNovelDetailsDialog(fresh);
                    },
                  ),
                ],
              ),
            ),
          );
        },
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
                            tooltip: c.isDailyRewardClaimedToday
                                ? 'Daily reward claimed'
                                : 'Daily check-in reward',
                            palette: palette,
                            active: c.isLampLitToday || c.isDailyRewardClaimedToday,
                            onTap: () => _showDailyRewardsSheet(context, c, palette),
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
                            'Library · ${c.activeNovels.length} ${c.activeNovels.length == 1 ? 'title' : 'titles'}',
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
                        _shelfToolIcon(
                          icon: Icons.tune_rounded,
                          tooltip: 'Sort and filter shelf',
                          palette: palette,
                          active: _downloadedOnly ||
                              _hideFinished ||
                              _statusFilter.isNotEmpty ||
                              _sort != ShelfSort.custom,
                          onTap: () => _showSortFilterSheet(palette),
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
                    _buildScopeSwitcherPill(palette),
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
                            .where((n) => n.isInCategory(cat.id))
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
            if (recent != null && !_searching && entries.isNotEmpty)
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
              SliverToBoxAdapter(child: _buildEmptyShelfState(palette))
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
      onLongPress: () => _showNovelOptionsSheet(novel, palette),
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
                    showRibbon: widget.controller.settings.showCoverRibbons,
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

  void _showSortFilterSheet(ReaderThemePalette palette) {
    final c = widget.controller;
    final darkOnAccent = palette.accent.computeLuminance() > 0.35
        ? const Color(0xFF1A1510)
        : Colors.white;
    final statusOptions = <(ReadingStatus, String, Color)>[
      (ReadingStatus.reading, 'Reading', const Color(0xFF4F9B66)),
      (ReadingStatus.marinating, 'Marinating', const Color(0xFFD1873A)),
      (ReadingStatus.planToRead, 'Plan to read', const Color(0xFF5A80B8)),
      (ReadingStatus.completed, 'Finished', const Color(0xFFD4A36A)),
      (ReadingStatus.dropped, 'Dropped', const Color(0xFFC15550)),
      (ReadingStatus.paused, 'Paused', const Color(0xFF8A857C)),
    ];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final s = c.settings;
          final downloadedCount = c.activeNovels
              .where((n) => n.chapters.any((ch) => ch.isDownloaded))
              .length;
          final finishedCount = c.activeNovels
              .where((n) => n.status == ReadingStatus.completed)
              .length;
          final previewCount = _buildShelfEntries().length;

          void apply(VoidCallback fn) {
            setState(fn);
            setSheetState(() {});
          }

          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.84,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                    children: [
                      Text(
                        'SHELF',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          letterSpacing: 1.5,
                          color: palette.mutedText,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final opt in const [
                            (ShelfFilter.all, 'Everything'),
                            (ShelfFilter.webNovels, 'Web novels'),
                            (ShelfFilter.books, 'Books'),
                          ])
                            ChoiceChip(
                              label: Text(opt.$2),
                              selected: _filter == opt.$1,
                              selectedColor: palette.accent,
                              labelStyle: TextStyle(
                                color: _filter == opt.$1
                                    ? darkOnAccent
                                    : palette.text,
                                fontWeight: FontWeight.w600,
                              ),
                              onSelected: (_) => apply(() {
                                _filter = opt.$1;
                                _categoryFilter = null;
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'SORT LIBRARY',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          letterSpacing: 1.5,
                          color: palette.mutedText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final sortOpt in ShelfSort.values)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: Icon(
                            sortOpt.icon,
                            color: _sort == sortOpt
                                ? palette.accent
                                : palette.mutedText,
                            size: 20,
                          ),
                          title: Text(
                            sortOpt.label,
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 16,
                              color: _sort == sortOpt
                                  ? palette.accent
                                  : palette.text,
                            ),
                          ),
                          trailing: _sort == sortOpt
                              ? Icon(Icons.check_rounded,
                                  color: palette.accent, size: 20)
                              : null,
                          onTap: () => apply(() => _sort = sortOpt),
                        ),
                      Divider(color: palette.border, height: 26),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Merge duplicate novels'),
                        subtitle: Text(
                          'One card when the same title is saved from multiple sources',
                          style: TextStyle(
                              color: palette.mutedText, fontSize: 12),
                        ),
                        value: s.mergeDuplicateNovels,
                        onChanged: (v) => apply(() => c.updateSettings(
                            s.copyWith(mergeDuplicateNovels: v))),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'SHOW',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          letterSpacing: 1.5,
                          color: palette.mutedText,
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(Icons.download_done_rounded,
                            color: palette.mutedText, size: 20),
                        title: const Text('Downloaded only'),
                        subtitle: Text(
                          '$downloadedCount ${downloadedCount == 1 ? 'novel' : 'novels'} with chapters on this device',
                          style: TextStyle(
                              color: palette.mutedText, fontSize: 12),
                        ),
                        value: _downloadedOnly,
                        onChanged: (v) => apply(() => _downloadedOnly = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(Icons.bookmark_added_outlined,
                            color: palette.accent, size: 20),
                        title: const Text('Hide finished'),
                        subtitle: Text(
                          '$finishedCount finished ${finishedCount == 1 ? 'title is' : 'titles are'} on the shelf now',
                          style: TextStyle(
                              color: palette.mutedText, fontSize: 12),
                        ),
                        value: _hideFinished,
                        onChanged: (v) => apply(() => _hideFinished = v),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'SHOW READING STATUS',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          letterSpacing: 1.5,
                          color: palette.mutedText,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final st in statusOptions)
                            FilterChip(
                              avatar: Icon(Icons.bookmark_rounded,
                                  size: 15, color: st.$3),
                              label: Text(st.$2),
                              selected: _statusFilter.contains(st.$1),
                              onSelected: (on) => apply(() {
                                if (on) {
                                  _statusFilter.add(st.$1);
                                } else {
                                  _statusFilter.remove(st.$1);
                                }
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(Icons.bookmark_border_rounded,
                            color: palette.mutedText, size: 20),
                        title: const Text('Ribbons on covers'),
                        value: s.showCoverRibbons,
                        onChanged: (v) => apply(() =>
                            c.updateSettings(s.copyWith(showCoverRibbons: v))),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(Icons.grid_view_rounded,
                            color: palette.mutedText, size: 20),
                        title: const Text('Keep current read in the grid'),
                        value: s.keepCurrentReadInGrid,
                        onChanged: (v) => apply(() => c.updateSettings(
                            s.copyWith(keepCurrentReadInGrid: v))),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(Icons.layers_outlined,
                            color: palette.mutedText, size: 20),
                        title: const Text('Stack series'),
                        subtitle: Text(
                          'One tile for each folder. Off shows every book on its own',
                          style: TextStyle(
                              color: palette.mutedText, fontSize: 12),
                        ),
                        value: s.stackSeries,
                        onChanged: (v) => apply(
                            () => c.updateSettings(s.copyWith(stackSeries: v))),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.dns_outlined,
                            color: palette.mutedText, size: 20),
                        title: const Text('Filter by source'),
                        subtitle: Text(
                          _sourceFilter.isEmpty
                              ? 'All sources'
                              : '${_sourceFilter.length} selected',
                          style: TextStyle(
                              color: palette.mutedText, fontSize: 12),
                        ),
                        trailing: Icon(Icons.chevron_right_rounded,
                            color: palette.mutedText),
                        onTap: () {
                          Navigator.pop(ctx);
                          _showSourceFilterSheet(palette);
                        },
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.auto_awesome_mosaic_outlined,
                            color: palette.mutedText, size: 20),
                        title: const Text('Find series...'),
                        subtitle: Text(
                          'Group matching multi-volume titles automatically',
                          style: TextStyle(
                              color: palette.mutedText, fontSize: 12),
                        ),
                        trailing: Icon(Icons.chevron_right_rounded,
                            color: palette.mutedText),
                        onTap: () {
                          final grouped = c.autoDetectSeries();
                          Navigator.pop(ctx);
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
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: darkOnAccent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          'Show $previewCount ${previewCount == 1 ? "title" : "titles"}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showSourceFilterSheet(ReaderThemePalette palette) {
    final c = widget.controller;
    final darkOnAccent = palette.accent.computeLuminance() > 0.35
        ? const Color(0xFF1A1510)
        : Colors.white;
    final counts = <String, int>{};
    for (final n in c.activeNovels) {
      final key = _sourceKeyFor(n);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final sources = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final previewCount = _buildShelfEntries().length;

          void apply(VoidCallback fn) {
            setState(fn);
            setSheetState(() {});
          }

          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                    children: [
                      Text(
                        'SOURCE',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          letterSpacing: 1.5,
                          color: palette.mutedText,
                        ),
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: palette.surfaceElevated,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: palette.border),
                          ),
                          child: Icon(Icons.public_rounded,
                              size: 18, color: palette.text),
                        ),
                        title: const Text('All sources',
                            style: TextStyle(fontFamily: 'serif', fontSize: 16)),
                        subtitle: Text('${c.activeNovels.length} ${c.activeNovels.length == 1 ? 'title' : 'titles'}',
                            style: TextStyle(
                                color: palette.mutedText, fontSize: 12)),
                        value: _sourceFilter.isEmpty,
                        activeColor: palette.accent,
                        checkColor: darkOnAccent,
                        onChanged: (_) => apply(() => _sourceFilter.clear()),
                      ),
                      Divider(color: palette.border),
                      for (final entry in sources)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          secondary: Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: palette.surfaceElevated,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: palette.border),
                            ),
                            child: Text(
                              entry.key.isNotEmpty
                                  ? entry.key.substring(0, 1).toUpperCase()
                                  : 'S',
                              style: TextStyle(
                                fontFamily: 'serif',
                                fontWeight: FontWeight.w700,
                                color: palette.accent,
                              ),
                            ),
                          ),
                          title: Text(
                            entry.key,
                            style: const TextStyle(
                              fontFamily: 'serif',
                              fontSize: 15.5,
                            ),
                          ),
                          subtitle: Text(
                            '${entry.value}',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                          value: _sourceFilter.contains(entry.key),
                          activeColor: palette.accent,
                          checkColor: darkOnAccent,
                          onChanged: (on) => apply(() {
                            if (on == true) {
                              _sourceFilter.add(entry.key);
                            } else {
                              _sourceFilter.remove(entry.key);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: darkOnAccent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          'Show $previewCount ${previewCount == 1 ? "title" : "titles"}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyShelfState(ReaderThemePalette palette) {
    final c = widget.controller;
    final darkOnAccent = palette.accent.computeLuminance() > 0.35
        ? const Color(0xFF1A1510)
        : Colors.white;
    final hasFilters = _downloadedOnly ||
        _hideFinished ||
        _statusFilter.isNotEmpty ||
        _sourceFilter.isNotEmpty ||
        _query.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 12, 28, 150),
      child: Column(
        children: [
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 30,
                height: 1.08,
                color: palette.text,
              ),
              children: [
                const TextSpan(text: 'Bring your\n'),
                TextSpan(
                  text: 'own books',
                  style: TextStyle(
                    color: palette.accent,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          // Minimalist 3-spine + amber '+' empty shelf illustration
          SizedBox(
            height: 132,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _spineBox(34, 108, palette),
                const SizedBox(width: 8),
                _spineBox(28, 92, palette),
                const SizedBox(width: 8),
                _spineBox(34, 124, palette),
                const SizedBox(width: 8),
                Container(
                  width: 34,
                  height: 98,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: palette.accent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: palette.accent.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Icon(Icons.add_rounded,
                      color: palette.accent, size: 18),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text(
            hasFilters
                ? 'No titles match your active search or filters.'
                : 'Sideload an EPUB or TXT — text extracts cleanly, listen-ready, with saved progress. PDF, MOBI, DOCX, and audio adapters are ready.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.mutedText,
              fontSize: 13.5,
              height: 1.48,
            ),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: palette.accent,
              foregroundColor: darkOnAccent,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => showAddImportSheet(
              context,
              c,
              startInBookStep: true,
            ),
            icon: const Icon(Icons.folder_outlined, size: 18),
            label: const Text(
              'Add a book',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              side: BorderSide(color: palette.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            onPressed: () =>
                showPublicDomainLibrariesSheet(context, c, palette),
            icon: Icon(Icons.public_rounded, color: palette.text, size: 17),
            label: Text(
              'Browse free libraries',
              style: TextStyle(color: palette.text),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScopeSwitcherPill(ReaderThemePalette palette) {
    const options = <(ShelfFilter, IconData, String)>[
      (ShelfFilter.all, Icons.auto_stories_rounded, 'All'),
      (ShelfFilter.webNovels, Icons.public_rounded, 'Web novels'),
      (ShelfFilter.books, Icons.menu_book_rounded, 'Books'),
    ];
    final currentOpt = options.firstWhere(
      (o) => o.$1 == _filter,
      orElse: () => options.first,
    );
    final selectedBg =
        palette.isDark ? const Color(0xFFEEE8DF) : palette.text;
    final selectedFg =
        palette.isDark ? const Color(0xFF1A1510) : palette.background;

    return Material(
      color: palette.surface,
      shape: StadiumBorder(side: BorderSide(color: palette.border)),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.centerLeft,
        child: _scopeSwitcherExpanded
            ? Padding(
                padding: const EdgeInsets.all(3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final opt in options)
                      Tooltip(
                        message: opt.$3,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => setState(() {
                            _filter = opt.$1;
                            _categoryFilter = null;
                            _scopeSwitcherExpanded = false;
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: currentOpt.$1 == opt.$1 &&
                                      _categoryFilter == null
                                  ? selectedBg
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  opt.$2,
                                  size: 16,
                                  color: currentOpt.$1 == opt.$1 &&
                                          _categoryFilter == null
                                      ? selectedFg
                                      : palette.mutedText,
                                ),
                                if (currentOpt.$1 == opt.$1 &&
                                    _categoryFilter == null) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    opt.$3,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: selectedFg,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              )
            : Tooltip(
                message: 'Shelf scope: ${currentOpt.$3} (tap to expand)',
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => setState(() => _scopeSwitcherExpanded = true),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          currentOpt.$2,
                          size: 17,
                          color: palette.text,
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.unfold_more_rounded,
                          size: 14,
                          color: palette.mutedText,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  void _showDailyRewardsSheet(
    BuildContext context,
    AppController c,
    ReaderThemePalette palette,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ListenableBuilder(
        listenable: c,
        builder: (ctx, _) {
          final claimed = c.isDailyRewardClaimedToday;
          final currentDay = c.nextDailyRewardDay;
          final schedule = GamificationService.dailyRewardXpSchedule;
          final cycleIndex = (currentDay - 1) % schedule.length;
          final nextXp = GamificationService.rewardXpForDay(currentDay);
          final streakDays = GamificationService.currentStreak(c.activity);
          final darkOnAccent =
              ThemeData.estimateBrightnessForColor(palette.accent) ==
                      Brightness.light
                  ? Colors.black87
                  : Colors.white;

          return Material(
            color: palette.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            clipBehavior: Clip.antiAlias,
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: palette.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: palette.accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            claimed
                                ? Icons.light_mode_rounded
                                : Icons.card_giftcard_rounded,
                            color: palette.accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Daily check-in reward',
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  color: palette.text,
                                ),
                              ),
                              Text(
                                claimed
                                    ? 'Day $currentDay claimed · $streakDays-day reading streak'
                                    : 'Day $currentDay ready · +$nextXp XP bonus',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: palette.mutedText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < schedule.length; i++)
                          Builder(
                            builder: (_) {
                              final dayNumber = i + 1;
                              final isCompleted =
                                  i < cycleIndex || (i == cycleIndex && claimed);
                              final isToday = i == cycleIndex && !claimed;
                              final bg = isCompleted
                                  ? palette.accent.withValues(alpha: 0.18)
                                  : (isToday
                                      ? palette.accent.withValues(alpha: 0.10)
                                      : palette.surfaceElevated);
                              final borderColor = isToday || isCompleted
                                  ? palette.accent
                                  : palette.border;
                              return SizedBox(
                                width: 82,
                                child: Material(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                      horizontal: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: borderColor,
                                        width: isToday ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          'Day $dayNumber',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: palette.mutedText,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Icon(
                                          isCompleted
                                              ? Icons.check_circle_rounded
                                              : Icons.bolt_rounded,
                                          size: 20,
                                          color: isCompleted || isToday
                                              ? palette.accent
                                              : palette.mutedText,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '+${schedule[i]} XP',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: palette.text,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Light your daily reading lamp to earn escalating XP and keep your streak glowing. Always free — zero ads or coins.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: palette.mutedText,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: darkOnAccent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: claimed
                            ? null
                            : () {
                                final earned = c.claimDailyReward();
                                if (earned > 0 && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Daily lamp lit · +$earned XP added!',
                                      ),
                                    ),
                                  );
                                }
                              },
                        icon: Icon(
                          claimed
                              ? Icons.check_rounded
                              : Icons.light_mode_rounded,
                          size: 18,
                        ),
                        label: Text(
                          claimed ? 'Claimed today' : 'Claim +$nextXp XP',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _spineBox(double w, double h, ReaderThemePalette palette) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: palette.surfaceElevated,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(width: w * 0.45, height: 1.5, color: palette.border),
            const SizedBox(height: 5),
            Container(width: w * 0.35, height: 1.5, color: palette.border),
          ],
        ),
      );
}

class _ShelfEntry {
  const _ShelfEntry({required this.primary, required this.volumes});
  final Novel primary;
  final List<Novel> volumes;
}
