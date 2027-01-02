import 'site_adapter.dart';

/// Modular clean-room adapter definitions for dedicated web-novel CMS portals
/// and machine-translation libraries.
///
/// Deliberately excludes known pirate-mirror clones (`novelfull.com`,
/// `allnovelfull.net`, `allnovel.org`, `readnovelfull.com`) and explicit
/// profanity mirror domains (`fucknovelpia.com`).
/// Sites that sit behind Cloudflare return an honest error or can be opened
/// inside the in-app WebView browser; anti-bot gates are never bypassed.
class NovelCmsAdapters {
  NovelCmsAdapters._();

  static const List<String> _cmsExcludeHrefPatterns = [
    '/search',
    '/genres',
    '/genre/',
    '/tag/',
    '/author/',
    '/login',
    '/register',
    '?page=',
    '/comments',
    '#comments',
  ];

  static const List<String> _cmsNoiseClasses = [
    'adsbygoogle',
    'ad-banner',
    'ad-slot',
    'ad-container',
    'chapter-nav',
    'btn-group',
    'unlock-buttons',
    'comments',
    'chapter-warning',
    'mtl-notice',
    'report-chapter',
  ];

  static const TemplateHtmlProfile _novelCmsProfile = TemplateHtmlProfile(
    titlePatterns: [
      r'''<h1[^>]+class=["'][^"']*\b(?:novel-title|book-title|tit|title)\b[^"']*["'][^>]*>''',
      r'''<h3[^>]+class=["'][^"']*\btitle\b[^"']*["'][^>]*>''',
      r'''<h1[^>]*>''',
    ],
    authorPatterns: [
      r'''<a[^>]+itemprop=["']author["'][^>]*>''',
      r'''<span[^>]+itemprop=["']author["'][^>]*>''',
      r'''<span[^>]+class=["'][^"']*\bauthor\b[^"']*["'][^>]*>''',
      r'''<a[^>]+class=["'][^"']*\bauthor\b[^"']*["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+class=["'][^"']*\b(?:desc-text|summary|synopsis|novel-summary|description|novel-desc|inner)\b[^"']*["'][^>]*>''',
      r'''<div[^>]+itemprop=["']description["'][^>]*>''',
    ],
    coverPatterns: [
      r'''<div[^>]+class=["'][^"']*\b(?:book|cover|novel-cover|pic|thumb)\b[^"']*["'][^>]*>''',
      r'''<figure[^>]+class=["'][^"']*\bcover\b[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<div[^>]+id=["'](?:list-chapter|chapterlist|chapter-list|idData)["'][^>]*>''',
      r'''<ul[^>]+id=["'](?:list-chapter|chapterlist|chapter-list|idData)["'][^>]*>''',
      r'''<ul[^>]+class=["'][^"']*\b(?:list-chapter|chapter-list|chapters-list|eplist|catalog|toc-list|chapters)\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\b(?:list-chapter|chapter-list|chapters-list|eplist|catalog|toc-list|chapters)\b[^"']*["'][^>]*>''',
    ],
    chapterExcludeHrefPatterns: _cmsExcludeHrefPatterns,
    chapterBodyPatterns: [
      r'''<div[^>]+id=["'](?:chr-content|chapter-content|chapter-c|chapter-container|chapter-body|reader-content|text-content|chp_raw|txt|showtxt|article|content)["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\b(?:cha-words|cha-content|chr-content|chr-c|chapter-content|chapter-c|chapter-container|chapter-inner|reading-content|chapter-body|story-body|reader-content|content-wrap|entry-content|text-content|showtxt|txt|par)\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'](?:[^"']*\s)?content(?:\s[^"']*)?["'][^>]*>''',
      r'''<article\b[^>]*>''',
    ],
    autoDetectReverseToc: true,
    stripNoiseClasses: _cmsNoiseClasses,
  );

