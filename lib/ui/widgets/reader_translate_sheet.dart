import 'package:flutter/material.dart';

import '../../models/novel.dart';
import '../../models/settings.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';

/// Reference-matched "Translate this chapter" modal bottom sheet (`49623o.jpg`)
/// using clean-room honest engines: user BYOK AI provider or offline glossary mode.
Future<void> showReaderTranslateSheet({
  required BuildContext context,
  required AppController controller,
  required Novel novel,
  required int chapterIndex,
  required VoidCallback onOpenAiSettings,
  required VoidCallback onOpenGlossary,
  required VoidCallback onOpenStorySoFar,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _ReaderTranslateSheetBody(
      controller: controller,
      novelId: novel.id,
      chapterIndex: chapterIndex,
      onOpenAiSettings: onOpenAiSettings,
      onOpenGlossary: onOpenGlossary,
      onOpenStorySoFar: onOpenStorySoFar,
    ),
  );
}

class _ReaderTranslateSheetBody extends StatefulWidget {
  const _ReaderTranslateSheetBody({
    required this.controller,
    required this.novelId,
    required this.chapterIndex,
    required this.onOpenAiSettings,
    required this.onOpenGlossary,
    required this.onOpenStorySoFar,
  });

  final AppController controller;
  final String novelId;
  final int chapterIndex;
  final VoidCallback onOpenAiSettings;
  final VoidCallback onOpenGlossary;
  final VoidCallback onOpenStorySoFar;

  @override
  State<_ReaderTranslateSheetBody> createState() =>
      _ReaderTranslateSheetBodyState();
}

class _ReaderTranslateSheetBodyState extends State<_ReaderTranslateSheetBody> {
  static const _languages = [
    'English',
    'Spanish',
    'French',
    'German',
    'Japanese',
    'Korean',
    'Chinese',
    'Portuguese',
    'Arabic',
    'Hindi',
    'Russian',
    'Italian',
  ];

