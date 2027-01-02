import 'package:http/http.dart' as http;

import '../../models/novel.dart';
import '../../models/source_item.dart';
import '../html_utils.dart';
import '../web_novel_importer.dart';

/// Groups source adapters by their underlying site engine or format family so
/// sites sharing a template stay easy to organize, inspect, and maintain.
enum AdapterEngineFamily {
  core('Core'),
  fanfic('Fanfiction'),
  mediawiki('MediaWiki'),
  wordpress('WordPress / Blog'),
  novelCms('Novel CMS'),
  publicDomain('Public Domain & EPUB');

  const AdapterEngineFamily(this.label);
  final String label;
}

/// Self-describing metadata carried by every [SourceSiteAdapter].
class SourceSiteMetadata {
  const SourceSiteMetadata({
    required this.id,
    required this.name,
    required this.domains,
    required this.family,
    this.baseUrl,
    this.language = 'en',
    this.description = '',
    this.badgeColorValue = 0xFF334E68,
    this.iconLetter,
    this.searchUrlTemplate,
    this.isFavoriteDefault = false,
    this.statusNote,
    this.supportsEpub = false,
  });

  final String id;
  final String name;
  final List<String> domains;
  final AdapterEngineFamily family;
  final String? baseUrl;
  final String language;
  final String description;
  final int badgeColorValue;
  final String? iconLetter;

  /// Search URL containing `{query}` placeholder (URL-encoded at runtime).
  final String? searchUrlTemplate;
  final bool isFavoriteDefault;

  /// Honest status note (e.g. "Often Cloudflare-gated", "Public previews only").
  final String? statusNote;
  final bool supportsEpub;

  String get primaryDomain => domains.isNotEmpty ? domains.first : '';

  String get resolvedBaseUrl {
    final explicit = baseUrl?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    if (primaryDomain.contains('://')) return primaryDomain;
    return primaryDomain.isNotEmpty ? 'https://$primaryDomain' : '';
  }

  String get resolvedIconLetter {
    final explicit = iconLetter?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final trimmed = name.trim();
    return trimmed.isNotEmpty ? trimmed[0].toUpperCase() : 'W';
  }

  String? buildSearchUrl(String query) {
    final tpl = searchUrlTemplate?.trim();
    if (tpl == null || tpl.isEmpty) return null;
    final q = Uri.encodeQueryComponent(query.trim());
    if (q.isEmpty) return null;
    return tpl.replaceAll('{query}', q);
  }

  SourceDirectoryItem toSourceDirectoryItem({bool isCustom = false}) =>
      SourceDirectoryItem(
        id: 'src-$id',
        name: name,
        domain: primaryDomain,
        baseUrl: resolvedBaseUrl,
        language: language,
        badgeColorValue: badgeColorValue,
        iconLetter: resolvedIconLetter,
        isFavorite: isFavoriteDefault,
        isCustom: isCustom,
      );
}

/// Checks whether [host] equals or is a subdomain of [domain], ignoring any
/// leading `www.` prefix on either side.
bool adapterHostMatches(String host, String domain) {
  final h = host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  final d = domain.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  if (h.isEmpty || d.isEmpty) return false;
  return h == d || h.endsWith('.$d');
}

/// Shared contract for all built-in NovelReader-R source adapters.
abstract class SourceSiteAdapter implements NovelSourceAdapter {
  SourceSiteMetadata get metadata;

  @override
  String get id => metadata.id;

  @override
  String get name => metadata.name;
}

/// Wraps a specialized [NovelSourceAdapter] with [SourceSiteMetadata] so it
/// participates cleanly in [SourceAdapterRegistry] without duplicating parsers.
class AdapterSourceWrapper implements SourceSiteAdapter {
  const AdapterSourceWrapper({
    required this.adapter,
    required this.metadata,
  });

  final NovelSourceAdapter adapter;

  @override
  final SourceSiteMetadata metadata;

  @override
  String get id => metadata.id;