  static const TemplateHtmlProfile _mtlProfile = TemplateHtmlProfile(
    titlePatterns: [
      r'''<h1[^>]+class=["'][^"']*\b(?:novel-title|title|book-title)\b[^"']*["'][^>]*>''',
      r'''<h1[^>]*>''',
    ],
    authorPatterns: [
      r'''<a[^>]+itemprop=["']author["'][^>]*>''',
      r'''<span[^>]+itemprop=["']author["'][^>]*>''',
      r'''<span[^>]+class=["'][^"']*\bauthor\b[^"']*["'][^>]*>''',
      r'''<a[^>]+class=["'][^"']*\bauthor\b[^"']*["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+class=["'][^"']*\b(?:novel-desc|description|summary|synopsis|desc-text|novel-summary)\b[^"']*["'][^>]*>''',
      r'''<div[^>]+itemprop=["']description["'][^>]*>''',
    ],
    coverPatterns: [
      r'''<div[^>]+class=["'][^"']*\b(?:novel-cover|cover|thumb|book|pic)\b[^"']*["'][^>]*>''',
      r'''<figure[^>]+class=["'][^"']*\bcover\b[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<div[^>]+id=["'](?:list-chapter|chapterlist|chapter-list|idData)["'][^>]*>''',
      r'''<ul[^>]+id=["'](?:list-chapter|chapterlist|chapter-list|idData)["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\b(?:list-chapter|chapter-list|chapters-list|eplist|catalog|toc-list|chapters)\b[^"']*["'][^>]*>''',
      r'''<ul[^>]+class=["'][^"']*\b(?:list-chapter|chapter-list|chapters-list|eplist|catalog|toc-list|chapters)\b[^"']*["'][^>]*>''',
    ],
    chapterExcludeHrefPatterns: _cmsExcludeHrefPatterns,
    chapterBodyPatterns: [
      r'''<div[^>]+id=["'](?:chapter-content|chr-content|chapter-c|chapter-container|chapter-body|reader-content|text-content|chp_raw|txt|showtxt|article|content)["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\b(?:cha-words|cha-content|chapter-body|chapter-content|chr-content|chr-c|chapter-c|chapter-container|par|reader-content|content-wrap|entry-content|chapter-inner|text-content|reading-content|story-body|showtxt|txt)\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'](?:[^"']*\s)?content(?:\s[^"']*)?["'][^>]*>''',
      r'''<article\b[^>]*>''',
    ],
    autoDetectReverseToc: true,
    stripNoiseClasses: [
      ..._cmsNoiseClasses,
      'recommends',
      'chapternav',
      'guide-message',
      'novel-stats',
      'novel-list',
    ],
  );

