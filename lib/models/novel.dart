enum SourceKind {
  webNovel,
  importedBook,
  comic,
  audiobook,
}

enum ReadingStatus {
  planToRead,
  reading,
  completed,
  paused,
  marinating,
  dropped,
  none,
}

enum CharacterGender {
  he,
  she,
  they,
  unknown,
}

class Chapter {
  const Chapter({
    required this.id,
    required this.index,
    required this.title,
    required this.paragraphs,
    this.translatedTitle,
    this.translatedParagraphs = const {},
    this.sourceUrl,
    this.isRead = false,
    this.isDownloaded = true,
    this.isLocked = false,
    this.updatedAt,
  });

  final String id;
  final int index;
  final String title;
  final List<String> paragraphs;
  final String? translatedTitle;
  /// Maps paragraph index to translated text (saved locally once translated).
  final Map<int, String> translatedParagraphs;
  final String? sourceUrl;
  final bool isRead;
  final bool isDownloaded;
  final bool isLocked;
  final DateTime? updatedAt;

  int get wordCount {
    var count = 0;
    for (final p in paragraphs) {
      final trimmed = p.trim();
      if (trimmed.isEmpty) continue;
      count += trimmed.split(RegExp(r'\s+')).length;
    }
    return count;
  }

  /// Estimated reading minutes at [wordsPerMinute] (default 220 WPM).
  int estimatedMinutes([int wordsPerMinute = 220]) {
    final wpm = wordsPerMinute <= 0 ? 220 : wordsPerMinute;
    final words = wordCount;
    if (words == 0) return 0;
    return (words / wpm).ceil();
  }

