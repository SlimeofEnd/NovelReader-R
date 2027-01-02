import 'dart:async';

import 'package:http/http.dart' as http;

import '../../models/novel.dart';
import '../html_utils.dart';
import '../web_novel_importer.dart';

/// Shared helper to check if [host] matches [domain] (exact or subdomain).
bool _hostMatches(String host, String domain) {
  final h = host.toLowerCase();
  final d = domain.toLowerCase();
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
      final navUri = Uri.parse(
        '${target.scheme}://${target.host}/works/$workId/navigate',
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
    // Strip chapter/work author notes so only actual prose remains.
    final withoutNotes = scope
        .replaceAll(
          RegExp(
            r'''<div[^>]+class=["'][^"']*\bend\s+notes\b[^"']*["'][^>]*>[\s\S]*?</div>''',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(
          RegExp(
            r'''<div[^>]+class=["'][^"']*\bnotes\s+module\b[^"']*["'][^>]*>[\s\S]*?</div>''',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(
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
        r'''<div[^>]+class=["'][^"']*\bchapter\b[^"']*["'][^>]+id=["']chapter-(\d+)["'][^>]*>''',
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
              ? HtmlUtils.cleanText(chHeading.group(1) ?? '')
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
    final tmScope = HtmlUtils.extractElementInnerHtml(
          html,
          RegExp(
            r'''<div[^>]+class=["'][^"']*\bstructItemContainer\b[^"']*["'][^>]*>''',
            caseSensitive: false,
          ),
        ) ??
        html;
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
          '<article[^>]+(?:id=["\']js-post-$postId["\']|data-content=["\']post-$postId["\'])[^>]*>',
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

    final title = HtmlUtils.cleanTitleSuffix(
      HtmlUtils.extractMeta(html, ['og:title']) ??
          RegExp(r'<div[^>]+id=["\x27]pagetitle["\x27][^>]*>([\s\S]*?)</div>',
                  caseSensitive: false)
              .firstMatch(html)
              ?.group(1) ??
          uri.host,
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
      for (final link in HtmlUtils.extractLinks(html, uri)) {
        final u = Uri.tryParse(link.url);
        if (u == null || !u.queryParameters.containsKey('chapter')) continue;
        if (sid != null && u.queryParameters['sid'] != sid) continue;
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
        title: HtmlUtils.cleanText(title),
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

    if (chapters.isEmpty) return super.parseNovelHtml(html, uri);
    return ImportResult(
      novel: Novel(
        id: novelId,
        title: title,
        author: HtmlUtils.extractMeta(html, ['author']) ?? sourceLabel,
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
