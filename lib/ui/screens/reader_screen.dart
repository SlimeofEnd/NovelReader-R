import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../models/annotations.dart';
import '../../models/novel.dart';
import '../../models/settings.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/webview_html_loader.dart';
import 'in_app_browser_screen.dart';
import 'listening_screen.dart';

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

  Future<void> _ensureChapterLoaded(int chIdx, {bool force = false}) async {
    final novel = widget.controller.novelById(widget.novelId);
    if (novel == null || chIdx < 0 || chIdx >= novel.chapters.length) return;
    final ch = novel.chapters[chIdx];
    final hasRemote = ch.sourceUrl != null &&
        (ch.sourceUrl!.startsWith('http://') ||
            ch.sourceUrl!.startsWith('https://'));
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
        // Direct HTTP blocked (e.g. Cloudflare/JS/cookies) -> try real WebView!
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

  @override
  void dispose() {
    _autoTurnTimer?.cancel();
    _clockTimer?.cancel();
    _scrollController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _syncAutoTurnTimer() {
    _autoTurnTimer?.cancel();
    final s = widget.controller.settings;
    if (!s.autoTurnEnabled || s.readingMode == ReadingMode.scroll) return;
    _autoTurnTimer = Timer.periodic(
      Duration(seconds: s.autoTurnSeconds),
      (_) {
        if (!mounted || !_pageController.hasClients) return;
        final next = _currentPageIndex + 1;
        _pageController.animateToPage(
          next,
          duration: Duration(milliseconds: s.readingMode == ReadingMode.curl ? 420 : 260),
          curve: Curves.easeInOutCubic,
        );
      },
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
    // Preserve approximate paragraph position when switching Scroll <-> Pages.
    final prev = _currentParagraphIndex;
    widget.controller.updateSettings(
      widget.controller.settings.copyWith(readingMode: next),
    );
    _syncAutoTurnTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final novel = widget.controller.novelById(widget.novelId);
      if (novel == null || novel.chapters.isEmpty) return;
      final ch = novel.chapters[_currentChapterIndex];
      if (next == ReadingMode.scroll && _scrollController.hasClients) {
        final fraction = ch.paragraphs.isEmpty ? 0.0 : prev / ch.paragraphs.length;
        final target = _scrollController.position.maxScrollExtent * fraction;
        _scrollController.jumpTo(target.clamp(0.0, _scrollController.position.maxScrollExtent));
      } else if (_pageController.hasClients) {
        final pages = _paginateParagraphs(ch.paragraphs, next == ReadingMode.dualPage ? 4 : 3);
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

  void _showParagraphActions(Novel novel, Chapter chapter, int pIdx) {
    final text = widget.controller.applyTerms(novel.id, chapter.paragraphs[pIdx]);
    final noteCtrl = TextEditingController();
    final bmCtrl = TextEditingController(text: '${chapter.title} · ¶${pIdx + 1}');
    var selectedColor = HighlightColor.amber;

    showModalBottomSheet(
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
                  style: const TextStyle(fontFamily: 'serif', fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 14),
                // 4-color highlight picker
                Row(
                  children: [
                    const Text('Highlight: ', style: TextStyle(fontWeight: FontWeight.w600)),
                    for (final c in HighlightColor.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(c.label),
                          avatar: CircleAvatar(backgroundColor: Color(c.colorValue), radius: 7),
                          selected: selectedColor == c,
                          onSelected: (_) => setSheetState(() => selectedColor = c),
                        ),
                      ),
                  ],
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
                          SnackBar(content: Text('Saved ${selectedColor.label} highlight.')),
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
                                if (mounted) setState(() => _translatingPara = false);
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
                            widget.controller.settings.copyWith(bilingualMode: true),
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
                          preview: text.length > 70 ? '${text.substring(0, 70)}...' : text,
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

    showModalBottomSheet(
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
                  style: TextStyle(fontFamily: 'serif', fontSize: 20, fontWeight: FontWeight.w600),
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
                  style: const TextStyle(fontFamily: 'serif', fontSize: 22, fontWeight: FontWeight.w600),
                ),
                if (currentEntry != null) ...[
                  Text(
                    currentEntry.partOfSpeech,
                    style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 13),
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
                          child: Text(token, style: const TextStyle(fontSize: 14)),
                        ),
                    ],
                  ),
                  if (currentEntry.example != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      '"${currentEntry.example}"',
                      style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 13),
                    ),
                  ],
                ] else
                  const Text('Not in offline starter lexicon. Save as custom flashcard below.'),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: () {
                      widget.controller.addVocabCard(
                        word: selectedWord,
                        partOfSpeech: currentEntry?.partOfSpeech ?? 'word',
                        definition: currentEntry?.definition ?? 'Saved from reading.',
                        contextSentence: contextSentence,
                        novelId: novel.id,
                      );
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Saved "$selectedWord" to Vocabulary flashcards.')),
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

  void _showDisplaySheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => ListenableBuilder(
        listenable: widget.controller,
        builder: (ctx, _) {
          final s = widget.controller.settings;
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Reader display',
                  style: TextStyle(fontFamily: 'serif', fontSize: 22, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                const Text('Theme', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final preset in ReaderThemePreset.values)
                      ChoiceChip(
                        label: Text(preset.label),
                        selected: s.themePreset == preset,
                        onSelected: (_) => widget.controller
                            .updateSettings(s.copyWith(themePreset: preset)),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('Reading mode', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final mode in ReadingMode.values)
                      ChoiceChip(
                        label: Text(mode.label),
                        selected: s.readingMode == mode,
                        onSelected: (_) => _switchReadingMode(mode),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('Font', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final font in ReaderFontOption.values)
                      ChoiceChip(
                        label: Text(font.label),
                        selected: s.fontOption == font,
                        onSelected: (_) => widget.controller
                            .updateSettings(s.copyWith(fontOption: font)),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _sliderTile(
                  label: 'Font size: ${s.fontSize.round()} pt',
                  value: s.fontSize,
                  min: 12,
                  max: 36,
                  divisions: 24,
                  onChanged: (v) =>
                      widget.controller.updateSettings(s.copyWith(fontSize: v)),
                ),
                _sliderTile(
                  label: 'Line spacing: ${s.lineHeight.toStringAsFixed(2)}',
                  value: s.lineHeight,
                  min: 1.1,
                  max: 2.4,
                  divisions: 13,
                  onChanged: (v) =>
                      widget.controller.updateSettings(s.copyWith(lineHeight: v)),
                ),
                _sliderTile(
                  label: 'Side margins: ${s.horizontalMargin.round()} px',
                  value: s.horizontalMargin,
                  min: 8,
                  max: 64,
                  divisions: 14,
                  onChanged: (v) => widget.controller
                      .updateSettings(s.copyWith(horizontalMargin: v)),
                ),
                _sliderTile(
                  label: 'Top/bottom margins: ${s.verticalMargin.round()} px',
                  value: s.verticalMargin,
                  min: 8,
                  max: 72,
                  divisions: 16,
                  onChanged: (v) => widget.controller
                      .updateSettings(s.copyWith(verticalMargin: v)),
                ),
                SwitchListTile(
                  title: const Text('Bilingual view (show translation below)'),
                  value: s.bilingualMode,
                  onChanged: (v) => widget.controller
                      .updateSettings(s.copyWith(bilingualMode: v)),
                ),
                SwitchListTile(
                  title: const Text('Drop cap on first paragraph'),
                  value: s.dropCap,
                  onChanged: (v) =>
                      widget.controller.updateSettings(s.copyWith(dropCap: v)),
                ),
                SwitchListTile(
                  title: const Text('Italicize quoted dialogue'),
                  value: s.italicDialogue,
                  onChanged: (v) => widget.controller
                      .updateSettings(s.copyWith(italicDialogue: v)),
                ),
                SwitchListTile(
                  title: const Text('Show chapter line & page footer'),
                  value: s.showHeaderFooter,
                  onChanged: (v) => widget.controller
                      .updateSettings(s.copyWith(showHeaderFooter: v)),
                ),
                SwitchListTile(
                  title: const Text('Show clock & progress strip'),
                  value: s.showStatusStrip,
                  onChanged: (v) => widget.controller
                      .updateSettings(s.copyWith(showStatusStrip: v)),
                ),
                SwitchListTile(
                  title: const Text('Auto-turn pages'),
                  subtitle: Text('Every ${s.autoTurnSeconds}s (Pages/Curl/Dual modes)'),
                  value: s.autoTurnEnabled,
                  onChanged: (v) {
                    widget.controller
                        .updateSettings(s.copyWith(autoTurnEnabled: v));
                    _syncAutoTurnTimer();
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _sliderTile({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 13)),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ],
      );

  void _showSpeedReadDialog(Novel novel, Chapter chapter) {
    final fullText = chapter.paragraphs
        .map((p) => widget.controller.applyTerms(novel.id, p))
        .join(' ');
    final words = fullText
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return;

    widget.controller.recordReadingDelta(speedReadSession: true);
    var idx = 0;
    var playing = true;
    Timer? timer;

    showDialog(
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
                      border: Border.all(
                        color: Theme.of(ctx).dividerColor,
                      ),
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
                  Text('${idx + 1} / ${words.length} · ${widget.controller.settings.speedReadWpm} WPM'),
                  Slider(
                    value: widget.controller.settings.speedReadWpm.toDouble(),
                    min: 120,
                    max: 900,
                    divisions: 26,
                    onChanged: (v) {
                      widget.controller.updateSettings(
                        widget.controller.settings.copyWith(speedReadWpm: v.round()),
                      );
                      restartTimer();
                      setDialogState(() {});
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    setDialogState(() => idx = 0);
                  },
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
    showModalBottomSheet(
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
                    final found = <({int chIdx, int pIdx, String title, String snippet})>[];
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
                        title: Text(h.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        subtitle: Text(h.snippet, maxLines: 2, overflow: TextOverflow.ellipsis),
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

  void _showChapterNoteSheet(Novel novel, Chapter chapter) {
    final existing = widget.controller.getChapterNote(novel.id, chapter.index);
    final ctrl = TextEditingController(text: existing?.text ?? '');
    showModalBottomSheet(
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
              'Note · ${chapter.title}',
              style: const TextStyle(fontFamily: 'serif', fontSize: 19, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Write thoughts about this chapter...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () {
                  widget.controller.saveChapterNote(novel.id, chapter.index, ctrl.text);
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

  Widget _buildParagraphWidget({
    required Novel novel,
    required Chapter chapter,
    required int pIdx,
    required ReaderThemePalette palette,
    required ReaderSettings settings,
  }) {
    final raw = widget.controller.applyTerms(novel.id, chapter.paragraphs[pIdx]);
    final isTtsHere = widget.controller.ttsNovelId == novel.id &&
        widget.controller.ttsChapterIndex == chapter.index &&
        widget.controller.ttsParagraphIndex == pIdx &&
        widget.controller.ttsPlaying;

    final hls = widget.controller.highlights
        .where((h) =>
            h.novelId == novel.id &&
            h.chapterIndex == chapter.index &&
            h.paragraphIndex == pIdx)
        .toList();

    final baseStyle = TextStyle(
      fontFamily: settings.fontOption.familyName,
      fontSize: settings.fontSize,
      height: settings.lineHeight,
      color: palette.text,
      letterSpacing: settings.fontOption == ReaderFontOption.humanist ? 0.35 : 0.0,
      fontStyle: settings.italicDialogue &&
              (raw.trimLeft().startsWith('"') || raw.trimLeft().startsWith('“'))
          ? FontStyle.italic
          : FontStyle.normal,
    );

    final bgColor = isTtsHere
        ? palette.accent.withValues(alpha: 0.14)
        : (hls.isNotEmpty
            ? Color(hls.first.color.colorValue).withValues(alpha: 0.22)
            : Colors.transparent);

    final displayRaw = (settings.paragraphIndent && !novel.rtl && !settings.dropCap)
        ? '      $raw'
        : raw;

    Widget content;
    if (isTtsHere && settings.ttsHighlightWord) {
      final words = raw.split(RegExp(r'\s+'));
      final activeW = widget.controller.ttsWordIndex.clamp(0, math.max(0, words.length - 1));
      content = RichText(
        textDirection: novel.rtl ? TextDirection.rtl : TextDirection.ltr,
        textAlign: settings.justifyText ? TextAlign.justify : TextAlign.start,
        text: TextSpan(
          style: baseStyle,
          children: [
            for (var i = 0; i < words.length; i++)
              TextSpan(
                text: i == words.length - 1 ? words[i] : '${words[i]} ',
                style: i == activeW
                    ? baseStyle.copyWith(
                        backgroundColor: palette.accent.withValues(alpha: 0.45),
                        fontWeight: FontWeight.w600,
                      )
                    : null,
              ),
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

    final isTtsInChapter = widget.controller.ttsNovelId == novel.id &&
        widget.controller.ttsChapterIndex == chapter.index &&
        widget.controller.ttsPlaying;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 220),
      opacity: (isTtsInChapter && !isTtsHere && settings.ttsDimOtherParagraphs)
          ? 0.38
          : 1.0,
      child: GestureDetector(
        onLongPress: () => _showParagraphActions(novel, chapter, pIdx),
        child: Container(
          margin: EdgeInsets.only(bottom: settings.paragraphSpacing),
          padding: bgColor == Colors.transparent
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment:
                novel.rtl ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(6),
                hoverColor: palette.accent.withValues(alpha: 0.06),
                onTap: () {
                  if (isTtsInChapter && settings.ttsTapToJump) {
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: content,
                ),
              ),
              if (settings.bilingualMode && translation != null) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated,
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
        final palette = ReaderThemePalette.resolve(
          s,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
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

        return Theme(
          data: palette.toThemeData(),
          child: Scaffold(
            backgroundColor: palette.background,
            body: SafeArea(
              child: Stack(
                children: [
                  if (_webFallbackUrl != null && _webFallbackChIdx != null)
                    WebViewHtmlLoader(
                      url: _webFallbackUrl!,
                      onHtmlReady: (resolvedUrl, html) {
                        final targetCh = _webFallbackChIdx!;
                        final saved = widget.controller.saveRenderedChapterHtml(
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
                      if (s.showHeaderFooter)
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
                                  chapter.title,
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
                            : (_fetchError != null && chapter.paragraphs.isEmpty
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
                                            alignment: WrapAlignment.center,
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
                                                label: const Text('Retry'),
                                              ),
                                              if (chapter.sourceUrl != null &&
                                                  chapter.sourceUrl!.startsWith('http'))
                                                OutlinedButton.icon(
                                                  onPressed: () async {
                                                    await Navigator.of(context).push(
                                                      MaterialPageRoute(
                                                        builder: (_) =>
                                                            InAppBrowserScreen(
                                                          controller:
                                                              widget.controller,
                                                          initialUrl:
                                                              chapter.sourceUrl!,
                                                          sourceName:
                                                              novel.sourceName,
                                                          saveToNovelId:
                                                              novel.id,
                                                          saveToChapterIndex:
                                                              chIdx,
                                                        ),
                                                      ),
                                                    );
                                                    if (!mounted) return;
                                                    final fresh = widget.controller
                                                        .novelById(novel.id)
                                                        ?.chapters[chIdx];
                                                    if (fresh != null &&
                                                        fresh.paragraphs.isNotEmpty) {
                                                      setState(() {
                                                        _fetchError = null;
                                                        _fetchingChapter = false;
                                                      });
                                                    }
                                                  },
                                                  icon: const Icon(
                                                    Icons.open_in_browser_rounded,
                                                    size: 17,
                                                  ),
                                                  label: const Text(
                                                    'Open in browser',
                                                  ),
                                                ),
                                              if (chIdx + 1 < novel.chapters.length)
                                                OutlinedButton(
                                                  onPressed: () =>
                                                      _goToChapter(chIdx + 1),
                                                  child:
                                                      const Text('Next chapter'),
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
                                  setState(() => _currentPageIndex = page);
                                  final firstPara = pages[page].isNotEmpty ? pages[page].first : 0;
                                  _persistPosition(chIdx, firstPara);
                                },
                                itemBuilder: (_, pageIdx) {
                                  final indices = pages[pageIdx];
                                  final pageBody = s.readingMode == ReadingMode.curl
                                      ? AnimatedBuilder(
                                          animation: _pageController,
                                          builder: (context, child) {
                                            double delta = 0;
                                            if (_pageController.position.haveDimensions) {
                                              delta = (_pageController.page ?? pageIdx.toDouble()) - pageIdx;
                                            }
                                            final angle = delta.clamp(-0.6, 0.6) * 0.35;
                                            return Transform(
                                              alignment: Alignment.centerLeft,
                                              transform: Matrix4.identity()
                                                ..setEntry(3, 2, 0.001)
                                                ..rotateY(angle),
                                              child: child,
                                            );
                                          },
                                          child: _pageContent(novel, chapter, indices, dual, palette, s),
                                        )
                                      : _pageContent(novel, chapter, indices, dual, palette, s);
                                  return pageBody;
                                },
                              )
                            : NotificationListener<ScrollNotification>(
                                onNotification: (notif) {
                                  if (notif is ScrollEndNotification &&
                                      _scrollController.hasClients &&
                                      _scrollController.position.maxScrollExtent > 0) {
                                    final frac = _scrollController.offset /
                                        _scrollController.position.maxScrollExtent;
                                    final p = (frac * (chapter.paragraphs.length - 1))
                                        .round()
                                        .clamp(0, math.max(0, chapter.paragraphs.length - 1))
                                        .toInt();
                                    if (p != _currentParagraphIndex) {
                                      _persistPosition(chIdx, p);
                                    }
                                  }
                                  return false;
                                },
                                child: ListView(
                                  controller: _scrollController,
                                  padding: EdgeInsets.fromLTRB(
                                    s.horizontalMargin,
                                    s.verticalMargin,
                                    s.horizontalMargin,
                                    96,
                                  ),
                                  children: [
                                    Text(
                                      chapter.title,
                                      textDirection: novel.rtl
                                          ? TextDirection.rtl
                                          : TextDirection.ltr,
                                      style: TextStyle(
                                        fontFamily: 'serif',
                                        fontSize: (s.fontSize + 8).clamp(20.0, 40.0),
                                        fontWeight: FontWeight.w600,
                                        color: palette.text,
                                        height: 1.2,
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    for (var i = 0; i < chapter.paragraphs.length; i++)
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
                                          child: OutlinedButton.icon(
                                            onPressed: chIdx > 0
                                                ? () => _goToChapter(chIdx - 1)
                                                : null,
                                            icon: const Icon(Icons.chevron_left),
                                            label: const Text('Previous'),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: FilledButton.icon(
                                            onPressed: () {
                                              widget.controller
                                                  .setChapterRead(novel.id, chIdx, true);
                                              if (chIdx + 1 < novel.chapters.length) {
                                                _goToChapter(chIdx + 1);
                                              }
                                            },
                                            icon: const Icon(Icons.chevron_right),
                                            label: Text(
                                              chIdx + 1 < novel.chapters.length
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
                      if (s.showHeaderFooter)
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
                                style: TextStyle(color: palette.mutedText, fontSize: 11),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  isPaged
                                      ? 'Page ${_currentPageIndex + 1}/${pages.length}'
                                      : '${chapter.wordCount} words',
                                  textAlign: TextAlign.end,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: palette.mutedText, fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),

                  // Top overlay chrome
                  if (_chromeVisible)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          border: Border(bottom: BorderSide(color: palette.border)),
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.arrow_back),
                              onPressed: () => Navigator.pop(context),
                            ),
                            Expanded(
                              child: Text(
                                novel.displayTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontFamily: 'serif', fontSize: 16, fontWeight: FontWeight.w600),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Search in book',
                              icon: const Icon(Icons.search),
                              onPressed: () => _showInBookSearch(novel),
                            ),
                            IconButton(
                              tooltip: 'Chapter note',
                              icon: const Icon(Icons.edit_note),
                              onPressed: () => _showChapterNoteSheet(novel, chapter),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Bottom overlay chrome
                  if (_chromeVisible)
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          border: Border(top: BorderSide(color: palette.border)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  tooltip: 'Previous chapter',
                                  onPressed: chIdx > 0 ? () => _goToChapter(chIdx - 1) : null,
                                  icon: const Icon(Icons.skip_previous),
                                ),
                                Expanded(
                                  child: Slider(
                                    value: progressValue.clamp(0.0, 1.0),
                                    onChanged: (v) {
                                      final targetCh =
                                          (v * (novel.chapters.length - 1)).round();
                                      if (targetCh != chIdx) _goToChapter(targetCh);
                                    },
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Next chapter',
                                  onPressed: chIdx + 1 < novel.chapters.length
                                      ? () => _goToChapter(chIdx + 1)
                                      : null,
                                  icon: const Icon(Icons.skip_next),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _barTool(
                                  icon: Icons.headphones,
                                  label: 'Listen',
                                  onTap: () {
                                    widget.controller.startTts(
                                      novelId: novel.id,
                                      chapterIndex: chIdx,
                                      paragraphIndex: _currentParagraphIndex,
                                    );
                                    if (widget.controller.settings
                                        .ttsOpenPlayerOnListen) {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => ListeningScreen(
                                            controller: widget.controller,
                                          ),
                                        ),
                                      );
                                    } else {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: const Text(
                                            'Listening on page.',
                                          ),
                                          action: SnackBarAction(
                                            label: 'Open player',
                                            onPressed: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      ListeningScreen(
                                                    controller:
                                                        widget.controller,
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                ),
                                _barTool(
                                  icon: Icons.flash_on,
                                  label: 'Speed Read',
                                  onTap: () => _showSpeedReadDialog(novel, chapter),
                                ),
                                _barTool(
                                  icon: Icons.text_fields,
                                  label: 'Display',
                                  onTap: _showDisplaySheet,
                                ),
                                _barTool(
                                  icon: Icons.more_horiz,
                                  label: 'Actions',
                                  onTap: () => _showParagraphActions(
                                    novel,
                                    chapter,
                                    _currentParagraphIndex.clamp(
                                      0,
                                      math.max(0, chapter.paragraphs.length - 1),
                                    ),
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
    bool dual,
    ReaderThemePalette palette,
    ReaderSettings s,
  ) {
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
      padding: EdgeInsets.symmetric(
        horizontal: s.horizontalMargin,
        vertical: s.verticalMargin,
      ),
      children: [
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
    required VoidCallback onTap,
  }) =>
      Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5),
                ),
              ],
            ),
          ),
        ),
      );
}
