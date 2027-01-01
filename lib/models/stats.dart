class DailyStat {
  const DailyStat({
    required this.dateKey,
    this.secondsRead = 0,
    this.secondsListened = 0,
    this.wordsRead = 0,
    this.chaptersCompleted = 0,
    this.lampLit = false,
  });

  /// Format YYYY-MM-DD in local time.
  final String dateKey;
  final int secondsRead;
  final int secondsListened;
  final int wordsRead;
  final int chaptersCompleted;
  final bool lampLit;

  int get totalMinutes => ((secondsRead + secondsListened) / 60).round();

  DailyStat copyWith({
    int? secondsRead,
    int? secondsListened,
    int? wordsRead,
    int? chaptersCompleted,
    bool? lampLit,
  }) =>
      DailyStat(
        dateKey: dateKey,
        secondsRead: secondsRead ?? this.secondsRead,
        secondsListened: secondsListened ?? this.secondsListened,
        wordsRead: wordsRead ?? this.wordsRead,
        chaptersCompleted: chaptersCompleted ?? this.chaptersCompleted,
        lampLit: lampLit ?? this.lampLit,
      );

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'secondsRead': secondsRead,
        'secondsListened': secondsListened,
        'wordsRead': wordsRead,
        'chaptersCompleted': chaptersCompleted,
        'lampLit': lampLit,
      };

  factory DailyStat.fromJson(Map<String, dynamic> json) => DailyStat(
        dateKey: json['dateKey'] as String? ?? '',
        secondsRead: (json['secondsRead'] as num?)?.toInt() ?? 0,
        secondsListened: (json['secondsListened'] as num?)?.toInt() ?? 0,
        wordsRead: (json['wordsRead'] as num?)?.toInt() ?? 0,
        chaptersCompleted: (json['chaptersCompleted'] as num?)?.toInt() ?? 0,
        lampLit: json['lampLit'] as bool? ?? false,
      );
}

class ReadingActivity {
  const ReadingActivity({
    this.daily = const {},
    this.hourlySeconds = const {},
    this.novelSeconds = const {},
    this.vocabReviews = 0,
    this.speedReadSessions = 0,
    this.backupsCreated = 0,
    this.themesUsed = const [],
    this.lastLampDate,
    this.dailyRewardStreak = 0,
    this.lastRewardClaimDate,
    this.bonusXp = 0,
  });

  final Map<String, DailyStat> daily;
  /// Maps hour-of-day (0..23) to reading/listening seconds on this device.
  final Map<int, int> hourlySeconds;
  /// Maps novelId to cumulative reading/listening seconds.
  final Map<String, int> novelSeconds;
  final int vocabReviews;
  final int speedReadSessions;
  final int backupsCreated;
  final List<String> themesUsed;
  final String? lastLampDate;
  final int dailyRewardStreak;
  final String? lastRewardClaimDate;
  final int bonusXp;

  int get totalSecondsRead =>
      daily.values.fold(0, (sum, d) => sum + d.secondsRead);

  int get totalSecondsListened =>
      daily.values.fold(0, (sum, d) => sum + d.secondsListened);

  int get totalWordsRead => daily.values.fold(0, (sum, d) => sum + d.wordsRead);

  int get totalChaptersCompleted =>
      daily.values.fold(0, (sum, d) => sum + d.chaptersCompleted);

  ReadingActivity copyWith({
    Map<String, DailyStat>? daily,
    Map<int, int>? hourlySeconds,
    Map<String, int>? novelSeconds,
    int? vocabReviews,
    int? speedReadSessions,
    int? backupsCreated,
    List<String>? themesUsed,
    String? lastLampDate,
    int? dailyRewardStreak,
    String? lastRewardClaimDate,
    int? bonusXp,
  }) =>
      ReadingActivity(
        daily: daily ?? this.daily,
        hourlySeconds: hourlySeconds ?? this.hourlySeconds,
        novelSeconds: novelSeconds ?? this.novelSeconds,
        vocabReviews: vocabReviews ?? this.vocabReviews,
        speedReadSessions: speedReadSessions ?? this.speedReadSessions,
        backupsCreated: backupsCreated ?? this.backupsCreated,
        themesUsed: themesUsed ?? this.themesUsed,
        lastLampDate: lastLampDate ?? this.lastLampDate,
        dailyRewardStreak: dailyRewardStreak ?? this.dailyRewardStreak,
        lastRewardClaimDate: lastRewardClaimDate ?? this.lastRewardClaimDate,
        bonusXp: bonusXp ?? this.bonusXp,
      );

