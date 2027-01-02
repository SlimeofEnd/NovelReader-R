import '../../models/novel.dart';
import '../../models/source_item.dart';
import '../html_utils.dart';
import '../web_novel_importer.dart';

/// Groups source plugins by their underlying site engine or format family so
/// sites sharing a template stay easy to inspect, toggle, and maintain.
enum SourcePluginFamily {
  core('Core'),
  fanfic('Fanfiction'),
  mediawiki('MediaWiki'),
  wordpress('WordPress / Blog'),
  novelCms('Novel CMS'),
  publicDomain('Public Domain & EPUB'),
  custom('Custom');

  const SourcePluginFamily(this.label);
  final String label;
}

/// Self-describing metadata carried by every modular [SourcePlugin].
class SourcePluginMetadata {
  const SourcePluginMetadata({
    required this.id,
    required this.name,
    required this.domains,
    required this.family,
    this.baseUrl,
    this.language = 'en',
    this.description = '',
    this.badgeColorValue = 0xFF334E68,
    this.iconLetter,
    this.searchUrlTemplate,
    this.isFavoriteDefault = false,
    this.statusNote,
    this.supportsEpub = false,
  });

  final String id;
  final String name;
  final List<String> domains;
  final SourcePluginFamily family;
  final String? baseUrl;
  final String language;
  final String description;
  final int badgeColorValue;
  final String? iconLetter;
  /// Search URL containing `{query}` placeholder (URL-encoded at runtime).
  final String? searchUrlTemplate;
  final bool isFavoriteDefault;
  /// Honest status note (e.g. "Often Cloudflare-gated", "Public previews only").
  final String? statusNote;
  final bool supportsEpub;

  String get primaryDomain => domains.isNotEmpty ? domains.first : '';

  String get resolvedBaseUrl {
    final explicit = baseUrl?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    if (primaryDomain.contains('://')) return primaryDomain;
    return primaryDomain.isNotEmpty ? 'https://$primaryDomain' : '';
  }

  String get resolvedIconLetter {
    final explicit = iconLetter?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final trimmed = name.trim();
    return trimmed.isNotEmpty ? trimmed[0].toUpperCase() : 'W';
  }

  String? buildSearchUrl(String query) {
    final tpl = searchUrlTemplate?.trim();
    if (tpl == null || tpl.isEmpty) return null;
    final q = Uri.encodeQueryComponent(query.trim());
    if (q.isEmpty) return null;
    return tpl.replaceAll('{query}', q);
  }

  SourceDirectoryItem toSourceDirectoryItem({bool isCustom = false}) =>
      SourceDirectoryItem(
        id: 'src-$id',
        name: name,
        domain: primaryDomain,
        baseUrl: resolvedBaseUrl,
        language: language,
        badgeColorValue: badgeColorValue,
        iconLetter: resolvedIconLetter,
        isFavorite: isFavoriteDefault,
        isCustom: isCustom,
      );
}

/// Unified modular plugin contract extending [NovelSourceAdapter].
abstract class SourcePlugin implements NovelSourceAdapter {
  SourcePluginMetadata get metadata;

  @override
  String get id => metadata.id;

  @override
  String get name => metadata.name;
}

/// Reusable helper checking whether [host] equals or is a subdomain of [domain].
bool pluginHostMatches(String host, String domain) {
  final h = host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  final d = domain.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  if (h.isEmpty || d.isEmpty) return false;
  return h == d || h.endsWith('.$d');
}

/// Wraps an existing specialized [NovelSourceAdapter] into a modular [SourcePlugin].
class AdapterSourcePlugin implements SourcePlugin {
  const AdapterSourcePlugin({
    required this.adapter,
    required this.metadata,
  });

  final NovelSourceAdapter adapter;

  @override
  final SourcePluginMetadata metadata;

  @override
  String get id => metadata.id;

  @override
  String get name => metadata.name;

  @override
  bool canHandle(Uri uri) => adapter.canHandle(uri);

  @override
  Future<ImportResult> fetchNovel(Uri uri, client) =>
      adapter.fetchNovel(uri, client);

  @override
  Future<Chapter> fetchChapter(Chapter chapter, client) =>
      adapter.fetchChapter(chapter, client);

  @override
  ImportResult parseNovelHtml(String html, Uri uri) =>
      adapter.parseNovelHtml(html, uri);

  @override
  List<String> parseChapterHtml(String html, Uri uri) =>
      adapter.parseChapterHtml(html, uri);
}

/// Declarative, clean-room selector profile used by engine-family plugins
/// (WordPress, Madara, Novel CMS portals, MediaWiki, and user-imported JSON
/// plugin manifests). Every pattern is a Dart regex matching an opening tag.
class DeclarativeHtmlProfile {
  const DeclarativeHtmlProfile({
    this.titlePatterns = const [],
    this.authorPatterns = const [],
    this.synopsisPatterns = const [],
    this.coverPatterns = const [],
    this.tocContainerPatterns = const [],
    this.chapterLinkHrefPattern,
    this.chapterBodyPatterns = const [],
    this.reverseToc = false,
    this.stripNoiseClasses = const [],
  });