  @override
  String get name => metadata.name;

  @override
  bool canHandle(Uri uri) => adapter.canHandle(uri);

  @override
  Future<ImportResult> fetchNovel(Uri uri, http.Client client) =>
      adapter.fetchNovel(uri, client);

  @override
  Future<Chapter> fetchChapter(Chapter chapter, http.Client client) =>
      adapter.fetchChapter(chapter, client);

  @override
  ImportResult parseNovelHtml(String html, Uri uri) =>
      adapter.parseNovelHtml(html, uri);

  @override
  List<String> parseChapterHtml(String html, Uri uri) =>
      adapter.parseChapterHtml(html, uri);
}

/// Selector profile shared by template-driven site adapters (MediaWiki,
/// WordPress/Madara, Novel CMS portals, Chinese/Japanese sites, and catalogs).
/// Every pattern is a Dart regex matching an opening HTML tag.
class TemplateHtmlProfile {
  const TemplateHtmlProfile({
    this.titlePatterns = const [],
    this.authorPatterns = const [],
    this.synopsisPatterns = const [],
    this.coverPatterns = const [],
    this.tocContainerPatterns = const [],
    this.chapterLinkHrefPattern,
    this.chapterExcludeHrefPatterns = const [],
    this.chapterBodyPatterns = const [],
    this.reverseToc = false,
    this.autoDetectReverseToc = true,
    this.stripNoiseClasses = const [],
    this.stripNoiseIds = const [],
  });

  final List<String> titlePatterns;
  final List<String> authorPatterns;
  final List<String> synopsisPatterns;
  final List<String> coverPatterns;
  final List<String> tocContainerPatterns;
  final String? chapterLinkHrefPattern;
  final List<String> chapterExcludeHrefPatterns;
  final List<String> chapterBodyPatterns;
  final bool reverseToc;
  final bool autoDetectReverseToc;
  final List<String> stripNoiseClasses;
  final List<String> stripNoiseIds;
}

