import '../source_plugin.dart';

/// Modular WordPress / Madara / LightNovel-WP translation blog plugins covering
/// the community translator sites shown in the user's reference screenshots.
///
/// Each site lives as a self-contained declarative descriptor sharing clean-room
/// selector profiles so updates to one WordPress theme never break another.
class WordPressNovelPlugins {
  WordPressNovelPlugins._();

  static const DeclarativeHtmlProfile _madaraProfile = DeclarativeHtmlProfile(
    titlePatterns: [
      r'''<div[^>]+class=["'][^"']*\bpost-title\b[^"']*["'][^>]*>''',
      r'''<h1[^>]+class=["'][^"']*\bentry-title\b[^"']*["'][^>]*>''',
      r'''<h1[^>]*>''',
    ],
    authorPatterns: [
      r'''<div[^>]+class=["'][^"']*\bauthor-content\b[^"']*["'][^>]*>''',
      r'''<span[^>]+class=["'][^"']*\bauthor\b[^"']*["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+class=["'][^"']*\bsummary__content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bdescription-summary\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bentry-content_wrap\b[^"']*["'][^>]*>''',
    ],
    coverPatterns: [
      r'''<div[^>]+class=["'][^"']*\bsummary_image\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bthumb\b[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<ul[^>]+class=["'][^"']*\bmain\b[^"']*\bversion-chap\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\blisting-chapters_wrap\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\beplister\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bchapter-list\b[^"']*["'][^>]*>''',
    ],
    chapterBodyPatterns: [
      r'''<div[^>]+class=["'][^"']*\breading-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\btext-left\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bepcontent\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bentry-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bpost-content\b[^"']*["'][^>]*>''',
    ],
    reverseToc: true,
    stripNoiseClasses: [
      'sharedaddy',
      'code-block',
      'ad-slot',
      'wp-post-navigation',
      'c-blog-post__footer',
      'comments-area',
    ],
  );

  static const DeclarativeHtmlProfile _wpBlogProfile = DeclarativeHtmlProfile(
    titlePatterns: [
      r'''<h1[^>]+class=["'][^"']*\bentry-title\b[^"']*["'][^>]*>''',
      r'''<h1[^>]+class=["'][^"']*\bpost-title\b[^"']*["'][^>]*>''',
      r'''<h3[^>]+class=["'][^"']*\bpost-title\b[^"']*["'][^>]*>''',
      r'''<h1[^>]*>''',
    ],
    authorPatterns: [
      r'''<span[^>]+class=["'][^"']*\bauthor\b[^"']*["'][^>]*>''',
      r'''<a[^>]+rel=["']author["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+class=["'][^"']*\bsynopsis\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bnovel-info\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bentry-content\b[^"']*["'][^>]*>''',
    ],
    coverPatterns: [
      r'''<div[^>]+class=["'][^"']*\bpost-thumbnail\b[^"']*["'][^>]*>''',
      r'''<figure[^>]+class=["'][^"']*\bwp-block-image\b[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<div[^>]+class=["'][^"']*\bchapter-list\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bentry-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bpost-body\b[^"']*["'][^>]*>''',
      r'''<article\b[^>]*>''',
    ],
    chapterBodyPatterns: [
      r'''<div[^>]+class=["'][^"']*\bchapter-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bentry-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bpost-body\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bpost-content\b[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\btext-content\b[^"']*["'][^>]*>''',
      r'''<article\b[^>]*>''',
    ],
    stripNoiseClasses: [
      'sharedaddy',
      'jp-relatedposts',
      'code-block',
      'wpa',
      'comments-area',
      'post-navigation',
      'nav-links',
    ],
  );

  static DeclarativeHtmlPlugin _wp({
    required String id,
    required String name,
    required String domain,
    int color = 0xFF4A5568,
    String? letter,
    bool madara = false,
    String? baseUrl,
    String? searchUrlTemplate,
    String? note,
  }) =>
      DeclarativeHtmlPlugin(
        metadata: SourcePluginMetadata(
          id: id,
          name: name,
          domains: [domain],
          baseUrl: baseUrl ?? 'https://$domain',
          family: SourcePluginFamily.wordpress,
          badgeColorValue: color,
          iconLetter: letter,
          description: madara
              ? 'Madara / LightNovel-WP translation portal plugin.'
              : 'WordPress / blog translation plugin.',
          searchUrlTemplate: searchUrlTemplate ?? 'https://$domain/?s={query}',
          statusNote: note,
        ),
        profile: madara ? _madaraProfile : _wpBlogProfile,
      );