  final List<String> titlePatterns;
  final List<String> authorPatterns;
  final List<String> synopsisPatterns;
  final List<String> coverPatterns;
  final List<String> tocContainerPatterns;
  final String? chapterLinkHrefPattern;
  final List<String> chapterBodyPatterns;
  final bool reverseToc;
  final List<String> stripNoiseClasses;

  Map<String, dynamic> toJson() => {
        'titlePatterns': titlePatterns,
        'authorPatterns': authorPatterns,
        'synopsisPatterns': synopsisPatterns,
        'coverPatterns': coverPatterns,
        'tocContainerPatterns': tocContainerPatterns,
        'chapterLinkHrefPattern': chapterLinkHrefPattern,
        'chapterBodyPatterns': chapterBodyPatterns,
        'reverseToc': reverseToc,
        'stripNoiseClasses': stripNoiseClasses,
      };

  factory DeclarativeHtmlProfile.fromJson(Map<String, dynamic> json) {
    List<String> listOf(String key) =>
        (json[key] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .where((s) => s.isNotEmpty)
            .toList();
    return DeclarativeHtmlProfile(
      titlePatterns: listOf('titlePatterns'),
      authorPatterns: listOf('authorPatterns'),
      synopsisPatterns: listOf('synopsisPatterns'),
      coverPatterns: listOf('coverPatterns'),
      tocContainerPatterns: listOf('tocContainerPatterns'),
      chapterLinkHrefPattern: json['chapterLinkHrefPattern'] as String?,
      chapterBodyPatterns: listOf('chapterBodyPatterns'),
      reverseToc: json['reverseToc'] as bool? ?? false,
      stripNoiseClasses: listOf('stripNoiseClasses'),
    );
  }
}

/// Pure-Dart modular plugin driven by a [SourcePluginMetadata] descriptor and a
/// reusable [DeclarativeHtmlProfile]. Supports JSON serialization so users can
/// import, inspect, or maintain site definitions without recompiling.
class DeclarativeHtmlPlugin extends GenericHtmlSourceAdapter
    implements SourcePlugin {
  const DeclarativeHtmlPlugin({
    required this.metadata,
    required this.profile,
  });

  @override
  final SourcePluginMetadata metadata;

  final DeclarativeHtmlProfile profile;

  @override
  String get id => metadata.id;

  @override
  String get name => metadata.name;

  @override
  bool canHandle(Uri uri) =>
      metadata.domains.any((d) => pluginHostMatches(uri.host, d));

  String _stripProfileNoise(String html) {
    var out = html;
    for (final cls in profile.stripNoiseClasses) {
      final safe = RegExp.escape(cls);
      out = out.replaceAll(
        RegExp(
          '<div[^>]+class=["\'][^"\']*\\b$safe\\b[^"\']*["\'][^>]*>[\\s\\S]*?</div>',
          caseSensitive: false,
        ),
        ' ',
      );
      out = out.replaceAll(
        RegExp(
          '<span[^>]+class=["\'][^"\']*\\b$safe\\b[^"\']*["\'][^>]*>[\\s\\S]*?</span>',
          caseSensitive: false,
        ),
        ' ',
      );
    }
    return out;
  }

  String? _firstElementText(String html, List<String> patterns) {
    for (final p in patterns) {
      final frag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(p, caseSensitive: false),
      );
      if (frag == null) continue;
      final text = HtmlUtils.cleanText(frag);
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  @override
  List<String> parseChapterHtml(String html, Uri uri) {
    final cleaned = _stripProfileNoise(html);
    for (final p in profile.chapterBodyPatterns) {
      final frag = HtmlUtils.extractElementInnerHtml(
        cleaned,
        RegExp(p, caseSensitive: false),
      );
      if (frag == null) continue;
      final paras = HtmlUtils.extractReadableParagraphs(
        _stripProfileNoise(frag),
        minLength: 1,
      );
      final totalLen = paras.fold<int>(0, (s, e) => s + e.length);
      if (paras.length >= 2 || totalLen >= 80) {
        return paras;
      }
    }
    return super.parseChapterHtml(cleaned, uri);
  }

  @override
  ImportResult parseNovelHtml(String html, Uri uri) {
    final now = DateTime.now();
    final novelId = '${metadata.id}-${now.microsecondsSinceEpoch}';
    final ld = HtmlUtils.extractJsonLd(html);

    final rawTitle = _firstElementText(html, profile.titlePatterns) ??
        HtmlUtils.extractMeta(html, ['og:title', 'twitter:title']) ??
        (ld?['name'] is String ? ld!['name'] as String : null);
    final title = rawTitle != null && rawTitle.trim().isNotEmpty
        ? HtmlUtils.cleanTitleSuffix(rawTitle, uri.host)
        : uri.host;

    final author = _firstElementText(html, profile.authorPatterns) ??
        HtmlUtils.extractMeta(html, ['author', 'novel:author', 'article:author']) ??
        metadata.name;

    final synFrag = profile.synopsisPatterns
        .map((p) => HtmlUtils.extractElementInnerHtml(
              html,
              RegExp(p, caseSensitive: false),
            ))
        .whereType<String>()
        .firstOrNull;
    final synopsis = synFrag != null
        ? HtmlUtils.extractReadableParagraphs(synFrag, minLength: 2).join('\n\n')
        : (HtmlUtils.extractMeta(
              html,
              ['og:description', 'description', 'twitter:description'],
            ) ??
            'Imported from ${uri.host}');

    String? coverUrl;
    for (final p in profile.coverPatterns) {
      final frag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(p, caseSensitive: false),
      );
      if (frag == null) continue;
      final img = RegExp(
        r'''(?:data-src|data-lazy-src|src)=["']([^"']+)["']''',
        caseSensitive: false,
      ).firstMatch(frag);
      final resolved = HtmlUtils.resolveUrl(uri, img?.group(1));
      if (resolved != null) {
        coverUrl = resolved;
        break;
      }
    }
    coverUrl ??= HtmlUtils.resolveUrl(
      uri,
      HtmlUtils.extractMeta(html, ['og:image', 'twitter:image']),
    );

    final links = <({String title, String url})>[];
    final seen = <String>{};
    for (final p in profile.tocContainerPatterns) {
      final frag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(p, caseSensitive: false),
      );
      if (frag == null || !frag.contains('<a')) continue;
      final extracted = HtmlUtils.extractLinks(
        frag,
        uri,
        stripChromeFirst: false,
      );
      for (final l in extracted) {
        if (l.label.length < 2 || l.label.length > 180) continue;
        if (!pluginHostMatches(Uri.tryParse(l.url)?.host ?? '', metadata.primaryDomain)) {
          continue;
        }
        if (profile.chapterLinkHrefPattern != null &&
            !RegExp(profile.chapterLinkHrefPattern!, caseSensitive: false)
                .hasMatch(l.url)) {
          continue;
        }
        if (seen.add(l.url)) {
          links.add((title: l.label, url: l.url));
        }
      }
      if (links.length >= 2) break;
    }

    if (links.isEmpty) {
      final fallback = extractGenericToc(html, uri);
      if (fallback.length >= 2) {
        links.addAll(fallback);
      }
    }

    if (links.length >= 2) {
      final ordered = profile.reverseToc ? links.reversed.toList() : links;
      return ImportResult(
        novel: Novel(
          id: novelId,
          title: title,
          author: author,
          synopsis: synopsis.isEmpty ? 'Imported from $uri' : synopsis,
          sourceKind: SourceKind.webNovel,
          sourceFormat: 'WEB',
          sourceUrl: uri.toString(),
          sourceName: metadata.name,
          coverUrl: coverUrl,
          coverColorValue: metadata.badgeColorValue,
          tags: [metadata.name, metadata.family.label],
          status: ReadingStatus.planToRead,
          addedAt: now,
          chapters: [
            for (var i = 0; i < ordered.length; i++)
              Chapter(
                id: '$novelId-ch-$i',
                index: i,
                title: ordered[i].title,
                paragraphs: const [],
                sourceUrl: ordered[i].url,
                isDownloaded: false,
                updatedAt: now,
              ),
          ],
        ),
        warnings: metadata.statusNote != null
            ? [metadata.statusNote!]
            : [
                'Detected ${ordered.length} chapters via ${metadata.name} plugin.',
              ],
      );
    }

    // Fall back cleanly to single-chapter parsing.
    final body = parseChapterHtml(html, uri);
    if (body.isEmpty) return super.parseNovelHtml(html, uri);
    return ImportResult(
      novel: Novel(
        id: novelId,
        title: title,
        author: author,
        synopsis: synopsis.isEmpty ? 'Imported from $uri' : synopsis,
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceUrl: uri.toString(),
        sourceName: metadata.name,
        coverUrl: coverUrl,
        coverColorValue: metadata.badgeColorValue,
        tags: [metadata.name, metadata.family.label],
        status: ReadingStatus.planToRead,
        addedAt: now,
        chapters: [
          Chapter(
            id: '$novelId-ch-0',
            index: 0,
            title: title,
            paragraphs: body,
            sourceUrl: uri.toString(),
            isDownloaded: true,
            updatedAt: now,
          ),
        ],
      ),
      warnings: metadata.statusNote != null ? [metadata.statusNote!] : const [],
    );
  }

