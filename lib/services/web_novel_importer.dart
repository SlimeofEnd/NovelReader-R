import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/novel.dart';
import 'epub_parser.dart';
import 'html_utils.dart';
import 'adapters/adapter_registry.dart';
import 'adapters/site_adapter.dart';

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
  Future<Chapter> fetchChapter(Chapter chapter, http.Client client);

  /// Synchronously parses already-fetched HTML into a Novel entry + TOC.
  /// Shared between [WebNovelImporter] and `InAppBrowserScreen` so live
  /// browsing never re-fetches twice.
  ImportResult parseNovelHtml(String html, Uri uri);

  /// Synchronously parses already-fetched chapter HTML into clean paragraphs.
  List<String> parseChapterHtml(String html, Uri uri);
}

/// Generic HTML fallback adapter for web novel index or single-chapter pages.
/// Extracts JSON-LD/OpenGraph metadata, cover images, tags, and chapter TOCs.
/// Never bypasses paywalls, logins, or anti-bot challenges.
class GenericHtmlSourceAdapter implements NovelSourceAdapter {
  const GenericHtmlSourceAdapter();

  @override
  String get id => 'generic-html';

  @override
  String get name => 'Generic Web Page';

  @override
  bool canHandle(Uri uri) => uri.scheme == 'http' || uri.scheme == 'https';

  static Future<String> getHtml(Uri uri, http.Client client) async {
    final response = await client
        .get(uri, headers: HtmlUtils.defaultHeaders)
        .timeout(const Duration(seconds: 15));
    final body = HtmlUtils.decodeResponseBody(response);
    if (HtmlUtils.looksLikeChallengePage(response.statusCode, body)) {
      throw ImportException(
        '${uri.host} returned a bot-protection / challenge page (HTTP ${response.statusCode}). '
        'NovelReader-R never bypasses anti-bot gates; try another public source or import an EPUB/TXT copy.',
      );
    }
    if (response.statusCode == 401) {
      throw ImportException(
        '${uri.host} requires sign-in (HTTP 401). Only publicly accessible pages can be imported.',
      );
    }
    if (response.statusCode == 403) {
      throw ImportException(
        '${uri.host} denied direct access (HTTP 403). Open the page in the in-app browser or try another public source.',
      );
    }
    if (response.statusCode == 429) {
      throw ImportException(
        '${uri.host} is rate-limiting requests (HTTP 429). Wait a few moments and try again.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ImportException(
        'Could not fetch page from ${uri.host} (HTTP ${response.statusCode}). '
        'Only publicly accessible pages can be imported.',
      );
    }
    final unsupported = HtmlUtils.detectUnsupportedCharset(response);
    if (unsupported != null && body.contains('\uFFFD')) {
      throw ImportException(
        '${uri.host} uses legacy "$unsupported" text encoding that cannot be decoded directly offline. '
        'Open the page in the in-app browser to read or import it cleanly.',
      );
    }
    return body;
  }

  @override
  Future<ImportResult> fetchNovel(Uri uri, http.Client client) async {
    final body = await getHtml(uri, client);
    return parseNovelHtml(body, uri);
  }

  @override
  Future<Chapter> fetchChapter(Chapter chapter, http.Client client) async {
    final rawUrl = chapter.sourceUrl;
    if (rawUrl == null ||
        (!rawUrl.startsWith('http://') && !rawUrl.startsWith('https://'))) {
      return chapter;
    }
    final uri = Uri.parse(rawUrl);
    final body = await getHtml(uri, client);
    final paragraphs = parseChapterHtml(body, uri);
    if (paragraphs.isEmpty) {
      throw ImportException(
        'No readable chapter paragraphs found at ${uri.toString()}.',
      );
    }
    return chapter.copyWith(
      paragraphs: paragraphs,
      isDownloaded: true,
      updatedAt: DateTime.now(),
    );
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    final content = _extractMainContentFragment(html);
    if (content != null) {
      final parsed = HtmlUtils.extractReadableParagraphs(content, minLength: 2);
      if (parsed.length >= 2 ||
          parsed.join(' ').length >= 120) {
        return parsed;
      }
    }
    // Fallback: Readability-style best prose container scoring.
    final scored = _extractBestProseContainer(html);
    if (scored.isNotEmpty) return scored;

    return HtmlUtils.extractReadableParagraphs(html, minLength: 8);
  }

