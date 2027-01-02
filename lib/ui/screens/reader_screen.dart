import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../models/annotations.dart';
import '../../models/novel.dart';
import '../../models/settings.dart';
import '../../services/tts_engine.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/reader_background.dart';
import '../widgets/reader_display_sheet.dart';
import '../widgets/reader_translate_sheet.dart';
import '../widgets/webview_html_loader.dart';
import 'in_app_browser_screen.dart';
import 'listening_screen.dart';
import 'reader_settings_screen.dart';
import 'settings_subscreens.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.controller,
    required this.novelId,
  });

  final AppController controller;
  final String novelId;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  late PageController _pageController;
  Timer? _autoTurnTimer;
  Timer? _clockTimer;
  DateTime _now = DateTime.now();
  bool _chromeVisible = false;
  int _currentChapterIndex = 0;
  int _currentParagraphIndex = 0;
  int _currentPageIndex = 0;
  bool _translatingPara = false;
  bool _fetchingChapter = false;
  String? _fetchError;
  String? _webFallbackUrl;
  int? _webFallbackChIdx;

  @override
  void initState() {
    super.initState();
    final novel = widget.controller.novelById(widget.novelId);
    _currentChapterIndex = novel?.lastChapterIndex ?? 0;
    _currentParagraphIndex = novel?.lastParagraphIndex ?? 0;
    _pageController = PageController();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _syncAutoTurnTimer();
    unawaited(_ensureChapterLoaded(_currentChapterIndex));
  }

  @override
  void dispose() {
    _autoTurnTimer?.cancel();
    _clockTimer?.cancel();
    _scrollController.dispose();
    _pageController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool _isRemoteUrl(String? url) {
    final u = url?.trim() ?? '';
    return u.startsWith('http://') || u.startsWith('https://');
  }

  Future<void> _ensureChapterLoaded(int chIdx, {bool force = false}) async {
    final novel = widget.controller.novelById(widget.novelId);
    if (novel == null || chIdx < 0 || chIdx >= novel.chapters.length) return;
    final ch = novel.chapters[chIdx];
    final hasRemote = _isRemoteUrl(ch.sourceUrl);
    if (!hasRemote) {
      if (mounted &&
          (_fetchingChapter || _fetchError != null || _webFallbackUrl != null)) {
        setState(() {
          _fetchingChapter = false;
          _fetchError = null;
          _webFallbackUrl = null;
          _webFallbackChIdx = null;
        });
      }
      return;
    }
    if (!force && ch.isDownloaded && ch.paragraphs.isNotEmpty) return;

    if (mounted) {
      setState(() {
        _fetchingChapter = true;
        _fetchError = null;
        _webFallbackUrl = null;
        _webFallbackChIdx = null;
      });
    }
    try {
      final fetched = await widget.controller.fetchChapterIfNeeded(
        widget.novelId,
        chIdx,
        force: force,
      );
      if (fetched.paragraphs.isEmpty && supportsEmbeddedWebView) {
        if (mounted && _currentChapterIndex == chIdx) {
          setState(() {
            _webFallbackUrl = ch.sourceUrl;
            _webFallbackChIdx = chIdx;
          });
        }
        return;
      }
      if (mounted && _currentChapterIndex == chIdx) {
        setState(() {
          _fetchingChapter = false;
          _fetchError = null;
        });
      }
    } catch (e) {
      if (supportsEmbeddedWebView && mounted && _currentChapterIndex == chIdx) {
        setState(() {
          _fetchingChapter = true;
          _fetchError = null;
          _webFallbackUrl = ch.sourceUrl;
          _webFallbackChIdx = chIdx;
        });
        return;
      }
      if (mounted && _currentChapterIndex == chIdx) {
        setState(() {
          _fetchingChapter = false;
          _fetchError = e.toString();
        });
      }
    }
  }

  void _syncAutoTurnTimer() {
    _autoTurnTimer?.cancel();
    final s = widget.controller.settings;
    if (!s.autoTurnEnabled || s.readingMode == ReadingMode.scroll) return;
    _autoTurnTimer = Timer.periodic(
      Duration(seconds: s.autoTurnSeconds),
      (_) {
        if (!mounted || !_pageController.hasClients) return;
        _stepPage(1);
      },
    );
  }

  void _stepPage(int delta) {
    final s = widget.controller.settings;
    if (s.readingMode == ReadingMode.scroll) {
      if (!_scrollController.hasClients) return;
      final step = (MediaQuery.sizeOf(context).height * s.tapScrollFraction)
          .clamp(180.0, 900.0);
      final target = (_scrollController.offset + delta * step)
          .clamp(0.0, _scrollController.position.maxScrollExtent);
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    if (!_pageController.hasClients) return;
    final next = _currentPageIndex + delta;
    if (next < 0) return;
    _pageController.animateToPage(
      next,
      duration: Duration(
        milliseconds: s.pageEffect == 'curl' || s.readingMode == ReadingMode.curl
            ? 420
            : 260,
      ),
      curve: Curves.easeInOutCubic,
    );
  }

  void _persistPosition(int chIdx, int pIdx) {
    _currentChapterIndex = chIdx;
    _currentParagraphIndex = pIdx;
    widget.controller.saveReadingPosition(
      novelId: widget.novelId,
      chapterIndex: chIdx,
      paragraphIndex: pIdx,
    );
  }

  void _goToChapter(int nextIdx) {
    final novel = widget.controller.novelById(widget.novelId);
    if (novel == null || nextIdx < 0 || nextIdx >= novel.chapters.length) return;
    if (widget.controller.settings.vibrateOnPageTurn) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _currentChapterIndex = nextIdx;
      _currentParagraphIndex = 0;
      _currentPageIndex = 0;
      _fetchError = null;
    });
    _persistPosition(nextIdx, 0);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    if (_pageController.hasClients) _pageController.jumpToPage(0);
    unawaited(_ensureChapterLoaded(nextIdx));
  }

  void _switchReadingMode(ReadingMode next) {
    final prev = _currentParagraphIndex;
    _syncAutoTurnTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final novel = widget.controller.novelById(widget.novelId);
      if (novel == null || novel.chapters.isEmpty) return;
      final ch = novel.chapters[_currentChapterIndex];
      if (next == ReadingMode.scroll && _scrollController.hasClients) {
        final fraction =
            ch.paragraphs.isEmpty ? 0.0 : prev / ch.paragraphs.length;
        final target = _scrollController.position.maxScrollExtent * fraction;
        _scrollController.jumpTo(
          target.clamp(0.0, _scrollController.position.maxScrollExtent),
        );
      } else if (_pageController.hasClients) {
        final pages = _paginateParagraphs(
          ch.paragraphs,
          next == ReadingMode.dualPage ? 4 : 3,
        );
        final pageIdx = _pageContainingParagraph(pages, prev);
        _pageController.jumpToPage(pageIdx);
      }
    });
  }

  List<List<int>> _paginateParagraphs(List<String> paragraphs, int perPage) {
    if (paragraphs.isEmpty) return const [[]];
    final pages = <List<int>>[];
    for (var i = 0; i < paragraphs.length; i += perPage) {
      final end = (i + perPage).clamp(0, paragraphs.length);
      pages.add([for (var j = i; j < end; j++) j]);
    }
    return pages;
  }

  int _pageContainingParagraph(List<List<int>> pages, int paragraphIndex) {
    for (var i = 0; i < pages.length; i++) {
      if (pages[i].contains(paragraphIndex)) return i;
    }
    return 0;
  }

  void _toggleQuickBookmark(Novel novel, Chapter chapter) {
    final existing = widget.controller.bookmarks
        .where(
          (b) =>
              b.novelId == novel.id &&
              b.chapterIndex == chapter.index &&
              b.paragraphIndex == _currentParagraphIndex,
        )
        .firstOrNull;
    if (existing != null) {
      widget.controller.deleteBookmark(existing.id);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Removed bookmark at current position.')),
      );
      return;
    }
    final preview = chapter.paragraphs.isEmpty
        ? ''
        : chapter.paragraphs[_currentParagraphIndex
                .clamp(0, chapter.paragraphs.length - 1)]
            .trim();
    widget.controller.addBookmark(
      novelId: novel.id,
      chapterIndex: chapter.index,
      paragraphIndex: _currentParagraphIndex,
      label: '${chapter.title} · ¶${_currentParagraphIndex + 1}',
      preview: preview.length > 72 ? '${preview.substring(0, 72)}…' : preview,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Bookmarked ${chapter.title}.')),
    );
  }

  Future<void> _openSourceBrowser(Novel novel, Chapter chapter, int chIdx) async {
    final url = chapter.sourceUrl?.trim() ?? novel.sourceUrl?.trim() ?? '';
    if (!_isRemoteUrl(url)) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InAppBrowserScreen(
          controller: widget.controller,
          initialUrl: url,
          sourceName: novel.sourceName,
          saveToNovelId: novel.id,
          saveToChapterIndex: chIdx,
        ),
      ),
    );
    if (!mounted) return;
    final fresh = widget.controller.novelById(novel.id)?.chapters[chIdx];
    if (fresh != null && fresh.paragraphs.isNotEmpty) {
      setState(() {
        _fetchError = null;
        _fetchingChapter = false;
      });
    }
  }

  void _showParagraphActions(Novel novel, Chapter chapter, int pIdx) {
    final text = widget.controller.applyTerms(novel.id, chapter.paragraphs[pIdx]);
    final noteCtrl = TextEditingController();
    final bmCtrl = TextEditingController(text: '${chapter.title} · ¶${pIdx + 1}');
    var selectedColor = HighlightColor.amber;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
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
                Text(
                  text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      const Text(
                        'Highlight: ',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      for (final c in HighlightColor.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(c.label),
                            avatar: CircleAvatar(
                              backgroundColor: Color(c.colorValue),
                              radius: 7,
                            ),
                            selected: selectedColor == c,
                            onSelected: (_) =>
                                setSheetState(() => selectedColor = c),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Optional highlight note',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () {
                        widget.controller.addHighlight(
                          novelId: novel.id,
                          chapterIndex: chapter.index,
                          paragraphIndex: pIdx,
                          quote: text,
                          color: selectedColor,
                          note: noteCtrl.text,
                        );
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Saved ${selectedColor.label} highlight.'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.highlight, size: 17),
                      label: const Text('Save Highlight'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        widget.controller.startTts(
                          novelId: novel.id,
                          chapterIndex: chapter.index,
                          paragraphIndex: pIdx,
                        );
                      },
                      icon: const Icon(Icons.volume_up_outlined, size: 17),
                      label: const Text('Listen here'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _showDictionarySheet(novel, text);
                      },
                      icon: const Icon(Icons.menu_book_outlined, size: 17),
                      label: const Text('Dictionary'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _translatingPara
                          ? null
                          : () async {
                              setState(() => _translatingPara = true);
                              Navigator.pop(ctx);
                              try {
                                await widget.controller.translateParagraph(
                                  novelId: novel.id,
                                  chapterIndex: chapter.index,
                                  paragraphIndex: pIdx,
                                );
                                if (!widget.controller.settings.bilingualMode) {
                                  widget.controller.updateSettings(
                                    widget.controller.settings
                                        .copyWith(bilingualMode: true),
                                  );
                                }
                              } finally {
                                if (mounted) {
                                  setState(() => _translatingPara = false);
                                }
                              }
                            },
                      icon: const Icon(Icons.translate, size: 17),
                      label: const Text('Translate'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await widget.controller.translateParagraph(
                          novelId: novel.id,
                          chapterIndex: chapter.index,
                          paragraphIndex: pIdx,
                          polish: true,
                        );
                        if (!widget.controller.settings.bilingualMode) {
                          widget.controller.updateSettings(
                            widget.controller.settings
                                .copyWith(bilingualMode: true),
                          );
                        }
                      },
                      icon: const Icon(Icons.auto_fix_high, size: 17),
                      label: const Text('Polish'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        widget.controller.addBookmark(
                          novelId: novel.id,
                          chapterIndex: chapter.index,
                          paragraphIndex: pIdx,
                          label: bmCtrl.text,
                          preview: text.length > 70
                              ? '${text.substring(0, 70)}...'
                              : text,
                        );
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Named bookmark saved.')),
                        );
                      },
                      icon: const Icon(Icons.bookmark_add_outlined, size: 17),
                      label: const Text('Bookmark'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: bmCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Bookmark name',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDictionarySheet(Novel novel, String contextSentence) {
    final words = contextSentence
        .split(RegExp(r'\s+'))
        .map((w) => w.replaceAll(RegExp(r'^[^a-zA-Z]+|[^a-zA-Z]+$'), ''))
        .where((w) => w.length >= 3)
        .toSet()
        .toList();
    String selectedWord = words.isNotEmpty ? words.first : 'astrolabe';
    var entry = widget.controller.dictionary.lookupOffline(selectedWord);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final currentEntry = entry;
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tap a word to define',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final w in words.take(18))
                      ChoiceChip(
                        label: Text(w),
                        selected: selectedWord == w,
                        onSelected: (_) async {
                          final next = await widget.controller.dictionary
                              .lookup(w, allowNetwork: false);
                          setSheetState(() {
                            selectedWord = w;
                            entry = next;
                          });
                        },
                      ),
                  ],
                ),
                const Divider(height: 22),
                Text(
                  selectedWord,
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (currentEntry != null) ...[
                  Text(
                    currentEntry.partOfSpeech,
                    style: const TextStyle(
                      fontStyle: FontStyle.italic,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 2,
                    children: [
                      for (final token in currentEntry.definition.split(' '))
                        InkWell(
                          onTap: () async {
                            final looked = await widget.controller.dictionary
                                .lookup(token, allowNetwork: false);
                            setSheetState(() {
                              selectedWord = looked.word;
                              entry = looked;
                            });
                          },
                          child: Text(
                            token,
                            style: const TextStyle(fontSize: 14),
                          ),
                        ),
                    ],
                  ),
                  if (currentEntry.example != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      '"${currentEntry.example}"',
                      style: const TextStyle(
                        fontStyle: FontStyle.italic,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ] else
                  const Text(
                    'Not in offline starter lexicon. Save as custom flashcard below.',
                  ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: () {
                      widget.controller.addVocabCard(
                        word: selectedWord,
                        partOfSpeech: currentEntry?.partOfSpeech ?? 'word',
                        definition:
                            currentEntry?.definition ?? 'Saved from reading.',
                        contextSentence: contextSentence,
                        novelId: novel.id,
                      );
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Saved "$selectedWord" to Vocabulary flashcards.',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.style_outlined, size: 17),
                    label: const Text('Save flashcard'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showSpeedReadDialog(Novel novel, Chapter chapter) {
    final fullText = chapter.paragraphs
        .map((p) => widget.controller.applyTerms(novel.id, p))
        .join(' ');
    final words =
        fullText.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return;

    widget.controller.recordReadingDelta(speedReadSession: true);
    var idx = 0;
    var playing = true;
    Timer? timer;

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          void restartTimer() {
            timer?.cancel();
            if (!playing) return;
            final ms = (60000 / widget.controller.settings.speedReadWpm).round();
            timer = Timer.periodic(Duration(milliseconds: ms), (t) {
              if (!ctx.mounted) {
                t.cancel();
                return;
              }
              if (idx + 1 >= words.length) {
                t.cancel();
                setDialogState(() => playing = false);
              } else {
                setDialogState(() => idx++);
              }
            });
          }

          if (timer == null && playing) restartTimer();

          return PopScope(
            onPopInvokedWithResult: (_, _) => timer?.cancel(),
            child: AlertDialog(
              title: const Text('Speed Read (RSVP)'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 92,
                    width: double.infinity,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Theme.of(ctx).dividerColor),
                    ),
                    child: Text(
                      words[idx],
                      style: const TextStyle(
                        fontFamily: 'serif',
                        fontSize: 30,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${idx + 1} / ${words.length} · ${widget.controller.settings.speedReadWpm} WPM',
                  ),
                  Slider(
                    value: widget.controller.settings.speedReadWpm.toDouble(),
                    min: 120,
                    max: 900,
                    divisions: 26,
                    onChanged: (v) {
                      widget.controller.updateSettings(
                        widget.controller.settings
                            .copyWith(speedReadWpm: v.round()),
                      );
                      restartTimer();
                      setDialogState(() {});
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => setDialogState(() => idx = 0),
                  child: const Text('Restart'),
                ),
                FilledButton.icon(
                  onPressed: () {
                    setDialogState(() {
                      playing = !playing;
                      restartTimer();
                    });
                  },
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                  label: Text(playing ? 'Pause' : 'Play'),
                ),
                TextButton(
                  onPressed: () {
                    timer?.cancel();
                    Navigator.pop(ctx);
                  },
                  child: const Text('Close'),
                ),
              ],
            ),
          );
        },
      ),
    ).then((_) => timer?.cancel());
  }

  void _showInBookSearch(Novel novel) {
    final ctrl = TextEditingController();
    var hits = <({int chIdx, int pIdx, String title, String snippet})>[];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.65,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Search inside this book...',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (q) {
                    final needle = q.trim().toLowerCase();
                    final found =
                        <({int chIdx, int pIdx, String title, String snippet})>[];
                    if (needle.length >= 2) {
                      for (final ch in novel.chapters) {
                        for (var i = 0; i < ch.paragraphs.length; i++) {
                          if (ch.paragraphs[i].toLowerCase().contains(needle)) {
                            found.add((
                              chIdx: ch.index,
                              pIdx: i,
                              title: ch.title,
                              snippet: ch.paragraphs[i],
                            ));
                          }
                        }
                      }
                    }
                    setSheetState(() => hits = found.take(30).toList());
                  },
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.builder(
                    itemCount: hits.length,
                    itemBuilder: (_, i) {
                      final h = hits[i];
                      return ListTile(
                        title: Text(
                          h.title,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          h.snippet,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          _goToChapter(h.chIdx);
                          _persistPosition(h.chIdx, h.pIdx);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showChaptersSheet(Novel novel, ReaderThemePalette palette) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.72,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          child: Column(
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
                'Chapters · ${novel.chapters.length}',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 21,
                  fontWeight: FontWeight.w600,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.builder(
                  itemCount: novel.chapters.length,
                  itemBuilder: (_, i) {
                    final ch = novel.chapters[i];
                    final active = ch.index == _currentChapterIndex;
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: Icon(
                        ch.isRead
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked,
                        size: 18,
                        color: ch.isRead ? palette.accent : palette.mutedText,
                      ),
                      title: Text(
                        ch.translatedTitle ?? ch.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.normal,
                          color: active ? palette.accent : palette.text,
                        ),
                      ),
                      subtitle: Text(
                        ch.isDownloaded && ch.paragraphs.isNotEmpty
                            ? '${ch.wordCount} words · ~${ch.estimatedMinutes()}m'
                            : 'Online · tap to fetch',
                        style:
                            TextStyle(fontSize: 11.5, color: palette.mutedText),
                      ),
                      trailing: active
                          ? Icon(
                              Icons.bookmark_rounded,
                              size: 16,
                              color: palette.accent,
                            )
                          : null,
                      onTap: () {
                        Navigator.pop(ctx);
                        _goToChapter(ch.index);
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

  void _showChapterNoteSheet(Novel novel, Chapter chapter) {
    final existing = widget.controller.getChapterNote(novel.id, chapter.index);
    final ctrl = TextEditingController(text: existing?.text ?? '');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Notes · ${chapter.title}',
              style: const TextStyle(
                fontFamily: 'serif',
                fontSize: 19,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Write private thoughts or notes about this chapter...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () {
                  widget.controller
                      .saveChapterNote(novel.id, chapter.index, ctrl.text);
                  Navigator.pop(ctx);
                },
                child: const Text('Save note'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTermReplacementQuickSheet(Novel novel) {
    final patCtrl = TextEditingController();
    final repCtrl = TextEditingController();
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
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(
                              text: widget.controller.exportTermsTxt(novel.id),
                            ),
                          );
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
                  const SizedBox(height: 8),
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
                            ),
                          );
                          patCtrl.clear();
                          repCtrl.clear();
                          setSheetState(() {});
                        },
                      ),
                    ],
                  ),
                  for (final r in rules)
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: r.enabled,
                      title: Text('${r.pattern} → ${r.replacement}'),
                      onChanged: (v) {
                        widget.controller.updateTermRule(r.copyWith(enabled: v));
                        setSheetState(() {});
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

  void _showGlossaryQuickSheet(Novel novel) {
    final srcCtrl = TextEditingController();
    final dstCtrl = TextEditingController();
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
                  const Text(
                    'Translation glossary',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: srcCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Source',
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
                            labelText: 'Target',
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
                  for (final g in entries)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${g.sourceTerm} → ${g.targetTerm}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () {
                          widget.controller.deleteGlossaryEntries([g.id]);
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

  void _showStoryRecapQuickSheet(Novel novel) {
    final recap = widget.controller.recapService.buildRecap(novel);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.65,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Story so far',
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(recap.welcomeBackLine, style: const TextStyle(height: 1.45)),
            const SizedBox(height: 16),
            const Text(
              'People & places',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            for (final e in recap.entities)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(e.name),
                subtitle: Text('${e.mentions} mentions · from Ch. ${e.firstChapterIndex + 1}'),
              ),
          ],
        ),
      ),
    );
  }

  void _showSleepTimerQuickSheet(ReaderThemePalette palette) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sleep timer',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in [0, 15, 30, 45, 60])
                    ActionChip(
                      label: Text(m == 0 ? 'Off' : '$m min'),
                      onPressed: () {
                        widget.controller.setSleepTimer(
                          m == 0
                              ? const SleepTimerConfig.off()
                              : SleepTimerConfig.minutes(m),
                        );
                        Navigator.pop(ctx);
                      },
                    ),
                  for (final c in [1, 2])
                    ActionChip(
                      label: Text('$c ch'),
                      onPressed: () {
                        widget.controller
                            .setSleepTimer(SleepTimerConfig.chapters(c));
                        Navigator.pop(ctx);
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

  void _showSpeedQuickSheet(ReaderThemePalette palette) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      builder: (ctx) => ListenableBuilder(
        listenable: widget.controller,
        builder: (ctx, _) {
          final s = widget.controller.settings;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Speech speed · ${s.ttsRate.toStringAsFixed(2)}×',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                  Slider(
                    value: s.ttsRate.clamp(0.75, 3.0),
                    min: 0.75,
                    max: 3.0,
                    divisions: 18,
                    onChanged: (v) => widget.controller
                        .updateSettings(s.copyWith(ttsRate: v)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildChapterHeading({
    required Novel novel,
    required Chapter chapter,
    required ReaderThemePalette palette,
    required ReaderSettings s,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 26),
      child: Column(
        children: [
          Text(
            chapter.translatedTitle ?? chapter.title,
            textAlign: TextAlign.center,
            textDirection: novel.rtl ? TextDirection.rtl : TextDirection.ltr,
            style: TextStyle(
              fontFamily: s.fontOption.familyName,
              fontStyle: FontStyle.italic,
              fontSize: (s.fontSize + 9).clamp(22.0, 38.0),
              fontWeight: FontWeight.w500,
              color: palette.text,
              height: 1.24,
            ),
          ),
          if (s.showPageChapterLine) ...[
            const SizedBox(height: 14),
            Container(
              width: 54,
              height: 1,
              color: palette.mutedText.withValues(alpha: 0.35),
            ),
          ],
          if (s.chapterLengthMode != 'off') ...[
            const SizedBox(height: 8),
            Text(
              s.chapterLengthMode == 'words'
                  ? '${chapter.wordCount} words'
                  : '~${chapter.estimatedMinutes()} min read',
              style: TextStyle(
                color: palette.mutedText,
                fontSize: 11.5,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildParagraphWidget({
    required Novel novel,
    required Chapter chapter,
    required int pIdx,
    required ReaderThemePalette palette,
    required ReaderSettings settings,
  }) {
    final raw = widget.controller.applyTerms(novel.id, chapter.paragraphs[pIdx]);
    final isTtsOnNovel = widget.controller.ttsNovelId == novel.id &&
        widget.controller.ttsChapterIndex == chapter.index;
    final isTtsHere =
        isTtsOnNovel && widget.controller.ttsParagraphIndex == pIdx;
    final isTtsActivelyPlaying = isTtsHere && widget.controller.ttsPlaying;

    final hls = widget.controller.highlights
        .where(
          (h) =>
              h.novelId == novel.id &&
              h.chapterIndex == chapter.index &&
              h.paragraphIndex == pIdx,
        )
        .toList();

    final baseStyle = TextStyle(
      fontFamily: settings.fontOption.familyName,
      fontSize: settings.fontSize,
      height: settings.lineHeight,
      color: palette.text,
      letterSpacing:
          settings.fontOption == ReaderFontOption.humanist ? 0.35 : 0.0,
      fontStyle: settings.italicDialogue &&
              (raw.trimLeft().startsWith('"') || raw.trimLeft().startsWith('“'))
          ? FontStyle.italic
          : FontStyle.normal,
    );

    final bgColor = isTtsHere
        ? palette.accent.withValues(alpha: palette.isDark ? 0.18 : 0.12)
        : (hls.isNotEmpty
            ? Color(hls.first.color.colorValue).withValues(alpha: 0.22)
            : Colors.transparent);

    final displayRaw =
        (settings.paragraphIndent && !novel.rtl && !settings.dropCap)
            ? '      $raw'
            : raw;

    Widget content;
    if (isTtsActivelyPlaying && settings.ttsHighlightWord) {
      final words = raw.split(RegExp(r'\s+'));
      final activeW = widget.controller.ttsWordIndex
          .clamp(0, math.max(0, words.length - 1));
      content = RichText(
        textDirection: novel.rtl ? TextDirection.rtl : TextDirection.ltr,
        textAlign: settings.justifyText ? TextAlign.justify : TextAlign.start,
        text: TextSpan(
          style: baseStyle,
          children: [
            for (var i = 0; i < words.length; i++) ...[
              TextSpan(
                text: words[i],
                style: i == activeW
                    ? baseStyle.copyWith(
                        backgroundColor: palette.accent.withValues(alpha: 0.36),
                        fontWeight: FontWeight.w600,
                      )
                    : null,
              ),
              if (i < words.length - 1) const TextSpan(text: ' '),
            ],
          ],
        ),
      );
    } else if (settings.dropCap && pIdx == 0 && !novel.rtl && raw.length > 2) {
      content = RichText(
        textAlign: settings.justifyText ? TextAlign.justify : TextAlign.start,
        text: TextSpan(
          children: [
            TextSpan(
              text: raw.substring(0, 1),
              style: baseStyle.copyWith(
                fontSize: settings.fontSize * 1.9,
                fontWeight: FontWeight.w700,
                color: palette.accent,
                height: 1.0,
              ),
            ),
            TextSpan(text: raw.substring(1), style: baseStyle),
          ],
        ),
      );
    } else {
      content = Text(
        settings.paragraphIndent && !novel.rtl && pIdx > 0
            ? '      $raw'
            : displayRaw,
        textDirection: novel.rtl ? TextDirection.rtl : TextDirection.ltr,
        textAlign: settings.justifyText ? TextAlign.justify : TextAlign.start,
        style: baseStyle,
      );
    }

    final translation = chapter.translatedParagraphs[pIdx];
    final isTtsInChapterPlaying = isTtsOnNovel && widget.controller.ttsPlaying;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity:
          (isTtsInChapterPlaying && !isTtsHere && settings.ttsDimOtherParagraphs)
              ? 0.38
              : 1.0,
      child: GestureDetector(
        onLongPress: () => _showParagraphActions(novel, chapter, pIdx),
        child: Container(
          margin: EdgeInsets.only(bottom: settings.paragraphSpacing),
          padding: bgColor == Colors.transparent
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment:
                novel.rtl ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(8),
                hoverColor: palette.accent.withValues(alpha: 0.05),
                onTap: () {
                  if (isTtsInChapterPlaying && settings.ttsTapToJump) {
                    widget.controller.startTts(
                      novelId: novel.id,
                      chapterIndex: chapter.index,
                      paragraphIndex: pIdx,
                    );
                  } else if (settings.tapBarsCount == 1) {
                    setState(() => _chromeVisible = !_chromeVisible);
                  }
                },
                onDoubleTap: () {
                  if (settings.tapBarsCount == 2) {
                    setState(() => _chromeVisible = !_chromeVisible);
                  } else {
                    _showParagraphActions(novel, chapter, pIdx);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: content,
                ),
              ),
              if (settings.bilingualMode && translation != null) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(6),
                    border: Border(
                      left: BorderSide(color: palette.accent, width: 2.5),
                    ),
                  ),
                  child: Text(
                    translation,
                    style: TextStyle(
                      fontSize: (settings.fontSize - 2).clamp(12.0, 28.0),
                      color: palette.mutedText,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInlineTtsBar({
    required Novel novel,
    required Chapter chapter,
    required ReaderThemePalette palette,
  }) {
    final totalP = math.max(1, chapter.paragraphs.length);
    final curP = (widget.controller.ttsParagraphIndex + 1).clamp(1, totalP);
    final playing = widget.controller.ttsPlaying;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(
          top: BorderSide(color: palette.border.withValues(alpha: 0.7)),
          bottom: BorderSide(color: palette.border.withValues(alpha: 0.45)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 3,
            margin: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(
              color: palette.mutedText.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Row(
            children: [
              SizedBox(
                width: 48,
                child: Text(
                  '$curP / $totalP',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.mutedText,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Previous paragraph',
                icon: Icon(Icons.skip_previous_rounded, color: palette.text),
                onPressed: () => widget.controller.skipTtsParagraph(-1),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: playing ? 'Pause' : 'Resume',
                icon: Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: palette.text,
                  size: 26,
                ),
                onPressed: playing
                    ? widget.controller.pauseTts
                    : widget.controller.resumeTts,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Next paragraph',
                icon: Icon(Icons.skip_next_rounded, color: palette.text),
                onPressed: () => widget.controller.skipTtsParagraph(1),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Sleep timer',
                icon: Icon(
                  Icons.bedtime_outlined,
                  size: 19,
                  color: palette.mutedText,
                ),
                onPressed: () => _showSleepTimerQuickSheet(palette),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Speed',
                icon: Icon(
                  Icons.graphic_eq_rounded,
                  size: 19,
                  color: palette.mutedText,
                ),
                onPressed: () => _showSpeedQuickSheet(palette),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Listening settings',
                icon: Icon(
                  Icons.tune_rounded,
                  size: 19,
                  color: palette.mutedText,
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        ListeningSettingsScreen(controller: widget.controller),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Stop listening',
                icon: Icon(
                  Icons.close_rounded,
                  size: 19,
                  color: palette.mutedText,
                ),
                onPressed: widget.controller.stopTts,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _applyPageEffect({
    required ReadingMode mode,
    required String effect,
    required int pageIdx,
    required Widget child,
  }) {
    final resolved = mode == ReadingMode.curl ? 'curl' : effect;
    if (resolved == 'slide') return child;
    return AnimatedBuilder(
      animation: _pageController,
      builder: (context, inner) {
        double delta = 0;
        if (_pageController.position.haveDimensions) {
          delta = (_pageController.page ?? pageIdx.toDouble()) - pageIdx;
        }
        if (resolved == 'fade') {
          final opacity = (1.0 - delta.abs()).clamp(0.18, 1.0);
          return Opacity(opacity: opacity, child: inner);
        }
        if (resolved == 'cover') {
          final scale = (1.0 - (delta.abs() * 0.06)).clamp(0.92, 1.0);
          return Transform.scale(scale: scale, child: inner);
        }
        // Curl 3D perspective turn
        final angle = delta.clamp(-0.6, 0.6) * 0.36;
        return Transform(
          alignment: Alignment.centerLeft,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateY(angle),
          child: inner,
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final novel = widget.controller.novelById(widget.novelId);
        if (novel == null || novel.chapters.isEmpty) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('No readable chapters.')),
          );
        }

        final s = widget.controller.settings;
        final basePalette = ReaderThemePalette.resolve(
          s,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );
        final palette = resolveReaderCanvasPalette(
          basePalette,
          s.readerBackgroundTexture,
        );
        final chIdx = _currentChapterIndex.clamp(0, novel.chapters.length - 1);
        final chapter = novel.chapters[chIdx];
        final isPaged = s.readingMode != ReadingMode.scroll;
        final dual = s.readingMode == ReadingMode.dualPage &&
            MediaQuery.of(context).size.width >= 720;
        final pages = _paginateParagraphs(chapter.paragraphs, dual ? 4 : 3);
        final progressValue = novel.chapters.length <= 1
            ? (chapter.paragraphs.isEmpty
                ? 0.0
                : (_currentParagraphIndex / chapter.paragraphs.length))
            : (chIdx / (novel.chapters.length - 1));
        final chapterPct = chapter.paragraphs.isEmpty
            ? 0
            : (((_currentParagraphIndex + 1) / chapter.paragraphs.length) * 100)
                .round()
                .clamp(0, 100);
        final ttsActiveHere = widget.controller.ttsNovelId == novel.id;
        final isSavedOffline =
            chapter.isDownloaded && chapter.paragraphs.isNotEmpty;
        final hasRemoteCh = _isRemoteUrl(chapter.sourceUrl);

        return Theme(
          data: palette.toThemeData(),
          child: CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  _stepPage(1),
              const SingleActivator(LogicalKeyboardKey.pageDown): () =>
                  _stepPage(1),
              const SingleActivator(LogicalKeyboardKey.space): () =>
                  _stepPage(1),
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  _stepPage(-1),
              const SingleActivator(LogicalKeyboardKey.pageUp): () =>
                  _stepPage(-1),
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  setState(() => _chromeVisible = !_chromeVisible),
            },
            child: Focus(
              focusNode: _focusNode,
              autofocus: true,
              child: Scaffold(
                backgroundColor: palette.background,
                body: ReaderBackground(
                  textureId: s.readerBackgroundTexture,
                  fallbackColor: palette.background,
                  child: SafeArea(
                    child: Stack(
                      children: [
                        if (_webFallbackUrl != null && _webFallbackChIdx != null)
                          WebViewHtmlLoader(
                            url: _webFallbackUrl!,
                            hasContent: (resolvedUrl, html) => widget.controller
                                .hasReadableChapterHtml(html, resolvedUrl),
                            onHtmlReady: (resolvedUrl, html) {
                              final targetCh = _webFallbackChIdx!;
                              final saved =
                                  widget.controller.saveRenderedChapterHtml(
                                widget.novelId,
                                targetCh,
                                html,
                                sourceUrl: resolvedUrl,
                              );
                              if (!mounted) return;
                              setState(() {
                                _webFallbackUrl = null;
                                _webFallbackChIdx = null;
                                _fetchingChapter = false;
                                _fetchError = saved == null
                                    ? 'The page loaded in the browser, but no readable chapter paragraphs were detected. Tap Open in browser to read or save it manually.'
                                    : null;
                              });
                            },
                            onError: (msg) {
                              if (!mounted) return;
                              setState(() {
                                _webFallbackUrl = null;
                                _webFallbackChIdx = null;
                                _fetchingChapter = false;
                                _fetchError = msg;
                              });
                            },
                          ),
                        // Main reading canvas
                        Column(
                          children: [
                            if (s.showHeaderFooter && !_chromeVisible)
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  s.horizontalMargin,
                                  8,
                                  s.horizontalMargin,
                                  4,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        chapter.translatedTitle ?? chapter.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: palette.mutedText,
                                          fontSize: 11.5,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ),
                                    if (s.showStatusStrip)
                                      Text(
                                        '${DateFormat.Hm().format(_now)} · ${chapter.estimatedMinutes()}m left',
                                        style: TextStyle(
                                          color: palette.mutedText,
                                          fontSize: 11,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            Expanded(
                              child: _fetchingChapter
                                  ? Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          CircularProgressIndicator(
                                            color: palette.accent,
                                          ),
                                          const SizedBox(height: 14),
                                          Text(
                                            _webFallbackUrl != null
                                                ? 'Rendering ${chapter.title} in browser...'
                                                : 'Fetching ${chapter.title}...',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: palette.mutedText,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : (_fetchError != null &&
                                          chapter.paragraphs.isEmpty
                                      ? Center(
                                          child: Padding(
                                            padding: const EdgeInsets.all(24),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.cloud_off_rounded,
                                                  size: 38,
                                                  color: palette.accent,
                                                ),
                                                const SizedBox(height: 10),
                                                Text(
                                                  'Could not fetch chapter',
                                                  style: TextStyle(
                                                    fontFamily: 'serif',
                                                    fontSize: 20,
                                                    color: palette.text,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  _fetchError!,
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    color: palette.mutedText,
                                                    fontSize: 13,
                                                    height: 1.45,
                                                  ),
                                                ),
                                                const SizedBox(height: 16),
                                                Wrap(
                                                  spacing: 10,
                                                  runSpacing: 10,
                                                  alignment:
                                                      WrapAlignment.center,
                                                  children: [
                                                    FilledButton.icon(
                                                      onPressed: () =>
                                                          _ensureChapterLoaded(
                                                        chIdx,
                                                        force: true,
                                                      ),
                                                      icon: const Icon(
                                                        Icons.refresh_rounded,
                                                        size: 17,
                                                      ),
                                                      label:
                                                          const Text('Retry'),
                                                    ),
                                                    if (hasRemoteCh)
                                                      OutlinedButton.icon(
                                                        onPressed: () =>
                                                            _openSourceBrowser(
                                                          novel,
                                                          chapter,
                                                          chIdx,
                                                        ),
                                                        icon: const Icon(
                                                          Icons
                                                              .open_in_browser_rounded,
                                                          size: 17,
                                                        ),
                                                        label: const Text(
                                                          'Open in browser',
                                                        ),
                                                      ),
                                                    if (chIdx + 1 <
                                                        novel.chapters.length)
                                                      OutlinedButton(
                                                        onPressed: () =>
                                                            _goToChapter(
                                                          chIdx + 1,
                                                        ),
                                                        child: const Text(
                                                          'Next chapter',
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                      : isPaged
                                          ? PageView.builder(
                                              controller: _pageController,
                                              reverse: novel.rtl,
                                              itemCount: pages.length,
                                              onPageChanged: (page) {
                                                if (s.vibrateOnPageTurn) {
                                                  HapticFeedback.selectionClick();
                                                }
                                                setState(
                                                  () => _currentPageIndex = page,
                                                );
                                                final firstPara =
                                                    pages[page].isNotEmpty
                                                        ? pages[page].first
                                                        : 0;
                                                _persistPosition(
                                                  chIdx,
                                                  firstPara,
                                                );
                                              },
                                              itemBuilder: (_, pageIdx) {
                                                final indices = pages[pageIdx];
                                                final body = _pageContent(
                                                  novel,
                                                  chapter,
                                                  indices,
                                                  pageIdx == 0,
                                                  dual,
                                                  palette,
                                                  s,
                                                );
                                                return _applyPageEffect(
                                                  mode: s.readingMode,
                                                  effect: s.pageEffect,
                                                  pageIdx: pageIdx,
                                                  child: body,
                                                );
                                              },
                                            )
                                          : NotificationListener<
                                              ScrollNotification>(
                                              onNotification: (notif) {
                                                if (notif
                                                        is ScrollEndNotification &&
                                                    _scrollController
                                                        .hasClients &&
                                                    _scrollController.position
                                                            .maxScrollExtent >
                                                        0) {
                                                  final frac = _scrollController
                                                          .offset /
                                                      _scrollController.position
                                                          .maxScrollExtent;
                                                  final p = (frac *
                                                          (chapter.paragraphs
                                                                  .length -
                                                              1))
                                                      .round()
                                                      .clamp(
                                                        0,
                                                        math.max(
                                                          0,
                                                          chapter.paragraphs
                                                                  .length -
                                                              1,
                                                        ),
                                                      )
                                                      .toInt();
                                                  if (p !=
                                                      _currentParagraphIndex) {
                                                    setState(
                                                      () =>
                                                          _currentParagraphIndex =
                                                              p,
                                                    );
                                                    _persistPosition(chIdx, p);
                                                  }
                                                }
                                                return false;
                                              },
                                              child: ListView(
                                                controller: _scrollController,
                                                padding: EdgeInsets.fromLTRB(
                                                  s.horizontalMargin,
                                                  s.verticalMargin +
                                                      (_chromeVisible ? 56 : 0),
                                                  s.horizontalMargin,
                                                  ttsActiveHere ? 196 : 136,
                                                ),
                                                children: [
                                                  _buildChapterHeading(
                                                    novel: novel,
                                                    chapter: chapter,
                                                    palette: palette,
                                                    s: s,
                                                  ),
                                                  for (var i = 0;
                                                      i <
                                                          chapter
                                                              .paragraphs.length;
                                                      i++)
                                                    _buildParagraphWidget(
                                                      novel: novel,
                                                      chapter: chapter,
                                                      pIdx: i,
                                                      palette: palette,
                                                      settings: s,
                                                    ),
                                                  const SizedBox(height: 24),
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: OutlinedButton
                                                            .icon(
                                                          onPressed: chIdx > 0
                                                              ? () =>
                                                                  _goToChapter(
                                                                    chIdx - 1,
                                                                  )
                                                              : null,
                                                          icon: const Icon(
                                                            Icons.chevron_left,
                                                          ),
                                                          label: const Text(
                                                            'Previous',
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 12),
                                                      Expanded(
                                                        child:
                                                            FilledButton.icon(
                                                          onPressed: () {
                                                            widget.controller
                                                                .setChapterRead(
                                                              novel.id,
                                                              chIdx,
                                                              true,
                                                            );
                                                            if (chIdx + 1 <
                                                                novel.chapters
                                                                    .length) {
                                                              _goToChapter(
                                                                chIdx + 1,
                                                              );
                                                            }
                                                          },
                                                          icon: const Icon(
                                                            Icons.chevron_right,
                                                          ),
                                                          label: Text(
                                                            chIdx + 1 <
                                                                    novel
                                                                        .chapters
                                                                        .length
                                                                ? 'Next chapter'
                                                                : 'Finish',
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            )),
                            ),
                            if (s.showHeaderFooter && !_chromeVisible)
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  s.horizontalMargin,
                                  4,
                                  s.horizontalMargin,
                                  10,
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      'Ch. ${chIdx + 1}/${novel.chapters.length}',
                                      style: TextStyle(
                                        color: palette.mutedText,
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        isPaged && s.showPageNumber
                                            ? 'Page ${_currentPageIndex + 1}/${pages.length}'
                                            : '${chapter.wordCount} words',
                                        textAlign: TextAlign.end,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: palette.mutedText,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),

                        // Editorial Top Overlay Bar matching 8pweez.jpg
                        if (_chromeVisible)
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(6, 6, 8, 8),
                              decoration: BoxDecoration(
                                color: palette.background.withValues(alpha: 0.96),
                                border: Border(
                                  bottom: BorderSide(
                                    color: palette.border.withValues(alpha: 0.45),
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Back',
                                    icon: Icon(
                                      Icons.chevron_left_rounded,
                                      color: palette.text,
                                      size: 28,
                                    ),
                                    onPressed: () => Navigator.pop(context),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          novel.displayTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: palette.mutedText,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                        Text(
                                          chapter.translatedTitle ??
                                              chapter.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'serif',
                                            color: palette.text,
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Search in book',
                                    icon: Icon(
                                      Icons.search_rounded,
                                      color: palette.text,
                                      size: 22,
                                    ),
                                    onPressed: () => _showInBookSearch(novel),
                                  ),
                                  IconButton(
                                    tooltip: 'Translate this chapter',
                                    icon: Icon(
                                      Icons.auto_awesome_outlined,
                                      color: palette.text,
                                      size: 21,
                                    ),
                                    onPressed: () => showReaderTranslateSheet(
                                      context: context,
                                      controller: widget.controller,
                                      novel: novel,
                                      chapterIndex: chIdx,
                                      onOpenAiSettings: () =>
                                          Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => AiFeaturesScreen(
                                            controller: widget.controller,
                                          ),
                                        ),
                                      ),
                                      onOpenGlossary: () =>
                                          _showGlossaryQuickSheet(novel),
                                      onOpenStorySoFar: () =>
                                          _showStoryRecapQuickSheet(novel),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: hasRemoteCh
                                        ? (isSavedOffline
                                            ? 'Reload chapter offline copy'
                                            : 'Download chapter offline')
                                        : 'Saved offline',
                                    icon: Icon(
                                      isSavedOffline && !hasRemoteCh
                                          ? Icons.cloud_done_outlined
                                          : Icons.cloud_download_outlined,
                                      color: palette.text,
                                      size: 22,
                                    ),
                                    onPressed: () {
                                      if (hasRemoteCh) {
                                        unawaited(
                                          _ensureChapterLoaded(
                                            chIdx,
                                            force: true,
                                          ),
                                        );
                                      } else {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'This chapter is already stored offline.',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),

                        // Bottom Overlay Chrome (+ Inline TTS bar matching xgmerl.jpg)
                        if (_chromeVisible || ttsActiveHere)
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (ttsActiveHere)
                                  _buildInlineTtsBar(
                                    novel: novel,
                                    chapter: chapter,
                                    palette: palette,
                                  ),
                                if (_chromeVisible)
                                  Container(
                                    padding: const EdgeInsets.fromLTRB(
                                      10,
                                      8,
                                      10,
                                      10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.surface,
                                      border: Border(
                                        top: BorderSide(
                                          color: palette.border
                                              .withValues(alpha: 0.6),
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // 5-item icon row matching 8pweez.jpg
                                        Row(
                                          children: [
                                            _barTool(
                                              icon: Icons
                                                  .bookmark_outline_rounded,
                                              label: 'Bookmark',
                                              color: palette.mutedText,
                                              onTap: () => _toggleQuickBookmark(
                                                novel,
                                                chapter,
                                              ),
                                            ),
                                            _barTool(
                                              icon: Icons
                                                  .chat_bubble_outline_rounded,
                                              label: 'Notes',
                                              color: palette.mutedText,
                                              onTap: () =>
                                                  _showChapterNoteSheet(
                                                novel,
                                                chapter,
                                              ),
                                            ),
                                            _barTool(
                                              icon: Icons.headphones_rounded,
                                              label: 'Listen',
                                              color: ttsActiveHere
                                                  ? palette.accent
                                                  : palette.mutedText,
                                              onTap: () {
                                                if (ttsActiveHere) {
                                                  if (widget
                                                      .controller.ttsPlaying) {
                                                    widget.controller
                                                        .pauseTts();
                                                  } else {
                                                    widget.controller
                                                        .resumeTts();
                                                  }
                                                } else {
                                                  widget.controller.startTts(
                                                    novelId: novel.id,
                                                    chapterIndex: chIdx,
                                                    paragraphIndex:
                                                        _currentParagraphIndex,
                                                  );
                                                  if (s.ttsOpenPlayerOnListen) {
                                                    Navigator.of(context).push(
                                                      MaterialPageRoute(
                                                        builder: (_) =>
                                                            ListeningScreen(
                                                          controller:
                                                              widget.controller,
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                }
                                              },
                                            ),
                                            _barTool(
                                              icon: Icons
                                                  .format_list_bulleted_rounded,
                                              label: 'Chapters',
                                              color: palette.mutedText,
                                              onTap: () => _showChaptersSheet(
                                                novel,
                                                palette,
                                              ),
                                            ),
                                            _barTool(
                                              icon: Icons.text_fields_rounded,
                                              label: 'Display',
                                              color: palette.mutedText,
                                              onTap: () =>
                                                  showReaderDisplaySheet(
                                                context: context,
                                                controller: widget.controller,
                                                termRuleCount: widget.controller
                                                    .termsForNovel(novel.id)
                                                    .length,
                                                onSwitchReadingMode: () =>
                                                    _switchReadingMode(
                                                  widget.controller.settings
                                                      .readingMode,
                                                ),
                                                onSyncAutoTurn:
                                                    _syncAutoTurnTimer,
                                                onOpenTermReplacement: () =>
                                                    _showTermReplacementQuickSheet(
                                                  novel,
                                                ),
                                                onOpenSpeedRead: () =>
                                                    _showSpeedReadDialog(
                                                  novel,
                                                  chapter,
                                                ),
                                                onOpenReaderSettings: () =>
                                                    Navigator.of(context).push(
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        ReaderSettingsScreen(
                                                      controller:
                                                          widget.controller,
                                                    ),
                                                  ),
                                                ),
                                                onReloadChapter: () =>
                                                    unawaited(
                                                  _ensureChapterLoaded(
                                                    chIdx,
                                                    force: true,
                                                  ),
                                                ),
                                                canOpenSourcePage:
                                                    hasRemoteCh ||
                                                        _isRemoteUrl(
                                                          novel.sourceUrl,
                                                        ),
                                                onOpenSourcePage: () =>
                                                    unawaited(
                                                  _openSourceBrowser(
                                                    novel,
                                                    chapter,
                                                    chIdx,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        // < CH X | slider | Y% | CH Z > row
                                        Row(
                                          children: [
                                            InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              onTap: chIdx > 0
                                                  ? () =>
                                                      _goToChapter(chIdx - 1)
                                                  : null,
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 4,
                                                ),
                                                child: Text(
                                                  chIdx > 0
                                                      ? '< CH $chIdx'
                                                      : '< --',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    letterSpacing: 0.4,
                                                    color: chIdx > 0
                                                        ? palette.mutedText
                                                        : palette.mutedText
                                                            .withValues(
                                                            alpha: 0.35,
                                                          ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: SliderTheme(
                                                data: SliderTheme.of(context)
                                                    .copyWith(
                                                  trackHeight: 2.2,
                                                  thumbShape:
                                                      const RoundSliderThumbShape(
                                                    enabledThumbRadius: 6,
                                                  ),
                                                  overlayShape:
                                                      const RoundSliderOverlayShape(
                                                    overlayRadius: 14,
                                                  ),
                                                ),
                                                child: Slider(
                                                  value: progressValue.clamp(
                                                    0.0,
                                                    1.0,
                                                  ),
                                                  onChanged: (v) {
                                                    final targetCh = (v *
                                                            (novel.chapters
                                                                    .length -
                                                                1))
                                                        .round();
                                                    if (targetCh != chIdx) {
                                                      _goToChapter(targetCh);
                                                    }
                                                  },
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '$chapterPct%',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: palette.mutedText,
                                              ),
                                            ),
                                            InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              onTap: chIdx + 1 <
                                                      novel.chapters.length
                                                  ? () =>
                                                      _goToChapter(chIdx + 1)
                                                  : null,
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 4,
                                                ),
                                                child: Text(
                                                  chIdx + 1 <
                                                          novel.chapters.length
                                                      ? 'CH ${chIdx + 2} >'
                                                      : '-- >',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    letterSpacing: 0.4,
                                                    color: chIdx + 1 <
                                                            novel
                                                                .chapters.length
                                                        ? palette.mutedText
                                                        : palette.mutedText
                                                            .withValues(
                                                            alpha: 0.35,
                                                          ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        // Footer strip: Auto-turn | clock
                                        Row(
                                          children: [
                                            const SizedBox(width: 48),
                                            Expanded(
                                              child: Center(
                                                child: InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  onTap: () {
                                                    widget.controller
                                                        .updateSettings(
                                                      s.copyWith(
                                                        autoTurnEnabled:
                                                            !s.autoTurnEnabled,
                                                      ),
                                                    );
                                                    _syncAutoTurnTimer();
                                                  },
                                                  child: Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                      vertical: 4,
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          Icons
                                                              .auto_stories_outlined,
                                                          size: 14,
                                                          color: s
                                                                  .autoTurnEnabled
                                                              ? palette.accent
                                                              : palette
                                                                  .mutedText,
                                                        ),
                                                        const SizedBox(
                                                          width: 5,
                                                        ),
                                                        Text(
                                                          'Auto-turn',
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            color: s
                                                                    .autoTurnEnabled
                                                                ? palette.accent
                                                                : palette
                                                                    .mutedText,
                                                            fontWeight: s
                                                                    .autoTurnEnabled
                                                                ? FontWeight
                                                                    .w600
                                                                : FontWeight
                                                                    .normal,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 48,
                                              child: Text(
                                                DateFormat.Hm().format(_now),
                                                textAlign: TextAlign.end,
                                                style: TextStyle(
                                                  color: palette.mutedText,
                                                  fontSize: 11,
                                                  fontFamily: 'monospace',
                                                ),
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
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _pageContent(
    Novel novel,
    Chapter chapter,
    List<int> indices,
    bool isFirstPage,
    bool dual,
    ReaderThemePalette palette,
    ReaderSettings s,
  ) {
    final header = isFirstPage
        ? _buildChapterHeading(
            novel: novel,
            chapter: chapter,
            palette: palette,
            s: s,
          )
        : const SizedBox.shrink();

    if (dual && indices.length > 1) {
      final mid = (indices.length / 2).ceil();
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: s.horizontalMargin,
          vertical: s.verticalMargin,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ListView(
                children: [
                  header,
                  for (final i in indices.sublist(0, mid))
                    _buildParagraphWidget(
                      novel: novel,
                      chapter: chapter,
                      pIdx: i,
                      palette: palette,
                      settings: s,
                    ),
                ],
              ),
            ),
            VerticalDivider(width: 28, color: palette.border),
            Expanded(
              child: ListView(
                children: [
                  for (final i in indices.sublist(mid))
                    _buildParagraphWidget(
                      novel: novel,
                      chapter: chapter,
                      pIdx: i,
                      palette: palette,
                      settings: s,
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(
        s.horizontalMargin,
        s.verticalMargin + (_chromeVisible ? 56 : 0),
        s.horizontalMargin,
        120,
      ),
      children: [
        header,
        for (final i in indices)
          _buildParagraphWidget(
            novel: novel,
            chapter: chapter,
            pIdx: i,
            palette: palette,
            settings: s,
          ),
      ],
    );
  }

  Widget _barTool({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) =>
      Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: color),
                ),
              ],
            ),
          ),
        ),
      );
}
