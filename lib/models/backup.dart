import 'annotations.dart';
import 'novel.dart';
import 'settings.dart';
import 'source_item.dart';
import 'stats.dart';

enum BackupScope {
  full,
  novelsOnly,
  booksOnly,
}

enum RestoreMode {
  merge,
  replace,
}

class AppBackup {
  const AppBackup({
    this.schemaVersion = 1,
    required this.exportedAt,
    this.scope = BackupScope.full,
    this.novels = const [],
    this.categories = const [],
    this.highlights = const [],
    this.bookmarks = const [],
    this.chapterNotes = const [],
    this.termRules = const [],
    this.glossary = const [],
    this.vocab = const [],
    this.sources = const [],
    this.activity = const ReadingActivity(),
    this.settings,
  });

  final int schemaVersion;
  final DateTime exportedAt;
  final BackupScope scope;
  final List<Novel> novels;
  final List<ShelfCategory> categories;
  final List<Highlight> highlights;
  final List<Bookmark> bookmarks;
  final List<ChapterNote> chapterNotes;
  final List<TermRule> termRules;
  final List<GlossaryEntry> glossary;
  final List<VocabCard> vocab;
  final List<SourceDirectoryItem> sources;
  final ReadingActivity activity;
  final ReaderSettings? settings;

  Map<String, dynamic> toJson() => {
        'app': 'NovelReader-R',
        'schemaVersion': schemaVersion,
        'exportedAt': exportedAt.toIso8601String(),
        'scope': scope.name,
        'novels': novels.map((n) => n.toJson()).toList(),
        'categories': categories.map((c) => c.toJson()).toList(),
        'highlights': highlights.map((h) => h.toJson()).toList(),
        'bookmarks': bookmarks.map((b) => b.toJson()).toList(),
        'chapterNotes': chapterNotes.map((n) => n.toJson()).toList(),
        'termRules': termRules.map((t) => t.toJson()).toList(),
        'glossary': glossary.map((g) => g.toJson()).toList(),
        'vocab': vocab.map((v) => v.toJson()).toList(),
        'sources': sources.map((s) => s.toJson()).toList(),
        'activity': activity.toJson(),
        'settings': settings?.toJson(),
      };

  factory AppBackup.fromJson(Map<String, dynamic> json) => AppBackup(
        schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
        exportedAt: DateTime.tryParse(json['exportedAt'] as String? ?? '') ??
            DateTime.now(),
        scope: BackupScope.values.firstWhere(
          (s) => s.name == json['scope'],
          orElse: () => BackupScope.full,
        ),
        novels: (json['novels'] as List<dynamic>? ?? [])
            .map((e) => Novel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        categories: (json['categories'] as List<dynamic>? ?? [])
            .map((e) =>
                ShelfCategory.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        highlights: (json['highlights'] as List<dynamic>? ?? [])
            .map((e) => Highlight.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        bookmarks: (json['bookmarks'] as List<dynamic>? ?? [])
            .map((e) => Bookmark.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        chapterNotes: (json['chapterNotes'] as List<dynamic>? ?? [])
            .map(
                (e) => ChapterNote.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        termRules: (json['termRules'] as List<dynamic>? ?? [])
            .map((e) => TermRule.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        glossary: (json['glossary'] as List<dynamic>? ?? [])
            .map((e) =>
                GlossaryEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        vocab: (json['vocab'] as List<dynamic>? ?? [])
            .map((e) => VocabCard.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        sources: (json['sources'] as List<dynamic>? ?? [])
            .map((e) => SourceDirectoryItem.fromJson(
                Map<String, dynamic>.from(e as Map)))
            .toList(),
        activity: json['activity'] is Map
            ? ReadingActivity.fromJson(
                Map<String, dynamic>.from(json['activity'] as Map))
            : const ReadingActivity(),
        settings: json['settings'] is Map
            ? ReaderSettings.fromJson(
                Map<String, dynamic>.from(json['settings'] as Map))
            : null,
      );
}
