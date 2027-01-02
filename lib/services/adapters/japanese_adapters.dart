import 'site_adapter.dart';

/// Modular clean-room adapter definitions for Japanese (`ja`) web-novel portals
/// alongside the specialized `syosetu.com` and `kakuyomu.jp` core adapters.
///
/// Commercial platforms (`dengekibunko.jp`) are marked for public previews
/// only; paid chapters and anti-bot checks are never bypassed.
class JapaneseAdapters {
  JapaneseAdapters._();

  static const TemplateHtmlProfile _jaNovelProfile = TemplateHtmlProfile(
    titlePatterns: [
      r'''<h1[^>]+class=["'][^"']*\b(?:novel_title|p-novel__title|work-title|title)\b[^"']*["'][^>]*>''',
      r'''<p[^>]+class=["'][^"']*\b(?:novel_title|p-novel__title)\b[^"']*["'][^>]*>''',
      r'''<h1[^>]*>''',
    ],
    authorPatterns: [
      r'''<div[^>]+class=["'][^"']*\b(?:novel_writername|p-novel__author|author)\b[^"']*["'][^>]*>''',
      r'''<span[^>]+class=["'][^"']*\b(?:author|writer)\b[^"']*["'][^>]*>''',
      r'''<a[^>]+class=["'][^"']*\b(?:author|writer)\b[^"']*["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+id=["']novel_ex["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\b(?:p-novel__summary|novel-summary|synopsis|abstract|introduction|summary)\b[^"']*["'][^>]*>''',
    ],
    coverPatterns: [
      r'''<div[^>]+class=["'][^"']*\b(?:novel-cover|book-cover|cover|thumbnail)\b[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<div[^>]+class=["'][^"']*\b(?:index_box|p-eplist|episode-list|chapter-list|table-of-contents|episodes)\b[^"']*["'][^>]*>''',
      r'''<ul[^>]+class=["'][^"']*\b(?:episode-list|chapter-list|episodes)\b[^"']*["'][^>]*>''',
    ],
    chapterBodyPatterns: [
      r'''<div[^>]+id=["'](?:novel_honbun|honbun|episode-body|novel-body)["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\b(?:novel_view|p-novel__body|p-novel__text|novel_body|novel-body|episode-body|novel_honbun|main-text|body-text|novel-text|story-body)\b[^"']*["'][^>]*>''',
      r'''<article\b[^>]*>''',
    ],
    autoDetectReverseToc: true,
    stripNoiseClasses: [
      'adsbygoogle',
      'ad-banner',
      'novel_bn',
      'c-pager',
      'p-novel__number',
      'bookmark_now',
      'episode-pager',
      'pager',
    ],
  );

  // Scoped profile for akatsuki-novels.com (episodes under ol.divide-y,
  // chapter prose inside div.reading-body without article footer chrome).
  static const TemplateHtmlProfile _akatsukiProfile = TemplateHtmlProfile(
    titlePatterns: [
      r'''<h1[^>]+class=["'][^"']*\b(?:novel_title|p-novel__title|work-title|title)\b[^"']*["'][^>]*>''',
      r'''<h1[^>]*>''',
    ],
    authorPatterns: [
      r'''<div[^>]+class=["'][^"']*\b(?:novel_writername|p-novel__author|author)\b[^"']*["'][^>]*>''',
      r'''<span[^>]+class=["'][^"']*\b(?:author|writer)\b[^"']*["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+id=["']novel_ex["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\b(?:p-novel__summary|novel-summary|synopsis|abstract|introduction|summary)\b[^"']*["'][^>]*>''',
    ],
    coverPatterns: [
      r'''<div[^>]+class=["'][^"']*\b(?:novel-cover|book-cover|cover|thumbnail)\b[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<ol[^>]+class=["'][^"']*\bdivide-y\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\b(?:index_box|p-eplist|episode-list|chapter-list|table-of-contents|episodes)\b[^"']*["'][^>]*>''',
    ],
    chapterLinkHrefPattern: r'/stories/view/\d+/novel_id~\d+',
    chapterBodyPatterns: [
      r'''<div[^>]+class=["'][^"']*\breading-body\b[^"']*["'][^>]*>''',
      r'''<div[^>]+id=["'](?:body|novel_honbun|honbun|episode-body|novel-body)["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\b(?:novel_view|p-novel__body|p-novel__text|novel_body|novel-body|episode-body|novel_honbun|main-text|body-text|novel-text|story-body)\b[^"']*["'][^>]*>''',
    ],
    autoDetectReverseToc: true,
    stripNoiseClasses: [
      'adsbygoogle',
      'ad-slot',
      'ad-banner',
      'novel_bn',
      'c-pager',
      'p-novel__number',
      'bookmark_now',
      'episode-pager',
      'pager',
    ],
  );

  static TemplateSourceAdapter _ja({
    required String id,
    required String name,
    required String domain,
    int color = 0xFF2C5F78,
    String? letter,
    String? baseUrl,
    String? searchUrlTemplate,
    String? description,
    String? note,
    TemplateHtmlProfile? profile,
  }) =>
      TemplateSourceAdapter(
        metadata: SourceSiteMetadata(
          id: id,
          name: name,
          domains: [domain],
          baseUrl: baseUrl ?? 'https://$domain',
          language: 'ja',
          family: AdapterEngineFamily.novelCms,
          badgeColorValue: color,
          iconLetter: letter,
          description: description ?? 'Japanese web novel serialization portal adapter.',
          searchUrlTemplate: searchUrlTemplate,
          statusNote: note,
        ),
        profile: profile ?? _jaNovelProfile,
      );

  static final List<SourceSiteAdapter> all = [
    _ja(
      id: 'akatsuki-novels',
      name: '暁 ～小説投稿サイト～',
      domain: 'akatsuki-novels.com',
      color: 0xFFB85D19,
      letter: '暁',
      profile: _akatsukiProfile,
    ),
    _ja(
      id: 'alphapolis',
      name: 'アルファポリス (AlphaPolis)',
      domain: 'alphapolis.co.jp',
      color: 0xFF1F5E5B,
      letter: 'α',
      searchUrlTemplate: 'https://www.alphapolis.co.jp/search?query={query}',
      note: 'Open in the in-app browser if chapters require client-side rendering.',
    ),
    _ja(
      id: 'dengekibunko',
      name: '電撃ノベコミ＋',
      domain: 'dengekibunko.jp',
      color: 0xFFBA8B32,
      letter: '電',
      description: 'Commercial Japanese light novel portal (public previews only).',
      note: 'Public previews only; paid chapters require the official service.',
    ),
    _ja(
      id: 'novelup-plus',
      name: 'ノベルアップ＋',
      domain: 'novelup.plus',
      color: 0xFF345E99,
      letter: 'ノ',
      searchUrlTemplate: 'https://novelup.plus/search?word={query}',
    ),
    _ja(
      id: 'hameln',
      name: 'ハーメルン (Hameln)',
      domain: 'syosetu.org',
      color: 0xFF4A5568,
      letter: 'ハ',
      description: 'Japanese fanfiction & original web novel archive (Hameln).',
    ),
  ];
}
