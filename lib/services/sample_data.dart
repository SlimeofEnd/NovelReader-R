import '../models/annotations.dart';
import '../models/novel.dart';
import '../models/source_item.dart';
import '../models/stats.dart';
import 'gamification_service.dart';

/// Test fixtures and default Discover source directory for NovelReader-R.
/// Fresh installs start with an empty library ("Bring your own books"); the ID
/// sets below let [AppController] strip previously bundled sample entries when
/// upgrading from earlier releases without touching user-added titles.
class SampleData {
  const SampleData._();

  static const Set<String> bundledNovelIds = {
    'novel-lantern-coast-1',
    'novel-lantern-coast-2',
    'book-orbital-almanac',
    'novel-arabic-sample',
  };

  static const Set<String> bundledHighlightIds = {
    'hl-sample-1',
    'hl-sample-2',
  };

  static const Set<String> bundledBookmarkIds = {
    'bm-sample-1',
  };

  static const Set<String> bundledTermRuleIds = {
    'term-sample-1',
  };

  static const Set<String> bundledGlossaryIds = {
    'gl-sample-1',
  };

  static const Set<String> bundledVocabIds = {
    'vc-sample-1',
    'vc-sample-2',
    'vc-sample-3',
  };

  static List<SourceDirectoryItem> sources() => const [
        SourceDirectoryItem(
          id: 'src-royalroad',
          name: 'Royal Road',
          domain: 'royalroad.com',
          baseUrl: 'https://www.royalroad.com',
          badgeColorValue: 0xFF284B63,
          iconLetter: 'R',
          isFavorite: true,
        ),
        SourceDirectoryItem(
          id: 'src-scribblehub',
          name: 'Scribble Hub',
          domain: 'scribblehub.com',
          baseUrl: 'https://www.scribblehub.com',
          badgeColorValue: 0xFF4A3F5C,
          iconLetter: 'S',
          isFavorite: true,
        ),
        SourceDirectoryItem(
          id: 'src-ao3',
          name: 'Archive of Our Own',
          domain: 'archiveofourown.org',
          baseUrl: 'https://archiveofourown.org',
          badgeColorValue: 0xFF7A2626,
          iconLetter: 'A',
          isFavorite: true,
        ),
        SourceDirectoryItem(
          id: 'src-gutenberg',
          name: 'Project Gutenberg',
          domain: 'gutenberg.org',
          baseUrl: 'https://www.gutenberg.org',
          badgeColorValue: 0xFF2D5A4B,
          iconLetter: 'G',
          isFavorite: true,
        ),
        SourceDirectoryItem(
          id: 'src-novelupdates',
          name: 'Novel Updates',
          domain: 'novelupdates.com',
          baseUrl: 'https://www.novelupdates.com',
          badgeColorValue: 0xFF34495E,
          iconLetter: 'N',
        ),
        SourceDirectoryItem(
          id: 'src-syosetu',
          name: 'Syosetu (小説家になろう)',
          domain: 'syosetu.com',
          baseUrl: 'https://syosetu.com',
          badgeColorValue: 0xFF2C5F78,
          iconLetter: 'な',
          language: 'ja',
        ),
        SourceDirectoryItem(
          id: 'src-kakuyomu',
          name: 'Kakuyomu (カクヨム)',
          domain: 'kakuyomu.jp',
          baseUrl: 'https://kakuyomu.jp',
          badgeColorValue: 0xFF366988,
          iconLetter: 'カ',
          language: 'ja',
        ),
        SourceDirectoryItem(
          id: 'src-chrysanthemum',
          name: 'Chrysanthemum Garden',
          domain: 'chrysanthemumgarden.com',
          baseUrl: 'https://chrysanthemumgarden.com',
          badgeColorValue: 0xFF6B4C3B,
          iconLetter: 'C',
        ),
        SourceDirectoryItem(
          id: 'src-creativenovels',
          name: 'Creative Novels',
          domain: 'creativenovels.com',
          baseUrl: 'https://creativenovels.com',
          badgeColorValue: 0xFF4F5D2F,
          iconLetter: 'C',
        ),
        SourceDirectoryItem(
          id: 'src-standardebooks',
          name: 'Standard Ebooks',
          domain: 'standardebooks.org',
          baseUrl: 'https://standardebooks.org',
          badgeColorValue: 0xFF3B4D61,
          iconLetter: 'S',
        ),
        SourceDirectoryItem(
          id: 'src-internetarchive',
          name: 'Internet Archive',
          domain: 'archive.org',
          baseUrl: 'https://archive.org',
          badgeColorValue: 0xFF4E4A45,
          iconLetter: 'A',
        ),
        SourceDirectoryItem(
          id: 'src-manybooks',
          name: 'ManyBooks',
          domain: 'manybooks.net',
          baseUrl: 'https://manybooks.net',
          badgeColorValue: 0xFF5D4632,
          iconLetter: 'M',
        ),
        SourceDirectoryItem(
          id: 'src-globalgrey',
          name: 'Global Grey',
          domain: 'globalgreyebooks.com',
          baseUrl: 'https://www.globalgreyebooks.com',
          badgeColorValue: 0xFF4B5563,
          iconLetter: 'G',
        ),
        SourceDirectoryItem(
          id: 'src-publicdomain',
          name: 'Public Domain Library',
          domain: 'publicdomainlibrary.org',
          baseUrl: 'https://www.publicdomainlibrary.org',
          badgeColorValue: 0xFF3F6212,
          iconLetter: 'P',
        ),
        SourceDirectoryItem(
          id: 'src-wikisource',
          name: 'Wikisource',
          domain: 'wikisource.org',
          baseUrl: 'https://en.wikisource.org',
          badgeColorValue: 0xFF334155,
          iconLetter: 'W',
        ),
        SourceDirectoryItem(
          id: 'src-librivox',
          name: 'LibriVox',
          domain: 'librivox.org',
          baseUrl: 'https://librivox.org',
          badgeColorValue: 0xFF6B4226,
          iconLetter: 'L',
        ),
        SourceDirectoryItem(
          id: 'src-demo',
          name: 'Offline Demo Feed',
          domain: 'demo://signal-horizon',
          baseUrl: 'demo://signal-horizon',
          badgeColorValue: 0xFF9C6635,
          iconLetter: 'D',
          isFavorite: true,
          isCustom: true,
        ),
      ];

