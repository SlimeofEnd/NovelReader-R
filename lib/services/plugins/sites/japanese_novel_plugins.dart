import '../source_plugin.dart';

/// Modular clean-room plugin definitions for Japanese (`ja`) web-novel portals
/// shown in the user's reference screenshots (alongside the specialized
/// `syosetu.com` and `kakuyomu.jp` plugins in [CoreSitePlugins]).
///
/// Commercial platforms (`dengekibunko.jp`) are marked for public previews
/// only; paid chapters and anti-bot checks are never bypassed.
class JapaneseNovelPlugins {
  JapaneseNovelPlugins._();

  static const DeclarativeHtmlProfile _jaNovelProfile = DeclarativeHtmlProfile(
    titlePatterns: [
      r'''<h1[^>]+class=["'][^"']*(?:novel_title|p-novel__title|work-title|title)[^"']*["'][^>]*>''',
      r'''<p[^>]+class=["'][^"']*(?:novel_title|p-novel__title)[^"']*["'][^>]*>''',
      r'''<h1[^>]*>''',
    ],
    authorPatterns: [
      r'''<div[^>]+class=["'][^"']*(?:novel_writername|p-novel__author|author)[^"']*["'][^>]*>''',
      r'''<span[^>]+class=["'][^"']*(?:author|writer)[^"']*["'][^>]*>''',
      r'''<a[^>]+class=["'][^"']*(?:author|writer)[^"']*["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+id=["']novel_ex["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*(?:p-novel__summary|novel-summary|synopsis|abstract|introduction|summary)[^"']*["'][^>]*>''',
    ],
    coverPatterns: [
      r'''<div[^>]+class=["'][^"']*(?:novel-cover|book-cover|cover|thumbnail)[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<div[^>]+class=["'][^"']*(?:index_box|p-eplist|episode-list|chapter-list|table-of-contents|episodes)[^"']*["'][^>]*>''',
      r'''<ul[^>]+class=["'][^"']*(?:episode-list|chapter-list|episodes)[^"']*["'][^>]*>''',
    ],
    chapterBodyPatterns: [
      r'''<div[^>]+id=["'](?:novel_honbun|honbun|episode-body|novel-body)["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*(?:novel_view|p-novel__body|p-novel__text|novel_body|novel-body|episode-body|novel_honbun|main-text|body-text)[^"']*["'][^>]*>''',
      r'''<article\b[^>]*>''',
    ],
    stripNoiseClasses: [
      'adsbygoogle',
      'ad-banner',
      'novel_bn',
      'c-pager',
      'p-novel__number',
      'bookmark_now',
    ],
  );

  static DeclarativeHtmlPlugin _ja({
    required String id,
    required String name,
    required String domain,
    int color = 0xFF2C5F78,
    String? letter,
    String? baseUrl,
    String? searchUrlTemplate,
    String? description,
    String? note,
  }) =>
      DeclarativeHtmlPlugin(
        metadata: SourcePluginMetadata(
          id: id,
          name: name,
          domains: [domain],
          baseUrl: baseUrl ?? 'https://$domain',
          language: 'ja',
          family: SourcePluginFamily.novelCms,
          badgeColorValue: color,
          iconLetter: letter,
          description: description ?? 'Japanese web novel serialization portal plugin.',
          searchUrlTemplate: searchUrlTemplate,
          statusNote: note,
        ),
        profile: _jaNovelProfile,
      );

  static final List<SourcePlugin> all = [
    _ja(
      id: 'akatsuki-novels',
      name: '暁 ～小説投稿サイト～',
      domain: 'akatsuki-novels.com',
      color: 0xFFB85D19,
      letter: '暁',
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
