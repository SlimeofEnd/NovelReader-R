import '../source_plugin.dart';

/// Modular plugins for public-domain libraries, EPUB-catalog sites, mixed
/// media/comic readers, and public-preview platforms referenced in screenshots.
class EpubAndMediaPlugins {
  EpubAndMediaPlugins._();

  static const DeclarativeHtmlProfile _catalogProfile = DeclarativeHtmlProfile(
    titlePatterns: [r'''<h1[^>]*>'''],
    synopsisPatterns: [
      r'''<div[^>]+class=["'][^"']*(?:description|summary|synopsis|entry-content)[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<div[^>]+class=["'][^"']*(?:chapter-list|chapters|download-links|eplist)[^"']*["'][^>]*>''',
    ],
    chapterBodyPatterns: [
      r'''<div[^>]+class=["'][^"']*(?:chapter-content|reading-content|entry-content|article-body)[^"']*["'][^>]*>''',
      r'''<article\b[^>]*>''',
      r'''<main\b[^>]*>''',
    ],
  );

  static const List<SourcePlugin> all = [
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'novelupdates',
        name: 'Novel Updates',
        domains: ['novelupdates.com'],
        baseUrl: 'https://www.novelupdates.com',
        family: SourcePluginFamily.publicDomain,
        badgeColorValue: 0xFF34495E,
        iconLetter: 'N',
        description: 'Translation directory & reading tracker.',
        searchUrlTemplate: 'https://www.novelupdates.com/?s={query}',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'internetarchive',
        name: 'Internet Archive',
        domains: ['archive.org'],
        baseUrl: 'https://archive.org',
        family: SourcePluginFamily.publicDomain,
        badgeColorValue: 0xFF4E4A45,
        iconLetter: 'A',
        supportsEpub: true,
        description: 'Open digital library of public-domain books & audio.',
        searchUrlTemplate:
            'https://archive.org/search?query={query}+AND+mediatype:texts',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'manybooks',
        name: 'ManyBooks',
        domains: ['manybooks.net'],
        baseUrl: 'https://manybooks.net',
        family: SourcePluginFamily.publicDomain,
        badgeColorValue: 0xFF5D4632,
        iconLetter: 'M',
        supportsEpub: true,
        description: 'Public-domain and free indie ebooks.',
        searchUrlTemplate: 'https://manybooks.net/search-book?search={query}',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'globalgrey',
        name: 'Global Grey',
        domains: ['globalgreyebooks.com'],
        baseUrl: 'https://www.globalgreyebooks.com',
        family: SourcePluginFamily.publicDomain,
        badgeColorValue: 0xFF4B5563,
        iconLetter: 'G',
        supportsEpub: true,
        description: 'Free public-domain classic ebooks.',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'publicdomainlibrary',
        name: 'Public Domain Library',
        domains: ['publicdomainlibrary.org'],
        baseUrl: 'https://www.publicdomainlibrary.org',
        family: SourcePluginFamily.publicDomain,
        badgeColorValue: 0xFF3F6212,
        iconLetter: 'P',
        supportsEpub: true,
        description: 'Curated public-domain book collection.',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'librivox',
        name: 'LibriVox',
        domains: ['librivox.org'],
        baseUrl: 'https://librivox.org',
        family: SourcePluginFamily.publicDomain,
        badgeColorValue: 0xFF6B4226,
        iconLetter: 'L',
        description: 'Free public-domain audiobooks read by volunteers.',
        searchUrlTemplate:
            'https://librivox.org/search?q={query}&search_form=advanced',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'bdebooks',
        name: 'BD eBooks',
        domains: ['bdebooks.com'],
        baseUrl: 'https://bdebooks.com',
        family: SourcePluginFamily.publicDomain,
        badgeColorValue: 0xFF8C2D2D,
        iconLetter: 'B',
        supportsEpub: true,
        description: 'Ebook catalog plugin.',
        searchUrlTemplate: 'https://bdebooks.com/?s={query}',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'cyrisia',
        name: 'Cyrisia (EPUB)',
        domains: ['cyrisia.com'],
        baseUrl: 'https://cyrisia.com',
        family: SourcePluginFamily.publicDomain,
        badgeColorValue: 0xFF5D534A,
        iconLetter: 'C',
        supportsEpub: true,
        description: 'EPUB-first light novel catalog.',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'lnori',
        name: 'Lnori (EPUB)',
        domains: ['lnori.com'],
        baseUrl: 'https://lnori.com',
        family: SourcePluginFamily.publicDomain,
        badgeColorValue: 0xFF2B2D35,
        iconLetter: 'L',
        supportsEpub: true,
        description: 'EPUB light novel index.',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'chikari',
        name: 'chikari.moe',
        domains: ['chikari.moe'],
        baseUrl: 'https://chikari.moe',
        family: SourcePluginFamily.publicDomain,
        badgeColorValue: 0xFF1E5AA8,
        iconLetter: 'C',
        description: 'Community novel catalog.',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'atsumaru',
        name: 'Atsumaru',
        domains: ['atsu.moe'],
        baseUrl: 'https://atsu.moe',
        family: SourcePluginFamily.novelCms,
        badgeColorValue: 0xFF2B2D35,
        iconLetter: 'A',
        description: 'Reader catalog (browse in-app for dynamic pages).',
        statusNote: 'Client-rendered site; open in the in-app browser.',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'genztoons',
        name: 'Genz Toon',
        domains: ['genztoons.net'],
        baseUrl: 'https://genztoons.net',
        family: SourcePluginFamily.novelCms,
        badgeColorValue: 0xFF3E2D5C,
        iconLetter: 'G',
        description: 'Serial & comic portal plugin.',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'lunar',
        name: 'Lunar',
        domains: ['lunaranime.ru'],
        baseUrl: 'https://lunaranime.ru',
        family: SourcePluginFamily.novelCms,
        badgeColorValue: 0xFF304B7A,
        iconLetter: 'L',
        description: 'Novel & media portal plugin.',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'mgeko',
        name: 'Mgeko',
        domains: ['mgeko.cc'],
        baseUrl: 'https://www.mgeko.cc',
        family: SourcePluginFamily.novelCms,
        badgeColorValue: 0xFF1F5D7A,
        iconLetter: 'M',
        description: 'Light novel & comic portal plugin.',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'goodnovel',
        name: 'GoodNovel',
        domains: ['goodnovel.com'],
        baseUrl: 'https://www.goodnovel.com',
        family: SourcePluginFamily.novelCms,
        badgeColorValue: 0xFFB83B6E,
        iconLetter: 'G',
        description: 'Public free-preview chapters only; paywalls are never bypassed.',
        statusNote: 'Public previews only — paid chapters require the official app.',
      ),
      profile: _catalogProfile,
    ),
    DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: 'sufficientvelocity',
        name: 'Sufficient Velocity',
        domains: ['sufficientvelocity.com'],
        baseUrl: 'https://forums.sufficientvelocity.com',
        family: SourcePluginFamily.fanfic,
        badgeColorValue: 0xFF2B2D35,
        iconLetter: 'SV',
        description: 'Listed separately in Discover; parsed by the XenForo threadmarks plugin.',
      ),
      profile: _catalogProfile,
    ),
  ];
}
