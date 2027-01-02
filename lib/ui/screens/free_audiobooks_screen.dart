import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/novel.dart';
import '../../services/free_catalog_service.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/pill_app_bar.dart';
import 'in_app_browser_screen.dart';

/// Native "Free audiobooks" catalog backed by the public LibriVox collection
/// on Internet Archive (`collection:librivoxaudio`). Adds entries to the shelf
/// and opens Internet Archive's HTML5 player / download page in-app.
class FreeAudiobooksScreen extends StatefulWidget {
  const FreeAudiobooksScreen({
    super.key,
    required this.controller,
    this.catalogService,
  });

  final AppController controller;
  final FreeCatalogService? catalogService;

  @override
  State<FreeAudiobooksScreen> createState() => _FreeAudiobooksScreenState();
}

class _FreeAudiobooksScreenState extends State<FreeAudiobooksScreen> {
  static const List<({String code, String label})> _languages = [
    (code: 'English', label: 'English'),
    (code: 'German', label: 'Deutsch'),
    (code: 'Spanish', label: 'Español'),
    (code: 'French', label: 'Français'),
    (code: 'Dutch', label: 'Nederlands'),
    (code: 'Italian', label: 'Italiano'),
    (code: 'Portuguese', label: 'Português'),
  ];

  late final FreeCatalogService _catalog;
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;

  String _language = 'English';
  bool _loading = true;
  String? _error;
  List<FreeAudiobookItem> _items = const [];
  int _requestSeq = 0;

  @override
  void initState() {
    super.initState();
    _catalog = widget.catalogService ?? FreeCatalogService();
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
      final results = await _catalog.browseLibriVox(
        query: _searchCtrl.text.trim(),
        language: _language,
        rows: 24,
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

  Novel? _existingFor(FreeAudiobookItem item) {
    for (final n in widget.controller.activeNovels) {
      if (n.sourceUrl == item.pageUrl) return n;
    }
    return null;
  }

  void _openInBrowser(String url, String name) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InAppBrowserScreen(
          controller: widget.controller,
          initialUrl: url,
          sourceName: name,
        ),
      ),
    );
  }

  void _saveOrOpen(FreeAudiobookItem item) {
    final existing = _existingFor(item);
    if (existing != null) {
      _openInBrowser(item.pageUrl, 'LibriVox');
      return;
    }
    final now = DateTime.now();
    final novel = Novel(
      id: 'librivox-${item.identifier}-${now.microsecondsSinceEpoch}',
      title: item.title,
      author: item.author,
      synopsis: item.synopsis.isNotEmpty
          ? item.synopsis
          : 'Public-domain LibriVox volunteer recording hosted on Internet Archive.',
      sourceKind: SourceKind.audiobook,
      sourceFormat: 'AUDIO',
      sourceUrl: item.pageUrl,
      sourceName: 'LibriVox',
      coverUrl: item.coverUrl,
      tags: [
        'Audiobook',
        'LibriVox',
        if (item.runtimeLabel.isNotEmpty) item.runtimeLabel,
      ],
      status: ReadingStatus.planToRead,
      addedAt: now,
      chapters: [
        Chapter(
          id: 'librivox-${item.identifier}-info',
          index: 0,
          title: 'Listen on Internet Archive',
          paragraphs: [
            item.synopsis.isNotEmpty
                ? item.synopsis
                : 'Stream or download MP3/M4B tracks directly from Internet Archive.',
            'Source: ${item.pageUrl}',
          ],
          sourceUrl: item.pageUrl,
          isDownloaded: true,
          updatedAt: now,
        ),
      ],
    );
    widget.controller.addImportedNovel(novel);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Saved "${item.title}" to Library. Open to stream or download MP3/M4B.',
        ),
        action: SnackBarAction(
          label: 'Listen',
          onPressed: () => _openInBrowser(item.pageUrl, 'LibriVox'),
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
                PillAppBar(
                  title: 'Free audiobooks',
                  palette: palette,
                  trailing: Semantics(
                    label: 'Browse LibriVox website',
                    button: true,
                    child: Material(
                      color: palette.surface,
                      shape: CircleBorder(
                        side: BorderSide(color: palette.border),
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () =>
                            _openInBrowser('https://librivox.org', 'LibriVox'),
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
                'Could not load LibriVox catalog',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 18,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Check your connection or browse LibriVox directly in the in-app browser.',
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
                    onPressed: () =>
                        _openInBrowser('https://librivox.org', 'LibriVox'),
                    icon: const Icon(Icons.public_rounded, size: 18),
                    label: const Text('Open LibriVox'),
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
          'No free audiobooks matched your search.',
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
        final isAdded = _existingFor(item) != null;
        final meta = item.runtimeLabel.isNotEmpty
            ? '${item.author} · ${item.runtimeLabel}'
            : item.author;
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _saveOrOpen(item),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      item.coverUrl,
                      width: 52,
                      height: 52,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 52,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: palette.surfaceElevated,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: palette.border),
                        ),
                        child: Icon(
                          Icons.headphones_rounded,
                          size: 22,
                          color: palette.mutedText,
                        ),
                      ),
                    ),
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
                          meta,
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
                        ? 'Listen to ${item.title}'
                        : 'Save ${item.title}',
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
                        onTap: () => _saveOrOpen(item),
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            isAdded
                                ? Icons.check_rounded
                                : Icons.arrow_downward_rounded,
                            size: 18,
                            color: isAdded ? palette.accent : palette.text,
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
