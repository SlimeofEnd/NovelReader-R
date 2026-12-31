import '../models/novel.dart';

class MentionedEntity {
  const MentionedEntity({
    required this.name,
    required this.mentions,
    required this.firstChapterIndex,
    this.note,
    this.gender,
  });

  final String name;
  final int mentions;
  final int firstChapterIndex;
  final String? note;
  final CharacterGender? gender;
}

class StoryRecap {
  const StoryRecap({
    required this.horizonChapterIndex,
    required this.welcomeBackLine,
    required this.chapterSummaries,
    required this.entities,
  });

  /// Highest chapter index included (inclusive). Nothing past this is ever exposed.
  final int horizonChapterIndex;
  final String welcomeBackLine;
  final List<String> chapterSummaries;
  final List<MentionedEntity> entities;
}

/// Deterministic, strictly spoiler-free "Story so far" recap engine.
class RecapService {
  const RecapService();

  static const Set<String> _stopWords = {
    'The', 'And', 'But', 'For', 'Not', 'With', 'From', 'That', 'This',
    'They', 'Their', 'There', 'When', 'Where', 'What', 'Which', 'While',
    'Chapter', 'Part', 'Prologue', 'Epilogue', 'Then', 'After', 'Before',
    'Into', 'Over', 'Under', 'She', 'Her', 'His', 'Him', 'You', 'Your',
    'Our', 'One', 'Two', 'Three', 'Once', 'Still', 'Every', 'Never', 'Always',
  };

  StoryRecap buildRecap(Novel novel, {int? upToChapterIndex}) {
    if (novel.chapters.isEmpty) {
      return const StoryRecap(
        horizonChapterIndex: 0,
        welcomeBackLine: 'No chapters imported yet.',
        chapterSummaries: [],
        entities: [],
      );
    }

    final horizon = (upToChapterIndex ?? novel.lastChapterIndex)
        .clamp(0, novel.chapters.length - 1);
    final allowedChapters = novel.chapters.sublist(0, horizon + 1);

    final summaries = <String>[];
    final mentionCounts = <String, int>{};
    final firstSeen = <String, int>{};

    final capWordRegex = RegExp(r'\b([A-Z][a-z]{2,})\b');

    for (final ch in allowedChapters) {
      final lead = ch.paragraphs.isNotEmpty ? ch.paragraphs.first : '';
      final preview =
          lead.length > 140 ? '${lead.substring(0, 137).trimRight()}...' : lead;
      summaries.add('${ch.title}: $preview');

      for (final para in ch.paragraphs) {
        for (final match in capWordRegex.allMatches(para)) {
          final word = match.group(1)!;
          if (_stopWords.contains(word)) continue;
          mentionCounts[word] = (mentionCounts[word] ?? 0) + 1;
          firstSeen.putIfAbsent(word, () => ch.index);
        }
      }
    }

    // Merge user Character notes & aliases (only if mentioned up to horizon or explicitly added).
    final entities = <MentionedEntity>[];
    final coveredNames = <String>{};

    for (final note in novel.characters) {
      var count = 0;
      var earliest = horizon;
      var seen = false;
      final terms = [note.name, ...note.aliases];
      for (final ch in allowedChapters) {
        for (final p in ch.paragraphs) {
          for (final t in terms) {
            if (t.trim().isEmpty) continue;
            final hits = RegExp(RegExp.escape(t), caseSensitive: false)
                .allMatches(p)
                .length;
            if (hits > 0) {
              count += hits;
              if (!seen || ch.index < earliest) earliest = ch.index;
              seen = true;
            }
          }
        }
      }
      coveredNames.add(note.name.toLowerCase());
      for (final a in note.aliases) {
        coveredNames.add(a.toLowerCase());
      }
      entities.add(
        MentionedEntity(
          name: note.name,
          mentions: count,
          firstChapterIndex: seen ? earliest : 0,
          note: note.notes.isNotEmpty ? note.notes : note.role,
          gender: note.gender,
        ),
      );
    }

    final discovered = mentionCounts.entries
        .where((e) => e.value >= 2 && !coveredNames.contains(e.key.toLowerCase()))
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    for (final e in discovered.take(12)) {
      entities.add(
        MentionedEntity(
          name: e.key,
          mentions: e.value,
          firstChapterIndex: firstSeen[e.key] ?? 0,
        ),
      );
    }

    entities.sort((a, b) => b.mentions.compareTo(a.mentions));

    final current = allowedChapters.last;
    final welcome =
        'Previously in ${novel.displayTitle}: you are on ${current.title} '
        '(${horizon + 1} of ${novel.chapters.length} chapters read — spoiler-free).';

    return StoryRecap(
      horizonChapterIndex: horizon,
      welcomeBackLine: welcome,
      chapterSummaries: summaries,
      entities: entities,
    );
  }

  /// Answers a query strictly by searching paragraphs up to [upToChapterIndex].
  List<({int chapterIndex, String chapterTitle, String snippet})> answerQuestion(
    Novel novel,
    String query, {
    int? upToChapterIndex,
    int maxResults = 5,
  }) {
    if (novel.chapters.isEmpty) return const [];
    final qTokens = query
        .toLowerCase()
        .split(RegExp(r'[^a-zA-Z0-9\u0600-\u06FF\u4E00-\u9FFF]+'))
        .where((t) => t.length >= 2)
        .toSet();
    if (qTokens.isEmpty) return const [];

    final horizon = (upToChapterIndex ?? novel.lastChapterIndex)
        .clamp(0, novel.chapters.length - 1);
    final allowed = novel.chapters.sublist(0, horizon + 1);

    final hits =
        <({int score, int chapterIndex, String chapterTitle, String snippet})>[];
    for (final ch in allowed) {
      for (final p in ch.paragraphs) {
        final lower = p.toLowerCase();
        var score = 0;
        for (final t in qTokens) {
          if (lower.contains(t)) score++;
        }
        if (score > 0) {
          hits.add((
            score: score,
            chapterIndex: ch.index,
            chapterTitle: ch.title,
            snippet: p.length > 200 ? '${p.substring(0, 197)}...' : p,
          ));
        }
      }
    }

    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits
        .take(maxResults)
        .map((h) => (
              chapterIndex: h.chapterIndex,
              chapterTitle: h.chapterTitle,
              snippet: h.snippet,
            ))
        .toList();
  }
}
