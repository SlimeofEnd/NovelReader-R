import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/source_item.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/import_sheet.dart';
import 'in_app_browser_screen.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  String _query = '';
  bool _editing = false;
  bool _showHidden = false;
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
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Find a novel or source by title',
                prefixIcon: Icon(Icons.search, color: palette.mutedText),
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