  String? _extractMainContentFragment(String html) {
    const patterns = <String>[
      r'''<div[^>]+class=["'][^"']*\bchapter-inner\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bchapter-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+id=["']chapter-content["'][^>]*>''',
      r'''<div[^>]+id=["']chapter-container["'][^>]*>''',
      r'''<div[^>]+id=["']chr-content["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bchr-c\b[^"']*["'][^>]*>''',
      r'''<div[^>]+id=["']chapter-c["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bchapter-c\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bchapter_content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bcha-words\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bcha-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+id=["']chp_raw["'][^>]*>''',
      r'''<div[^>]+id=["']storytext["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bstorytext\b[^"']*["'][^>]*>''',
      r'''<div[^>]+id=["']storyinnerbody["'][^>]*>''',
      r'''<div[^>]+id=["']story["'][^>]*>''',
      r'''<div[^>]+id=["']rescontent["'][^>]*>''',
      r'''<div[^>]+id=["']user-submitted-body["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\buser-formatted-inner\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bjs-part-text\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bpart_text\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bfic_text\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\btexto-capitulo\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bpanel-reading\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bbbWrapper\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\beText\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\beMessage\b[^"']*["'][^>]*>''',
      r'''<div[^>]+id=["']article["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\btxt\b[^"']*["'][^>]*>''',
      r'''<div[^>]+id=["']showtxt["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bshowtxt\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bwidget-episodeBody\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bp-novel__body\b[^"']*["'][^>]*>''',
      r'''<div[^>]+id=["']novel_honbun["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\btext-left\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\breading-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bentry-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bpost-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bnovel-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bnovel_content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bchapter-body\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bstory-body\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\btext-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bmw-parser-output\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\buserstuff\b[^"']*["'][^>]+role=["']article["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\buserstuff\b[^"']*["'][^>]*>''',
      r'''<div[^>]+itemprop=["']articleBody["'][^>]*>''',
      r'''<div[^>]+id=["']content["'][^>]*>''',
      r'''<article\b[^>]*>''',
      r'''<main\b[^>]*>''',
    ];
    String? best;
    var bestLen = 0;
    for (final p in patterns) {
      final frag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(p, caseSensitive: false),
      );
      if (frag == null) continue;
      final paras = HtmlUtils.extractReadableParagraphs(frag, minLength: 2);
      final proseLen = paras.fold<int>(0, (s, x) => s + x.length);
      if (proseLen >= 80 && proseLen > bestLen) {
        best = frag;
        bestLen = proseLen;
        // Dedicated chapter containers with substantial prose win immediately.
        if (proseLen >= 600 &&
            !p.startsWith(r'''<div[^>]+id=["']content''') &&
            !p.startsWith('<article') &&
            !p.startsWith('<main') &&
            !p.contains(r'\btext-left\b')) {
          return frag;
        }
      }
    }
    return best;
  }

  /// Scores every `<div>`/`<section>`/`<article>` block by clean prose length
  /// while penalizing link-heavy navigation/comment wrappers (clean-room
  /// Readability-style heuristic for unknown novel sites).
  List<String> _extractBestProseContainer(String html) {
    final cleaned = HtmlUtils.stripChrome(html);
    var bestScore = 0.0;
    List<String> bestParas = const [];

    final openRe = RegExp(
      r'<(div|section|article)\b[^>]*>',
      caseSensitive: false,
    );
    var checked = 0;
    for (final m in openRe.allMatches(cleaned)) {
      if (++checked > 120) break;
      final tag = m.group(1)!.toLowerCase();
      final attrs = m.group(0)!.toLowerCase();
      if (attrs.contains('comment') ||
          attrs.contains('sidebar') ||
          attrs.contains('menu') ||
          attrs.contains('footer') ||
          attrs.contains('navbar') ||
          attrs.contains('breadcrumb')) {
        continue;
      }
      final frag = HtmlUtils.extractElementInnerHtml(
        cleaned.substring(m.start),
        RegExp('^<$tag\\b[^>]*>', caseSensitive: false),
      );
      if (frag == null || frag.length < 150) continue;
      // Avoid scoring giant top-level wrappers that contain nested layout blocks.
      if (frag.length > 180000) continue;

      final paras = HtmlUtils.extractReadableParagraphs(frag, minLength: 18);
      if (paras.length < 2) continue;
      final textLen = paras.fold<int>(0, (s, p) => s + p.length);
      if (textLen < 160) continue;

      final linkTextLen = RegExp(
        r'<a\b[^>]*>([\s\S]*?)</a>',
        caseSensitive: false,
      )
          .allMatches(frag)
          .fold<int>(0, (s, a) => s + HtmlUtils.cleanText(a.group(1) ?? '').length);
      final linkDensity = textLen > 0 ? (linkTextLen / textLen).clamp(0.0, 1.0) : 1.0;
      if (linkDensity > 0.35) continue;

      final commaBonus = paras.join(' ').split(',').length * 4.0;
      final score = (textLen * (1.0 - linkDensity)) + commaBonus;
      if (score > bestScore) {
        bestScore = score;
        bestParas = paras;
      }
    }
    return bestParas;
  }

  /// Extracts a clean chapter table-of-contents heuristically from public HTML.
  List<({String title, String url})> extractGenericToc(String html, Uri uri) {
    // Prefer links inside a dedicated TOC container when present.
    const tocContainers = <String>[
      r'''<table[^>]+id=["']chapters["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bchapter-list\b[^"']*["'][^>]*>''',
      r'''<ul[^>]+class=["'][^"']*\bchapter-list\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bchapters-list\b[^"']*["'][^>]*>''',
      r'''<ul[^>]+class=["'][^"']*\blisting-chapters\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bwi_fic_tableofcontents\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bp-eplist\b[^"']*["'][^>]*>''',
      r'''<div[^>]+id=["']chapterlist["'][^>]*>''',
      r'''<ol[^>]+class=["'][^"']*\bchapter\b[^"']*["'][^>]*>''',
    ];

    String searchScope = HtmlUtils.stripChrome(html);
    var inDedicatedContainer = false;
    for (final p in tocContainers) {
      final frag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(p, caseSensitive: false),
      );
      if (frag != null && frag.contains('<a')) {
        searchScope = frag;
        inDedicatedContainer = true;
        break;
      }
    }

    final rawLinks = HtmlUtils.extractLinks(
      searchScope,
      uri,
      stripChromeFirst: false,
    );

    final chapterTitleRe = RegExp(
      r'(?:\b(?:chapter|chap|ch|episode|ep|part|section|prologue|epilogue|interlude|side\s*story|vol(?:ume)?)\b\.?\s*(?:\d+|[ivxlcdm]+\b|:)?|第\s*[0-9０-９零〇一二两三四五六七八九十百千]+\s*[章节回话話節集卷])',
      caseSensitive: false,
    );
    final chapterUrlRe = RegExp(
      r'(?:/(?:chapter|chap|ch|episode|ep|read|works/\d+/chapters|readfic/\d+|fanfic/c)[/\-_]?\d*|/(?:book|novel|read|txt)/\d+/\d+(?:\.html?)?$)',
      caseSensitive: false,
    );
    final junkRe = RegExp(
      r'\b(?:login|sign\s*in|register|sign\s*up|account|privacy|terms|cookie|contact|about|discord|patreon|ko-fi|donate|comment|rss|bookmark|follow|report|home|latest|popular|ranking|browse|search|tag|genre|next|prev|previous|page\s*\d+|add\s*a?\s*review|recommend|challenge)\b',
      caseSensitive: false,
    );
    final badPathRe = RegExp(
      r'(?:\.(?:jpe?g|png|webp|gif|svg|avif|pdf|zip|css|js)$|/wp-content/uploads/|addreview\.php|recommend\.php|challenges\.php|/ihantsuhou/|/comments?)',
      caseSensitive: false,
    );
    final selfClean = uri.toString().split('#').first;

    final matches = <({String title, String url})>[];
    for (final link in rawLinks) {
      final label = link.label;
      if (label.length < 2 || label.length > 180) continue;
      if (link.url == selfClean) continue;
      final linkUri = Uri.tryParse(link.url);
      if (linkUri == null) continue;
      // Stay on same host to avoid ad/external links.
      if (linkUri.host.replaceFirst('www.', '') !=
          uri.host.replaceFirst('www.', '')) {
        continue;
      }
      if (badPathRe.hasMatch(linkUri.path.toLowerCase()) ||
          badPathRe.hasMatch(linkUri.toString().toLowerCase())) {
        continue;
      }
      if (!inDedicatedContainer && junkRe.hasMatch(label)) continue;
      final hasChapterQuery = (linkUri.queryParameters.containsKey('chapter') ||
              linkUri.queryParameters.containsKey('chap') ||
              linkUri.queryParameters.containsKey('ch')) &&
          !badPathRe.hasMatch(linkUri.path.toLowerCase());
      if (inDedicatedContainer ||
          hasChapterQuery ||
          chapterTitleRe.hasMatch(label) ||
          chapterUrlRe.hasMatch(linkUri.path)) {
        matches.add((title: label, url: link.url));
      }
    }

    if (matches.length < 2 && !inDedicatedContainer) {
      return const [];
    }

    return _orderTocChronologically(matches);
  }

  /// Many novel sites list chapters newest-first (Ch 500 → Ch 1). If numeric
  /// chapter numbers clearly descend, flip the list to reading order.
  static List<({String title, String url})> _orderTocChronologically(
    List<({String title, String url})> raw,
  ) {
    if (raw.length < 2) return raw;
    final numRe = RegExp(r'\d+');
    int? extractNum(String s) {
      final m = RegExp(
        r'(?:chapter|chap|ch|episode|ep|part|#)\s*\.?\s*(\d+)',
        caseSensitive: false,
      ).firstMatch(s);
      if (m != null) return int.tryParse(m.group(1)!);
      final lead = numRe.firstMatch(s);
      return lead != null ? int.tryParse(lead.group(0)!) : null;
    }

    final firstNum = extractNum(raw.first.title);
    final lastNum = extractNum(raw.last.title);
    if (firstNum != null && lastNum != null && firstNum > lastNum) {
      return raw.reversed.toList();
    }
    return raw;
  }

  String _extractPageTitle(String html, Uri uri, Map<String, dynamic>? ld) {
    final og = HtmlUtils.extractMeta(html, ['og:title', 'twitter:title']);
    if (og != null) return HtmlUtils.cleanTitleSuffix(og, uri.host);

    final ldName = ld?['name'] ?? ld?['headline'];
    if (ldName is String && ldName.trim().isNotEmpty) {
      return HtmlUtils.cleanTitleSuffix(ldName, uri.host);
    }

    final h1Match = RegExp(
      r'<h1\b[^>]*>([\s\S]*?)</h1>',
      caseSensitive: false,
    ).firstMatch(html);
    if (h1Match != null) {
      final t = HtmlUtils.cleanText(h1Match.group(1) ?? '');
      if (t.isNotEmpty && t.length <= 160) return t;
    }

    final titleMatch = RegExp(
      r'<title\b[^>]*>([\s\S]*?)</title>',
      caseSensitive: false,
    ).firstMatch(html);
    if (titleMatch != null) {
      final t = HtmlUtils.cleanText(titleMatch.group(1) ?? '');
      if (t.isNotEmpty) return HtmlUtils.cleanTitleSuffix(t, uri.host);
    }
    return uri.host;
  }

  String _extractAuthor(String html, Uri uri, Map<String, dynamic>? ld) {
    final metaAuthor = HtmlUtils.extractMeta(
      html,
      ['author', 'books:author', 'article:author', 'novel:author'],
    );
    if (metaAuthor != null) return metaAuthor;

    final ldAuthor = ld?['author'];
    if (ldAuthor is Map && ldAuthor['name'] is String) {
      final n = (ldAuthor['name'] as String).trim();
      if (n.isNotEmpty) return n;
    } else if (ldAuthor is String && ldAuthor.trim().isNotEmpty) {
      return ldAuthor.trim();
    }

    final relAuthor = RegExp(
      r'''<a\b[^>]*rel\s*=\s*["']author["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).firstMatch(html);
    if (relAuthor != null) {
      final t = HtmlUtils.cleanText(relAuthor.group(1) ?? '');
      if (t.isNotEmpty && t.length <= 80) return t;
    }

    return uri.host;
  }

  String _extractSynopsis(String html, Uri uri, Map<String, dynamic>? ld) {
    final desc = HtmlUtils.extractMeta(
      html,
      ['og:description', 'description', 'twitter:description'],
    );
    if (desc != null && desc.length >= 20) return desc;

    final ldDesc = ld?['description'];
    if (ldDesc is String && ldDesc.trim().length >= 20) {
      return HtmlUtils.cleanText(ldDesc);
    }
    return 'Imported from ${uri.toString()}';
  }

  String? _extractCoverUrl(String html, Uri uri, Map<String, dynamic>? ld) {
    final ogImg = HtmlUtils.extractMeta(html, ['og:image', 'twitter:image']);
    if (ogImg != null) {
      final resolved = HtmlUtils.resolveUrl(uri, ogImg);
      if (resolved != null) return resolved;
    }
    final ldImg = ld?['image'];
    if (ldImg is String) {
      return HtmlUtils.resolveUrl(uri, ldImg);
    } else if (ldImg is Map && ldImg['url'] is String) {
      return HtmlUtils.resolveUrl(uri, ldImg['url'] as String);
    }
    return null;
  }

  List<String> _extractTags(String html, Map<String, dynamic>? ld) {
    final tags = <String>{'Web Novel'};
    final keywords = HtmlUtils.extractMeta(html, ['keywords', 'article:tag']);
    if (keywords != null) {
      for (final part in keywords.split(',')) {
        final t = part.trim();
        if (t.length >= 2 && t.length <= 28) tags.add(t);
        if (tags.length >= 6) break;
      }
    }
    final ldGenre = ld?['genre'];
    if (ldGenre is String && ldGenre.trim().isNotEmpty) {
      tags.add(ldGenre.trim());
    } else if (ldGenre is List) {
      for (final g in ldGenre) {
        if (g is String && g.trim().isNotEmpty) tags.add(g.trim());
        if (tags.length >= 6) break;
      }
    }
    return tags.toList();
  }

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final ld = HtmlUtils.extractJsonLd(html);
    final title = _extractPageTitle(html, uri, ld);
    final author = _extractAuthor(html, uri, ld);
    final synopsis = _extractSynopsis(html, uri, ld);
    final coverUrl = _extractCoverUrl(html, uri, ld);
    final tags = _extractTags(html, ld);
    final toc = extractGenericToc(html, uri);
    final now = DateTime.now();
    final novelId = 'web-${now.microsecondsSinceEpoch}';

    if (toc.length >= 2) {
      return ImportResult(
        novel: Novel(
          id: novelId,
          title: title,
          author: author,
          synopsis: synopsis,
          sourceKind: SourceKind.webNovel,
          sourceFormat: 'WEB',
          sourceUrl: uri.toString(),
          sourceName: _friendlySourceName(uri),
          coverUrl: coverUrl,
          coverColorValue: _paletteFromHost(uri.host),
          tags: tags,
          status: ReadingStatus.planToRead,
          addedAt: now,
          chapters: [
            for (var i = 0; i < toc.length; i++)
              Chapter(
                id: '$novelId-ch-$i',
                index: i,
                title: toc[i].title,
                paragraphs: const [],
                sourceUrl: toc[i].url,
                isDownloaded: false,
                updatedAt: now,
              ),
          ],
        ),
        warnings: [
          'Detected ${toc.length} chapters. Chapters fetch on demand when opened or downloaded.',
        ],
      );
    }

    // Fallback: single-chapter article/page extraction.
    final paragraphs = parseChapterHtml(html, uri);
    final safeParas = paragraphs.isNotEmpty
        ? paragraphs
        : const ['No readable article paragraphs found at this URL.'];

    return ImportResult(
      novel: Novel(
        id: novelId,
        title: title,
        author: author,
        synopsis: synopsis,
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: uri.toString(),
        sourceName: _friendlySourceName(uri),
        coverUrl: coverUrl,
        coverColorValue: _paletteFromHost(uri.host),
        tags: tags,
        status: ReadingStatus.planToRead,
        addedAt: now,
        chapters: [
          Chapter(
            id: '$novelId-ch-0',
            index: 0,
            title: title,
            paragraphs: safeParas,
            sourceUrl: uri.toString(),
            isDownloaded: true,
            updatedAt: now,
          ),
        ],
      ),
      warnings: const [
        'No multi-chapter table of contents detected; saved target page as a single chapter.',
      ],
    );
  }

  String _friendlySourceName(Uri uri) =>
      name == 'Generic Web Page' ? uri.host.replaceFirst(RegExp(r'^www\.'), '') : name;

  static int _paletteFromHost(String host) {
    const colors = [
      0xFF2B4C59,
      0xFF4A3F35,
      0xFF3E5C45,
      0xFF5A3D4C,
      0xFF3A445D,
      0xFF6B4C3B,
    ];
    var h = 0;
    for (final c in host.codeUnits) {
      h = (h * 31 + c) & 0x7FFFFFFF;
    }
    return colors[h % colors.length];
  }
}

/// Public-HTML adapter for Royal Road fiction & chapter pages.
class RoyalRoadAdapter extends GenericHtmlSourceAdapter {
  const RoyalRoadAdapter();

  @override
  String get id => 'royalroad';

  @override
  String get name => 'Royal Road';

  @override
  bool canHandle(Uri uri) => uri.host.toLowerCase().contains('royalroad.com');

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final isChapterPage = uri.path.toLowerCase().contains('/chapter/');
    if (isChapterPage) return super.parseNovelHtml(html, uri);

    final now = DateTime.now();
    final novelId = 'rr-${now.microsecondsSinceEpoch}';

    final h1 = RegExp(
      r'''<h1[^>]*class=["'][^"']*font-white[^"']*["'][^>]*>([\s\S]*?)</h1>''',
      caseSensitive: false,
    ).firstMatch(html);
    final title = h1 != null
        ? HtmlUtils.cleanText(h1.group(1) ?? '')
        : (HtmlUtils.extractMeta(html, ['og:title']) ?? uri.host);

    final authorMatch = RegExp(
      r'''<a[^>]+href=["']/profile/\d+[^"']*["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).firstMatch(html);
    final author = authorMatch != null
        ? HtmlUtils.cleanText(authorMatch.group(1) ?? '')
        : (HtmlUtils.extractMeta(html, ['books:author', 'author']) ?? 'Royal Road');

    final descFrag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\bdescription\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    final synopsis = descFrag != null
        ? HtmlUtils.extractReadableParagraphs(descFrag, minLength: 2).join('\n\n')
        : (HtmlUtils.extractMeta(html, ['og:description', 'description']) ?? '');

    final coverUrl = HtmlUtils.resolveUrl(
      uri,
      HtmlUtils.extractMeta(html, ['og:image', 'twitter:image']) ??
          RegExp(
            r'''<img[^>]+class=["'][^"']*thumbnail[^"']*["'][^>]+src=["']([^"']+)["']''',
            caseSensitive: false,
          ).firstMatch(html)?.group(1),
    );

    final tags = <String>{'Web Novel'};
    for (final m in RegExp(
      r'''<a[^>]+class=["'][^"']*\bfiction-tag\b[^"']*["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).allMatches(html)) {
      final tag = HtmlUtils.cleanText(m.group(1) ?? '');
      if (tag.isNotEmpty) tags.add(tag);
      if (tags.length >= 7) break;
    }

    // Royal Road chapters table (#chapters tbody tr).
    final tableFrag = HtmlUtils.extractElementInnerHtml(
          html,
          RegExp(r'''<table[^>]+id=["']chapters["'][^>]*>''',
              caseSensitive: false),
        ) ??
        html;
    final chapters = <Chapter>[];
    final seen = <String>{};
    for (final m in RegExp(
      r'''<a[^>]+href=["']([^"']*/chapter/\d+[^"']*)["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).allMatches(tableFrag)) {
      final resolved = HtmlUtils.resolveUrl(uri, m.group(1));
      final chTitle = HtmlUtils.cleanText(m.group(2) ?? '');
      if (resolved == null || chTitle.isEmpty || !seen.add(resolved)) continue;
      chapters.add(
        Chapter(
          id: '$novelId-ch-${chapters.length}',
          index: chapters.length,
          title: chTitle,
          paragraphs: const [],
          sourceUrl: resolved,
          isDownloaded: false,
          updatedAt: now,
        ),
      );
    }

    if (chapters.isEmpty) return super.parseNovelHtml(html, uri);

    return ImportResult(
      novel: Novel(
        id: novelId,
        title: HtmlUtils.cleanTitleSuffix(title, uri.host),
        author: author.isEmpty ? 'Royal Road' : author,
        synopsis: synopsis.isEmpty ? 'Imported from $uri' : synopsis,
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: uri.toString(),
        sourceName: 'Royal Road',
        coverUrl: coverUrl,
        coverColorValue: 0xFF1F4E79,
        tags: tags.toList(),
        status: ReadingStatus.planToRead,
        addedAt: now,
        chapters: chapters,
      ),
    );
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    final frag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\bchapter-inner\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    if (frag != null && frag.trim().isNotEmpty) {
      return HtmlUtils.extractReadableParagraphs(frag, minLength: 1);
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Public-HTML adapter for Archive of Our Own (AO3) works and chapters.
class ArchiveOfOurOwnAdapter extends GenericHtmlSourceAdapter {
  const ArchiveOfOurOwnAdapter();

  @override
  String get id => 'ao3';

  @override
  String get name => 'Archive of Our Own';

  @override
  bool canHandle(Uri uri) =>
      uri.host.toLowerCase().contains('archiveofourown.org');

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = 'ao3-${now.microsecondsSinceEpoch}';

    final titleMatch = RegExp(
      r'''<h2[^>]+class=["'][^"']*\btitle\b[^"']*["'][^>]*>([\s\S]*?)</h2>''',
      caseSensitive: false,
    ).firstMatch(html);
    final title = titleMatch != null
        ? HtmlUtils.cleanText(titleMatch.group(1) ?? '')
        : (HtmlUtils.extractMeta(html, ['og:title']) ?? uri.host);

    final authorMatch = RegExp(
      r'''<a[^>]+rel=["']author["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).firstMatch(html);
    final author = authorMatch != null
        ? HtmlUtils.cleanText(authorMatch.group(1) ?? '')
        : 'Anonymous';

    final summaryFrag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\bsummary\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    final synopsis = summaryFrag != null
        ? HtmlUtils.extractReadableParagraphs(summaryFrag, minLength: 2)
            .where((p) => p.toLowerCase() != 'summary:')
            .join('\n\n')
        : (HtmlUtils.extractMeta(html, ['og:description', 'description']) ?? '');

    final tags = <String>{'AO3'};
    for (final m in RegExp(
      r'''<a[^>]+class=["'][^"']*\btag\b[^"']*["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).allMatches(html)) {
      final tag = HtmlUtils.cleanText(m.group(1) ?? '');
      if (tag.isNotEmpty) tags.add(tag);
      if (tags.length >= 6) break;
    }

    // Parse work ID & chapter selector dropdown (<select id="selected_id">).
    final workIdMatch = RegExp(r'/works/(\d+)').firstMatch(uri.path);
    final selectFrag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(r'''<select[^>]+id=["']selected_id["'][^>]*>''',
          caseSensitive: false),
    );
    final chapters = <Chapter>[];
    if (workIdMatch != null && selectFrag != null) {
      final workId = workIdMatch.group(1)!;
      for (final m in RegExp(
        r'''<option[^>]+value=["'](\d+)["'][^>]*>([\s\S]*?)</option>''',
        caseSensitive: false,
      ).allMatches(selectFrag)) {
        final chapId = m.group(1)!;
        final chTitle = HtmlUtils.cleanText(m.group(2) ?? '');
        chapters.add(
          Chapter(
            id: '$novelId-ch-${chapters.length}',
            index: chapters.length,
            title: chTitle.isEmpty ? 'Chapter ${chapters.length + 1}' : chTitle,
            paragraphs: const [],
            sourceUrl: 'https://archiveofourown.org/works/$workId/chapters/$chapId',
            isDownloaded: false,
            updatedAt: now,
          ),
        );
      }
    }

    if (chapters.isEmpty) {
      final body = parseChapterHtml(html, uri);
      if (body.isEmpty) return super.parseNovelHtml(html, uri);
      chapters.add(
        Chapter(
          id: '$novelId-ch-0',
          index: 0,
          title: title,
          paragraphs: body,
          sourceUrl: uri.toString(),
          isDownloaded: true,
          updatedAt: now,
        ),
      );
    }

    return ImportResult(
      novel: Novel(
        id: novelId,
        title: HtmlUtils.cleanTitleSuffix(title, uri.host),
        author: author.isEmpty ? 'Anonymous' : author,
        synopsis: synopsis.isEmpty ? 'Imported from $uri' : synopsis,
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: uri.toString(),
        sourceName: 'Archive of Our Own',
        coverColorValue: 0xFF7A1C1C,
        tags: tags.toList(),
        status: ReadingStatus.planToRead,
        addedAt: now,
        chapters: chapters,
      ),
    );
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    final chaptersBlock = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(r'''<div[^>]+id=["']chapters["'][^>]*>''', caseSensitive: false),
    );
    final scope = chaptersBlock ?? html;
    final userstuff = HtmlUtils.extractElementInnerHtml(
      scope,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\buserstuff\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    if (userstuff != null) {
      return HtmlUtils.extractReadableParagraphs(userstuff, minLength: 1)
          .where((p) => p.toLowerCase() != 'chapter text')
          .toList();
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Public-HTML adapter for Scribble Hub series and chapter pages.
class ScribbleHubAdapter extends GenericHtmlSourceAdapter {
  const ScribbleHubAdapter();

  @override
  String get id => 'scribblehub';

  @override
  String get name => 'Scribble Hub';

  @override
  bool canHandle(Uri uri) => uri.host.toLowerCase().contains('scribblehub.com');

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = 'sh-${now.microsecondsSinceEpoch}';

    final titleFrag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\bfic_title\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    final title = titleFrag != null
        ? HtmlUtils.cleanText(titleFrag)
        : (HtmlUtils.extractMeta(html, ['og:title']) ?? uri.host);

    final authorMatch = RegExp(
      r'''class=["'][^"']*\bauth_name_fic\b[^"']*["'][^>]*>([\s\S]*?)<''',
      caseSensitive: false,
    ).firstMatch(html);
    final author = authorMatch != null
        ? HtmlUtils.cleanText(authorMatch.group(1) ?? '')
        : 'Scribble Hub';

    final descFrag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\bwi_fic_desc\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    final synopsis = descFrag != null
        ? HtmlUtils.extractReadableParagraphs(descFrag, minLength: 2).join('\n\n')
        : (HtmlUtils.extractMeta(html, ['og:description', 'description']) ?? '');

    final coverUrl = HtmlUtils.resolveUrl(
      uri,
      HtmlUtils.extractMeta(html, ['og:image', 'twitter:image']) ??
          RegExp(
            r'''class=["'][^"']*\bfic_image\b[^"']*["'][\s\S]*?<img[^>]+src=["']([^"']+)["']''',
            caseSensitive: false,
          ).firstMatch(html)?.group(1),
    );

    final links = <({String title, String url})>[];
    final seen = <String>{};
    for (final m in RegExp(
      r'''<a[^>]+class=["'][^"']*\btoc_a\b[^"']*["'][^>]+href=["']([^"']+)["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).allMatches(html)) {
      final resolved = HtmlUtils.resolveUrl(uri, m.group(1));
      final chTitle = HtmlUtils.cleanText(m.group(2) ?? '');
      if (resolved == null || chTitle.isEmpty || !seen.add(resolved)) continue;
      links.add((title: chTitle, url: resolved));
    }

    if (links.isEmpty) return super.parseNovelHtml(html, uri);
    final ordered = links.reversed.toList();
    return ImportResult(
      novel: Novel(
        id: novelId,
        title: HtmlUtils.cleanTitleSuffix(title, uri.host),
        author: author.isEmpty ? 'Scribble Hub' : author,
        synopsis: synopsis.isEmpty ? 'Imported from $uri' : synopsis,
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: uri.toString(),
        sourceName: 'Scribble Hub',
        coverUrl: coverUrl,
        coverColorValue: 0xFF2F4858,
        tags: const ['Web Novel', 'Scribble Hub'],
        status: ReadingStatus.planToRead,
        addedAt: now,
        chapters: [
          for (var i = 0; i < ordered.length; i++)
            Chapter(
              id: '$novelId-ch-$i',
              index: i,
              title: ordered[i].title,
              paragraphs: const [],
              sourceUrl: ordered[i].url,
              isDownloaded: false,
              updatedAt: now,
            ),
        ],
      ),
    );
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    final frag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(r'''<div[^>]+id=["']chp_raw["'][^>]*>''', caseSensitive: false),
    );
    if (frag != null) {
      return HtmlUtils.extractReadableParagraphs(frag, minLength: 1);
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Public-HTML adapter for Syosetu (小説家になろう).
class SyosetuAdapter extends GenericHtmlSourceAdapter {
  const SyosetuAdapter();

  @override
  String get id => 'syosetu';

  @override
  String get name => 'Syosetu';

  @override
  bool canHandle(Uri uri) => uri.host.toLowerCase().contains('syosetu.com');

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = 'syo-${now.microsecondsSinceEpoch}';

    final titleFrag = HtmlUtils.extractElementInnerHtml(
          html,
          RegExp(
            r'''<h1[^>]+class=["'][^"']*(?:p-novel__title|novel_title)[^"']*["'][^>]*>''',
            caseSensitive: false,
          ),
        ) ??
        HtmlUtils.extractElementInnerHtml(
          html,
          RegExp(r'''<p[^>]+class=["'][^"']*novel_title[^"']*["'][^>]*>''',
              caseSensitive: false),
        );
    final title = titleFrag != null
        ? HtmlUtils.cleanText(titleFrag)
        : (HtmlUtils.extractMeta(html, ['og:title']) ?? uri.host);

    final chapters = <Chapter>[];
    final seen = <String>{};
    final ncodeMatch =
        RegExp(r'^/(n[a-z0-9]+)(?:/|$)', caseSensitive: false).firstMatch(uri.path);
    final ncode = ncodeMatch?.group(1)?.toLowerCase();
    final epHrefRe = ncode != null
        ? RegExp(
            '<a[^>]+href=["\']([^"\']*/${RegExp.escape(ncode)}/\\d+/?)["\'][^>]*>([\\s\\S]*?)</a>',
            caseSensitive: false,
          )
        : RegExp(
            r'''<a[^>]+href=["']([^"']*/n[a-z0-9]+/\d+/?)["'][^>]*>([\s\S]*?)</a>''',
            caseSensitive: false,
          );
    for (final m in epHrefRe.allMatches(html)) {
      final rawHref = m.group(1) ?? '';
      if (rawHref.toLowerCase().contains('/ihantsuhou/')) continue;
      final resolved = HtmlUtils.resolveUrl(uri, rawHref);
      final chTitle = HtmlUtils.cleanText(m.group(2) ?? '');
      if (resolved == null || chTitle.isEmpty || !seen.add(resolved)) continue;
      final parsedUri = Uri.tryParse(resolved);
      if (parsedUri != null &&
          parsedUri.path.toLowerCase().contains('/ihantsuhou/')) {
        continue;
      }
      chapters.add(
        Chapter(
          id: '$novelId-ch-${chapters.length}',
          index: chapters.length,
          title: chTitle,
          paragraphs: const [],
          sourceUrl: resolved,
          isDownloaded: false,
          updatedAt: now,
        ),
      );
    }

    if (chapters.isEmpty) return super.parseNovelHtml(html, uri);
    return ImportResult(
      novel: Novel(
        id: novelId,
        title: title,
        author: HtmlUtils.extractMeta(html, ['author']) ?? 'Syosetu',
        synopsis: HtmlUtils.extractMeta(html, ['og:description', 'description']) ??
            'Imported from $uri',
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: uri.toString(),
        sourceName: 'Syosetu',
        coverColorValue: 0xFF3E5C45,
        tags: const ['Japanese', 'Web Novel'],
        status: ReadingStatus.planToRead,
        addedAt: now,
        chapters: chapters,
      ),
    );
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    final frag = HtmlUtils.extractElementInnerHtml(
          html,
          RegExp(
            r'''<div[^>]+class=["'][^"']*\bp-novel__body\b[^"']*["'][^>]*>''',
            caseSensitive: false,
          ),
        ) ??
        HtmlUtils.extractElementInnerHtml(
          html,
          RegExp(r'''<div[^>]+id=["']novel_honbun["'][^>]*>''',
              caseSensitive: false),
        );
    if (frag != null) {
      return HtmlUtils.extractReadableParagraphs(frag, minLength: 1);
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Public-HTML adapter for Kakuyomu (カクヨム).
class KakuyomuAdapter extends GenericHtmlSourceAdapter {
  const KakuyomuAdapter();

  @override
  String get id => 'kakuyomu';

  @override
  String get name => 'Kakuyomu';

  @override
  bool canHandle(Uri uri) => uri.host.toLowerCase().contains('kakuyomu.jp');

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = 'kaku-${now.microsecondsSinceEpoch}';

    // Prefer Next.js __NEXT_DATA__ JSON when available for accurate metadata & TOC.
    String? nextTitle;
    String? nextAuthor;
    String? nextSynopsis;
    final nextChapters = <Chapter>[];
    final nextMatch = RegExp(
      r'''<script[^>]+id=["']__NEXT_DATA__["'][^>]*>([\s\S]*?)</script>''',
      caseSensitive: false,
    ).firstMatch(html);
    final workIdMatch = RegExp(r'/works/(\d+)').firstMatch(uri.path);
    if (nextMatch != null && workIdMatch != null) {
      try {
        final decoded = jsonDecode(nextMatch.group(1) ?? '');
        final apollo = (decoded is Map<String, dynamic>)
            ? (decoded['props']?['pageProps']?['__APOLLO_STATE__']
                as Map<String, dynamic>?)
            : null;
        if (apollo != null) {
          final work = apollo['Work:${workIdMatch.group(1)}'];
          final orderedEpRefs = <String>[];
          if (work is Map<String, dynamic>) {
            nextTitle = work['title'] as String?;
            nextSynopsis = work['introduction'] as String?;
            final authorRef = work['author']?['__ref'] as String?;
            if (authorRef != null && apollo[authorRef] is Map<String, dynamic>) {
              final a = apollo[authorRef] as Map<String, dynamic>;
              nextAuthor = (a['activityName'] ?? a['name']) as String?;
            }
            // Respect explicit Work.tableOfContents -> episodeUnions order.
            final tocList = work['tableOfContents'];
            if (tocList is List) {
              for (final tocItem in tocList) {
                final tocMap = (tocItem is Map && tocItem['__ref'] is String)
                    ? apollo[tocItem['__ref'] as String]
                    : tocItem;
                if (tocMap is Map<String, dynamic>) {
                  final unions = tocMap['episodeUnions'];
                  if (unions is List) {
                    for (final u in unions) {
                      if (u is Map && u['__ref'] is String) {
                        orderedEpRefs.add(u['__ref'] as String);
                      }
                    }
                  }
                }
              }
            }
          }
          final seenEp = <String>{};
          void appendEpisodeRef(String key, dynamic ep) {
            if (ep is! Map<String, dynamic>) return;
            final epId = (ep['id'] ?? key.split(':').last).toString();
            final epTitle = (ep['title'] as String? ?? '').trim();
            if (epTitle.isEmpty || !seenEp.add(epId)) return;
            nextChapters.add(
              Chapter(
                id: '$novelId-ch-${nextChapters.length}',
                index: nextChapters.length,
                title: epTitle,
                paragraphs: const [],
                sourceUrl:
                    'https://kakuyomu.jp/works/${workIdMatch.group(1)}/episodes/$epId',
                isDownloaded: false,
                updatedAt: now,
              ),
            );
          }

          for (final ref in orderedEpRefs) {
            appendEpisodeRef(ref, apollo[ref]);
          }
          if (nextChapters.isEmpty) {
            final fallbackEntries = apollo.entries
                .where((e) => e.key.startsWith('Episode:'))
                .toList()
              ..sort((a, b) {
                final ia = int.tryParse(a.key.split(':').last) ?? 0;
                final ib = int.tryParse(b.key.split(':').last) ?? 0;
                return ia.compareTo(ib);
              });
            for (final entry in fallbackEntries) {
              appendEpisodeRef(entry.key, entry.value);
            }
          }
        }
      } catch (_) {
        // Fall through to HTML regex extraction.
      }
    }

    final chapters = nextChapters.isNotEmpty ? nextChapters : <Chapter>[];
    if (chapters.isEmpty) {
      final seen = <String>{};
      for (final m in RegExp(
        r'''<a[^>]+href=["'](/works/\d+/episodes/\d+)["'][^>]*>([\s\S]*?)</a>''',
        caseSensitive: false,
      ).allMatches(html)) {
        final resolved = HtmlUtils.resolveUrl(uri, m.group(1));
        final chTitle = HtmlUtils.cleanText(m.group(2) ?? '');
        if (resolved == null || chTitle.isEmpty || !seen.add(resolved)) continue;
        chapters.add(
          Chapter(
            id: '$novelId-ch-${chapters.length}',
            index: chapters.length,
            title: chTitle,
            paragraphs: const [],
            sourceUrl: resolved,
            isDownloaded: false,
            updatedAt: now,
          ),
        );
      }
    }

    if (chapters.isEmpty) return super.parseNovelHtml(html, uri);
    return ImportResult(
      novel: Novel(
        id: novelId,
        title: (nextTitle?.trim().isNotEmpty == true)
            ? nextTitle!.trim()
            : HtmlUtils.cleanTitleSuffix(
                HtmlUtils.extractMeta(html, ['og:title']) ?? uri.host,
                uri.host,
              ),
        author: (nextAuthor?.trim().isNotEmpty == true)
            ? nextAuthor!.trim()
            : (HtmlUtils.extractMeta(html, ['author']) ?? 'Kakuyomu'),
        synopsis: (nextSynopsis?.trim().isNotEmpty == true)
            ? nextSynopsis!.trim()
            : (HtmlUtils.extractMeta(html, ['og:description', 'description']) ??
                'Imported from $uri'),
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: uri.toString(),
        sourceName: 'Kakuyomu',
        coverColorValue: 0xFF3A445D,
        tags: const ['Japanese', 'Web Novel'],
        status: ReadingStatus.planToRead,
        addedAt: now,
        chapters: chapters,
      ),
    );
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    final frag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\bwidget-episodeBody\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    if (frag != null) {
      return HtmlUtils.extractReadableParagraphs(frag, minLength: 1);
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Official EPUB-backed adapter for Project Gutenberg books (`/ebooks/<id>`).
class ProjectGutenbergAdapter extends GenericHtmlSourceAdapter {
  const ProjectGutenbergAdapter();

  @override
  String get id => 'gutenberg';

  @override
  String get name => 'Project Gutenberg';

  @override
  bool canHandle(Uri uri) => uri.host.toLowerCase().contains('gutenberg.org');

  @override
  Future<ImportResult> fetchNovel(Uri uri, http.Client client) async {
    final idMatch = RegExp(r'/ebooks/(\d+)').firstMatch(uri.path) ??
        RegExp(r'/cache/epub/(\d+)').firstMatch(uri.path);
    if (idMatch == null) {
      return super.fetchNovel(uri, client);
    }
    final bookId = idMatch.group(1)!;
    final coverUrl =
        'https://www.gutenberg.org/cache/epub/$bookId/pg$bookId.cover.medium.jpg';
    final candidates = [
      'https://www.gutenberg.org/ebooks/$bookId.epub3.images',
      'https://www.gutenberg.org/ebooks/$bookId.epub.images',
      'https://www.gutenberg.org/ebooks/$bookId.epub.noimages',
    ];
    for (final epubLink in candidates) {
      try {
        final resp = await client
            .get(Uri.parse(epubLink), headers: HtmlUtils.defaultHeaders)
            .timeout(const Duration(seconds: 25));
        if (resp.statusCode == 200 && resp.bodyBytes.length > 500) {
          final parsed = const EpubParser().parseBytes(
            resp.bodyBytes,
            fallbackTitle: 'Gutenberg #$bookId',
          );
          return ImportResult(
            novel: parsed.copyWith(
              sourceUrl: 'https://www.gutenberg.org/ebooks/$bookId',
              sourceName: 'Project Gutenberg',
              coverUrl: coverUrl,
              tags: const ['Public Domain', 'Project Gutenberg', 'EPUB'],
            ),
          );
        }
      } catch (_) {
        // Try next EPUB variant.
      }
    }
    throw ImportException(
      'Could not download EPUB for Project Gutenberg #$bookId. Try opening the page in the browser or downloading the EPUB manually.',
    );
  }
}

/// Official EPUB-backed adapter for Standard Ebooks (`/ebooks/<author>/<title>`).
class StandardEbooksAdapter extends GenericHtmlSourceAdapter {
  const StandardEbooksAdapter();

  @override
  String get id => 'standardebooks';

  @override
  String get name => 'Standard Ebooks';

  @override
  bool canHandle(Uri uri) =>
      uri.host.toLowerCase().contains('standardebooks.org');

  @override
  Future<ImportResult> fetchNovel(Uri uri, http.Client client) async {
    final html = await GenericHtmlSourceAdapter.getHtml(uri, client);
    final coverUrl = HtmlUtils.resolveUrl(
      uri,
      HtmlUtils.extractMeta(html, ['og:image', 'twitter:image']),
    );
    final epubLinks = RegExp(
      r'''href=["']([^"']+/downloads/[^"']+\.epub)["']''',
      caseSensitive: false,
    ).allMatches(html);
    String? chosen;
    for (final m in epubLinks) {
      final href = m.group(1) ?? '';
      if (href.contains('.kepub.') || href.contains('_advanced.')) continue;
      chosen = HtmlUtils.resolveUrl(uri, href);
      if (chosen != null) break;
    }
    if (chosen == null) {
      return parseNovelHtml(html, uri);
    }
    final resp = await client
        .get(Uri.parse(chosen), headers: HtmlUtils.defaultHeaders)
        .timeout(const Duration(seconds: 25));
    if (resp.statusCode != 200 || resp.bodyBytes.length < 500) {
      return parseNovelHtml(html, uri);
    }
    final parsed = const EpubParser().parseBytes(
      resp.bodyBytes,
      fallbackTitle: HtmlUtils.extractMeta(html, ['og:title']) ?? 'Standard Ebook',
    );
    return ImportResult(
      novel: parsed.copyWith(
        sourceUrl: uri.toString(),
        sourceName: 'Standard Ebooks',
        coverUrl: coverUrl,
        tags: const ['Public Domain', 'Standard Ebooks', 'EPUB'],
      ),
    );
  }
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
  ImportResult parseNovelHtml(String html, Uri uri) {
    throw const ImportException('Demo adapter uses demo:// URLs directly.');
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) => const [];

  @override
  Future<Chapter> fetchChapter(Chapter chapter, http.Client client) async =>
      chapter;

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
            isDownloaded: true,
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
            isDownloaded: true,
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
    SourceAdapterRegistry? adapterRegistry,
    http.Client? client,
  })  : _customAdapters = adapters,
        _adapterRegistry = adapterRegistry ?? buildDefaultAdapterRegistry(),
        _client = client ?? http.Client();

  final List<NovelSourceAdapter>? _customAdapters;
  final SourceAdapterRegistry _adapterRegistry;
  final http.Client _client;

  SourceAdapterRegistry get adapterRegistry => _adapterRegistry;

  static final List<String> documentedSites = const [
    'Royal Road',
    'Scribble Hub',
    'Archive of Our Own (AO3) & OTW clones (SquidgeWorld, Ad Astra, CFA, Superlove)',
    'SpaceBattles / Sufficient Velocity / Questionable Questing / AlternateHistory / The Sietch',
    'FanFiction.Net & FictionPress (public HTML; often behind Cloudflare)',
    'eFiction Archives (33+ viewstory.php sites incl. SIYE, Potions & Snitches, WhoFic, Twilighted, EFP)',
    'FIMFiction, Wattpad, Twisting the Hellmouth, Quotev & 27+ global fanfic archives',
    'Baka-Tsuki & Wikisource (MediaWiki adapter)',
    '66 WordPress / Madara / Blogspot community translation blogs (Divine Dao Library, Chrysanthemum Garden, Creative Novels, Foxaholic, Second Life Translations, Vagabond Storyteller, WoopRead, etc.)',
    '60 Novel CMS & MTL portals (BOTI Translation, FanMTL, Free Web Novel, Novel Arrow, NovelBuddy, NovelPing, NovGo, WTR-Lab, Ranobes, SonicMTL, WuxiaSpot, LibRead, LNMTL, MVLEMPYR, Novel Fire, NovelCool, etc.)',
    '19 Chinese (zh) portals (69書吧, 8book, biquge.tw, dmxs, hetushu, ixdzs.hk, jpxs123, lcoptech, wfxs, novelia, qidian*, read.qq*, shu.tw, shuhaoxs, spudnovel, twkan, faloo*, wenku8, zhenhunxiaoshuo — *public free chapters only)',
    '7 Japanese (ja) portals (Syosetu, Kakuyomu, Hameln/syosetu.org, AlphaPolis, Akatsuki, NovelUp+, Dengeki Bunko*)',
    'Project Gutenberg, Standard Ebooks, Internet Archive, ManyBooks, Global Grey, Public Domain Library, LibriVox, BD eBooks, Cyrisia, Lnori',
  ];

  NovelSourceAdapter? _adapterFor(Uri uri) {
    final custom = _customAdapters;
    if (custom != null) {
      for (final adapter in custom) {
        if (adapter.canHandle(uri)) return adapter;
      }
      return null;
    }
    return _adapterRegistry.findForUri(uri) ??
        const GenericHtmlSourceAdapter();
  }

  /// Synchronously parses already-fetched HTML using the matching site adapter.
  ImportResult parseHtmlEntry(String html, Uri uri) {
    final adapter = _adapterFor(uri) ?? const GenericHtmlSourceAdapter();
    return adapter.parseNovelHtml(html, uri);
  }

  /// Synchronously parses already-rendered chapter HTML using the matching
  /// adapter (falling back to the Readability-style prose-density scorer).
  List<String> parseChapterHtml(String html, Uri uri) {
    final adapter = _adapterFor(uri);
    if (adapter != null) {
      final paras = adapter.parseChapterHtml(html, uri);
      if (paras.isNotEmpty) return paras;
    }
    return const GenericHtmlSourceAdapter().parseChapterHtml(html, uri);
  }

  /// Downloads and parses a public EPUB URL into an offline [Novel].
  Future<Novel> fetchEpubAsNovel(
    Uri uri, {
    String? fallbackTitle,
    String? coverUrl,
    String? sourceUrl,
    String? sourceName,
  }) async {
    final resp = await _client
        .get(uri, headers: HtmlUtils.defaultHeaders)
        .timeout(const Duration(seconds: 25));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw ImportException(
        'Could not download EPUB from ${uri.host} (HTTP ${resp.statusCode}).',
      );
    }
    final parsed = const EpubParser().parseBytes(
      resp.bodyBytes,
      fallbackTitle: fallbackTitle,
    );
    return parsed.copyWith(
      coverUrl: coverUrl ?? parsed.coverUrl,
      sourceUrl: sourceUrl ?? uri.toString(),
      sourceName: sourceName ?? uri.host,
    );
  }

  Future<ImportResult> importFromUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    final normalized = trimmed.contains('://') ? trimmed : 'https://$trimmed';
    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasScheme || (uri.scheme != 'demo' && uri.host.isEmpty)) {
      throw const ImportException(
        'Enter a valid link (e.g., https://www.gutenberg.org/ebooks/11 or demo://starlight-express).',
      );
    }

    final adapter = _adapterFor(uri);
    if (adapter == null) {
      throw ImportException('No adapter available for scheme "${uri.scheme}".');
    }

    try {
      return await adapter.fetchNovel(uri, _client);
    } on ImportException {
      rethrow;
    } catch (e) {
      throw ImportException(
        'Network request blocked or failed for ${uri.host}. '
        'On web browsers, cross-origin sites may block direct fetch (CORS); '
        'try the Android/Desktop app, import an EPUB/TXT, or use demo://your-novel-title. ($e)',
      );
    }
  }

  /// Fetches the actual body paragraphs for an undownloaded chapter.
  Future<Chapter> fetchChapter(Chapter chapter) async {
    final rawUrl = chapter.sourceUrl?.trim() ?? '';
    if (rawUrl.isEmpty) return chapter;
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return chapter;
    }
    final adapter = _adapterFor(uri) ?? const GenericHtmlSourceAdapter();
    try {
      return await adapter.fetchChapter(chapter, _client);
    } on ImportException {
      rethrow;
    } catch (e) {
      throw ImportException(
        'Could not fetch chapter from ${uri.host}. Check your connection or open the source page. ($e)',
      );
    }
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
