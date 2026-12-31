import 'package:http/http.dart' as http;

import '../models/novel.dart';
import 'epub_parser.dart';

class ImportResult {
  const ImportResult({
    required this.novel,
    this.warnings = const [],
  });

  final Novel novel;
  final List<String> warnings;
}

class ImportException implements Exception {
  const ImportException(this.message);
  final String message;

  @override
  String toString() => message;
}

abstract class NovelSourceAdapter {
  String get id;
  String get name;
  bool canHandle(Uri uri);
  Future<ImportResult> fetchNovel(Uri uri, http.Client client);
}

/// Generic HTML fallback adapter for web novel index or single-chapter pages.
/// Never bypasses paywalls, logins, or anti-bot challenges.
class GenericHtmlSourceAdapter implements NovelSourceAdapter {
  const GenericHtmlSourceAdapter();

  @override
  String get id => 'generic-html';

  @override
  String get name => 'Generic Web Page';

  @override
  bool canHandle(Uri uri) => uri.scheme == 'http' || uri.scheme == 'https';

  @override
  Future<ImportResult> fetchNovel(Uri uri, http.Client client) async {
    final response = await client.get(
      uri,
      headers: const {'Accept': 'text/html,application/xhtml+xml,text/plain'},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ImportException(
        'Could not fetch page (HTTP ${response.statusCode}). '
        'Only publicly accessible pages can be imported.',
      );
    }

    final body = response.body;
    final extracted = EpubParser.extractParagraphsAndTitle(body);
    final title = extracted.title ?? uri.host;
    final paragraphs = extracted.paragraphs.isNotEmpty
        ? extracted.paragraphs
        : const ['No readable article paragraphs found at this URL.'];

    final now = DateTime.now();
    final novelId = 'web-${now.microsecondsSinceEpoch}';
    return ImportResult(
      novel: Novel(
        id: novelId,
        title: title,
        author: uri.host,
        synopsis: 'Imported from ${uri.toString()}',
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: uri.toString(),
        sourceName: uri.host,
        coverColorValue: 0xFF334E68,
        tags: const ['Web Novel'],
        status: ReadingStatus.planToRead,
        addedAt: now,
        chapters: [
          Chapter(
            id: '$novelId-ch-0',
            index: 0,
            title: title,
            paragraphs: paragraphs,
            sourceUrl: uri.toString(),
            isDownloaded: true,
            updatedAt: now,
          ),
        ],
      ),
      warnings: const [
        'Generic extractor saved the target page as a single chapter. '
            'Add a dedicated SourceAdapter for multi-chapter TOC scraping.',
      ],
    );
  }
}

/// Spec-aligned adapter for Royal Road fiction index pages (public HTML only).
class RoyalRoadAdapter extends GenericHtmlSourceAdapter {
  const RoyalRoadAdapter();

  @override
  String get id => 'royalroad';

  @override
  String get name => 'Royal Road';

  @override
  bool canHandle(Uri uri) => uri.host.toLowerCase().contains('royalroad.com');
}

/// Built-in offline demo URL adapter so URL import works deterministically even offline.
class DemoSourceAdapter implements NovelSourceAdapter {
  const DemoSourceAdapter();

  @override
  String get id => 'demo';

  @override
  String get name => 'Offline Demo Feed';

  @override
  bool canHandle(Uri uri) => uri.scheme == 'demo';