/// Clean-room template adapter fixing balanced noise stripping, multi-domain
/// host matching, scored chapter container selection (CJK-friendly), TOC
/// chrome filtering + fallback + chronological order auto-detection, and
/// honest unsupported-charset rejection when mojibake occurs.
class TemplateSourceAdapter extends GenericHtmlSourceAdapter
    implements SourceSiteAdapter {
  const TemplateSourceAdapter({
    required this.metadata,
    required this.profile,
  });

  @override
  final SourceSiteMetadata metadata;

  final TemplateHtmlProfile profile;

  @override
  String get id => metadata.id;

  @override
  String get name => metadata.name;

  @override
  bool canHandle(Uri uri) =>
      metadata.domains.any((d) => adapterHostMatches(uri.host, d));

  static final RegExp _chromePathRe = RegExp(
    r'(?:^|/)(?:login|signin|sign-in|signup|sign-up|register|logout|privacy|privacy-policy|terms|terms-of-service|tos|dmca|contact|contact-us|about|about-us|search|rss|feed|patreon|wp-login\.php|wp-admin|addreview\.php|recommend\.php|challenges\.php)(?:/|$|\?)|/(?:author|authors|tag|tags|genre|genres|category|categories|wp-content/uploads)/|\.(?:jpe?g|png|webp|gif|svg|avif)(?:$|[?#])',
    caseSensitive: false,
  );

  static const String _noiseTagAlt = r'(?:div|span|ul|ol|section|aside|p|table)';

  /// Fetches HTML safely while detecting bot challenges, auth/rate limits, and
  /// unsupported legacy character encodings that yield replacement characters.
  static Future<String> getHtmlWithCharsetCheck(
    Uri uri,
    http.Client client,
  ) async {
    final response = await client
        .get(uri, headers: HtmlUtils.defaultHeaders)
        .timeout(const Duration(seconds: 12));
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
        '${uri.host} denied access (HTTP 403). Only publicly accessible pages can be imported.',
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
    final unsupportedCharset = HtmlUtils.detectUnsupportedCharset(response);
    if (unsupportedCharset != null && body.contains('\uFFFD')) {
      throw ImportException(
        '${uri.host} uses unsupported legacy character encoding "$unsupportedCharset". '
        'NovelReader-R cannot decode it accurately without mojibake; try opening it in the in-app browser or importing a UTF-8/EPUB copy.',
      );
    }
    return body;
  }

  @override
  Future<ImportResult> fetchNovel(Uri uri, http.Client client) async {
    final body = await getHtmlWithCharsetCheck(uri, client);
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
    final body = await getHtmlWithCharsetCheck(uri, client);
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

  /// Strips balanced elements matching `profile.stripNoiseClasses` and
  /// `profile.stripNoiseIds` across common container tags without truncating
  /// sibling or parent markup.
  String stripProfileNoise(String html) {
    var out = html;
    if (profile.stripNoiseClasses.isNotEmpty) {
      final clsAlt = profile.stripNoiseClasses.map(RegExp.escape).join('|');
      final clsRe = RegExp(
        '<$_noiseTagAlt\\b[^>]*\\bclass\\s*=\\s*["\'](?:[^"\']*\\s)?(?:$clsAlt)(?:\\s[^"\']*)?["\'][^>]*>',
        caseSensitive: false,
      );
      out = HtmlUtils.removeElementsMatching(out, clsRe);
    }
    if (profile.stripNoiseIds.isNotEmpty) {
      final idAlt = profile.stripNoiseIds.map(RegExp.escape).join('|');
      final idRe = RegExp(
        '<$_noiseTagAlt\\b[^>]*\\bid\\s*=\\s*["\']\\s*(?:$idAlt)\\s*["\'][^>]*>',
        caseSensitive: false,
      );
      out = HtmlUtils.removeElementsMatching(out, idRe);
    }
    return out;
  }

  /// Extracts text from the first matching element pattern in [patterns].
  String? firstElementText(String html, List<String> patterns) {
    for (final p in patterns) {
      final frag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(p, caseSensitive: false),
      );
      if (frag == null) continue;
      final text = HtmlUtils.cleanText(frag);
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  /// Checks whether [url] matches any domain declared on this adapter.
  bool matchesAdapterDomain(String url) {
    final host = Uri.tryParse(url)?.host ?? '';
    if (host.isEmpty) return false;
    return metadata.domains.any((d) => adapterHostMatches(host, d));
  }

  /// Filters out obvious non-chapter chrome paths and profile-specific excludes.
  bool isExcludedChapterLink(String url, String label) {
    final lower = url.toLowerCase();
    if (lower.startsWith('javascript:') ||
        lower.startsWith('mailto:') ||
        lower.startsWith('tel:')) {
      return true;
    }
    final parsed = Uri.tryParse(url);
    final pathAndQuery = parsed != null
        ? '${parsed.path}${parsed.hasQuery ? '?${parsed.query}' : ''}'
        : lower;
    if (_chromePathRe.hasMatch(pathAndQuery)) return true;
    for (final pattern in profile.chapterExcludeHrefPatterns) {
      if (pattern.isNotEmpty && lower.contains(pattern.toLowerCase())) {
        return true;
      }
    }
    return false;
  }

  static int? _parseChineseNumber(String raw) {
    const digits = {
      '零': 0,
      '〇': 0,
      '一': 1,
      '二': 2,
      '两': 2,
      '三': 3,
      '四': 4,
      '五': 5,
      '六': 6,
      '七': 7,
      '八': 8,
      '九': 9,
    };
    const units = {
      '十': 10,
      '百': 100,
      '千': 1000,
    };
    var total = 0;
    var current = 0;
    var seenAny = false;
    for (final rune in raw.runes) {
      final ch = String.fromCharCode(rune);
      if (digits.containsKey(ch)) {
        current = digits[ch]!;
        seenAny = true;
      } else if (units.containsKey(ch)) {
        final unit = units[ch]!;
        total += (current == 0 ? 1 : current) * unit;
        current = 0;
        seenAny = true;
      } else {
        return null;
      }
    }
    if (!seenAny) return null;
    return total + current;
  }

  int? _extractChapterNumberFromTitle(String title) {
    final en = RegExp(
      r'(?:chapter|chap|ch|episode|ep|part|#)\s*\.?\s*(\d+)',
      caseSensitive: false,
    ).firstMatch(title);
    if (en != null) return int.tryParse(en.group(1)!);
    final zhNum = RegExp(r'第\s*(\d+)\s*[章节回话話節集卷]').firstMatch(title);
    if (zhNum != null) return int.tryParse(zhNum.group(1)!);
    final zhHan =
        RegExp(r'第\s*([零〇一二两三四五六七八九十百千]+)\s*[章节回话話節集卷]').firstMatch(title);
    if (zhHan != null) return _parseChineseNumber(zhHan.group(1)!);
    final lead = RegExp(r'^\s*(\d+)(?:\s*[\.\-–—:：、]|\s|$)').firstMatch(title);
    if (lead != null) return int.tryParse(lead.group(1)!);
    return null;
  }

  int? _extractChapterNumberFromUrl(String url) {
    final m = RegExp(
      r'(?:chapter|chap|ch|episode|ep|part)[/\-_]?(\d+)(?:[/\-_.?]|$)',
      caseSensitive: false,
    ).firstMatch(url);
    return m != null ? int.tryParse(m.group(1)!) : null;
  }

  /// Orders TOC links chronologically, auto-detecting descending vs ascending
  /// chapter numbering when [TemplateHtmlProfile.autoDetectReverseToc] is on.
  List<({String title, String url})> orderTocLinks(
    List<({String title, String url})> raw,
  ) {
    if (raw.length < 2) return raw;
    if (profile.autoDetectReverseToc) {
      final firstTitleNum = _extractChapterNumberFromTitle(raw.first.title);
      final lastTitleNum = _extractChapterNumberFromTitle(raw.last.title);
      if (firstTitleNum != null && lastTitleNum != null) {
        if (firstTitleNum > lastTitleNum) return raw.reversed.toList();
        if (firstTitleNum < lastTitleNum) return raw;
      }
      final firstUrlNum = _extractChapterNumberFromUrl(raw.first.url);
      final lastUrlNum = _extractChapterNumberFromUrl(raw.last.url);
      if (firstUrlNum != null && lastUrlNum != null) {
        if (firstUrlNum > lastUrlNum) return raw.reversed.toList();
        if (firstUrlNum < lastUrlNum) return raw;
      }
    }
    return profile.reverseToc ? raw.reversed.toList() : raw;
  }

  double _linkDensity(String fragment, int textLen) {
    if (textLen <= 0) return 1.0;
    final linkTextLen = RegExp(
      r'<a\b[^>]*>([\s\S]*?)</a>',
      caseSensitive: false,
    ).allMatches(fragment).fold<int>(
          0,
          (sum, a) => sum + HtmlUtils.cleanText(a.group(1) ?? '').length,
        );
    return (linkTextLen / textLen).clamp(0.0, 1.0);
  }

  static bool _isBroadWrapperPattern(String pattern) {
    final trimmed = pattern.trimLeft().toLowerCase();
    if (trimmed.startsWith('<article') || trimmed.startsWith('<main')) {
      return true;
    }
    if (RegExp(
      r'''id\s*=\s*\[["']+\](?:content|dle-content)\[["']+\]''',
      caseSensitive: false,
    ).hasMatch(trimmed)) {
      return true;
    }
    if (trimmed.contains('id=["\']content["\']') ||
        trimmed.contains('id=["\']dle-content["\']')) {
      return true;
    }
    if (RegExp(r'\\bcontent\\b', caseSensitive: false).hasMatch(pattern) &&
        !RegExp(r'[-_]content|content[-_]', caseSensitive: false)
            .hasMatch(pattern)) {
      return true;
    }
    return false;
  }

  List<String>? _scoreBestChapterContainer(
    String cleaned,
    List<String> patterns,
  ) {
    List<String>? bestParas;
    var bestScore = 0.0;

    for (final p in patterns) {
      final openRe = RegExp(p, caseSensitive: false);
      var checked = 0;
      for (final match in openRe.allMatches(cleaned)) {
        if (++checked > 10) break;
        final frag = HtmlUtils.extractElementInnerHtml(
          cleaned.substring(match.start),
          RegExp(p, caseSensitive: false),
        );
        if (frag == null) continue;
        final paras = HtmlUtils.extractReadableParagraphs(
          frag,
          minLength: 1,
        );
        final totalLen = paras.fold<int>(0, (s, e) => s + e.length);
        final density = _linkDensity(frag, totalLen);
        final nonLinkChars = totalLen * (1.0 - density);
        // CJK-friendly threshold: accept >= 2 paragraphs or >= 40 non-link chars.
        if (paras.length < 2 && nonLinkChars < 40) continue;
        // Reject link-heavy navigation bars (e.g. Prev/Next/Index wrappers).
        if (density > 0.55 || (density > 0.35 && nonLinkChars < 40)) {
          continue;
        }
        final score = nonLinkChars;
        if (score > bestScore) {
          bestScore = score;
          bestParas = paras;
        }
      }
    }

    return bestParas;
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    final cleaned = stripProfileNoise(html);
    final dedicated = <String>[];
    final broad = <String>[];
    for (final p in profile.chapterBodyPatterns) {
      if (_isBroadWrapperPattern(p)) {
        broad.add(p);
      } else {
        dedicated.add(p);
      }
    }

    // Two-tier selection: dedicated chapter containers always win over broad
    // outer wrappers (<article>, <main>, #content, .content, #dle-content).
    final dedicatedParas = _scoreBestChapterContainer(cleaned, dedicated);
    if (dedicatedParas != null && dedicatedParas.isNotEmpty) {
      return dedicatedParas;
    }
    final broadParas = _scoreBestChapterContainer(cleaned, broad);
    if (broadParas != null && broadParas.isNotEmpty) {
      return broadParas;
    }
    return super.parseChapterHtml(cleaned, uri);
  }

  static String? _cleanAuthorName(String? raw) {
    if (raw == null) return null;
    var cleaned = HtmlUtils.cleanText(raw);
    if (cleaned.isEmpty) return null;
    if (RegExp(r'^https?://', caseSensitive: false).hasMatch(cleaned)) {
      return null;
    }
    cleaned = cleaned
        .replaceFirst(
          RegExp(
            r'^(?:author|written\s+by|by|作者)\s*[:：]\s*',
            caseSensitive: false,
          ),
          '',
        )
        .replaceFirst(RegExp(r'^by\s+', caseSensitive: false), '')
        .trim();
    if (cleaned.isEmpty || cleaned.length > 100) return null;
    if (RegExp(r'^https?://', caseSensitive: false).hasMatch(cleaned)) {
      return null;
    }
    final lower = cleaned.toLowerCase();
    if (lower.startsWith('same author') || lower.contains('chapters')) {
      return null;
    }
    return cleaned;
  }

  static String? _extractJsonLdAuthor(Map<String, dynamic>? ld) {
    final raw = ld?['author'];
    if (raw is String) return _cleanAuthorName(raw);
    if (raw is Map && raw['name'] is String) {
      return _cleanAuthorName(raw['name'] as String);
    }
    if (raw is List) {
      for (final item in raw) {
        if (item is String) {
          final name = _cleanAuthorName(item);
          if (name != null) return name;
        } else if (item is Map && item['name'] is String) {
          final name = _cleanAuthorName(item['name'] as String);
          if (name != null) return name;
        }
      }
    }
    return null;
  }

  /// Extracts novel title, author, synopsis, and cover URL from raw [html]
  /// before any destructive noise stripping touches `<head>` or JSON-LD.
  ({String title, String author, String synopsis, String? coverUrl})
      extractMetadata(String html, Uri uri) {
    final ld = HtmlUtils.extractJsonLd(html);

    final rawTitle = firstElementText(html, profile.titlePatterns) ??
        HtmlUtils.extractMeta(
          html,
          ['og:title', 'twitter:title', 'og:novel:novel_name', 'og:novel:title'],
        ) ??
        (ld?['name'] is String ? ld!['name'] as String : null);
    final title = rawTitle != null && rawTitle.trim().isNotEmpty
        ? HtmlUtils.cleanTitleSuffix(rawTitle, uri.host)
        : uri.host;

    String? resolvedAuthor = _cleanAuthorName(
      HtmlUtils.extractMeta(
        html,
        ['og:novel:author', 'novel:author', 'books:author'],
      ),
    );
    resolvedAuthor ??= _extractJsonLdAuthor(ld);
    if (resolvedAuthor == null) {
      for (final p in profile.authorPatterns) {
        final frag = HtmlUtils.extractElementInnerHtml(
          html,
          RegExp(p, caseSensitive: false),
        );
        if (frag == null) continue;
        final cleaned = _cleanAuthorName(frag);
        if (cleaned != null) {
          resolvedAuthor = cleaned;
          break;
        }
      }
    }
    resolvedAuthor ??= _cleanAuthorName(
      HtmlUtils.extractMeta(html, ['author', 'article:author']),
    );
    final author = resolvedAuthor ?? metadata.name;

    String? rawSynopsis;
    for (final p in profile.synopsisPatterns) {
      final frag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(p, caseSensitive: false),
      );
      if (frag == null) continue;
      final cleaned = HtmlUtils.extractReadableParagraphs(
        stripProfileNoise(frag),
        minLength: 2,
      ).join('\n\n');
      if (cleaned.isNotEmpty) {
        rawSynopsis = cleaned;
        break;
      }
    }
    final synopsis = rawSynopsis ??
        HtmlUtils.extractMeta(
          html,
          ['og:description', 'description', 'twitter:description'],
        ) ??
        'Imported from ${uri.host}';

    String? coverUrl;
    const coverAttrPatterns = <String>[
      r'''\sdata-src\s*=\s*["']([^"']+)["']''',
      r'''\sdata-lazy-src\s*=\s*["']([^"']+)["']''',
      r'''\ssrc\s*=\s*["']([^"']+)["']''',
    ];
    for (final p in profile.coverPatterns) {
      final frag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(p, caseSensitive: false),
      );
      if (frag == null) continue;
      for (final attrPat in coverAttrPatterns) {
        final img = RegExp(attrPat, caseSensitive: false).firstMatch(frag);
        final resolved = HtmlUtils.resolveUrl(uri, img?.group(1));
        if (resolved != null) {
          coverUrl = resolved;
          break;
        }
      }
      if (coverUrl != null) break;
    }
    coverUrl ??= HtmlUtils.resolveUrl(
      uri,
      HtmlUtils.extractMeta(html, ['og:image', 'twitter:image']),
    );

    return (
      title: title,
      author: author,
      synopsis: synopsis.isEmpty ? 'Imported from $uri' : synopsis,
      coverUrl: coverUrl,
    );
  }

  /// Builds an [ImportResult] for a multi-chapter TOC list.
  ImportResult buildMultiChapterResult({
    required String novelId,
    required Uri uri,
    required DateTime now,
    required ({String title, String author, String synopsis, String? coverUrl})
        meta,
    required List<({String title, String url})> orderedLinks,
  }) =>
      ImportResult(
        novel: Novel(
          id: novelId,
          title: meta.title,
          author: meta.author,
          synopsis: meta.synopsis,
          sourceKind: SourceKind.webNovel,
          sourceFormat: 'WEB',
          sourceUrl: uri.toString(),
          sourceName: metadata.name,
          coverUrl: meta.coverUrl,
          coverColorValue: metadata.badgeColorValue,
          tags: [metadata.name, metadata.family.label],
          status: ReadingStatus.planToRead,
          addedAt: now,
          chapters: [
            for (var i = 0; i < orderedLinks.length; i++)
              Chapter(
                id: '$novelId-ch-$i',
                index: i,
                title: orderedLinks[i].title,
                paragraphs: const [],
                sourceUrl: orderedLinks[i].url,
                isDownloaded: false,
                updatedAt: now,
              ),
          ],
        ),
        warnings: metadata.statusNote != null
            ? [metadata.statusNote!]
            : [
                'Detected ${orderedLinks.length} chapters via ${metadata.name}.',
              ],
      );

  /// Builds an [ImportResult] for a single-chapter page.
  ImportResult buildSingleChapterResult({
    required String novelId,
    required Uri uri,
    required DateTime now,
    required ({String title, String author, String synopsis, String? coverUrl})
        meta,
    required List<String> paragraphs,
  }) =>
      ImportResult(
        novel: Novel(
          id: novelId,
          title: meta.title,
          author: meta.author,
          synopsis: meta.synopsis,
          sourceKind: SourceKind.webNovel,
          sourceFormat: 'WEB',
          sourceUrl: uri.toString(),
          sourceName: metadata.name,
          coverUrl: meta.coverUrl,
          coverColorValue: metadata.badgeColorValue,
          tags: [metadata.name, metadata.family.label],
          status: ReadingStatus.planToRead,
          addedAt: now,
          chapters: [
            Chapter(
              id: '$novelId-ch-0',
              index: 0,
              title: meta.title,
              paragraphs: paragraphs,
              sourceUrl: uri.toString(),
              isDownloaded: true,
              updatedAt: now,
            ),
          ],
        ),
        warnings: metadata.statusNote != null ? [metadata.statusNote!] : const [],
      );

  static bool _isBareContainerPattern(String pattern) {
    final lower = pattern.toLowerCase();
    return !lower.contains('id=') &&
        !lower.contains('class=') &&
        !lower.contains('itemprop=') &&
        !lower.contains('data-');
  }

  List<({String title, String url})> _extractBestTocFromPatterns(
    String tocSafeHtml,
    List<String> patterns,
    Uri uri,
    String selfClean,
    RegExp? hrefRe,
  ) {
    var bestLinks = <({String title, String url})>[];

    for (final p in patterns) {
      final openRe = RegExp(p, caseSensitive: false);
      var checked = 0;
      for (final match in openRe.allMatches(tocSafeHtml)) {
        if (++checked > 12) break;
        final rawFrag = HtmlUtils.extractElementInnerHtml(
          tocSafeHtml.substring(match.start),
          RegExp(p, caseSensitive: false),
        );
        if (rawFrag == null) continue;
        final frag = stripProfileNoise(rawFrag);
        if (!frag.contains('<a')) continue;
        final extracted = HtmlUtils.extractLinks(
          frag,
          uri,
          stripChromeFirst: false,
        );
        final candidate = <({String title, String url})>[];
        final seen = <String>{};
        for (final l in extracted) {
          if (l.label.length < 2 || l.label.length > 180) continue;
          if (l.url == selfClean) continue;
          if (!matchesAdapterDomain(l.url)) continue;
          if (isExcludedChapterLink(l.url, l.label)) continue;
          if (hrefRe != null && !hrefRe.hasMatch(l.url)) continue;
          if (seen.add(l.url)) {
            candidate.add((title: l.label, url: l.url));
          }
        }
        if (candidate.length > bestLinks.length) {
          bestLinks = candidate;
        }
      }
    }

    return bestLinks;
  }

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = '${metadata.id}-${now.microsecondsSinceEpoch}';
    final meta = extractMetadata(html, uri);
    final selfClean = uri.toString().split('#').first;

    final hrefRe = profile.chapterLinkHrefPattern != null
        ? RegExp(profile.chapterLinkHrefPattern!, caseSensitive: false)
        : null;

    // Strip scripts/styles/comments/head once so TOC pattern matching never
    // locks onto tags embedded inside JS strings or comments.
    final tocSafeHtml = html
        .replaceAll(RegExp(r'<!--[\s\S]*?-->'), ' ')
        .replaceAll(
          RegExp(
            r'<(script|style|noscript|svg|iframe|canvas|template|head)[^>]*>[\s\S]*?</\1>',
            caseSensitive: false,
          ),
          ' ',
        );

    final specificPatterns = <String>[];
    final barePatterns = <String>[];
    for (final p in profile.tocContainerPatterns) {
      if (_isBareContainerPattern(p)) {
        barePatterns.add(p);
      } else {
        specificPatterns.add(p);
      }
    }

    var links = _extractBestTocFromPatterns(
      tocSafeHtml,
      specificPatterns,
      uri,
      selfClean,
      hrefRe,
    );
    if (links.length < 2 && barePatterns.isNotEmpty) {
      final bareLinks = _extractBestTocFromPatterns(
        tocSafeHtml,
        barePatterns,
        uri,
        selfClean,
        hrefRe,
      );
      if (bareLinks.length > links.length) {
        links = bareLinks;
      }
    }

    var fromFallback = false;
    if (links.length < 2) {
      final fallback = extractGenericToc(html, uri)
          .where((l) => !isExcludedChapterLink(l.url, l.title))
          .toList();
      if (fallback.length >= 2) {
        links = fallback;
        fromFallback = true;
      }
    }

    if (links.length >= 2) {
      // extractGenericToc already returns chronological order.
      final ordered = fromFallback ? links : orderTocLinks(links);
      return buildMultiChapterResult(
        novelId: novelId,
        uri: uri,
        now: now,
        meta: meta,
        orderedLinks: ordered,
      );
    }

    // Fall back cleanly to single-chapter parsing.
    final body = parseChapterHtml(html, uri);
    if (body.isEmpty) return super.parseNovelHtml(html, uri);
    return buildSingleChapterResult(
      novelId: novelId,
      uri: uri,
      now: now,
      meta: meta,
      paragraphs: body,
    );
  }
}

