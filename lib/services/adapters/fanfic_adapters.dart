import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/novel.dart';
import '../html_utils.dart';
import '../web_novel_importer.dart';

/// Shared helper to check if [host] matches [domain] (exact or subdomain).
bool _hostMatches(String host, String domain) {
  final h = host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  final d = domain.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  if (h.isEmpty || d.isEmpty) return false;
  return h == d || h.endsWith('.$d');
}

/// Clean-room OTW-Archive adapter supporting Archive of Our Own and its
/// compatible public archives (`squidgeworld.org`, `adastrafanfic.com`,
/// `cfaarchive.org`, `superlove.sayitditto.net`).
class OtwArchiveAdapter extends GenericHtmlSourceAdapter {
  const OtwArchiveAdapter();

  static const List<String> supportedDomains = [
    'archiveofourown.org',
    'squidgeworld.org',
    'adastrafanfic.com',
    'cfaarchive.org',
    'superlove.sayitditto.net',
  ];

  static const Duration _ao3Timeout = Duration(seconds: 25);

  @override
  String get id => 'otw-archive';

  @override
  String get name => 'OTW Archive';

  @override
  bool canHandle(Uri uri) =>
      supportedDomains.any((d) => _hostMatches(uri.host, d));

  String _sourceLabel(Uri uri) {
    final h = uri.host.toLowerCase();
    if (h.contains('archiveofourown.org')) return 'Archive of Our Own';
    if (h.contains('squidgeworld.org')) return 'SquidgeWorld';
    if (h.contains('adastrafanfic.com')) return 'Ad Astra';
    if (h.contains('cfaarchive.org')) return 'CFA Archive';
    if (h.contains('superlove.sayitditto.net')) return 'Superlove';
    return uri.host;
  }

  /// Appends AO3's standard public `view_adult=true` query parameter on
  /// `/works/...` URLs so works with a soft content-warning notice load
  /// directly instead of stopping on the "Proceed" interstitial page.
  /// Never bypasses logins, archive locks, or anti-bot challenges.
  static Uri withViewAdult(Uri uri) {
    if (!uri.path.contains('/works/')) return uri;
    if (uri.queryParameters['view_adult'] == 'true') return uri;
    final params = Map<String, String>.from(uri.queryParameters);
    params['view_adult'] = 'true';
    return uri.replace(queryParameters: params).removeFragment();
  }

  static Future<String> _getOtwHtml(Uri uri, http.Client client) async {
    final target = withViewAdult(uri);
    for (var attempt = 0; attempt < 2; attempt++) {
      final response = await client
          .get(target, headers: HtmlUtils.defaultHeaders)
          .timeout(_ao3Timeout);
      final body = HtmlUtils.decodeResponseBody(response);
      if (HtmlUtils.looksLikeChallengePage(response.statusCode, body)) {
        throw ImportException(
          '${uri.host} returned a bot-protection / challenge page (HTTP ${response.statusCode}). '
          'NovelReader-R never bypasses anti-bot gates; try another public source or import an EPUB/HTML copy.',
        );
      }
      if (response.statusCode == 429) {
        if (attempt == 0) {
          final retryAfter =
              int.tryParse(response.headers['retry-after'] ?? '') ?? 3;
          await Future<void>.delayed(
            Duration(seconds: retryAfter.clamp(1, 5)),
          );
          continue;
        }
        throw ImportException(
          '${uri.host} is rate-limiting requests (HTTP 429). Wait a few moments and try again.',
        );
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw ImportException(
          '${uri.host} restricted access (HTTP ${response.statusCode}). Only publicly accessible works can be imported.',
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
          'NovelReader-R cannot decode it accurately without mojibake; try importing a UTF-8/EPUB copy.',
        );
      }
      final lower = body.toLowerCase();
      if (lower.contains('only available to registered users of the archive')) {
        throw ImportException(
          'This work on ${uri.host} is archive-locked (registered users only). Sign in via the in-app browser or import an exported copy.',
        );
      }
      return body;
    }
    throw ImportException('Could not fetch page from ${uri.host}.');
  }

  @override
  Future<ImportResult> fetchNovel(Uri uri, http.Client client) async {
    final target = withViewAdult(uri);
    final html = await _getOtwHtml(target, client);
    var result = parseNovelHtml(html, target);

    // If a multi-chapter work page lacked <select id="selected_id">, pull the
    // dedicated `/works/<id>/navigate` chapter index as a fallback.
    final workIdMatch = RegExp(r'/works/(\d+)').firstMatch(target.path);
    final expectedTotal = _extractExpectedChapterCount(html);
    if (workIdMatch != null &&
        expectedTotal > 1 &&
        result.novel.chapters.length < 2) {
      final workId = workIdMatch.group(1)!;
      final navUri = Uri(
        scheme: target.scheme,
        host: target.host,
        port: target.hasPort ? target.port : null,
        path: '/works/$workId/navigate',
      );
      try {
        final navHtml = await _getOtwHtml(navUri, client);
        final navChapters = _parseNavigateChapters(
          navHtml,
          target,
          workId,
          result.novel.id,
          result.novel.addedAt ?? DateTime.now(),
        );
        if (navChapters.length >= 2) {
          result = ImportResult(
            novel: result.novel.copyWith(chapters: navChapters),
            warnings: result.warnings,
          );
        }
      } catch (_) {
        // Keep parsed single-page result if /navigate is temporarily unavailable.
      }
    }

    return result;
  }