  Chapter copyWith({
    String? id,
    int? index,
    String? title,
    List<String>? paragraphs,
    String? translatedTitle,
    bool clearTranslatedTitle = false,
    Map<int, String>? translatedParagraphs,
    String? sourceUrl,
    bool? isRead,
    bool? isDownloaded,
    bool? isLocked,
    DateTime? updatedAt,
  }) {
    return Chapter(
      id: id ?? this.id,
      index: index ?? this.index,
      title: title ?? this.title,
      paragraphs: paragraphs ?? this.paragraphs,
      translatedTitle:
          clearTranslatedTitle ? null : (translatedTitle ?? this.translatedTitle),
      translatedParagraphs: translatedParagraphs ?? this.translatedParagraphs,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      isRead: isRead ?? this.isRead,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      isLocked: isLocked ?? this.isLocked,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'index': index,
        'title': title,
        'paragraphs': paragraphs,
        'translatedTitle': translatedTitle,
        'translatedParagraphs':
            translatedParagraphs.map((k, v) => MapEntry(k.toString(), v)),
        'sourceUrl': sourceUrl,
        'isRead': isRead,
        'isDownloaded': isDownloaded,
        'isLocked': isLocked,
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory Chapter.fromJson(Map<String, dynamic> json) {
    final rawTrans = (json['translatedParagraphs'] as Map<String, dynamic>?) ?? {};
    final transMap = <int, String>{};
    for (final entry in rawTrans.entries) {
      final idx = int.tryParse(entry.key);
      if (idx != null && entry.value is String) {
        transMap[idx] = entry.value as String;
      }
    }
    return Chapter(
      id: json['id'] as String? ?? 'ch-0',
      index: (json['index'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? 'Untitled Chapter',
      paragraphs: (json['paragraphs'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      translatedTitle: json['translatedTitle'] as String?,
      translatedParagraphs: transMap,
      sourceUrl: json['sourceUrl'] as String?,
      isRead: json['isRead'] as bool? ?? false,
      isDownloaded: json['isDownloaded'] as bool? ?? true,
      isLocked: json['isLocked'] as bool? ?? false,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }
}

class CharacterNote {
  const CharacterNote({
    required this.id,
    required this.name,
    this.aliases = const [],
    this.gender = CharacterGender.unknown,
    this.role = '',
    this.notes = '',
    this.voiceId,
  });

  final String id;
  final String name;
  final List<String> aliases;
  final CharacterGender gender;
  final String role;
  final String notes;
  final String? voiceId;

  bool matchesName(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return false;
    if (name.toLowerCase() == q) return true;
    return aliases.any((a) => a.trim().toLowerCase() == q);
  }

  CharacterNote copyWith({
    String? name,
    List<String>? aliases,
    CharacterGender? gender,
    String? role,
    String? notes,
    String? voiceId,
    bool clearVoiceId = false,
  }) {
    return CharacterNote(
      id: id,
      name: name ?? this.name,
      aliases: aliases ?? this.aliases,
      gender: gender ?? this.gender,
      role: role ?? this.role,
      notes: notes ?? this.notes,
      voiceId: clearVoiceId ? null : (voiceId ?? this.voiceId),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'aliases': aliases,
        'gender': gender.name,
        'role': role,
        'notes': notes,
        'voiceId': voiceId,
      };

  factory CharacterNote.fromJson(Map<String, dynamic> json) {
    return CharacterNote(
      id: json['id'] as String? ?? 'char-0',
      name: json['name'] as String? ?? 'Unknown',
      aliases: (json['aliases'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      gender: CharacterGender.values.firstWhere(
        (g) => g.name == json['gender'],
        orElse: () => CharacterGender.unknown,
      ),
      role: json['role'] as String? ?? '',
      notes: json['notes'] as String? ?? '',
      voiceId: json['voiceId'] as String?,
    );
  }
}

class Novel {
  const Novel({
    required this.id,
    required this.title,
    required this.author,
    required this.synopsis,
    required this.chapters,
    this.sourceKind = SourceKind.webNovel,
    this.sourceFormat = 'WEB',
    this.sourceUrl,
    this.sourceName,
    this.coverUrl,
    this.coverColorValue = 0xFF334E68,
    this.tags = const [],
    this.categoryId,
    this.categoryIds = const [],
    this.seriesId,
    this.seriesTitle,
    this.volumeNumber = 1,
    this.customOrder = 0,
    this.status = ReadingStatus.reading,
    this.lastChapterIndex = 0,
    this.lastParagraphIndex = 0,
    this.lastReadAt,
    this.addedAt,
    this.translatedTitle,
    this.translatedSynopsis,
    this.showTranslatedTitle = false,
    this.rtl = false,
    this.isRemoved = false,
    this.hasNewChapters = false,
    this.characters = const [],
  });

  final String id;
  final String title;
  final String author;
  final String synopsis;
  final List<Chapter> chapters;
  final SourceKind sourceKind;
  final String sourceFormat;
  final String? sourceUrl;
  final String? sourceName;
  final String? coverUrl;
  final int coverColorValue;
  final List<String> tags;
  final String? categoryId;
  final List<String> categoryIds;
  final String? seriesId;
  final String? seriesTitle;
  final int volumeNumber;
  final int customOrder;
  final ReadingStatus status;
  final int lastChapterIndex;
  final int lastParagraphIndex;
  final DateTime? lastReadAt;
  final DateTime? addedAt;
  final String? translatedTitle;
  final String? translatedSynopsis;
  final bool showTranslatedTitle;
  final bool rtl;
  final bool isRemoved;
  final bool hasNewChapters;
  final List<CharacterNote> characters;

  /// All assigned category IDs (backwards-compatible with legacy [categoryId]).
  List<String> get effectiveCategoryIds {
    if (categoryIds.isNotEmpty) return categoryIds;
    if (categoryId != null && categoryId!.isNotEmpty) return [categoryId!];
    return const [];
  }

  bool isInCategory(String id) => effectiveCategoryIds.contains(id);

  String get displayTitle =>
      (showTranslatedTitle && translatedTitle != null && translatedTitle!.isNotEmpty)
          ? translatedTitle!
          : title;

  String get displaySynopsis => (showTranslatedTitle &&
          translatedSynopsis != null &&
          translatedSynopsis!.isNotEmpty)
      ? translatedSynopsis!
      : synopsis;

  int get totalWords => chapters.fold(0, (sum, c) => sum + c.wordCount);

  int get readChaptersCount => chapters.where((c) => c.isRead).length;

  double get progress {
    if (chapters.isEmpty) return 0;
    final clampedChapter = lastChapterIndex.clamp(0, chapters.length - 1);
    final ch = chapters[clampedChapter];
    final paraFraction =
        ch.paragraphs.isEmpty ? 0.0 : (lastParagraphIndex / ch.paragraphs.length);
    return ((clampedChapter + paraFraction) / chapters.length).clamp(0.0, 1.0);
  }

  Novel copyWith({
    String? id,
    String? title,
    String? author,
    String? synopsis,
    List<Chapter>? chapters,
    SourceKind? sourceKind,
    String? sourceFormat,
    String? sourceUrl,
    String? sourceName,
    String? coverUrl,
    int? coverColorValue,
    List<String>? tags,
    String? categoryId,
    bool clearCategoryId = false,
    List<String>? categoryIds,
    String? seriesId,
    bool clearSeriesId = false,
    String? seriesTitle,
    int? volumeNumber,
    int? customOrder,
    ReadingStatus? status,
    int? lastChapterIndex,
    int? lastParagraphIndex,
    DateTime? lastReadAt,
    bool clearLastReadAt = false,
    DateTime? addedAt,
    String? translatedTitle,
    bool clearTranslatedTitle = false,
    String? translatedSynopsis,
    bool clearTranslatedSynopsis = false,
    bool? showTranslatedTitle,
    bool? rtl,
    bool? isRemoved,
    bool? hasNewChapters,
    List<CharacterNote>? characters,
  }) {
    final resolvedCategoryIds = categoryIds ??
        (clearCategoryId
            ? const <String>[]
            : (categoryId != null
                ? [categoryId]
                : effectiveCategoryIds));
    final resolvedPrimaryCategory = clearCategoryId && categoryIds == null
        ? null
        : (categoryIds != null
            ? resolvedCategoryIds.firstOrNull
            : (categoryId ?? this.categoryId ?? resolvedCategoryIds.firstOrNull));
    return Novel(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      synopsis: synopsis ?? this.synopsis,
      chapters: chapters ?? this.chapters,
      sourceKind: sourceKind ?? this.sourceKind,
      sourceFormat: sourceFormat ?? this.sourceFormat,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceName: sourceName ?? this.sourceName,
      coverUrl: coverUrl ?? this.coverUrl,
      coverColorValue: coverColorValue ?? this.coverColorValue,
      tags: tags ?? this.tags,
      categoryId: resolvedPrimaryCategory,
      categoryIds: resolvedCategoryIds,
      seriesId: clearSeriesId ? null : (seriesId ?? this.seriesId),
      seriesTitle: clearSeriesId ? null : (seriesTitle ?? this.seriesTitle),
      volumeNumber: volumeNumber ?? this.volumeNumber,
      customOrder: customOrder ?? this.customOrder,
      status: status ?? this.status,
      lastChapterIndex: lastChapterIndex ?? this.lastChapterIndex,
      lastParagraphIndex: lastParagraphIndex ?? this.lastParagraphIndex,
      lastReadAt: clearLastReadAt ? null : (lastReadAt ?? this.lastReadAt),
      addedAt: addedAt ?? this.addedAt,
      translatedTitle:
          clearTranslatedTitle ? null : (translatedTitle ?? this.translatedTitle),
      translatedSynopsis: clearTranslatedSynopsis
          ? null
          : (translatedSynopsis ?? this.translatedSynopsis),
      showTranslatedTitle: showTranslatedTitle ?? this.showTranslatedTitle,
      rtl: rtl ?? this.rtl,
      isRemoved: isRemoved ?? this.isRemoved,
      hasNewChapters: hasNewChapters ?? this.hasNewChapters,
      characters: characters ?? this.characters,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'synopsis': synopsis,
        'chapters': chapters.map((c) => c.toJson()).toList(),
        'sourceKind': sourceKind.name,
        'sourceFormat': sourceFormat,
        'sourceUrl': sourceUrl,
        'sourceName': sourceName,
        'coverUrl': coverUrl,
        'coverColorValue': coverColorValue,
        'tags': tags,
        'categoryId': categoryId ?? categoryIds.firstOrNull,
        'categoryIds': effectiveCategoryIds,
        'seriesId': seriesId,
        'seriesTitle': seriesTitle,
        'volumeNumber': volumeNumber,
        'customOrder': customOrder,
        'status': status.name,
        'lastChapterIndex': lastChapterIndex,
        'lastParagraphIndex': lastParagraphIndex,
        'lastReadAt': lastReadAt?.toIso8601String(),
        'addedAt': addedAt?.toIso8601String(),
        'translatedTitle': translatedTitle,
        'translatedSynopsis': translatedSynopsis,
        'showTranslatedTitle': showTranslatedTitle,
        'rtl': rtl,
        'isRemoved': isRemoved,
        'hasNewChapters': hasNewChapters,
        'characters': characters.map((c) => c.toJson()).toList(),
      };

  factory Novel.fromJson(Map<String, dynamic> json) {
    final legacyCat = json['categoryId'] as String?;
    final rawCats = (json['categoryIds'] as List<dynamic>?)
        ?.map((e) => e.toString())
        .where((s) => s.isNotEmpty)
        .toList();
    final effectiveCats = (rawCats != null && rawCats.isNotEmpty)
        ? rawCats
        : (legacyCat != null && legacyCat.isNotEmpty ? [legacyCat] : const <String>[]);
    return Novel(
      id: json['id'] as String? ?? 'novel-0',
      title: json['title'] as String? ?? 'Untitled',
      author: json['author'] as String? ?? 'Unknown Author',
      synopsis: json['synopsis'] as String? ?? '',
      chapters: (json['chapters'] as List<dynamic>? ?? [])
          .map((e) => Chapter.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      sourceKind: SourceKind.values.firstWhere(
        (k) => k.name == json['sourceKind'],
        orElse: () => SourceKind.webNovel,
      ),
      sourceFormat: json['sourceFormat'] as String? ?? 'WEB',
      sourceUrl: json['sourceUrl'] as String?,
      sourceName: json['sourceName'] as String?,
      coverUrl: json['coverUrl'] as String?,
      coverColorValue: (json['coverColorValue'] as num?)?.toInt() ?? 0xFF334E68,
      tags: (json['tags'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      categoryId: legacyCat ?? effectiveCats.firstOrNull,
      categoryIds: effectiveCats,
      seriesId: json['seriesId'] as String?,
      seriesTitle: json['seriesTitle'] as String?,
      volumeNumber: (json['volumeNumber'] as num?)?.toInt() ?? 1,
      customOrder: (json['customOrder'] as num?)?.toInt() ?? 0,
      status: ReadingStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => ReadingStatus.reading,
      ),
      lastChapterIndex: (json['lastChapterIndex'] as num?)?.toInt() ?? 0,
      lastParagraphIndex: (json['lastParagraphIndex'] as num?)?.toInt() ?? 0,
      lastReadAt: json['lastReadAt'] != null
          ? DateTime.tryParse(json['lastReadAt'] as String)
          : null,
      addedAt: json['addedAt'] != null
          ? DateTime.tryParse(json['addedAt'] as String)
          : null,
      translatedTitle: json['translatedTitle'] as String?,
      translatedSynopsis: json['translatedSynopsis'] as String?,
      showTranslatedTitle: json['showTranslatedTitle'] as bool? ?? false,
      rtl: json['rtl'] as bool? ?? false,
      isRemoved: json['isRemoved'] as bool? ?? false,
      hasNewChapters: json['hasNewChapters'] as bool? ?? false,
      characters: (json['characters'] as List<dynamic>? ?? [])
          .map((e) => CharacterNote.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class ShelfCategory {
  const ShelfCategory({
    required this.id,
    required this.name,
    this.order = 0,
    this.isHidden = false,
  });

  final String id;
  final String name;
  final int order;
  final bool isHidden;

  ShelfCategory copyWith({
    String? name,
    int? order,
    bool? isHidden,
  }) {
    return ShelfCategory(
      id: id,
      name: name ?? this.name,
      order: order ?? this.order,
      isHidden: isHidden ?? this.isHidden,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'order': order,
        'isHidden': isHidden,
      };

  factory ShelfCategory.fromJson(Map<String, dynamic> json) => ShelfCategory(
        id: json['id'] as String? ?? 'cat-0',
        name: json['name'] as String? ?? 'General',
        order: (json['order'] as num?)?.toInt() ?? 0,
        isHidden: json['isHidden'] as bool? ?? false,
      );
}
