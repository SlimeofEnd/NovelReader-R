import 'package:flutter/material.dart';

import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/pill_app_bar.dart';

/// Dedicated Vocabulary & Flashcards screen with pill segmented toggle
/// matching the reference empty & caught-up states.
class VocabularyScreen extends StatefulWidget {
  const VocabularyScreen({
    super.key,
    required this.controller,
    this.startInFlashcards = false,
  });

  final AppController controller;
  final bool startInFlashcards;

  @override
  State<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends State<VocabularyScreen> {
  late bool _flashcardsMode;
  int _cardIndex = 0;
  bool _showBack = false;

  @override
  void initState() {
    super.initState();
    _flashcardsMode = widget.startInFlashcards;
  }

  void _showTextSizeSheet(BuildContext context, ReaderThemePalette palette) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: widget.controller,
        builder: (ctx, _) {
          final scale = widget.controller.settings.vocabTextScale;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Text size',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Text(
                        '${(scale * 100).round()}%',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          color: palette.mutedText,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text('A',
                          style: TextStyle(
                              fontSize: 14, color: palette.mutedText)),
                      Expanded(
                        child: Slider(
                          value: scale,
                          min: 0.8,
                          max: 1.4,
                          divisions: 12,
                          onChanged: (v) => widget.controller.updateSettings(
                            widget.controller.settings
                                .copyWith(vocabTextScale: v),
                          ),
                        ),
                      ),
                      Text('A', style: TextStyle(fontSize: 22, color: palette.text)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      'From your reading: "The lantern flickered as she stepped into the archive."',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontStyle: FontStyle.italic,
                        fontSize: 14 * scale,
                        color: palette.text,
                        height: 1.45,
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final palette = ReaderThemePalette.resolve(
          widget.controller.settings,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );
        final scale = widget.controller.settings.vocabTextScale;
        final cards = widget.controller.vocab;
        final dueCards = cards
            .where((c) =>
                c.nextReviewAt == null || !c.nextReviewAt!.isAfter(DateTime.now()))
            .toList();

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PillAppBar(
                  title: _flashcardsMode ? 'Flashcards' : 'Vocabulary',
                  palette: palette,
                  trailing: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _modeIcon(
                          icon: Icons.format_size_rounded,
                          tooltip: 'Text size',
                          selected: false,
                          palette: palette,
                          onTap: () => _showTextSizeSheet(context, palette),
                        ),
                        _modeIcon(
                          icon: Icons.text_fields_rounded,
                          tooltip: 'Vocabulary list',
                          selected: !_flashcardsMode,
                          palette: palette,
                          onTap: () => setState(() => _flashcardsMode = false),
                        ),
                        _modeIcon(
                          icon: Icons.style_outlined,
                          tooltip: 'Flashcards',
                          selected: _flashcardsMode,
                          palette: palette,
                          onTap: () => setState(() {
                            _flashcardsMode = true;
                            _showBack = false;
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: _flashcardsMode
                      ? _buildFlashcards(dueCards, palette, scale)
                      : _buildWordList(cards, palette, scale),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _modeIcon({
    required IconData icon,
    required String tooltip,
    required bool selected,
    required ReaderThemePalette palette,
    required VoidCallback onTap,
  }) =>
      Tooltip(
        message: tooltip,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected
                  ? palette.accent.withValues(alpha: 0.18)
                  : Colors.transparent,
            ),
            child: Icon(
              icon,
              size: 18,
              color: selected ? palette.accent : palette.mutedText,
            ),
          ),
        ),
      );

  Widget _buildWordList(
    List cards,
    ReaderThemePalette palette,
    double scale,
  ) {
    if (cards.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_rounded,
                  size: 46, color: palette.mutedText.withValues(alpha: 0.7)),
              const SizedBox(height: 16),
              Text(
                'Your vocabulary is empty',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 22 * scale,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'While reading, double-tap or long-press a paragraph and look up a word in the dictionary to save it here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.mutedText,
                  fontSize: 13.5 * scale,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      itemCount: cards.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final card = cards[i];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          card.word,
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 18 * scale,
                            fontWeight: FontWeight.w600,
                            color: palette.text,
                          ),
                        ),
                        if (card.partOfSpeech.isNotEmpty)
                          Text(
                            card.partOfSpeech,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11 * scale,
                              color: palette.accent,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      card.definition,
                      style: TextStyle(
                        color: palette.mutedText,
                        fontSize: 13 * scale,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.delete_outline,
                    size: 19, color: palette.mutedText),
                onPressed: () => widget.controller.deleteVocabCard(card.id),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFlashcards(
    List dueCards,
    ReaderThemePalette palette,
    double scale,
  ) {
    final darkOnAccent = palette.accent.computeLuminance() > 0.35
        ? const Color(0xFF1A1510)
        : Colors.white;

    if (dueCards.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.inbox_outlined,
                  size: 46, color: palette.mutedText.withValues(alpha: 0.7)),
              const SizedBox(height: 16),
              Text(
                'Nothing due right now',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 22 * scale,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'You\'ve reviewed everything that\'s due. Save more words while reading, or check back later.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.mutedText,
                  fontSize: 13.5 * scale,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: darkOnAccent,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 36, vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Done',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      );
    }

    final idx = _cardIndex.clamp(0, dueCards.length - 1);
    final card = dueCards[idx];

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Text(
            'Due: ${dueCards.length} · Card ${idx + 1}',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: palette.mutedText,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => setState(() => _showBack = !_showBack),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      card.word,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 30 * scale,
                        fontWeight: FontWeight.w600,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_showBack) ...[
                      Text(
                        card.definition,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16 * scale,
                          color: palette.text,
                          height: 1.5,
                        ),
                      ),
                      if (card.contextSentence.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          '"${card.contextSentence}"',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13 * scale,
                            fontStyle: FontStyle.italic,
                            color: palette.mutedText,
                          ),
                        ),
                      ],
                    ] else
                      Text(
                        'Tap card to reveal definition',
                        style: TextStyle(
                          fontSize: 13 * scale,
                          color: palette.mutedText,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    widget.controller.reviewVocabCard(card.id, quality: 0);
                    setState(() {
                      _showBack = false;
                      _cardIndex = (idx + 1) % dueCards.length;
                    });
                  },
                  child: const Text('Again'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    widget.controller.reviewVocabCard(card.id, quality: 1);
                    setState(() => _showBack = false);
                  },
                  child: const Text('Good'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: darkOnAccent,
                  ),
                  onPressed: () {
                    widget.controller.reviewVocabCard(card.id, quality: 2);
                    setState(() => _showBack = false);
                  },
                  child: const Text('Easy'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