  static final List<SourcePlugin> all = [
    _wp(id: 'bcnovels', name: 'BC Novels', domain: 'bcnovels.com', color: 0xFFB85D79, madara: true),
    _wp(id: 'brightnovels', name: 'Bright Novels', domain: 'brightnovels.com', color: 0xFF5D4D3B),
    _wp(id: 'capriciousonline', name: 'Capricious Online', domain: 'capriciousonline.wordpress.com', color: 0xFF4B443B),
    _wp(id: 'celtytranslates', name: 'Celty Translates', domain: 'celtytranslates.wordpress.com', color: 0xFF514338),
    _wp(id: 'cherrymist', name: 'Cherry Mist', domain: 'cherrymist.cafe', color: 0xFFB54D61, madara: true),
    _wp(id: 'chrysanthemumgarden', name: 'Chrysanthemum Garden', domain: 'chrysanthemumgarden.com', color: 0xFF6B4C3B),
    _wp(id: 'chrysanthemumgarden-org', name: 'Chrysanthemum Garden (Archive)', domain: 'chrysanthemumgarden.org', color: 0xFF8C6239),
    _wp(id: 'ckandawrites', name: 'CKandaWrites', domain: 'ckandawrites.online', color: 0xFF4C2A69),
    _wp(id: 'creativenovels', name: 'Creative Novels', domain: 'creativenovels.com', color: 0xFF4F5D2F, madara: true),
    _wp(id: 'crimsonscrolls', name: 'CrimsonScrolls', domain: 'crimsonscrolls.net', color: 0xFF7A1C1C),
    _wp(id: 'divinedaolibrary', name: 'Divine Dao Library', domain: 'divinedaolibrary.com', color: 0xFF3E3524),
    _wp(id: 'dragonholictranslations', name: 'Dragonholic Translations', domain: 'dragonholictranslations.com', color: 0xFF2B2D42, madara: true),
    _wp(id: 'duskblossoms', name: 'Dusk Blossoms', domain: 'duskblossoms.com', color: 0xFF9C5E74),
    _wp(id: 'eternalune', name: 'Eternalune', domain: 'eternalune.com', color: 0xFF8D6E7B),
    _wp(id: 'fenrirealm', name: 'Fenrir Realm', domain: 'fenrirealm.com', color: 0xFF4A4E29),
    _wp(id: 'foxaholic', name: 'Foxaholic', domain: 'foxaholic.com', color: 0xFFC25E2E, madara: true),
    _wp(id: 'futiledevices', name: 'Futile Devices Scans', domain: 'futiledevices.blog', color: 0xFF3D3D47),
    _wp(id: 'genesistudio', name: 'Genesis Studio', domain: 'genesistudio.com', color: 0xFF4D3F31),
    _wp(id: 'goblinshelf', name: 'Goblin Shelf', domain: 'goblinshelf.com', color: 0xFF3B6B35),
    _wp(id: 'gooseberrytl', name: 'Gooseberry TL', domain: 'gooseberrytl.wordpress.com', color: 0xFF2E5D8B),
    _wp(id: 'hanareads', name: 'HanaReads', domain: 'hanareads.fun', color: 0xFF7E3A5E),
    _wp(id: 'hangukhub', name: 'HangukHub', domain: 'hangukhub.com', color: 0xFF493A6E),
    _wp(id: 'hangulplanet', name: 'HangulPlanet', domain: 'hangulplanet.com', color: 0xFF2B5B84),
    _wp(id: 'hanhuahub', name: 'HanhuaHub', domain: 'hanhuahub.com', color: 0xFF364968),
    _wp(id: 'hololonovels', name: 'Hololo Novels', domain: 'hololonovels.com', color: 0xFF9E5A78),
    _wp(id: 'jadescrolls', name: 'JadeScrolls', domain: 'jadescrolls.com', color: 0xFF1F6E6C),
    _wp(id: 'knoxt', name: 'KnoxT', domain: 'knoxt.space', color: 0xFF8C5327, madara: true),
    _wp(id: 'lightnovelstranslations', name: 'Light Novel Translations', domain: 'lightnovelstranslations.com', color: 0xFF563473),
    _wp(id: 'lotusscribe', name: 'LotusScribe', domain: 'lotusscribe.com', color: 0xFF2C6E73),
    _wp(id: 'lullobox', name: 'Lullobox', domain: 'lullobox.com', color: 0xFF4D3F33),
    _wp(id: 'lumostories', name: 'Lumo Stories', domain: 'lumostories.com', color: 0xFF3B3054),
    _wp(id: 'lunoxscans', name: 'Lunox Novels', domain: 'lunoxscans.com', color: 0xFF2E3440, madara: true),
    _wp(id: 'maplesantl', name: "Maple's TL", domain: 'maplesantl.com', color: 0xFFB84C27),
    _wp(id: 'mayourdreamscometrue', name: 'May Our Dreams Come True', domain: 'mayourdreamscometrue.wordpress.com', color: 0xFF544332),
    _wp(id: 'mochistar', name: 'MochiStar Cafe', domain: 'mochistar.org', color: 0xFF9E6B8A),
    _wp(id: 'moonwhalecove', name: 'Moonwhale Cove', domain: 'moonwhalecove.com', color: 0xFF5C6B8A),
    _wp(id: 'nineheavens', name: 'Nine Heavens', domain: 'nineheavens.org', color: 0xFF1F3A5F),
    _wp(id: 'noodlebrainsquad', name: 'Noodle Brain Squad', domain: 'noodlebrainsquad.org', color: 0xFF3D5A80),
    _wp(id: 'novelrift', name: 'NovelRift', domain: 'novelrift.com', color: 0xFF2E5C6E),
    _wp(id: 'novelshaven', name: 'Novels Haven', domain: 'novelshaven.com', color: 0xFF1E5AA8),
    _wp(id: 'novelsworld', name: 'Novels World', domain: 'novelsworld.org', color: 0xFFC2641E),
    _wp(id: 'novelvibes', name: 'NovelVibes', domain: 'novelvibes.com', color: 0xFF5B3766),
    _wp(id: 'panda-translations', name: 'Panda Translations', domain: 'panda-translations.com', color: 0xFF5F533D),
    _wp(id: 'penguin-squad', name: 'Penguin Squad', domain: 'penguin-squad.com', color: 0xFF2B3A4E),
    _wp(id: 'rainbow-reads', name: "Rainbow Mushroom's Reads", domain: 'rainbow-reads.com', color: 0xFF7B4397),
    _wp(id: 'randomtranslator', name: 'Random Translator', domain: 'randomtranslator.com', color: 0xFF4A5568),
    _wp(id: 'razure', name: 'Razure', domain: 'razure.org', color: 0xFF1F4E79),
    _wp(id: 'roliascan', name: 'RoliaScan', domain: 'roliascan.com', color: 0xFF3E2C5E, madara: true),
    _wp(id: 'scrollerspub', name: 'Scrollers Pub', domain: 'scrollerspub.com', color: 0xFF6B4226),
    _wp(id: 'secondlifetranslations', name: 'Second Life Translations', domain: 'secondlifetranslations.com', color: 0xFF2C6E73),
    _wp(id: 'shmtranslations', name: 'SHMTranslations', domain: 'shmtranslations.com', color: 0xFF4D3F31),
    _wp(id: 'shynovels', name: 'Shy Novels', domain: 'shynovels.com', color: 0xFF8E5A7B),
    _wp(id: 'skydemonorder', name: 'Sky Demon Order', domain: 'skydemonorder.com', color: 0xFF2B2D42, madara: true),
    _wp(id: 'soafp', name: 'SOAFP', domain: 'soafp.com', color: 0xFF364968),
    _wp(id: 'storyseedling', name: 'Story Seedling', domain: 'storyseedling.com', color: 0xFF3B6B35),
    _wp(id: 'tapon', name: 'Tapon', domain: 'tapon.com', color: 0xFF5D4632),
    _wp(id: 'teanovel', name: 'TeaNovel', domain: 'teanovel.com', color: 0xFF4F5D2F),
    _wp(id: 'transcendentaltls', name: 'Transcendental Translations', domain: 'transcendentaltls.com', color: 0xFF4C2A69),
    _wp(id: 'translation-harish-id', name: 'Harish Web Novel Translation', domain: 'translation.harish.id', color: 0xFF2D5A4B),
    _wp(
      id: 'vagabondstoryteller',
      name: 'Vagabond Storyteller',
      domain: 'vagabondstoryteller.blogspot.com',
      color: 0xFF8C5327,
      searchUrlTemplate: 'https://vagabondstoryteller.blogspot.com/search?q={query}',
      note: 'Hosted on Blogger / Blogspot; uses .post-body extraction.',
    ),
    _wp(id: 'velicresrealm', name: 'Velicres Realm', domain: 'velicresrealm.com', color: 0xFF53288C),
    _wp(id: 'wetriedtls', name: 'We Tried TLS', domain: 'wetriedtls.com', color: 0xFF1F3A5F),
    _wp(id: 'woopread', name: 'WoopRead', domain: 'woopread.com', color: 0xFF22577A, madara: true),
    _wp(id: 'wordrain69', name: 'WordRain', domain: 'wordrain69.com', color: 0xFF5B3766, madara: true),
    _wp(id: 'wordstotellfeelingstoshow', name: 'Words To Tell Feelings To Show', domain: 'wordstotellfeelingstoshow.com', color: 0xFF9C5E74),
    _wp(id: 'xoxonovels', name: 'XOXO Novels', domain: 'xoxonovels.com', color: 0xFFB85D79),
  ];
}
