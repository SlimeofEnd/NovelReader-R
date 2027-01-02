import '../source_plugin.dart';

/// Clean-room MediaWiki plugin module covering Baka-Tsuki and Wikisource.
/// Extracts readable prose from `.mw-parser-output`, ignores wiki chrome
/// (`.toc`, `.mw-editsection`, `.navbox`, `.catlinks`), and supports chapter
/// link discovery across volume/index pages.
class MediaWikiPlugins {
  MediaWikiPlugins._();

  static const DeclarativeHtmlProfile _wikiProfile = DeclarativeHtmlProfile(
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
    stripNoiseClasses: [
      'mw-editsection',
      'toc',
      'navbox',
      'printfooter',
      'catlinks',
      'reference',
      'reflist',
      'mw-empty-elt',
    ],
  );

  static const List<SourcePlugin> all = [
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'baka-tsuki',
        name: 'Baka-Tsuki',
        domains: ['baka-tsuki.org'],
        baseUrl: 'https://www.baka-tsuki.org',
        family: SourcePluginFamily.mediawiki,
        badgeColorValue: 0xFF0078D4,
        iconLetter: 'B',
        description: 'Open community light-novel translation wiki (MediaWiki).',
        searchUrlTemplate:
            'https://www.baka-tsuki.org/project/index.php?search={query}',
      ),
      profile: _wikiProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'wikisource',
        name: 'Wikisource',
        domains: ['wikisource.org'],
        baseUrl: 'https://en.wikisource.org',
        family: SourcePluginFamily.mediawiki,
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
