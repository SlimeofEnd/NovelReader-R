import 'site_adapter.dart';

/// Template adapters for public-domain libraries, EPUB-catalog sites, mixed
/// media/comic readers, and public-preview platforms.
class CatalogMediaAdapters {
  CatalogMediaAdapters._();

  static const TemplateHtmlProfile _catalogProfile = TemplateHtmlProfile(
    titlePatterns: [
      r'''<h1[^>]+class=["'][^"']*(?:entry-title|post-title|book-title|novel-title|series-title)[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bseriestitlenu\b[^"']*["'][^>]*>''',
      r'''<h1[^>]*>''',
    ],
    authorPatterns: [
      r'''<div[^>]+id=["']showauthors["'][^>]*>''',
      r'''<a[^>]+id=["']authtag["'][^>]*>''',
      r'''<span[^>]+class=["'][^"']*(?:author|byline)[^"']*["'][^>]*>''',
      r'''<a[^>]+rel=["']author["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+id=["']editdescription["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*(?:description|summary|synopsis|entry-content)[^"']*["'][^>]*>''',
    ],
    coverPatterns: [
      r'''<div[^>]+class=["'][^"']*(?:seriesimg|book-cover|summary_image|cover)[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<table[^>]+id=["']myTable["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*(?:chapter-list|chapters-list|chapters|download-links|eplist|listing-chapters_wrap)[^"']*["'][^>]*>''',
      r'''<ul[^>]+class=["'][^"']*(?:chapter-list|chapters|download-links|main\s+version-chap)[^"']*["'][^>]*>''',
    ],
    chapterBodyPatterns: [
      r'''<div[^>]+class=["'][^"']*(?:chapter-content|reading-content|entry-content|article-body|post-content)[^"']*["'][^>]*>''',
      r'''<article\b[^>]*>''',
      r'''<main\b[^>]*>''',
    ],
    stripNoiseClasses: [
      'adsbygoogle',
      'ad-slot',
      'adsbox',
      'sharedaddy',
      'wp-block-buttons',
      'post-navigation',
      'nav-links',
    ],
  );

  static const TemplateHtmlProfile _publicDomainProfile = TemplateHtmlProfile(
    titlePatterns: [
      r'''<h1[^>]+class=["'][^"']*(?:item-title|book-title|entry-title|page-title)[^"']*["'][^>]*>''',
      r'''<h1[^>]*>''',
    ],
    authorPatterns: [
      r'''<span[^>]+itemprop=["']author["'][^>]*>''',
      r'''<a[^>]+rel=["']author["'][^>]*>''',
      r'''<p[^>]+class=["'][^"']*\bbook-page-author\b[^"']*["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+id=["']descript["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*(?:book-description|page-description|description|summary|synopsis|item-details-metadata|entry-content)[^"']*["'][^>]*>''',
    ],
    coverPatterns: [
      r'''<div[^>]+class=["'][^"']*(?:book-cover|cover|item-image|page-header-wrap)[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<div[^>]+class=["'][^"']*(?:chapter-list|chapters|format-group|download-links)[^"']*["'][^>]*>''',
      r'''<table[^>]+class=["'][^"']*chapter-download[^"']*["'][^>]*>''',
    ],
    chapterBodyPatterns: [
      r'''<div[^>]+id=["']book-text["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*(?:chapter-content|reading-content|entry-content|article-body|book-content)[^"']*["'][^>]*>''',
      r'''<article\b[^>]*>''',
      r'''<main\b[^>]*>''',
    ],
    stripNoiseClasses: [
      'adsbygoogle',
      'ad-slot',
      'sharedaddy',
      'nav-links',
      'breadcrumb',
      'breadcrumbs',
    ],
  );