  // Scoped profile adding Ranobes' DLE markup (`#arrticle`, `.text`,
  // `#dle-content`) without affecting unrelated CMS portals.
  static const TemplateHtmlProfile _ranobesProfile = TemplateHtmlProfile(
    titlePatterns: [
      r'''<h1[^>]+class=["'][^"']*\b(?:novel-title|book-title|tit|title)\b[^"']*["'][^>]*>''',
      r'''<h3[^>]+class=["'][^"']*\btitle\b[^"']*["'][^>]*>''',
      r'''<h1[^>]*>''',
    ],
    authorPatterns: [
      r'''<a[^>]+itemprop=["']author["'][^>]*>''',
      r'''<span[^>]+itemprop=["']author["'][^>]*>''',
      r'''<span[^>]+class=["'][^"']*\bauthor\b[^"']*["'][^>]*>''',
      r'''<a[^>]+class=["'][^"']*\bauthor\b[^"']*["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+class=["'][^"']*\b(?:desc-text|summary|synopsis|novel-summary|description|novel-desc|inner)\b[^"']*["'][^>]*>''',
      r'''<div[^>]+itemprop=["']description["'][^>]*>''',
    ],
    coverPatterns: [
      r'''<div[^>]+class=["'][^"']*\b(?:book|cover|novel-cover|pic|thumb)\b[^"']*["'][^>]*>''',
      r'''<figure[^>]+class=["'][^"']*\bcover\b[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<div[^>]+id=["'](?:list-chapter|chapterlist|chapter-list|idData)["'][^>]*>''',
      r'''<ul[^>]+id=["'](?:list-chapter|chapterlist|chapter-list|idData)["'][^>]*>''',
      r'''<ul[^>]+class=["'][^"']*\b(?:list-chapter|chapter-list|chapters-list|eplist|catalog|toc-list|chapters)\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\b(?:list-chapter|chapter-list|chapters-list|eplist|catalog|toc-list|chapters)\b[^"']*["'][^>]*>''',
    ],
    chapterExcludeHrefPatterns: _cmsExcludeHrefPatterns,
    chapterBodyPatterns: [
      r'''<div[^>]+id=["']arrticle["'][^>]*>''',
      r'''<div[^>]+id=["'](?:chr-content|chapter-content|chapter-c|chapter-container|chapter-body|reader-content|text-content|chp_raw|txt|showtxt|article|content)["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\b(?:cha-words|cha-content|chr-content|chr-c|chapter-content|chapter-c|chapter-container|chapter-inner|reading-content|chapter-body|story-body|reader-content|content-wrap|entry-content|text-content|showtxt|txt|par)\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'](?:[^"']*\s)?(?:content|text)(?:\s[^"']*)?["'][^>]*>''',
      r'''<div[^>]+id=["']dle-content["'][^>]*>''',
      r'''<article\b[^>]*>''',
    ],
    autoDetectReverseToc: true,
    stripNoiseClasses: _cmsNoiseClasses,
  );

  static TemplateSourceAdapter _cms({
    required String id,
    required String name,
    required String domain,
    List<String> extraDomains = const [],
    int color = 0xFF334E68,
    String? letter,
    bool mtl = false,
    bool favorite = false,
    String? note,
    TemplateHtmlProfile? profile,
  }) =>
      TemplateSourceAdapter(
        metadata: SourceSiteMetadata(
          id: id,
          name: name,
          domains: [domain, ...extraDomains],
          baseUrl: 'https://$domain',
          family: AdapterEngineFamily.novelCms,
          badgeColorValue: color,
          iconLetter: letter,
          isFavoriteDefault: favorite,
          description: mtl
              ? 'Machine-translated web novel portal adapter.'
              : 'Web novel CMS portal adapter.',
          searchUrlTemplate: 'https://$domain/search?keyword={query}',
          statusNote: note,
        ),
        profile: profile ?? (mtl ? _mtlProfile : _novelCmsProfile),
      );

