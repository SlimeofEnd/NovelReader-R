import '../../models/source_item.dart';
import 'catalog_media_adapters.dart';
import 'chinese_adapters.dart';
import 'core_adapters.dart';
import 'japanese_adapters.dart';
import 'mediawiki_adapter.dart';
import 'novel_cms_adapters.dart';
import 'site_adapter.dart';
import 'wordpress_adapters.dart';

/// Assembles all modular built-in clean-room site adapters into a unified
/// [SourceAdapterRegistry].
///
/// Order matters: specialized parsers ([CoreAdapters], [MediaWikiAdapters])
/// match before template-based [WordPressAdapters], [NovelCmsAdapters],
/// [ChineseAdapters], [JapaneseAdapters], and [CatalogMediaAdapters].
List<SourceSiteAdapter> buildBuiltinAdapters() => [
      ...CoreAdapters.all,
      ...MediaWikiAdapters.all,
      ...WordPressAdapters.all,
      ...NovelCmsAdapters.all,
      ...ChineseAdapters.all,
      ...JapaneseAdapters.all,
      ...CatalogMediaAdapters.all,
    ];

SourceAdapterRegistry buildDefaultAdapterRegistry() =>
    SourceAdapterRegistry(adapters: buildBuiltinAdapters());

List<SourceDirectoryItem> buildDefaultSourceDirectory() =>
    buildDefaultAdapterRegistry().toSourceDirectoryItems();
