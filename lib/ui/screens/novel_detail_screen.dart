import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/annotations.dart';
import '../../models/novel.dart';
import '../../services/tts_engine.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/book_cover.dart';
import 'in_app_browser_screen.dart';
import 'listening_screen.dart';
import 'reader_screen.dart';

class NovelDetailScreen extends StatefulWidget {
  const NovelDetailScreen({
    super.key,
    required this.controller,
    required this.novelId,
  });

  final AppController controller;
  final String novelId;

  @override
  State<NovelDetailScreen> createState() => _NovelDetailScreenState();
}

class _NovelDetailScreenState extends State<NovelDetailScreen> {
  bool _reverseChapters = false;
  int _groupIndex = 0;
  bool _showRangeChips = false;
  String _chapterFilter = 'All';
  bool _synopsisExpanded = false;
  bool _checkingUpdates = false;
  bool _downloading = false;
  int _downloadDone = 0;
  int _downloadTotal = 0;

  bool _isRemoteUrl(String? url) {
    final u = url?.trim() ?? '';
    return u.startsWith('http://') || u.startsWith('https://');
  }

  int _pendingOnlineCount(Novel novel) => novel.chapters
      .where(
        (c) => _isRemoteUrl(c.sourceUrl) && (!c.isDownloaded || c.paragraphs.isEmpty),
      )
      .length;

  String _domainLabel(String? url) {
    final u = url?.trim() ?? '';
    final uri = Uri.tryParse(u);
    if (uri == null || uri.host.isEmpty) return 'Local import';
    return uri.host.startsWith('www.') ? uri.host.substring(4) : uri.host;
  }

  String _statusLabel(ReadingStatus s) => switch (s) {
        ReadingStatus.planToRead => 'Plan to Read',
        ReadingStatus.reading => 'Reading',
        ReadingStatus.completed => 'Completed',
        ReadingStatus.paused => 'Paused',
        ReadingStatus.marinating => 'Marinating',
        ReadingStatus.dropped => 'Dropped',
      };

  String _statusPillLabel(ReadingStatus s) =>
      s == ReadingStatus.planToRead ? 'Set status' : _statusLabel(s);

  String _statsStatusValue(ReadingStatus s) => switch (s) {
        ReadingStatus.completed => 'Complete',
        ReadingStatus.reading || ReadingStatus.planToRead => 'Ongoing',
        ReadingStatus.paused => 'Paused',
        ReadingStatus.marinating => 'Marinating',
        ReadingStatus.dropped => 'Dropped',
      };

  String _filterLabel(String f) => switch (f) {
        'All' => 'All chapters',
        'Unread' => 'Unread only',
        'Read' => 'Read only',
        'Saved' => 'Saved offline',
        _ => f,
      };