  static const TemplateHtmlProfile _mediaPortalProfile = TemplateHtmlProfile(
    titlePatterns: [
      r'''<h1[^>]+class=["'][^"']*(?:entry-title|post-title|novel-title|p-title-value)[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bpost-title\b[^"']*["'][^>]*>''',
      r'''<h1[^>]*>''',
    ],
    authorPatterns: [
      r'''<div[^>]+class=["'][^"']*\bauthor-content\b[^"']*["'][^>]*>''',
      r'''<span[^>]+itemprop=["']author["'][^>]*>''',
      r'''<a[^>]+rel=["']author["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+class=["'][^"']*(?:summary__content|novel-summary|description|summary|synopsis|entry-content)[^"']*["'][^>]*>''',
    ],
    coverPatterns: [
      r'''<div[^>]+class=["'][^"']*(?:summary_image|novel-cover|book-cover|cover)[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<ul[^>]+class=["'][^"']*(?:main\s+version-chap|chapter-list|chapters-list|chapters)[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*(?:listing-chapters_wrap|chapter-list|chapters|eplist|download-links)[^"']*["'][^>]*>''',
    ],
    chapterBodyPatterns: [
      r'''<div[^>]+id=["'](?:chr-content|chapter-content|chapter-c)["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*(?:chapter-content|reading-content|chr-c|entry-content|article-body|bbWrapper)[^"']*["'][^>]*>''',
      r'''<article\b[^>]*>''',
      r'''<main\b[^>]*>''',
    ],
    stripNoiseClasses: [
      'adsbygoogle',
      'ad-slot',
      'adsbox',
      'sharedaddy',
      'post-navigation',
      'nav-links',
      'chapter-nav',
      'select-view',
    ],
  );

