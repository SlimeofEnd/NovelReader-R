import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/novel.dart';
import '../../services/free_catalog_service.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/pill_app_bar.dart';
import 'comic_reader_screen.dart';
import 'in_app_browser_screen.dart';

/// Native "Free comics" screen showcasing Pepper&Carrot (CC BY 4.0 by David
/// Revoy) via its official `episodes.json` API, plus the "Free comic sites"
/// sheet opening Digital Comic Museum and Comic Book Plus directly in-app.
class FreeComicsScreen extends StatefulWidget {
  const FreeComicsScreen({
    super.key,
    required this.controller,
    this.catalogService,
  });

  final AppController controller;
  final FreeCatalogService? catalogService;

  @override
  State<FreeComicsScreen> createState() => _FreeComicsScreenState();
}

class _FreeComicsScreenState extends State<FreeComicsScreen> {
  static const List<String> _featuredLangOrder = [
    'en',
    'ca',
    'cn',
    'kw',
    'hr',
    'fr',
    'de',
    'es',
    'it',
    'pt',
    'nl',
    'ru',
    'ja',
  ];

  late final FreeCatalogService _catalog;
  String _selectedLang = 'en';
  bool _loading = true;
  String? _error;
  List<FreeComicEpisode> _allEpisodes = const [];
  List<String> _availableLangs = const ['en', 'ca', 'cn', 'kw', 'hr'];

