enum HighlightColor {
  amber(0xFFE9B872, 'Amber'),
  mint(0xFF7BC4A4, 'Mint'),
  sky(0xFF76B4DF, 'Sky'),
  rose(0xFFE58C9A, 'Rose');

  const HighlightColor(this.colorValue, this.label);
  final int colorValue;
  final String label;
}

class Highlight {
  const Highlight({
    required this.id,
    required this.novelId,
    required this.chapterIndex,
    required this.paragraphIndex,
    required this.quote,
    required this.color,
    required this.createdAt,
    this.note = '',
  });

  final String id;
  final String novelId;
  final int chapterIndex;
  final int paragraphIndex;
  final String quote;
  final HighlightColor color;
  final DateTime createdAt;
  final String note;

  Highlight copyWith({
    HighlightColor? color,
    String? note,
  }) =>
      Highlight(
        id: id,
        novelId: novelId,
        chapterIndex: chapterIndex,
        paragraphIndex: paragraphIndex,
        quote: quote,
        color: color ?? this.color,
        createdAt: createdAt,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'novelId': novelId,
        'chapterIndex': chapterIndex,
        'paragraphIndex': paragraphIndex,
        'quote': quote,
        'color': color.name,
        'createdAt': createdAt.toIso8601String(),
        'note': note,
      };

  factory Highlight.fromJson(Map<String, dynamic> json) => Highlight(
        id: json['id'] as String? ?? 'hl-0',
        novelId: json['novelId'] as String? ?? '',
        chapterIndex: (json['chapterIndex'] as num?)?.toInt() ?? 0,
        paragraphIndex: (json['paragraphIndex'] as num?)?.toInt() ?? 0,
        quote: json['quote'] as String? ?? '',
        color: HighlightColor.values.firstWhere(
          (c) => c.name == json['color'],
          orElse: () => HighlightColor.amber,
        ),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        note: json['note'] as String? ?? '',
      );
}

class Bookmark {
  const Bookmark({
    required this.id,
    required this.novelId,
    required this.chapterIndex,
    required this.paragraphIndex,
    required this.label,
    required this.createdAt,
    this.preview = '',
  });

  final String id;
  final String novelId;
  final int chapterIndex;
  final int paragraphIndex;
  final String label;
  final DateTime createdAt;
  final String preview;

  Map<String, dynamic> toJson() => {
        'id': id,
        'novelId': novelId,
        'chapterIndex': chapterIndex,
        'paragraphIndex': paragraphIndex,
        'label': label,
        'createdAt': createdAt.toIso8601String(),
        'preview': preview,
      };

  factory Bookmark.fromJson(Map<String, dynamic> json) => Bookmark(
        id: json['id'] as String? ?? 'bm-0',
        novelId: json['novelId'] as String? ?? '',
        chapterIndex: (json['chapterIndex'] as num?)?.toInt() ?? 0,
        paragraphIndex: (json['paragraphIndex'] as num?)?.toInt() ?? 0,
        label: json['label'] as String? ?? 'Bookmark',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        preview: json['preview'] as String? ?? '',
      );
}

class ChapterNote {
  const ChapterNote({
    required this.novelId,
    required this.chapterIndex,
    required this.text,
    required this.updatedAt,
  });

  final String novelId;
  final int chapterIndex;
  final String text;
  final DateTime updatedAt;

  String get key => '$novelId::$chapterIndex';

