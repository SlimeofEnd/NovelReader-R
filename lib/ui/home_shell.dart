import 'package:flutter/material.dart';

import '../../models/settings.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import 'screens/library_screen.dart';
import 'screens/listening_screen.dart';
import 'screens/notebook_vocab_screen.dart';
import 'screens/reader_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/stats_screen.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.controller});
  final AppController controller;

  IconData _iconFor(AppTabId id) => switch (id) {
        AppTabId.library => Icons.auto_stories_outlined,
        AppTabId.notebook => Icons.bookmark_border,
        AppTabId.vocab => Icons.style_outlined,
        AppTabId.stats => Icons.bar_chart_rounded,
        AppTabId.audio => Icons.headphones_outlined,
        AppTabId.settings => Icons.tune_rounded,
      };

  Widget _screenFor(AppTabId id) => switch (id) {
        AppTabId.library => LibraryScreen(controller: controller),
        AppTabId.notebook => NotebookVocabScreen(controller: controller),
        AppTabId.vocab => NotebookVocabScreen(controller: controller),
        AppTabId.stats => StatsScreen(controller: controller),
        AppTabId.audio => ListeningScreen(controller: controller),
        AppTabId.settings => SettingsScreen(controller: controller),
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.settings;
        final palette = ReaderThemePalette.resolve(
          s,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );
        final tabs = s.visibleTabs;
        final activeIdx = controller.currentTabIndex.clamp(0, tabs.length - 1);
        final activeTab = tabs[activeIdx];
        final recent = controller.mostRecentNovel;
        final showMiniPlayer = controller.ttsPlaying && activeTab != AppTabId.audio;

        return Scaffold(
          body: Stack(
            children: [
              IndexedStack(
                index: activeIdx,
                children: [for (final t in tabs) _screenFor(t)],
              ),
              // Floating Resume Reading / Now Listening pill above tab bar
              if ((showMiniPlayer || (activeTab == AppTabId.library && recent != null)) &&
                  s.floatingTabBar)
                Positioned(
                  left: 20,
                  right: activeTab == AppTabId.library ? 88 : 20,
                  bottom: 84,
                  child: _floatingPill(context, palette, showMiniPlayer),
                ),
              // Floating pill bottom navigation bar
              if (s.floatingTabBar)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14,
                  child: Container(
                    height: 58,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: palette.border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.34),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        for (var i = 0; i < tabs.length; i++)
                          Expanded(
                            child: Semantics(
                              selected: i == activeIdx,
                              label: tabs[i].label,
                              button: true,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(24),
                                onTap: () => controller.setTabIndex(i),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _iconFor(tabs[i]),
                                      size: 20,
                                      color: i == activeIdx
                                          ? palette.accent
                                          : palette.mutedText,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      tabs[i].label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: i == activeIdx
                                            ? FontWeight.w700
                                            : FontWeight.w400,
                                        color: i == activeIdx
                                            ? palette.accent
                                            : palette.mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          bottomNavigationBar: s.floatingTabBar
              ? null
              : NavigationBar(
                  selectedIndex: activeIdx,
                  onDestinationSelected: controller.setTabIndex,
                  destinations: [
                    for (final t in tabs)
                      NavigationDestination(
                        icon: Icon(_iconFor(t)),
                        label: t.label,
                      ),
                  ],
                ),
        );
      },
    );
  }

  Widget _floatingPill(
    BuildContext context,
    ReaderThemePalette palette,
    bool showMiniPlayer,
  ) {
    final target = (showMiniPlayer && controller.ttsNovelId != null
            ? controller.novelById(controller.ttsNovelId!)
            : null) ??
        controller.mostRecentNovel;
    if (target == null) return const SizedBox.shrink();

    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(24),
      elevation: 4,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => showMiniPlayer
                  ? ListeningScreen(controller: controller)
                  : ReaderScreen(controller: controller, novelId: target.id),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              Icon(
                showMiniPlayer ? Icons.graphic_eq : Icons.menu_book,
                color: palette.accent,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  showMiniPlayer
                      ? 'Listening: ${target.displayTitle}'
                      : 'Resume: ${target.displayTitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              if (showMiniPlayer)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.pause, size: 18),
                  onPressed: controller.pauseTts,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
