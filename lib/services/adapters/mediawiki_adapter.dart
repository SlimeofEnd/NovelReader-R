import '../html_utils.dart';
import '../web_novel_importer.dart';
import 'site_adapter.dart';

/// Clean-room MediaWiki adapter for Baka-Tsuki and Wikisource.
/// Extracts prose cleanly from `.mw-parser-output`, filters out wiki chrome
/// and non-chapter namespaces, and distinguishes volume/index TOC pages from
/// single-chapter pages that happen to contain inline wiki links.
class MediaWikiAdapter extends TemplateSourceAdapter {
  const MediaWikiAdapter({
    required super.metadata,
    required super.profile,
  });

  static final RegExp _excludedNamespaceRe = RegExp(
    r'(?:^|/|title=)(?:File|Help|Category|Special|Template|User|Talk|Wikipedia|Wikisource|Baka-Tsuki|User_talk|Template_talk|File_talk|Category_talk|Help_talk|Wikipedia_talk|Wikisource_talk|Baka-Tsuki_talk|MediaWiki|Module):',
    caseSensitive: false,
  );

  static final RegExp _excludedQueryRe = RegExp(
    r'(?:[?&](?:action=edit|action=history|action=info|redlink=1|printable=yes|oldid=|diff=)|index\.php\?title=Special:)',
    caseSensitive: false,
  );

  static final RegExp _chapterLabelRe = RegExp(
    r'\b(?:chapter|chap|ch|vol(?:ume)?|book|part|act|section|prologue|epilogue|interlude|side\s*story|afterword|illustrations|preface)\b|第\s*\d+\s*[章节回话話節集卷]',
    caseSensitive: false,
  );

  static final RegExp _navLabelRe = RegExp(
    r'^(?:←|→|«|»|previous|prev|next|back|home|contents|table of contents|top|edit|\[edit\]|main page|download|epub|pdf|printable version)$',
    caseSensitive: false,
  );

  static final RegExp _excludedMetaSubpageRe = RegExp(
    r'(?:^|[:/_ -])(?:guidelines|terminology|registration_page|registration|feedback|updates|project_staff|staff|glossary|faq|rules)(?:$|[:/_ -])',
    caseSensitive: false,
  );

  static final RegExp _storySegmentRe = RegExp(
    r'(?:chapter|chap|vol(?:ume)?|prologue|epilogue|interlude|side[_\s]*story|afterword|第\s*[0-9零〇一二两三四五六七八九十百千]+\s*[章节回话話節集卷])',
    caseSensitive: false,
  );

  @override
  String stripProfileNoise(String html) {
    var out = super.stripProfileNoise(html);
    // Strip MediaWiki citation superscripts (`<sup class="reference">`) with
    // empty replacement so inline punctuation stays tight ("acknowledged, that").
    out = HtmlUtils.removeElementsMatching(
      out,
      RegExp(
        r'''<sup\b[^>]*\bclass\s*=\s*["'](?:[^"']*\s)?reference(?:\s[^"']*)?["'][^>]*>''',
        caseSensitive: false,
      ),
      replacement: '',
    );
    out = HtmlUtils.removeElementsMatching(
      out,
      RegExp(
        r'''<figure\b[^>]*\bclass\s*=\s*["'](?:[^"']*\s)?(?:thumb|mw-default-size)(?:\s[^"']*)?["'][^>]*>''',
        caseSensitive: false,
      ),
    );
    return out;
  }

