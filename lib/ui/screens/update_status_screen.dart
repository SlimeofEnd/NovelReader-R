import 'package:flutter/material.dart';

import '../../models/novel.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/pill_app_bar.dart';

/// Dedicated Update Status screen showing web novel update states and
/// a pinned check action matching the reference layout.
class UpdateStatusScreen extends StatelessWidget {
  const UpdateStatusScreen({super.key, required this.controller});
  final AppController controller;

  String _domainFor(Novel n) {
    final uri = n.sourceUrl != null ? Uri.tryParse(n.sourceUrl!) : null;
    if (uri != null && uri.host.isNotEmpty) return uri.host;
    final src = n.sourceName;
    return (src != null && src.isNotEmpty) ? src : 'local';
  }

  String _statusLabel(ReadingStatus status) => switch (status) {
        ReadingStatus.planToRead => 'Plan to read',
        ReadingStatus.reading => 'Reading',
        ReadingStatus.completed => 'Completed',
        ReadingStatus.paused => 'Paused',
        ReadingStatus.marinating => 'Marinating',
        ReadingStatus.dropped => 'Dropped',
        ReadingStatus.none => 'None',
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final palette = ReaderThemePalette.resolve(
          controller.settings,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );
        final webNovels = controller.activeNovels
            .where((n) => n.sourceKind == SourceKind.webNovel)
            .toList();
        final manual = webNovels
            .where((n) => n.sourceUrl == null || n.sourceUrl!.isEmpty)
            .toList();
        final auto = webNovels
            .where((n) => n.sourceUrl != null && n.sourceUrl!.isNotEmpty)
            .toList();

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PillAppBar(title: 'Update status', palette: palette),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                    children: [
                      SubscreenSectionLabel(
                        'NEEDS MANUAL CHECKING',
                        palette: palette,
                      ),
                      if (manual.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: Text(
                            'Every web novel on your shelf is checked automatically.',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontSize: 13.5,
                            ),
                          ),
                        )
                      else
                        for (final n in manual)
                          _statusRow(n, palette, needsManual: true),
                      SubscreenSectionLabel(
                        'CHECKED AUTOMATICALLY',
                        palette: palette,
                      ),
                      if (auto.isEmpty)
                        Text(
                          'No web novels tracked yet. Import a web novel URL or demo:// feed from Library.',
                          style: TextStyle(
                            color: palette.mutedText,
                            fontSize: 13.5,
                          ),
                        )
                      else
                        for (final n in auto)
                          _statusRow(n, palette, needsManual: false),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: webNovels.isEmpty
                            ? palette.surfaceElevated
                            : palette.accent,
                        foregroundColor: webNovels.isEmpty
                            ? palette.mutedText
                            : (palette.accent.computeLuminance() > 0.35
                                ? const Color(0xFF1A1510)
                                : Colors.white),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: webNovels.isEmpty
                          ? null
                          : () {
                              final added = controller.checkAllWebUpdates();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Checked ${webNovels.length} novel(s) · $added new chapter(s).',
                                  ),
                                ),
                              );
                            },
                      child: Text(
                        'Check ${webNovels.length} ${webNovels.length == 1 ? "novel" : "novels"}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statusRow(
    Novel n,
    ReaderThemePalette palette, {
    required bool needsManual,
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(
              needsManual
                  ? Icons.help_outline_rounded
                  : (n.hasNewChapters
                      ? Icons.fiber_new_rounded
                      : Icons.check_circle_outline_rounded),
              color: n.hasNewChapters ? palette.accent : palette.mutedText,
              size: 20,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: palette.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_domainFor(n)} · ${_statusLabel(n.status)} — '
                    '${n.hasNewChapters ? "new chapters ready" : "no new chapters"}',
                    style: TextStyle(
                      color: palette.mutedText,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