/// Central registry for all built-in [SourceSiteAdapter]s.
class SourceAdapterRegistry {
  SourceAdapterRegistry({
    List<SourceSiteAdapter>? adapters,
  }) : _adapters = List<SourceSiteAdapter>.from(adapters ?? const []);

  final List<SourceSiteAdapter> _adapters;

  List<SourceSiteAdapter> get allAdapters => List.unmodifiable(_adapters);

  SourceSiteAdapter? findById(String id) {
    for (final a in _adapters) {
      if (a.id == id) return a;
    }
    return null;
  }

  SourceSiteAdapter? findForUri(Uri uri) {
    for (final a in _adapters) {
      if (a.canHandle(uri)) return a;
    }
    return null;
  }

  /// All built-in adapters ordered for [WebNovelImporter], ending with the
  /// generic Readability fallback adapter.
  List<NovelSourceAdapter> allNovelSourceAdapters() => [
        ..._adapters,
        const GenericHtmlSourceAdapter(),
      ];

  String? buildSearchUrlForDomain(String domain, String query) {
    final norm = domain.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    for (final a in _adapters) {
      if (a.metadata.domains.any((d) => adapterHostMatches(norm, d))) {
        return a.metadata.buildSearchUrl(query);
      }
    }
    return null;
  }

  List<SourceDirectoryItem> toSourceDirectoryItems() => [
        for (final a in _adapters)
          if (a.metadata.primaryDomain.isNotEmpty)
            a.metadata.toSourceDirectoryItem(isCustom: a.id == 'demo'),
      ];
}