  @override
  bool isExcludedChapterLink(String url, String label) {
    if (super.isExcludedChapterLink(url, label)) return true;
    String decoded = url;
    try {
      decoded = Uri.decodeFull(url);
    } catch (_) {
      // Keep raw URL if percent-encoding is malformed.
    }
    if (_excludedQueryRe.hasMatch(decoded)) return true;
    if (_excludedNamespaceRe.hasMatch(decoded)) return true;

    final parsed = Uri.tryParse(decoded);
    final titleParam = parsed?.queryParameters['title'] ?? '';
    if (titleParam.isNotEmpty &&
        RegExp(
          r'^(?:File|Help|Category|Special|Template|User|Talk|Wikipedia|Wikisource|Baka-Tsuki|User_talk|Template_talk|File_talk|Category_talk|Help_talk|Wikipedia_talk|Wikisource_talk|Baka-Tsuki_talk|MediaWiki|Module):',
          caseSensitive: false,
        ).hasMatch(titleParam)) {
      return true;
    }

    // Filter non-story project metadata subpages (e.g. Baka-Tsuki's
    // `:Names_and_Terminology_Guidelines`, `:Registration_Page`, `:FAQ`, etc.)
    // without dropping actual chapters like "Chapter 1: The Rules".
    final pageTitle = titleParam.isNotEmpty
        ? titleParam
        : (parsed != null && parsed.path.startsWith('/wiki/')
            ? parsed.path.substring('/wiki/'.length)
            : '');
    if (pageTitle.isNotEmpty) {
      final sepIdx = pageTitle.indexOf(RegExp(r'[:/]'));
      final subpage = sepIdx != -1 ? pageTitle.substring(sepIdx + 1) : '';
      if (subpage.isNotEmpty &&
          !_storySegmentRe.hasMatch(subpage) &&
          _excludedMetaSubpageRe.hasMatch(subpage)) {
        return true;
      }
    }

    if (_navLabelRe.hasMatch(label.trim())) return true;
    return false;
  }

  bool _isSubpageOf(Uri indexUri, Uri candidate) {
    final idxTitle = indexUri.queryParameters['title'];
    final candTitle = candidate.queryParameters['title'];
    if (idxTitle != null && idxTitle.isNotEmpty && candTitle != null) {
      return candTitle.startsWith('$idxTitle:') ||
          candTitle.startsWith('$idxTitle/');
    }
    final idxPath = indexUri.path.endsWith('/')
        ? indexUri.path.substring(0, indexUri.path.length - 1)
        : indexUri.path;
    if (idxPath.startsWith('/wiki/') && idxPath.length > '/wiki/'.length) {
      return candidate.path.startsWith('$idxPath/');
    }
    return false;
  }

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = '${metadata.id}-${now.microsecondsSinceEpoch}';
    final meta = extractMetadata(html, uri);
    final selfClean = uri.toString().split('#').first;

    final parserOutRaw = HtmlUtils.extractElementInnerHtml(
          html,
          RegExp(
            r'''<div\b[^>]*\bclass\s*=\s*["'][^"']*\bmw-parser-output\b[^"']*["'][^>]*>''',
            caseSensitive: false,
          ),
        ) ??
        HtmlUtils.extractElementInnerHtml(
          html,
          RegExp(r'''<div\b[^>]*\bid\s*=\s*["']mw-content-text["'][^>]*>''',
              caseSensitive: false),
        );

    final cleanedContent =
        parserOutRaw != null ? stripProfileNoise(parserOutRaw) : null;

