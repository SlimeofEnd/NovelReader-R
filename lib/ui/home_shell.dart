import 'package:flutter/material.dart';

import '../../models/novel.dart';
import '../../models/settings.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import 'screens/discover_screen.dart';
import 'screens/library_screen.dart';
import 'screens/listening_screen.dart';
import 'screens/notebook_vocab_screen.dart';
import 'screens/reader_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/stats_screen.dart';
import 'widgets/import_sheet.dart';

/// Floating pill dock + circular '+' FAB + floating circular-cover mini-player,
/// matching the layout hierarchy from the user's reference screenshots.
/// Supports folding the floating dock into a compact pill on downward scroll
/// and optional horizontal swipe between tabs.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});
  final AppController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  bool _dockFolded = false;
  bool _importOpen = false;

  AppController get controller => widget.controller;

  IconData _iconFor(AppTabId id) => switch (id) {
        AppTabId.library => Icons.menu_book_outlined,
        AppTabId.discover => Icons.explore_outlined,
        AppTabId.stats => Icons.auto_graph_rounded,
        AppTabId.settings => Icons.tune_rounded,
        AppTabId.notebook => Icons.bookmark_border,
        AppTabId.vocab => Icons.style_outlined,
        AppTabId.audio => Icons.headphones_outlined,
      };

  IconData _activeIconFor(AppTabId id) => switch (id) {
        AppTabId.library => Icons.menu_book_rounded,
        AppTabId.discover => Icons.explore_rounded,
        AppTabId.stats => Icons.auto_graph_rounded,
        AppTabId.settings => Icons.tune_rounded,
        AppTabId.notebook => Icons.bookmark_rounded,
        AppTabId.vocab => Icons.style_rounded,
        AppTabId.audio => Icons.headphones_rounded,
      };

  Widget _screenFor(AppTabId id) => switch (id) {
        AppTabId.library => LibraryScreen(controller: controller),
        AppTabId.discover => DiscoverScreen(controller: controller),
        AppTabId.stats => StatsScreen(controller: controller),
        AppTabId.settings => SettingsScreen(controller: controller),
        AppTabId.notebook => NotebookVocabScreen(controller: controller),
        AppTabId.vocab => NotebookVocabScreen(controller: controller),
        AppTabId.audio => ListeningScreen(controller: controller),
      };

  void _showMoreTabsSheet(
    BuildContext context,
    List<AppTabId> tabs,
    List<int> hiddenIndices,
    ReaderThemePalette palette,
  ) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'More tabs',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 21,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              for (final idx in hiddenIndices)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(_iconFor(tabs[idx]), color: palette.accent),
                  title: Text(tabs[idx].label),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.setTabIndex(idx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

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
        final showFab =
            activeTab == AppTabId.library || activeTab == AppTabId.discover;
        final miniTarget = (controller.ttsPlaying && controller.ttsNovelId != null
                ? controller.novelById(controller.ttsNovelId!)
                : null) ??
            controller.mostRecentNovel;

        final isNarrow = MediaQuery.of(context).size.width < 460;
        final foldOverflow = s.floatingTabBar && isNarrow && tabs.length >= 6;
        final displayedIndices = foldOverflow
            ? [0, 1, 2, tabs.length - 1]
            : List<int>.generate(tabs.length, (i) => i);
        final overflowIndices = foldOverflow
            ? [for (var i = 3; i < tabs.length - 1; i++) i]
            : const <int>[];

        final pageStack = NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (!s.floatingTabBar) return false;
            if (notification.metrics.axis == Axis.vertical &&
                notification is ScrollUpdateNotification) {
              final delta = notification.scrollDelta ?? 0;
              if (delta > 6 && !_dockFolded) {
                setState(() => _dockFolded = true);
              } else if (delta < -6 && _dockFolded) {
                setState(() => _dockFolded = false);
              }
            }
            return false;
          },
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: s.swipeBetweenTabs
                ? (details) {
                    final vx = details.primaryVelocity ?? 0;
                    if (vx < -380 && activeIdx < tabs.length - 1) {
                      controller.setTabIndex(activeIdx + 1);
                      if (_dockFolded) setState(() => _dockFolded = false);
                    } else if (vx > 380 && activeIdx > 0) {
                      controller.setTabIndex(activeIdx - 1);
                      if (_dockFolded) setState(() => _dockFolded = false);
                    }
                  }
                : null,
            child: IndexedStack(
              index: activeIdx,
              children: [for (final t in tabs) _screenFor(t)],
            ),
          ),
        );

        return Scaffold(
          body: Stack(
            children: [
              pageStack,
              if (s.floatingTabBar)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: _dockFolded ? 88 : 168,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            palette.background.withValues(alpha: 0.0),
                            palette.background.withValues(alpha: 0.88),
                            palette.background,
                          ],
                          stops: const [0.0, 0.45, 0.85],
                        ),
                      ),
                    ),
                  ),
                ),
              if (s.floatingTabBar)
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 12,
                  child: SafeArea(
                    top: false,
                    child: _dockFolded
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: Semantics(
                              label: 'Expand navigation dock',
                              button: true,
                              child: Material(
                                color: palette.surface,
                                shape: CircleBorder(
                                  side: BorderSide(color: palette.border),
                                ),
                                elevation: 6,
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () =>
                                      setState(() => _dockFolded = false),
                                  child: SizedBox(
                                    width: 54,
                                    height: 54,
                                    child: Icon(
                                      _activeIconFor(activeTab),
                                      color: palette.accent,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Floating circular-cover mini-player bar
                              if (miniTarget != null &&
                                  activeTab != AppTabId.audio)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _miniPlayerBar(
                                    context,
                                    palette,
                                    miniTarget,
                                  ),
                                ),
                              // Floating pill dock + adjacent circular '+' / '×' FAB
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      height: 60,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.surface,
                                        borderRadius: BorderRadius.circular(32),
                                        border:
                                            Border.all(color: palette.border),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.38),
                                            blurRadius: 18,
                                            offset: const Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceAround,
                                        children: [
                                          for (final i in displayedIndices) ...[
                                            if (foldOverflow &&
                                                i == tabs.length - 1)
                                              InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(26),
                                                onTap: () => _showMoreTabsSheet(
                                                  context,
                                                  tabs,
                                                  overflowIndices,
                                                  palette,
                                                ),
                                                child: Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 9,
                                                    vertical: 10,
                                                  ),
                                                  child: Icon(
                                                    Icons.more_horiz_rounded,
                                                    size: 20,
                                                    color: overflowIndices
                                                            .contains(activeIdx)
                                                        ? palette.accent
                                                        : palette.mutedText,
                                                  ),
                                                ),
                                              ),
                                            _dockItem(
                                              tab: tabs[i],
                                              selected: i == activeIdx,
                                              palette: palette,
                                              onTap: () {
                                                controller.setTabIndex(i);
                                                if (_dockFolded) {
                                                  setState(() =>
                                                      _dockFolded = false);
                                                }
                                              },
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (showFab) ...[
                                    const SizedBox(width: 12),
                                    Semantics(
                                      label: _importOpen
                                          ? 'Close add menu'
                                          : 'Import web novel or book',
                                      button: true,
                                      child: Material(
                                        color: _importOpen
                                            ? palette.surfaceElevated
                                            : palette.accent,
                                        shape: CircleBorder(
                                          side: _importOpen
                                              ? BorderSide(color: palette.border)
                                              : BorderSide.none,
                                        ),
                                        elevation: 4,
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: () => showAddImportSheet(
                                            context,
                                            controller,
                                            onOpenChanged: () {
                                              if (mounted) {
                                                setState(() =>
                                                    _importOpen = !_importOpen);
                                              }
                                            },
                                          ),
                                          child: SizedBox(
                                            width: 58,
                                            height: 58,
                                            child: Icon(
                                              _importOpen
                                                  ? Icons.close_rounded
                                                  : Icons.add,
                                              size: 26,
                                              color: _importOpen
                                                  ? palette.text
                                                  : (palette.accent
                                                              .computeLuminance() >
                                                          0.35
                                                      ? const Color(0xFF1A1510)
                                                      : Colors.white),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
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
                        selectedIcon: Icon(_activeIconFor(t)),
                        label: t.label,
                      ),
                  ],
                ),
        );
      },
    );
  }

  Widget _dockItem({
    required AppTabId tab,
    required bool selected,
    required ReaderThemePalette palette,
    required VoidCallback onTap,
  }) {
    return Semantics(
      selected: selected,
      label: tab.label,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(
            horizontal: selected ? 12 : 9,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: selected
                ? palette.accent.withValues(alpha: palette.isDark ? 0.2 : 0.22)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? _activeIconFor(tab) : _iconFor(tab),
                size: 20,
                color: selected ? palette.accent : palette.mutedText,
              ),
              if (selected) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    tab.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: palette.isDark ? palette.accent : palette.text,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniPlayerBar(
    BuildContext context,
    ReaderThemePalette palette,
    Novel target,
  ) {
    final chNum = target.lastChapterIndex + 1;
    final total = target.chapters.length;
    final coverColor = Color(target.coverColorValue);

    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(30),
      elevation: 6,
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => controller.ttsPlaying
                  ? ListeningScreen(controller: controller)
                  : ReaderScreen(controller: controller, novelId: target.id),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 7, 10, 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              // Circular thumbnail cover avatar
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.lerp(coverColor, Colors.white, 0.16)!,
                      coverColor,
                      Color.lerp(coverColor, Colors.black, 0.32)!,
                    ],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: Text(
                  target.displayTitle.isNotEmpty
                      ? target.displayTitle.characters.first
                      : 'N',
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'serif',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      target.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      controller.ttsPlaying
                          ? 'Listening · Chapter $chNum of $total'
                          : 'Chapter $chNum of $total',
                      style: TextStyle(
                        color: palette.mutedText,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: controller.ttsPlaying ? 'Pause listening' : 'Listen',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  controller.ttsPlaying
                      ? Icons.pause_rounded
                      : Icons.headphones_outlined,
                  color: controller.ttsPlaying ? palette.accent : palette.text,
                ),
                onPressed: () {
                  if (controller.ttsPlaying) {
                    controller.pauseTts();
                  } else {
                    controller.startTts(
                      novelId: target.id,
                      chapterIndex: target.lastChapterIndex,
                      paragraphIndex: target.lastParagraphIndex,
                    );
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            ListeningScreen(controller: controller),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
