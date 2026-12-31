import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/backup.dart';
import '../../models/settings.dart';
import '../../services/extension_adapters.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});
  final AppController controller;

  void _showBackupDialog(BuildContext context) {
    final pasteCtrl = TextEditingController();
    var scope = BackupScope.full;
    var mode = RestoreMode.merge;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Backup & restore'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Export scope',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                DropdownButton<BackupScope>(
                  value: scope,
                  isExpanded: true,
                  items: BackupScope.values
                      .map((s) => DropdownMenuItem(value: s, child: Text(s.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => scope = v);
                  },
                ),
                FilledButton.icon(
                  onPressed: () {
                    final json = controller.exportBackupJson(scope: scope);
                    Clipboard.setData(ClipboardData(text: json));
                    pasteCtrl.text = json;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Backup JSON copied to clipboard.')),
                    );
                  },
                  icon: const Icon(Icons.copy, size: 17),
                  label: const Text('Export JSON to clipboard'),
                ),
                const Divider(height: 24),
                const Text(
                  'Restore JSON (books-only Replace never clears web novels)',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 6),
                DropdownButton<RestoreMode>(
                  value: mode,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: RestoreMode.merge, child: Text('Merge (keep local & add missing)')),
                    DropdownMenuItem(value: RestoreMode.replace, child: Text('Replace (scope-safe)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => mode = v);
                  },
                ),
                TextField(
                  controller: pasteCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: 'Paste backup JSON here...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () {
                try {
                  controller.restoreBackupJson(pasteCtrl.text, mode: mode);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Backup restored successfully.')),
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Restore failed: $e')),
                  );
                }
              },
              child: const Text('Restore'),
            ),
          ],
        ),
      ),
    );
  }

  void _showCategoryManager(BuildContext context) {
    final nameCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => ListenableBuilder(
        listenable: controller,
        builder: (ctx, _) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Categories & privacy',
                style: TextStyle(fontFamily: 'serif', fontSize: 21, fontWeight: FontWeight.w600),
              ),
              const Text(
                'Hidden categories are excluded from Reading Stats.',
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'New category',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle),
                    onPressed: () {
                      controller.addCategory(nameCtrl.text);
                      nameCtrl.clear();
                    },
                  ),
                ],
              ),
              for (final cat in controller.categories)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(cat.name),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: cat.isHidden ? 'Show category' : 'Hide category',
                        icon: Icon(cat.isHidden ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => controller.updateCategory(
                          cat.copyWith(isHidden: !cat.isHidden),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete category',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => controller.deleteCategory(cat.id),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTranslationSettings(BuildContext context) {
    final s = controller.settings;
    final endpointCtrl = TextEditingController(text: s.translationApiEndpoint);
    final modelCtrl = TextEditingController(text: s.translationModel);
    final keyCtrl = TextEditingController(text: s.translationApiKey);
    final langCtrl = TextEditingController(text: s.targetLanguage);
    var provider = s.translationProvider;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Translation provider (BYOK)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<TranslationProviderKind>(
                  initialValue: provider,
                  decoration: const InputDecoration(labelText: 'Provider'),
                  items: TranslationProviderKind.values
                      .map((p) => DropdownMenuItem(value: p, child: Text(p.label)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => provider = v);
                  },
                ),
                TextField(
                  controller: langCtrl,
                  decoration: const InputDecoration(labelText: 'Target language'),
                ),
                TextField(
                  controller: modelCtrl,
                  decoration: const InputDecoration(labelText: 'Model (optional)'),
                ),
                TextField(
                  controller: endpointCtrl,
                  decoration: const InputDecoration(labelText: 'Custom endpoint (optional)'),
                ),
                TextField(
                  controller: keyCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'API key (kept out of backups)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                controller.updateSettings(
                  controller.settings.copyWith(
                    translationProvider: provider,
                    targetLanguage: langCtrl.text.trim().isEmpty
                        ? 'English'
                        : langCtrl.text.trim(),
                    translationModel: modelCtrl.text.trim(),
                    translationApiEndpoint: endpointCtrl.text.trim(),
                    translationApiKey: keyCtrl.text.trim(),
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = controller.settings;
    final palette = ReaderThemePalette.resolve(
      s,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 156),
          children: [
            const Text(
              'Settings',
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 28,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            const Text('Paper Theme', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in ReaderThemePreset.values)
                  ChoiceChip(
                    label: Text(preset.label),
                    selected: s.themePreset == preset,
                    onSelected: (_) => controller
                        .updateSettings(s.copyWith(themePreset: preset)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Accent Color', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: [
                for (final sw in AccentSwatches.options)
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => controller
                        .updateSettings(s.copyWith(accentColorValue: sw.value)),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Color(sw.value),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: s.accentColorValue == sw.value
                              ? palette.text
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const Divider(height: 28),
            const Text('Navigation & Library', style: TextStyle(fontWeight: FontWeight.w600)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Floating bottom tab bar'),
              value: s.floatingTabBar,
              onChanged: (v) =>
                  controller.updateSettings(s.copyWith(floatingTabBar: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show Reading Lamp on Library'),
              value: s.showReadingLamp,
              onChanged: (v) =>
                  controller.updateSettings(s.copyWith(showReadingLamp: v)),
            ),
            const Text('Visible tabs (pick 4 to 6)', style: TextStyle(fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final tab in AppTabId.values)
                  FilterChip(
                    label: Text(tab.label),
                    selected: s.visibleTabs.contains(tab),
                    onSelected: (selected) {
                      final next = List<AppTabId>.from(s.visibleTabs);
                      if (selected) {
                        if (!next.contains(tab) && next.length < 6) next.add(tab);
                      } else if (next.length > 4 && tab != AppTabId.settings && tab != AppTabId.library) {
                        next.remove(tab);
                      }
                      controller.updateSettings(s.copyWith(visibleTabs: next));
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.folder_outlined),
              title: const Text('Categories & hidden shelves'),
              subtitle: Text('${controller.categories.length} categories'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showCategoryManager(context),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.flag_outlined),
              title: Text('Daily reading goal: ${s.dailyGoalMinutes} min'),
              subtitle: Slider(
                value: s.dailyGoalMinutes.toDouble(),
                min: 5,
                max: 120,
                divisions: 23,
                onChanged: (v) => controller
                    .updateSettings(s.copyWith(dailyGoalMinutes: v.round())),
              ),
            ),
            const Divider(height: 24),
            const Text('Data & Translation', style: TextStyle(fontWeight: FontWeight.w600)),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.save_alt),
              title: const Text('Backup & restore (JSON)'),
              subtitle: const Text('Merge or scope-safe Replace'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showBackupDialog(context),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.translate),
              title: const Text('Translation provider (BYOK)'),
              subtitle: Text(s.translationProvider.label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showTranslationSettings(context),
            ),
            const Divider(height: 24),
            const Text(
              'Capability & Adapter Hub',
              style: TextStyle(fontFamily: 'serif', fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Clean-room interfaces separating core offline reading from optional formats & sync.',
              style: TextStyle(color: palette.mutedText, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            for (final d in ExtensionAdapterRegistry.descriptors)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(d.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: Text(d.description, style: const TextStyle(fontSize: 12)),
                  trailing: Chip(
                    label: Text(d.state.label, style: const TextStyle(fontSize: 10.5)),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Text(
              'NovelReader-R · Clean-room, ad-free, offline-first reader built from public specifications only.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.mutedText, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}
