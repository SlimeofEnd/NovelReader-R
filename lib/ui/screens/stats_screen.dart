import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../models/settings.dart';
import '../../models/stats.dart';
import '../../services/gamification_service.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/book_cover.dart';
import 'achievements_screen.dart';
import 'novel_detail_screen.dart';

enum StatsPeriod {
  week('Week', 7),
  month('Month', 30),
  year('Year', 365),
  all('All', 3650),
  custom('Custom', 7);

  const StatsPeriod(this.label, this.days);
  final String label;
  final int days;
}

enum ActivityMetric {
  chapters('Chapters'),
  minutes('Minutes'),
  words('Words');

  const ActivityMetric(this.label);
  final String label;
}

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  StatsPeriod _period = StatsPeriod.week;
  ActivityMetric _metric = ActivityMetric.minutes;
  String? _novelFilterId;
  DateTimeRange? _customRange;

  String _formatDuration(int totalMinutes) {
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    if (h == 0) return '${m}m';
    return '${h}h ${m}m';
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: _customRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 13)),
            end: now,
          ),
    );
    if (picked != null) {
      setState(() {
        _customRange = picked;
        _period = StatsPeriod.custom;
      });
    }
  }

  void _showGoalDialog() {
    var goal = widget.controller.settings.dailyGoalMinutes.toDouble();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Daily reading goal'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${goal.round()} minutes / day',
                style: const TextStyle(fontFamily: 'serif', fontSize: 22),
              ),
              Slider(
                value: goal,
                min: 5,
                max: 180,
                divisions: 35,
                onChanged: (v) => setDialogState(() => goal = v),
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
                widget.controller.updateSettings(
                  widget.controller.settings
                      .copyWith(dailyGoalMinutes: goal.round()),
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
                fontSize: 24,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text('Total time: ${_formatDuration(yr.totalMinutes)}'),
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
    final visibleNovels =
        GamificationService.visibleForStats(c.allNovels, c.categories);
    final filteredNovels = _novelFilterId == null
        ? visibleNovels
        : visibleNovels.where((n) => n.id == _novelFilterId).toList();

    final DateTime start;
    final DateTime end;
    if (_period == StatsPeriod.custom && _customRange != null) {
      start = _customRange!.start;
      end = _customRange!.end;
    } else {
      end = now;
      start = now.subtract(Duration(days: _period.days - 1));
    }
    final periodDaysLen = (end.difference(start).inDays + 1).clamp(1, 3650);
    final prevStart = start.subtract(Duration(days: periodDaysLen));

    final periodDays = c.activity.daily.values.where((d) {
      final dt = DateTime.tryParse(d.dateKey);
      return dt != null &&
          !dt.isBefore(DateTime(start.year, start.month, start.day)) &&
          !dt.isAfter(DateTime(end.year, end.month, end.day, 23, 59));
    }).toList()
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));

    final prevDays = c.activity.daily.values.where((d) {
      final dt = DateTime.tryParse(d.dateKey);
      return dt != null &&
          !dt.isBefore(DateTime(prevStart.year, prevStart.month, prevStart.day)) &&
          dt.isBefore(DateTime(start.year, start.month, start.day));
    }).toList();

    final mins = periodDays.fold(0, (s, d) => s + d.totalMinutes);
    final prevMins = prevDays.fold(0, (s, d) => s + d.totalMinutes);
    final words = periodDays.fold(0, (s, d) => s + d.wordsRead);
    final chs = periodDays.fold(0, (s, d) => s + d.chaptersCompleted);
    final diffMins = mins - prevMins;
    final diffPct = prevMins > 0 ? ((diffMins / prevMins) * 100).round() : null;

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

    final yearData = GamificationService.buildYearInReading(
      year: now.year,
      activity: c.activity,
      novels: c.allNovels,
      categories: c.categories,
    );

    final chartDays = periodDays.length > 7
        ? periodDays.sublist(periodDays.length - 7)
        : periodDays;
    int valueFor(DailyStat d) => switch (_metric) {
          ActivityMetric.chapters => d.chaptersCompleted,
          ActivityMetric.minutes => d.totalMinutes,
          ActivityMetric.words => d.wordsRead,
        };
    final maxBar = chartDays.fold<int>(
      1,
      (m, d) => valueFor(d) > m ? valueFor(d) : m,
    );
    final activeDaysCount =
        periodDays.where((d) => d.totalMinutes > 0 || d.chaptersCompleted > 0).length;
    DailyStat? bestDay;
    for (final d in periodDays) {
      if (bestDay == null || d.totalMinutes > bestDay.totalMinutes) bestDay = d;
    }

    // Busiest weekday
    final weekdayMins = <int, int>{};
    for (final d in periodDays) {
      final dt = DateTime.tryParse(d.dateKey);
      if (dt != null) {
        weekdayMins[dt.weekday] = (weekdayMins[dt.weekday] ?? 0) + d.totalMinutes;
      }
    }
    var busiestWeekday = now.weekday;
    var busiestVal = -1;
    for (final e in weekdayMins.entries) {
      if (e.value > busiestVal) {
        busiestVal = e.value;
        busiestWeekday = e.key;
      }
    }
    final busiestDayName = DateFormat.EEEE()
        .format(DateTime(2026, 1, 5 + (busiestWeekday - 1) % 7));

    // 24-hour rhythm histogram
    final hourly = c.activity.hourlySeconds;
    final maxHour = hourly.values.fold<int>(1, (m, v) => v > m ? v : m);
    var peakStart = 16;
    var peakScore = -1;
    for (var h = 0; h < 23; h++) {
      final score = (hourly[h] ?? 0) + (hourly[h + 1] ?? 0);
      if (score > peakScore) {
        peakScore = score;
        peakStart = h;
      }
    }
    final paceWpm = mins > 0 ? (words / mins).round() : 0;

    // Genre reading time breakdown (excluding hidden categories)
    final genreSeconds = <String, int>{};
    for (final n in filteredNovels) {
      final secs = c.activity.novelSeconds[n.id] ?? 0;
      if (secs <= 0) continue;
      for (final tag in n.tags) {
        genreSeconds[tag] = (genreSeconds[tag] ?? 0) + secs;
      }
    }
    final sortedGenres = genreSeconds.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxGenreSec = sortedGenres.isNotEmpty ? sortedGenres.first.value : 1;

    final rankedBooks = [...filteredNovels]
      ..sort((a, b) =>
          (c.activity.novelSeconds[b.id] ?? 0)
              .compareTo(c.activity.novelSeconds[a.id] ?? 0));
    final maxBookSec = rankedBooks.isNotEmpty
        ? (c.activity.novelSeconds[rankedBooks.first.id] ?? 1).clamp(1, 9999999)
        : 1;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 170),
          children: [
            // Header row + Devices/Share pill
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Reading stats',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 32,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Device-local privacy note',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.devices_rounded, size: 19),
                        onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Stats are stored privately on this device. Hidden categories are excluded.',
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copy stats summary',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.ios_share_rounded, size: 19),
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(
                              text:
                                  'NovelReader-R (${_period.label}): $chs chapters, $words words, ${_formatDuration(mins)}, $streak-day streak.',
                            ),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Stats summary copied to clipboard.')),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Period pills: Week | Month | Year | All | Custom
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final p in StatsPeriod.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () {
                          if (p == StatsPeriod.custom) {
                            _pickCustomRange();
                          } else {
                            setState(() => _period = p);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _period == p
                                ? palette.accent
                                : palette.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _period == p
                                  ? palette.accent
                                  : palette.border,
                            ),
                          ),
                          child: Text(
                            p.label,
                            style: TextStyle(
                              color: _period == p
                                  ? (palette.accent.computeLuminance() > 0.35
                                      ? const Color(0xFF1A1510)
                                      : Colors.white)
                                  : palette.mutedText,
                              fontSize: 13,
                              fontWeight: _period == p
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // Novel filter dropdown chip
            Align(
              alignment: Alignment.centerLeft,
              child: PopupMenuButton<String?>(
                onSelected: (v) => setState(() => _novelFilterId = v),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: null, child: Text('All novels')),
                  for (final n in visibleNovels)
                    PopupMenuItem(value: n.id, child: Text(n.displayTitle)),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.menu_book_outlined, size: 15),
                      const SizedBox(width: 6),
                      Text(
                        _novelFilterId == null
                            ? 'All novels'
                            : (c.novelById(_novelFilterId!)?.displayTitle ??
                                'All novels'),
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.keyboard_arrow_down, size: 16),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Gold Medal Rank Card (opens AchievementsScreen with 55 badges)
            if (c.settings.rankDisplayStyle != RankDisplayStyle.off) ...[
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AchievementsScreen(controller: c),
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: palette.accent.withValues(alpha: 0.42),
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
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 58,
                            height: 58,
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
                              c.settings.rankDisplayStyle ==
                                      RankDisplayStyle.cultivation
                                  ? GamificationService.cultivationEmblem(rank)
                                  : rank.romanNumeral,
                              style: const TextStyle(
                                color: Color(0xFF1A1510),
                                fontFamily: 'serif',
                                fontSize: 21,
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
                                  c.settings.rankDisplayStyle ==
                                          RankDisplayStyle.cultivation
                                      ? 'STAGE ${rank.level}'
                                      : 'LEVEL ${rank.level}',
                                  style: TextStyle(
                                    color: palette.mutedText,
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                Text(
                                  c.settings.rankDisplayStyle ==
                                          RankDisplayStyle.cultivation
                                      ? GamificationService.cultivationName(rank)
                                      : rank.rankName,
                                  style: const TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: 24,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right, color: palette.mutedText),
                        ],
                      ),
                      const SizedBox(height: 16),
                      LinearProgressIndicator(
                        value: rank.progress,
                        minHeight: 4,
                        borderRadius: BorderRadius.circular(4),
                        backgroundColor: palette.border,
                        valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Text(
                            '${rank.xpForNextLevel - rank.xpIntoLevel} to ${c.settings.rankDisplayStyle == RankDisplayStyle.cultivation ? 'stage' : 'lvl'} ${rank.level + 1} · $unlockedCount/55 badges',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            'Streak · $streak days',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            // Year in Reading Banner Card
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _showYearInReading,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'YOUR ${yearData.year} IN READING',
                            style: TextStyle(
                              color: palette.accent,
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_formatDuration(yearData.totalMinutes)} with ${visibleNovels.length} books. Take a look back.',
                            style: const TextStyle(
                              fontFamily: 'serif',
                              fontSize: 16,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: palette.mutedText),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            // Narrative section header
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                Text(
                  _period == StatsPeriod.week
                      ? 'LAST 7 DAYS'
                      : _period.label.toUpperCase(),
                  style: TextStyle(
                    color: palette.mutedText,
                    fontFamily: 'monospace',
                    fontSize: 11,
                    letterSpacing: 1.4,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.local_fire_department_rounded,
                        size: 15, color: palette.accent),
                    const SizedBox(width: 4),
                    Text(
                      '$streak days',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: _showGoalDialog,
                      child: Text(
                        'Set a reading goal',
                        style: TextStyle(
                          color: palette.mutedText,
                          fontSize: 12.5,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              prevMins > 0
                  ? 'You spent ${_formatDuration(mins)} with your books. That\'s ${_formatDuration(diffMins.abs())} ${diffMins >= 0 ? "more" : "less"} than the period before.'
                  : GamificationService.periodSummarySentence(
                      label: _period.label,
                      minutes: mins,
                      words: words,
                      chapters: chs,
                    ),
              style: const TextStyle(
                fontFamily: 'serif',
                fontSize: 18,
                height: 1.38,
              ),
            ),
            const SizedBox(height: 16),
            // 2x2 Metrics Grid
            Row(
              children: [
                Expanded(
                  child: _metricTile('Chapters', '$chs', null, palette),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _metricTile(
                    'Words read',
                    words >= 1000
                        ? '${(words / 1000).toStringAsFixed(1)}K'
                        : '$words',
                    null,
                    palette,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _metricTile(
                    'Time',
                    _formatDuration(mins),
                    diffPct != null
                        ? '${diffPct >= 0 ? "+" : ""}$diffPct% vs before'
                        : null,
                    palette,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _metricTile(
                    'Books',
                    '${filteredNovels.length}',
                    '${filteredNovels.where((n) => n.status.name == "completed").length} finished',
                    palette,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            // ACTIVITY Bar Chart + 3-way metric switcher
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                Text(
                  'ACTIVITY',
                  style: TextStyle(
                    color: palette.mutedText,
                    fontFamily: 'monospace',
                    fontSize: 11,
                    letterSpacing: 1.4,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final m in ActivityMetric.values)
                        InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => setState(() => _metric = m),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: _metric == m
                                  ? palette.surfaceElevated
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              m.label,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: _metric == m
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: _metric == m
                                    ? palette.text
                                    : palette.mutedText,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: palette.border),
              ),
              child: SizedBox(
                height: 120,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (var i = 0; i < chartDays.length; i++)
                      Builder(builder: (_) {
                        final d = chartDays[i];
                        final val = valueFor(d);
                        final dt = DateTime.tryParse(d.dateKey);
                        final letter = dt != null
                            ? DateFormat.E().format(dt).substring(0, 1)
                            : '·';
                        final isToday = d.dateKey == GamificationService.dateKey(now);
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              width: 28,
                              height: (val / maxBar * 82).clamp(3.0, 82.0),
                              decoration: BoxDecoration(
                                color: val > 0
                                    ? palette.accent.withValues(alpha: isToday ? 1.0 : 0.62)
                                    : palette.border,
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              letter,
                              style: TextStyle(
                                color: isToday
                                    ? palette.accent
                                    : palette.mutedText,
                                fontSize: 11.5,
                                fontWeight: isToday
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                              ),
                            ),
                          ],
                        );
                      }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$activeDaysCount active days${bestDay != null ? " · best day ${DateFormat.MMMd().format(DateTime.tryParse(bestDay.dateKey) ?? now)}" : ""}',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.mutedText, fontSize: 12),
            ),
            const SizedBox(height: 22),
            // YOUR RHYTHM (24-Hour Histogram)
            Text(
              'YOUR RHYTHM',
              style: TextStyle(
                color: palette.mutedText,
                fontFamily: 'monospace',
                fontSize: 11,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 66,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var h = 0; h < 24; h++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 1.2),
                              child: Container(
                                height: ((hourly[h] ?? 0) / maxHour * 58)
                                    .clamp(3.0, 58.0),
                                decoration: BoxDecoration(
                                  color: (h == peakStart || h == peakStart + 1)
                                      ? palette.accent
                                      : ((hourly[h] ?? 0) > 0
                                          ? palette.mutedText
                                              .withValues(alpha: 0.55)
                                          : palette.border),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final label in const ['00', '06', '12', '18', '24'])
                        Text(
                          label,
                          style: TextStyle(
                            color: palette.mutedText,
                            fontFamily: 'monospace',
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                  const Divider(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: _rhythmMetric(
                          '${peakStart.toString().padLeft(2, "0")}:00–${(peakStart + 2).toString().padLeft(2, "0")}:00',
                          'Peak hours',
                          palette,
                        ),
                      ),
                      Expanded(
                        child: _rhythmMetric(
                          busiestDayName,
                          'Busiest day',
                          palette,
                        ),
                      ),
                      Expanded(
                        child: _rhythmMetric(
                          '$paceWpm wpm',
                          'Reading pace',
                          palette,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Hours of day are counted on this device only.',
              style: TextStyle(color: palette.mutedText, fontSize: 11.5),
            ),
            if (sortedGenres.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(
                'GENRES',
                style: TextStyle(
                  color: palette.mutedText,
                  fontFamily: 'monospace',
                  fontSize: 11,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              for (final entry in sortedGenres.take(6))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            entry.key,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _formatDuration(entry.value ~/ 60),
                            style: TextStyle(
                              color: palette.mutedText,
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: entry.value / maxGenreSec,
                          minHeight: 5,
                          backgroundColor: palette.border,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(palette.accent),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 16),
            Text(
              'BOOKS IN THIS PERIOD',
              style: TextStyle(
                color: palette.mutedText,
                fontFamily: 'monospace',
                fontSize: 11,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            for (final n in rankedBooks)
              Builder(builder: (_) {
                final sec = c.activity.novelSeconds[n.id] ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => NovelDetailScreen(
                          controller: c,
                          novelId: n.id,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        BookCover(
                          novel: n,
                          width: 44,
                          height: 62,
                          showBadge: false,
                          showProgress: false,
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
                                style: const TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Text(
                                n.author,
                                style: TextStyle(
                                  color: palette.mutedText,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${n.readChaptersCount} chapter${n.readChaptersCount == 1 ? '' : 's'} · ${_formatDuration(sec ~/ 60)}',
                                style: TextStyle(
                                  color: palette.mutedText,
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 5),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: (sec / maxBookSec).clamp(0.0, 1.0),
                                  minHeight: 3,
                                  backgroundColor: palette.border,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    palette.accent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _metricTile(
    String label,
    String value,
    String? sublabel,
    ReaderThemePalette palette,
  ) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(color: palette.mutedText, fontSize: 12.5)),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                fontFamily: 'serif',
                fontSize: 28,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (sublabel != null) ...[
              const SizedBox(height: 2),
              Text(
                sublabel,
                style: TextStyle(color: palette.mutedText, fontSize: 11.5),
              ),
            ],
          ],
        ),
      );

  Widget _rhythmMetric(String value, String label, ReaderThemePalette palette) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(color: palette.mutedText, fontSize: 11.5),
          ),
        ],
      );
}
