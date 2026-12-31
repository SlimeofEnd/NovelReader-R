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
    this.vocabReviews = 0,
    this.speedReadSessions = 0,
    this.backupsCreated = 0,
    this.themesUsed = const [],
    this.lastLampDate,
  });

  final Map<String, DailyStat> daily;
  final int vocabReviews;
  final int speedReadSessions;
  final int backupsCreated;
  final List<String> themesUsed;
  final String? lastLampDate;

  int get totalSecondsRead =>
      daily.values.fold(0, (sum, d) => sum + d.secondsRead);

  int get totalSecondsListened =>
      daily.values.fold(0, (sum, d) => sum + d.secondsListened);

  int get totalWordsRead => daily.values.fold(0, (sum, d) => sum + d.wordsRead);

  int get totalChaptersCompleted =>
      daily.values.fold(0, (sum, d) => sum + d.chaptersCompleted);

  ReadingActivity copyWith({
    Map<String, DailyStat>? daily,
    int? vocabReviews,
    int? speedReadSessions,
    int? backupsCreated,
    List<String>? themesUsed,
    String? lastLampDate,
  }) =>
      ReadingActivity(
        daily: daily ?? this.daily,
        vocabReviews: vocabReviews ?? this.vocabReviews,
        speedReadSessions: speedReadSessions ?? this.speedReadSessions,
        backupsCreated: backupsCreated ?? this.backupsCreated,
        themesUsed: themesUsed ?? this.themesUsed,
        lastLampDate: lastLampDate ?? this.lastLampDate,
      );

  Map<String, dynamic> toJson() => {
        'daily': daily.map((k, v) => MapEntry(k, v.toJson())),
        'vocabReviews': vocabReviews,
        'speedReadSessions': speedReadSessions,
        'backupsCreated': backupsCreated,
        'themesUsed': themesUsed,
        'lastLampDate': lastLampDate,
      };

  factory ReadingActivity.fromJson(Map<String, dynamic> json) {
    final rawDaily = (json['daily'] as Map<String, dynamic>?) ?? {};
    return ReadingActivity(
      daily: rawDaily.map(
        (k, v) => MapEntry(
          k,
          DailyStat.fromJson(Map<String, dynamic>.from(v as Map)),
        ),
      ),
      vocabReviews: (json['vocabReviews'] as num?)?.toInt() ?? 0,
      speedReadSessions: (json['speedReadSessions'] as num?)?.toInt() ?? 0,
      backupsCreated: (json['backupsCreated'] as num?)?.toInt() ?? 0,
      themesUsed: (json['themesUsed'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      lastLampDate: json['lastLampDate'] as String?,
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