    if (cleanedContent != null) {
      // Inspect list containers (<ul>/<ol>/<dl>) separately from <p> prose so
      // inline wiki hyperlinks inside a single chapter never masquerade as a TOC.
      final listLinks = <({String title, String url})>[];
      final seen = <String>{};
      final listRe = RegExp(
        r'<(?:li|dd)\b[^>]*>([\s\S]*?)</(?:li|dd)>',
        caseSensitive: false,
      );
      for (final m in listRe.allMatches(cleanedContent)) {
        final itemHtml = m.group(1) ?? '';
        if (!itemHtml.contains('<a')) continue;
        for (final l in HtmlUtils.extractLinks(
          itemHtml,
          uri,
          stripChromeFirst: false,
        )) {
          if (l.label.length < 2 || l.label.length > 180) continue;
          if (l.url == selfClean) continue;
          if (!matchesAdapterDomain(l.url)) continue;
          if (isExcludedChapterLink(l.url, l.label)) continue;
          final candUri = Uri.tryParse(l.url);
          final isChapterLike = _chapterLabelRe.hasMatch(l.label) ||
              (candUri != null && _isSubpageOf(uri, candUri));
          if (!isChapterLike) continue;
          if (seen.add(l.url)) {
            listLinks.add((title: l.label, url: l.url));
          }
        }
      }

      if (listLinks.length >= 2) {
        return buildMultiChapterResult(
          novelId: novelId,
          uri: uri,
          now: now,
          meta: meta,
          orderedLinks: orderTocLinks(listLinks),
        );
      }

      // Secondary check: index page whose body is predominantly links rather
      // than chapter prose (e.g. anthology of unnumbered story titles).
      final paras = HtmlUtils.extractReadableParagraphs(
        cleanedContent,
        minLength: 1,
      );
      final totalLen = paras.fold<int>(0, (s, e) => s + e.length);
      final allLinks = HtmlUtils.extractLinks(
        cleanedContent,
        uri,
        stripChromeFirst: false,
      ).where((l) {
        if (l.label.length < 2 || l.label.length > 180) return false;
        if (l.url == selfClean) return false;
        if (!matchesAdapterDomain(l.url)) return false;
        return !isExcludedChapterLink(l.url, l.label);
      }).toList();
      final linkTextLen =
          allLinks.fold<int>(0, (s, l) => s + l.label.length);
      final density =
          totalLen > 0 ? (linkTextLen / totalLen).clamp(0.0, 1.0) : 0.0;
      if (allLinks.length >= 3 && density >= 0.45) {
        return buildMultiChapterResult(
          novelId: novelId,
          uri: uri,
          now: now,
          meta: meta,
          orderedLinks: orderTocLinks([
            for (final l in allLinks) (title: l.label, url: l.url),
          ]),
        );
      }

      // Otherwise treat as a single-chapter MediaWiki page.
      if (paras.isNotEmpty) {
        return buildSingleChapterResult(
          novelId: novelId,
          uri: uri,
          now: now,
          meta: meta,
          paragraphs: paras,
        );
      }
    }

    return super.parseNovelHtml(html, uri);
  }
}

/// Clean-room MediaWiki adapters covering Baka-Tsuki and Wikisource.
class MediaWikiAdapters {
  MediaWikiAdapters._();

  static const TemplateHtmlProfile _wikiProfile = TemplateHtmlProfile(
    titlePatterns: [
      r'''<h1[^>]+id=["']firstHeading["'][^>]*>''',
      r'''<span[^>]+class=["'][^"']*\bmw-page-title-main\b[^"']*["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+class=["'][^"']*\bmw-parser-output\b[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<div[^>]+class=["'][^"']*\bmw-parser-output\b[^"']*["'][^>]*>''',
    ],
    chapterBodyPatterns: [
      r'''<div[^>]+class=["'][^"']*\bmw-parser-output\b[^"']*["'][^>]*>''',
      r'''<div[^>]+id=["']mw-content-text["'][^>]*>''',
    ],
    autoDetectReverseToc: true,
    stripNoiseClasses: [
      'toc',
      'mw-editsection',
      'navbox',
      'printfooter',
      'catlinks',
      'reference',
      'references',
      'reflist',
      'refbegin',
      'mw-empty-elt',
      'mbox-small',
      'hatnote',
      'thumb',
      'noprint',
      'mw-jump-link',
      'ws-noexport',
    ],
  );

  static final List<SourceSiteAdapter> all = [
    const MediaWikiAdapter(
      metadata: SourceSiteMetadata(
        id: 'baka-tsuki',
        name: 'Baka-Tsuki',
        domains: ['baka-tsuki.org'],
        baseUrl: 'https://www.baka-tsuki.org',
        family: AdapterEngineFamily.mediawiki,
        badgeColorValue: 0xFF0078D4,
        iconLetter: 'B',
        description: 'Open community light-novel translation wiki (MediaWiki).',
        searchUrlTemplate:
            'https://www.baka-tsuki.org/project/index.php?search={query}',
      ),
      profile: _wikiProfile,
    ),
    const MediaWikiAdapter(
      metadata: SourceSiteMetadata(
        id: 'wikisource',
        name: 'Wikisource',
        domains: ['wikisource.org'],
        baseUrl: 'https://en.wikisource.org',
        family: AdapterEngineFamily.mediawiki,
        badgeColorValue: 0xFF334155,
        iconLetter: 'W',
        description: 'Free digital library of public-domain source texts.',
        searchUrlTemplate:
            'https://en.wikisource.org/w/index.php?search={query}',
      ),
      profile: _wikiProfile,
    ),
  ];
}