  static List<ShelfCategory> categories() => const [
        ShelfCategory(id: 'cat-fantasy', name: 'Favorites', order: 0),
        ShelfCategory(id: 'cat-scifi', name: 'Sci-Fi & Serials', order: 1),
        ShelfCategory(id: 'cat-study', name: 'Languages', order: 2),
      ];

  static List<Novel> novels() {
    final now = DateTime.now();
    return [
      Novel(
        id: 'novel-lantern-coast-1',
        title: 'The Lantern Coast',
        author: 'Nadia Mercer',
        synopsis:
            'A cartographer inherits a cliffside archive where every barometer shift reveals a vanished harbor on the northern meridian.',
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceName: 'Original Sample',
        coverColorValue: 0xFF2F4858,
        tags: const ['Fantasy', 'Mystery', 'Serialized'],
        categoryId: 'cat-fantasy',
        seriesId: 'series-lantern-coast',
        seriesTitle: 'Lantern Coast',
        volumeNumber: 1,
        customOrder: 0,
        status: ReadingStatus.reading,
        lastChapterIndex: 1,
        lastParagraphIndex: 0,
        lastReadAt: now.subtract(const Duration(minutes: 18)),
        addedAt: now.subtract(const Duration(days: 12)),
        characters: const [
          CharacterNote(
            id: 'char-elara',
            name: 'Elara',
            aliases: ['The Keeper', 'Miss Vance'],
            gender: CharacterGender.she,
            role: 'Apprentice Cartographer',
            notes: 'Carries her grandfather\'s brass astrolabe and keeps tide logs.',
            voiceId: 'en-iris-hd',
          ),
          CharacterNote(
            id: 'char-tomas',
            name: 'Tomas',
            aliases: ['Old Tomas'],
            gender: CharacterGender.he,
            role: 'Harbor Signalman',
            notes: 'Knows the ancient bell cadence heard before winter storms.',
            voiceId: 'en-marcus-deep',
          ),
        ],
        chapters: [
          Chapter(
            id: 'lc1-ch-0',
            index: 0,
            title: 'Chapter 1: The Brass Astrolabe',
            isRead: true,
            updatedAt: now.subtract(const Duration(days: 12)),
            paragraphs: const [
              'Rain stitched silver lines across the window of the cliffside sanctuary while Elara unfolded the damp chart.',
              'At the edge of the desk sat a brass astrolabe wrapped in oiled canvas, its meridian ring etched with faded vermilion ink.',
              '"The barometer fell before sunset," Tomas said from the doorway, lifting a steady lantern against the draft. "Whenever that needle drops, the drowned bell starts its cadence."',
              'Elara traced the northern shoals with her fingertip. Three islands appeared on the old chronicle that no modern almanac admitted existed.',
              '"Then we check the cairn at low tide," Elara answered. "If the cartographer left a key, it will not stay dry after dawn."',
              'The harbor lights blinked once through the ephemeral mist, and both listeners counted seven quiet heartbeats before the sea answered.',
            ],
          ),
          Chapter(
            id: 'lc1-ch-1',
            index: 1,
            title: 'Chapter 2: Ink Below the Tide',
            isRead: false,
            updatedAt: now.subtract(const Duration(days: 9)),
            paragraphs: const [
              'Low tide exposed a crescent of black slate curving beneath the pier where no boat could safely linger.',
              'Elara knelt beside the stone cairn and brushed kelp from a bronze lid sealed in salt and wax.',
              '"Hold the lantern closer," she whispered to Tomas. "The engraving matches the almanac margin—every coordinate is shifted half a degree east."',
              'Tomas tilted his lamp. Inside the hollow rested a copper cylinder no wider than a forearm, humming faintly in the cold spray.',
              '"Your grandfather never trusted paper alone," Tomas remarked. "Ink fades, Elara. Iron remembers."',
              'By the time they climbed back to the archive stairs, the horizon had brightened to pale amber and the fog folded away.',
            ],
          ),
          Chapter(
            id: 'lc1-ch-2',
            index: 2,
            title: 'Chapter 3: Meridian Seven (Spoiler Horizon)',
            isRead: false,
            updatedAt: now.subtract(const Duration(days: 3)),
            paragraphs: const [
              'The copper cylinder unlocked only when aligned with a hidden secret star chart locked beneath the observatory floor.',
              'SECRET_FUTURE_TOKEN: Rowan finally revealed the sunken lighthouse clockwork powered the entire northern archipelago.',
              'Elara swore to keep the passage closed until the spring equinox.',
            ],
          ),
        ],
      ),
      Novel(
        id: 'novel-lantern-coast-2',
        title: 'The Glass Observatory',
        author: 'Nadia Mercer',
        synopsis:
            'Book two of the Lantern Coast series follows the chart-makers beyond the winter strait.',
        sourceKind: SourceKind.webNovel,
        sourceFormat: 'WEB',
        sourceName: 'Original Sample',
        coverColorValue: 0xFF5C374C,
        tags: const ['Fantasy', 'Adventure'],
        categoryId: 'cat-fantasy',
        seriesId: 'series-lantern-coast',
        seriesTitle: 'Lantern Coast',
        volumeNumber: 2,
        customOrder: 1,
        status: ReadingStatus.planToRead,
        addedAt: now.subtract(const Duration(days: 4)),
        chapters: [
          Chapter(
            id: 'lc2-ch-0',
            index: 0,
            title: 'Prologue: Mirrors on the Strait',
            updatedAt: now.subtract(const Duration(days: 4)),
            paragraphs: const [
              'Across the outer channel, a dome of green glass caught the first winter sun.',
              'Signals flashed in clean triplets from crest to crest, guiding the courier skiff past submerged basalt.',
            ],
          ),
        ],
      ),
      Novel(
        id: 'book-orbital-almanac',
        title: 'Notes from an Orbital Almanac',
        author: 'Kenji Sato',
        synopsis:
            'Imported EPUB-style essay collection about quiet stations, radio drift, and long-duration reading.',
        sourceKind: SourceKind.importedBook,
        sourceFormat: 'EPUB',
        sourceName: 'Local EPUB',
        coverColorValue: 0xFF3E4C59,
        tags: const ['Sci-Fi', 'Essays', 'EPUB'],
        categoryId: 'cat-scifi',
        customOrder: 2,
        status: ReadingStatus.completed,
        lastChapterIndex: 1,
        lastParagraphIndex: 2,
        lastReadAt: now.subtract(const Duration(days: 2)),
        addedAt: now.subtract(const Duration(days: 20)),
        chapters: [
          Chapter(
            id: 'oa-ch-0',
            index: 0,
            title: 'I. Quiet Frequencies',
            isRead: true,
            updatedAt: now.subtract(const Duration(days: 20)),
            paragraphs: const [
              'A relay drifting forty thousand kilometers above dawn hears almost nothing except thermal hiss and patient clock pulses.',
              'Engineers learn quickly that clarity is never volume; it is cadence and restraint.',
              'On the night shift, crews traded paperback chapters across shared lockers before digital libraries fit in a palm.',
            ],
          ),
          Chapter(
            id: 'oa-ch-1',
            index: 1,
            title: 'II. Paper in Microgravity',
            isRead: true,
            updatedAt: now.subtract(const Duration(days: 15)),
            paragraphs: const [
              'Without gravity to hold a margin flat, every bookmark becomes a tiny anchor against drift.',
              'Good typography works the same way: generous spacing gives the eye a steady place to return.',
              'Even an ephemeral note penciled beside a favorite paragraph outlasts the voyage that inspired it.',
            ],
          ),
        ],
      ),
      Novel(
        id: 'novel-arabic-sample',
        title: 'مذكرات الميناء القديم',
        author: 'ليلى حسن',
        synopsis: 'نموذج قراءة من اليمين إلى اليسار للتحقق من اتجاه النص العربي والتنسيق.',
        sourceKind: SourceKind.importedBook,
        sourceFormat: 'TXT',
        sourceName: 'RTL Sample',
        coverColorValue: 0xFF6B4C3B,
        tags: const ['RTL', 'Arabic'],
        categoryId: 'cat-study',
        customOrder: 3,
        status: ReadingStatus.planToRead,
        rtl: true,
        translatedTitle: 'Memoirs of the Old Harbor',
        translatedSynopsis: 'Right-to-left sample verifying Arabic directionality and alignment.',
        showTranslatedTitle: false,
        addedAt: now.subtract(const Duration(days: 6)),
        chapters: [
          Chapter(
            id: 'ar-ch-0',
            index: 0,
            title: 'الفصل الأول: ضوء الفانوس',
            updatedAt: now.subtract(const Duration(days: 6)),
            paragraphs: const [
              'كانت السماء صافية فوق الميناء القديم حين أضاء الفانوس الأول على طرف الرصيف.',
              'تأملت المسافرة دفتر الملاحظات القديم وابتسمت وهي تقرأ أسماء النجوم المكتوبة بحبر دافئ.',
              'في الصباح الباكر، تبدأ الرحلة الجديدة نحو الجزر البعيدة خلف الأفق.',
            ],
          ),
        ],
      ),
    ];
  }

