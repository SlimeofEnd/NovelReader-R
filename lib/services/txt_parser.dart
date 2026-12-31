import '../models/novel.dart';

/// Splits plain-text manuscripts into chapters by heading markers or paragraph chunks.
class TxtParser {
  const TxtParser();

  static final RegExp _headingRegex = RegExp(
    r'^(?:prologue|epilogue|interlude|chapter\s+\d+|ch\.?\s*\d+|part\s+\d+|第[0-9一二三四五六七八九十百千]+[章回節节])\b.*$',
    caseSensitive: false,
  );

  Novel parseText(
    String rawText, {
    required String title,
    String author = 'Local Import',
    String? idOverride,
    int fallbackParagraphsPerChapter = 30,
  }) {
    final normalized = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = normalized.split('\n');
    final now = DateTime.now();
    final novelId = idOverride ?? 'txt-${now.microsecondsSinceEpoch}';

    final chapters = <Chapter>[];
    var currentTitle = 'Chapter 1';
    final currentParagraphs = <String>[];
    var sawHeading = false;

    void flushChapter() {
      if (currentParagraphs.isEmpty) return;
      final index = chapters.length;
      chapters.add(
        Chapter(
          id: '$novelId-ch-$index',
          index: index,
          title: currentTitle,
          paragraphs: List<String>.from(currentParagraphs),
          isDownloaded: true,
          updatedAt: now,
        ),
      );
      currentParagraphs.clear();
    }

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      if (_headingRegex.hasMatch(trimmed) && trimmed.length <= 120) {
        if (currentParagraphs.isNotEmpty) {
          flushChapter();
        }
        sawHeading = true;
        currentTitle = trimmed;
      } else {
        currentParagraphs.add(trimmed);
      }
    }
    flushChapter();

    // If no headings existed and the text is long, split evenly into chapters.
    if (!sawHeading && chapters.length == 1) {
      final allParas = chapters.first.paragraphs;
      if (allParas.length > fallbackParagraphsPerChapter) {
        chapters.clear();
        for (var i = 0; i < allParas.length; i += fallbackParagraphsPerChapter) {
          final end = (i + fallbackParagraphsPerChapter).clamp(0, allParas.length);
          final idx = chapters.length;
          chapters.add(
            Chapter(
              id: '$novelId-ch-$idx',
              index: idx,
              title: 'Section ${idx + 1}',
              paragraphs: allParas.sublist(i, end),
              isDownloaded: true,
              updatedAt: now,
            ),
          );
        }
      }
    }

    if (chapters.isEmpty) {
      chapters.add(
        Chapter(
          id: '$novelId-ch-0',
          index: 0,
          title: 'Chapter 1',
          paragraphs: const ['(Empty document)'],
          isDownloaded: true,
          updatedAt: now,
        ),
      );
    }

    return Novel(
      id: novelId,
      title: title.trim().isEmpty ? 'Imported Text' : title.trim(),
      author: author,
      synopsis: 'Imported from TXT (${chapters.length} chapters).',
      chapters: chapters,
      sourceKind: SourceKind.importedBook,
      sourceFormat: 'TXT',
      sourceName: 'Local TXT',
      coverColorValue: 0xFF2D5A4B,
      tags: const ['TXT', 'Imported'],
      status: ReadingStatus.planToRead,
      addedAt: now,
    );
  }
}
