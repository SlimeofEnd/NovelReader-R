import '../models/annotations.dart';
import '../models/novel.dart';
import '../models/stats.dart';

class GamificationService {
  const GamificationService._();

  static const List<String> rankNames = [
    'Novice',
    'Reader',
    'Adept',
    'Chronicler',
    'Archivist',
    'Sage',
    'Luminary',
    'Grandmaster',
    'Mythic',
  ];

  static const List<String> romanNumerals = [
    'I',
    'II',
    'III',
    'IV',
    'V',
    'VI',
    'VII',
    'VIII',
    'IX',
  ];

  static const List<String> cultivationRealmNames = [
    'Qi Condensation',
    'Foundation',
    'Golden Core',
    'Nascent Soul',
    'Soul Formation',
    'Void Refining',
    'Body Integration',
    'Mahayana',
    'Ascendant',
  ];

  static const List<String> cultivationEmblems = [
    '气',
    '筑',
    '丹',
    '婴',
    '神',
    '虚',
    '合',
    '乘',
    '仙',
  ];

  static String dateKey(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  /// Escalating 7-day daily check-in XP rewards (free, zero ads, zero coins).
  static const List<int> dailyRewardXpSchedule = [20, 30, 45, 60, 80, 100, 150];

  static int rewardXpForDay(int streakDay) {
    final idx = (streakDay - 1).clamp(0, 9999) % dailyRewardXpSchedule.length;
    return dailyRewardXpSchedule[idx];
  }

  static int computeXp(ReadingActivity activity, {int highlights = 0, int vocab = 0}) {
    final minutes = ((activity.totalSecondsRead + activity.totalSecondsListened) / 60).floor();
    final wordXp = activity.totalWordsRead ~/ 100;
    return minutes * 4 +
        wordXp +
        activity.totalChaptersCompleted * 20 +
        highlights * 5 +
        activity.vocabReviews * 3 +
        vocab * 4 +
        activity.bonusXp;
  }

  /// Computes 9 ranks × 9 levels (81 tiers total).
  static RankInfo computeRank(int xp) {
    const perLevel = 120;
    final totalLevels = xp ~/ perLevel; // 0..80+
    final clamped = totalLevels.clamp(0, 80);
    final rankIdx = clamped ~/ 9; // 0..8
    final levelIdx = clamped % 9; // 0..8
    return RankInfo(
      rankIndex: rankIdx + 1,
      rankName: rankNames[rankIdx],
      romanNumeral: romanNumerals[rankIdx],
      level: levelIdx + 1,
      xp: xp,
      xpIntoLevel: totalLevels >= 81 ? perLevel : xp % perLevel,
      xpForNextLevel: perLevel,
    );
  }

  static String cultivationName(RankInfo rank) =>
      cultivationRealmNames[(rank.rankIndex - 1).clamp(0, 8)];

  static String cultivationEmblem(RankInfo rank) =>
      cultivationEmblems[(rank.rankIndex - 1).clamp(0, 8)];

  static int currentStreak(ReadingActivity activity, {DateTime? today}) {
    final base = today ?? DateTime.now();
    var streak = 0;
    for (var offset = 0; offset < 3650; offset++) {
      final day = base.subtract(Duration(days: offset));
      final stat = activity.daily[dateKey(day)];
      final active = stat != null &&
          (stat.secondsRead + stat.secondsListened >= 60 ||
              stat.chaptersCompleted > 0 ||
              stat.lampLit);
      if (active) {
        streak++;
      } else if (offset == 0) {
        // Allow today to still be in progress without breaking yesterday's streak.
        continue;
      } else {
        break;
      }
    }
    return streak;
  }

  static int longestStreak(ReadingActivity activity) {
    final activeDates = activity.daily.values
        .where((d) =>
            d.secondsRead + d.secondsListened >= 60 ||
            d.chaptersCompleted > 0 ||
            d.lampLit)
        .map((d) => DateTime.tryParse(d.dateKey))
        .whereType<DateTime>()
        .toList()
      ..sort();
    if (activeDates.isEmpty) return 0;
    var best = 1;
    var run = 1;
    for (var i = 1; i < activeDates.length; i++) {
      final diff = activeDates[i].difference(activeDates[i - 1]).inDays;
      if (diff == 1) {
        run++;
        if (run > best) best = run;
      } else if (diff > 1) {
        run = 1;
      }
    }
    return best;
  }

  static String periodSummarySentence({
    required String label,
    required int minutes,
    required int words,
    required int chapters,
  }) {
    if (minutes == 0 && words == 0 && chapters == 0) {
      return '$label: open any story to begin your next reading session.';
    }
    return '$label, you read $words words across $chapters chapter${chapters == 1 ? '' : 's'} ($minutes min).';
  }

  /// Excludes titles inside hidden categories for privacy in stats.
  static List<Novel> visibleForStats(
    List<Novel> novels,
    List<ShelfCategory> categories,
  ) {
    final hiddenIds =
        categories.where((c) => c.isHidden).map((c) => c.id).toSet();
    return novels
        .where(
          (n) =>
              !n.isRemoved &&
              !n.effectiveCategoryIds.any((id) => hiddenIds.contains(id)),
        )
        .toList();
  }

  static YearInReading buildYearInReading({
    required int year,
    required ReadingActivity activity,
    required List<Novel> novels,
    required List<ShelfCategory> categories,
  }) {
    final statsInYear = activity.daily.values
        .where((d) => d.dateKey.startsWith('$year-'))
        .toList();
    final mins = statsInYear.fold(0, (s, d) => s + d.totalMinutes);
    final words = statsInYear.fold(0, (s, d) => s + d.wordsRead);
    final chs = statsInYear.fold(0, (s, d) => s + d.chaptersCompleted);
    final visible = visibleForStats(novels, categories);
    visible.sort((a, b) => b.readChaptersCount.compareTo(a.readChaptersCount));
    final top = visible.isNotEmpty ? visible.first.displayTitle : 'Your Library';
    final archetype = mins >= 1200
        ? 'Midnight Archivist'
        : (words >= 50000
            ? 'Chapter Sprinter'
            : (chs >= 10 ? 'Series Explorer' : 'Curious Wayfarer'));
    return YearInReading(
      year: year,
      totalMinutes: mins,
      totalWords: words,
      chaptersCompleted: chs,
      longestStreak: longestStreak(activity),
      topTitle: top,
      readerArchetype: archetype,
    );
  }

  /// Evaluates all 55 documented achievement badges.
  static List<AchievementBadge> evaluateAchievements({
    required ReadingActivity activity,
    required List<Novel> novels,
    required List<Highlight> highlights,
    required List<Bookmark> bookmarks,
    required List<VocabCard> vocab,
    required List<TermRule> termRules,
    DateTime? today,
  }) {
    final activeNovels = novels.where((n) => !n.isRemoved).toList();
    final completedNovels =
        activeNovels.where((n) => n.status == ReadingStatus.completed).length;
    final webNovels =
        activeNovels.where((n) => n.sourceKind == SourceKind.webNovel).length;
    final importedBooks =
        activeNovels.where((n) => n.sourceKind == SourceKind.importedBook).length;
    final chapters = activity.totalChaptersCompleted;
    final words = activity.totalWordsRead;
    final readMinutes = activity.totalSecondsRead ~/ 60;
    final listenMinutes = activity.totalSecondsListened ~/ 60;
    final streak = longestStreak(activity);
    final themes = activity.themesUsed.length;
    final mastered = vocab.where((v) => v.masteryLevel >= 3).length;
    final notesCount = highlights.where((h) => h.note.trim().isNotEmpty).length;
    final currentSt = currentStreak(activity, today: today);

    final specs = <(String, String, String, String, bool)>[
      // Library (9)
      ('lib_1', 'First Shelf', 'Keep 1 title in your library', 'Library', activeNovels.isNotEmpty),
      ('lib_3', 'Trio of Tales', 'Collect 3 titles', 'Library', activeNovels.length >= 3),
      ('lib_5', 'Growing Stack', 'Collect 5 titles', 'Library', activeNovels.length >= 5),
      ('lib_10', 'Bookish Home', 'Collect 10 titles', 'Library', activeNovels.length >= 10),
      ('lib_25', 'Personal Library', 'Collect 25 titles', 'Library', activeNovels.length >= 25),
      ('lib_web', 'Link Collector', 'Add a web novel', 'Library', webNovels >= 1),
      ('lib_book', 'File Keeper', 'Import a local book', 'Library', importedBooks >= 1),
      ('lib_done1', 'Finished!', 'Complete 1 novel', 'Library', completedNovels >= 1),
      ('lib_done5', 'Cover to Cover', 'Complete 5 novels', 'Library', completedNovels >= 5),

      // Chapters (8)
      ('ch_1', 'First Page', 'Finish 1 chapter', 'Reading', chapters >= 1),
      ('ch_5', 'Warming Up', 'Finish 5 chapters', 'Reading', chapters >= 5),
      ('ch_10', 'Double Digits', 'Finish 10 chapters', 'Reading', chapters >= 10),
      ('ch_25', 'Arc Climber', 'Finish 25 chapters', 'Reading', chapters >= 25),
      ('ch_50', 'Half Century', 'Finish 50 chapters', 'Reading', chapters >= 50),
      ('ch_100', 'Centurion', 'Finish 100 chapters', 'Reading', chapters >= 100),
      ('ch_250', 'Marathoner', 'Finish 250 chapters', 'Reading', chapters >= 250),
      ('ch_500', 'Legend of Ink', 'Finish 500 chapters', 'Reading', chapters >= 500),

      // Words (8)
      ('wd_1k', 'Thousand Words', 'Read 1,000 words', 'Words', words >= 1000),
      ('wd_5k', 'Short Story', 'Read 5,000 words', 'Words', words >= 5000),
      ('wd_10k', 'Novella Pace', 'Read 10,000 words', 'Words', words >= 10000),
      ('wd_25k', 'Deep Dive', 'Read 25,000 words', 'Words', words >= 25000),
      ('wd_50k', 'Full Novel', 'Read 50,000 words', 'Words', words >= 50000),
      ('wd_100k', 'Epic Reader', 'Read 100,000 words', 'Words', words >= 100000),
      ('wd_250k', 'Saga Keeper', 'Read 250,000 words', 'Words', words >= 250000),
      ('wd_1m', 'Million Words', 'Read 1,000,000 words', 'Words', words >= 1000000),

      // Time (6)
      ('tm_10', 'Ten Minutes', 'Read for 10 minutes', 'Time', readMinutes >= 10),
      ('tm_30', 'Quiet Break', 'Read for 30 minutes', 'Time', readMinutes >= 30),
      ('tm_60', 'First Hour', 'Read for 1 hour', 'Time', readMinutes >= 60),
      ('tm_300', 'Five Hours', 'Read for 5 hours', 'Time', readMinutes >= 300),
      ('tm_600', 'Ten Hours', 'Read for 10 hours', 'Time', readMinutes >= 600),
      ('tm_1800', 'Thirty Hours', 'Read for 30 hours', 'Time', readMinutes >= 1800),

      // Streaks & Lamp (6)
      ('st_2', 'Back Again', 'Reach a 2-day streak', 'Streaks', streak >= 2),
      ('st_3', 'Three-Day Flow', 'Reach a 3-day streak', 'Streaks', streak >= 3),
      ('st_7', 'Full Week', 'Reach a 7-day streak', 'Streaks', streak >= 7),
      ('st_14', 'Fortnight', 'Reach a 14-day streak', 'Streaks', streak >= 14),
      ('st_30', 'Monthly Ritual', 'Reach a 30-day streak', 'Streaks', streak >= 30),
      ('lamp_1', 'Lamp Lighter', 'Light the daily reading lamp', 'Streaks', activity.lastLampDate != null || currentSt >= 1),

      // Audio (5)
      ('au_1', 'First Listen', 'Listen for 1 minute', 'Audio', listenMinutes >= 1),
      ('au_15', 'Commute Companion', 'Listen for 15 minutes', 'Audio', listenMinutes >= 15),
      ('au_60', 'Audio Hour', 'Listen for 1 hour', 'Audio', listenMinutes >= 60),
      ('au_300', 'Audiophile', 'Listen for 5 hours', 'Audio', listenMinutes >= 300),
      ('au_600', 'Night Listener', 'Listen for 10 hours', 'Audio', listenMinutes >= 600),

      // Annotations & Vocab (8)
      ('hl_1', 'First Highlight', 'Save 1 highlight', 'Study', highlights.isNotEmpty),
      ('hl_5', 'Active Margin', 'Save 5 highlights', 'Study', highlights.length >= 5),
      ('hl_20', 'Collector of Lines', 'Save 20 highlights', 'Study', highlights.length >= 20),
      ('note_1', 'Margin Thinker', 'Attach a note to a highlight', 'Study', notesCount >= 1),
      ('bm_1', 'Dog-Eared', 'Save a named bookmark', 'Study', bookmarks.isNotEmpty),
      ('vc_1', 'Word Hunter', 'Save 1 vocabulary card', 'Study', vocab.isNotEmpty),
      ('vc_rev', 'Quick Study', 'Review 5 flashcards', 'Study', activity.vocabReviews >= 5),
      ('vc_mas', 'Polymath', 'Master 3 vocabulary words', 'Study', mastered >= 3),

      // Mastery & Tools (5)
      ('tl_term', 'Name Fixer', 'Add a term replacement rule', 'Tools', termRules.isNotEmpty),
      ('tl_speed', 'RSVP Sprinter', 'Try Speed Read mode', 'Tools', activity.speedReadSessions >= 1),
      ('tl_bak', 'Safe Keeper', 'Export a local backup', 'Tools', activity.backupsCreated >= 1),
      ('tl_theme', 'Paper Stylist', 'Try 3 reader themes', 'Tools', themes >= 3),
      ('tl_alltheme', 'Palette Master', 'Try 5 reader themes', 'Tools', themes >= 5),
    ];

    assert(specs.length == 55, 'Expected 55 achievement badges, got ${specs.length}');

    return specs
        .map((s) => AchievementBadge(
              id: s.$1,
              title: s.$2,
              description: s.$3,
              category: s.$4,
              unlocked: s.$5,
            ))
        .toList();
  }
}