  static List<Highlight> highlights() {
    final now = DateTime.now();
    return [
      Highlight(
        id: 'hl-sample-1',
        novelId: 'novel-lantern-coast-1',
        chapterIndex: 0,
        paragraphIndex: 2,
        quote: 'Whenever that needle drops, the drowned bell starts its cadence.',
        color: HighlightColor.amber,
        note: 'First clue connecting weather pressure to the sunken bell.',
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      Highlight(
        id: 'hl-sample-2',
        novelId: 'book-orbital-almanac',
        chapterIndex: 0,
        paragraphIndex: 1,
        quote: 'Clarity is never volume; it is cadence and restraint.',
        color: HighlightColor.mint,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ];
  }

  static List<Bookmark> bookmarks() {
    final now = DateTime.now();
    return [
      Bookmark(
        id: 'bm-sample-1',
        novelId: 'novel-lantern-coast-1',
        chapterIndex: 1,
        paragraphIndex: 1,
        label: 'Bronze lid under slate',
        preview: 'Elara knelt beside the stone cairn...',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];
  }

  static List<TermRule> termRules() => const [
        TermRule(
          id: 'term-sample-1',
          novelId: 'novel-lantern-coast-1',
          pattern: 'cairn',
          replacement: 'stone cairn',
          matchCase: false,
          wholeWord: true,
          enabled: false,
        ),
      ];

  static List<GlossaryEntry> glossary() => const [
        GlossaryEntry(
          id: 'gl-sample-1',
          novelId: 'novel-arabic-sample',
          sourceTerm: 'الفانوس',
          targetTerm: 'the lantern',
          category: 'Object',
          locked: true,
          isManual: true,
        ),
      ];

  static List<VocabCard> vocab() {
    final now = DateTime.now();
    return [
      VocabCard(
        id: 'vc-sample-1',
        word: 'astrolabe',
        partOfSpeech: 'noun',
        definition:
            'An ancient astronomical instrument used to measure altitude and predict star positions.',
        contextSentence: 'At the edge of the desk sat a brass astrolabe wrapped in oiled canvas.',
        novelId: 'novel-lantern-coast-1',
        reviews: 2,
        masteryLevel: 2,
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      VocabCard(
        id: 'vc-sample-2',
        word: 'ephemeral',
        partOfSpeech: 'adjective',
        definition: 'Lasting for a very short time; fleeting.',
        contextSentence: 'The harbor lights blinked once through the ephemeral mist.',
        novelId: 'novel-lantern-coast-1',
        reviews: 3,
        masteryLevel: 3,
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      VocabCard(
        id: 'vc-sample-3',
        word: 'cadence',
        partOfSpeech: 'noun',
        definition: 'A rhythmic modulation or rise and fall of a voice or sound.',
        contextSentence: 'Clarity is never volume; it is cadence and restraint.',
        novelId: 'book-orbital-almanac',
        reviews: 1,
        masteryLevel: 1,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ];
  }

  static ReadingActivity activity() {
    final now = DateTime.now();
    final daily = <String, DailyStat>{};
    // 14 days so "vs previous period" comparisons work out of the box.
    const mins = [24, 30, 15, 28, 35, 19, 21, 18, 25, 0, 32, 41, 22, 29];
    const words = [
      4200, 5600, 2900, 5100, 6800, 3400, 4000,
      3400, 4800, 0, 6200, 7900, 4100, 5600,
    ];
    const chs = [2, 2, 1, 2, 3, 1, 1, 1, 2, 0, 2, 3, 1, 2];
    for (var i = 0; i < 14; i++) {
      final d = now.subtract(Duration(days: 13 - i));
      final key = GamificationService.dateKey(d);
      daily[key] = DailyStat(
        dateKey: key,
        secondsRead: mins[i] * 60,
        secondsListened: i == 13 ? 300 : (i == 11 ? 420 : 0),
        wordsRead: words[i],
        chaptersCompleted: chs[i],
        lampLit: mins[i] > 0,
      );
    }
    return ReadingActivity(
      daily: daily,
      hourlySeconds: const {
        7: 2800,
        8: 1200,
        16: 3600,
        17: 3200,
        18: 2100,
        19: 1900,
        20: 900,
        22: 450,
      },
      novelSeconds: const {
        'novel-lantern-coast-1': 5400,
        'book-orbital-almanac': 3300,
        'novel-lantern-coast-2': 1200,
        'novel-arabic-sample': 900,
      },
      vocabReviews: 4,
      speedReadSessions: 1,
      themesUsed: const ['dark', 'sepia'],
      lastLampDate: GamificationService.dateKey(now),
    );
  }
}
