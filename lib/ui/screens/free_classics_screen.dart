import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/novel_search_service.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/pill_app_bar.dart';
import 'in_app_browser_screen.dart';
import 'reader_screen.dart';

/// Native "Free classics" catalog backed by the public Project Gutenberg
/// Gutendex JSON API (cover thumbnails, search, language filter pills, and
/// one-tap offline EPUB import straight into the user's Library).
class FreeClassicsScreen extends StatefulWidget {
  const FreeClassicsScreen({
    super.key,
    required this.controller,
    this.searchService,
  });

  final AppController controller;
  final NovelSearchService? searchService;

  @override
  State<FreeClassicsScreen> createState() => _FreeClassicsScreenState();
}

class _FreeClassicsScreenState extends State<FreeClassicsScreen> {
  static const List<({String code, String label})> _languages = [
    (code: 'en', label: 'English'),
    (code: 'fr', label: 'Français'),
    (code: 'de', label: 'Deutsch'),
    (code: 'es', label: 'Español'),
    (code: 'it', label: 'Italiano'),
    (code: 'pt', label: 'Português'),
    (code: 'ja', label: '日本語'),
  ];

  late final NovelSearchService _searchService;
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;

  String _language = 'en';
  bool _loading = true;
  String? _error;
  String? _downloadingUrl;
  List<SearchNovelResult> _items = const [];
  int _requestSeq = 0;

