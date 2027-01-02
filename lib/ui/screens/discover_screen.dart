import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/source_item.dart';
import '../../services/novel_search_service.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/import_sheet.dart';
import 'in_app_browser_screen.dart';
import 'plugins_screen.dart';
import 'reader_screen.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final NovelSearchService _searchService = NovelSearchService();
  String _query = '';
  bool _editing = false;
  bool _showHidden = false;
  bool _searchingWeb = false;
  String? _lastWebQuery;
  List<SearchNovelResult> _webResults = const [];
  Map<String, String> _webErrors = const {};
  String? _addingUrl;
  final Set<String> _collapsedLangs = {};

  static const _langNames = <String, String>{
    'en': 'English',
    'ja': 'Japanese',
    'zh': 'Chinese',
    'ko': 'Korean',
    'es': 'Spanish',
    'fr': 'French',
    'ar': 'Arabic',
  };

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runWebSearch([String? raw]) async {
    final q = (raw ?? _searchCtrl.text).trim();
    if (q.length < 2) return;
    setState(() {
      _query = q;
      _searchingWeb = true;
      _lastWebQuery = q;
      _webErrors = const {};
    });
    final res = await _searchService.searchAll(q);
    if (!mounted || _lastWebQuery != q) return;
    setState(() {
      _searchingWeb = false;
      _webResults = res.results;
      _webErrors = res.sourceErrors;
    });
  }

  Future<void> _addSearchResult(SearchNovelResult item) async {
    if (_addingUrl != null) return;
    setState(() => _addingUrl = item.pageUrl);
    try {
      final novel = item.epubUrl != null
          ? await widget.controller.importEpubFromUrl(
              item.epubUrl!,
              fallbackTitle: item.title,
              coverUrl: item.coverUrl,
              sourceUrl: item.pageUrl,
              sourceName: item.sourceName,
            )
          : (await widget.controller.importWebNovelUrl(item.pageUrl)).novel;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Added "${novel.displayTitle}" (${novel.chapters.length} ch).'),
          action: SnackBarAction(
            label: 'Open',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ReaderScreen(
                  controller: widget.controller,
                  novelId: novel.id,
                ),
              ),
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Import failed: $e'),
          action: SnackBarAction(
            label: 'Browse',
            onPressed: () => _openBrowser(item.pageUrl, sourceName: item.sourceName),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _addingUrl = null);
    }
  }

  void _openBrowser(String url, {String? sourceName}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InAppBrowserScreen(
          controller: widget.controller,
          initialUrl: url,
          sourceName: sourceName,
        ),
      ),
    );
  }

  void _showAddCustomSourceDialog() {
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final palette = ReaderThemePalette.resolve(
      widget.controller.settings,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );
    final darkOnAccent = palette.accent.computeLuminance() > 0.35
        ? const Color(0xFF1A1510)
        : Colors.white;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: palette.border),
              left: BorderSide(color: palette.border),
              right: BorderSide(color: palette.border),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'DISCOVER',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    letterSpacing: 1.6,
                    color: palette.mutedText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Add Custom Source',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 24,
                    fontWeight: FontWeight.w500,
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Add any website to browse as a novel source.',
                  style: TextStyle(color: palette.mutedText, fontSize: 13.5),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: urlCtrl,
                  autofocus: true,
                  keyboardType: TextInputType.url,
                  style: TextStyle(color: palette.text),
                  decoration: InputDecoration(
                    hintText: 'https://example.com',
                    prefixIcon: Icon(Icons.link_rounded, color: palette.accent),
                    suffixIcon: IconButton(
                      tooltip: 'Paste URL',
                      icon: Icon(Icons.paste_rounded,
                          size: 19, color: palette.accent),
                      onPressed: () async {
                        final clip = await Clipboard.getData('text/plain');
                        if (clip?.text != null && clip!.text!.trim().isNotEmpty) {
                          urlCtrl.text = clip.text!.trim();
                        }
                      },
                    ),
                    filled: true,
                    fillColor: palette.surfaceElevated,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: palette.accent.withValues(alpha: 0.6)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: palette.accent, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  style: TextStyle(color: palette.text),
                  decoration: InputDecoration(
                    hintText: 'e.g. My Favourite Site',
                    prefixIcon: Icon(Icons.label_outline_rounded,
                        color: palette.mutedText),
                    filled: true,
                    fillColor: palette.surfaceElevated,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: palette.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: palette.accent),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: darkOnAccent,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                    onPressed: () {
                      final rawUrl = urlCtrl.text.trim();
                      if (rawUrl.isEmpty) return;
                      final fallbackName =
                          Uri.tryParse(rawUrl.contains('://') ? rawUrl : 'https://$rawUrl')
                                  ?.host ??
                              rawUrl;
                      widget.controller.addCustomSource(
                        name: nameCtrl.text.trim().isEmpty
                            ? fallbackName
                            : nameCtrl.text.trim(),
                        baseUrl: rawUrl,
                      );
                      Navigator.pop(ctx);
                    },
                    child: const Text(
                      'Add Source',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showOpenBrowserDialog() {
    final urlCtrl = TextEditingController(text: 'demo://signal-horizon');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Open web browser'),
        content: TextField(
          controller: urlCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Website URL',
            hintText: 'https://standardebooks.org or demo://catalog',
          ),
          onSubmitted: (v) {
            Navigator.pop(ctx);
            _openBrowser(v);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _openBrowser(urlCtrl.text);
            },
            child: const Text('Open'),
          ),
        ],
      ),
    );
  }

  void _showRequestSourceDialog() {
    const issuesUrl = 'https://github.com/SlimeofEnd/NovelReader-R/issues';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Request a source', style: TextStyle(fontFamily: 'serif')),
        content: const Text(
          'NovelReader-R is local-first with no central telemetry server. '
          'You can browse any public website immediately via "Add a custom source" or suggest open/public-domain sources on GitHub.',
          style: TextStyle(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(const ClipboardData(text: issuesUrl));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Copied GitHub Issues link.')),
              );
            },
            child: const Text('Copy link'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _sourceTile(
    SourceDirectoryItem s,
    ReaderThemePalette palette,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openBrowser(s.baseUrl, sourceName: s.name),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Color(s.badgeColorValue),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  s.iconLetter,
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'serif',
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(Icons.public, size: 13, color: palette.mutedText),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            s.domain,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.mutedText,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (s.isCustom)
                Container(
                  margin: const EdgeInsets.only(left: 8, right: 2),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: palette.accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: palette.accent.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    'CUSTOM',
                    style: TextStyle(
                      color: palette.accent,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              if (_editing) ...[
                IconButton(
                  tooltip: s.isHidden ? 'Unhide source' : 'Hide source',
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(6),
                  constraints:
                      const BoxConstraints(minWidth: 34, minHeight: 34),
                  icon: Icon(
                    s.isHidden
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_outlined,
                    size: 19,
                  ),
                  color: palette.mutedText,
                  onPressed: () => widget.controller.toggleSourceHidden(s.id),
                ),
                if (s.isCustom)
                  IconButton(
                    tooltip: 'Remove custom source',
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.all(6),
                    constraints:
                        const BoxConstraints(minWidth: 34, minHeight: 34),
                    icon: const Icon(Icons.delete_outline, size: 19),
                    color: Colors.redAccent,
                    onPressed: () => widget.controller.deleteCustomSource(s.id),
                  ),
              ] else if (s.isHidden)
                IconButton(
                  tooltip: 'Unhide source',
                  icon: const Icon(Icons.visibility_rounded, size: 20),
                  color: palette.accent,
                  onPressed: () => widget.controller.toggleSourceHidden(s.id),
                )
              else
                IconButton(
                  tooltip: s.isFavorite ? 'Remove from Top picks' : 'Star source',
                  icon: Icon(
                    s.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                    color: s.isFavorite ? palette.accent : palette.mutedText,
                  ),
                  onPressed: () => widget.controller.toggleSourceFavorite(s.id),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _countBadge(int count, ReaderThemePalette palette) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: palette.surfaceElevated,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '$count',
          style: TextStyle(
            color: palette.accent,
            fontFamily: 'monospace',
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      );

  Widget _bottomActionCard({
    required ReaderThemePalette palette,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool accentIcon = false,
  }) =>
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: accentIcon
                ? palette.border
                : palette.border,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: palette.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: palette.accent, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: palette.mutedText,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_rounded,
                    color: palette.mutedText, size: 18),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final palette = ReaderThemePalette.resolve(
      c.settings,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );
    final q = _query.trim().toLowerCase();
    final filtered = c.sources.where((s) {
      if (q.isEmpty) return true;
      return s.name.toLowerCase().contains(q) ||
          s.domain.toLowerCase().contains(q);
    }).toList();

    final hiddenSources = filtered.where((s) => s.isHidden).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final visible = filtered.where((s) => !s.isHidden).toList();
    final topPicks = visible.where((s) => s.isFavorite).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final customSources = visible.where((s) => s.isCustom && !s.isFavorite).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final nonFavBuiltIn = visible.where((s) => !s.isFavorite && !s.isCustom).toList();

    final byLang = <String, List<SourceDirectoryItem>>{};
    for (final s in nonFavBuiltIn) {
      byLang.putIfAbsent(s.language.toLowerCase(), () => []).add(s);
    }
    final langKeys = byLang.keys.toList()..sort();
    for (final list in byLang.values) {
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 170),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Discover',
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 32,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${c.sources.where((s) => !s.isHidden).length} SOURCES',
                        style: TextStyle(
                          color: palette.mutedText,
                          fontFamily: 'monospace',
                          fontSize: 11,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PluginsScreen(controller: c),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.extension_outlined,
                          size: 15,
                          color: palette.accent,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Plugins',
                          style: TextStyle(
                            color: palette.text,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => setState(() => _editing = !_editing),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: _editing
                          ? palette.accent.withValues(alpha: 0.22)
                          : palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: _editing ? palette.accent : palette.border,
                      ),
                    ),
                    child: Text(
                      _editing ? 'Done' : 'Edit',
                      style: TextStyle(
                        color: _editing ? palette.accent : palette.text,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _searchCtrl,
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => _query = v),
              onSubmitted: _runWebSearch,
              decoration: InputDecoration(
                hintText: 'Find a novel or source by title',
                prefixIcon: Icon(Icons.search, color: palette.mutedText),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_query.isNotEmpty)
                      IconButton(
                        tooltip: 'Clear search',
                        icon: Icon(Icons.close_rounded,
                            size: 18, color: palette.mutedText),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {
                            _query = '';
                            _lastWebQuery = null;
                            _webResults = const [];
                            _webErrors = const {};
                          });
                        },
                      ),
                    if (_query.trim().length >= 2)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accent,
                            foregroundColor:
                                palette.accent.computeLuminance() > 0.35
                                    ? const Color(0xFF1A1510)
                                    : Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            minimumSize: Size.zero,
                          ),
                          onPressed: _searchingWeb
                              ? null
                              : () => unawaited(_runWebSearch()),
                          child: _searchingWeb
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text(
                                  'Search',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                  ],
                ),
                filled: true,
                fillColor: palette.surface,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: palette.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: palette.accent),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'POPULAR GENRES',
              style: TextStyle(
                color: palette.mutedText,
                fontFamily: 'monospace',
                fontSize: 10.5,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final genre in const [
                    'Progression Fantasy',
                    'Cultivation',
                    'Xianxia',
                    'Wuxia',
                    'Xuanhuan',
                    'LitRPG',
                    'GameLit',
                    'Isekai',
                    'Reincarnation',
                    'Fantasy',
                    'Romance',
                    'Sci-Fi',
                    'Fanfiction',
                    'Thriller',
                    'Horror',
                    'Slice of Life',
                    'Adventure',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(
                          genre,
                          style: const TextStyle(fontSize: 12),
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          _searchCtrl.text = genre;
                          unawaited(_runWebSearch(genre));
                        },
                      ),
                    ),
                ],
              ),
            ),
            if (_query.trim().length >= 2) ...[
              const SizedBox(height: 12),
              Text(
                'SEARCH ON WEBSITES',
                style: TextStyle(
                  color: palette.mutedText,
                  fontFamily: 'monospace',
                  fontSize: 10.5,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final s in c.sources.where((x) => !x.isHidden)) ...[
                      if (NovelSearchService.buildSourceSearchUrl(s, _query)
                          case final searchUrl?)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: Icon(Icons.public_rounded,
                                size: 15, color: palette.accent),
                            label: Text(
                              s.name,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                            onPressed: () =>
                                _openBrowser(searchUrl, sourceName: s.name),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
            if (_searchingWeb) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(minHeight: 2),
              const SizedBox(height: 6),
              Text(
                'Searching Project Gutenberg, Standard Ebooks, Syosetu & Kakuyomu...',
                style: TextStyle(color: palette.mutedText, fontSize: 12),
              ),
            ],
            if (_lastWebQuery != null && !_searchingWeb) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(Icons.travel_explore_rounded,
                      color: palette.accent, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Web results for "$_lastWebQuery"',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  _countBadge(_webResults.length, palette),
                ],
              ),
              if (_webResults.isEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  _webErrors.isNotEmpty
                      ? 'Direct API search was unavailable (common on Web due to CORS or offline). Tap any website chip above to search in the browser.'
                      : 'No direct catalog matches found. Tap a website chip above to search Royal Road, AO3, Scribble Hub, or custom sources.',
                  style: TextStyle(
                    color: palette.mutedText,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              for (final item in _webResults)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.border),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _openBrowser(
                      item.pageUrl,
                      sourceName: item.sourceName,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 62,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: palette.surfaceElevated,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: item.coverUrl != null
                                ? Image.network(
                                    item.coverUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Center(
                                      child: Text(
                                        item.title.substring(0, 1),
                                        style: TextStyle(
                                          fontFamily: 'serif',
                                          fontWeight: FontWeight.w700,
                                          color: palette.accent,
                                        ),
                                      ),
                                    ),
                                  )
                                : Center(
                                    child: Text(
                                      item.title.substring(0, 1),
                                      style: TextStyle(
                                        fontFamily: 'serif',
                                        fontWeight: FontWeight.w700,
                                        color: palette.accent,
                                      ),
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.text,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.author,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.mutedText,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  [
                                    item.sourceName,
                                    if (item.epubUrl != null) 'EPUB',
                                    if (item.chapterCount != null &&
                                        item.chapterCount! > 0)
                                      '${item.chapterCount} ch',
                                  ].join(' · '),
                                  style: TextStyle(
                                    color: palette.accent,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor:
                                  palette.accent.withValues(alpha: 0.16),
                              foregroundColor: palette.accent,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                            ),
                            onPressed: _addingUrl == item.pageUrl
                                ? null
                                : () => unawaited(_addSearchResult(item)),
                            child: _addingUrl == item.pageUrl
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Add'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 20),
            if (topPicks.isNotEmpty) ...[
              Row(
                children: [
                  Icon(Icons.star_rounded, color: palette.accent, size: 19),
                  const SizedBox(width: 6),
                  const Text(
                    'Top picks',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _countBadge(topPicks.length, palette),
                ],
              ),
              const SizedBox(height: 12),
              for (final s in topPicks) _sourceTile(s, palette),
              const SizedBox(height: 8),
            ],
            // Collapsible Language Sections matching oe6ex1.jpg
            for (final code in langKeys) ...[
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() {
                  if (_collapsedLangs.contains(code)) {
                    _collapsedLangs.remove(code);
                  } else {
                    _collapsedLangs.add(code);
                  }
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(
                        _collapsedLangs.contains(code)
                            ? Icons.keyboard_arrow_right_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: palette.mutedText,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _langNames[code] ?? code.toUpperCase(),
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _countBadge(byLang[code]!.length, palette),
                      const Spacer(),
                      Text(
                        code.toUpperCase(),
                        style: TextStyle(
                          color: palette.mutedText,
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!_collapsedLangs.contains(code)) ...[
                const SizedBox(height: 4),
                for (final s in byLang[code]!) _sourceTile(s, palette),
              ],
              const SizedBox(height: 6),
            ],
            if (customSources.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Text(
                      'Custom',
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _countBadge(customSources.length, palette),
                  ],
                ),
              ),
              for (final s in customSources) _sourceTile(s, palette),
              const SizedBox(height: 6),
            ],
            if (hiddenSources.isNotEmpty || _editing) ...[
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _showHidden = !_showHidden),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(
                        _showHidden
                            ? Icons.keyboard_arrow_down_rounded
                            : Icons.keyboard_arrow_right_rounded,
                        size: 20,
                        color: palette.mutedText,
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.visibility_off_outlined,
                          size: 16, color: palette.mutedText),
                      const SizedBox(width: 6),
                      Text(
                        'Hidden',
                        style: TextStyle(
                          color: palette.mutedText,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _countBadge(hiddenSources.length, palette),
                    ],
                  ),
                ),
              ),
              if (_showHidden)
                for (final s in hiddenSources) _sourceTile(s, palette),
              const SizedBox(height: 8),
            ],
            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  children: [
                    Text(
                      'No matching source for "$_query".',
                      style: TextStyle(color: palette.mutedText),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () => showAddImportSheet(
                        context,
                        c,
                        initialUrl:
                            'demo://${_query.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-')}',
                      ),
                      icon: const Icon(Icons.download),
                      label: const Text('Import as demo novel'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            // Bottom 3 utility action cards matching cmco8p.jpg
            _bottomActionCard(
              palette: palette,
              icon: Icons.add_rounded,
              title: 'Add a custom source',
              subtitle: 'Paste any novel site URL to browse',
              onTap: _showAddCustomSourceDialog,
              accentIcon: true,
            ),
            _bottomActionCard(
              palette: palette,
              icon: Icons.public_rounded,
              title: 'Open web browser',
              subtitle: 'Browse any novel site in the app',
              onTap: _showOpenBrowserDialog,
            ),
            _bottomActionCard(
              palette: palette,
              icon: Icons.send_outlined,
              title: 'Request a source',
              subtitle: 'Suggest a site for us to add',
              onTap: _showRequestSourceDialog,
            ),
          ],
        ),
      ),
    );
  }
}
