import 'package:flutter/material.dart';

import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/pill_app_bar.dart';

/// Dedicated FAQ screen with replayable welcome tutorial guide and expandable answers.
class FaqScreen extends StatelessWidget {
  const FaqScreen({super.key, required this.controller});
  final AppController controller;

  static const _items = <({String q, String a})>[
    (
      q: 'How do I add a novel?',
      a: 'Tap the amber + button on Library or Discover, then paste a web novel URL (or try demo://signal-horizon offline), pick a source directory card, or import a local EPUB/TXT file.',
    ),
    (
      q: 'Can I import my own EPUB, PDF or other book files?',
      a: 'EPUB and TXT files parse natively on-device right now with automatic chapter detection and RTL support. PDF, MOBI, DOCX, CBZ/CBR comics, and M4B/MP3 audiobooks have adapter contracts ready in the Adapter Hub.',
    ),
    (
      q: 'How do series stacks work?',
      a: 'Books sharing a series ID (or matched by "Find series" using Vol./Book/Part numbering) stack neatly into one cover with a volume badge. Tap the stack to pick any volume.',
    ),
    (
      q: 'Why does a book show only inside its folder?',
      a: 'Hidden categories are intentionally kept off the default "All" shelf and excluded from Reading Stats for privacy. Switch to that category pill or toggle visibility under Settings → Categories & privacy.',
    ),
    (
      q: 'Do I need an account?',
      a: 'No. NovelReader-R is 100% offline-first and stores everything locally on your device. Export a JSON backup anytime under Settings → Backup & restore.',
    ),
    (
      q: 'Where are downloaded chapters stored?',
      a: 'Chapters stay on your device permanently with no hidden 100 MB eviction cap. Review footprint and clear optional caches under Settings → Storage.',
    ),
    (
      q: 'How does spoiler-free Story so far work?',
      a: 'Recap summaries, People & Places mentions, and Q&A strictly cap their reading horizon at or before your current chapter index — future chapters are never scanned.',
    ),
    (
      q: 'Are there ads, coins, or subscriptions?',
      a: 'No. This clean-room edition is completely free, ad-free, coin-free, and telemetry-free. All core features are unlocked locally.',
    ),
  ];

  void _showTutorial(BuildContext context, ReaderThemePalette palette) {
    const pages = <({IconData icon, String title, String body})>[
      (
        icon: Icons.menu_book_rounded,
        title: 'Your unified shelf',
        body: 'Keep web novels, EPUBs, and TXT books together with series stacking, categories, and Reading History.',
      ),
      (
        icon: Icons.headphones_rounded,
        title: 'Read or listen anywhere',
        body: 'Switch seamlessly between Scroll, Pages, Paper Curl, Dual Page, RSVP Speed Read, and word-highlighted read-aloud.',
      ),
      (
        icon: Icons.shield_outlined,
        title: 'Private & spoiler-free',
        body: 'Recaps never peek past your current chapter, API keys stay out of backups, and hidden shelves stay out of stats.',
      ),
      (
        icon: Icons.backup_outlined,
        title: 'Safe local backups',
        body: 'Books-only Replace restores never wipe your web novels. Your library stays yours forever.',
      ),
    ];
    var page = 0;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final item = pages[page];
          return AlertDialog(
            title: Row(
              children: [
                Icon(item.icon, color: palette.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.title,
                    style: const TextStyle(fontFamily: 'serif'),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.body, style: const TextStyle(height: 1.5)),
                const SizedBox(height: 16),
                Text(
                  'Tip ${page + 1} of ${pages.length}',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: palette.mutedText,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
              FilledButton(
                onPressed: () {
                  if (page < pages.length - 1) {
                    setDialogState(() => page++);
                  } else {
                    Navigator.pop(ctx);
                  }
                },
                child: Text(page < pages.length - 1 ? 'Next' : 'Done'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = ReaderThemePalette.resolve(
      controller.settings,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            PillAppBar(title: 'FAQ', palette: palette),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _showTutorial(context, palette),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.school_outlined,
                              color: palette.accent, size: 22),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Show tutorial again',
                                  style: TextStyle(
                                    color: palette.text,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Replay the welcome guide and tips',
                                  style: TextStyle(
                                    color: palette.mutedText,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              color: palette.mutedText),
                        ],
                      ),
                    ),
                  ),
                  Divider(color: palette.border),
                  for (final item in _items)
                    Theme(
                      data: Theme.of(context)
                          .copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(6, 0, 12, 14),
                        iconColor: palette.mutedText,
                        collapsedIconColor: palette.mutedText,
                        title: Text(
                          item.q,
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: palette.text,
                          ),
                        ),
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              item.a,
                              style: TextStyle(
                                color: palette.mutedText,
                                fontSize: 13.5,
                                height: 1.5,
                              ),
                            ),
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
  }
}