  static final List<SourceSiteAdapter> all = [
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'novelupdates',
        name: 'Novel Updates',
        domains: ['novelupdates.com'],
        baseUrl: 'https://www.novelupdates.com',
        family: AdapterEngineFamily.publicDomain,
        badgeColorValue: 0xFF34495E,
        iconLetter: 'N',
        description: 'Translation directory & reading tracker.',
        searchUrlTemplate: 'https://www.novelupdates.com/?s={query}',
      ),
      profile: _catalogProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'internetarchive',
        name: 'Internet Archive',
        domains: ['archive.org'],
        baseUrl: 'https://archive.org',
        family: AdapterEngineFamily.publicDomain,
        badgeColorValue: 0xFF4E4A45,
        iconLetter: 'A',
        supportsEpub: true,
        description: 'Open digital library of public-domain books & audio.',
        searchUrlTemplate:
            'https://archive.org/search?query={query}+AND+mediatype:texts',
      ),
      profile: _publicDomainProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'manybooks',
        name: 'ManyBooks',
        domains: ['manybooks.net'],
        baseUrl: 'https://manybooks.net',
        family: AdapterEngineFamily.publicDomain,
        badgeColorValue: 0xFF5D4632,
        iconLetter: 'M',
        supportsEpub: true,
        description: 'Public-domain and free indie ebooks.',
        searchUrlTemplate: 'https://manybooks.net/search-book?search={query}',
      ),
      profile: _publicDomainProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'globalgrey',
        name: 'Global Grey',
        domains: ['globalgreyebooks.com'],
        baseUrl: 'https://www.globalgreyebooks.com',
        family: AdapterEngineFamily.publicDomain,
        badgeColorValue: 0xFF4B5563,
        iconLetter: 'G',
        supportsEpub: true,
        description: 'Free public-domain classic ebooks.',
      ),
      profile: _publicDomainProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'publicdomainlibrary',
        name: 'Public Domain Library',
        domains: ['publicdomainlibrary.org'],
        baseUrl: 'https://www.publicdomainlibrary.org',
        family: AdapterEngineFamily.publicDomain,
        badgeColorValue: 0xFF3F6212,
        iconLetter: 'P',
        supportsEpub: true,
        description: 'Curated public-domain book collection.',
      ),
      profile: _publicDomainProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'librivox',
        name: 'LibriVox',
        domains: ['librivox.org'],
        baseUrl: 'https://librivox.org',
        family: AdapterEngineFamily.publicDomain,
        badgeColorValue: 0xFF6B4226,
        iconLetter: 'L',
        description: 'Free public-domain audiobooks read by volunteers.',
        searchUrlTemplate:
            'https://librivox.org/search?q={query}&search_form=advanced',
      ),
      profile: _publicDomainProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'bdebooks',
        name: 'BD eBooks',
        domains: ['bdebooks.com'],
        baseUrl: 'https://bdebooks.com',
        family: AdapterEngineFamily.publicDomain,
        badgeColorValue: 0xFF8C2D2D,
        iconLetter: 'B',
        supportsEpub: true,
        description: 'Ebook catalog adapter.',
        searchUrlTemplate: 'https://bdebooks.com/?s={query}',
      ),
      profile: _catalogProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'cyrisia',
        name: 'Cyrisia (EPUB)',
        domains: ['cyrisia.com'],
        baseUrl: 'https://cyrisia.com',
        family: AdapterEngineFamily.publicDomain,
        badgeColorValue: 0xFF5D534A,
        iconLetter: 'C',
        supportsEpub: true,
        description: 'EPUB-first light novel catalog.',
      ),
      profile: _catalogProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'lnori',
        name: 'Lnori (EPUB)',
        domains: ['lnori.com'],
        baseUrl: 'https://lnori.com',
        family: AdapterEngineFamily.publicDomain,
        badgeColorValue: 0xFF2B2D35,
        iconLetter: 'L',
        supportsEpub: true,
        description: 'EPUB light novel index.',
      ),
      profile: _catalogProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'chikari',
        name: 'chikari.moe',
        domains: ['chikari.moe'],
        baseUrl: 'https://chikari.moe',
        family: AdapterEngineFamily.publicDomain,
        badgeColorValue: 0xFF1E5AA8,
        iconLetter: 'C',
        description: 'Community novel catalog.',
      ),
      profile: _catalogProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'atsumaru',
        name: 'Atsumaru',
        domains: ['atsu.moe'],
        baseUrl: 'https://atsu.moe',
        family: AdapterEngineFamily.novelCms,
        badgeColorValue: 0xFF2B2D35,
        iconLetter: 'A',
        description: 'Reader catalog (browse in-app for dynamic pages).',
        statusNote: 'Client-rendered site; open in the in-app browser.',
      ),
      profile: _mediaPortalProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'genztoons',
        name: 'Genz Toon',
        domains: ['genztoons.net'],
        baseUrl: 'https://genztoons.net',
        family: AdapterEngineFamily.novelCms,
        badgeColorValue: 0xFF3E2D5C,
        iconLetter: 'G',
        description: 'Serial & comic portal adapter.',
      ),
      profile: _mediaPortalProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'lunar',
        name: 'Lunar',
        domains: ['lunaranime.ru'],
        baseUrl: 'https://lunaranime.ru',
        family: AdapterEngineFamily.novelCms,
        badgeColorValue: 0xFF304B7A,
        iconLetter: 'L',
        description: 'Novel & media portal adapter.',
      ),
      profile: _mediaPortalProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'mgeko',
        name: 'Mgeko',
        domains: ['mgeko.cc'],
        baseUrl: 'https://www.mgeko.cc',
        family: AdapterEngineFamily.novelCms,
        badgeColorValue: 0xFF1F5D7A,
        iconLetter: 'M',
        description: 'Light novel & comic portal adapter.',
      ),
      profile: _mediaPortalProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'goodnovel',
        name: 'GoodNovel',
        domains: ['goodnovel.com'],
        baseUrl: 'https://www.goodnovel.com',
        family: AdapterEngineFamily.novelCms,
        badgeColorValue: 0xFFB83B6E,
        iconLetter: 'G',
        description:
            'Public free-preview chapters only; paywalls are never bypassed.',
        statusNote:
            'Public previews only — paid chapters require the official app.',
      ),
      profile: _mediaPortalProfile,
    ),
    const TemplateSourceAdapter(
      metadata: SourceSiteMetadata(
        id: 'sufficientvelocity',
        name: 'Sufficient Velocity',
        domains: ['sufficientvelocity.com'],
        baseUrl: 'https://forums.sufficientvelocity.com',
        family: AdapterEngineFamily.fanfic,
        badgeColorValue: 0xFF2B2D35,
        iconLetter: 'SV',
        description:
            'Listed separately in Discover; parsed by the XenForo threadmarks adapter.',
      ),
      profile: _mediaPortalProfile,
    ),
  ];
}
