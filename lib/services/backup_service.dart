import 'dart:convert';

import '../models/annotations.dart';
import '../models/backup.dart';
import '../models/novel.dart';
import '../models/settings.dart';
import '../models/stats.dart';

class RestoreSnapshot {
  const RestoreSnapshot({
    required this.novels,
    required this.categories,
    required this.highlights,
    required this.bookmarks,
    required this.chapterNotes,
    required this.termRules,
    required this.glossary,
    required this.vocab,
    required this.activity,
    required this.settings,
  });

  final List<Novel> novels;
  final List<ShelfCategory> categories;
  final List<Highlight> highlights;
  final List<Bookmark> bookmarks;
  final List<ChapterNote> chapterNotes;
  final List<TermRule> termRules;
  final List<GlossaryEntry> glossary;
  final List<VocabCard> vocab;
  final ReadingActivity activity;
  final ReaderSettings settings;
}

class BackupService {
  const BackupService._();

  static String encodeBackup(AppBackup backup) =>
      const JsonEncoder.withIndent('  ').convert(backup.toJson());

  static AppBackup decodeBackup(String jsonString) {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map) {
      throw const FormatException('Backup file must be a JSON object.');
    }
    return AppBackup.fromJson(Map<String, dynamic>.from(decoded));
  }

  /// Applies [backup] onto [current] using [mode].
  /// Safety guarantee (public v1.2.23 spec):
  /// In [RestoreMode.replace], a books-only backup NEVER clears web novels,
  /// and a novels-only backup NEVER clears imported books.
  static RestoreSnapshot applyBackup({
    required RestoreSnapshot current,
    required AppBackup backup,
    required RestoreMode mode,
  }) {
    final hasWebNovels = backup.novels.any((n) => n.sourceKind == SourceKind.webNovel);
    final hasBooks = backup.novels.any((n) => n.sourceKind != SourceKind.webNovel);
    final isBooksOnly = backup.scope == BackupScope.booksOnly ||
        (backup.scope == BackupScope.full && hasBooks && !hasWebNovels);
    final isNovelsOnly = backup.scope == BackupScope.novelsOnly ||
        (backup.scope == BackupScope.full && hasWebNovels && !hasBooks);

    List<Novel> mergedNovels;
    if (mode == RestoreMode.replace) {
      if (isBooksOnly) {
        final preservedNovels =
            current.novels.where((n) => n.sourceKind == SourceKind.webNovel).toList();
        mergedNovels = [...preservedNovels, ...backup.novels];
      } else if (isNovelsOnly) {
        final preservedBooks =
            current.novels.where((n) => n.sourceKind != SourceKind.webNovel).toList();
        mergedNovels = [...preservedBooks, ...backup.novels];
      } else {
        mergedNovels = List<Novel>.from(backup.novels);
      }
    } else {
      // Merge mode: bring back missing chapters without dropping existing local data.
      final byId = <String, Novel>{for (final n in current.novels) n.id: n};
      for (final incoming in backup.novels) {
        final existing = byId[incoming.id];
        if (existing == null) {
          byId[incoming.id] = incoming;
        } else {
          final existingChIds = existing.chapters.map((c) => c.id).toSet();
          final missingChapters =
              incoming.chapters.where((c) => !existingChIds.contains(c.id)).toList();
          final combinedChapters = [...existing.chapters, ...missingChapters]
            ..sort((a, b) => a.index.compareTo(b.index));
          byId[incoming.id] = existing.copyWith(
            chapters: combinedChapters,
            isRemoved: existing.isRemoved && incoming.isRemoved,
          );
        }
      }
      mergedNovels = byId.values.toList();
    }

    return RestoreSnapshot(
      novels: mergedNovels,
      categories: _mergeByKey(
        current.categories,
        backup.categories,
        (c) => c.id,
        replace: mode == RestoreMode.replace && !isBooksOnly && !isNovelsOnly,
      ),
      highlights: _mergeByKey(
        current.highlights,
        backup.highlights,
        (h) => h.id,
        replace: mode == RestoreMode.replace && !isBooksOnly && !isNovelsOnly,
      ),
      bookmarks: _mergeByKey(
        current.bookmarks,
        backup.bookmarks,
        (b) => b.id,
        replace: mode == RestoreMode.replace && !isBooksOnly && !isNovelsOnly,
      ),
      chapterNotes: _mergeByKey(
        current.chapterNotes,
        backup.chapterNotes,
        (n) => n.key,
        replace: mode == RestoreMode.replace && !isBooksOnly && !isNovelsOnly,
      ),
      termRules: _mergeByKey(
        current.termRules,
        backup.termRules,
        (t) => t.id,
        replace: mode == RestoreMode.replace && !isBooksOnly && !isNovelsOnly,
      ),
      glossary: _mergeByKey(
        current.glossary,
        backup.glossary,
        (g) => g.id,
        replace: mode == RestoreMode.replace && !isBooksOnly && !isNovelsOnly,
      ),
      vocab: _mergeByKey(
        current.vocab,
        backup.vocab,
        (v) => v.id,
        replace: mode == RestoreMode.replace && !isBooksOnly && !isNovelsOnly,
      ),
      activity: mode == RestoreMode.replace && !isBooksOnly && !isNovelsOnly
          ? backup.activity
          : _mergeActivity(current.activity, backup.activity),
      settings: backup.settings ?? current.settings,
    );
  }

  static List<T> _mergeByKey<T>(
    List<T> current,
    List<T> incoming,
    String Function(T) keyOf, {
    required bool replace,
  }) {
    if (replace) return List<T>.from(incoming);
    final map = <String, T>{for (final item in current) keyOf(item): item};
    for (final item in incoming) {
      map[keyOf(item)] = item;
    }
    return map.values.toList();
  }

  static ReadingActivity _mergeActivity(ReadingActivity a, ReadingActivity b) {
    final daily = Map<String, DailyStat>.from(a.daily);
    for (final entry in b.daily.entries) {
      final existing = daily[entry.key];
      if (existing == null) {
        daily[entry.key] = entry.value;
      } else {
        daily[entry.key] = existing.copyWith(
          secondsRead: existing.secondsRead > entry.value.secondsRead
              ? existing.secondsRead
              : entry.value.secondsRead,
          secondsListened: existing.secondsListened > entry.value.secondsListened
              ? existing.secondsListened
              : entry.value.secondsListened,
          wordsRead: existing.wordsRead > entry.value.wordsRead
              ? existing.wordsRead
              : entry.value.wordsRead,
          chaptersCompleted:
              existing.chaptersCompleted > entry.value.chaptersCompleted
                  ? existing.chaptersCompleted
                  : entry.value.chaptersCompleted,
          lampLit: existing.lampLit || entry.value.lampLit,
        );
      }
    }
    return a.copyWith(
      daily: daily,
      vocabReviews: a.vocabReviews > b.vocabReviews ? a.vocabReviews : b.vocabReviews,
      speedReadSessions: a.speedReadSessions > b.speedReadSessions
          ? a.speedReadSessions
          : b.speedReadSessions,
      backupsCreated: a.backupsCreated > b.backupsCreated
          ? a.backupsCreated
          : b.backupsCreated,
      themesUsed: {...a.themesUsed, ...b.themesUsed}.toList(),
    );
  }
}
