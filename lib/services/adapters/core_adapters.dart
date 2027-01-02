import '../web_novel_importer.dart';
import 'fanfic_adapters.dart';
import 'site_adapter.dart';

/// Modular wrappers around the specialized core & fanfiction adapters so every
/// dedicated parser participates cleanly in [SourceAdapterRegistry] without
/// duplicating parsing code or breaking tests.
class CoreAdapters {
  CoreAdapters._();

  static final List<SourceSiteAdapter> all = [
    const AdapterSourceWrapper(
      adapter: DemoSourceAdapter(),
      metadata: SourceSiteMetadata(
        id: 'demo',
        name: 'Offline Demo Feed',
        domains: ['demo://signal-horizon'],
        baseUrl: 'demo://signal-horizon',
        family: AdapterEngineFamily.core,
        badgeColorValue: 0xFF9C6635,
        iconLetter: 'D',
        isFavoriteDefault: true,
        description:
            'Built-in offline sample feed for testing import & reader flows.',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: ProjectGutenbergAdapter(),
      metadata: SourceSiteMetadata(
        id: 'gutenberg',
        name: 'Project Gutenberg',
        domains: ['gutenberg.org'],
        baseUrl: 'https://www.gutenberg.org',
        family: AdapterEngineFamily.publicDomain,
        badgeColorValue: 0xFF2D5A4B,
        iconLetter: 'G',
        isFavoriteDefault: true,
        supportsEpub: true,
        description:
            'Public-domain classics imported directly as clean EPUB 3 files.',
        searchUrlTemplate:
            'https://www.gutenberg.org/ebooks/search/?query={query}',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: StandardEbooksAdapter(),
      metadata: SourceSiteMetadata(
        id: 'standardebooks',
        name: 'Standard Ebooks',
        domains: ['standardebooks.org'],
        baseUrl: 'https://standardebooks.org',
        family: AdapterEngineFamily.publicDomain,
        badgeColorValue: 0xFF3B4D61,
        iconLetter: 'S',
        supportsEpub: true,
        description: 'Typography-polished public-domain EPUB editions.',
        searchUrlTemplate: 'https://standardebooks.org/ebooks?query={query}',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: RoyalRoadAdapter(),
      metadata: SourceSiteMetadata(
        id: 'royalroad',
        name: 'Royal Road',
        domains: ['royalroad.com'],
        baseUrl: 'https://www.royalroad.com',
        family: AdapterEngineFamily.core,
        badgeColorValue: 0xFF284B63,
        iconLetter: 'R',
        isFavoriteDefault: true,
        description: 'Original web fiction, LitRPG, and progression fantasy.',
        searchUrlTemplate:
            'https://www.royalroad.com/fictions/search?title={query}',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: ScribbleHubAdapter(),
      metadata: SourceSiteMetadata(
        id: 'scribblehub',
        name: 'Scribble Hub',
        domains: ['scribblehub.com'],
        baseUrl: 'https://www.scribblehub.com',
        family: AdapterEngineFamily.core,
        badgeColorValue: 0xFF4A3F5C,
        iconLetter: 'S',
        isFavoriteDefault: true,
        description: 'Original web novels and community serials.',
        statusNote:
            'Often Cloudflare-gated; browse in-app if direct fetch is blocked.',
        searchUrlTemplate:
            'https://www.scribblehub.com/?s={query}&post_type=fictionposts',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: OtwArchiveAdapter(),
      metadata: SourceSiteMetadata(
        id: 'otw-archive',
        name: 'Archive of Our Own',
        domains: OtwArchiveAdapter.supportedDomains,
        baseUrl: 'https://archiveofourown.org',
        family: AdapterEngineFamily.fanfic,
        badgeColorValue: 0xFF7A2626,
        iconLetter: 'A',
        isFavoriteDefault: true,
        description:
            'AO3 & OTW-compatible archives (SquidgeWorld, Ad Astra, CFA, Superlove).',
        searchUrlTemplate:
            'https://archiveofourown.org/works/search?work_search%5Bquery%5D={query}',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: XenForoAdapter(),
      metadata: SourceSiteMetadata(
        id: 'xenforo',
        name: 'SpaceBattles',
        domains: XenForoAdapter.supportedDomains,
        baseUrl: 'https://forums.spacebattles.com',
        family: AdapterEngineFamily.fanfic,
        badgeColorValue: 0xFF1F3A5F,
        iconLetter: 'SB',
        description:
            'XenForo threadmarks (SpaceBattles, Sufficient Velocity, QQ, AltHistory, The Sietch).',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: FanFictionNetAdapter(),
      metadata: SourceSiteMetadata(
        id: 'fanfictionnet',
        name: 'FanFiction.Net',
        domains: ['fanfiction.net', 'fictionpress.com'],
        baseUrl: 'https://www.fanfiction.net',
        family: AdapterEngineFamily.fanfic,
        badgeColorValue: 0xFF2B4E9B,
        iconLetter: 'F',
        description: 'FanFiction.Net & FictionPress public story pages.',
        statusNote: 'Often Cloudflare-gated; never bypassed automatically.',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: EFictionAdapter(),
      metadata: SourceSiteMetadata(
        id: 'efiction',
        name: 'eFiction Archives',
        domains: EFictionAdapter.supportedDomains,
        baseUrl: 'https://www.siye.co.uk',
        family: AdapterEngineFamily.fanfic,
        badgeColorValue: 0xFF4B5563,
        iconLetter: 'eF',
        description: '30+ active viewstory.php community archives.',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: FimFictionAdapter(),
      metadata: SourceSiteMetadata(
        id: 'fimfiction',
        name: 'FIMFiction',
        domains: ['fimfiction.net'],
        baseUrl: 'https://www.fimfiction.net',
        family: AdapterEngineFamily.fanfic,
        badgeColorValue: 0xFF5A4E7C,
        iconLetter: 'FM',
        description: 'Community fiction archive.',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: WattpadAdapter(),
      metadata: SourceSiteMetadata(
        id: 'wattpad',
        name: 'Wattpad',
        domains: ['wattpad.com'],
        baseUrl: 'https://www.wattpad.com',
        family: AdapterEngineFamily.fanfic,
        badgeColorValue: 0xFFFF500A,
        iconLetter: 'W',
        description: 'Public Wattpad stories and chapters.',
        statusNote: 'Only publicly accessible chapters are imported.',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: TthFanficAdapter(),
      metadata: SourceSiteMetadata(
        id: 'tthfanfic',
        name: 'Twisting the Hellmouth',
        domains: ['tthfanfic.org'],
        baseUrl: 'https://www.tthfanfic.org',
        family: AdapterEngineFamily.fanfic,
        badgeColorValue: 0xFF4F4640,
        iconLetter: 'T',
        description: 'Public crossover fiction archive.',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: QuotevAdapter(),
      metadata: SourceSiteMetadata(
        id: 'quotev',
        name: 'Quotev',
        domains: ['quotev.com'],
        baseUrl: 'https://www.quotev.com',
        family: AdapterEngineFamily.fanfic,
        badgeColorValue: 0xFF3A5A40,
        iconLetter: 'Q',
        description: 'Public stories hosted on Quotev.',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: SyosetuAdapter(),
      metadata: SourceSiteMetadata(
        id: 'syosetu',
        name: 'Syosetu (小説家になろう)',
        domains: ['syosetu.com'],
        baseUrl: 'https://syosetu.com',
        language: 'ja',
        family: AdapterEngineFamily.core,
        badgeColorValue: 0xFF2C5F78,
        iconLetter: 'な',
        description: 'Japanese web novel serialization portal.',
        searchUrlTemplate: 'https://yomou.syosetu.com/search.php?word={query}',
      ),
    ),
    const AdapterSourceWrapper(
      adapter: KakuyomuAdapter(),
      metadata: SourceSiteMetadata(
        id: 'kakuyomu',
        name: 'Kakuyomu (カクヨム)',
        domains: ['kakuyomu.jp'],
        baseUrl: 'https://kakuyomu.jp',
        language: 'ja',
        family: AdapterEngineFamily.core,
        badgeColorValue: 0xFF366988,
        iconLetter: 'カ',
        description:
            'Japanese web novel platform with Next.js metadata extraction.',
        searchUrlTemplate: 'https://kakuyomu.jp/search?q={query}',
      ),
    ),
    AdapterSourceWrapper(
      adapter: const GeneralFanficSitesAdapter(),
      metadata: SourceSiteMetadata(
        id: 'general-fanfic',
        name: 'Global Fanfic Archives',
        domains: GeneralFanficSitesAdapter.supportedDomains,
        baseUrl: 'https://ficbook.net',
        family: AdapterEngineFamily.fanfic,
        badgeColorValue: 0xFF475569,
        iconLetter: 'GF',
        description:
            '27+ international fanfiction archives (Ficbook, FanFiktion.de, SpiritFanfiction, AsianFanfics, etc.).',
      ),
    ),
  ];
}
