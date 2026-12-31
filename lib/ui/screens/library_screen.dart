import 'package:file_picker/file_picker.dart';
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

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  ShelfFilter _filter = ShelfFilter.all;
  ShelfSort _sort = ShelfSort.custom;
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

    // Group series into one stacked tile when searching is off.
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
                  subtitle: Text('${vol.chapters.length} chapters · ${(vol.progress * 100).round()}%'),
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

  void _showAddImportSheet() {
    final urlCtrl = TextEditingController();
    final txtTitleCtrl = TextEditingController();
    final txtBodyCtrl = TextEditingController();
    String? errorMsg;
    var busy = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final palette = ReaderThemePalette.resolve(
            widget.controller.settings,
            systemBrightness: MediaQuery.platformBrightnessOf(ctx),
          );
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Add to your shelf',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Paste a public web novel link, try demo://signal-horizon offline, or import local EPUB/TXT files.',
                    style: TextStyle(color: palette.mutedText, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: urlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Web Novel URL',
                      hintText: 'demo://starlight-express or https://...',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.link),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: busy
                              ? null
                              : () async {
                                  final messenger = ScaffoldMessenger.of(context);
                                  final input = urlCtrl.text.trim().isEmpty
                                      ? 'demo://signal-horizon'
                                      : urlCtrl.text.trim();
                                  setSheetState(() {
                                    busy = true;
                                    errorMsg = null;
                                  });
                                  try {
                                    final res = await widget.controller
                                        .importWebNovelUrl(input);
                                    if (!ctx.mounted) return;
                                    Navigator.pop(ctx);
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Added "${res.novel.title}" (${res.novel.chapters.length} chapters).',
                                        ),
                                      ),
                                    );
                                  } catch (e) {
                                    setSheetState(() {
                                      busy = false;
                                      errorMsg = e.toString();
                                    });
                                  }
                                },
                          icon: busy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.download),
                          label: const Text('Fetch URL'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () async {
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  final file = await FilePicker.pickFile(
                                    type: FileType.custom,
                                    allowedExtensions: const ['epub', 'txt'],
                                  );
                                  if (file == null) return;
                                  final bytes = await file.xFile.readAsBytes();
                                  final name = file.name;
                                  if (name.toLowerCase().endsWith('.epub')) {
                                    final imported = widget.controller
                                        .importEpubBytes(bytes, fallbackTitle: name);
                                    if (!ctx.mounted) return;
                                    Navigator.pop(ctx);
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text('Imported EPUB "${imported.title}".'),
                                      ),
                                    );
                                  } else {
                                    final text = String.fromCharCodes(bytes);
                                    final imported = widget.controller.importTxtContent(
                                      text,
                                      title: name.replaceAll(RegExp(r'\.txt$', caseSensitive: false), ''),
                                    );
                                    if (!ctx.mounted) return;
                                    Navigator.pop(ctx);
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text('Imported TXT "${imported.title}".'),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setSheetState(() => errorMsg = 'File import failed: $e');
                                }
                              },
                        icon: const Icon(Icons.upload_file),
                        label: const Text('EPUB / TXT'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Divider(),
                  const SizedBox(height: 10),
                  const Text(
                    'Quick Paste TXT Story',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: txtTitleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Book title',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: txtBodyCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Text content (splits on "Chapter N" headings)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () {
                        final raw = txtBodyCtrl.text.trim();
                        if (raw.isEmpty) return;
                        final imported = widget.controller.importTxtContent(
                          raw,
                          title: txtTitleCtrl.text.trim().isEmpty
                              ? 'Pasted Story'
                              : txtTitleCtrl.text.trim(),
                        );
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Added "${imported.title}" (${imported.chapters.length} chapters).'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.note_add_outlined),
                      label: const Text('Save TXT Book'),
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMsg!,
                      style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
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

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final palette = ReaderThemePalette.resolve(
      c.settings,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );
    final entries = _buildShelfEntries();
    final recent = c.mostRecentNovel;

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Editorial header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 14, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'NOVELREADER-R · ${c.activeNovels.length} TITLES',
                          style: TextStyle(
                            color: palette.mutedText,
                            fontSize: 10.5,
                            fontFamily: 'monospace',
                            letterSpacing: 1.4,
                          ),
                        ),
                        const Spacer(),
                        if (c.settings.showReadingLamp)
                          Semantics(
                            label: c.isLampLitToday
                                ? 'Reading lamp lit today'
                                : 'Light daily reading lamp',
                            button: true,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () {
                                c.lightReadingLamp();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Daily reading lamp lit.'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: c.isLampLitToday
                                      ? palette.accent.withValues(alpha: 0.2)
                                      : palette.surface,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: c.isLampLitToday
                                        ? palette.accent
                                        : palette.border,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      c.isLampLitToday
                                          ? Icons.light_mode
                                          : Icons.light_mode_outlined,
                                      size: 14,
                                      color: c.isLampLitToday
                                          ? palette.accent
                                          : palette.mutedText,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      c.isLampLitToday ? 'Lamp lit' : 'Lamp',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: c.isLampLitToday
                                            ? palette.accent
                                            : palette.mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Expanded(
                          child: Text(
                            'Your shelf',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 30,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Search library',
                          icon: Icon(_searching ? Icons.close : Icons.search),
                          onPressed: () {
                            setState(() {
                              _searching = !_searching;
                              if (!_searching) {
                                _query = '';
                                _searchController.clear();
                              }
                            });
                          },
                        ),
                        IconButton(
                          tooltip: 'Pick for me',
                          icon: const Icon(Icons.casino_outlined),
                          onPressed: () {
                            final picked = c.pickRandomNovel();
                            if (picked != null) _openNovel(picked);
                          },
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Shelf options',
                          onSelected: (value) {
                            switch (value) {
                              case 'arrange':
                                _showArrangeSheet();
                              case 'series':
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
                              case 'select':
                                setState(() {
                                  _multiSelect = !_multiSelect;
                                  _selectedIds.clear();
                                });
                              case 'history':
                                _showHistorySheet();
                              case 'sort_recent':
                                setState(() => _sort = ShelfSort.recent);
                              case 'sort_title':
                                setState(() => _sort = ShelfSort.title);
                              case 'sort_progress':
                                setState(() => _sort = ShelfSort.progress);
                              case 'sort_custom':
                                setState(() => _sort = ShelfSort.custom);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'select',
                              child: Text('Select multiple'),
                            ),
                            PopupMenuItem(
                              value: 'arrange',
                              child: Text('Arrange shelf order'),
                            ),
                            PopupMenuItem(
                              value: 'series',
                              child: Text('Find series'),
                            ),
                            PopupMenuItem(
                              value: 'history',
                              child: Text('Reading history'),
                            ),
                            PopupMenuDivider(),
                            PopupMenuItem(
                              value: 'sort_custom',
                              child: Text('Sort: Manual order'),
                            ),
                            PopupMenuItem(
                              value: 'sort_recent',
                              child: Text('Sort: Recent'),
                            ),
                            PopupMenuItem(
                              value: 'sort_title',
                              child: Text('Sort: Title'),
                            ),
                            PopupMenuItem(
                              value: 'sort_progress',
                              child: Text('Sort: Progress'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (_searching)
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 4, right: 6),
                        child: TextField(
                          controller: _searchController,
                          autofocus: true,
                          onChanged: (v) => setState(() => _query = v),
                          decoration: const InputDecoration(
                            hintText: 'Search titles, authors, tags, or chapter text...',
                            prefixIcon: Icon(Icons.search),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Multi-select batch toolbar
            if (_multiSelect)
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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

            // Featured "Picking up where you left off" card
            if (recent != null && !_searching)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _openReader(recent),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.border),
                      ),
                      child: Row(
                        children: [
                          BookCover(novel: recent, width: 72, height: 104),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'PICKING UP WHERE YOU LEFT OFF',
                                  style: TextStyle(
                                    color: palette.accent,
                                    fontSize: 9.5,
                                    fontFamily: 'monospace',
                                    letterSpacing: 1.1,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  recent.displayTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: 19,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Ch. ${recent.lastChapterIndex + 1} / ${recent.chapters.length}'
                                  ' · ${(recent.progress * 100).round()}%',
                                  style: TextStyle(
                                    color: palette.mutedText,
                                    fontSize: 12.5,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    FilledButton.icon(
                                      onPressed: () => _openReader(recent),
                                      icon: const Icon(Icons.menu_book, size: 16),
                                      label: const Text('Resume reading'),
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // Filter chips + custom categories
            SliverToBoxAdapter(
              child: SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    for (final f in ShelfFilter.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(f.label),
                          selected: _categoryFilter == null && _filter == f,
                          onSelected: (_) => setState(() {
                            _filter = f;
                            _categoryFilter = null;
                          }),
                        ),
                      ),
                    for (final cat in c.categories.where((x) => !x.isHidden))
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(cat.name),
                          selected: _categoryFilter == cat.id,
                          onSelected: (_) => setState(() {
                            _categoryFilter =
                                _categoryFilter == cat.id ? null : cat.id;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 16)),

            // Shelf Grid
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
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 156,
                    mainAxisSpacing: 18,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.56,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final entry = entries[index];
                      final novel = entry.primary;
                      final isSelected = _selectedIds.contains(novel.id);
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onLongPress: () {
                          setState(() {
                            _multiSelect = true;
                            _selectedIds.add(novel.id);
                          });
                        },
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
                                      width: 128,
                                      height: 184,
                                      seriesCount: entry.volumes.length,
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
                            const SizedBox(height: 8),
                            Text(
                              entry.volumes.length > 1
                                  ? (novel.seriesTitle ?? novel.displayTitle)
                                  : novel.displayTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textDirection: novel.rtl
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              entry.volumes.length > 1
                                  ? '${entry.volumes.length} volumes'
                                  : '${novel.readChaptersCount}/${novel.chapters.length} ch · ${(novel.progress * 100).round()}%',
                              style: TextStyle(
                                color: palette.mutedText,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    childCount: entries.length,
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 74),
        child: FloatingActionButton(
          tooltip: 'Import web novel or book',
          backgroundColor: palette.accent,
          foregroundColor:
              palette.accent.computeLuminance() > 0.5 ? Colors.black : Colors.white,
          onPressed: _showAddImportSheet,
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}

class _ShelfEntry {
  const _ShelfEntry({required this.primary, required this.volumes});
  final Novel primary;
  final List<Novel> volumes;
}