  @override
  void initState() {
    super.initState();
    _searchService = widget.searchService ?? NovelSearchService();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final seq = ++_requestSeq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await _searchService.browseGutendex(
        query: _searchCtrl.text.trim(),
        language: _language,
        limit: 24,
      );
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _items = results;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _onQueryChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 420), _load);
    setState(() {});
  }

  String? _existingNovelIdFor(SearchNovelResult item) {
    for (final n in widget.controller.activeNovels) {
      if (n.sourceUrl == item.pageUrl) return n.id;
    }
    return null;
  }

  Future<void> _downloadOrOpen(SearchNovelResult item) async {
    final existingId = _existingNovelIdFor(item);
    if (existingId != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReaderScreen(
            controller: widget.controller,
            novelId: existingId,
          ),
        ),
      );
      return;
    }
    if (_downloadingUrl != null) return;
    if (item.epubUrl == null || item.epubUrl!.isEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => InAppBrowserScreen(
            controller: widget.controller,
            initialUrl: item.pageUrl,
            sourceName: item.sourceName,
          ),
        ),
      );
      return;
    }
    setState(() => _downloadingUrl = item.pageUrl);
    try {
      final novel = await widget.controller.importEpubFromUrl(
        item.epubUrl!,
        fallbackTitle: item.title,
        coverUrl: item.coverUrl,
        sourceUrl: item.pageUrl,
        sourceName: item.sourceName,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Added "${novel.displayTitle}" (${novel.chapters.length} chapters).',
          ),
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
          content: Text('Download failed: $e'),
          action: SnackBarAction(
            label: 'Browse',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => InAppBrowserScreen(
                  controller: widget.controller,
                  initialUrl: item.pageUrl,
                  sourceName: item.sourceName,
                ),
              ),
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _downloadingUrl = null);
      }
    }
  }

  /// Gutendex returns "Last, First" — display "First Last" when unambiguous.
  String _formatAuthor(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return 'Unknown author';
    if (!clean.contains(';') && clean.split(',').length == 2) {
      final parts = clean.split(',').map((s) => s.trim()).toList();
      if (parts[0].isNotEmpty && parts[1].isNotEmpty) {
        return '${parts[1]} ${parts[0]}';
      }
    }
    return clean;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final palette = ReaderThemePalette.resolve(widget.controller.settings);
        final hasQuery = _searchCtrl.text.trim().isNotEmpty;
        final activeChipBg =
            palette.isDark ? const Color(0xFFEEE8DF) : palette.text;
        final activeChipFg =
            palette.isDark ? const Color(0xFF1A1510) : palette.background;

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PillAppBar(title: 'Free classics', palette: palette),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: _onQueryChanged,
                    onSubmitted: (_) => _load(),
                    textInputAction: TextInputAction.search,
                    style: TextStyle(color: palette.text, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: 'Title or author',
                      hintStyle: TextStyle(color: palette.mutedText),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: palette.mutedText,
                        size: 20,
                      ),
                      suffixIcon: hasQuery
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: Icon(
                                Icons.close_rounded,
                                color: palette.mutedText,
                                size: 18,
                              ),
                              onPressed: () {
                                _searchCtrl.clear();
                                _load();
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: palette.surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: palette.border),
                      ),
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
                ),
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _languages.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final lang = _languages[i];
                      final selected = _language == lang.code;
                      return Material(
                        color: selected ? activeChipBg : palette.surface,
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: selected ? activeChipBg : palette.border,
                          ),
                        ),
                        child: InkWell(
                          customBorder: const StadiumBorder(),
                          onTap: () {
                            if (_language == lang.code) return;
                            setState(() => _language = lang.code);
                            _load();
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Center(
                              child: Text(
                                lang.label,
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
                  child: Text(
                    hasQuery ? 'SEARCH RESULTS' : 'MOST POPULAR',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      letterSpacing: 1.5,
                      color: palette.mutedText,
                    ),
                  ),
                ),
                Expanded(child: _buildBody(palette)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(ReaderThemePalette palette) {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: palette.accent),
      );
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
                'Could not load Project Gutenberg catalog',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 18,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Check your connection or browse Project Gutenberg directly in the in-app browser.',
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
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => InAppBrowserScreen(
                          controller: widget.controller,
                          initialUrl: 'https://www.gutenberg.org',
                          sourceName: 'Project Gutenberg',
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.public_rounded, size: 18),
                    label: const Text('Open website'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Text(
          'No free classics matched your search.',
          style: TextStyle(color: palette.mutedText, fontSize: 14),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      itemCount: _items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (_, i) {
        final item = _items[i];
        final isDownloading = _downloadingUrl == item.pageUrl;
        final isAdded = _existingNovelIdFor(item) != null;
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _downloadOrOpen(item),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
              child: Row(
                children: [
                  _ClassicCoverThumb(
                    title: item.title,
                    coverUrl: item.coverUrl,
                    palette: palette,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 16.5,
                            height: 1.2,
                            fontWeight: FontWeight.w500,
                            color: palette.text,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatAuthor(item.author),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Semantics(
                    label: isAdded
                        ? 'Open ${item.title}'
                        : 'Download ${item.title}',
                    button: true,
                    child: Material(
                      color: isAdded
                          ? palette.accent.withValues(alpha: 0.16)
                          : palette.surfaceElevated,
                      shape: CircleBorder(
                        side: BorderSide(
                          color: isAdded ? palette.accent : palette.border,
                        ),
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => _downloadOrOpen(item),
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Center(
                            child: isDownloading
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: palette.accent,
                                    ),
                                  )
                                : Icon(
                                    isAdded
                                        ? Icons.check_rounded
                                        : Icons.arrow_downward_rounded,
                                    size: 18,
                                    color: isAdded
                                        ? palette.accent
                                        : palette.text,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ClassicCoverThumb extends StatelessWidget {
  const _ClassicCoverThumb({
    required this.title,
    required this.coverUrl,
    required this.palette,
  });

  final String title;
  final String? coverUrl;
  final ReaderThemePalette palette;

  Widget _fallback() {
    final letter = title.trim().isNotEmpty ? title.trim()[0].toUpperCase() : '?';
    return Container(
      width: 48,
      height: 68,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.border),
      ),
      child: Text(
        letter,
        style: TextStyle(
          fontFamily: 'serif',
          fontSize: 22,
          color: palette.mutedText,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = coverUrl;
    if (url == null || url.isEmpty) return _fallback();
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.network(
        url,
        width: 48,
        height: 68,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(),
      ),
    );
  }
}
