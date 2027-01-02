import '../../adapters/fanfic_adapters.dart';
import '../../web_novel_importer.dart';
import '../source_plugin.dart';

/// Modular plugin wrappers around the specialized core & fanfiction adapters
/// so every existing parser participates cleanly in [SourcePluginRegistry]
/// without duplicating parsing code or breaking tests.
class CoreSitePlugins {
  CoreSitePlugins._();

  static final List<SourcePlugin> all = [
    AdapterSourcePlugin(
      adapter: DemoSourceAdapter(),
      metadata: SourcePluginMetadata(
        id: 'demo',
        name: 'Offline Demo Feed',
        domains: ['demo://signal-horizon'],
        baseUrl: 'demo://signal-horizon',
        family: SourcePluginFamily.core,
        badgeColorValue: 0xFF9C6635,
        iconLetter: 'D',
        isFavoriteDefault: true,
        description: 'Built-in offline sample feed for testing import & reader flows.',
      ),
    ),
    AdapterSourcePlugin(
      adapter: ProjectGutenbergAdapter(),
      metadata: SourcePluginMetadata(
        id: 'gutenberg',
        name: 'Project Gutenberg',
        domains: ['gutenberg.org'],
        baseUrl: 'https://www.gutenberg.org',
        family: SourcePluginFamily.publicDomain,
        badgeColorValue: 0xFF2D5A4B,
        iconLetter: 'G',
        isFavoriteDefault: true,
        supportsEpub: true,
        description: 'Public-domain classics imported directly as clean EPUB 3 files.',
        searchUrlTemplate: 'https://www.gutenberg.org/ebooks/search/?query={query}',
      ),
    ),
    AdapterSourcePlugin(
      adapter: StandardEbooksAdapter(),
      metadata: SourcePluginMetadata(
        id: 'standardebooks',
        name: 'Standard Ebooks',
        domains: ['standardebooks.org'],
        baseUrl: 'https://standardebooks.org',
        family: SourcePluginFamily.publicDomain,
        badgeColorValue: 0xFF3B4D61,
        iconLetter: 'S',
        supportsEpub: true,
        description: 'Typography-polished public-domain EPUB editions.',
        searchUrlTemplate: 'https://standardebooks.org/ebooks?query={query}',
      ),
    ),
    AdapterSourcePlugin(
      adapter: RoyalRoadAdapter(),
      metadata: SourcePluginMetadata(
        id: 'royalroad',
        name: 'Royal Road',
        domains: ['royalroad.com'],
        baseUrl: 'https://www.royalroad.com',
        family: SourcePluginFamily.core,
        badgeColorValue: 0xFF284B63,
        iconLetter: 'R',
        isFavoriteDefault: true,
        description: 'Original web fiction, LitRPG, and progression fantasy.',
        searchUrlTemplate: 'https://www.royalroad.com/fictions/search?title={query}',
      ),
    ),
    AdapterSourcePlugin(
      adapter: ScribbleHubAdapter(),
      metadata: SourcePluginMetadata(
        id: 'scribblehub',
        name: 'Scribble Hub',
        domains: ['scribblehub.com'],
        baseUrl: 'https://www.scribblehub.com',
        family: SourcePluginFamily.core,
        badgeColorValue: 0xFF4A3F5C,
        iconLetter: 'S',
        isFavoriteDefault: true,
        description: 'Original web novels and community serials.',
        statusNote: 'Often Cloudflare-gated; browse in-app if direct fetch is blocked.',
        searchUrlTemplate:
            'https://www.scribblehub.com/?s={query}&post_type=fictionposts',
      ),
    ),
    AdapterSourcePlugin(
      adapter: OtwArchiveAdapter(),
      metadata: SourcePluginMetadata(
        id: 'otw-archive',
        name: 'Archive of Our Own',
        domains: OtwArchiveAdapter.supportedDomains,
        baseUrl: 'https://archiveofourown.org',
        family: SourcePluginFamily.fanfic,
        badgeColorValue: 0xFF7A2626,
        iconLetter: 'A',
        isFavoriteDefault: true,
        description:
            'AO3 & OTW-compatible archives (SquidgeWorld, Ad Astra, CFA, Superlove).',
        searchUrlTemplate:
            'https://archiveofourown.org/works/search?work_search%5Bquery%5D={query}',
      ),
    ),
    AdapterSourcePlugin(
      adapter: XenForoAdapter(),
      metadata: SourcePluginMetadata(
        id: 'xenforo',
        name: 'SpaceBattles',
        domains: XenForoAdapter.supportedDomains,
        baseUrl: 'https://forums.spacebattles.com',
        family: SourcePluginFamily.fanfic,
        badgeColorValue: 0xFF1F3A5F,
        iconLetter: 'SB',
        description:
            'XenForo threadmarks (SpaceBattles, Sufficient Velocity, QQ, AltHistory, The Sietch).',
      ),
    ),
    AdapterSourcePlugin(
      adapter: FanFictionNetAdapter(),
      metadata: SourcePluginMetadata(
        id: 'fanfictionnet',
        name: 'FanFiction.Net',
        domains: ['fanfiction.net', 'fictionpress.com'],
        baseUrl: 'https://www.fanfiction.net',
        family: SourcePluginFamily.fanfic,
        badgeColorValue: 0xFF2B4E9B,
        iconLetter: 'F',
        description: 'FanFiction.Net & FictionPress public story pages.',
        statusNote: 'Often Cloudflare-gated; never bypassed automatically.',
      ),
    ),
    AdapterSourcePlugin(
      adapter: EFictionAdapter(),
      metadata: SourcePluginMetadata(
        id: 'efiction',
        name: 'eFiction Archives',
        domains: EFictionAdapter.supportedDomains,
        baseUrl: 'https://www.siye.co.uk',
        family: SourcePluginFamily.fanfic,
        badgeColorValue: 0xFF4B5563,
        iconLetter: 'eF',
        description: '30+ active viewstory.php community archives.',
      ),
    ),
    AdapterSourcePlugin(
      adapter: FimFictionAdapter(),
      metadata: SourcePluginMetadata(
        id: 'fimfiction',
        name: 'FIMFiction',
        domains: ['fimfiction.net'],
        baseUrl: 'https://www.fimfiction.net',
        family: SourcePluginFamily.fanfic,
        badgeColorValue: 0xFF5A4E7C,
        iconLetter: 'FM',
        description: 'Community fiction archive.',
      ),
    ),
    AdapterSourcePlugin(
      adapter: WattpadAdapter(),
      metadata: SourcePluginMetadata(
        id: 'wattpad',
        name: 'Wattpad',
        domains: ['wattpad.com'],
        baseUrl: 'https://www.wattpad.com',
        family: SourcePluginFamily.fanfic,
        badgeColorValue: 0xFFFF500A,
        iconLetter: 'W',
        description: 'Public Wattpad stories and chapters.',
        statusNote: 'Only publicly accessible chapters are imported.',
      ),
    ),
    AdapterSourcePlugin(
      adapter: TthFanficAdapter(),
      metadata: SourcePluginMetadata(
        id: 'tthfanfic',
        name: 'Twisting the Hellmouth',
        domains: ['tthfanfic.org'],
        baseUrl: 'https://www.tthfanfic.org',
        family: SourcePluginFamily.fanfic,
        badgeColorValue: 0xFF4F4640,
        iconLetter: 'T',
        description: 'Public crossover fiction archive.',
      ),
    ),
    AdapterSourcePlugin(
      adapter: QuotevAdapter(),
      metadata: SourcePluginMetadata(
        id: 'quotev',
        name: 'Quotev',
        domains: ['quotev.com'],
        baseUrl: 'https://www.quotev.com',
        family: SourcePluginFamily.fanfic,
        badgeColorValue: 0xFF3A5A40,
        iconLetter: 'Q',
        description: 'Public stories hosted on Quotev.',
      ),
    ),
    AdapterSourcePlugin(
      adapter: SyosetuAdapter(),
      metadata: SourcePluginMetadata(
        id: 'syosetu',
        name: 'Syosetu (小説家になろう)',
        domains: ['syosetu.com'],
        baseUrl: 'https://syosetu.com',
        language: 'ja',
        family: SourcePluginFamily.core,
        badgeColorValue: 0xFF2C5F78,
        iconLetter: 'な',
        description: 'Japanese web novel serialization portal.',
        searchUrlTemplate: 'https://yomou.syosetu.com/search.php?word={query}',
      ),
    ),
    AdapterSourcePlugin(
      adapter: KakuyomuAdapter(),
      metadata: SourcePluginMetadata(
        id: 'kakuyomu',
        name: 'Kakuyomu (カクヨム)',
        domains: ['kakuyomu.jp'],
        baseUrl: 'https://kakuyomu.jp',
        language: 'ja',
        family: SourcePluginFamily.core,
        badgeColorValue: 0xFF366988,
        iconLetter: 'カ',
        description: 'Japanese web novel platform with Next.js metadata extraction.',
        searchUrlTemplate: 'https://kakuyomu.jp/search?q={query}',
      ),
    ),
    AdapterSourcePlugin(
      adapter: GeneralFanficSitesAdapter(),
      metadata: SourcePluginMetadata(
        id: 'general-fanfic',
        name: 'Global Fanfic Archives',
        domains: GeneralFanficSitesAdapter.supportedDomains,
        baseUrl: 'https://ficbook.net',
        family: SourcePluginFamily.fanfic,
        badgeColorValue: 0xFF475569,
        iconLetter: 'GF',
        description:
            '27+ international fanfiction archives (Ficbook, FanFiktion.de, SpiritFanfiction, AsianFanfics, etc.).',
      ),
    ),
  ];
}