  Map<String, dynamic> toJson() => {
        'novelId': novelId,
        'chapterIndex': chapterIndex,
        'text': text,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ChapterNote.fromJson(Map<String, dynamic> json) => ChapterNote(
        novelId: json['novelId'] as String? ?? '',
        chapterIndex: (json['chapterIndex'] as num?)?.toInt() ?? 0,
        text: json['text'] as String? ?? '',
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

class TermRule {
  const TermRule({
    required this.id,
    required this.novelId,
    required this.pattern,
    required this.replacement,
    this.matchCase = false,
    this.wholeWord = false,
    this.enabled = true,
  });

  final String id;
  final String novelId;
  final String pattern;
  final String replacement;
  final bool matchCase;
  final bool wholeWord;
  final bool enabled;

  TermRule copyWith({
    String? pattern,
    String? replacement,
    bool? matchCase,
    bool? wholeWord,
    bool? enabled,
  }) =>
      TermRule(
        id: id,
        novelId: novelId,
        pattern: pattern ?? this.pattern,
        replacement: replacement ?? this.replacement,
        matchCase: matchCase ?? this.matchCase,
        wholeWord: wholeWord ?? this.wholeWord,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'novelId': novelId,
        'pattern': pattern,
        'replacement': replacement,
        'matchCase': matchCase,
        'wholeWord': wholeWord,
        'enabled': enabled,
      };

  factory TermRule.fromJson(Map<String, dynamic> json) => TermRule(
        id: json['id'] as String? ?? 'term-0',
        novelId: json['novelId'] as String? ?? '',
        pattern: json['pattern'] as String? ?? '',
        replacement: json['replacement'] as String? ?? '',
        matchCase: json['matchCase'] as bool? ?? false,
        wholeWord: json['wholeWord'] as bool? ?? false,
        enabled: json['enabled'] as bool? ?? true,
      );
}

class GlossaryEntry {
  const GlossaryEntry({
    required this.id,
    required this.novelId,
    required this.sourceTerm,
    required this.targetTerm,
    this.category = 'General',
    this.locked = false,
    this.ignored = false,
    this.isManual = true,
  });

  final String id;
  final String novelId;
  final String sourceTerm;
  final String targetTerm;
  final String category;
  final bool locked;
  final bool ignored;
  final bool isManual;

  GlossaryEntry copyWith({
    String? sourceTerm,
    String? targetTerm,
    String? category,
    bool? locked,
    bool? ignored,
    bool? isManual,
  }) =>
      GlossaryEntry(
        id: id,
        novelId: novelId,
        sourceTerm: sourceTerm ?? this.sourceTerm,
        targetTerm: targetTerm ?? this.targetTerm,
        category: category ?? this.category,
        locked: locked ?? this.locked,
        ignored: ignored ?? this.ignored,
        isManual: isManual ?? this.isManual,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'novelId': novelId,
        'sourceTerm': sourceTerm,
        'targetTerm': targetTerm,
        'category': category,
        'locked': locked,
        'ignored': ignored,
        'isManual': isManual,
      };

  factory GlossaryEntry.fromJson(Map<String, dynamic> json) => GlossaryEntry(
        id: json['id'] as String? ?? 'gl-0',
        novelId: json['novelId'] as String? ?? '',
        sourceTerm: json['sourceTerm'] as String? ?? '',
        targetTerm: json['targetTerm'] as String? ?? '',
        category: json['category'] as String? ?? 'General',
        locked: json['locked'] as bool? ?? false,
        ignored: json['ignored'] as bool? ?? false,
        isManual: json['isManual'] as bool? ?? true,
      );
}

class VocabCard {
  const VocabCard({
    required this.id,
    required this.word,
    required this.definition,
    this.partOfSpeech = '',
    this.contextSentence = '',
    this.novelId,
    this.reviews = 0,
    this.masteryLevel = 0,
    this.nextReviewAt,
    required this.createdAt,
  });

  final String id;
  final String word;
  final String definition;
  final String partOfSpeech;
  final String contextSentence;
  final String? novelId;
  final int reviews;
  /// 0 = new, 1 = learning, 2 = familiar, 3+ = mastered.
  final int masteryLevel;
  final DateTime? nextReviewAt;
  final DateTime createdAt;

  VocabCard copyWith({
    String? definition,
    String? partOfSpeech,
    String? contextSentence,
    int? reviews,
    int? masteryLevel,
    DateTime? nextReviewAt,
  }) =>
      VocabCard(
        id: id,
        word: word,
        definition: definition ?? this.definition,
        partOfSpeech: partOfSpeech ?? this.partOfSpeech,
        contextSentence: contextSentence ?? this.contextSentence,
        novelId: novelId,
        reviews: reviews ?? this.reviews,
        masteryLevel: masteryLevel ?? this.masteryLevel,
        nextReviewAt: nextReviewAt ?? this.nextReviewAt,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'word': word,
        'definition': definition,
        'partOfSpeech': partOfSpeech,
        'contextSentence': contextSentence,
        'novelId': novelId,
        'reviews': reviews,
        'masteryLevel': masteryLevel,
        'nextReviewAt': nextReviewAt?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory VocabCard.fromJson(Map<String, dynamic> json) => VocabCard(
        id: json['id'] as String? ?? 'vc-0',
        word: json['word'] as String? ?? '',
        definition: json['definition'] as String? ?? '',
        partOfSpeech: json['partOfSpeech'] as String? ?? '',
        contextSentence: json['contextSentence'] as String? ?? '',
        novelId: json['novelId'] as String?,
        reviews: (json['reviews'] as num?)?.toInt() ?? 0,
        masteryLevel: (json['masteryLevel'] as num?)?.toInt() ?? 0,
        nextReviewAt: json['nextReviewAt'] != null
            ? DateTime.tryParse(json['nextReviewAt'] as String)
            : null,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );
}