  static final List<SourceSiteAdapter> all = [
    // Top picks
    _cms(id: 'botitranslation', name: 'BOTI Translation', domain: 'botitranslation.com', color: 0xFF432344, favorite: true),
    _cms(id: 'fanmtl', name: 'FanMTL', domain: 'fanmtl.com', color: 0xFF28536B, mtl: true, favorite: true),
    _cms(id: 'freewebnovel', name: 'Free Web Novel', domain: 'freewebnovel.com', color: 0xFFD48824, favorite: true),
    _cms(id: 'novelarrow', name: 'Novel Arrow', domain: 'novelarrow.com', color: 0xFF3D3828, favorite: true),
    _cms(
      id: 'novelbuddy',
      name: 'NovelBuddy',
      domain: 'novelbuddy.io',
      extraDomains: ['novelbuddy.me'],
      color: 0xFF6B3FA0,
      favorite: true,
      note: 'May require in-app WebView if JS-rendered.',
    ),
    _cms(id: 'novelping', name: 'NovelPing', domain: 'novelping.com', color: 0xFFA63D2F, favorite: true),
    _cms(id: 'novgo', name: 'NovGo', domain: 'novgo.net', color: 0xFF234E70, favorite: true),
    _cms(
      id: 'wtr-lab',
      name: 'WTR-Lab',
      domain: 'wtr-lab.com',
      color: 0xFF2A3B4C,
      mtl: true,
      favorite: true,
      note: 'Uses client-side rendering; open in browser if needed.',
    ),

    // Directory portals
    _cms(id: 'akknovel', name: 'AkkNovel', domain: 'akknovel.com', color: 0xFF5A4632),
    _cms(id: 'allnovelupdates', name: 'All Novel Updates', domain: 'allnovelupdates.com', color: 0xFF1F5E5B),
    _cms(id: 'asianovel', name: 'AsianNovel', domain: 'asianovel.net', color: 0xFFB83B5E),
    _cms(id: 'beastnovels', name: 'Beast Novels', domain: 'beastnovels.com', color: 0xFF5C3A21),
    _cms(id: 'goldennovel', name: 'Golden Novel', domain: 'goldennovel.com', color: 0xFFBA8B32),
    _cms(id: 'libread', name: 'LibRead', domain: 'libread.com', color: 0xFF0E7C7B),
    _cms(id: 'lightnovelheaven', name: 'Light Novel Heaven', domain: 'lightnovelheaven.com', color: 0xFF1E4E79),
    _cms(
      id: 'lightnovelpub',
      name: 'Light Novel Pub',
      domain: 'lightnovelpub.me',
      color: 0xFF1B525A,
      note: 'Often Cloudflare-gated; browse in-app if blocked.',
    ),
    _cms(id: 'lncrawler', name: 'LNCrawler', domain: 'lncrawler.monster', color: 0xFF5E4A36),
    _cms(id: 'lnmtl', name: 'LNMTL', domain: 'lnmtl.com', color: 0xFF4B3880, mtl: true),
    _cms(id: 'mtlbooks', name: 'MTL Books', domain: 'mtlbooks.com', color: 0xFF6B42C2, mtl: true),
    _cms(id: 'mtlnovel', name: 'MTL Novel', domain: 'mtlnovel.me', color: 0xFF2D333B, mtl: true),
    _cms(id: 'mtlverse', name: 'MTL Verse', domain: 'mtlverse.com', color: 0xFF4D4035, mtl: true),
    _cms(id: 'mtlwuxia', name: 'MTL Wuxia', domain: 'mtlwuxia.com', color: 0xFF332859, mtl: true),
    _cms(id: 'mvlempyr', name: 'MVLEMPYR', domain: 'mvlempyr.io', color: 0xFF3E2C5E),
    _cms(id: 'nobadnovel', name: 'No Bad Novel', domain: 'nobadnovel.com', color: 0xFF61472E),
    _cms(id: 'novelah', name: 'Novelah', domain: 'novelah.net', color: 0xFF4E4034),
    _cms(id: 'novelarchive', name: 'Novel Archive', domain: 'novelarchive.cc', color: 0xFF2B2D42),
    _cms(id: 'novelcool', name: 'NovelCool', domain: 'novelcool.com', color: 0xFF6E2142),
    _cms(id: 'noveldex', name: 'NovelDex', domain: 'noveldex.io', color: 0xFF3D3428),
    _cms(
      id: 'novelfire',
      name: 'Novel Fire',
      domain: 'novelfire.net',
      color: 0xFF8C2D23,
      note: 'May require in-app WebView if Cloudflare-gated.',
    ),
    _cms(id: 'novelhall', name: 'NovelHall', domain: 'novelhall.com', color: 0xFF4F4030),
    _cms(id: 'novelhi', name: 'NovelHi', domain: 'novelhi.com', color: 0xFF2D4356),
    _cms(id: 'novelito', name: 'Novelito', domain: 'noveli.to', color: 0xFF4C2A85),
    _cms(id: 'novelib', name: 'Novelib', domain: 'novelib.com', color: 0xFFB85D19),
    _cms(id: 'novelight', name: 'Novelight', domain: 'novelight.net', color: 0xFF2A5A46),
    _cms(id: 'novellib', name: 'Novel Lib', domain: 'novellib.online', color: 0xFF53288C),
    _cms(id: 'novellive', name: 'Novel Live', domain: 'novellive.app', color: 0xFF1A4F48),
    _cms(id: 'novellume', name: 'NovelLume', domain: 'novellume.com', color: 0xFF22577A),
    _cms(id: 'novellunar', name: 'Novellunar', domain: 'novellunar.com', color: 0xFF263B6B),
    _cms(id: 'novelmulti', name: 'Novelmulti', domain: 'novelmulti.com', color: 0xFF23426B),
    _cms(id: 'novelnice', name: 'NovelNice', domain: 'novelnice.com', color: 0xFF345E99),
    _cms(id: 'novelnuku', name: 'Novelnuku', domain: 'novelnuku.com', color: 0xFF253A57),
    _cms(id: 'novelphoenix', name: 'Novel Phoenix', domain: 'novelphoenix.com', color: 0xFF6B3F22),
    _cms(id: 'novelrare', name: 'NovelRare', domain: 'novelrare.com', color: 0xFF662444),
    _cms(id: 'novelroll', name: 'NovelRoll', domain: 'novelroll.com', color: 0xFF2B2D35),
    _cms(id: 'novelverse', name: 'NovelVerse', domain: 'novelverse.online', color: 0xFF2A2E35),

    // Additional English P–X portals (readnovelfull.com intentionally excluded)
    _cms(
      id: 'ranobes',
      name: 'Ranobes',
      domain: 'ranobes.net',
      color: 0xFF2B4E73,
      note: 'Often Cloudflare-gated; browse in-app if direct fetch is blocked.',
      profile: _ranobesProfile,
    ),
    _cms(
      id: 'ranobes-top',
      name: 'Ranobes (Top)',
      domain: 'ranobes.top',
      color: 0xFF1F3D5C,
      note: 'Mirror domain for Ranobes; browse in-app if Cloudflare-gated.',
      profile: _ranobesProfile,
    ),
    _cms(id: 'readnovel-eu', name: 'ReadNovel EU', domain: 'readnovel.eu', color: 0xFF3E4C59),
    _cms(id: 'readonlinefreebook', name: 'ReadOnlineFreeBook', domain: 'readonlinefreebook.com', color: 0xFF5D4632),
    _cms(id: 'readrealms', name: 'NovelRealms', domain: 'readrealms.com', color: 0xFF4B3880),
    _cms(id: 'skynovelvault', name: 'SkyNovel Vault', domain: 'skynovelvault.com', color: 0xFF1E5AA8),
    _cms(id: 'sonicmtl', name: 'SonicMTL', domain: 'sonicmtl.com', color: 0xFF28536B, mtl: true),
    _cms(id: 'thenovel', name: 'TheNovel', domain: 'thenovel.net', color: 0xFF334155),
    _cms(id: 'universalnovel', name: 'Universal Novel', domain: 'universalnovel.com', color: 0xFF2A5A46),
    _cms(id: 'willothewisp', name: "Will o' the Wisp", domain: 'willothewisp.to', color: 0xFF4A3F5C),
    _cms(id: 'wuxia-city', name: 'Wuxia City', domain: 'wuxia.city', color: 0xFF6B3F22),
    _cms(id: 'wuxia-click', name: 'WuxiaClick', domain: 'wuxia.click', color: 0xFF8C2D23),
    _cms(id: 'wuxiaspot', name: 'WuxiaSpot', domain: 'wuxiaspot.com', color: 0xFF3D3428),
    _cms(id: 'wuxiatranslate', name: 'WuxiaTranslate', domain: 'wuxiatranslate.com', color: 0xFF5C3A21),
    _cms(id: 'xnovel', name: 'Xnovel', domain: 'xnovel.me', color: 0xFF2D333B),
  ];
}
