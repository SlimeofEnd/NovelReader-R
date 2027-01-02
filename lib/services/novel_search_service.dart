import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/source_item.dart';
import 'html_utils.dart';
import 'adapters/adapter_registry.dart';

class SearchNovelResult {
  const SearchNovelResult({
    required this.title,
    required this.author,
    required this.sourceName,
    required this.pageUrl,
    this.epubUrl,
    this.coverUrl,
    this.synopsis = '',
    this.chapterCount,
    this.language = 'en',
  });

  final String title;
  final String author;
  final String sourceName;
  final String pageUrl;
  final String? epubUrl;
  final String? coverUrl;
  final String synopsis;
  final int? chapterCount;
  final String language;
}

class MultiSearchResponse {
  const MultiSearchResponse({
    required this.results,
    this.sourceErrors = const {},
  });

  final List<SearchNovelResult> results;
  final Map<String, String> sourceErrors;
}

/// Real public multi-source novel search service.
/// Uses official/public APIs (Gutendex for Project Gutenberg, Syosetu Narou API)
/// and clean public HTML search pages (Standard Ebooks, Kakuyomu).
/// Never bypasses logins, paywalls, or anti-bot challenges.
class NovelSearchService {
  NovelSearchService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// Returns a direct search results page URL for any supported source so
  /// users can open it right inside the embedded WebView browser (even for
  /// sites that require JS or block raw HTTP requests).
  static String? buildSourceSearchUrl(SourceDirectoryItem source, String query) {
    final q = Uri.encodeQueryComponent(query.trim());
    if (q.isEmpty) return null;
    final fromAdapter =
        buildDefaultAdapterRegistry().buildSearchUrlForDomain(source.domain, query);
    if (fromAdapter != null) return fromAdapter;
    final host = source.domain.toLowerCase();
    if (host.contains('royalroad.com')) {
      return 'https://www.royalroad.com/fictions/search?title=$q';
    }
    if (host.contains('scribblehub.com')) {
      return 'https://www.scribblehub.com/?s=$q&post_type=fictionposts';
    }
    if (host.contains('archiveofourown.org')) {
      return 'https://archiveofourown.org/works/search?work_search%5Bquery%5D=$q';
    }
    if (host.contains('novelupdates.com')) {
      return 'https://www.novelupdates.com/?s=$q';
    }
    if (host.contains('gutenberg.org')) {
      return 'https://www.gutenberg.org/ebooks/search/?query=$q';
    }
    if (host.contains('standardebooks.org')) {
      return 'https://standardebooks.org/ebooks?query=$q';
    }
    if (host.contains('syosetu.com')) {
      return 'https://yomou.syosetu.com/search.php?word=$q';
    }
    if (host.contains('kakuyomu.jp')) {
      return 'https://kakuyomu.jp/search?q=$q';
    }
    if (host.contains('wikisource.org')) {
      return 'https://en.wikisource.org/w/index.php?search=$q';
    }
    if (host.contains('archive.org')) {
      return 'https://archive.org/search?query=$q+AND+mediatype:texts';
    }
    if (host.contains('manybooks.net')) {
      return 'https://manybooks.net/search-book?search=$q';
    }
    if (host.contains('librivox.org')) {
      return 'https://librivox.org/search?q=$q&search_form=advanced';
    }
    if (source.baseUrl.startsWith('http://') ||
        source.baseUrl.startsWith('https://')) {
      final base = source.baseUrl.replaceAll(RegExp(r'/$'), '');
      return '$base/?s=$q';
    }
    return null;
  }

  Future<MultiSearchResponse> searchAll(String query) async {
    final clean = query.trim();
    if (clean.length < 2) {
      return const MultiSearchResponse(results: []);
    }

    final errors = <String, String>{};
    final buckets = await Future.wait<List<SearchNovelResult>>([
      _guard('Project Gutenberg', () => searchGutendex(clean), errors),
      _guard('Standard Ebooks', () => searchStandardEbooks(clean), errors),
      _guard('Syosetu', () => searchSyosetu(clean), errors),
      _guard('Kakuyomu', () => searchKakuyomu(clean), errors),
    ]);

    // Interleave slightly so English & Japanese results both surface near the top.
    final combined = <SearchNovelResult>[];
    final maxLen = buckets.fold<int>(0, (m, b) => b.length > m ? b.length : m);
    for (var i = 0; i < maxLen; i++) {
      for (final b in buckets) {
        if (i < b.length) combined.add(b[i]);
      }
    }

    return MultiSearchResponse(results: combined, sourceErrors: errors);
  }