  @override
  void initState() {
    super.initState();
    _catalog = widget.catalogService ?? FreeCatalogService();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final eps = await _catalog.fetchPepperCarrotEpisodes();
      if (!mounted) return;
      final langSet = <String>{};
      for (final e in eps) {
        langSet.addAll(e.translatedLanguages);
      }
      final sortedLangs = <String>[
        for (final l in _featuredLangOrder)
          if (langSet.contains(l)) l,
        ...langSet.where((l) => !_featuredLangOrder.contains(l)).toList()
          ..sort(),
      ];
      setState(() {
        _allEpisodes = eps;
        if (sortedLangs.isNotEmpty) {
          _availableLangs = sortedLangs;
          if (!sortedLangs.contains(_selectedLang)) {
            _selectedLang = sortedLangs.first;
          }
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Novel? _existingFor(FreeComicEpisode ep) {
    final target = ep.episodeUrl(_selectedLang);
    for (final n in widget.controller.activeNovels) {
      if (n.sourceUrl == target) return n;
    }
    return null;
  }

  void _addOrReadEpisode(FreeComicEpisode ep) {
    final existing = _existingFor(ep);
    if (existing != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ComicReaderScreen(
            controller: widget.controller,
            novel: existing,
          ),
        ),
      );
      return;
    }
    final now = DateTime.now();
    final pages = ep.pageUrls(_selectedLang);
    final novel = Novel(
      id: 'pc-${ep.number}-$_selectedLang-${now.microsecondsSinceEpoch}',
      title: 'EP ${ep.number}: ${ep.title}',
      author: 'David Revoy',
      synopsis:
          'Pepper&Carrot Episode ${ep.number} — free webcomic under CC BY 4.0 (${_selectedLang.toUpperCase()}).',
      sourceKind: SourceKind.comic,
      sourceFormat: 'COMIC',
      sourceUrl: ep.episodeUrl(_selectedLang),
      sourceName: 'Pepper&Carrot',
      coverUrl: ep.coverUrl(_selectedLang),
      tags: ['Comic', 'CC BY 4.0', FreeCatalogService.comicLanguageLabel(_selectedLang)],
      status: ReadingStatus.planToRead,
      addedAt: now,
      chapters: [
        Chapter(
          id: 'pc-${ep.number}-$_selectedLang-p',
          index: 0,
          title: 'Episode ${ep.number}: ${ep.title}',
          paragraphs: pages,
          sourceUrl: ep.episodeUrl(_selectedLang),
          isDownloaded: true,
          updatedAt: now,
        ),
      ],
    );
    widget.controller.addImportedNovel(novel);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Added "Episode ${ep.number}: ${ep.title}" to shelf.'),
        action: SnackBarAction(
          label: 'Read',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ComicReaderScreen(
                controller: widget.controller,
                novel: novel,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showMoreComicSitesSheet(ReaderThemePalette palette) {
    const sites = <({String monogram, String name, String subtitle, String url})>[
      (
        monogram: 'D',
        name: 'Digital Comic Museum',
        subtitle: 'Golden Age comics, free account · digitalcomicmuseum.com',
        url: 'https://digitalcomicmuseum.com',
      ),
      (
        monogram: 'C+',
        name: 'Comic Book Plus',
        subtitle: 'Golden & Silver Age, free account · comicbookplus.com',
        url: 'https://comicbookplus.com',
      ),
    ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Material(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'FREE TO DOWNLOAD',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    letterSpacing: 1.5,
                    color: palette.mutedText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Free comic sites',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 28,
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 16),
                for (final site in sites) ...[
                  Material(
                    color: palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => InAppBrowserScreen(
                              controller: widget.controller,
                              initialUrl: site.url,
                              sourceName: site.name,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: palette.background,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: palette.border),
                              ),
                              child: Text(
                                site.monogram,
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontStyle: FontStyle.italic,
                                  fontSize: site.monogram.length > 1 ? 16 : 19,
                                  color: palette.accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    site.name,
                                    style: TextStyle(
                                      fontFamily: 'serif',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: palette.text,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    site.subtitle,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: palette.mutedText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Copy ${site.name} link',
                              icon: Icon(
                                Icons.copy_rounded,
                                size: 16,
                                color: palette.mutedText,
                              ),
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: site.url),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Copied ${site.url}')),
                                );
                              },
                            ),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: palette.mutedText,
                            ),
                            const SizedBox(width: 4),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 4),
                Text(
                  'Tap any site to browse free archives inside the app',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: palette.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final palette = ReaderThemePalette.resolve(widget.controller.settings);
        final activeChipBg =
            palette.isDark ? const Color(0xFFEEE8DF) : palette.text;
        final activeChipFg =
            palette.isDark ? const Color(0xFF1A1510) : palette.background;
        final filtered = _allEpisodes
            .where((e) => e.translatedLanguages.contains(_selectedLang))
            .toList();

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PillAppBar(
                  title: 'Free comics',
                  palette: palette,
                  trailing: Semantics(
                    label: 'More free comic sites',
                    button: true,
                    child: Material(
                      color: palette.surface,
                      shape: CircleBorder(
                        side: BorderSide(color: palette.border),
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _showMoreComicSitesSheet(palette),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            Icons.travel_explore_rounded,
                            color: palette.text,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _availableLangs.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final code = _availableLangs[i];
                      final selected = _selectedLang == code;
                      return Material(
                        color: selected ? activeChipBg : palette.surface,
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: selected ? activeChipBg : palette.border,
                          ),
                        ),
                        child: InkWell(
                          customBorder: const StadiumBorder(),
                          onTap: () => setState(() => _selectedLang = code),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Center(
                              child: Text(
                                FreeCatalogService.comicLanguageLabel(code),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: selected ? activeChipFg : palette.text,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(child: _buildBody(palette, filtered)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(
    ReaderThemePalette palette,
    List<FreeComicEpisode> filtered,
  ) {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: palette.accent));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 38,
                color: palette.mutedText,
              ),
              const SizedBox(height: 12),
              Text(
                'Could not load Pepper&Carrot catalog',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 18,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Check your connection or browse free comic sites inside the app.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: palette.mutedText),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Retry'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _showMoreComicSitesSheet(palette),
                    icon: const Icon(Icons.travel_explore_rounded, size: 18),
                    label: const Text('More free comic sites'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 14,
              mainAxisSpacing: 18,
              childAspectRatio: 0.96,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final ep = filtered[index];
                final isAdded = _existingFor(ep) != null;
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _addOrReadEpisode(ep),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                ep.coverUrl(_selectedLang),
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: palette.surfaceElevated,
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.image_outlined,
                                    color: palette.mutedText,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: Semantics(
                                label: isAdded
                                    ? 'Read Episode ${ep.number}'
                                    : 'Add Episode ${ep.number}',
                                button: true,
                                child: Material(
                                  color: isAdded
                                      ? palette.accent
                                      : Colors.black.withValues(alpha: 0.78),
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => _addOrReadEpisode(ep),
                                    child: SizedBox(
                                      width: 34,
                                      height: 34,
                                      child: Icon(
                                        isAdded
                                            ? Icons.check_rounded
                                            : Icons.arrow_downward_rounded,
                                        size: 17,
                                        color: isAdded
                                            ? Colors.black
                                            : Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'EPISODE ${ep.number}',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          letterSpacing: 1.2,
                          color: palette.mutedText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        ep.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 15.5,
                          color: palette.text,
                        ),
                      ),
                    ],
                  ),
                );
              },
              childCount: filtered.length,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pepper&Carrot is a webcomic by David Revoy, free to share under CC BY 4.0, translated by its readers. Episodes are added to your shelf as comics.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: palette.mutedText,
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                    foregroundColor: palette.text,
                  ),
                  onPressed: () => _showMoreComicSitesSheet(palette),
                  icon: const Icon(Icons.travel_explore_rounded, size: 18),
                  label: const Text('More free comic sites'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
