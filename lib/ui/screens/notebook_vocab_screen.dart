import 'dart:math';

import 'package:flutter/material.dart';

import '../../models/annotations.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';

class NotebookVocabScreen extends StatefulWidget {
  const NotebookVocabScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<NotebookVocabScreen> createState() => _NotebookVocabScreenState();
}

class _NotebookVocabScreenState extends State<NotebookVocabScreen> {
  HighlightColor? _colorFilter;
  int _cardIndex = 0;
  bool _showBack = false;
  bool _quizMode = false;
  int _quizScore = 0;
  int _quizAttempted = 0;
  String? _quizFeedback;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final palette = ReaderThemePalette.resolve(
      c.settings,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 6),
                child: Text(
                  'Notebook & Vocab',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const TabBar(
                tabs: [
                  Tab(text: 'Highlights'),
                  Tab(text: 'Bookmarks'),
                  Tab(text: 'Flashcards'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _buildHighlightsTab(c, palette),
                    _buildBookmarksTab(c, palette),
                    _buildVocabTab(c, palette),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHighlightsTab(AppController c, ReaderThemePalette palette) {
    final filtered = c.highlights
        .where((h) => _colorFilter == null || h.color == _colorFilter)
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 156),
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('All'),
              selected: _colorFilter == null,
              onSelected: (_) => setState(() => _colorFilter = null),
            ),
            for (final color in HighlightColor.values)
              ChoiceChip(
                label: Text(color.label),
                avatar: CircleAvatar(backgroundColor: Color(color.colorValue), radius: 7),
                selected: _colorFilter == color,
                onSelected: (_) => setState(() => _colorFilter = color),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No highlights yet. Double-tap or long-press a paragraph in the Reader.')),
          )
        else
          for (final h in filtered)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Color(h.color.colorValue),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            c.novelById(h.novelId)?.displayTitle ?? 'Book',
                            style: TextStyle(color: palette.mutedText, fontSize: 12),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () => c.deleteHighlight(h.id),
                        ),
                      ],
                    ),
                    Text(
                      '"${h.quote}"',
                      style: const TextStyle(fontFamily: 'serif', fontSize: 15, height: 1.45),
                    ),
                    if (h.note.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Note: ${h.note}',
                        style: TextStyle(color: palette.accent, fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildBookmarksTab(AppController c, ReaderThemePalette palette) {
    final bms = c.bookmarks;
    if (bms.isEmpty) {
      return const Center(child: Text('No named bookmarks yet.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 156),
      itemCount: bms.length,
      itemBuilder: (_, i) {
        final b = bms[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: Icon(Icons.bookmark, color: palette.accent),
            title: Text(b.label),
            subtitle: Text(
              '${c.novelById(b.novelId)?.displayTitle ?? "Book"} · Ch. ${b.chapterIndex + 1}'
              '${b.preview.isNotEmpty ? "\n${b.preview}" : ""}',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () => c.deleteBookmark(b.id),
            ),
          ),
        );
      },
    );
  }

  Widget _buildVocabTab(AppController c, ReaderThemePalette palette) {
    final cards = c.vocab;
    if (cards.isEmpty) {
      return const Center(child: Text('No saved vocabulary cards yet. Look up a word inside the Reader.'));
    }
    final safeIdx = _cardIndex.clamp(0, cards.length - 1);
    final current = cards[safeIdx];

    if (_quizMode && cards.length >= 2) {
      final distractors = cards.where((x) => x.id != current.id).toList()
        ..shuffle(Random(safeIdx + _quizAttempted));
      final options = [current, ...distractors.take(3)]
        ..shuffle(Random(safeIdx + _quizScore + 7));
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 156),
        children: [
          Row(
            children: [
              Text(
                'Quiz · $_quizScore / $_quizAttempted',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => setState(() => _quizMode = false),
                child: const Text('Flashcard mode'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Text('Which word matches this definition?', style: TextStyle(fontSize: 13)),
                  const SizedBox(height: 10),
                  Text(
                    current.definition,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: 'serif', fontSize: 17, height: 1.45),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          for (final opt in options)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                onPressed: () {
                  final correct = opt.id == current.id;
                  c.reviewVocabCard(current.id, quality: correct ? 1 : 0);
                  setState(() {
                    _quizAttempted++;
                    if (correct) _quizScore++;
                    _quizFeedback = correct
                        ? 'Correct: ${current.word}'
                        : 'Answer was: ${current.word}';
                    _cardIndex = (safeIdx + 1) % cards.length;
                  });
                },
                child: Text(opt.word),
              ),
            ),
          if (_quizFeedback != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_quizFeedback!, textAlign: TextAlign.center),
            ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 156),
      children: [
        Row(
          children: [
            Text('${cards.length} cards · Card ${safeIdx + 1}/${cards.length}'),
            const Spacer(),
            if (cards.length >= 2)
              TextButton.icon(
                onPressed: () => setState(() {
                  _quizMode = true;
                  _quizFeedback = null;
                }),
                icon: const Icon(Icons.quiz_outlined, size: 18),
                label: const Text('Mini-game quiz'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () => setState(() => _showBack = !_showBack),
          child: Card(
            child: Container(
              constraints: const BoxConstraints(minHeight: 190),
              padding: const EdgeInsets.all(24),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    current.word,
                    style: const TextStyle(
                      fontFamily: 'serif',
                      fontSize: 30,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (current.partOfSpeech.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      current.partOfSpeech,
                      style: TextStyle(color: palette.mutedText, fontStyle: FontStyle.italic),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (_showBack) ...[
                    Text(
                      current.definition,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15.5, height: 1.45),
                    ),
                    if (current.contextSentence.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        '"${current.contextSentence}"',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: palette.mutedText, fontSize: 13),
                      ),
                    ],
                  ] else
                    Text(
                      'Tap card to reveal definition',
                      style: TextStyle(color: palette.mutedText, fontSize: 13),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            OutlinedButton(
              onPressed: () {
                c.reviewVocabCard(current.id, quality: 0);
                setState(() {
                  _showBack = false;
                  _cardIndex = (safeIdx + 1) % cards.length;
                });
              },
              child: const Text('Again'),
            ),
            FilledButton(
              onPressed: () {
                c.reviewVocabCard(current.id, quality: 1);
                setState(() {
                  _showBack = false;
                  _cardIndex = (safeIdx + 1) % cards.length;
                });
              },
              child: const Text('Good'),
            ),
            OutlinedButton(
              onPressed: () {
                c.reviewVocabCard(current.id, quality: 2);
                setState(() {
                  _showBack = false;
                  _cardIndex = (safeIdx + 1) % cards.length;
                });
              },
              child: const Text('Easy'),
            ),
          ],
        ),
        const Divider(height: 30),
        const Text('Saved words', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        for (final v in cards)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(v.word),
            subtitle: Text('Mastery ${v.masteryLevel}/5 · ${v.definition}', maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline, size: 18),
              onPressed: () => c.deleteVocabCard(v.id),
            ),
          ),
      ],
    );
  }
}
