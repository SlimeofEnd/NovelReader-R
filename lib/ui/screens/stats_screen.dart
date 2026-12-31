import 'package:flutter/material.dart';

import '../../services/gamification_service.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';

enum StatsPeriod {
  week('Week', 7),
  month('Month', 30),
  year('Year', 365),
  all('All', 3650);

  const StatsPeriod(this.label, this.days);
  final String label;
  final int days;
}

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  StatsPeriod _period = StatsPeriod.week;

  void _showYearInReading() {
    final c = widget.controller;
    final yr = GamificationService.buildYearInReading(
      year: DateTime.now().year,
      activity: c.activity,
      novels: c.allNovels,
      categories: c.categories,
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${yr.year} in reading'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              yr.readerArchetype,
              style: const TextStyle(
                fontFamily: 'serif',
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text('Total time: ${yr.totalMinutes} min'),
            Text('Words read: ${yr.totalWords}'),
            Text('Chapters finished: ${yr.chaptersCompleted}'),
            Text('Longest streak: ${yr.longestStreak} days'),
            Text('Top title: ${yr.topTitle}'),
            const SizedBox(height: 8),
            const Text(
              'Hidden categories are excluded for privacy.',
              style: TextStyle(fontSize: 11.5),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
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
    final now = DateTime.now();
    final cutoff = now.subtract(Duration(days: _period.days));

    final periodDays = c.activity.daily.values.where((d) {
      final dt = DateTime.tryParse(d.dateKey);
      return dt != null && !dt.isBefore(cutoff);
    }).toList()
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));

    final mins = periodDays.fold(0, (s, d) => s + d.totalMinutes);
    final words = periodDays.fold(0, (s, d) => s + d.wordsRead);
    final chs = periodDays.fold(0, (s, d) => s + d.chaptersCompleted);
    final todayStat = c.activity.daily[GamificationService.dateKey(now)];
    final todayMins = todayStat?.totalMinutes ?? 0;
    final goal = c.settings.dailyGoalMinutes;
    final streak = GamificationService.currentStreak(c.activity);
    final xp = GamificationService.computeXp(
      c.activity,
      highlights: c.highlights.length,
      vocab: c.vocab.length,
    );
    final rank = GamificationService.computeRank(xp);
    final badges = GamificationService.evaluateAchievements(
      activity: c.activity,
      novels: c.allNovels,
      highlights: c.highlights,
      bookmarks: c.bookmarks,
      vocab: c.vocab,
      termRules: c.termRules,
    );
    final unlockedCount = badges.where((b) => b.unlocked).length;
    final visibleNovels = GamificationService.visibleForStats(c.allNovels, c.categories);

    final chartDays = periodDays.length > 7
        ? periodDays.sublist(periodDays.length - 7)
        : periodDays;
    final maxBar = chartDays.fold<int>(
      1,
      (m, d) => d.totalMinutes > m ? d.totalMinutes : m,
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 156),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Reading stats',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _showYearInReading,
                  icon: const Icon(Icons.auto_awesome, size: 16),
                  label: const Text('Year card'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final p in StatsPeriod.values)
                  ChoiceChip(
                    label: Text(p.label),
                    selected: _period == p,
                    onSelected: (_) => setState(() => _period = p),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              GamificationService.periodSummarySentence(
                label: _period.label,
                minutes: mins,
                words: words,
                chapters: chs,
              ),
              style: TextStyle(color: palette.mutedText, height: 1.4),
            ),
            const SizedBox(height: 14),
            // Rank + Streak Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: palette.accent.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${rank.romanNumeral} · LVL ${rank.level}',
                            style: TextStyle(
                              color: palette.accent,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            rank.rankName,
                            style: const TextStyle(fontFamily: 'serif', fontSize: 20, fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          '$streak day streak',
                          style: TextStyle(color: palette.accent, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(value: rank.progress),
                    const SizedBox(height: 6),
                    Text(
                      '${rank.xp} XP · ${rank.xpForNextLevel - rank.xpIntoLevel} XP to next level · Today: $todayMins / $goal min goal',
                      style: TextStyle(color: palette.mutedText, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            // Metric Tiles
            Row(
              children: [
                Expanded(child: _metricTile('Chapters', '$chs', palette)),
                const SizedBox(width: 10),
                Expanded(child: _metricTile('Words', words >= 1000 ? '${(words / 1000).toStringAsFixed(1)}K' : '$words', palette)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _metricTile('Time', '${mins}m', palette)),
                const SizedBox(width: 10),
                Expanded(child: _metricTile('Titles', '${visibleNovels.length}', palette)),
              ],
            ),
            const SizedBox(height: 16),
            // Simple Bar Chart
            if (chartDays.isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Daily minutes (recent)', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 110,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            for (final d in chartDays)
                              Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text('${d.totalMinutes}', style: const TextStyle(fontSize: 10)),
                                  const SizedBox(height: 4),
                                  Container(
                                    width: 24,
                                    height: (d.totalMinutes / maxBar * 70).clamp(4.0, 70.0),
                                    decoration: BoxDecoration(
                                      color: palette.accent,
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    d.dateKey.substring(5),
                                    style: TextStyle(color: palette.mutedText, fontSize: 9.5),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 18),
            Text(
              'Achievements ($unlockedCount / ${badges.length})',
              style: const TextStyle(fontFamily: 'serif', fontSize: 21, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: badges.length,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 190,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.35,
              ),
              itemBuilder: (_, i) {
                final b = badges[i];
                return Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: b.unlocked
                        ? palette.accent.withValues(alpha: 0.14)
                        : palette.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: b.unlocked ? palette.accent : palette.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        b.unlocked ? Icons.workspace_premium : Icons.lock_outline,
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
                                color: b.unlocked ? palette.text : palette.mutedText,
                              ),
                            ),
                            Text(
                              b.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 10, color: palette.mutedText),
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
      ),
    );
  }

  Widget _metricTile(String label, String value, ReaderThemePalette palette) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: palette.mutedText, fontSize: 12)),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(fontFamily: 'serif', fontSize: 24, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
}