  Future<void> _handleRefresh(Novel novel) async {
    if (_checkingUpdates) return;
    setState(() => _checkingUpdates = true);
    if (_isRemoteUrl(novel.sourceUrl)) {
      final res = await widget.controller.refreshNovelFromSource(novel.id);
      if (!mounted) return;
      setState(() => _checkingUpdates = false);
      final msg = res.error != null
          ? 'Update check failed: ${res.error}'
          : (res.added > 0
              ? 'Fetched ${res.added} new chapter(s). Your position is preserved.'
              : 'Already up to date.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } else {
      final before = novel.chapters.length;
      widget.controller.checkUpdatesForNovel(novel.id);
      final after =
          widget.controller.novelById(novel.id)?.chapters.length ?? before;
      if (!mounted) return;
      setState(() => _checkingUpdates = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            after > before
                ? 'Fetched ${after - before} demo chapter(s). Your position is preserved.'
                : 'Already up to date.',
          ),
        ),
      );
    }
  }

  Future<void> _handleDownloadPending(Novel novel, {bool all = true}) async {
    if (_downloading) return;
    final pending = _pendingOnlineCount(novel);
    if (pending == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All chapters are already saved offline.')),
      );
      return;
    }
    setState(() {
      _downloading = true;
      _downloadDone = 0;
      _downloadTotal = all ? pending : (pending > 25 ? 25 : pending);
    });
    final res = await widget.controller.downloadChaptersBatch(
      novel.id,
      limit: 25,
      all: all,
      onProgress: (done, total) {
        if (mounted) {
          setState(() {
            _downloadDone = done;
            _downloadTotal = total;
          });
        }
      },
    );
    if (!mounted) return;
    setState(() => _downloading = false);
    final cancelNote = res.cancelled ? ' (cancelled)' : '';
    final failNote = res.failed > 0
        ? ' (${res.failed} failed — open in reader for browser fallback)'
        : '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Downloaded ${res.downloaded} chapter(s)$cancelNote$failNote.',
        ),
      ),
    );
  }

  void _openReader({int? chapterIndex}) {
    final novel = widget.controller.novelById(widget.novelId);
    if (novel == null) return;
    if (chapterIndex != null) {
      widget.controller.saveReadingPosition(
        novelId: novel.id,
        chapterIndex: chapterIndex,
        paragraphIndex: 0,
      );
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

  void _openSourceBrowser(Novel novel) {
    final url = novel.sourceUrl?.trim() ?? '';
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Local ${novel.sourceFormat} import — no external source URL.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InAppBrowserScreen(
          controller: widget.controller,
          initialUrl: url,
          sourceName: novel.sourceName,
        ),
      ),
    );
  }

  void _openFullCover(Novel novel) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: GestureDetector(
          onTap: () => Navigator.pop(ctx),
          child: Center(
            child: BookCover(
              novel: novel,
              width: 240,
              height: 344,
              showBadge: false,
              showProgress: false,
            ),
          ),
        ),
      ),
    );
  }

  void _showStatusPickerSheet(Novel novel, ReaderThemePalette palette) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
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
                    color: palette.mutedText.withValues(alpha: 0.38),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  'Reading status',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              for (final s in ReadingStatus.values)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(
                    novel.status == s
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_outline_rounded,
                    color: novel.status == s ? palette.accent : palette.mutedText,
                  ),
                  title: Text(
                    _statusLabel(s),
                    style: TextStyle(
                      fontWeight: novel.status == s
                          ? FontWeight.w600
                          : FontWeight.normal,
                      color: novel.status == s ? palette.accent : palette.text,
                    ),
                  ),
                  trailing: novel.status == s
                      ? Icon(Icons.check_rounded, color: palette.accent, size: 19)
                      : null,
                  onTap: () {
                    widget.controller.updateNovel(novel.copyWith(status: s));
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showStoryToolsSheet(Novel novel, ReaderThemePalette palette) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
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
                    color: palette.mutedText.withValues(alpha: 0.38),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  'Story tools',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 21,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  'On-device, spoiler-free companions for this book.',
                  style: TextStyle(fontSize: 12.5, color: palette.mutedText),
                ),
              ),
              const SizedBox(height: 12),
              _SheetGroupCard(
                palette: palette,
                children: [
                  _SheetActionRow(
                    palette: palette,
                    icon: Icons.auto_awesome_outlined,
                    label: 'Story so far',
                    subtitle: 'Spoiler-free recap & character mentions',
                    onTap: () {
                      Navigator.pop(ctx);
                      _showStorySoFarSheet(novel);
                    },
                  ),
                  _SheetActionRow(
                    palette: palette,
                    icon: Icons.find_replace_rounded,
                    label: 'Term replacement',
                    subtitle: 'Rename terms for reading & TTS',
                    onTap: () {
                      Navigator.pop(ctx);
                      _showTermReplacementSheet(novel);
                    },
                  ),
                  _SheetActionRow(
                    palette: palette,
                    icon: Icons.people_outline_rounded,
                    label: 'Characters & voices',
                    subtitle: '${novel.characters.length} tracked character(s)',
                    onTap: () {
                      Navigator.pop(ctx);
                      _showCharactersSheet(novel);
                    },
                  ),
                  _SheetActionRow(
                    palette: palette,
                    icon: Icons.translate_rounded,
                    label: 'Translation glossary',
                    subtitle:
                        '${widget.controller.glossaryForNovel(novel.id).length} saved term(s)',
                    onTap: () {
                      Navigator.pop(ctx);
                      _showGlossarySheet(novel);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showChapterSearchSheet(Novel novel, ReaderThemePalette palette) {
    final searchCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final hits = novel.chapters.where((c) {
            if (q.isEmpty) return true;
            final label = (c.translatedTitle ?? c.title).toLowerCase();
            return label.contains(q) || '${c.index + 1}'.contains(q);
          }).toList();
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                10,
                18,
                MediaQuery.of(ctx).viewInsets.bottom + 14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: palette.mutedText.withValues(alpha: 0.38),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    onChanged: (_) => setSheetState(() {}),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search_rounded),
                      hintText: 'Jump to chapter number or title...',
                      filled: true,
                      fillColor: palette.surfaceElevated,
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
                  const SizedBox(height: 10),
                  Expanded(
                    child: hits.isEmpty
                        ? Center(
                            child: Text(
                              'No chapters match "$q".',
                              style: TextStyle(color: palette.mutedText),
                            ),
                          )
                        : ListView.builder(
                            itemCount: hits.length,
                            itemBuilder: (_, i) {
                              final ch = hits[i];
                              return ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                title: Text(
                                  ch.translatedTitle ?? ch.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  ch.isDownloaded && ch.paragraphs.isNotEmpty
                                      ? '${ch.wordCount} words'
                                      : 'Online · tap to fetch',
                                  style: TextStyle(
                                    color: palette.mutedText,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: ch.isRead
                                    ? Icon(
                                        Icons.check_circle_rounded,
                                        color: palette.accent,
                                        size: 18,
                                      )
                                    : Icon(
                                        Icons.chevron_right_rounded,
                                        color: palette.mutedText,
                                        size: 18,
                                      ),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  _openReader(chapterIndex: ch.index);
                                },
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

  void _showBookmarksSheet(Novel novel, ReaderThemePalette palette) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bms = widget.controller.bookmarks
              .where((b) => b.novelId == novel.id)
              .toList();
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.58,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: palette.mutedText.withValues(alpha: 0.38),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    'Bookmarks · ${bms.length}',
                    style: const TextStyle(
                      fontFamily: 'serif',
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: bms.isEmpty
                        ? Center(
                            child: Text(
                              'No bookmarks saved for this book yet.',
                              style: TextStyle(color: palette.mutedText),
                            ),
                          )
                        : ListView.builder(
                            itemCount: bms.length,
                            itemBuilder: (_, i) {
                              final b = bms[i];
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  Icons.bookmark_rounded,
                                  color: palette.accent,
                                ),
                                title: Text(b.label),
                                subtitle: Text(
                                  'Chapter ${b.chapterIndex + 1}'
                                  '${b.preview.isNotEmpty ? ' · ${b.preview}' : ''}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 19),
                                  onPressed: () {
                                    widget.controller.deleteBookmark(b.id);
                                    setSheetState(() {});
                                  },
                                ),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  widget.controller.saveReadingPosition(
                                    novelId: novel.id,
                                    chapterIndex: b.chapterIndex,
                                    paragraphIndex: b.paragraphIndex,
                                  );
                                  _openReader();
                                },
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

  void _showNotebookSheet(Novel novel, ReaderThemePalette palette) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final hls = widget.controller.highlights
              .where((h) => h.novelId == novel.id)
              .toList();
          final notes = widget.controller.chapterNotes
              .where((n) => n.novelId == novel.id)
              .toList()
            ..sort((a, b) => a.chapterIndex.compareTo(b.chapterIndex));
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.68,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: palette.mutedText.withValues(alpha: 0.38),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Notebook',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final md = widget.controller
                              .exportNotebookMarkdown(novel.id);
                          await Clipboard.setData(ClipboardData(text: md));
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Notebook exported as Markdown to clipboard.',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Export .md'),
                      ),
                    ],
                  ),
                  Text(
                    '${hls.length} highlight(s) · ${notes.length} chapter note(s)',
                    style: TextStyle(color: palette.mutedText, fontSize: 12.5),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: hls.isEmpty && notes.isEmpty
                        ? Center(
                            child: Text(
                              'No highlights or chapter notes yet.',
                              style: TextStyle(color: palette.mutedText),
                            ),
                          )
                        : ListView(
                            children: [
                              if (hls.isNotEmpty) ...[
                                Text(
                                  'HIGHLIGHTS',
                                  style: TextStyle(
                                    color: palette.mutedText,
                                    fontSize: 11,
                                    letterSpacing: 1.4,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                for (final h in hls)
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: palette.surfaceElevated,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border(
                                        left: BorderSide(
                                          color: Color(h.color.colorValue),
                                          width: 3,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '"${h.quote}"',
                                          style: const TextStyle(
                                            fontStyle: FontStyle.italic,
                                            height: 1.4,
                                          ),
                                        ),
                                        if (h.note.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            h.note,
                                            style: TextStyle(
                                              color: palette.mutedText,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Text(
                                              'Ch. ${h.chapterIndex + 1}',
                                              style: TextStyle(
                                                color: palette.mutedText,
                                                fontSize: 11.5,
                                              ),
                                            ),
                                            const Spacer(),
                                            IconButton(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              icon: const Icon(
                                                Icons.delete_outline,
                                                size: 17,
                                              ),
                                              onPressed: () {
                                                widget.controller
                                                    .deleteHighlight(h.id);
                                                setSheetState(() {});
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                              if (notes.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'CHAPTER NOTES',
                                  style: TextStyle(
                                    color: palette.mutedText,
                                    fontSize: 11,
                                    letterSpacing: 1.4,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                for (final n in notes)
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: palette.surfaceElevated,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Chapter ${n.chapterIndex + 1}',
                                          style: TextStyle(
                                            color: palette.accent,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(n.text, style: const TextStyle(height: 1.4)),
                                      ],
                                    ),
                                  ),
                              ],
                            ],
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

  void _showCategoryPickerSheet(Novel novel, ReaderThemePalette palette) {
    final cats = widget.controller.categories;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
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
                    color: palette.mutedText.withValues(alpha: 0.38),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  'Add to category',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(
                  Icons.inbox_outlined,
                  color: novel.categoryId == null
                      ? palette.accent
                      : palette.mutedText,
                ),
                title: const Text('Uncategorized'),
                trailing: novel.categoryId == null
                    ? Icon(Icons.check_rounded, color: palette.accent, size: 19)
                    : null,
                onTap: () {
                  widget.controller.assignCategory([novel.id], null);
                  Navigator.pop(ctx);
                },
              ),
              for (final cat in cats)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(
                    Icons.folder_outlined,
                    color: novel.categoryId == cat.id
                        ? palette.accent
                        : palette.mutedText,
                  ),
                  title: Text(cat.name),
                  trailing: novel.categoryId == cat.id
                      ? Icon(Icons.check_rounded, color: palette.accent, size: 19)
                      : null,
                  onTap: () {
                    widget.controller.assignCategory([novel.id], cat.id);
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMoreMenuSheet(Novel novel, ReaderThemePalette palette) {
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
          final pendingCount = _pendingOnlineCount(fresh);
          final catName = widget.controller.categories
              .where((c) => c.id == fresh.categoryId)
              .map((c) => c.name)
              .firstOrNull;
          final domain = _domainLabel(fresh.sourceUrl);

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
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
                  // Top 2-column bento row: Bookmarks + Notebook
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
                              _showBookmarksSheet(fresh, palette);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: palette.surfaceElevated,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: palette.border.withValues(alpha: 0.65),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                  const SizedBox(height: 18),
                                  Text(
                                    'Bookmarks',
                                    style: TextStyle(
                                      color: palette.text,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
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
                              _showNotebookSheet(fresh, palette);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: palette.surfaceElevated,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: palette.border.withValues(alpha: 0.65),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Icon(
                                    Icons.menu_book_outlined,
                                    color: palette.accent,
                                    size: 20,
                                  ),
                                  const SizedBox(height: 14),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Notebook',
                                        style: TextStyle(
                                          color: palette.text,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$hlCount highlights · $noteCount chapter notes',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: palette.mutedText,
                                          fontSize: 12,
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
                  // Grouped Card 1
                  _SheetGroupCard(
                    palette: palette,
                    children: [
                      _SheetActionRow(
                        palette: palette,
                        icon: Icons.edit_outlined,
                        label: 'Edit details',
                        onTap: () {
                          Navigator.pop(ctx);
                          _editMetadata(fresh);
                        },
                      ),
                      _SheetActionRow(
                        palette: palette,
                        icon: Icons.find_replace_rounded,
                        label: 'Term replacement',
                        onTap: () {
                          Navigator.pop(ctx);
                          _showTermReplacementSheet(fresh);
                        },
                      ),
                      _SheetActionRow(
                        palette: palette,
                        icon: Icons.translate_rounded,
                        label: 'Translate title & chapter list',
                        trailing: Switch(
                          value: fresh.showTranslatedTitle,
                          activeThumbColor: palette.accent,
                          onChanged: (enabled) async {
                            if (enabled && fresh.translatedTitle == null) {
                              await widget.controller
                                  .translateNovelTitle(fresh.id);
                            } else {
                              widget.controller.updateNovel(
                                fresh.copyWith(showTranslatedTitle: enabled),
                              );
                            }
                          },
                        ),
                        onTap: () async {
                          final next = !fresh.showTranslatedTitle;
                          if (next && fresh.translatedTitle == null) {
                            await widget.controller
                                .translateNovelTitle(fresh.id);
                          } else {
                            widget.controller.updateNovel(
                              fresh.copyWith(showTranslatedTitle: next),
                            );
                          }
                        },
                      ),
                      _SheetActionRow(
                        palette: palette,
                        icon: Icons.open_in_new_rounded,
                        label: 'Open source page',
                        subtitle: domain,
                        onTap: () {
                          Navigator.pop(ctx);
                          _openSourceBrowser(fresh);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Grouped Card 2
                  _SheetGroupCard(
                    palette: palette,
                    children: [
                      _SheetActionRow(
                        palette: palette,
                        icon: Icons.description_outlined,
                        label: 'Export Notebook (.md)',
                        subtitle: 'Copy highlights, bookmarks & notes',
                        onTap: () async {
                          Navigator.pop(ctx);
                          final md = widget.controller
                              .exportNotebookMarkdown(fresh.id);
                          await Clipboard.setData(ClipboardData(text: md));
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Notebook exported as Markdown to clipboard.',
                              ),
                            ),
                          );
                        },
                      ),
                      _SheetActionRow(
                        palette: palette,
                        icon: Icons.downloading_rounded,
                        label: 'Download all chapters',
                        subtitle: pendingCount > 0
                            ? '$pendingCount online chapter(s) pending'
                            : 'All chapters saved offline',
                        onTap: () {
                          Navigator.pop(ctx);
                          _handleDownloadPending(fresh);
                        },
                      ),
                      _SheetActionRow(
                        palette: palette,
                        icon: Icons.done_all_rounded,
                        label: 'Mark all read',
                        onTap: () {
                          Navigator.pop(ctx);
                          final updatedChapters = fresh.chapters
                              .map((c) => c.copyWith(isRead: true))
                              .toList();
                          widget.controller.updateNovel(
                            fresh.copyWith(
                              chapters: updatedChapters,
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
                      _SheetActionRow(
                        palette: palette,
                        icon: Icons.folder_open_outlined,
                        label: 'Add to category',
                        subtitle: catName ?? 'Uncategorized',
                        onTap: () {
                          Navigator.pop(ctx);
                          _showCategoryPickerSheet(fresh, palette);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Destructive Card 3
                  Container(
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: palette.border.withValues(alpha: 0.65),
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        final messenger = ScaffoldMessenger.of(context);
                        final nav = Navigator.of(context);
                        Navigator.pop(ctx);
                        widget.controller.removeNovel(fresh.id);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Removed "${fresh.displayTitle}".'),
                            action: SnackBarAction(
                              label: 'Undo',
                              onPressed: widget.controller.undoLastRemove,
                            ),
                          ),
                        );
                        nav.pop();
                      },
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 15,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              color: Color(0xFFD9735D),
                              size: 20,
                            ),
                            SizedBox(width: 14),
                            Text(
                              'Remove from library',
                              style: TextStyle(
                                color: Color(0xFFD9735D),
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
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

  void _editMetadata(Novel novel) {
    final titleCtrl = TextEditingController(text: novel.title);
    final authorCtrl = TextEditingController(text: novel.author);
    final synCtrl = TextEditingController(text: novel.synopsis);
    final tagsCtrl = TextEditingController(text: novel.tags.join(', '));
    var status = novel.status;
    var rtl = novel.rtl;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Edit details'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: authorCtrl,
                  decoration: const InputDecoration(labelText: 'Author'),
                ),
                TextField(
                  controller: synCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Synopsis'),
                ),
                TextField(
                  controller: tagsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tags (comma separated)',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<ReadingStatus>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: ReadingStatus.values
                      .map(
                        (s) => DropdownMenuItem(
                          value: s,
                          child: Text(_statusLabel(s)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => status = v);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Right-to-Left (RTL)'),
                  value: rtl,
                  onChanged: (v) => setDialogState(() => rtl = v),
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
                widget.controller.updateNovel(
                  novel.copyWith(
                    title: titleCtrl.text.trim().isEmpty
                        ? novel.title
                        : titleCtrl.text.trim(),
                    author: authorCtrl.text.trim().isEmpty
                        ? novel.author
                        : authorCtrl.text.trim(),
                    synopsis: synCtrl.text.trim(),
                    tags: tagsCtrl.text
                        .split(',')
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .toList(),
                    status: status,
                    rtl: rtl,
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showTermReplacementSheet(Novel novel) {
    final patCtrl = TextEditingController();
    final repCtrl = TextEditingController();
    final bulkCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final rules = widget.controller.termsForNovel(novel.id);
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
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Term replacement',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 21,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          final exported =
                              widget.controller.exportTermsTxt(novel.id);
                          Clipboard.setData(ClipboardData(text: exported));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Copied .txt rules to clipboard.'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('Export'),
                      ),
                    ],
                  ),
                  const Text(
                    'Applied to both reading display and TTS pronunciation.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: patCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Find',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: repCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Replace with',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle),
                        onPressed: () {
                          if (patCtrl.text.trim().isEmpty) return;
                          widget.controller.addTermRule(
                            TermRule(
                              id: 'term-${DateTime.now().microsecondsSinceEpoch}',
                              novelId: novel.id,
                              pattern: patCtrl.text.trim(),
                              replacement: repCtrl.text.trim(),
                              enabled: true,
                            ),
                          );
                          patCtrl.clear();
                          repCtrl.clear();
                          setSheetState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final r in rules)
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: r.enabled,
                      onChanged: (v) {
                        widget.controller.updateTermRule(r.copyWith(enabled: v));
                        setSheetState(() {});
                      },
                      title: Text('${r.pattern}  →  ${r.replacement}'),
                      secondary: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () {
                          widget.controller.deleteTermRule(r.id);
                          setSheetState(() {});
                        },
                      ),
                    ),
                  const Divider(height: 24),
                  const Text(
                    'Import .txt list (one word=replacement per line)',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: bulkCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'oldName=NewName\nQi=Spirit Energy',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton(
                      onPressed: () {
                        final count = widget.controller
                            .importTermsTxt(novel.id, bulkCtrl.text);
                        bulkCtrl.clear();
                        setSheetState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Imported $count replacement rules.'),
                          ),
                        );
                      },
                      child: const Text('Import lines'),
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

  void _showStorySoFarSheet(Novel novel) {
    final askCtrl = TextEditingController();
    var answers = <({int chapterIndex, String chapterTitle, String snippet})>[];
    final recap = widget.controller.recapService.buildRecap(novel);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final palette = ReaderThemePalette.resolve(
            widget.controller.settings,
            systemBrightness: MediaQuery.platformBrightnessOf(ctx),
          );
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.78,
            child: Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: ListView(
                children: [
                  const Text(
                    'Story so far',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: palette.accent.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.auto_awesome, color: palette.accent, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            recap.welcomeBackLine,
                            style: const TextStyle(fontSize: 13.5, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Ask (spoiler-free)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: askCtrl,
                          decoration: const InputDecoration(
                            hintText:
                                'Ask about people, items, or clues read so far...',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          setSheetState(() {
                            answers = widget.controller.recapService
                                .answerQuestion(novel, askCtrl.text);
                          });
                        },
                        child: const Text('Ask'),
                      ),
                    ],
                  ),
                  for (final hit in answers)
                    Card(
                      margin: const EdgeInsets.only(top: 8),
                      child: ListTile(
                        title: Text(
                          hit.chapterTitle,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(hit.snippet),
                      ),
                    ),
                  const SizedBox(height: 18),
                  const Text(
                    'People & places',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  for (final e in recap.entities)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 15,
                        backgroundColor: palette.accent.withValues(alpha: 0.2),
                        child: Text(e.name.characters.first),
                      ),
                      title: Text(e.name),
                      subtitle: Text(
                        [
                          '${e.mentions} mentions',
                          'from Ch. ${e.firstChapterIndex + 1}',
                          if (e.gender != null) e.gender!.name,
                          if (e.note != null && e.note!.isNotEmpty) e.note!,
                        ].join(' · '),
                      ),
                    ),
                  const SizedBox(height: 14),
                  const Text(
                    'Chapter recap',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  for (final s in recap.chapterSummaries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        s,
                        style: const TextStyle(fontSize: 13, height: 1.45),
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

  void _showCharactersSheet(Novel novel) {
    final nameCtrl = TextEditingController();
    final aliasCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var gender = CharacterGender.unknown;
    String? voiceId;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final fresh = widget.controller.novelById(novel.id) ?? novel;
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
                    'Characters & voices',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final ch in fresh.characters)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${ch.name} (${ch.gender.name})'),
                      subtitle: Text([
                        if (ch.aliases.isNotEmpty)
                          'Aliases: ${ch.aliases.join(", ")}',
                        if (ch.notes.isNotEmpty) ch.notes,
                        if (ch.voiceId != null)
                          'Voice: ${VoiceCatalog.byId(ch.voiceId!).name}',
                      ].join('\n')),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          widget.controller.deleteCharacter(fresh.id, ch.id);
                          setSheetState(() {});
                        },
                      ),
                    ),
                  const Divider(),
                  TextField(
                    controller: nameCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Character name'),
                  ),
                  TextField(
                    controller: aliasCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Aliases (comma separated)',
                    ),
                  ),
                  TextField(
                    controller: noteCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Private note'),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<CharacterGender>(
                          initialValue: gender,
                          decoration: const InputDecoration(
                            labelText: 'Pronoun / gender',
                          ),
                          items: CharacterGender.values
                              .map(
                                (g) => DropdownMenuItem(
                                  value: g,
                                  child: Text(g.name),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setSheetState(() => gender = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String?>(
                          initialValue: voiceId,
                          decoration: const InputDecoration(labelText: 'Voice'),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('Default'),
                            ),
                            ...VoiceCatalog.voices.map(
                              (v) => DropdownMenuItem(
                                value: v.id,
                                child: Text(v.name),
                              ),
                            ),
                          ],
                          onChanged: (v) => setSheetState(() => voiceId = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: () {
                        if (nameCtrl.text.trim().isEmpty) return;
                        widget.controller.upsertCharacter(
                          fresh.id,
                          CharacterNote(
                            id: 'char-${DateTime.now().microsecondsSinceEpoch}',
                            name: nameCtrl.text.trim(),
                            aliases: aliasCtrl.text
                                .split(',')
                                .map((e) => e.trim())
                                .where((e) => e.isNotEmpty)
                                .toList(),
                            gender: gender,
                            notes: noteCtrl.text.trim(),
                            voiceId: voiceId,
                          ),
                        );
                        nameCtrl.clear();
                        aliasCtrl.clear();
                        noteCtrl.clear();
                        setSheetState(() {});
                      },
                      child: const Text('Add character'),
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

  void _showGlossarySheet(Novel novel) {
    final srcCtrl = TextEditingController();
    final dstCtrl = TextEditingController();
    final selected = <String>{};

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final entries = widget.controller.glossaryForNovel(novel.id);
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
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Translation glossary',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 21,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (selected.isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            widget.controller.deleteGlossaryEntries(selected);
                            selected.clear();
                            setSheetState(() {});
                          },
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: Text('Delete (${selected.length})'),
                        ),
                    ],
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Manual glossary edits only'),
                    subtitle: const Text('Prevents automatic translation bloat'),
                    value: widget.controller.settings.manualGlossaryOnly,
                    onChanged: (v) {
                      widget.controller.updateSettings(
                        widget.controller.settings
                            .copyWith(manualGlossaryOnly: v),
                      );
                      setSheetState(() {});
                    },
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: srcCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Source term',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: dstCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Target term',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle),
                        onPressed: () {
                          if (srcCtrl.text.trim().isEmpty ||
                              dstCtrl.text.trim().isEmpty) {
                            return;
                          }
                          widget.controller.addGlossaryEntry(
                            GlossaryEntry(
                              id: 'gl-${DateTime.now().microsecondsSinceEpoch}',
                              novelId: novel.id,
                              sourceTerm: srcCtrl.text.trim(),
                              targetTerm: dstCtrl.text.trim(),
                              isManual: true,
                            ),
                          );
                          srcCtrl.clear();
                          dstCtrl.clear();
                          setSheetState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final g in entries)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: selected.contains(g.id),
                      onChanged: (checked) {
                        setSheetState(() {
                          if (checked == true) {
                            selected.add(g.id);
                          } else {
                            selected.remove(g.id);
                          }
                        });
                      },
                      title: Text('${g.sourceTerm}  →  ${g.targetTerm}'),
                      subtitle: Text(
                        g.locked
                            ? 'Locked'
                            : (g.ignored ? 'Ignored' : g.category),
                      ),
                      secondary: IconButton(
                        tooltip: g.locked ? 'Unlock' : 'Lock term',
                        icon: Icon(
                          g.locked ? Icons.lock : Icons.lock_open,
                          size: 18,
                        ),
                        onPressed: () {
                          widget.controller.updateGlossaryEntry(
                            g.copyWith(locked: !g.locked),
                          );
                          setSheetState(() {});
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

  Widget _buildBackdrop(Novel novel, ReaderThemePalette palette) {
    final coverUrl = novel.coverUrl?.trim() ?? '';
    final hasRemoteCover = _isRemoteUrl(coverUrl);
    final baseColor = Color(novel.coverColorValue);

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: 350,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: hasRemoteCover
                  ? Image.network(
                      coverUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color.lerp(baseColor, Colors.white, 0.08)!,
                              Color.lerp(baseColor, Colors.black, 0.48)!,
                            ],
                          ),
                        ),
                      ),
                    )
                  : DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.lerp(baseColor, Colors.white, 0.10)!,
                            Color.lerp(baseColor, Colors.black, 0.50)!,
                          ],
                        ),
                      ),
                    ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.55, 1.0],
                colors: [
                  palette.background.withValues(alpha: 0.42),
                  palette.background.withValues(alpha: 0.78),
                  palette.background,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCell({
    required ReaderThemePalette palette,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.mutedText,
                fontSize: 10.5,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: valueColor ?? palette.text,
                fontSize: 16.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final novel = widget.controller.novelById(widget.novelId);
        if (novel == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Novel not found.')),
          );
        }
        final palette = ReaderThemePalette.resolve(
          widget.controller.settings,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );
        final darkOnAccent = palette.accent.computeLuminance() > 0.35
            ? const Color(0xFF14120F)
            : Colors.white;
        final bottomInset = MediaQuery.paddingOf(context).bottom;

        final isRemoteNovel = _isRemoteUrl(novel.sourceUrl);
        final savedCount = novel.chapters
            .where((c) => c.isDownloaded && c.paragraphs.isNotEmpty)
            .length;
        final pendingCount = _pendingOnlineCount(novel);
        final targetChNum = novel.chapters.isEmpty
            ? 1
            : (novel.lastChapterIndex + 1).clamp(1, novel.chapters.length);

        final ordered = _reverseChapters
            ? novel.chapters.reversed.toList()
            : novel.chapters;
        final filtered = ordered.where((c) {
          return switch (_chapterFilter) {
            'Unread' => !c.isRead,
            'Read' => c.isRead,
            'Saved' => c.isDownloaded && c.paragraphs.isNotEmpty,
            _ => true,
          };
        }).toList();

        final groupCount = (filtered.length / 100).ceil().clamp(1, 999);
        final safeGroup = _groupIndex.clamp(0, groupCount - 1);
        final start = safeGroup * 100;
        final end = (start + 100).clamp(0, filtered.length);
        final slice = filtered.isEmpty
            ? const <Chapter>[]
            : filtered.sublist(start, end);

        final synopsisText = novel.displaySynopsis.trim().isEmpty
            ? 'No synopsis available yet.'
            : novel.displaySynopsis.trim();

        return Scaffold(
          backgroundColor: palette.background,
          body: Stack(
            children: [
              _buildBackdrop(novel, palette),
              ListView(
                padding: EdgeInsets.only(bottom: 108 + bottomInset),
                children: [
                  SafeArea(
                    bottom: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Floating circular top navigation bar matching 1ke89z.jpg
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                          child: Row(
                            children: [
                              _CircleIconButton(
                                palette: palette,
                                tooltip: 'Back',
                                icon: Icons.chevron_left_rounded,
                                onTap: () => Navigator.of(context).pop(),
                              ),
                              const Spacer(),
                              _CircleIconButton(
                                palette: palette,
                                tooltip: 'Story so far',
                                icon: Icons.auto_stories_outlined,
                                iconSize: 19,
                                onTap: () => _showStorySoFarSheet(novel),
                              ),
                              const SizedBox(width: 8),
                              _CircleIconButton(
                                palette: palette,
                                tooltip: 'Search chapters',
                                icon: Icons.manage_search_rounded,
                                iconSize: 20,
                                onTap: () =>
                                    _showChapterSearchSheet(novel, palette),
                              ),
                              const SizedBox(width: 8),
                              _CircleIconButton(
                                palette: palette,
                                tooltip: 'Copy link or details',
                                icon: Icons.ios_share_rounded,
                                iconSize: 18,
                                onTap: () async {
                                  final share = isRemoteNovel
                                      ? novel.sourceUrl!.trim()
                                      : '${novel.displayTitle} — ${novel.author}';
                                  await Clipboard.setData(
                                    ClipboardData(text: share),
                                  );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        isRemoteNovel
                                            ? 'Copied source link to clipboard.'
                                            : 'Copied book details to clipboard.',
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(width: 8),
                              _CircleIconButton(
                                palette: palette,
                                tooltip: 'More options',
                                icon: Icons.more_horiz_rounded,
                                iconSize: 20,
                                onTap: () =>
                                    _showMoreMenuSheet(novel, palette),
                              ),
                            ],
                          ),
                        ),
                        // Cover + title + author + Set status pill
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              GestureDetector(
                                onTap: () => _openFullCover(novel),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    boxShadow: [
                                      BoxShadow(
                                        color:
                                            Colors.black.withValues(alpha: 0.45),
                                        blurRadius: 18,
                                        offset: const Offset(0, 8),
                                      ),
                                    ],
                                  ),
                                  child: BookCover(
                                    novel: novel,
                                    width: 114,
                                    height: 164,
                                    showBadge: false,
                                    showProgress: false,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      novel.displayTitle,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      textDirection: novel.rtl
                                          ? TextDirection.rtl
                                          : TextDirection.ltr,
                                      style: TextStyle(
                                        fontFamily: 'serif',
                                        color: palette.text,
                                        fontSize: 23,
                                        fontWeight: FontWeight.w500,
                                        height: 1.16,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      novel.author,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: palette.mutedText,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Material(
                                      color: Colors.black
                                          .withValues(alpha: 0.25),
                                      borderRadius: BorderRadius.circular(20),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(20),
                                        onTap: () => _showStatusPickerSheet(
                                          novel,
                                          palette,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 7,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            border: Border.all(
                                              color: palette.border
                                                  .withValues(alpha: 0.9),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                novel.status ==
                                                        ReadingStatus.planToRead
                                                    ? Icons.bookmark_add_outlined
                                                    : Icons.bookmark_rounded,
                                                size: 15,
                                                color: novel.status ==
                                                        ReadingStatus.planToRead
                                                    ? palette.mutedText
                                                    : palette.accent,
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  _statusPillLabel(
                                                    novel.status,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: palette.mutedText,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Icon(
                                                Icons
                                                    .keyboard_arrow_down_rounded,
                                                size: 16,
                                                color: palette.mutedText,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 3-column CHAPTERS | READ | STATUS stats bar
                  Container(
                    margin: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: palette.border.withValues(alpha: 0.65),
                        ),
                        bottom: BorderSide(
                          color: palette.border.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          _buildStatCell(
                            palette: palette,
                            label: 'CHAPTERS',
                            value: '${novel.chapters.length}',
                          ),
                          VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: palette.border.withValues(alpha: 0.65),
                          ),
                          _buildStatCell(
                            palette: palette,
                            label: 'READ',
                            value: '${novel.readChaptersCount}',
                            valueColor: palette.accent,
                          ),
                          VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: palette.border.withValues(alpha: 0.65),
                          ),
                          _buildStatCell(
                            palette: palette,
                            label: 'STATUS',
                            value: _statsStatusValue(novel.status),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // 2-pill action row (Story tools | Source [1])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ActionPillButton(
                            palette: palette,
                            icon: Icons.auto_stories_outlined,
                            label: 'Story tools',
                            onTap: () => _showStoryToolsSheet(novel, palette),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ActionPillButton(
                            palette: palette,
                            icon: Icons.dns_outlined,
                            label: 'Source',
                            badgeCount: isRemoteNovel ? 1 : 0,
                            onTap: () => _openSourceBrowser(novel),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Italic serif synopsis with expandable Show more / Show less
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final synStyle = TextStyle(
                          fontFamily: 'serif',
                          fontStyle: FontStyle.italic,
                          fontSize: 15,
                          height: 1.52,
                          color: palette.text.withValues(alpha: 0.88),
                        );
                        final painter = TextPainter(
                          text: TextSpan(text: synopsisText, style: synStyle),
                          maxLines: 4,
                          textDirection: novel.rtl
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                        )..layout(maxWidth: constraints.maxWidth);
                        final overflows = painter.didExceedMaxLines;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              synopsisText,
                              textDirection: novel.rtl
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,
                              maxLines: _synopsisExpanded ? null : 4,
                              overflow: _synopsisExpanded
                                  ? TextOverflow.visible
                                  : TextOverflow.fade,
                              style: synStyle,
                            ),
                            if (overflows || _synopsisExpanded)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: GestureDetector(
                                  onTap: () => setState(
                                    () => _synopsisExpanded = !_synopsisExpanded,
                                  ),
                                  child: Text(
                                    _synopsisExpanded
                                        ? 'Show less'
                                        : 'Show more',
                                    style: TextStyle(
                                      fontFamily: 'serif',
                                      fontStyle: FontStyle.italic,
                                      fontSize: 14,
                                      color: palette.accent,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  // Chapters · N header + Go to ch. X + sort + refresh
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Chapters',
                              style: TextStyle(
                                fontFamily: 'serif',
                                fontSize: 21.5,
                                fontWeight: FontWeight.w600,
                                color: palette.text,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '· ${novel.chapters.length}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.mutedText,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            if (novel.chapters.isNotEmpty)
                              InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () => _openReader(
                                  chapterIndex: targetChNum - 1,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.surfaceElevated,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: palette.border
                                          .withValues(alpha: 0.7),
                                    ),
                                  ),
                                  child: Text(
                                    'Go to ch. $targetChNum',
                                    style: TextStyle(
                                      color: palette.accent,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(width: 8),
                            _SquareIconButton(
                              palette: palette,
                              tooltip: _reverseChapters
                                  ? 'Sort oldest first'
                                  : 'Sort newest first',
                              icon: _reverseChapters
                                  ? Icons.arrow_upward_rounded
                                  : Icons.sort_rounded,
                              onTap: () => setState(
                                () => _reverseChapters = !_reverseChapters,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _SquareIconButton(
                              palette: palette,
                              tooltip: 'Check updates',
                              icon: Icons.refresh_rounded,
                              busy: _checkingUpdates,
                              onTap: _checkingUpdates
                                  ? null
                                  : () => _handleRefresh(novel),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              Icons.sync_rounded,
                              size: 13.5,
                              color: palette.mutedText,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                isRemoteNovel
                                    ? 'Updates from ${_domainLabel(novel.sourceUrl)} · $savedCount saved'
                                    : 'Local offline copy · ${novel.totalWords} words',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.mutedText,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_downloading) ...[
                          const SizedBox(height: 10),
                          LinearProgressIndicator(
                            value: _downloadTotal > 0
                                ? _downloadDone / _downloadTotal
                                : null,
                            backgroundColor: palette.border,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(palette.accent),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Downloading chapters $_downloadDone / $_downloadTotal...',
                                  style: TextStyle(
                                    color: palette.mutedText,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 0,
                                  ),
                                ),
                                onPressed:
                                    widget.controller.cancelBatchDownload,
                                child: const Text(
                                  'Cancel',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),
                        // Range accordion header + filter dropdown
                        Row(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: groupCount > 1
                                  ? () => setState(
                                        () =>
                                            _showRangeChips = !_showRangeChips,
                                      )
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                  horizontal: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      filtered.isEmpty
                                          ? 'No chapters'
                                          : 'Ch ${start + 1} - $end',
                                      style: TextStyle(
                                        color: palette.text,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                    if (groupCount > 1) ...[
                                      const SizedBox(width: 4),
                                      Icon(
                                        _showRangeChips
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                        size: 16,
                                        color: palette.mutedText,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            const Spacer(),
                            PopupMenuButton<String>(
                              color: palette.surfaceElevated,
                              onSelected: (v) => setState(() {
                                _chapterFilter = v;
                                _groupIndex = 0;
                              }),
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'All', child: Text('All chapters')),
                                PopupMenuItem(value: 'Unread', child: Text('Unread only')),
                                PopupMenuItem(value: 'Read', child: Text('Read only')),
                                PopupMenuItem(value: 'Saved', child: Text('Saved offline')),
                              ],
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                  horizontal: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _chapterFilter == 'All'
                                          ? 'All'
                                          : _filterLabel(_chapterFilter),
                                      style: TextStyle(
                                        color: palette.mutedText,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      size: 16,
                                      color: palette.mutedText,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_showRangeChips && groupCount > 1) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (var g = 0; g < groupCount; g++)
                                ChoiceChip(
                                  label: Text(
                                    '${g * 100 + 1}-${((g + 1) * 100).clamp(0, filtered.length)}',
                                  ),
                                  selected: safeGroup == g,
                                  onSelected: (_) =>
                                      setState(() => _groupIndex = g),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 6),
                        if (slice.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: Text(
                                'No chapters match this filter.',
                                style: TextStyle(color: palette.mutedText),
                              ),
                            ),
                          )
                        else
                          for (final ch in slice)
                            Column(
                              children: [
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  leading: IconButton(
                                    tooltip:
                                        ch.isRead ? 'Mark unread' : 'Mark read',
                                    icon: Icon(
                                      ch.isRead
                                          ? Icons.check_circle_rounded
                                          : Icons.radio_button_unchecked,
                                      size: 20,
                                      color: ch.isRead
                                          ? palette.accent
                                          : palette.mutedText,
                                    ),
                                    onPressed: () =>
                                        widget.controller.setChapterRead(
                                      novel.id,
                                      ch.index,
                                      !ch.isRead,
                                    ),
                                  ),
                                  title: Text(
                                    ch.translatedTitle ?? ch.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textDirection: novel.rtl
                                        ? TextDirection.rtl
                                        : TextDirection.ltr,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: ch.isRead
                                          ? palette.mutedText
                                          : (ch.index == novel.lastChapterIndex
                                              ? palette.accent
                                              : palette.text),
                                      fontWeight:
                                          ch.index == novel.lastChapterIndex
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                    ),
                                  ),
                                  subtitle: Text(
                                    ch.isDownloaded && ch.paragraphs.isNotEmpty
                                        ? '${ch.wordCount} words · ~${ch.estimatedMinutes()} min'
                                        : 'Online · tap to fetch',
                                    style: TextStyle(
                                      color: palette.mutedText,
                                      fontSize: 12,
                                    ),
                                  ),
                                  trailing: Icon(
                                    ch.isDownloaded && ch.paragraphs.isNotEmpty
                                        ? Icons.chevron_right_rounded
                                        : Icons.cloud_download_outlined,
                                    size: ch.isDownloaded &&
                                            ch.paragraphs.isNotEmpty
                                        ? 20
                                        : 18,
                                    color: ch.isDownloaded &&
                                            ch.paragraphs.isNotEmpty
                                        ? palette.mutedText
                                        : palette.accent,
                                  ),
                                  onTap: () =>
                                      _openReader(chapterIndex: ch.index),
                                ),
                                Divider(
                                  height: 1,
                                  thickness: 0.5,
                                  color: palette.border.withValues(alpha: 0.35),
                                ),
                              ],
                            ),
                      ],
                    ),
                  ),
                ],
              ),
              // Floating bottom action bar: Listen | ▶ Continue Ch.X | Download
              Positioned(
                left: 16,
                right: 16,
                bottom: 14 + bottomInset,
                child: Row(
                  children: [
                    _FloatingCircleCta(
                      palette: palette,
                      tooltip: 'Listen',
                      icon: Icons.headphones_rounded,
                      iconColor: palette.accent,
                      onTap: () {
                        widget.controller.startTts(
                          novelId: novel.id,
                          chapterIndex: novel.lastChapterIndex,
                          paragraphIndex: novel.lastParagraphIndex,
                        );
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ListeningScreen(
                              controller: widget.controller,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accent,
                            foregroundColor: darkOnAccent,
                            elevation: 6,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(26),
                            ),
                          ),
                          onPressed: () => _openReader(),
                          icon: const Icon(Icons.play_arrow_rounded, size: 22),
                          label: Text(
                            novel.progress > 0
                                ? 'Continue Ch.$targetChNum'
                                : 'Start reading',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    _FloatingCircleCta(
                      palette: palette,
                      tooltip: _downloading
                          ? 'Downloading $_downloadDone/$_downloadTotal'
                          : (pendingCount > 0
                              ? 'Download all chapters ($pendingCount pending)'
                              : 'All chapters saved offline'),
                      icon: Icons.cloud_download_outlined,
                      iconColor:
                          pendingCount > 0 ? palette.text : palette.mutedText,
                      busy: _downloading,
                      onTap: _downloading
                          ? null
                          : () => _handleDownloadPending(novel),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.palette,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.iconSize = 22,
  });

  final ReaderThemePalette palette;
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.surface.withValues(alpha: 0.72),
        shape: CircleBorder(
          side: BorderSide(color: palette.border.withValues(alpha: 0.6)),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: iconSize, color: palette.text),
          ),
        ),
      ),
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({
    required this.palette,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.busy = false,
  });

  final ReaderThemePalette palette;
  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.border.withValues(alpha: 0.7)),
            ),
            child: Center(
              child: busy
                  ? SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.accent,
                      ),
                    )
                  : Icon(icon, size: 17, color: palette.mutedText),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionPillButton extends StatelessWidget {
  const _ActionPillButton({
    required this.palette,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badgeCount,
  });

  final ReaderThemePalette palette;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int? badgeCount;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.border.withValues(alpha: 0.65)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 17, color: palette.accent),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (badgeCount != null && badgeCount! > 0)
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.accent.withValues(alpha: 0.16),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: TextStyle(
                      color: palette.accent,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingCircleCta extends StatelessWidget {
  const _FloatingCircleCta({
    required this.palette,
    required this.tooltip,
    required this.icon,
    required this.iconColor,
    required this.onTap,
    this.busy = false,
  });

  final ReaderThemePalette palette;
  final String tooltip;
  final IconData icon;
  final Color iconColor;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.surface.withValues(alpha: 0.94),
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.5),
        shape: CircleBorder(
          side: BorderSide(color: palette.border.withValues(alpha: 0.75)),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Center(
              child: busy
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.accent,
                      ),
                    )
                  : Icon(icon, size: 22, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetGroupCard extends StatelessWidget {
  const _SheetGroupCard({
    required this.palette,
    required this.children,
  });

  final ReaderThemePalette palette;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border.withValues(alpha: 0.65)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 0.7,
                color: palette.border.withValues(alpha: 0.55),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SheetActionRow extends StatelessWidget {
  const _SheetActionRow({
    required this.palette,
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.trailing,
  });

  final ReaderThemePalette palette;
  final IconData icon;
  final String label;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: trailing != null ? 8 : 14,
        ),
        child: Row(
          children: [
            Icon(icon, color: palette.accent, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.mutedText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
