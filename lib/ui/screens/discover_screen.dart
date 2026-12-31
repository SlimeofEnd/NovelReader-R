import 'package:flutter/material.dart';

import '../../models/source_item.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/import_sheet.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  String _query = '';
  bool _editing = false;

  void _showAddCustomSourceDialog() {
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add custom source'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Source name',
                hintText: 'e.g. My Novel Feed',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: urlCtrl,
              decoration: const InputDecoration(
                labelText: 'Base URL',
                hintText: 'https://example.org or demo://my-feed',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              widget.controller.addCustomSource(
                name: nameCtrl.text,
                baseUrl: urlCtrl.text,
              );
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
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
        onTap: () => showAddImportSheet(
          context,
          widget.controller,
          initialUrl: s.baseUrl,
          sourceHint: s.name,
        ),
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
                  margin: const EdgeInsets.only(right: 6),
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
              if (_editing && s.isCustom)
                IconButton(
                  tooltip: 'Remove custom source',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  color: Colors.redAccent,
                  onPressed: () => widget.controller.deleteCustomSource(s.id),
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
    final topPicks = filtered.where((s) => s.isFavorite).toList();
    final others = filtered.where((s) => !s.isFavorite).toList();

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
                        '${c.sources.length} SOURCES',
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
            if (_editing) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _showAddCustomSourceDialog,
                icon: const Icon(Icons.add_link),
                label: const Text('Add custom source'),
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
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${topPicks.length}',
                      style: TextStyle(
                        color: palette.accent,
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final s in topPicks) _sourceTile(s, palette),
              const SizedBox(height: 10),
            ],
            if (others.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 10, top: 4),
                child: Text(
                  'ALL SOURCES',
                  style: TextStyle(
                    color: palette.mutedText,
                    fontFamily: 'monospace',
                    fontSize: 11,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
              for (final s in others) _sourceTile(s, palette),
            ],
            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 30),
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
                        initialUrl: 'demo://${_query.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-')}',
                      ),
                      icon: const Icon(Icons.download),
                      label: const Text('Import as demo novel'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
