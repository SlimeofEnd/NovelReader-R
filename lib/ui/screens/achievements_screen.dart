import 'package:flutter/material.dart';

import '../../models/settings.dart';
import '../../services/gamification_service.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import 'rank_style_screen.dart';

/// Dedicated Reading Progress screen displaying the 9×9 Rank ladder
/// and all 55 achievement badges (opened from Stats Rank card or Settings).
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key, required this.controller});
  final AppController controller;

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
        final xp = GamificationService.computeXp(
          controller.activity,
          highlights: controller.highlights.length,
          vocab: controller.vocab.length,
        );
        final rank = GamificationService.computeRank(xp);
        final isCultivation = s.rankDisplayStyle == RankDisplayStyle.cultivation;
        final rankHidden = s.rankDisplayStyle == RankDisplayStyle.off;
        final displayEmblem = isCultivation
            ? GamificationService.cultivationEmblem(rank)
            : rank.romanNumeral;
        final displayRankName = isCultivation
            ? GamificationService.cultivationName(rank)
            : rank.rankName;
        final displayTierLabel = isCultivation
            ? 'REALM ${rank.rankIndex} OF 9 · STAGE ${rank.level}'
            : 'RANK ${rank.rankIndex} OF 9 · LEVEL ${rank.level}';
        final streak = GamificationService.currentStreak(controller.activity);
        final badges = GamificationService.evaluateAchievements(
          activity: controller.activity,
          novels: controller.allNovels,
          highlights: controller.highlights,
          bookmarks: controller.bookmarks,
          vocab: controller.vocab,
          termRules: controller.termRules,
        );
        final unlocked = badges.where((b) => b.unlocked).length;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Reading progress',
              style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.w600),
            ),
            actions: [
              IconButton(
                tooltip: 'Rank theme style',
                icon: const Icon(Icons.tune_rounded),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => RankStyleScreen(controller: controller),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              // Gold medal rank summary
              if (!rankHidden)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: palette.accent.withValues(alpha: 0.45),
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        palette.accent.withValues(alpha: 0.14),
                        palette.surface,
                      ],
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  Color.lerp(palette.accent, Colors.white, 0.35)!,
                                  palette.accent,
                                  Color.lerp(palette.accent, Colors.black, 0.35)!,
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: palette.accent.withValues(alpha: 0.35),
                                  blurRadius: 16,
                                ),
                              ],
                            ),
                            child: Text(
                              displayEmblem,
                              style: const TextStyle(
                                color: Color(0xFF1A1510),
                                fontFamily: 'serif',
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayTierLabel,
                                  style: TextStyle(
                                    color: palette.accent,
                                    fontFamily: 'monospace',
                                    fontSize: 10.5,
                                    letterSpacing: 1.3,
                                  ),
                                ),
                                Text(
                                  displayRankName,
                                  style: const TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: 26,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '$xp XP · Streak $streak days',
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
                    const SizedBox(height: 16),
                    LinearProgressIndicator(
                      value: rank.progress,
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(4),
                      backgroundColor: palette.border,
                      valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            '${rank.xpForNextLevel - rank.xpIntoLevel} XP to next ${isCultivation ? 'stage' : 'level'}',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            isCultivation ? '9 realms × 9 stages' : '9 ranks × 9 levels',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontFamily: 'monospace',
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Achievements ($unlocked / ${badges.length})',
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: badges.length,
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 200,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.2,
                ),
                itemBuilder: (_, i) {
                  final b = badges[i];
                  return Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: b.unlocked
                          ? palette.accent.withValues(alpha: 0.14)
                          : palette.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: b.unlocked ? palette.accent : palette.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          b.unlocked
                              ? Icons.workspace_premium_rounded
                              : Icons.lock_outline_rounded,
                          color: b.unlocked ? palette.accent : palette.mutedText,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                b.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: b.unlocked
                                      ? palette.text
                                      : palette.mutedText,
                                ),
                              ),
                              Text(
                                b.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: palette.mutedText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