  Map<String, dynamic> toManifestJson() => {
        'id': metadata.id,
        'name': metadata.name,
        'domains': metadata.domains,
        'baseUrl': metadata.resolvedBaseUrl,
        'language': metadata.language,
        'description': metadata.description,
        'badgeColorValue': metadata.badgeColorValue,
        'iconLetter': metadata.resolvedIconLetter,
        'searchUrlTemplate': metadata.searchUrlTemplate,
        'statusNote': metadata.statusNote,
        'profile': profile.toJson(),
      };

  factory DeclarativeHtmlPlugin.fromManifestJson(Map<String, dynamic> json) {
    final domains = (json['domains'] as List<dynamic>? ?? const [])
        .map((e) => e.toString().trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toList();
    if (domains.isEmpty) {
      throw const FormatException('Plugin manifest must include at least one domain.');
    }
    final name = (json['name'] as String? ?? domains.first).trim();
    final rawId = (json['id'] as String? ?? '').trim();
    final id = rawId.isNotEmpty
        ? rawId
        : 'custom-${domains.first.replaceAll(RegExp(r'[^a-z0-9]+'), '-')}';
    final profileMap = json['profile'] is Map<String, dynamic>
        ? json['profile'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return DeclarativeHtmlPlugin(
      metadata: SourcePluginMetadata(
        id: id,
        name: name,
        domains: domains,
        baseUrl: json['baseUrl'] as String?,
        language: (json['language'] as String? ?? 'en').trim(),
        family: SourcePluginFamily.custom,
        description: (json['description'] as String? ??
                'User-imported declarative source plugin.')
            .trim(),
        badgeColorValue: (json['badgeColorValue'] as num?)?.toInt() ?? 0xFF4F5D75,
        iconLetter: json['iconLetter'] as String?,
        searchUrlTemplate: json['searchUrlTemplate'] as String?,
        statusNote: json['statusNote'] as String?,
      ),
      profile: DeclarativeHtmlProfile.fromJson(profileMap),
    );
  }
}

/// Central registry managing modular built-in and user-imported [SourcePlugin]s.
class SourcePluginRegistry {
  SourcePluginRegistry({
    List<SourcePlugin>? plugins,
    Set<String>? disabledIds,
  })  : _plugins = List<SourcePlugin>.from(plugins ?? const []),
        _disabledIds = Set<String>.from(disabledIds ?? const {});

  final List<SourcePlugin> _plugins;
  final Set<String> _disabledIds;

  List<SourcePlugin> get allPlugins => List.unmodifiable(_plugins);

  bool isEnabled(String pluginId) => !_disabledIds.contains(pluginId);

  Set<String> get disabledIds => Set.unmodifiable(_disabledIds);

  void setEnabled(String pluginId, bool enabled) {
    if (enabled) {
      _disabledIds.remove(pluginId);
    } else {
      _disabledIds.add(pluginId);
    }
  }

  void setDisabledIds(Iterable<String> ids) {
    _disabledIds
      ..clear()
      ..addAll(ids);
  }

  void register(SourcePlugin plugin, {bool prepend = false}) {
    _plugins.removeWhere((p) => p.id == plugin.id);
    if (prepend) {
      _plugins.insert(0, plugin);
    } else {
      _plugins.add(plugin);
    }
  }

  void unregister(String pluginId) {
    _plugins.removeWhere((p) => p.id == pluginId);
    _disabledIds.remove(pluginId);
  }

  SourcePlugin? findById(String id) {
    for (final p in _plugins) {
      if (p.id == id) return p;
    }
    return null;
  }

  SourcePlugin? findForUri(Uri uri) {
    for (final p in _plugins) {
      if (!isEnabled(p.id)) continue;
      if (p.canHandle(uri)) return p;
    }
    return null;
  }

  /// Active adapters ordered for [WebNovelImporter], ending with the generic
  /// Readability fallback adapter.
  List<NovelSourceAdapter> activeAdapters() => [
        for (final p in _plugins)
          if (isEnabled(p.id)) p,
        const GenericHtmlSourceAdapter(),
      ];

  String? buildSearchUrlForDomain(String domain, String query) {
    final norm = domain.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    for (final p in _plugins) {
      if (p.metadata.domains.any((d) => pluginHostMatches(norm, d))) {
        return p.metadata.buildSearchUrl(query);
      }
    }
    return null;
  }

  List<SourceDirectoryItem> toSourceDirectoryItems() => [
        for (final p in _plugins)
          if (p.metadata.primaryDomain.isNotEmpty)
            p.metadata.toSourceDirectoryItem(
              isCustom: p.metadata.family == SourcePluginFamily.custom ||
                  p.id == 'demo',
            ),
      ];
}