  Future<List<SearchNovelResult>> _guard(
    String name,
    Future<List<SearchNovelResult>> Function() fn,
    Map<String, String> errors,
  ) async {
    try {
      return await fn();
    } catch (e) {
      errors[name] = e.toString();
      return const [];
    }
  }

  /// Browses popular Project Gutenberg books (or searches within [language])
  /// via the official public Gutendex JSON API.
  Future<List<SearchNovelResult>> browseGutendex({
    String query = '',
    String language = 'en',
    int limit = 24,
  }) async {
    final params = <String, String>{};
    if (language.trim().isNotEmpty) {
      params['languages'] = language.trim();
    }
    if (query.trim().isNotEmpty) {
      params['search'] = query.trim();
    }
    final uri = Uri.https('gutendex.com', '/books/', params);
    final resp = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 12));
    return _parseGutendexResponse(resp, limit: limit);
  }

  /// Searches Project Gutenberg via the official public Gutendex JSON API.
  Future<List<SearchNovelResult>> searchGutendex(String query) async {
    final uri = Uri.https('gutendex.com', '/books/', {'search': query});
    final resp = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 9));
    return _parseGutendexResponse(resp, limit: 8);
  }

  List<SearchNovelResult> _parseGutendexResponse(
    http.Response resp, {
    required int limit,
  }) {
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes, allowMalformed: true))
        as Map<String, dynamic>;
    final items = (data['results'] as List<dynamic>? ?? []);
    final out = <SearchNovelResult>[];
    for (final raw in items.take(limit)) {
      if (raw is! Map<String, dynamic>) continue;
      final id = raw['id'];
      final title = (raw['title'] as String? ?? '').trim();
      if (id == null || title.isEmpty) continue;
      final authorsRaw = (raw['authors'] as List<dynamic>? ?? []);
      final authorNames = authorsRaw
          .whereType<Map<String, dynamic>>()
          .map((a) => (a['name'] as String? ?? '').trim())
          .where((n) => n.isNotEmpty)
          .toList();
      final formats = (raw['formats'] as Map<String, dynamic>? ?? {});
      final epubUrl = formats['application/epub+zip'] as String?;
      final coverUrl = formats['image/jpeg'] as String?;
      final langs = (raw['languages'] as List<dynamic>? ?? []);
      final summaries = (raw['summaries'] as List<dynamic>? ?? []);
      out.add(
        SearchNovelResult(
          title: title,
          author: authorNames.isNotEmpty
              ? authorNames.join(', ')
              : 'Project Gutenberg',
          sourceName: 'Project Gutenberg',
          pageUrl: 'https://www.gutenberg.org/ebooks/$id',
          epubUrl: epubUrl,
          coverUrl: coverUrl,
          synopsis: summaries.isNotEmpty ? summaries.first.toString() : '',
          language: langs.isNotEmpty ? langs.first.toString() : 'en',
        ),
      );
    }
    return out;
  }

  /// Searches Syosetu via the official public Narou JSON API.
  Future<List<SearchNovelResult>> searchSyosetu(String query) async {
    final uri = Uri.https('api.syosetu.com', '/novelapi/api/', {
      'out': 'json',
      'lim': '8',
      'word': query,
    });
    final resp = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 9));
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final decoded =
        jsonDecode(utf8.decode(resp.bodyBytes, allowMalformed: true))
            as List<dynamic>;
    final out = <SearchNovelResult>[];
    for (final raw in decoded) {
      if (raw is! Map<String, dynamic>) continue;
      final ncode = (raw['ncode'] as String? ?? '').trim();
      final title = (raw['title'] as String? ?? '').trim();
      if (ncode.isEmpty || title.isEmpty) continue;
      out.add(
        SearchNovelResult(
          title: title,
          author: (raw['writer'] as String? ?? 'Syosetu').trim(),
          sourceName: 'Syosetu',
          pageUrl: 'https://ncode.syosetu.com/${ncode.toLowerCase()}/',
          synopsis: (raw['story'] as String? ?? '').trim(),
          chapterCount: (raw['general_all_no'] as num?)?.toInt(),
          language: 'ja',
        ),
      );
    }
    return out;
  }

  /// Searches Standard Ebooks public catalog HTML.
  Future<List<SearchNovelResult>> searchStandardEbooks(String query) async {
    final uri = Uri.https('standardebooks.org', '/ebooks', {'query': query});
    final resp = await _client
        .get(uri, headers: HtmlUtils.defaultHeaders)
        .timeout(const Duration(seconds: 9));
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final html = HtmlUtils.decodeResponseBody(resp);
    return parseStandardEbooksSearchHtml(html);
  }

  static List<SearchNovelResult> parseStandardEbooksSearchHtml(String html) {
    final out = <SearchNovelResult>[];
    final seen = <String>{};
    for (final m in RegExp(
      r'''<li\b[^>]*typeof=["']schema:Book["'][^>]*>([\s\S]*?)</li>''',
      caseSensitive: false,
    ).allMatches(html)) {
      final block = m.group(1) ?? '';
      final href = RegExp(
        r'''href=["'](/ebooks/[^"?#]+/[^"?#]+)["']''',
        caseSensitive: false,
      ).firstMatch(block)?.group(1);
      if (href == null || !seen.add(href)) continue;

      final titleRaw = RegExp(
        r'''property=["']schema:name["'][^>]*>([\s\S]*?)</''',
        caseSensitive: false,
      ).firstMatch(block)?.group(1);
      final title = titleRaw != null
          ? HtmlUtils.cleanText(titleRaw)
          : href.split('/').last.replaceAll('-', ' ');
      final authorRaw = RegExp(
        r'''property=["']schema:author["'][\s\S]*?property=["']schema:name["'][^>]*>([\s\S]*?)</''',
        caseSensitive: false,
      ).firstMatch(block)?.group(1);
      final imgSrc = RegExp(
        r'''<img[^>]+src=["']([^"']+)["']''',
        caseSensitive: false,
      ).firstMatch(block)?.group(1);
      final coverUrl =
          HtmlUtils.resolveUrl(Uri.parse('https://standardebooks.org'), imgSrc);

      out.add(
        SearchNovelResult(
          title: title,
          author: authorRaw != null
              ? HtmlUtils.cleanText(authorRaw)
              : 'Standard Ebooks',
          sourceName: 'Standard Ebooks',
          pageUrl: 'https://standardebooks.org$href',
          coverUrl: coverUrl,
        ),
      );
      if (out.length >= 8) break;
    }

    // Fallback simple anchor scan if schema:Book markup changes.
    if (out.isEmpty) {
      for (final m in RegExp(
        r'''href=["'](/ebooks/[^"?#]+/[^"?#]+)["'][^>]*>([\s\S]*?)</a>''',
        caseSensitive: false,
      ).allMatches(html)) {
        final href = m.group(1)!;
        if (href.contains('/downloads') || !seen.add(href)) continue;
        final label = HtmlUtils.cleanText(m.group(2) ?? '');
        if (label.length < 2) continue;
        out.add(
          SearchNovelResult(
            title: label,
            author: 'Standard Ebooks',
            sourceName: 'Standard Ebooks',
            pageUrl: 'https://standardebooks.org$href',
          ),
        );
        if (out.length >= 8) break;
      }
    }
    return out;
  }

  /// Searches Kakuyomu public search HTML.
  Future<List<SearchNovelResult>> searchKakuyomu(String query) async {
    final uri = Uri.https('kakuyomu.jp', '/search', {'q': query});
    final resp = await _client
        .get(uri, headers: HtmlUtils.defaultHeaders)
        .timeout(const Duration(seconds: 9));
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final html = HtmlUtils.decodeResponseBody(resp);
    return parseKakuyomuSearchHtml(html);
  }

  static List<SearchNovelResult> parseKakuyomuSearchHtml(String html) {
    final out = <SearchNovelResult>[];
    final seen = <String>{};
    for (final m in RegExp(
      r'''<a[^>]+href=["'](/works/\d+)["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).allMatches(html)) {
      final href = m.group(1)!;
      final label = HtmlUtils.cleanText(m.group(2) ?? '');
      if (label.length < 2 || !seen.add(href)) continue;
      out.add(
        SearchNovelResult(
          title: label,
          author: 'Kakuyomu',
          sourceName: 'Kakuyomu',
          pageUrl: 'https://kakuyomu.jp$href',
          language: 'ja',
        ),
      );
      if (out.length >= 8) break;
    }
    return out;
  }
}