  @override
  Future<ImportResult> fetchNovel(Uri uri, http.Client client) async {
    final slug = uri.host.isEmpty ? 'signal-horizon' : uri.host;
    final readableTitle = slug
        .split('-')
        .where((s) => s.isNotEmpty)
        .map((s) => '${s[0].toUpperCase()}${s.substring(1)}')
        .join(' ');
    final now = DateTime.now();
    final novelId = 'demo-${now.microsecondsSinceEpoch}';
    return ImportResult(
      novel: Novel(
        id: novelId,
        title: readableTitle,
        author: 'Open Fiction Collective',
        synopsis:
            'Imported via offline demo URL ($uri). Original sample chapters demonstrating web-novel import, offline storage, TTS, and update checking.',
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: uri.toString(),
        sourceName: 'Demo Feed',
        coverColorValue: 0xFF2F4858,
        tags: const ['Sci-Fi', 'Demo'],
        status: ReadingStatus.planToRead,
        addedAt: now,
        chapters: [
          Chapter(
            id: '$novelId-ch-0',
            index: 0,
            title: 'Chapter 1: Static on Channel Nine',
            sourceUrl: '$uri/ch-1',
            updatedAt: now,
            paragraphs: const [
              'The relay tower hummed against the winter fog while Mira tuned the brass dial.',
              '"Are you sure the beacon came from below the glacier?" asked Owen, resting his notebook on the desk.',
              'Mira nodded once. "Every echo repeats on a seven-second cadence. That is not weather."',
              'Outside, the barometer dropped two ticks and the harbor lanterns turned pale amber.',
            ],
          ),
          Chapter(
            id: '$novelId-ch-1',
            index: 1,
            title: 'Chapter 2: The Archive Key',
            sourceUrl: '$uri/ch-2',
            updatedAt: now,
            paragraphs: const [
              'At dawn they unpacked the waterproof ledger salvaged from Station Four.',
              'Three coordinates had been underlined in faded vermilion ink beside the word "Cartographer".',
              '"If we leave before noon," Owen murmured, "we can reach the cairn before the ridge closes."',
            ],
          ),
        ],
      ),
    );
  }
}

class WebNovelImporter {
  WebNovelImporter({
    List<NovelSourceAdapter>? adapters,
    http.Client? client,
  })  : _adapters = adapters ??
            const [
              DemoSourceAdapter(),
              RoyalRoadAdapter(),
              GenericHtmlSourceAdapter(),
            ],
        _client = client ?? http.Client();

  final List<NovelSourceAdapter> _adapters;
  final http.Client _client;

  static final List<String> documentedSites = const [
    'Royal Road',
    'Scribble Hub',
    'Archive of Our Own (AO3)',
    'Novel Updates',
    'Project Gutenberg',
    'Syosetu (小説家になろう)',
    'Kakuyomu (カクヨム)',
    'Chrysanthemum Garden',
    'Creative Novels',
    'WTR-Lab',
    'NovelFull',
    'FanMTL',
    'RanobeLib',
  ];

  Future<ImportResult> importFromUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || (!uri.hasScheme)) {
      throw const ImportException(
        'Enter a valid link (e.g., https://example.com/story or demo://starlight-express).',
      );
    }

    for (final adapter in _adapters) {
      if (adapter.canHandle(uri)) {
        try {
          return await adapter.fetchNovel(uri, _client);
        } on ImportException {
          rethrow;
        } catch (e) {
          throw ImportException(
            'Network request blocked or failed for ${uri.host}. '
            'On web browsers, cross-origin sites may block direct fetch (CORS); '
            'try importing an EPUB/TXT or using demo://your-novel-title. ($e)',
          );
        }
      }
    }

    throw ImportException('No adapter available for scheme "${uri.scheme}".');
  }

  /// Appends new chapters without shifting the user's position on a completed novel.
  static Novel mergeUpdatedChapters(Novel existing, List<Chapter> fetched) {
    final existingUrls = existing.chapters
        .where((c) => c.sourceUrl != null)
        .map((c) => c.sourceUrl!)
        .toSet();
    final existingTitles =
        existing.chapters.map((c) => c.title.trim().toLowerCase()).toSet();

    final appended = <Chapter>[];
    for (final ch in fetched) {
      final urlDup = ch.sourceUrl != null && existingUrls.contains(ch.sourceUrl);
      final titleDup = existingTitles.contains(ch.title.trim().toLowerCase());
      if (!urlDup && !titleDup) {
        final nextIdx = existing.chapters.length + appended.length;
        appended.add(ch.copyWith(index: nextIdx, id: '${existing.id}-ch-$nextIdx'));
      }
    }
    if (appended.isEmpty) return existing;

    return existing.copyWith(
      chapters: [...existing.chapters, ...appended],
      hasNewChapters: true,
      // Explicitly keep lastChapterIndex / lastParagraphIndex / status intact.
    );
  }
}