  Map<String, dynamic> toJson() => {
        'daily': daily.map((k, v) => MapEntry(k, v.toJson())),
        'hourlySeconds': hourlySeconds.map((k, v) => MapEntry(k.toString(), v)),
        'novelSeconds': novelSeconds,
        'vocabReviews': vocabReviews,
        'speedReadSessions': speedReadSessions,
        'backupsCreated': backupsCreated,
        'themesUsed': themesUsed,
        'lastLampDate': lastLampDate,
        'dailyRewardStreak': dailyRewardStreak,
        'lastRewardClaimDate': lastRewardClaimDate,
        'bonusXp': bonusXp,
      };

  factory ReadingActivity.fromJson(Map<String, dynamic> json) {
    final rawDaily = (json['daily'] as Map<String, dynamic>?) ?? {};
    final rawHourly = (json['hourlySeconds'] as Map<String, dynamic>?) ?? {};
    final hourly = <int, int>{};
    for (final entry in rawHourly.entries) {
      final h = int.tryParse(entry.key);
      if (h != null && h >= 0 && h < 24 && entry.value is num) {
        hourly[h] = (entry.value as num).toInt();
      }
    }
    final rawNovelSec = (json['novelSeconds'] as Map<String, dynamic>?) ?? {};
    final novelSec = rawNovelSec.map(
      (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
    );
    return ReadingActivity(
      daily: rawDaily.map(
        (k, v) => MapEntry(
          k,
          DailyStat.fromJson(Map<String, dynamic>.from(v as Map)),
        ),
      ),
      hourlySeconds: hourly,
      novelSeconds: novelSec,
      vocabReviews: (json['vocabReviews'] as num?)?.toInt() ?? 0,
      speedReadSessions: (json['speedReadSessions'] as num?)?.toInt() ?? 0,
      backupsCreated: (json['backupsCreated'] as num?)?.toInt() ?? 0,
      themesUsed: (json['themesUsed'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      lastLampDate: json['lastLampDate'] as String?,
      dailyRewardStreak: (json['dailyRewardStreak'] as num?)?.toInt() ?? 0,
      lastRewardClaimDate: json['lastRewardClaimDate'] as String?,
      bonusXp: (json['bonusXp'] as num?)?.toInt() ?? 0,
    );
  }
}

class RankInfo {
  const RankInfo({
    required this.rankIndex,
    required this.rankName,
    required this.romanNumeral,
    required this.level,
    required this.xp,
    required this.xpIntoLevel,
    required this.xpForNextLevel,
  });

  /// 1..9
  final int rankIndex;
  final String rankName;
  final String romanNumeral;
  /// 1..9
  final int level;
  final int xp;
  final int xpIntoLevel;
  final int xpForNextLevel;

  double get progress =>
      xpForNextLevel <= 0 ? 1.0 : (xpIntoLevel / xpForNextLevel).clamp(0.0, 1.0);
}

class AchievementBadge {
  const AchievementBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.unlocked,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final bool unlocked;
}

class YearInReading {
  const YearInReading({
    required this.year,
    required this.totalMinutes,
    required this.totalWords,
    required this.chaptersCompleted,
    required this.longestStreak,
    required this.topTitle,
    required this.readerArchetype,
  });

  final int year;
  final int totalMinutes;
  final int totalWords;
  final int chaptersCompleted;
  final int longestStreak;
  final String topTitle;
  final String readerArchetype;
}