  bool _polishMode = false;
  bool _offlineEngine = false;
  bool _busy = false;
  int _done = 0;
  int _total = 0;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _polishMode = s.translationMode == 'polish';
    _offlineEngine =
        s.translationProvider == TranslationProviderKind.offlineDemo ||
            s.translationApiKey.trim().isEmpty;
  }

  Future<void> _translateCurrent() async {
    if (_busy) return;
    final s = widget.controller.settings;
    setState(() {
      _busy = true;
      _done = 0;
      _total = 0;
    });
    try {
      final count = await widget.controller.translateChapter(
        novelId: widget.novelId,
        chapterIndex: widget.chapterIndex,
        polish: _polishMode,
        offlineOnly: _offlineEngine,
        targetLanguage: s.targetLanguage,
        onProgress: (done, total) {
          if (mounted) {
            setState(() {
              _done = done;
              _total = total;
            });
          }
        },
      );
      if (!mounted) return;
      widget.controller.updateSettings(s.copyWith(bilingualMode: true));
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_polishMode ? 'Polished' : 'Translated'} $count paragraph(s). Bilingual view enabled.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Translation failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _summarize(ReaderThemePalette palette) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final summary = await widget.controller.summarizeChapter(
        novelId: widget.novelId,
        chapterIndex: widget.chapterIndex,
        offlineOnly: _offlineEngine,
      );
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (dCtx) => AlertDialog(
          title: const Text('Chapter summary'),
          content: SingleChildScrollView(
            child: Text(summary, style: const TextStyle(height: 1.45)),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Summary failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editInstructions(ReaderSettings s) async {
    final ctrl = TextEditingController(text: s.translationInstructions);
    final saved = await showDialog<String>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Translation instructions'),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Tone, style, honorifics, words to keep untouched...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dCtx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != null) {
      widget.controller.updateSettings(
        s.copyWith(translationInstructions: saved),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (ctx, _) {
        final s = widget.controller.settings;
        final novel = widget.controller.novelById(widget.novelId);
        if (novel == null) return const SizedBox.shrink();
        final palette = ReaderThemePalette.resolve(
          s,
          systemBrightness: MediaQuery.platformBrightnessOf(ctx),
        );
        final darkOnAccent = palette.accent.computeLuminance() > 0.35
            ? const Color(0xFF14120F)
            : Colors.white;
        final leftChapters = (novel.chapters.length -
                novel.chapters
                    .where((c) => c.translatedParagraphs.isNotEmpty)
                    .length)
            .clamp(0, novel.chapters.length);

        return Material(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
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
                        color: palette.mutedText.withValues(alpha: 0.42),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  // Header row
                  Row(
                    children: [
                      Icon(Icons.auto_awesome, size: 19, color: palette.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Translate this chapter',
                          style: TextStyle(
                            color: palette.text,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'AI & provider settings',
                        icon: Icon(Icons.tune_rounded, color: palette.mutedText),
                        onPressed: () {
                          Navigator.pop(ctx);
                          widget.onOpenAiSettings();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Translate | Polish toggle pill
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _pillToggle(
                          palette: palette,
                          label: 'Translate',
                          selected: !_polishMode,
                          onTap: () {
                            setState(() => _polishMode = false);
                            widget.controller.updateSettings(
                              s.copyWith(translationMode: 'translate'),
                            );
                          },
                        ),
                        _pillToggle(
                          palette: palette,
                          label: 'Polish',
                          selected: _polishMode,
                          onTap: () {
                            setState(() => _polishMode = true);
                            widget.controller.updateSettings(
                              s.copyWith(translationMode: 'polish'),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // AI | Offline engine segmented bar
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _engineTab(
                            palette: palette,
                            icon: Icons.auto_awesome,
                            label: 'AI (BYOK)',
                            selected: !_offlineEngine,
                            onTap: () => setState(() => _offlineEngine = false),
                          ),
                        ),
                        Expanded(
                          child: _engineTab(
                            palette: palette,
                            icon: Icons.translate_rounded,
                            label: 'Offline',
                            selected: _offlineEngine,
                            onTap: () => setState(() => _offlineEngine = true),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Primary action card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'This chapter · into',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.mutedText,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: palette.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: palette.border),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  isDense: true,
                                  value: _languages.contains(s.targetLanguage)
                                      ? s.targetLanguage
                                      : 'English',
                                  items: _languages
                                      .map(
                                        (lang) => DropdownMenuItem(
                                          value: lang,
                                          child: Text(
                                            lang,
                                            style: const TextStyle(fontSize: 13),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      widget.controller.updateSettings(
                                        s.copyWith(targetLanguage: v),
                                      );
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: palette.accent,
                              foregroundColor: darkOnAccent,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _busy ? null : _translateCurrent,
                            icon: _busy
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: darkOnAccent,
                                    ),
                                  )
                                : const Icon(Icons.translate_rounded, size: 18),
                            label: Text(
                              _busy
                                  ? (_total > 0
                                      ? 'Working $_done / $_total...'
                                      : 'Working...')
                                  : (_polishMode
                                      ? 'Polish this chapter'
                                      : 'Translate this chapter'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 2-col row: Summarize | All chapters
                  Row(
                    children: [
                      Expanded(
                        child: _actionTile(
                          palette: palette,
                          icon: Icons.subject_rounded,
                          title: 'Summarize',
                          subtitle: 'This chapter',
                          onTap: () => _summarize(palette),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _actionTile(
                          palette: palette,
                          icon: Icons.library_books_outlined,
                          title: 'All chapters',
                          subtitle: '$leftChapters left',
                          onTap: () async {
                            if (_busy) return;
                            final messenger = ScaffoldMessenger.of(context);
                            Navigator.pop(ctx);
                            final batchLimit = leftChapters > 3 ? 3 : leftChapters;
                            var doneCh = 0;
                            for (var i = 0;
                                i < novel.chapters.length && doneCh < batchLimit;
                                i++) {
                              if (novel.chapters[i].translatedParagraphs.isEmpty &&
                                  novel.chapters[i].paragraphs.isNotEmpty) {
                                await widget.controller.translateChapter(
                                  novelId: widget.novelId,
                                  chapterIndex: i,
                                  polish: _polishMode,
                                  offlineOnly: _offlineEngine,
                                  targetLanguage: s.targetLanguage,
                                );
                                doneCh++;
                              }
                            }
                            widget.controller.updateSettings(
                              s.copyWith(bilingualMode: true),
                            );
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  doneCh > 0
                                      ? 'Processed next $doneCh chapter(s). Bilingual view enabled.'
                                      : 'All loaded chapters already translated.',
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Story so far card
                  _actionTile(
                    palette: palette,
                    icon: Icons.auto_stories_outlined,
                    title: 'Story so far',
                    subtitle: 'Spoiler-free recap · People & places',
                    onTap: () {
                      Navigator.pop(ctx);
                      widget.onOpenStorySoFar();
                    },
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'FOR THIS NOVEL',
                    style: TextStyle(
                      color: palette.mutedText,
                      fontSize: 11.5,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Material(
                    color: palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text('Auto-translate'),
                          subtitle: Text(
                            'Each chapter as you reach it',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontSize: 12,
                            ),
                          ),
                          value: s.autoTranslateChapters,
                          activeThumbColor: palette.accent,
                          onChanged: (v) => widget.controller.updateSettings(
                            s.copyWith(autoTranslateChapters: v),
                          ),
                        ),
                        Divider(
                          height: 1,
                          color: palette.border.withValues(alpha: 0.6),
                        ),
                        SwitchListTile(
                          title: const Text('Translate title & chapter list'),
                          subtitle: Text(
                            'Shown translated on the novel page',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontSize: 12,
                            ),
                          ),
                          value: novel.showTranslatedTitle,
                          activeThumbColor: palette.accent,
                          onChanged: (v) async {
                            if (v && novel.translatedTitle == null) {
                              await widget.controller
                                  .translateNovelTitle(novel.id);
                            } else {
                              widget.controller.updateNovel(
                                novel.copyWith(showTranslatedTitle: v),
                              );
                            }
                          },
                        ),
                        Divider(
                          height: 1,
                          color: palette.border.withValues(alpha: 0.6),
                        ),
                        ListTile(
                          title: const Text('Glossary'),
                          subtitle: Text(
                            'Names and terms kept consistent',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontSize: 12,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: palette.mutedText,
                          ),
                          onTap: () {
                            Navigator.pop(ctx);
                            widget.onOpenGlossary();
                          },
                        ),
                        Divider(
                          height: 1,
                          color: palette.border.withValues(alpha: 0.6),
                        ),
                        ListTile(
                          title: const Text('Instructions'),
                          subtitle: Text(
                            s.translationInstructions.isEmpty
                                ? 'Tone, style, words to keep'
                                : s.translationInstructions,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.mutedText,
                              fontSize: 12,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: palette.mutedText,
                          ),
                          onTap: () => _editInstructions(s),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      _offlineEngine
                          ? 'Local offline glossary mode · zero data leaves this device'
                          : 'Uses your own API key · billed by your provider',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.mutedText,
                        fontSize: 11.5,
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

  Widget _pillToggle({
    required ReaderThemePalette palette,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? palette.accent.withValues(alpha: palette.isDark ? 0.28 : 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: selected ? palette.accent : palette.mutedText,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _engineTab({
    required ReaderThemePalette palette,
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? palette.accent.withValues(alpha: palette.isDark ? 0.26 : 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? palette.accent : palette.mutedText,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: selected ? palette.accent : palette.mutedText,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionTile({
    required ReaderThemePalette palette,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 18, color: palette.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.mutedText,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
