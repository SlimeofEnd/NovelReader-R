import 'dart:convert';

import 'package:flutter/material.dart';

import '../../services/plugins/source_plugin.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/pill_app_bar.dart';
import 'in_app_browser_screen.dart';

/// Modular Source Plugins manager screen letting users inspect every built-in
/// site plugin by engine family, toggle plugins on/off, browse a plugin's
/// site directly, and import/remove custom JSON declarative plugin manifests.
class PluginsScreen extends StatefulWidget {
  const PluginsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<PluginsScreen> createState() => _PluginsScreenState();
}

class _PluginsScreenState extends State<PluginsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  SourcePluginFamily? _familyFilter;

  static const _sampleManifest = '''{
  "id": "example-novel-site",
  "name": "Example Novels",
  "domains": ["example-novels.org"],
  "language": "en",
  "searchUrlTemplate": "https://example-novels.org/?s={query}",
  "profile": {
    "titlePatterns": ["<h1[^>]+class=[\\"'][^\\"']*entry-title[^\\"']*[\\"'][^>]*>"],
    "tocContainerPatterns": ["<div[^>]+class=[\\"'][^\\"']*chapter-list[^\\"']*[\\"'][^>]*>"],
    "chapterBodyPatterns": ["<div[^>]+class=[\\"'][^\\"']*chapter-content[^\\"']*[\\"'][^>]*>"],
    "reverseToc": false
  }
}''';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showImportDialog(ReaderThemePalette palette) {
    final jsonCtrl = TextEditingController(text: _sampleManifest);
    String? errorMsg;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Import JSON plugin'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add a self-contained declarative HTML plugin without rebuilding the app.',
                    style: TextStyle(fontSize: 12.5, color: palette.mutedText),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: jsonCtrl,
                    maxLines: 10,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      errorText: errorMsg,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                try {
                  final decoded = jsonDecode(jsonCtrl.text.trim());
                  if (decoded is! Map<String, dynamic>) {
                    throw const FormatException('Root JSON must be an object.');
                  }
                  final plugin = widget.controller.importCustomPluginJson(
                    jsonCtrl.text.trim(),
                  );
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Installed plugin "${plugin.name}".'),
                    ),
                  );
                } catch (e) {
                  setDialogState(() => errorMsg = '$e');
                }
              },
              child: const Text('Install'),
            ),
          ],
        ),
      ),
    ).whenComplete(jsonCtrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final palette = ReaderThemePalette.resolve(
          widget.controller.settings,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );
        final registry = widget.controller.pluginRegistry;
        final all = registry.allPlugins;
        final enabledCount = all.where((p) => registry.isEnabled(p.id)).length;
        final q = _query.trim().toLowerCase();

        final filtered = all.where((p) {
          if (_familyFilter != null && p.metadata.family != _familyFilter) {
            return false;
          }
          if (q.isEmpty) return true;
          return p.name.toLowerCase().contains(q) ||
              p.id.toLowerCase().contains(q) ||
              p.metadata.domains.any((d) => d.toLowerCase().contains(q)) ||
              p.metadata.family.label.toLowerCase().contains(q);
        }).toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PillAppBar(
                  title: 'Source Plugins',
                  palette: palette,
                  trailing: Material(
                    color: palette.surface,
                    shape: CircleBorder(
                      side: BorderSide(color: palette.border),
                    ),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _showImportDialog(palette),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.add_rounded,
                          color: palette.accent,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                    children: [
              Row(
                children: [
                  Text(
                    '$enabledCount / ${all.length} ENABLED',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      letterSpacing: 1.4,
                      color: palette.mutedText,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => _showImportDialog(palette),
                    icon: Icon(Icons.code_rounded, size: 17, color: palette.accent),
                    label: Text(
                      'Import JSON',
                      style: TextStyle(color: palette.accent),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search plugins or domains...',
                  prefixIcon: Icon(Icons.search, color: palette.mutedText),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close_rounded, color: palette.mutedText),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All'),
                        selected: _familyFilter == null,
                        selectedColor: palette.accent,
                        onSelected: (_) => setState(() => _familyFilter = null),
                      ),
                    ),
                    for (final fam in SourcePluginFamily.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(fam.label),
                          selected: _familyFilter == fam,
                          selectedColor: palette.accent,
                          onSelected: (_) => setState(() {
                            _familyFilter = _familyFilter == fam ? null : fam;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              for (final p in filtered)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Color(p.metadata.badgeColorValue),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          p.metadata.resolvedIconLetter,
                          maxLines: 1,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.name,
                              style: TextStyle(
                                color: palette.text,
                                fontWeight: FontWeight.w600,
                                fontSize: 14.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              p.metadata.domains.length > 1
                                  ? '${p.metadata.primaryDomain} (+${p.metadata.domains.length - 1})'
                                  : p.metadata.primaryDomain,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.mutedText,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.surfaceElevated,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: palette.border),
                                  ),
                                  child: Text(
                                    p.metadata.family.label,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: palette.mutedText,
                                    ),
                                  ),
                                ),
                                if (p.metadata.supportsEpub)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.accent.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'EPUB',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: palette.accent,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                if (p.metadata.statusNote != null)
                                  Text(
                                    p.metadata.statusNote!,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: palette.mutedText,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: registry.isEnabled(p.id),
                            activeThumbColor: palette.accent,
                            onChanged: (v) =>
                                widget.controller.togglePlugin(p.id, v),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (p.metadata.resolvedBaseUrl.isNotEmpty)
                                IconButton(
                                  tooltip: 'Open in browser',
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    Icons.open_in_browser_rounded,
                                    size: 18,
                                    color: palette.mutedText,
                                  ),
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => InAppBrowserScreen(
                                        controller: widget.controller,
                                        initialUrl: p.metadata.resolvedBaseUrl,
                                        sourceName: p.name,
                                      ),
                                    ),
                                  ),
                                ),
                              if (p.metadata.family == SourcePluginFamily.custom)
                                IconButton(
                                  tooltip: 'Remove custom plugin',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: Color(0xFFC15550),
                                  ),
                                  onPressed: () =>
                                      widget.controller.removeCustomPlugin(p.id),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
