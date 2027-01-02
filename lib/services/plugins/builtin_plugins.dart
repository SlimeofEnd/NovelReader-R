import 'dart:convert';

import '../../models/source_item.dart';
import 'sites/chinese_novel_plugins.dart';
import 'sites/core_site_plugins.dart';
import 'sites/epub_and_media_plugins.dart';
import 'sites/japanese_novel_plugins.dart';
import 'sites/mediawiki_plugin.dart';
import 'sites/novel_reader_engine_plugins.dart';
import 'sites/wordpress_novel_plugins.dart';
import 'source_plugin.dart';

/// Assembles all modular built-in source plugins (plus optional user-imported
/// JSON plugin manifests) into a single [SourcePluginRegistry].
///
/// Order matters: specialized parsers ([CoreSitePlugins], [MediaWikiPlugins])
/// match before template-based [WordPressNovelPlugins],
/// [NovelReaderEnginePlugins], [ChineseNovelPlugins], [JapaneseNovelPlugins],
/// and [EpubAndMediaPlugins].
List<SourcePlugin> buildBuiltinSourcePlugins() => [
      ...CoreSitePlugins.all,
      ...MediaWikiPlugins.all,
      ...WordPressNovelPlugins.all,
      ...NovelReaderEnginePlugins.all,
      ...ChineseNovelPlugins.all,
      ...JapaneseNovelPlugins.all,
      ...EpubAndMediaPlugins.all,
    ];

SourcePluginRegistry buildDefaultPluginRegistry({
  Iterable<String> disabledPluginIds = const [],
  Iterable<String> customManifestsJson = const [],
}) {
  final customPlugins = <SourcePlugin>[];
  for (final raw in customManifestsJson) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        customPlugins.add(DeclarativeHtmlPlugin.fromManifestJson(decoded));
      }
    } catch (_) {
      // Ignore malformed custom plugin manifests gracefully.
    }
  }
  return SourcePluginRegistry(
    plugins: [
      ...customPlugins,
      ...buildBuiltinSourcePlugins(),
    ],
    disabledIds: disabledPluginIds.toSet(),
  );
}

List<SourceDirectoryItem> buildDefaultSourceDirectory() =>
    buildDefaultPluginRegistry().toSourceDirectoryItems();
