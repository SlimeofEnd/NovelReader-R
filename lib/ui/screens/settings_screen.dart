import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/backup.dart';
import '../../models/settings.dart';
import '../../services/extension_adapters.dart';
import '../../services/gamification_service.dart';
import '../../services/tts_engine.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import 'achievements_screen.dart';
import 'faq_screen.dart';
import 'history_screen.dart';
import 'settings_subscreens.dart';
import 'vocabulary_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});
  final AppController controller;

  void _editDisplayName(BuildContext context) {
    final ctrl = TextEditingController(text: controller.settings.readerDisplayName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reader profile'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Local display name',
            helperText: 'Stored only on this device. No account needed.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final next = ctrl.text.trim();
              if (next.isNotEmpty) {
                controller.updateSettings(
                  controller.settings.copyWith(readerDisplayName: next),
                );
              }
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showReaderPrefsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => ListenableBuilder(
        listenable: controller,
        builder: (ctx, _) {
          final s = controller.settings;
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Reader preferences',
                  style: TextStyle(fontFamily: 'serif', fontSize: 22, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                const Text('Reading mode', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final m in ReadingMode.values)
                      ChoiceChip(
                        label: Text(m.label),
                        selected: s.readingMode == m,
                        onSelected: (_) => controller
                            .updateSettings(s.copyWith(readingMode: m)),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text('Font', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final f in ReaderFontOption.values)
                      ChoiceChip(
                        label: Text(f.label),
                        selected: s.fontOption == f,
                        onSelected: (_) => controller
                            .updateSettings(s.copyWith(fontOption: f)),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('Font size: ${s.fontSize.round()} pt'),
                Slider(
                  value: s.fontSize,
                  min: 12,
                  max: 36,
                  divisions: 24,
                  onChanged: (v) =>
                      controller.updateSettings(s.copyWith(fontSize: v)),
                ),
                Text('Line spacing: ${s.lineHeight.toStringAsFixed(2)}'),
                Slider(
                  value: s.lineHeight,
                  min: 1.1,
                  max: 2.4,
                  divisions: 13,
                  onChanged: (v) =>
                      controller.updateSettings(s.copyWith(lineHeight: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Drop cap on first paragraph'),
                  value: s.dropCap,
                  onChanged: (v) =>
                      controller.updateSettings(s.copyWith(dropCap: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Italicize quoted dialogue'),
                  value: s.italicDialogue,
                  onChanged: (v) =>
                      controller.updateSettings(s.copyWith(italicDialogue: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show clock & reading strip'),
                  value: s.showStatusStrip,
                  onChanged: (v) =>
                      controller.updateSettings(s.copyWith(showStatusStrip: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Bilingual view'),
                  value: s.bilingualMode,
                  onChanged: (v) =>
                      controller.updateSettings(s.copyWith(bilingualMode: v)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showAmbienceSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: controller,
        builder: (ctx, _) {
          final s = controller.settings;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Background sound',
                    style: TextStyle(fontFamily: 'serif', fontSize: 22, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  Text('Rain · ${(s.ambientRain * 100).round()}%'),
                  Slider(
                    value: s.ambientRain,
                    onChanged: (v) =>
                        controller.updateSettings(s.copyWith(ambientRain: v)),
                  ),
                  Text('Fireplace · ${(s.ambientFireplace * 100).round()}%'),
                  Slider(
                    value: s.ambientFireplace,
                    onChanged: (v) => controller
                        .updateSettings(s.copyWith(ambientFireplace: v)),
                  ),
                  Text('Soft Piano · ${(s.ambientPiano * 100).round()}%'),
                  Slider(
                    value: s.ambientPiano,
                    onChanged: (v) =>
                        controller.updateSettings(s.copyWith(ambientPiano: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Audio ducking under narration'),
                    value: s.ambientDucking,
                    onChanged: (v) =>
                        controller.updateSettings(s.copyWith(ambientDucking: v)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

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
                const Text('Export scope', style: TextStyle(fontWeight: FontWeight.w600)),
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
                DropdownButton<RestoreMode>(
                  value: mode,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                      value: RestoreMode.merge,
                      child: Text('Merge (keep local & add missing)'),
                    ),
                    DropdownMenuItem(
                      value: RestoreMode.replace,
                      child: Text('Replace (scope-safe)'),
                    ),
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
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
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

  void _showAdapterHubSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.72,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Capability & Adapter Hub',
              style: TextStyle(fontFamily: 'serif', fontSize: 22, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            const Text(
              'Clean-room interfaces separating offline core reading from optional formats & sync.',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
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
          ],
        ),
      ),
    );
  }

  void _showInfoDialog(BuildContext context, String title, String body) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body, style: const TextStyle(height: 1.5))),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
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
                        tooltip: cat.isHidden ? 'Show' : 'Hide',
                        icon: Icon(cat.isHidden ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => controller.updateCategory(
                          cat.copyWith(isHidden: !cat.isHidden),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete',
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

  void _showLanguageSheet(BuildContext context, ReaderThemePalette palette) {
    const languages = <({String name, String code, String flag})>[
      (name: 'English', code: 'EN', flag: 'GB'),
      (name: 'Tiếng Việt', code: 'VI', flag: 'VN'),
      (name: 'Bahasa Indonesia', code: 'ID', flag: 'ID'),
      (name: 'ไทย', code: 'TH', flag: 'TH'),
      (name: 'Español', code: 'ES', flag: 'ES'),
      (name: 'Português', code: 'PT', flag: 'BR'),
      (name: 'Français', code: 'FR', flag: 'FR'),
      (name: 'Deutsch', code: 'DE', flag: 'DE'),
      (name: 'Русский', code: 'RU', flag: 'RU'),
      (name: 'العربية', code: 'AR', flag: 'SA'),
      (name: 'हिन्दी', code: 'HI', flag: 'IN'),
      (name: '日本語', code: 'JA', flag: 'JP'),
      (name: '中文', code: 'ZH', flag: 'CN'),
    ];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => ListenableBuilder(
        listenable: controller,
        builder: (ctx, _) {
          final current = controller.settings.appLanguage;
          final isSystem = current == 'System default';
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.78,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: palette.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Icon(Icons.translate_rounded, color: palette.text, size: 22),
                    const SizedBox(width: 10),
                    const Text(
                      'Language',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    controller.updateSettings(
                      controller.settings.copyWith(appLanguage: 'System default'),
                    );
                    Navigator.pop(ctx);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      color: isSystem
                          ? palette.accent.withValues(alpha: 0.16)
                          : palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSystem ? palette.accent : palette.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: palette.background,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.public_rounded,
                              color: palette.mutedText, size: 19),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'System default',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: isSystem ? palette.accent : palette.text,
                            ),
                          ),
                        ),
                        if (isSystem)
                          Icon(Icons.check_rounded, color: palette.accent),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                for (final lang in languages)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      controller.updateSettings(
                        controller.settings.copyWith(appLanguage: lang.name),
                      );
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Saved preferred language: ${lang.name}. (UI copy uses English; Arabic/Hebrew RTL chapters supported natively.)',
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 26,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: palette.surfaceElevated,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: palette.border),
                            ),
                            child: Text(
                              lang.code,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: palette.text,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              lang.name,
                              style: TextStyle(
                                fontSize: 15.5,
                                color: current == lang.name
                                    ? palette.accent
                                    : palette.text,
                                fontWeight: current == lang.name
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                          Text(
                            lang.code,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11.5,
                              color: palette.mutedText,
                            ),
                          ),
                          if (current == lang.name) ...[
                            const SizedBox(width: 8),
                            Icon(Icons.check_rounded,
                                size: 18, color: palette.accent),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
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
    final xp = GamificationService.computeXp(
      controller.activity,
      highlights: controller.highlights.length,
      vocab: controller.vocab.length,
    );
    final rank = GamificationService.computeRank(xp);
    final middleTabs = s.visibleTabs
        .where((t) => t != AppTabId.library && t != AppTabId.settings)
        .map((t) => t.label)
        .join(' · ');

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 170),
          children: [
            const Text(
              'Settings',
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 32,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 12),
            // Local profile row
            _row(
              icon: Icons.person_outline_rounded,
              title: s.readerDisplayName,
              subtitle: 'Local device profile · no sign-up required',
              palette: palette,
              onTap: () => _editDisplayName(context),
            ),
            const SizedBox(height: 12),
            // Amber-bordered Clean-Room Banner (replaces commercial paywall)
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _showAdapterHubSheet(context),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: palette.accent.withValues(alpha: 0.45),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      palette.accent.withValues(alpha: 0.14),
                      palette.surface,
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.accent,
                      ),
                      child: const Icon(
                        Icons.verified_user_outlined,
                        color: Color(0xFF1A1510),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Offline & Ad-Free',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'All core features unlocked · open Adapter Hub',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: palette.accent),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            _sectionHeader('READING', palette),
            _row(
              icon: Icons.text_fields_rounded,
              title: 'Reader preferences',
              subtitle: '${s.readingMode.label} · ${s.fontSize.round()} pt · ${s.fontOption.label}',
              palette: palette,
              onTap: () => _showReaderPrefsSheet(context),
            ),
            _row(
              icon: Icons.record_voice_over_outlined,
              title: 'Listening settings',
              subtitle: '${VoiceCatalog.byId(s.selectedVoiceId).name} · ${s.ttsRate.toStringAsFixed(2)}×',
              palette: palette,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ListeningSettingsScreen(controller: controller),
                ),
              ),
            ),
            _row(
              icon: Icons.graphic_eq_rounded,
              title: 'Background sound',
              subtitle: 'Rain, fireplace, soft piano & ducking',
              palette: palette,
              onTap: () => _showAmbienceSheet(context),
            ),
            _row(
              icon: Icons.auto_awesome_outlined,
              title: 'AI features',
              subtitle: 'Translate and summarize chapters',
              palette: palette,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AiFeaturesScreen(controller: controller),
                ),
              ),
            ),
            _row(
              icon: Icons.menu_book_outlined,
              title: 'Vocabulary',
              subtitle: 'Words you saved from the dictionary (${controller.vocab.length})',
              palette: palette,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => VocabularyScreen(controller: controller),
                ),
              ),
            ),
            const SizedBox(height: 18),
            _sectionHeader('YOUR READING', palette),
            _row(
              icon: Icons.workspace_premium_outlined,
              title: 'Reading progress',
              subtitle: '${rank.rankName} · Level ${rank.level}',
              palette: palette,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AchievementsScreen(controller: controller),
                ),
              ),
            ),
            const SizedBox(height: 18),
            _sectionHeader('DATA', palette),
            _row(
              icon: Icons.download_outlined,
              title: 'Download settings',
              subtitle: 'Wi-Fi, automatic downloads, imported books',
              palette: palette,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DownloadSettingsScreen(controller: controller),
                ),
              ),
            ),
            _row(
              icon: Icons.cloud_done_outlined,
              title: 'Downloads',
              subtitle: '${controller.activeNovels.fold<int>(0, (s, n) => s + n.chapters.length)} offline chapters saved',
              palette: palette,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => StorageScreen(controller: controller),
                ),
              ),
            ),
            _row(
              icon: Icons.sync_rounded,
              title: 'Update status',
              subtitle: 'Check all web novels for new chapters',
              palette: palette,
              onTap: () {
                final added = controller.checkAllWebUpdates();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Checked web novels · $added new chapter(s).')),
                );
              },
            ),
            _row(
              icon: Icons.storage_rounded,
              title: 'Storage',
              subtitle: 'Local footprint & eviction policy',
              palette: palette,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => StorageScreen(controller: controller),
                ),
              ),
            ),
            _row(
              icon: Icons.folder_outlined,
              title: 'Categories & privacy',
              subtitle: '${controller.categories.length} shelves · hidden excluded from stats',
              palette: palette,
              onTap: () => _showCategoryManager(context),
            ),
            _row(
              icon: Icons.backup_outlined,
              title: 'Backup & restore',
              subtitle: 'Merge or scope-safe Replace JSON',
              palette: palette,
              onTap: () => _showBackupDialog(context),
            ),
            _row(
              icon: Icons.history_rounded,
              title: 'Reading history',
              subtitle: 'Find and add back removed novels',
              palette: palette,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => HistoryScreen(controller: controller),
                ),
              ),
            ),
            const SizedBox(height: 18),
            _sectionHeader('APP', palette),
            _row(
              icon: Icons.contrast_rounded,
              title: 'Appearance',
              subtitle: s.themePreset.label,
              palette: palette,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AppearanceScreen(controller: controller),
                ),
              ),
            ),
            _row(
              icon: Icons.translate_rounded,
              title: 'Language',
              subtitle: s.appLanguage,
              palette: palette,
              onTap: () => _showLanguageSheet(context, palette),
            ),
            _row(
              icon: Icons.view_column_outlined,
              title: 'Tab bar',
              subtitle: middleTabs.isEmpty ? 'Customize tabs' : middleTabs,
              palette: palette,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => TabBarSettingsScreen(controller: controller),
                ),
              ),
            ),
            _row(
              icon: Icons.notifications_none_rounded,
              title: 'Notifications',
              subtitle: s.notificationsEnabled ? 'Chapter & reading alerts' : 'Muted',
              palette: palette,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => NotificationsSettingsScreen(controller: controller),
                ),
              ),
            ),
            // Resume where I left off switch row matching Screenshot 8
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(Icons.replay_rounded, color: palette.mutedText, size: 22),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Resume where I left off',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          'Reopen the last chapter when launching the app',
                          style: TextStyle(color: palette.mutedText, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: s.resumeOnLaunch,
                    activeTrackColor: palette.accent,
                    onChanged: (v) => controller
                        .updateSettings(s.copyWith(resumeOnLaunch: v)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _sectionHeader('COMMUNITY & EXTENSIONS', palette),
            _row(
              icon: Icons.extension_outlined,
              title: 'Capability & Adapter Hub',
              subtitle: 'OPDS, Comics, Audiobooks & sync interfaces',
              palette: palette,
              onTap: () => _showAdapterHubSheet(context),
            ),
            _row(
              icon: Icons.share_outlined,
              title: 'Share app',
              subtitle: 'Copy repository link',
              palette: palette,
              onTap: () {
                Clipboard.setData(
                  const ClipboardData(text: 'https://github.com/SlimeofEnd/NovelReader-R'),
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Repository link copied.')),
                );
              },
            ),
            const SizedBox(height: 18),
            _sectionHeader('SUPPORT', palette),
            _row(
              icon: Icons.help_outline_rounded,
              title: 'FAQ',
              subtitle: 'Answers to common questions',
              palette: palette,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FaqScreen(controller: controller),
                ),
              ),
            ),
            _row(
              icon: Icons.feedback_outlined,
              title: 'Feedback & diagnostics',
              subtitle: 'Copy local diagnostic summary',
              palette: palette,
              onTap: () {
                final summary =
                    'NovelReader-R 1.0.0 · titles=${controller.activeNovels.length} · theme=${s.themePreset.name} · mode=${s.readingMode.name}';
                Clipboard.setData(ClipboardData(text: summary));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Diagnostic summary copied to clipboard.')),
                );
              },
            ),
            _row(
              icon: Icons.auto_awesome,
              title: 'What\'s New',
              subtitle: 'See what changed in this version',
              palette: palette,
              onTap: () => _showInfoDialog(
                context,
                'What\'s New · v1.0.0 (Clean-Room)',
                '• Added Discover tab with Top picks, search, source cards, CUSTOM badges, and star toggles.\n'
                    '• Redesigned Library with top utility circles, italic serif heading, category dots + counts, hero Resume card, and Grid/List/Compact toggle.\n'
                    '• Upgraded Reading Stats with Custom date ranges, novel filter, 3-way Activity toggle, 24-hour Rhythm histogram, Genre bars, and Books in period.\n'
                    '• Grouped Settings into clean sections with focused sheets and dedicated Reading Progress (9×9 ranks + 55 badges) screen.',
              ),
            ),
            _row(
              icon: Icons.description_outlined,
              title: 'Licenses',
              subtitle: 'Open-source packages & clean-room notice',
              palette: palette,
              onTap: () => _showInfoDialog(
                context,
                'Licenses & Clean-Room Notice',
                'NovelReader-R is built in Flutter/Dart with archive, xml, http, shared_preferences, file_picker, and intl.\n\n'
                    'Clean-room implementation authored from scratch based on public functional specifications only. No proprietary binaries, code, logos, or assets are included.',
              ),
            ),
            const SizedBox(height: 28),
            // Centered footer matching Screenshot 9
            Center(
              child: Column(
                children: [
                  Text(
                    'NovelReader-R',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 18,
                      color: palette.mutedText,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Version 1.0.0 · Clean-Room Edition',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: palette.mutedText.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, ReaderThemePalette palette) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          title,
          style: TextStyle(
            color: palette.mutedText,
            fontFamily: 'monospace',
            fontSize: 11,
            letterSpacing: 1.5,
          ),
        ),
      );

  Widget _row({
    required IconData icon,
    required String title,
    required String subtitle,
    required ReaderThemePalette palette,
    required VoidCallback onTap,
  }) =>
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
          child: Row(
            children: [
              Icon(icon, color: palette.mutedText, size: 22),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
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
              Icon(Icons.chevron_right_rounded,
                  color: palette.mutedText, size: 20),
            ],
          ),
        ),
      );
}