  @override
  Future<Chapter> fetchChapter(Chapter chapter, http.Client client) async {
    final rawUrl = chapter.sourceUrl;
    if (rawUrl == null ||
        (!rawUrl.startsWith('http://') && !rawUrl.startsWith('https://'))) {
      return chapter;
    }
    final uri = withViewAdult(Uri.parse(rawUrl));
    final html = await _getOtwHtml(uri, client);
    final paragraphs = parseChapterHtml(html, uri);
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

  static int _extractExpectedChapterCount(String html) {
    final ddMatch = RegExp(
      r'''<dd[^>]+class=["'][^"']*\bchapters\b[^"']*["'][^>]*>([\s\S]*?)</dd>''',
      caseSensitive: false,
    ).firstMatch(html);
    if (ddMatch == null) return 0;
    final raw = HtmlUtils.cleanText(ddMatch.group(1) ?? '');
    final countMatch = RegExp(r'^(\d+)\s*/').firstMatch(raw);
    return countMatch != null ? (int.tryParse(countMatch.group(1)!) ?? 0) : 0;
  }

  static List<Chapter> _parseNavigateChapters(
    String html,
    Uri baseUri,
    String workId,
    String novelId,
    DateTime now,
  ) {
    final baseOrigin = '${baseUri.scheme}://${baseUri.host}';
    final chapters = <Chapter>[];
    final seen = <String>{};
    final re = RegExp(
      r'''<a[^>]+href=["'](?:/collections/[^/"']+)?/works/''' +
          RegExp.escape(workId) +
          r'''/chapters/(\d+)[^"']*["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    );
    for (final m in re.allMatches(html)) {
      final chapId = m.group(1)!;
      if (!seen.add(chapId)) continue;
      final chTitle = HtmlUtils.cleanText(m.group(2) ?? '');
      chapters.add(
        Chapter(
          id: '$novelId-ch-${chapters.length}',
          index: chapters.length,
          title: chTitle.isEmpty ? 'Chapter ${chapters.length + 1}' : chTitle,
          paragraphs: const [],
          sourceUrl: '$baseOrigin/works/$workId/chapters/$chapId?view_adult=true',
          isDownloaded: false,
          updatedAt: now,
        ),
      );
    }
    return chapters;
  }

  static List<String> _stripLandmarkAndNotes(String raw) {
    return HtmlUtils.extractReadableParagraphs(raw, minLength: 1).where((p) {
      final lower = p.toLowerCase();
      return lower != 'chapter text' &&
          lower != 'work text:' &&
          lower != 'work text' &&
          lower != 'chapter text:';
    }).toList();
  }

  static String? _extractUserstuffFromScope(String scope) {
    // Strip chapter/work author notes using balanced tag removal so nested
    // divs inside notes never leak or truncate chapter prose.
    var withoutNotes = HtmlUtils.removeElementsMatching(
      scope,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\bend\s+notes\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    withoutNotes = HtmlUtils.removeElementsMatching(
      withoutNotes,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\bnotes\s+module\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    withoutNotes = withoutNotes.replaceAll(
      RegExp(
        r'''<h3[^>]+class=["'][^"']*\blandmark\b[^"']*["'][^>]*>[\s\S]*?</h3>''',
        caseSensitive: false,
      ),
      ' ',
    );

    final articleUserstuff = HtmlUtils.extractElementInnerHtml(
          withoutNotes,
          RegExp(
            r'''<div[^>]+class=["'][^"']*\buserstuff\b[^"']*["'][^>]+role=["']article["'][^>]*>''',
            caseSensitive: false,
          ),
        ) ??
        HtmlUtils.extractElementInnerHtml(
          withoutNotes,
          RegExp(
            r'''<div[^>]+role=["']article["'][^>]+class=["'][^"']*\buserstuff\b[^"']*["'][^>]*>''',
            caseSensitive: false,
          ),
        );
    return articleUserstuff ??
        HtmlUtils.extractElementInnerHtml(
          withoutNotes,
          RegExp(
            r'''<div[^>]+class=["'][^"']*\buserstuff\b[^"']*["'][^>]*>''',
            caseSensitive: false,
          ),
        );
  }

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = 'otw-${now.microsecondsSinceEpoch}';
    final sourceLabel = _sourceLabel(uri);

    final titleMatch = RegExp(
      r'''<h2[^>]+class=["'][^"']*\btitle\b[^"']*["'][^>]*>([\s\S]*?)</h2>''',
      caseSensitive: false,
    ).firstMatch(html);
    final rawTitle = titleMatch != null
        ? HtmlUtils.cleanText(titleMatch.group(1) ?? '')
        : (HtmlUtils.extractMeta(html, ['og:title']) ?? uri.host);
    final title = HtmlUtils.cleanTitleSuffix(rawTitle, uri.host);

    final authorMatches = RegExp(
      r'''<a[^>]+rel=["']author["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    )
        .allMatches(html)
        .map((m) => HtmlUtils.cleanText(m.group(1) ?? ''))
        .where((a) => a.isNotEmpty)
        .toSet()
        .toList();
    final author = authorMatches.isNotEmpty ? authorMatches.join(', ') : 'Anonymous';

    final summaryFrag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\bsummary\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    final synopsis = summaryFrag != null
        ? HtmlUtils.extractReadableParagraphs(summaryFrag, minLength: 2)
            .where((p) => p.toLowerCase() != 'summary:' && p.toLowerCase() != 'summary')
            .join('\n\n')
        : (HtmlUtils.extractMeta(html, ['og:description', 'description']) ?? '');

    final tags = <String>{sourceLabel};
    for (final m in RegExp(
      r'''<a[^>]+class=["'][^"']*\btag\b[^"']*["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).allMatches(html)) {
      final tag = HtmlUtils.cleanText(m.group(1) ?? '');
      if (tag.isNotEmpty) tags.add(tag);
      if (tags.length >= 6) break;
    }

    // Preserve the actual archive host & support /collections/<c>/works/<id>.
    final workIdMatch = RegExp(r'/works/(\d+)').firstMatch(uri.path);
    final baseOrigin = '${uri.scheme}://${uri.host}';
    final chapters = <Chapter>[];

    // 1. Check for Entire Work view (`?view_full_work=true`) with multiple
    // `<div class="chapter" id="chapter-N">` sections already in the DOM.
    final chaptersBlock = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(r'''<div[^>]+id=["']chapters["'][^>]*>''', caseSensitive: false),
    );
    if (chaptersBlock != null) {
      final chOpenRe = RegExp(
        r'''<div[^>]+(?:class=["'][^"']*\bchapter\b[^"']*["'][^>]+id=["']chapter-(\d+)["']|id=["']chapter-(\d+)["'][^>]+class=["'][^"']*\bchapter\b[^"']*["'])[^>]*>''',
        caseSensitive: false,
      );
      final chMatches = chOpenRe.allMatches(chaptersBlock).toList();
      if (chMatches.length >= 2) {
        for (var i = 0; i < chMatches.length; i++) {
          final sliceStart = chMatches[i].start;
          final sliceEnd =
              i + 1 < chMatches.length ? chMatches[i + 1].start : chaptersBlock.length;
          final slice = chaptersBlock.substring(sliceStart, sliceEnd);
          final chHeading = RegExp(
            r'''<h3[^>]+class=["'][^"']*\btitle\b[^"']*["'][^>]*>([\s\S]*?)</h3>''',
            caseSensitive: false,
          ).firstMatch(slice);
          final chLink = chHeading != null
              ? RegExp(r'''href=["']([^"']+)["']''', caseSensitive: false)
                  .firstMatch(chHeading.group(1) ?? '')
              : null;
          final chTitle = chHeading != null
              ? HtmlUtils.cleanInlineText(chHeading.group(1) ?? '')
              : 'Chapter ${i + 1}';
          final frag = _extractUserstuffFromScope(slice);
          final paras = frag != null ? _stripLandmarkAndNotes(frag) : const <String>[];
          final rawHref = chLink?.group(1);
          final chUrl = rawHref != null
              ? (HtmlUtils.resolveUrl(uri, rawHref) ?? uri.toString())
              : uri.toString();
          chapters.add(
            Chapter(
              id: '$novelId-ch-${chapters.length}',
              index: chapters.length,
              title: chTitle.isEmpty ? 'Chapter ${chapters.length + 1}' : chTitle,
              paragraphs: paras,
              sourceUrl: withViewAdult(Uri.parse(chUrl)).toString(),
              isDownloaded: paras.isNotEmpty,
              updatedAt: now,
            ),
          );
        }
      }
    }

    // 2. Standard multi-chapter dropdown (`<select id="selected_id">`).
    if (chapters.isEmpty && workIdMatch != null) {
      final workId = workIdMatch.group(1)!;
      final selectFrag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(
          r'''<select[^>]+id=["']selected_id["'][^>]*>''',
          caseSensitive: false,
        ),
      );
      if (selectFrag != null) {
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
              sourceUrl:
                  '$baseOrigin/works/$workId/chapters/$chapId?view_adult=true',
              isDownloaded: false,
              updatedAt: now,
            ),
          );
        }
      }
      // 3. Fallback: `/navigate` page passed directly.
      if (chapters.isEmpty && uri.path.endsWith('/navigate')) {
        chapters.addAll(
          _parseNavigateChapters(html, uri, workId, novelId, now),
        );
      }
    }

    // 4. Single-chapter work (or downloaded HTML work export).
    if (chapters.isEmpty) {
      final body = parseChapterHtml(html, uri);
      if (body.isEmpty) return super.parseNovelHtml(html, uri);
      chapters.add(
        Chapter(
          id: '$novelId-ch-0',
          index: 0,
          title: title,
          paragraphs: body,
          sourceUrl: withViewAdult(uri).toString(),
          isDownloaded: true,
          updatedAt: now,
        ),
      );
    }

    final canonicalWorkUrl = workIdMatch != null
        ? '$baseOrigin/works/${workIdMatch.group(1)}?view_adult=true'
        : withViewAdult(uri).toString();

    return ImportResult(
      novel: Novel(
        id: novelId,
        title: title,
        author: author,
        synopsis: synopsis.isEmpty ? 'Imported from $uri' : synopsis,
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: canonicalWorkUrl,
        sourceName: sourceLabel,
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
    // Only fall back to scanning outside div#chapters if div#chapters is absent
    // (avoids grabbing Summary or Author Notes blockquotes as chapter text).
    if (chaptersBlock != null) {
      final frag = _extractUserstuffFromScope(chaptersBlock);
      if (frag != null) {
        final paras = _stripLandmarkAndNotes(frag);
        if (paras.isNotEmpty) return paras;
      }
      final direct = _stripLandmarkAndNotes(chaptersBlock);
      if (direct.isNotEmpty) return direct;
    }

    final frag = _extractUserstuffFromScope(html);
    if (frag != null) {
      final paras = _stripLandmarkAndNotes(frag);
      if (paras.isNotEmpty) return paras;
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Clean-room XenForo forum threadmarks adapter (`spacebattles.com`,
/// `sufficientvelocity.com`, `questionablequesting.com`, `alternatehistory.com`,
/// `althistory.com`, `the-sietch.com`). Preserves `#post-<id>` fragments so
/// individual threadmark posts are extracted cleanly instead of comments.
class XenForoAdapter extends GenericHtmlSourceAdapter {
  const XenForoAdapter();

  static const List<String> supportedDomains = [
    'forums.spacebattles.com',
    'forums.sufficientvelocity.com',
    'forum.questionablequesting.com',
    'alternatehistory.com',
    'althistory.com',
    'the-sietch.com',
  ];

  @override
  String get id => 'xenforo';

  @override
  String get name => 'XenForo Threadmarks';

  @override
  bool canHandle(Uri uri) =>
      supportedDomains.any((d) => _hostMatches(uri.host, d));

  String _forumName(Uri uri) {
    final h = uri.host.toLowerCase();
    if (h.contains('spacebattles')) return 'SpaceBattles';
    if (h.contains('sufficientvelocity')) return 'Sufficient Velocity';
    if (h.contains('questionablequesting')) return 'Questionable Questing';
    if (h.contains('alternatehistory') || h.contains('althistory')) {
      return 'Alternate History';
    }
    if (h.contains('the-sietch')) return 'The Sietch';
    return uri.host;
  }

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = 'xf-${now.microsecondsSinceEpoch}';
    final forum = _forumName(uri);

    final h1 = RegExp(
      r'''<h1[^>]+class=["'][^"']*p-title-value[^"']*["'][^>]*>([\s\S]*?)</h1>''',
      caseSensitive: false,
    ).firstMatch(html);
    final title = h1 != null
        ? HtmlUtils.cleanText(h1.group(1) ?? '')
        : HtmlUtils.cleanTitleSuffix(
            HtmlUtils.extractMeta(html, ['og:title']) ?? uri.host,
            uri.host,
          );

    final authorMatch = RegExp(
      r'''class=["'][^"']*\busername\b[^"']*["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).firstMatch(html);
    final author = authorMatch != null
        ? HtmlUtils.cleanText(authorMatch.group(1) ?? '')
        : forum;

    final chapters = <Chapter>[];
    final seen = <String>{};
    // Match XenForo threadmark list links (both /post-123 and /posts/123 or #post-123).
    final tmCandidate = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\bstructItemContainer\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    final tmScope = (tmCandidate != null &&
            RegExp(r'(?:/post-\d+|/posts/\d+|#post-\d+)', caseSensitive: false)
                .hasMatch(tmCandidate))
        ? tmCandidate
        : html;
    final linkRe = RegExp(
      r'''<a[^>]+href=["']([^"']*(?:/post-\d+|/posts/\d+|#post-\d+)[^"']*)["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    );
    for (final m in linkRe.allMatches(tmScope)) {
      final rawHref = m.group(1) ?? '';
      // Skip reply/latest/author-only links with no chapter label.
      final label = HtmlUtils.cleanText(m.group(2) ?? '');
      if (label.length < 2 || label.length > 160) continue;
      if (label.toLowerCase().startsWith('by ') || label.startsWith('#')) {
        continue;
      }
      final resolved = HtmlUtils.resolveUrl(
        uri,
        rawHref,
        preserveFragment: true,
      );
      if (resolved == null || !seen.add(resolved)) continue;
      chapters.add(
        Chapter(
          id: '$novelId-ch-${chapters.length}',
          index: chapters.length,
          title: label,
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
        title: title.isEmpty ? forum : title,
        author: author.isEmpty ? forum : author,
        synopsis:
            HtmlUtils.extractMeta(html, ['og:description', 'description']) ??
                'Threadmarks imported from $forum ($uri)',
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: uri.toString(),
        sourceName: forum,
        coverColorValue: 0xFF3A445D,
        tags: [forum, 'Web Novel'],
        status: ReadingStatus.planToRead,
        addedAt: now,
        chapters: chapters,
      ),
    );
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    // Identify specific post ID from #post-12345, /post-12345, or /posts/12345/.
    final postId = RegExp(r'post-(\d+)').firstMatch(uri.fragment)?.group(1) ??
        RegExp(r'/post-(\d+)').firstMatch(uri.path)?.group(1) ??
        RegExp(r'/posts/(\d+)').firstMatch(uri.path)?.group(1);

    String? postScope;
    if (postId != null) {
      postScope = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(
          '<(?:article|li)[^>]+(?:id=["\'](?:js-)?post-$postId["\']|data-content=["\']post-$postId["\'])[^>]*>',
          caseSensitive: false,
        ),
      );
    }
    final target = postScope ?? html;
    final bb = HtmlUtils.extractElementInnerHtml(
      target,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\bbbWrapper\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    if (bb != null) {
      final paras = HtmlUtils.extractReadableParagraphs(bb, minLength: 1);
      if (paras.isNotEmpty) return paras;
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Clean-room adapter for eFiction archives (`viewstory.php?sid=<id>`),
/// covering dozens of general-audience sites from the public FanFicFare list.
class EFictionAdapter extends GenericHtmlSourceAdapter {
  const EFictionAdapter();

  static const List<String> supportedDomains = [
    'archive.fanfictalk.com',
    'ashwinder.sycophanthex.com',
    'chaos.sycophanthex.com',
    'chosentwofanfic.com',
    'dracoandginny.com',
    'efpfanfic.net',
    'imagine.e-fic.com',
    'ksarchive.com',
    'libraryofmoria.com',
    'lumos.sycophanthex.com',
    'mtt.just-once.net',
    'mugglenetfanfiction.com',
    'naiceanilme.net',
    'narutofic.org',
    'ncisfiction.com',
    'ninelivesarchive.com',
    'occlumency.sycophanthex.com',
    'potionsandsnitches.org',
    'pretendercentre.com',
    'samandjack.net',
    'sheppardweir.com',
    'siye.co.uk',
    'spikeluver.com',
    'starslibrary.net',
    'thedelphicexpanse.com',
    'thehookupzone.net',
    'themasque.net',
    'twilighted.net',
    'valentchamber.com',
    'voracity2.e-fic.com',
    'walkingtheplank.org',
    'whofic.com',
    'wolverineandrogue.com',
  ];

  @override
  String get id => 'efiction';

  @override
  String get name => 'eFiction Archive';

  @override
  bool canHandle(Uri uri) =>
      supportedDomains.any((d) => _hostMatches(uri.host, d)) ||
      uri.path.toLowerCase().endsWith('/viewstory.php');

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = 'ef-${now.microsecondsSinceEpoch}';
    final sid = uri.queryParameters['sid'];
    final sourceName = uri.host.replaceFirst(RegExp(r'^www\.'), '');

    final rawTitle = HtmlUtils.extractMeta(html, ['og:title']) ??
        HtmlUtils.cleanText(
          RegExp(r'<div[^>]+id=["\x27]pagetitle["\x27][^>]*>([\s\S]*?)</div>',
                  caseSensitive: false)
              .firstMatch(html)
              ?.group(1) ??
              '',
        );
    final title = HtmlUtils.cleanTitleSuffix(
      rawTitle.isNotEmpty ? rawTitle : uri.host,
      uri.host,
    );

    final chapters = <Chapter>[];
    final seen = <String>{};

    // 1. Classic eFiction chapter jump dropdown (<select name="chapter">).
    final selectFrag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(r'''<select[^>]+name=["']chapter["'][^>]*>''',
          caseSensitive: false),
    );
    if (selectFrag != null && sid != null) {
      final base = uri.replace(queryParameters: {'sid': sid}).removeFragment();
      for (final m in RegExp(
        r'''<option[^>]+value=["'](\d+)["'][^>]*>([\s\S]*?)</option>''',
        caseSensitive: false,
      ).allMatches(selectFrag)) {
        final chNum = m.group(1)!;
        final chTitle = HtmlUtils.cleanText(m.group(2) ?? '');
        final url = base
            .replace(queryParameters: {'sid': sid, 'chapter': chNum})
            .toString();
        if (!seen.add(url)) continue;
        chapters.add(
          Chapter(
            id: '$novelId-ch-${chapters.length}',
            index: chapters.length,
            title: chTitle.isEmpty ? 'Chapter $chNum' : chTitle,
            paragraphs: const [],
            sourceUrl: url,
            isDownloaded: false,
            updatedAt: now,
          ),
        );
      }
    }

    // 2. Fallback: viewstory.php?sid=...&chapter=... links.
    if (chapters.isEmpty) {
      final navLabelRe = RegExp(
        r'^(?:<<|>>|<|>|prev|previous|next|printable|print|index|reviews?)$',
        caseSensitive: false,
      );
      for (final link in HtmlUtils.extractLinks(html, uri)) {
        final u = Uri.tryParse(link.url);
        if (u == null || !u.queryParameters.containsKey('chapter')) continue;
        if (sid != null && u.queryParameters['sid'] != sid) continue;
        if (navLabelRe.hasMatch(link.label.trim())) continue;
        if (!seen.add(link.url)) continue;
        chapters.add(
          Chapter(
            id: '$novelId-ch-${chapters.length}',
            index: chapters.length,
            title: link.label,
            paragraphs: const [],
            sourceUrl: link.url,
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
        title: title,
        author: HtmlUtils.extractMeta(html, ['author']) ?? sourceName,
        synopsis:
            HtmlUtils.extractMeta(html, ['og:description', 'description']) ??
                'Imported from $uri',
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: uri.toString(),
        sourceName: sourceName,
        coverColorValue: 0xFF4A3F35,
        tags: ['Fanfiction', 'Web Novel'],
        status: ReadingStatus.planToRead,
        addedAt: now,
        chapters: chapters,
      ),
    );
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    for (final p in const [
      r'''<div[^>]+id=["']story["'][^>]*>''',
      r'''<div[^>]+id=["']storytext["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bstorytext\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bchapter\b[^"']*["'][^>]*>''',
    ]) {
      final frag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(p, caseSensitive: false),
      );
      if (frag != null) {
        final paras = HtmlUtils.extractReadableParagraphs(
          frag,
          minLength: 1,
          stripForms: false,
        );
        if (paras.isNotEmpty) return paras;
      }
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Clean-room adapter for FanFiction.Net & FictionPress (`/s/<id>/<chapter>/`).
/// Note: these sites frequently enable bot-protection; NovelReader-R never
/// bypasses Cloudflare and relies on public HTML or manual browser viewing.
class FanFictionNetAdapter extends GenericHtmlSourceAdapter {
  const FanFictionNetAdapter();

  @override
  String get id => 'ffn';

  @override
  String get name => 'FanFiction.Net / FictionPress';

  @override
  bool canHandle(Uri uri) =>
      _hostMatches(uri.host, 'fanfiction.net') ||
      _hostMatches(uri.host, 'fictionpress.com');

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = 'ffn-${now.microsecondsSinceEpoch}';
    final isFp = _hostMatches(uri.host, 'fictionpress.com');
    final sourceLabel = isFp ? 'FictionPress' : 'FanFiction.Net';
    final storyMatch = RegExp(r'/s/(\d+)').firstMatch(uri.path);

    final title = HtmlUtils.cleanTitleSuffix(
      HtmlUtils.extractMeta(html, ['og:title']) ?? sourceLabel,
      uri.host,
    );
    final chapters = <Chapter>[];
    final seenNums = <String>{};
    if (storyMatch != null) {
      final storyId = storyMatch.group(1)!;
      final selectFrag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(r'''<select[^>]+id=["']chap_select["'][^>]*>''',
            caseSensitive: false),
      );
      if (selectFrag != null) {
        final origin = isFp
            ? 'https://www.fictionpress.com'
            : 'https://www.fanfiction.net';
        for (final m in RegExp(
          r'''<option[^>]+value=["'](\d+)["'][^>]*>([\s\S]*?)</option>''',
          caseSensitive: false,
        ).allMatches(selectFrag)) {
          final numStr = m.group(1)!;
          if (!seenNums.add(numStr)) continue;
          final chTitle = HtmlUtils.cleanText(m.group(2) ?? '');
          chapters.add(
            Chapter(
              id: '$novelId-ch-${chapters.length}',
              index: chapters.length,
              title: chTitle.isEmpty ? 'Chapter $numStr' : chTitle,
              paragraphs: const [],
              sourceUrl: '$origin/s/$storyId/$numStr/',
              isDownloaded: false,
              updatedAt: now,
            ),
          );
        }
      }
    }

    final profileTop = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(r'''<div[^>]+id=["']profile_top["'][^>]*>''', caseSensitive: false),
    );
    final profileAuthorMatch = profileTop != null
        ? RegExp(
            r'''<a[^>]+href=["']/u/\d+/[^"']*["'][^>]*>([\s\S]*?)</a>''',
            caseSensitive: false,
          ).firstMatch(profileTop)
        : null;
    final profileAuthor = profileAuthorMatch != null
        ? HtmlUtils.cleanText(profileAuthorMatch.group(1) ?? '')
        : '';
    final author = HtmlUtils.extractMeta(html, ['author']) ??
        (profileAuthor.isNotEmpty ? profileAuthor : sourceLabel);

    if (chapters.isEmpty) return super.parseNovelHtml(html, uri);
    return ImportResult(
      novel: Novel(
        id: novelId,
        title: title,
        author: author,
        synopsis:
            HtmlUtils.extractMeta(html, ['og:description', 'description']) ??
                'Imported from $sourceLabel',
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: uri.toString(),
        sourceName: sourceLabel,
        coverColorValue: 0xFF2B4C59,
        tags: [sourceLabel, 'Web Novel'],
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
          RegExp(r'''<div[^>]+id=["']storytext["'][^>]*>''',
              caseSensitive: false),
        ) ??
        HtmlUtils.extractElementInnerHtml(
          html,
          RegExp(r'''<div[^>]+class=["'][^"']*\bstorytext\b[^"']*["'][^>]*>''',
              caseSensitive: false),
        );
    if (frag != null) {
      final paras = HtmlUtils.extractReadableParagraphs(frag, minLength: 1);
      if (paras.isNotEmpty) return paras;
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Clean-room adapter for FIMFiction (`fimfiction.net`).
class FimFictionAdapter extends GenericHtmlSourceAdapter {
  const FimFictionAdapter();

  @override
  String get id => 'fimfiction';

  @override
  String get name => 'FIMFiction';

  @override
  bool canHandle(Uri uri) => _hostMatches(uri.host, 'fimfiction.net');

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    for (final p in const [
      r'''<div[^>]+id=["']chapter-container["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bchapter-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bbbcode\b[^"']*["'][^>]*>''',
    ]) {
      final frag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(p, caseSensitive: false),
      );
      if (frag != null) {
        final paras = HtmlUtils.extractReadableParagraphs(frag, minLength: 1);
        if (paras.isNotEmpty) return paras;
      }
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Clean-room adapter for Wattpad (`wattpad.com`).
class WattpadAdapter extends GenericHtmlSourceAdapter {
  const WattpadAdapter();

  @override
  String get id => 'wattpad';

  @override
  String get name => 'Wattpad';

  @override
  bool canHandle(Uri uri) => _hostMatches(uri.host, 'wattpad.com');

  static String? _extractBalancedBracketBlock(
    String source,
    int openIndex,
    String openChar,
    String closeChar,
  ) {
    if (openIndex < 0 || openIndex >= source.length) return null;
    if (source[openIndex] != openChar) return null;
    var depth = 0;
    var inString = false;
    var escaped = false;
    for (var i = openIndex; i < source.length; i++) {
      final ch = source[i];
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (ch == r'\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }
      if (ch == '"') {
        inString = true;
      } else if (ch == openChar) {
        depth++;
      } else if (ch == closeChar) {
        depth--;
        if (depth == 0) {
          return source.substring(openIndex, i + 1);
        }
      }
    }
    return null;
  }

  static List<dynamic>? _findStoryPartsList(dynamic node, String storyId) {
    if (node is Map) {
      final parts = node['parts'];
      final idStr = node['id']?.toString() ?? '';
      final urlStr = node['url']?.toString() ?? '';
      if (parts is List &&
          parts.isNotEmpty &&
          (idStr == storyId || urlStr.contains('/story/$storyId'))) {
        return parts;
      }
      for (final value in node.values) {
        final found = _findStoryPartsList(value, storyId);
        if (found != null) return found;
      }
    } else if (node is List) {
      for (final item in node) {
        final found = _findStoryPartsList(item, storyId);
        if (found != null) return found;
      }
    }
    return null;
  }

  static ({List<({String title, String url})> parts, int skippedPaywalled})
      _extractPartsFromEmbeddedJson(String html, String storyId, Uri uri) {
    List<dynamic>? rawParts;

    // 1. Try decoding window.__remixContext JSON object.
    final remixIdx = html.indexOf('window.__remixContext');
    if (remixIdx != -1) {
      final braceIdx = html.indexOf('{', remixIdx);
      final objStr = _extractBalancedBracketBlock(html, braceIdx, '{', '}');
      if (objStr != null) {
        try {
          rawParts = _findStoryPartsList(jsonDecode(objStr), storyId);
        } catch (_) {
          // Fall through to targeted array extraction.
        }
      }
    }

    // 2. Try decoding __NEXT_DATA__ JSON script block.
    if (rawParts == null) {
      final nextMatch = RegExp(
        r'''<script[^>]+id=["']__NEXT_DATA__["'][^>]*>([\s\S]*?)</script>''',
        caseSensitive: false,
      ).firstMatch(html);
      if (nextMatch != null) {
        try {
          rawParts = _findStoryPartsList(
            jsonDecode((nextMatch.group(1) ?? '').trim()),
            storyId,
          );
        } catch (_) {
          // Fall through to targeted array extraction.
        }
      }
    }

    // 3. Targeted fallback: extract balanced `"parts":[...]` near `/story/<id>`.
    if (rawParts == null) {
      final storyMarker = html.indexOf('/story/$storyId');
      if (storyMarker != -1) {
        final partsKeyIdx = html.indexOf('"parts":[', storyMarker);
        if (partsKeyIdx != -1 && partsKeyIdx - storyMarker < 25000) {
          final arrIdx = partsKeyIdx + '"parts":'.length;
          final arrStr = _extractBalancedBracketBlock(html, arrIdx, '[', ']');
          if (arrStr != null) {
            try {
              final decoded = jsonDecode(arrStr);
              if (decoded is List) rawParts = decoded;
            } catch (_) {
              // Ignore malformed snippet.
            }
          }
        }
      }
    }

    if (rawParts == null || rawParts.isEmpty) {
      return (parts: const [], skippedPaywalled: 0);
    }

    final parts = <({String title, String url})>[];
    final seen = <String>{};
    var skippedPaywalled = 0;

    for (final item in rawParts) {
      if (item is! Map) continue;
      if (item['draft'] == true) continue;
      if (item['paywalled'] == true || item['isBlocked'] == true) {
        skippedPaywalled++;
        continue;
      }
      final rawUrl = item['url']?.toString() ??
          (item['id'] != null ? 'https://www.wattpad.com/${item['id']}' : '');
      final resolved = HtmlUtils.resolveUrl(uri, rawUrl);
      if (resolved == null || !seen.add(resolved)) continue;
      final title = HtmlUtils.cleanText(
        item['title']?.toString() ?? 'Part ${parts.length + 1}',
      );
      parts.add((
        title: title.isEmpty ? 'Part ${parts.length + 1}' : title,
        url: resolved,
      ));
    }

    return (parts: parts, skippedPaywalled: skippedPaywalled);
  }

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = 'wattpad-${now.microsecondsSinceEpoch}';
    final ld = HtmlUtils.extractJsonLd(html);
    final storyMatch = RegExp(r'^/story/(\d+)').firstMatch(uri.path);

    final h1Match = RegExp(
      r'<h1\b[^>]*>([\s\S]*?)</h1>',
      caseSensitive: false,
    ).firstMatch(html);
    final rawTitle = (h1Match != null ? HtmlUtils.cleanText(h1Match.group(1) ?? '') : '')
            .isNotEmpty
        ? HtmlUtils.cleanText(h1Match!.group(1) ?? '')
        : (HtmlUtils.extractMeta(html, ['og:title', 'twitter:title']) ??
            (ld?['name'] is String ? ld!['name'] as String : null) ??
            (ld?['headline'] is String ? ld!['headline'] as String : null) ??
            'Wattpad');
    final title = HtmlUtils.cleanTitleSuffix(rawTitle, uri.host);

    String? author;
    final ldAuthor = ld?['author'];
    if (ldAuthor is Map && ldAuthor['name'] is String) {
      author = HtmlUtils.cleanText(ldAuthor['name'] as String);
    } else if (ldAuthor is String) {
      author = HtmlUtils.cleanText(ldAuthor);
    }
    if (author == null || author.isEmpty) {
      final authorMeta = HtmlUtils.extractMeta(html, ['author']);
      if (authorMeta != null && authorMeta.isNotEmpty) author = authorMeta;
    }
    if (author == null || author.isEmpty) {
      final authorJson = RegExp(r'"author"\s*:\s*"([^"]+)"').firstMatch(html);
      if (authorJson != null) author = HtmlUtils.cleanText(authorJson.group(1)!);
    }
    final resolvedAuthor =
        (author != null && author.isNotEmpty) ? author : 'Wattpad';

    final synopsis =
        HtmlUtils.extractMeta(html, ['og:description', 'description']) ??
            (ld?['description'] is String
                ? HtmlUtils.cleanText(ld!['description'] as String)
                : '')
            .trim();

    final coverUrl = HtmlUtils.resolveUrl(
      uri,
      HtmlUtils.extractMeta(html, ['og:image', 'twitter:image']) ??
          (ld?['image'] is String ? ld!['image'] as String : null) ??
          (ld?['thumbnailUrl'] is String ? ld!['thumbnailUrl'] as String : null),
    );

    if (storyMatch != null) {
      final storyId = storyMatch.group(1)!;
      final chapters = <Chapter>[];
      final warnings = <String>[];

      // 1. Static HTML TOC container if present.
      for (final p in const [
        r'''<ul[^>]+class=["'][^"']*\btable-of-contents\b[^"']*["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\btable-of-contents\b[^"']*["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\bstory-parts\b[^"']*["'][^>]*>''',
        r'''<ul[^>]+class=["'][^"']*\bstory-parts\b[^"']*["'][^>]*>''',
      ]) {
        final frag = HtmlUtils.extractElementInnerHtml(
          html,
          RegExp(p, caseSensitive: false),
        );
        if (frag == null || !frag.contains('<a')) continue;
        final seen = <String>{};
        for (final l in HtmlUtils.extractLinks(
          frag,
          uri,
          stripChromeFirst: false,
        )) {
          if (!RegExp(r'^/\d{6,}(?:-|$)').hasMatch(Uri.tryParse(l.url)?.path ?? '')) {
            continue;
          }
          if (!seen.add(l.url)) continue;
          chapters.add(
            Chapter(
              id: '$novelId-ch-${chapters.length}',
              index: chapters.length,
              title: l.label,
              paragraphs: const [],
              sourceUrl: l.url,
              isDownloaded: false,
              updatedAt: now,
            ),
          );
        }
        if (chapters.isNotEmpty) break;
      }

      // 2. Embedded remix/Next.js story JSON parts list (public parts only).
      if (chapters.isEmpty) {
        final extracted = _extractPartsFromEmbeddedJson(html, storyId, uri);
        for (final part in extracted.parts) {
          chapters.add(
            Chapter(
              id: '$novelId-ch-${chapters.length}',
              index: chapters.length,
              title: part.title,
              paragraphs: const [],
              sourceUrl: part.url,
              isDownloaded: false,
              updatedAt: now,
            ),
          );
        }
        if (extracted.skippedPaywalled > 0) {
          warnings.add(
            'Skipped ${extracted.skippedPaywalled} paywalled/locked Wattpad part(s). Only publicly accessible parts are imported.',
          );
        }
      }

      if (chapters.isEmpty) {
        warnings.add(
          'Wattpad story index pages load their chapter list dynamically; open a chapter/part URL directly or browse this story in the in-app browser.',
        );
      } else if (warnings.isEmpty) {
        warnings.add('Only publicly accessible chapters are imported.');
      }

      return ImportResult(
        novel: Novel(
          id: novelId,
          title: title,
          author: resolvedAuthor,
          synopsis: synopsis.isEmpty ? 'Imported from Wattpad ($uri)' : synopsis,
          sourceKind: SourceKind.webNovel,
          sourceFormat: 'WEB',
          sourceUrl: uri.toString(),
          sourceName: 'Wattpad',
          coverUrl: coverUrl,
          coverColorValue: 0xFFFF500A,
          tags: const ['Wattpad', 'Web Novel'],
          status: ReadingStatus.planToRead,
          addedAt: now,
          chapters: chapters,
        ),
        warnings: warnings,
      );
    }

    // Individual part/chapter URL (`/<partId>-...`).
    final body = parseChapterHtml(html, uri);
    if (body.isNotEmpty) {
      return ImportResult(
        novel: Novel(
          id: novelId,
          title: title,
          author: resolvedAuthor,
          synopsis: synopsis.isEmpty ? 'Imported from Wattpad ($uri)' : synopsis,
          sourceKind: SourceKind.webNovel,
          sourceFormat: 'WEB',
          sourceUrl: uri.toString(),
          sourceName: 'Wattpad',
          coverUrl: coverUrl,
          coverColorValue: 0xFFFF500A,
          tags: const ['Wattpad', 'Web Novel'],
          status: ReadingStatus.planToRead,
          addedAt: now,
          chapters: [
            Chapter(
              id: '$novelId-ch-0',
              index: 0,
              title: title,
              paragraphs: body,
              sourceUrl: uri.toString(),
              isDownloaded: true,
              updatedAt: now,
            ),
          ],
        ),
      );
    }

    return super.parseNovelHtml(html, uri);
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    // Prefer <p data-p-id="..."> paragraphs if present.
    final dataPMatches = RegExp(
      r'''<p[^>]+data-p-id=["'][^"']+["'][^>]*>([\s\S]*?)</p>''',
      caseSensitive: false,
    ).allMatches(html);
    if (dataPMatches.length >= 2) {
      final paras = <String>[];
      for (final m in dataPMatches) {
        final cleaned = HtmlUtils.cleanInlineText(m.group(1) ?? '');
        if (cleaned.isNotEmpty) paras.add(cleaned);
      }
      if (paras.isNotEmpty) return paras;
    }
    final panel = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(
        r'''<div[^>]+class=["'][^"']*\bpanel-reading\b[^"']*["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    if (panel != null) {
      final paras = HtmlUtils.extractReadableParagraphs(panel, minLength: 1);
      if (paras.isNotEmpty) return paras;
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Clean-room adapter for Twisting the Hellmouth (`tthfanfic.org`).
class TthFanficAdapter extends GenericHtmlSourceAdapter {
  const TthFanficAdapter();

  @override
  String get id => 'tthfanfic';

  @override
  String get name => 'Twisting the Hellmouth';

  @override
  bool canHandle(Uri uri) => _hostMatches(uri.host, 'tthfanfic.org');

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = 'tth-${now.microsecondsSinceEpoch}';
    final storyMatch =
        RegExp(r'/Story-(\d+)', caseSensitive: false).firstMatch(uri.path);
    final storyId = storyMatch?.group(1);

    // Pick the first <h2> before #storyinnerbody (avoiding trailing "The End?").
    final bodyIdx = RegExp(
          r'''id\s*=\s*["']storyinnerbody["']''',
          caseSensitive: false,
        ).firstMatch(html)?.start ??
        -1;
    final headerScope = bodyIdx > 0 ? html.substring(0, bodyIdx) : html;
    final h2Match = RegExp(
      r'<h2\b[^>]*>([\s\S]*?)</h2>',
      caseSensitive: false,
    ).firstMatch(headerScope);
    final titleTagMatch = RegExp(
      r'<title\b[^>]*>([\s\S]*?)</title>',
      caseSensitive: false,
    ).firstMatch(html);
    String rawTitle = h2Match != null
        ? HtmlUtils.cleanText(h2Match.group(1) ?? '')
        : '';
    if (rawTitle.isEmpty && titleTagMatch != null) {
      rawTitle = HtmlUtils.cleanText(titleTagMatch.group(1) ?? '')
          .replaceFirst(
            RegExp(r'^TtH\s*[•·|\-]\s*Story\s*[•·|\-]\s*', caseSensitive: false),
            '',
          )
          .trim();
    }
    if (rawTitle.isEmpty) {
      rawTitle = HtmlUtils.extractMeta(html, ['og:title']) ?? name;
    }
    final title = HtmlUtils.cleanTitleSuffix(rawTitle, uri.host);

    final authLinkMatch = RegExp(
      r'''<a[^>]+class=["'][^"']*\bauthlnk\b[^"']*["'][^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).firstMatch(html);
    final description =
        HtmlUtils.extractMeta(html, ['og:description', 'description']) ?? '';
    String author = authLinkMatch != null
        ? HtmlUtils.cleanText(authLinkMatch.group(1) ?? '')
        : '';
    if (author.isEmpty && description.isNotEmpty) {
      final byMatch =
          RegExp(r'"\s+by\s+([^"]+)$', caseSensitive: false).firstMatch(description);
      if (byMatch != null) author = byMatch.group(1)!.trim();
    }
    if (author.isEmpty) author = name;

    final chapters = <Chapter>[];
    final seen = <String>{};

    // 1. Multi-chapter dropdown `<select name="chapnav">`.
    final selectFrag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(
        r'''<select[^>]+name=["']chapnav["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    if (selectFrag != null) {
      for (final m in RegExp(
        r'''<option[^>]+value=["']([^"']+)["'][^>]*>([\s\S]*?)</option>''',
        caseSensitive: false,
      ).allMatches(selectFrag)) {
        final rawVal = (m.group(1) ?? '').trim();
        final chTitle = HtmlUtils.cleanText(m.group(2) ?? '');
        String? resolved;
        if (RegExp(r'^\d+$').hasMatch(rawVal) && storyId != null) {
          resolved = '${uri.scheme}://${uri.host}/Story-$storyId-$rawVal/';
        } else {
          resolved = HtmlUtils.resolveUrl(uri, rawVal);
        }
        if (resolved == null || !seen.add(resolved)) continue;
        chapters.add(
          Chapter(
            id: '$novelId-ch-${chapters.length}',
            index: chapters.length,
            title: chTitle.isEmpty ? 'Chapter ${chapters.length + 1}' : chTitle,
            paragraphs: const [],
            sourceUrl: resolved,
            isDownloaded: false,
            updatedAt: now,
          ),
        );
      }
    }

    // 2. Fallback: Story-<storyId>-<n>/ links strictly matching this story ID.
    if (chapters.length < 2 && storyId != null) {
      final sameStoryRe = RegExp(
        '/Story-$storyId-(\\d+)(?:/|\\.)',
        caseSensitive: false,
      );
      for (final link in HtmlUtils.extractLinks(html, uri)) {
        final linkUri = Uri.tryParse(link.url);
        if (linkUri == null || !_hostMatches(linkUri.host, 'tthfanfic.org')) {
          continue;
        }
        final lower = link.url.toLowerCase();
        if (lower.contains('addreview.php') ||
            lower.contains('recommend.php') ||
            lower.contains('challenges.php') ||
            lower.contains('relatedstories')) {
          continue;
        }
        if (!sameStoryRe.hasMatch(linkUri.path)) continue;
        if (!seen.add(link.url)) continue;
        chapters.add(
          Chapter(
            id: '$novelId-ch-${chapters.length}',
            index: chapters.length,
            title: link.label,
            paragraphs: const [],
            sourceUrl: link.url,
            isDownloaded: false,
            updatedAt: now,
          ),
        );
      }
    }

    if (chapters.length >= 2) {
      return ImportResult(
        novel: Novel(
          id: novelId,
          title: title,
          author: author,
          synopsis: description.isEmpty ? 'Imported from $name ($uri)' : description,
          sourceKind: SourceKind.webNovel,
          sourceFormat: 'WEB',
          sourceUrl: uri.toString(),
          sourceName: name,
          coverColorValue: 0xFF4F4640,
          tags: const ['Twisting the Hellmouth', 'Fanfiction'],
          status: ReadingStatus.planToRead,
          addedAt: now,
          chapters: chapters,
        ),
      );
    }

    // 3. Single-chapter story: parse #storyinnerbody directly without falling
    // through to extractGenericToc (which catches review/challenge links).
    final body = parseChapterHtml(html, uri);
    if (body.isNotEmpty) {
      return ImportResult(
        novel: Novel(
          id: novelId,
          title: title,
          author: author,
          synopsis: description.isEmpty ? 'Imported from $name ($uri)' : description,
          sourceKind: SourceKind.webNovel,
          sourceFormat: 'WEB',
          sourceUrl: uri.toString(),
          sourceName: name,
          coverColorValue: 0xFF4F4640,
          tags: const ['Twisting the Hellmouth', 'Fanfiction'],
          status: ReadingStatus.planToRead,
          addedAt: now,
          chapters: [
            Chapter(
              id: '$novelId-ch-0',
              index: 0,
              title: title,
              paragraphs: body,
              sourceUrl: uri.toString(),
              isDownloaded: true,
              updatedAt: now,
            ),
          ],
        ),
      );
    }

    return super.parseNovelHtml(html, uri);
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    final frag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(r'''<div[^>]+id=["']storyinnerbody["'][^>]*>''',
          caseSensitive: false),
    );
    if (frag != null) {
      final paras = HtmlUtils.extractReadableParagraphs(frag, minLength: 1);
      if (paras.isNotEmpty) return paras;
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Clean-room adapter for Quotev (`quotev.com`).
class QuotevAdapter extends GenericHtmlSourceAdapter {
  const QuotevAdapter();

  @override
  String get id => 'quotev';

  @override
  String get name => 'Quotev';

  @override
  bool canHandle(Uri uri) => _hostMatches(uri.host, 'quotev.com');

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    final frag = HtmlUtils.extractElementInnerHtml(
      html,
      RegExp(r'''<div[^>]+id=["']rescontent["'][^>]*>''', caseSensitive: false),
    );
    if (frag != null) {
      final paras = HtmlUtils.extractReadableParagraphs(frag, minLength: 1);
      if (paras.isNotEmpty) return paras;
    }
    return super.parseChapterHtml(html, uri);
  }
}

/// Table-driven clean-room adapter covering remaining active general-audience
/// fiction sites listed on FanFicFare's public SupportedSites wiki.
class GeneralFanficSitesAdapter extends GenericHtmlSourceAdapter {
  const GeneralFanficSitesAdapter();

  static const List<({String domain, String label, List<String> selectors})>
      _siteConfigs = [
    (
      domain: 'asianfanfics.com',
      label: 'AsianFanfics',
      selectors: [r'''<div[^>]+id=["']user-submitted-body["'][^>]*>'''],
    ),
    (
      domain: 'fanfiktion.de',
      label: 'FanFiktion.de',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\buser-formatted-inner\b[^"']*["'][^>]*>''',
        r'''<div[^>]+id=["']storytext["'][^>]*>''',
      ],
    ),
    (
      domain: 'ficbook.net',
      label: 'Ficbook',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\bjs-part-text\b[^"']*["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\bpart_text\b[^"']*["'][^>]*>''',
        r'''<div[^>]+id=["']content["'][^>]*>''',
      ],
    ),
    (
      domain: 'ficwad.com',
      label: 'Ficwad',
      selectors: [r'''<div[^>]+id=["']storytext["'][^>]*>'''],
    ),
    (
      domain: 'fanfics.me',
      label: 'Fanfics.me',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\bfic_text\b[^"']*["'][^>]*>''',
        r'''<div[^>]+id=["']c1["'][^>]*>''',
      ],
    ),
    (
      domain: 'fanfictions.fr',
      label: 'Fanfictions.fr',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\bchapter-content\b[^"']*["'][^>]*>''',
        r'''<div[^>]+id=["']storytext["'][^>]*>''',
      ],
    ),
    (
      domain: 'mediaminer.org',
      label: 'MediaMiner',
      selectors: [
        r'''<div[^>]+id=["']post-content["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\bpost-body\b[^"']*["'][^>]*>''',
      ],
    ),
    (
      domain: 'spiritfanfiction.com',
      label: 'Spirit Fanfiction',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\btexto-capitulo\b[^"']*["'][^>]*>''',
      ],
    ),
    (
      domain: 'chireads.com',
      label: 'ChiReads',
      selectors: [r'''<div[^>]+id=["']content["'][^>]*>'''],
    ),
    (
      domain: 'fictionhunt.com',
      label: 'FictionHunt',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\bstorytext\b[^"']*["'][^>]*>''',
        r'''<div[^>]+id=["']storytext["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\btext\b[^"']*["'][^>]*>''',
      ],
    ),
    (
      domain: 'bloodshedverse.com',
      label: 'Bloodshedverse',
      selectors: [
        r'''<div[^>]+id=["']story["'][^>]*>''',
        r'''<div[^>]+id=["']storytext["'][^>]*>''',
      ],
    ),
    (
      domain: 'dokuga.com',
      label: 'Dokuga',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\bstorytext\b[^"']*["'][^>]*>''',
        r'''<div[^>]+id=["']story["'][^>]*>''',
      ],
    ),
    (
      domain: 'fanficauthors.net',
      label: 'FanficAuthors',
      selectors: [
        r'''<div[^>]+id=["']story["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\bstorytext\b[^"']*["'][^>]*>''',
      ],
    ),
    (
      domain: 'fictionalley-archive.org',
      label: 'FictionAlley',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\bchapter-content\b[^"']*["'][^>]*>''',
        r'''<div[^>]+id=["']chapter["'][^>]*>''',
      ],
    ),
    (
      domain: 'fireflyfans.net',
      label: 'FireflyFans',
      selectors: [
        r'''<div[^>]+id=["']story["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\bstorytext\b[^"']*["'][^>]*>''',
      ],
    ),
    (
      domain: 'lcfanfic.com',
      label: 'LCFanfic',
      selectors: [r'''<article\b[^>]*>''', r'''<main\b[^>]*>'''],
    ),
    (
      domain: 'masseffect2.in',
      label: 'MassEffect2.in',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\beText\b[^"']*["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\beMessage\b[^"']*["'][^>]*>''',
      ],
    ),
    (
      domain: 'phoenixsong.net',
      label: 'PhoenixSong',
      selectors: [
        r'''<div[^>]+id=["']story["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\bstorytext\b[^"']*["'][^>]*>''',
      ],
    ),
    (
      domain: 'pmdfanfiction.com',
      label: 'PMD Fanfiction',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\bchapter-content\b[^"']*["'][^>]*>''',
        r'''<article\b[^>]*>''',
      ],
    ),
    (
      domain: 'readonlymind.com',
      label: 'ReadOnlyMind',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\bchapter-body\b[^"']*["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\bstory-text\b[^"']*["'][^>]*>''',
      ],
    ),
    (
      domain: 'scifistories.com',
      label: 'SciFiStories',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\bstory-body\b[^"']*["'][^>]*>''',
        r'''<div[^>]+id=["']story["'][^>]*>''',
      ],
    ),
    (
      domain: 'storiesofarda.com',
      label: 'Stories of Arda',
      selectors: [
        r'''<div[^>]+id=["']story["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\bstorytext\b[^"']*["'][^>]*>''',
      ],
    ),
    (
      domain: 't.evancurrie.ca',
      label: 'Evan Currie Archive',
      selectors: [
        r'''<div[^>]+id=["']story["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\bstorytext\b[^"']*["'][^>]*>''',
      ],
    ),
    (
      domain: 'trekfanfiction.net',
      label: 'TrekFanfiction',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\bentry-content\b[^"']*["'][^>]*>''',
      ],
    ),
    (
      domain: 'utopiastories.com',
      label: 'UtopiaStories',
      selectors: [
        r'''<div[^>]+id=["']story["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\bstorytext\b[^"']*["'][^>]*>''',
      ],
    ),
    (
      domain: 'deviantart.com',
      label: 'DeviantArt',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\blegacy-journal\b[^"']*["'][^>]*>''',
        r'''<div[^>]+data-hook=["']deviation_view["'][^>]*>''',
      ],
    ),
    (
      domain: 'fiction.live',
      label: 'Fiction.live',
      selectors: [
        r'''<div[^>]+class=["'][^"']*\bstory-body\b[^"']*["'][^>]*>''',
        r'''<div[^>]+class=["'][^"']*\bchapter-content\b[^"']*["'][^>]*>''',
        r'''<article\b[^>]*>''',
      ],
    ),
  ];

  static List<String> get supportedDomains =>
      _siteConfigs.map((c) => c.domain).toList(growable: false);

  ({String domain, String label, List<String> selectors})? _configFor(Uri uri) {
    for (final c in _siteConfigs) {
      if (_hostMatches(uri.host, c.domain)) return c;
    }
    return null;
  }

  @override
  String get id => 'general-fanfic-sites';

  @override
  String get name => 'Supported Fiction Site';

  @override
  bool canHandle(Uri uri) => _configFor(uri) != null;

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    final cfg = _configFor(uri);
    if (cfg != null) {
      for (final p in cfg.selectors) {
        final frag = HtmlUtils.extractElementInnerHtml(
          html,
          RegExp(p, caseSensitive: false),
        );
        if (frag != null) {
          final paras = HtmlUtils.extractReadableParagraphs(frag, minLength: 1);
          if (paras.isNotEmpty) return paras;
        }
      }
    }
    return super.parseChapterHtml(html, uri);
  }
}
