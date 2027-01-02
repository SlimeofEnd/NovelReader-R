import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:novel_reader_r/models/annotations.dart';
import 'package:novel_reader_r/models/backup.dart';
import 'package:novel_reader_r/models/novel.dart';
import 'package:novel_reader_r/models/settings.dart';
import 'package:novel_reader_r/models/source_item.dart';
import 'package:novel_reader_r/models/stats.dart';
import 'package:novel_reader_r/services/ad_tracker_blocker.dart';
import 'package:novel_reader_r/services/adapters/adapter_registry.dart';
import 'package:novel_reader_r/services/adapters/fanfic_adapters.dart';
import 'package:novel_reader_r/services/adapters/site_adapter.dart';
import 'package:novel_reader_r/services/backup_service.dart';
import 'package:novel_reader_r/services/dictionary_service.dart';
import 'package:novel_reader_r/services/epub_exporter.dart';
import 'package:novel_reader_r/services/epub_parser.dart';
import 'package:novel_reader_r/services/extension_adapters.dart';
import 'package:novel_reader_r/services/free_catalog_service.dart';
import 'package:novel_reader_r/services/gamification_service.dart';
import 'package:novel_reader_r/services/html_utils.dart';
import 'package:novel_reader_r/services/novel_search_service.dart';
import 'package:novel_reader_r/services/recap_service.dart';
import 'package:novel_reader_r/services/sample_data.dart';
import 'package:novel_reader_r/services/storage_service.dart';
import 'package:novel_reader_r/services/sync_service.dart';
import 'package:novel_reader_r/services/term_replacer.dart';
import 'package:novel_reader_r/services/translation_service.dart';
import 'package:novel_reader_r/theme/app_theme.dart';
import 'package:novel_reader_r/ui/widgets/reader_background.dart';
import 'package:novel_reader_r/services/tts_engine.dart';
import 'package:novel_reader_r/services/txt_parser.dart';
import 'package:novel_reader_r/services/web_novel_importer.dart';
import 'package:novel_reader_r/state/app_controller.dart';

Uint8List _buildSyntheticEpub({String language = 'en'}) {
  final archive = Archive();
  void addText(String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  addText('mimetype', 'application/epub+zip');
  addText(
    'META-INF/container.xml',
    '''<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''',
  );
  addText(
    'OEBPS/content.opf',
    '''<?xml version="1.0" encoding="utf-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="2.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>Synthetic Voyage</dc:title>
    <dc:creator>Ada Tester</dc:creator>
    <dc:language>$language</dc:language>
    <dc:description>A tiny test EPUB.</dc:description>
  </metadata>
  <manifest>
    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
    <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
    <item id="ch2" href="ch2.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine toc="ncx">
    <itemref idref="ch1"/>
    <itemref idref="ch2"/>
  </spine>
</package>''',
  );
  addText(
    'OEBPS/toc.ncx',
    '''<?xml version="1.0"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/">
  <navMap>
    <navPoint id="n1"><navLabel><text>Opening Harbor</text></navLabel><content src="ch1.xhtml"/></navPoint>
    <navPoint id="n2"><navLabel><text>Far Meridian</text></navLabel><content src="ch2.xhtml"/></navPoint>
  </navMap>
</ncx>''',
  );
  addText(
    'OEBPS/ch1.xhtml',
    '<html><head><title>Ch1</title></head><body><h1>One</h1><p>First paragraph of voyage.</p><p>Second line &amp; seal.</p></body></html>',
  );
  addText(
    'OEBPS/ch2.xhtml',
    '<html><body><h1>Two</h1><p>The compass spun toward the northern meridian.</p></body></html>',
  );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  group('EpubParser', () {
    test('parses metadata, NCX titles, spine order, and XHTML entities', () {
      final bytes = _buildSyntheticEpub();
      final novel = const EpubParser().parseBytes(bytes, idOverride: 'epub-test');
      expect(novel.title, 'Synthetic Voyage');
      expect(novel.author, 'Ada Tester');
      expect(novel.sourceFormat, 'EPUB');
      expect(novel.rtl, isFalse);
      expect(novel.chapters.length, 2);
      expect(novel.chapters[0].title, 'Opening Harbor');
      expect(novel.chapters[1].title, 'Far Meridian');
      expect(novel.chapters[0].paragraphs.any((p) => p.contains('& seal.')), isTrue);
    });

    test('marks Arabic EPUB as RTL', () {
      final bytes = _buildSyntheticEpub(language: 'ar');
      final novel = const EpubParser().parseBytes(bytes);
      expect(novel.rtl, isTrue);
    });
  });

  group('TxtParser', () {
    test('splits on chapter headings', () {
      const sample = '''
Prologue
Mist fell over the quay.

Chapter 1: Departure
The lantern swung once.
They cast off before dawn.

Chapter 2: Fog Bank
No stars broke through.
''';
      final novel = const TxtParser().parseText(sample, title: 'Harbor Tales');
      expect(novel.chapters.length, 3);
      expect(novel.chapters[0].title, 'Prologue');
      expect(novel.chapters[1].title, 'Chapter 1: Departure');
      expect(novel.chapters[1].paragraphs.length, 2);
    });

    test('chunks long headingless text into sections', () {
      final sample = List.generate(70, (i) => 'Line $i of raw manuscript.').join('\n');
      final novel = const TxtParser().parseText(sample, title: 'Raw Notes');
      expect(novel.chapters.length, 3);
    });
  });

  group('WebNovelImporter', () {
    test('imports offline demo:// link', () async {
      final res = await WebNovelImporter().importFromUrl('demo://starlight-express');
      expect(res.novel.title, 'Starlight Express');
      expect(res.novel.sourceKind, SourceKind.webNovel);
      expect(res.novel.chapters.length, 2);
    });

    test('mergeUpdatedChapters preserves completed novel position', () {
      final completed = SampleData.novels().firstWhere((n) => n.id == 'book-orbital-almanac');
      final updated = WebNovelImporter.mergeUpdatedChapters(
        completed,
        const [
          Chapter(
            id: 'new-ch',
            index: 99,
            title: 'III. Epilogue Transmission',
            paragraphs: ['Signal received.'],
          ),
        ],
      );
      expect(updated.chapters.length, completed.chapters.length + 1);
      expect(updated.lastChapterIndex, completed.lastChapterIndex);
      expect(updated.lastParagraphIndex, completed.lastParagraphIndex);
      expect(updated.status, ReadingStatus.completed);
    });
  });

  group('TermReplacer', () {
    test('respects wholeWord, matchCase, enabled, and .txt import/export', () {
      final rules = TermReplacer.parseTxt(
        '# comment\nqi=Spirit Energy\nXiao=Lin\n',
        novelId: 'n1',
        wholeWord: true,
      );
      expect(rules.length, 2);
      final out = TermReplacer.apply('His qi flowed through equipment. Xiao smiled.', rules);
      expect(out, 'His Spirit Energy flowed through equipment. Lin smiled.');
      expect(TermReplacer.exportTxt(rules), contains('qi=Spirit Energy'));
    });
  });

  group('Dictionary & Translation', () {
    test('offline dictionary resolves exact and stemmed words', () {
      final dict = DictionaryService();
      expect(dict.lookupOffline('astrolabe')?.partOfSpeech, 'noun');
      expect(dict.lookupOffline('lanterns')?.word, 'lantern');
      expect(dict.lookupOffline('xyzzyqq'), isNull);
    });

    test('glossary prompt honors locked/ignored flags and offline polish works', () async {
      final glossary = const [
        GlossaryEntry(
          id: '1',
          novelId: 'n',
          sourceTerm: 'الفانوس',
          targetTerm: 'the lantern',
          locked: true,
        ),
        GlossaryEntry(
          id: '2',
          novelId: 'n',
          sourceTerm: 'skipme',
          targetTerm: 'never',
          ignored: true,
        ),
      ];
      final prompt = TranslationService.buildGlossaryPrompt(glossary);
      expect(prompt, contains('[LOCKED]'));
      expect(prompt, isNot(contains('skipme')));

      final res = await TranslationService().translateParagraph(
        'رأى الفانوس',
        settings: const ReaderSettings(targetLanguage: 'English'),
        glossary: glossary,
        polish: true,
      );
      expect(res.polished, isTrue);
      expect(res.translatedText, contains('the lantern'));
    });
  });

  group('RecapService (Spoiler-Free Guarantee)', () {
    test('never leaks future chapters past current reading horizon', () {
      final lantern = SampleData.novels().firstWhere((n) => n.id == 'novel-lantern-coast-1');
      final recap = const RecapService().buildRecap(lantern, upToChapterIndex: 1);
      final joined = [
        recap.welcomeBackLine,
        ...recap.chapterSummaries,
        ...recap.entities.map((e) => e.name),
      ].join(' ');
      expect(joined, isNot(contains('SECRET_FUTURE_TOKEN')));
      expect(joined, isNot(contains('Rowan')));

      final qa = const RecapService().answerQuestion(
        lantern,
        'SECRET_FUTURE_TOKEN Rowan',
        upToChapterIndex: 1,
      );
      expect(qa, isEmpty);
    });
  });

  group('TTS & Voices', () {
    test('resolves character voice by alias unless sameVoiceForAll is enabled', () {
      final lantern = SampleData.novels().firstWhere((n) => n.id == 'novel-lantern-coast-1');
      final vChar = VoiceCatalog.resolveForParagraph(
        '"Hold steady," Miss Vance whispered.',
        defaultVoiceId: 'en-heart-neural',
        sameVoiceForAll: false,
        characters: lantern.characters,
      );
      expect(vChar.id, 'en-iris-hd');

      final vSame = VoiceCatalog.resolveForParagraph(
        '"Hold steady," Miss Vance whispered.',
        defaultVoiceId: 'en-heart-neural',
        sameVoiceForAll: true,
        characters: lantern.characters,
      );
      expect(vSame.id, 'en-heart-neural');
    });

    test('sleep timer stops playback after configured chapter count', () {
      var expired = false;
      final engine = SimulatedTtsEngine(onSleepTimerExpired: () => expired = true);
      engine.configureSleepTimer(const SleepTimerConfig.chapters(2));
      expect(engine.notifyChapterAdvanced(), isFalse);
      expect(engine.notifyChapterAdvanced(), isTrue);
      expect(expired, isTrue);
      engine.dispose();
    });
  });

  group('BackupService Safety', () {
    test('books-only backup in Replace mode never clears web novels', () {
      final currentNovels = SampleData.novels();
      final webCount = currentNovels.where((n) => n.sourceKind == SourceKind.webNovel).length;
      final booksBackup = AppBackup(
        exportedAt: DateTime.now(),
        scope: BackupScope.booksOnly,
        novels: currentNovels.where((n) => n.sourceKind != SourceKind.webNovel).toList(),
      );
      final encoded = BackupService.encodeBackup(booksBackup);
      final decoded = BackupService.decodeBackup(encoded);

      final result = BackupService.applyBackup(
        current: RestoreSnapshot(
          novels: currentNovels,
          categories: const [],
          highlights: const [],
          bookmarks: const [],
          chapterNotes: const [],
          termRules: const [],
          glossary: const [],
          vocab: const [],
          activity: const ReadingActivity(),
          settings: const ReaderSettings(),
        ),
        backup: decoded,
        mode: RestoreMode.replace,
      );
      expect(
        result.novels.where((n) => n.sourceKind == SourceKind.webNovel).length,
        webCount,
      );
    });

    test('Merge mode brings back missing chapters', () {
      final full = SampleData.novels().first;
      final trimmed = full.copyWith(chapters: [full.chapters.first]);
      final backup = AppBackup(
        exportedAt: DateTime.now(),
        scope: BackupScope.full,
        novels: [full],
      );
      final result = BackupService.applyBackup(
        current: RestoreSnapshot(
          novels: [trimmed],
          categories: const [],
          highlights: const [],
          bookmarks: const [],
          chapterNotes: const [],
          termRules: const [],
          glossary: const [],
          vocab: const [],
          activity: const ReadingActivity(),
          settings: const ReaderSettings(),
        ),
        backup: backup,
        mode: RestoreMode.merge,
      );
      expect(result.novels.first.chapters.length, full.chapters.length);
    });
  });

  group('Gamification & Settings', () {
    test('computes 9 ranks x 9 levels and exactly 55 achievements', () {
      expect(GamificationService.computeRank(0).rankIndex, 1);
      expect(GamificationService.computeRank(0).level, 1);
      expect(GamificationService.computeRank(120 * 9).rankIndex, 2);
      expect(GamificationService.computeRank(120 * 80).rankIndex, 9);
      expect(GamificationService.computeRank(120 * 80).level, 9);

      final badges = GamificationService.evaluateAchievements(
        activity: SampleData.activity(),
        novels: SampleData.novels(),
        highlights: SampleData.highlights(),
        bookmarks: SampleData.bookmarks(),
        vocab: SampleData.vocab(),
        termRules: SampleData.termRules(),
      );
      expect(badges.length, 55);
      expect(badges.where((b) => b.unlocked).isNotEmpty, isTrue);
    });

    test('excludes hidden categories from stats', () {
      final cats = [const ShelfCategory(id: 'secret', name: 'Hidden', isHidden: true)];
      final novels = [
        SampleData.novels().first.copyWith(categoryId: 'secret'),
        SampleData.novels().last.copyWith(clearCategoryId: true),
      ];
      expect(GamificationService.visibleForStats(novels, cats).length, 1);
    });

    test('ReaderSettings clamps font size min to 12pt and omits API keys in JSON', () {
      const base = ReaderSettings(translationApiKey: 'sk-should-not-export');
      final clamped = base.copyWith(fontSize: 8.0);
      expect(clamped.fontSize, 12.0);
      expect(base.toJson().containsKey('translationApiKey'), isFalse);
    });

    test('OPDS endpoint security allows LAN http and requires https remotely', () {
      expect(isAllowedOpdsEndpoint(Uri.parse('http://192.168.1.10:8080/opds')), isTrue);
      expect(isAllowedOpdsEndpoint(Uri.parse('http://localhost:8080/opds')), isTrue);
      expect(isAllowedOpdsEndpoint(Uri.parse('https://example.org/opds')), isTrue);
      expect(isAllowedOpdsEndpoint(Uri.parse('http://example.org/opds')), isFalse);
    });

    test('ReaderSettings persists new sub-screen fields while omitting API key', () {
      const configured = ReaderSettings(
        ttsAutoAdvance: false,
        ttsPlayAlongsideOtherAudio: true,
        ttsOpenPlayerOnListen: true,
        ttsTapToJump: true,
        ttsDimOtherParagraphs: true,
        ttsReadChapterTitles: false,
        translationApiKey: 'sk-never-backup',
        aiReasoningEffort: 'high',
        downloadAheadChapters: 10,
        removeReadChaptersKeep: 5,
        autoDownloadNewChapters: true,
        openBookAfterImport: false,
        amoledBlack: true,
        swipeBetweenTabs: false,
        pullDownToSearch: false,
        notifyReadingReminders: true,
      );
      final encoded = configured.toJson();
      expect(encoded.containsKey('translationApiKey'), isFalse);
      final roundTrip = ReaderSettings.fromJson(encoded);
      expect(roundTrip.ttsAutoAdvance, isFalse);
      expect(roundTrip.ttsPlayAlongsideOtherAudio, isTrue);
      expect(roundTrip.ttsOpenPlayerOnListen, isTrue);
      expect(roundTrip.ttsTapToJump, isTrue);
      expect(roundTrip.ttsDimOtherParagraphs, isTrue);
      expect(roundTrip.ttsReadChapterTitles, isFalse);
      expect(roundTrip.aiReasoningEffort, 'high');
      expect(roundTrip.downloadAheadChapters, 10);
      expect(roundTrip.removeReadChaptersKeep, 5);
      expect(roundTrip.autoDownloadNewChapters, isTrue);
      expect(roundTrip.openBookAfterImport, isFalse);
      expect(roundTrip.amoledBlack, isTrue);
      expect(roundTrip.swipeBetweenTabs, isFalse);
      expect(roundTrip.pullDownToSearch, isFalse);
      expect(roundTrip.notifyReadingReminders, isTrue);
    });

    test('AppController keeps active tab pinned when visibleTabs changes size', () {
      final c = AppController(storage: StorageService(backend: InMemoryStorageBackend()));
      c.setTabIndex(3); // Settings in default 4-tab layout
      expect(c.settings.visibleTabs[c.currentTabIndex], AppTabId.settings);
      c.updateSettings(
        c.settings.copyWith(
          visibleTabs: const [
            AppTabId.library,
            AppTabId.discover,
            AppTabId.stats,
            AppTabId.notebook,
            AppTabId.vocab,
            AppTabId.settings,
          ],
        ),
      );
      expect(c.currentTabIndex, 5);
      expect(c.settings.visibleTabs[c.currentTabIndex], AppTabId.settings);
      c.updateSettings(
        c.settings.copyWith(
          visibleTabs: const [
            AppTabId.library,
            AppTabId.discover,
            AppTabId.stats,
            AppTabId.settings,
          ],
        ),
      );
      expect(c.currentTabIndex, 3);
      expect(c.settings.visibleTabs[c.currentTabIndex], AppTabId.settings);
      c.dispose();
    });

    test('Phase 10 settings round-trip and cultivation rank mapping', () {
      const configured = ReaderSettings(
        paragraphIndent: true,
        clockPosition: 'bottom',
        showBatteryInReader: true,
        swipeToChangeChapter: false,
        pinchToResizeText: false,
        twoFingerTapAction: 'listen',
        twoFingerSwipeAction: 'brightness',
        volumeKeysAction: 'pages',
        tapBarsCount: 2,
        holdSelectedTextAction: 'define',
        vocabTextScale: 1.25,
        rankDisplayStyle: RankDisplayStyle.cultivation,
      );
      final rt = ReaderSettings.fromJson(configured.toJson());
      expect(rt.paragraphIndent, isTrue);
      expect(rt.clockPosition, 'bottom');
      expect(rt.showBatteryInReader, isTrue);
      expect(rt.swipeToChangeChapter, isFalse);
      expect(rt.pinchToResizeText, isFalse);
      expect(rt.twoFingerTapAction, 'listen');
      expect(rt.twoFingerSwipeAction, 'brightness');
      expect(rt.volumeKeysAction, 'pages');
      expect(rt.tapBarsCount, 2);
      expect(rt.holdSelectedTextAction, 'define');
      expect(rt.vocabTextScale, 1.25);
      expect(rt.rankDisplayStyle, RankDisplayStyle.cultivation);

      final r1 = GamificationService.computeRank(0);
      final r9 = GamificationService.computeRank(120 * 80);
      expect(GamificationService.cultivationName(r1), isNotEmpty);
      expect(GamificationService.cultivationEmblem(r1), isNotEmpty);
      expect(
        GamificationService.cultivationName(r1),
        isNot(GamificationService.cultivationName(r9)),
      );
    });

    test('Phase 11 settings round-trip, 3x speed, toolbar buckets, and statuses', () {
      const configured = ReaderSettings(
        ttsRate: 3.0,
        ttsVoiceSource: 'online',
        ttsDeviceVoiceTier: 'natural',
        ttsSentencePauseCustom: true,
        ttsSentencePauseMs: 500,
        ttsParagraphPauseCustom: true,
        ttsFollowPosition: 'top',
        ambientEnabled: true,
        ambientMusicEnabled: true,
        ambientStartWithReader: true,
        ambientShuffleMusic: true,
        showHighlightColorsInToolbar: false,
        toolbarActionsPrimary: ['copy', 'listen'],
        toolbarActionsOverflow: ['dictionary'],
        toolbarActionsHidden: ['replace'],
        showCoverRibbons: false,
        keepCurrentReadInGrid: true,
        stackSeries: false,
        mergeDuplicateNovels: true,
      );
      final rt = ReaderSettings.fromJson(configured.toJson());
      expect(rt.ttsRate, 3.0);
      expect(rt.ttsVoiceSource, 'online');
      expect(rt.ttsDeviceVoiceTier, 'natural');
      expect(rt.ttsSentencePauseCustom, isTrue);
      expect(rt.ttsSentencePauseMs, 500);
      expect(rt.ttsParagraphPauseCustom, isTrue);
      expect(rt.ttsFollowPosition, 'top');
      expect(rt.ambientEnabled, isTrue);
      expect(rt.ambientMusicEnabled, isTrue);
      expect(rt.ambientStartWithReader, isTrue);
      expect(rt.ambientShuffleMusic, isTrue);
      expect(rt.showHighlightColorsInToolbar, isFalse);
      expect(rt.toolbarActionsPrimary, ['copy', 'listen']);
      expect(rt.toolbarActionsOverflow, ['dictionary']);
      expect(rt.toolbarActionsHidden, ['replace']);
      expect(rt.showCoverRibbons, isFalse);
      expect(rt.keepCurrentReadInGrid, isTrue);
      expect(rt.stackSeries, isFalse);
      expect(rt.mergeDuplicateNovels, isTrue);

      expect(ReadingStatus.values, contains(ReadingStatus.marinating));
      expect(ReadingStatus.values, contains(ReadingStatus.dropped));
    });

    test('Phase 12 settings round-trip and tapScrollFraction 1.0 bound', () {
      const configured = ReaderSettings(
        matchDeviceTheme: true,
        showChapterEndNote: false,
        showPageChapterLine: false,
        showPageNumber: false,
        chapterLengthMode: 'time',
        keepToolbarForScreenReader: false,
        infiniteScroll: false,
        tapZonesMode: 'both',
        tapScrollFraction: 1.0,
      );
      final rt = ReaderSettings.fromJson(configured.toJson());
      expect(rt.matchDeviceTheme, isTrue);
      expect(rt.showChapterEndNote, isFalse);
      expect(rt.showPageChapterLine, isFalse);
      expect(rt.showPageNumber, isFalse);
      expect(rt.chapterLengthMode, 'time');
      expect(rt.keepToolbarForScreenReader, isFalse);
      expect(rt.infiniteScroll, isFalse);
      expect(rt.tapZonesMode, 'both');
      expect(rt.tapScrollFraction, 1.0);
    });

    test('Phase 13 source hide/favorite toggle and browser novel import', () async {
      final c = AppController(
        storage: StorageService(backend: InMemoryStorageBackend()),
      );
      await c.init();
      final src = c.sources.first;
      expect(src.isHidden, isFalse);
      c.toggleSourceHidden(src.id);
      expect(c.sources.firstWhere((s) => s.id == src.id).isHidden, isTrue);

      final roundTrip = src.copyWith(isHidden: true).toJson();
      expect(roundTrip['isHidden'], isTrue);

      final addedFav = c.toggleOrAddFavoriteSource(
        url: 'https://example-fiction.org',
        name: 'Example Fiction',
      );
      expect(addedFav, isTrue);
      expect(c.isSourceFavoritedUrl('https://example-fiction.org'), isTrue);

      final beforeCount = c.activeNovels.length;
      c.addImportedNovel(
        Novel(
          id: 'browser-test-1',
          title: 'Clockwork Harbor',
          author: 'Test Author',
          synopsis: '',
          chapters: const [],
          sourceKind: SourceKind.webNovel,
          sourceFormat: 'WEB',
          addedAt: DateTime.now(),
        ),
      );
      expect(c.activeNovels.length, beforeCount + 1);
      c.dispose();
    });

    test('Phase 14 HtmlUtils entities, Royal Road/AO3/Generic TOC, anti-bot detection, and lazy chapter fetch', () async {
      expect(
        HtmlUtils.decodeEntities('Tom &amp; Jerry&#8217;s &#x201C;Tea&#x201D; &hellip;'),
        'Tom & Jerry\u2019s \u201CTea\u201D …',
      );
      expect(
        HtmlUtils.looksLikeChallengePage(
          403,
          '<html><title>Just a moment...</title><body>cf-browser-verification</body></html>',
        ),
        isTrue,
      );

      final rrIndexHtml = '''
      <html>
        <head>
          <meta property="og:image" content="https://img.example.org/cover.jpg" />
          <meta property="og:title" content="Starlight Foundry | Royal Road" />
        </head>
        <body>
          <nav><a href="/login">Sign in</a><a href="/home">Home</a></nav>
          <h1 class="font-white">Starlight Foundry</h1>
          <a href="/profile/42">A. Lindqvist</a>
          <div class="description"><p>A blacksmith repairs broken lighthouses in orbit.</p></div>
          <a class="fiction-tag" href="/fictions/search?tags=sci_fi">Sci-Fi</a>
          <a class="fiction-tag" href="/fictions/search?tags=adventure">Adventure</a>
          <table id="chapters">
            <tbody>
              <tr><td><a href="/fiction/100/starlight/chapter/1001/ch-1">Chapter 1: Cold Weld</a></td></tr>
              <tr><td><a href="/fiction/100/starlight/chapter/1002/ch-2">Chapter 2: Harbor Spark</a></td></tr>
            </tbody>
          </table>
          <footer><p>Site footer noise</p></footer>
        </body>
      </html>''';

      final rrChapterHtml = '''
      <html><body>
        <nav><p>Ignore nav text</p></nav>
        <div class="chapter-inner">
          <p>Sparks danced across the docking ring.</p>
          <p>&ldquo;Hold the tether,&rdquo; Mara called&#8212;calm as glass.</p>
        </div>
        <footer><p>Previous Chapter</p></footer>
      </body></html>''';

      final ao3Html = '''
      <html><body>
        <h2 class="title heading">Paper Lanterns</h2>
        <a rel="author" href="/users/kai">Kai</a>
        <div class="summary"><blockquote class="userstuff"><p>Quiet letters across seasons.</p></blockquote></div>
        <a class="tag" href="/tags/mystery">Mystery</a>
        <select id="selected_id">
          <option value="11">1. Rain on Cedar</option>
          <option value="12">2. Late Postmark</option>
        </select>
      </body></html>''';

      final genericReversedHtml = '''
      <html>
        <head>
          <meta property="og:title" content="Glass Meridian" />
          <meta name="author" content="N. Okafor" />
          <meta property="og:image" content="/assets/cover.png" />
          <meta property="og:description" content="Cartographers mapping shifting islands at dawn." />
        </head>
        <body>
          <nav><a href="/login">Login</a><a href="/about">About</a></nav>
          <div class="chapter-list">
            <a href="/novel/glass/chapter-3">Chapter 3: Salt Bell</a>
            <a href="/novel/glass/chapter-2">Chapter 2: Reef Line</a>
            <a href="/novel/glass/chapter-1">Chapter 1: Brass Map</a>
          </div>
        </body>
      </html>''';

      var rrChaptersServed = 2;
      final mockClient = MockClient((req) async {
        final u = req.url.toString();
        if (u.contains('royalroad.com/fiction/100/starlight/chapter/1001')) {
          return http.Response(
            rrChapterHtml,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (u.contains('royalroad.com/fiction/100')) {
          final extraRow = rrChaptersServed >= 3
              ? '<tr><td><a href="/fiction/100/starlight/chapter/1003/ch-3">Chapter 3: Solar Tide</a></td></tr>'
              : '';
          return http.Response(
            rrIndexHtml.replaceFirst('</tbody>', '$extraRow</tbody>'),
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (u.contains('archiveofourown.org/works/55')) {
          return http.Response(
            ao3Html,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (u.contains('example-novel.org/glass')) {
          return http.Response(
            genericReversedHtml,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (u.contains('blocked.example.org')) {
          return http.Response(
            '<html><title>Just a moment...</title><body>Checking your browser before accessing</body></html>',
            403,
            headers: {'content-type': 'text/html'},
          );
        }
        return http.Response('Not found', 404);
      });

      final importer = WebNovelImporter(client: mockClient);

      // Royal Road metadata + TOC + on-demand chapter fetch + real update refresh.
      final c = AppController(
        storage: StorageService(backend: InMemoryStorageBackend()),
        webImporter: importer,
      );
      await c.init();
      final rrRes = await c.importWebNovelUrl('https://www.royalroad.com/fiction/100/starlight');
      expect(rrRes.novel.title, 'Starlight Foundry');
      expect(rrRes.novel.author, 'A. Lindqvist');
      expect(rrRes.novel.coverUrl, 'https://img.example.org/cover.jpg');
      expect(rrRes.novel.tags, contains('Sci-Fi'));
      expect(rrRes.novel.chapters.length, 2);
      expect(rrRes.novel.chapters.first.isDownloaded, isFalse);

      final fetchedCh = await c.fetchChapterIfNeeded(rrRes.novel.id, 0);
      expect(fetchedCh.isDownloaded, isTrue);
      expect(fetchedCh.paragraphs.length, 2);
      expect(fetchedCh.paragraphs[1], '“Hold the tether,” Mara called—calm as glass.');

      // Mark completed, then refresh real source with a 3rd chapter.
      c.updateNovel(c.novelById(rrRes.novel.id)!.copyWith(status: ReadingStatus.completed));
      rrChaptersServed = 3;
      final refresh = await c.refreshNovelFromSource(rrRes.novel.id);
      expect(refresh.added, 1);
      expect(c.novelById(rrRes.novel.id)!.chapters.length, 3);
      expect(c.novelById(rrRes.novel.id)!.status, ReadingStatus.completed);

      // AO3 work dropdown TOC.
      final ao3Res = await importer.importFromUrl('https://archiveofourown.org/works/55');
      expect(ao3Res.novel.title, 'Paper Lanterns');
      expect(ao3Res.novel.author, 'Kai');
      expect(ao3Res.novel.chapters.length, 2);
      expect(
        ao3Res.novel.chapters.first.sourceUrl,
        'https://archiveofourown.org/works/55/chapters/11?view_adult=true',
      );

      // Generic TOC auto-sorts newest-first → Ch 1..3 and resolves relative coverUrl.
      final genRes = await importer.importFromUrl('https://example-novel.org/glass');
      expect(genRes.novel.title, 'Glass Meridian');
      expect(genRes.novel.author, 'N. Okafor');
      expect(genRes.novel.coverUrl, 'https://example-novel.org/assets/cover.png');
      expect(genRes.novel.chapters.length, 3);
      expect(genRes.novel.chapters.first.title, 'Chapter 1: Brass Map');
      expect(genRes.novel.chapters.last.title, 'Chapter 3: Salt Bell');

      // Anti-bot challenge page fails cleanly without importing junk.
      expect(
        () => importer.importFromUrl('https://blocked.example.org/story'),
        throwsA(isA<ImportException>()),
      );
      c.dispose();
    });

    test('Phase 15 fresh install starts empty and upgrade purges only bundled sample books', () async {
      // Fresh install has zero novels/annotations while keeping Discover sources.
      final fresh = AppController(
        storage: StorageService(backend: InMemoryStorageBackend()),
      );
      await fresh.init();
      expect(fresh.activeNovels, isEmpty);
      expect(fresh.highlights, isEmpty);
      expect(fresh.bookmarks, isEmpty);
      expect(fresh.termRules, isEmpty);
      expect(fresh.glossary, isEmpty);
      expect(fresh.vocab, isEmpty);
      expect(fresh.sources, isNotEmpty);
      expect(fresh.activity.daily, isEmpty);
      fresh.dispose();

      // Upgrade from v1.0–v1.2 state strips bundled samples but keeps user titles.
      final userNovel = Novel(
        id: 'user-custom-1',
        title: 'My Own Book',
        author: 'User Author',
        synopsis: '',
        chapters: const [],
        sourceKind: SourceKind.importedBook,
        sourceFormat: 'EPUB',
        addedAt: DateTime.now(),
      );
      final userHighlight = Highlight(
        id: 'user-hl-1',
        novelId: 'user-custom-1',
        chapterIndex: 0,
        paragraphIndex: 0,
        quote: 'Keep this quote.',
        color: HighlightColor.amber,
        createdAt: DateTime.now(),
      );
      final legacyBackup = AppBackup(
        exportedAt: DateTime.now(),
        scope: BackupScope.full,
        novels: [...SampleData.novels(), userNovel],
        categories: SampleData.categories(),
        highlights: [...SampleData.highlights(), userHighlight],
        bookmarks: SampleData.bookmarks(),
        termRules: SampleData.termRules(),
        glossary: SampleData.glossary(),
        vocab: SampleData.vocab(),
        sources: SampleData.sources(),
        activity: SampleData.activity(),
      );
      final backend = InMemoryStorageBackend();
      await StorageService(backend: backend).saveState(legacyBackup.toJson());

      final upgraded = AppController(storage: StorageService(backend: backend));
      await upgraded.init();
      expect(upgraded.activeNovels.map((n) => n.id).toList(), ['user-custom-1']);
      expect(upgraded.highlights.map((h) => h.id).toList(), ['user-hl-1']);
      expect(upgraded.bookmarks, isEmpty);
      expect(upgraded.termRules, isEmpty);
      expect(upgraded.glossary, isEmpty);
      expect(upgraded.vocab, isEmpty);
      expect(upgraded.activity.novelSeconds, isEmpty);
      expect(upgraded.sources, isNotEmpty);
      upgraded.dispose();
    });

    test('Phase 16 real multi-source search APIs, site search URLs, Kakuyomu __NEXT_DATA__, and Gutenberg/SE EPUB adapters', () async {
      // Search URL builder covers popular & custom sources.
      final rrSrc = const SourceDirectoryItem(
        id: 'rr',
        name: 'Royal Road',
        domain: 'royalroad.com',
        baseUrl: 'https://www.royalroad.com',
        badgeColorValue: 0xFF000000,
        iconLetter: 'R',
      );
      expect(
        NovelSearchService.buildSourceSearchUrl(rrSrc, 'star foundry'),
        'https://www.royalroad.com/fictions/search?title=star+foundry',
      );
      final customSrc = const SourceDirectoryItem(
        id: 'c',
        name: 'My Blog',
        domain: 'myblog.example',
        baseUrl: 'https://myblog.example',
        badgeColorValue: 0xFF000000,
        iconLetter: 'M',
        isCustom: true,
      );
      expect(
        NovelSearchService.buildSourceSearchUrl(customSrc, 'lantern'),
        'https://myblog.example/?s=lantern',
      );

      final epubBytes = _buildSyntheticEpub();
      final seHtml = '''
      <html><head>
        <meta property="og:title" content="Alice" />
        <meta property="og:image" content="/images/cover.jpg" />
      </head><body>
        <a href="/ebooks/lewis-carroll/alice/downloads/alice.kepub.epub">kepub</a>
        <a href="/ebooks/lewis-carroll/alice/downloads/alice.epub">epub</a>
      </body></html>''';
      final seSearchHtml = '''
      <ul><li typeof="schema:Book">
        <a href="/ebooks/lewis-carroll/alice"><img src="/covers/alice.jpg"/></a>
        <p><span property="schema:name">Alice in Wonderland</span></p>
        <p property="schema:author"><span property="schema:name">Lewis Carroll</span></p>
      </li></ul>''';
      final kakuHtml = '''
      <html><body>
        <script id="__NEXT_DATA__" type="application/json">${jsonEncode({
          'props': {
            'pageProps': {
              '__APOLLO_STATE__': {
                'Work:99': {
                  'title': 'Harbor Star',
                  'introduction': 'A voyage across islands.',
                  'author': {'__ref': 'UserAccount:7'},
                },
                'UserAccount:7': {'activityName': 'K. Sato'},
                'Episode:1': {'id': '1', 'title': 'Ep 1: First Sail'},
                'Episode:2': {'id': '2', 'title': 'Ep 2: Blue Reef'},
              },
            },
          },
        })}</script>
      </body></html>''';

      final mockClient = MockClient((req) async {
        final u = req.url.toString();
        if (u.startsWith('https://gutendex.com/books/')) {
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'id': 11,
                  'title': 'Alice\'s Adventures in Wonderland',
                  'authors': [
                    {'name': 'Carroll, Lewis'},
                  ],
                  'formats': {
                    'application/epub+zip':
                        'https://www.gutenberg.org/ebooks/11.epub3.images',
                    'image/jpeg':
                        'https://www.gutenberg.org/cache/epub/11/pg11.cover.medium.jpg',
                  },
                  'languages': ['en'],
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (u.startsWith('https://api.syosetu.com/novelapi/api/')) {
          return http.Response(
            jsonEncode([
              {'allcount': 1},
              {
                'ncode': 'N1234AB',
                'title': 'Starlight Harbor',
                'writer': 'M. Tanaka',
                'story': 'Quiet coastal tale.',
                'general_all_no': 42,
              },
            ]),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (u == 'https://standardebooks.org/ebooks?query=alice') {
          return http.Response(
            seSearchHtml,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (u == 'https://kakuyomu.jp/search?q=alice') {
          return http.Response(
            '<a href="/works/99">Harbor Star</a>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (u == 'https://www.gutenberg.org/ebooks/11.epub3.images') {
          return http.Response.bytes(epubBytes, 200);
        }
        if (u == 'https://standardebooks.org/ebooks/lewis-carroll/alice') {
          return http.Response(
            seHtml,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (u == 'https://standardebooks.org/ebooks/lewis-carroll/alice/downloads/alice.epub') {
          return http.Response.bytes(epubBytes, 200);
        }
        if (u == 'https://kakuyomu.jp/works/99') {
          return http.Response(
            kakuHtml,
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        return http.Response('Not found', 404);
      });

      final search = NovelSearchService(client: mockClient);
      final searchRes = await search.searchAll('alice');
      expect(searchRes.results.length, 4);
      expect(searchRes.sourceErrors, isEmpty);
      expect(
        searchRes.results.any(
          (r) =>
              r.sourceName == 'Project Gutenberg' &&
              r.epubUrl == 'https://www.gutenberg.org/ebooks/11.epub3.images',
        ),
        isTrue,
      );
      expect(
        searchRes.results.any(
          (r) =>
              r.sourceName == 'Syosetu' &&
              r.pageUrl == 'https://ncode.syosetu.com/n1234ab/' &&
              r.chapterCount == 42,
        ),
        isTrue,
      );
      expect(
        searchRes.results.any(
          (r) =>
              r.sourceName == 'Standard Ebooks' &&
              r.title == 'Alice in Wonderland',
        ),
        isTrue,
      );
      expect(
        searchRes.results.any(
          (r) => r.sourceName == 'Kakuyomu' && r.title == 'Harbor Star',
        ),
        isTrue,
      );

      final importer = WebNovelImporter(client: mockClient);
      final pg = await importer.importFromUrl('https://www.gutenberg.org/ebooks/11');
      expect(pg.novel.sourceName, 'Project Gutenberg');
      expect(pg.novel.sourceFormat, 'EPUB');
      expect(pg.novel.chapters, isNotEmpty);

      final se = await importer
          .importFromUrl('https://standardebooks.org/ebooks/lewis-carroll/alice');
      expect(se.novel.sourceName, 'Standard Ebooks');
      expect(se.novel.sourceFormat, 'EPUB');
      expect(se.novel.coverUrl, 'https://standardebooks.org/images/cover.jpg');

      final kaku = await importer.importFromUrl('https://kakuyomu.jp/works/99');
      expect(kaku.novel.title, 'Harbor Star');
      expect(kaku.novel.author, 'K. Sato');
      expect(kaku.novel.chapters.length, 2);
      expect(kaku.novel.chapters.first.title, 'Ep 1: First Sail');
    });
  });

  group('Phase 17: Chapter prose extraction & rendered HTML save', () {
    test('extracts prose from #chr-content, .cha-words, and unknown containers via Readability scoring', () {
      final importer = WebNovelImporter();

      const chrHtml = '''
        <html><body>
          <div class="nav"><a href="/prev">Prev</a><a href="/next">Next</a></div>
          <div id="chr-content">
            <p>The harbor fog parted slowly as the brass bell echoed across the quiet pier.</p>
            <p>Lina adjusted her lantern and checked the tide marks etched into the seawall.</p>
          </div>
          <div class="comments"><p>First comment on this chapter!</p></div>
        </body></html>
      ''';
      final chrParas = importer.parseChapterHtml(
        chrHtml,
        Uri.parse('https://example-novels.org/book/ch-1'),
      );
      expect(chrParas.length, 2);
      expect(chrParas.first, contains('harbor fog parted'));

      const chaHtml = '''
        <html><body>
          <div class="cha-words">
            <p>Three delicate rings turned inside the cedar box without a single gear clicking.</p>
            <p>"Keep the lamp steady," whispered the apprentice from the doorway.</p>
          </div>
        </body></html>
      ''';
      final chaParas = importer.parseChapterHtml(
        chaHtml,
        Uri.parse('https://example-novels.org/book/ch-2'),
      );
      expect(chaParas.length, 2);
      expect(chaParas.first, contains('Three delicate rings'));

      // Unknown site wrapper class: link-heavy nav and comment blocks must lose to prose block.
      const unknownHtml = '''
        <html><body>
          <div class="link-cloud">
            <a href="/1">Chapter 1 link text that is fairly long to mimic navigation spam</a>
            <a href="/2">Chapter 2 link text that is fairly long to mimic navigation spam</a>
            <a href="/3">Chapter 3 link text that is fairly long to mimic navigation spam</a>
            <a href="/4">Chapter 4 link text that is fairly long to mimic navigation spam</a>
          </div>
          <div class="custom-reader-shell-x9">
            <p>Beyond the basalt arch lay a terraced orchard warmed by copper steam pipes, humming softly in the winter rain.</p>
            <p>Rows of glass panes trapped the scent of bitter oranges while lanterns swung gently above the narrow stone walkway.</p>
            <p>The caretaker paused beside the old valve wheel, listening carefully to the steady heartbeat of the hillside boiler.</p>
          </div>
          <div class="comment-section">
            <p>Great chapter, thanks for updating so quickly this week, can't wait for the next installment!</p>
            <p>Totally agree with you, the atmosphere in the orchard scene felt really vivid and peaceful.</p>
          </div>
        </body></html>
      ''';
      final unknownParas = importer.parseChapterHtml(
        unknownHtml,
        Uri.parse('https://unknown-fiction.example/read/42'),
      );
      expect(unknownParas.length, 3);
      expect(unknownParas.first, contains('terraced orchard'));
      expect(unknownParas.join(' '), isNot(contains('navigation spam')));
      expect(unknownParas.join(' '), isNot(contains('thanks for updating')));

      // Dedicated adapter fallback: if royalroad.com HTML lacks expected selector, generic scorer rescues it.
      final rrFallback = importer.parseChapterHtml(
        unknownHtml,
        Uri.parse('https://www.royalroad.com/fiction/1/x/chapter/2/y'),
      );
      expect(rrFallback.length, 3);
      expect(rrFallback.first, contains('terraced orchard'));
    });

    test('AppController.saveRenderedChapterHtml persists extracted text and ignores empty pages', () async {
      final controller = AppController(
        storage: StorageService(backend: InMemoryStorageBackend()),
      );
      await controller.init();
      controller.addImportedNovel(
        Novel(
          id: 'online-novel-1',
          title: 'Online Test Book',
          author: 'Author',
          synopsis: 'Synopsis',
          sourceKind: SourceKind.webNovel,
          sourceUrl: 'https://example-novels.org/book',
          chapters: const [
            Chapter(
              id: 'c0',
              index: 0,
              title: 'Chapter 1',
              paragraphs: [],
              sourceUrl: 'https://example-novels.org/book/ch-1',
              isDownloaded: false,
            ),
          ],
        ),
      );

      final empty = controller.saveRenderedChapterHtml(
        'online-novel-1',
        0,
        '<html><body><nav><a href="/">Home</a></nav></body></html>',
      );
      expect(empty, isNull);

      final saved = controller.saveRenderedChapterHtml(
        'online-novel-1',
        0,
        '''<html><body><div id="chr-content">
          <p>Morning light spilled across the archive desk, illuminating rows of brass astrolabes and damp sea charts.</p>
          <p>Every needle pointed southwest toward the forgotten lighthouse beyond the reef.</p>
        </div></body></html>''',
      );
      expect(saved, isNotNull);
      expect(saved!.isDownloaded, isTrue);
      expect(saved.paragraphs.length, 2);
      expect(
        controller.novelById('online-novel-1')!.chapters.first.paragraphs.first,
        contains('Morning light spilled'),
      );
    });
  });

  group('Phase 18 (v1.4.0): Reader UI settings, textures, & chapter translation', () {
    test('ReaderSettings persists v1.4.0 fields and defaults cleanly on legacy JSON', () {
      const configured = ReaderSettings(
        themePreset: ReaderThemePreset.voidDark,
        fontOption: ReaderFontOption.lora,
        readerBackgroundTexture: 'parchment',
        pageEffect: 'fade',
        vibrateOnPageTurn: true,
        autoTranslateChapters: true,
        translationInstructions: 'Keep honorifics intact.',
        translationMode: 'polish',
      );
      final roundTrip = ReaderSettings.fromJson(configured.toJson());
      expect(roundTrip.themePreset, ReaderThemePreset.voidDark);
      expect(roundTrip.fontOption, ReaderFontOption.lora);
      expect(roundTrip.readerBackgroundTexture, 'parchment');
      expect(roundTrip.pageEffect, 'fade');
      expect(roundTrip.vibrateOnPageTurn, isTrue);
      expect(roundTrip.autoTranslateChapters, isTrue);
      expect(roundTrip.translationInstructions, 'Keep honorifics intact.');
      expect(roundTrip.translationMode, 'polish');

      final legacy = ReaderSettings.fromJson(const {});
      expect(legacy.readerBackgroundTexture, 'none');
      expect(legacy.pageEffect, 'slide');
      expect(legacy.vibrateOnPageTurn, isFalse);
      expect(legacy.autoTranslateChapters, isFalse);
      expect(legacy.translationInstructions, isEmpty);
      expect(legacy.translationMode, 'translate');
    });

    test('TranslationService summarizes offline and AppController.translateChapter saves all paragraphs', () async {
      final controller = AppController(
        storage: StorageService(backend: InMemoryStorageBackend()),
      );
      await controller.init();
      controller.addImportedNovel(
        const Novel(
          id: 'tr-novel-1',
          title: 'Starlight Harbor',
          author: 'Author',
          synopsis: 'Synopsis',
          sourceKind: SourceKind.importedBook,
          chapters: [
            Chapter(
              id: 'tr-ch-0',
              index: 0,
              title: 'Chapter 1: Departure',
              paragraphs: [
                'Lina carried the Qi compass aboard the morning ferry.',
                'The fog lifted to reveal three brass arches rising from the sea.',
                'At sunset they finally anchored beneath the quiet lantern tower.',
              ],
            ),
          ],
        ),
      );
      controller.addGlossaryEntry(
        const GlossaryEntry(
          id: 'g1',
          novelId: 'tr-novel-1',
          sourceTerm: 'Qi',
          targetTerm: 'Spirit Energy',
          isManual: true,
          locked: true,
        ),
      );

      final count = await controller.translateChapter(
        novelId: 'tr-novel-1',
        chapterIndex: 0,
        offlineOnly: true,
        targetLanguage: 'Spanish',
      );
      expect(count, 3);
      final ch = controller.novelById('tr-novel-1')!.chapters.first;
      expect(ch.translatedParagraphs[0], contains('Spirit Energy'));
      expect(ch.translatedParagraphs[0], contains('Spanish'));

      final summary = await controller.summarizeChapter(
        novelId: 'tr-novel-1',
        chapterIndex: 0,
        offlineOnly: true,
      );
      expect(summary, contains('Chapter 1: Departure'));
      expect(summary, contains('Opening:'));
      expect(summary, contains('Ending:'));
    });

    test('Void theme resolves cleanly and contrast helper flips foreground for mismatched textures', () {
      final voidPalette = ReaderThemePalette.resolve(
        const ReaderSettings(themePreset: ReaderThemePreset.voidDark),
      );
      expect(voidPalette.isDark, isTrue);

      final lightSepia = ReaderThemePalette.resolve(
        const ReaderSettings(themePreset: ReaderThemePreset.sepia),
      );
      expect(lightSepia.isDark, isFalse);

      // Dark texture over light theme must auto-switch to dark canvas / light text.
      final autoDark = resolveReaderCanvasPalette(lightSepia, 'dusk');
      expect(autoDark.isDark, isTrue);

      // Light texture over dark theme must auto-switch to light canvas / dark text.
      final autoLight = resolveReaderCanvasPalette(voidPalette, 'linen');
      expect(autoLight.isDark, isFalse);
    });
  });

  group('Phase 19 Play Store parity features', () {
    test('StorageService auto-migrates legacy single-key state, shards per novel, GCs orphans, and clears cleanly', () async {
      final backend = InMemoryStorageBackend();
      final legacyPayload = {
        'novels': [
          {'id': 'n1', 'title': 'Book One', 'chapters': <dynamic>[]},
          {'id': 'n2', 'title': 'Book Two', 'chapters': <dynamic>[]},
        ],
        'settings': <String, dynamic>{},
      };
      await backend.writeString(
        StorageService.legacyStateKey,
        jsonEncode(legacyPayload),
      );

      final storage = StorageService(backend: backend);
      final loaded = await storage.loadState();
      expect(loaded, isNotNull);
      expect((loaded!['novels'] as List).length, 2);
      // Legacy key removed after migration into meta + per-novel shards.
      expect(await backend.readString(StorageService.legacyStateKey), isNull);
      expect(await backend.readString(StorageService.metaKey), isNotNull);
      expect(await backend.readString('novelreader_r_novel_n1'), isNotNull);
      expect(await backend.readString('novelreader_r_novel_n2'), isNotNull);

      // Saving without n2 garbage-collects n2 shard.
      await storage.saveState({
        'novels': [
          {'id': 'n1', 'title': 'Book One Updated', 'chapters': <dynamic>[]},
        ],
      });
      expect(await backend.readString('novelreader_r_novel_n2'), isNull);
      final reloaded = await storage.loadState();
      expect((reloaded!['novels'] as List).single['title'], 'Book One Updated');

      await storage.clearAll();
      expect(await backend.readString(StorageService.metaKey), isNull);
      expect(await backend.readString('novelreader_r_novel_n1'), isNull);
    });

    test('EncryptedSyncService round-trips AES-256-GCM bundles, rejects wrong passphrase, enforces HTTPS, and syncs via PUT/GET', () async {
      final stored = <String, String>{};
      final mockClient = MockClient((req) async {
        if (req.method == 'PUT') {
          stored[req.url.toString()] = req.body;
          return http.Response('', 204);
        }
        if (req.method == 'GET') {
          final body = stored[req.url.toString()];
          if (body == null) return http.Response('Missing', 404);
          return http.Response(body, 200);
        }
        return http.Response('Unsupported', 405);
      });

      final service = EncryptedSyncService(client: mockClient, iterations: 1000);
      final backup = AppBackup(
        schemaVersion: 1,
        exportedAt: DateTime.utc(2027, 1, 1),
        scope: BackupScope.full,
        novels: [
          Novel(
            id: 'sync-n1',
            title: 'Encrypted Chronicle',
            author: 'Tester',
            synopsis: 'Secret plot.',
            chapters: const [],
            sourceKind: SourceKind.importedBook,
            sourceFormat: 'EPUB',
            addedAt: DateTime.utc(2027, 1, 1),
          ),
        ],
      );

      final envelope = await service.encryptBackup(backup, 'hunter2-secret');
      expect(envelope, contains(EncryptedSyncService.envelopeFormat));
      expect(envelope, isNot(contains('Encrypted Chronicle')));

      final decrypted = await service.decryptBackup(envelope, 'hunter2-secret');
      expect(decrypted.novels.single.title, 'Encrypted Chronicle');

      await expectLater(
        service.decryptBackup(envelope, 'wrong-passphrase'),
        throwsA(isA<StateError>()),
      );

      await expectLater(
        service.pushToEndpoint(
          endpoint: Uri.parse('http://example.com/sync.json'),
          passphrase: 'hunter2-secret',
          backup: backup,
        ),
        throwsA(isA<StateError>()),
      );

      final localEndpoint = Uri.parse('http://localhost:8080/novelreader.json');
      await service.pushToEndpoint(
        endpoint: localEndpoint,
        passphrase: 'hunter2-secret',
        backup: backup,
      );
      final pulledLocal = await service.pullFromEndpoint(
        endpoint: localEndpoint,
        passphrase: 'hunter2-secret',
      );
      expect(pulledLocal.novels.single.id, 'sync-n1');

      final httpsEndpoint = Uri.parse('https://sync.example.org/backup.json');
      await service.pushToEndpoint(
        endpoint: httpsEndpoint,
        passphrase: 'hunter2-secret',
        backup: backup,
      );
      final pulled = await service.pullFromEndpoint(
        endpoint: httpsEndpoint,
        passphrase: 'hunter2-secret',
      );
      expect(pulled.novels.single.title, 'Encrypted Chronicle');
    });

    test('Daily rewards escalate free XP once per day and device:: voices display properly', () async {
      final controller = AppController(
        storage: StorageService(backend: InMemoryStorageBackend()),
      );
      await controller.init();

      expect(controller.isDailyRewardClaimedToday, isFalse);
      expect(controller.nextDailyRewardDay, 1);
      final baseXp = GamificationService.computeXp(controller.activity);

      final first = controller.claimDailyReward();
      expect(first, 20);
      expect(controller.isDailyRewardClaimedToday, isTrue);
      expect(controller.isLampLitToday, isTrue);
      expect(GamificationService.computeXp(controller.activity), baseXp + 20);

      // Second claim on the same day awards 0 XP.
      expect(controller.claimDailyReward(), 0);
      expect(GamificationService.computeXp(controller.activity), baseXp + 20);

      // Escalating schedule helper matches Day 1..7.
      expect(GamificationService.rewardXpForDay(1), 20);
      expect(GamificationService.rewardXpForDay(7), 150);
      expect(GamificationService.rewardXpForDay(8), 20);

      // Device voice selection surfaces real name and locale.
      controller.updateSettings(
        controller.settings.copyWith(selectedVoiceId: 'device::Aria Natural::en-US'),
      );
      final activeVoice = controller.currentVoiceForCurrentParagraph();
      expect(activeVoice.name, 'Aria Natural');
      expect(activeVoice.languageLabel, 'en-US');
      controller.dispose();
    });

    test('downloadChaptersBatch(all: true) downloads >25 chapters and supports cancellation', () async {
      final mockClient = MockClient((req) async {
        final slug = req.url.pathSegments.last;
        return http.Response(
          '<html><body><div class="chapter-inner"><p>Paragraph for $slug.</p></div></body></html>',
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      });

      final controller = AppController(
        storage: StorageService(backend: InMemoryStorageBackend()),
        webImporter: WebNovelImporter(client: mockClient),
      );
      await controller.init();

      final chapters = List<Chapter>.generate(
        28,
        (i) => Chapter(
          id: 'ch-$i',
          index: i,
          title: 'Chapter ${i + 1}',
          paragraphs: const [],
          sourceUrl: 'https://www.royalroad.com/fiction/999/test/chapter/${i + 1}/c${i + 1}',
          isDownloaded: false,
        ),
      );
      controller.addImportedNovel(
        Novel(
          id: 'batch-novel',
          title: 'Long Serial',
          author: 'Serial Author',
          synopsis: '',
          chapters: chapters,
          sourceKind: SourceKind.webNovel,
          sourceFormat: 'WEB',
          addedAt: DateTime.utc(2027, 1, 1),
        ),
      );

      // First test cancellation stops cleanly after 2 chapters.
      final cancelRes = await controller.downloadChaptersBatch(
        'batch-novel',
        all: true,
        onProgress: (done, total) {
          if (done == 2) controller.cancelBatchDownload();
        },
      );
      expect(cancelRes.downloaded, 2);
      expect(cancelRes.cancelled, isTrue);

      // Then finish downloading all remaining 26 chapters (> old 25 cap).
      final fullRes = await controller.downloadChaptersBatch(
        'batch-novel',
        all: true,
      );
      expect(fullRes.downloaded, 26);
      expect(fullRes.failed, 0);
      expect(fullRes.cancelled, isFalse);
      final updated = controller.novelById('batch-novel')!;
      expect(updated.chapters.every((c) => c.isDownloaded && c.paragraphs.isNotEmpty), isTrue);
      controller.dispose();
    });

    test('browseGutendex filters by language and query and returns popular classics with EPUB URLs', () async {
      Uri? captured;
      final mockClient = MockClient((req) async {
        captured = req.url;
        return http.Response(
          jsonEncode({
            'results': [
              {
                'id': 1342,
                'title': 'Pride and Prejudice',
                'authors': [
                  {'name': 'Austen, Jane'}
                ],
                'languages': ['en'],
                'formats': {
                  'application/epub+zip': 'https://www.gutenberg.org/ebooks/1342.epub.images',
                  'image/jpeg': 'https://www.gutenberg.org/cache/epub/1342/pg1342.cover.medium.jpg',
                },
                'summaries': ['Classic romance in Regency England.'],
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = NovelSearchService(client: mockClient);
      final items = await service.browseGutendex(language: 'en', query: 'Pride');
      expect(captured?.host, 'gutendex.com');
      expect(captured?.queryParameters['languages'], 'en');
      expect(captured?.queryParameters['search'], 'Pride');
      expect(items.single.title, 'Pride and Prejudice');
      expect(items.single.epubUrl, contains('1342.epub'));
      expect(items.single.coverUrl, contains('cover.medium.jpg'));
    });

    test('FreeCatalogService parses LibriVox audiobooks and Pepper&Carrot episodes per API spec', () async {
      final mockClient = MockClient((req) async {
        if (req.url.host == 'archive.org') {
          return http.Response(
            jsonEncode({
              'response': {
                'docs': [
                  {
                    'identifier': 'art_of_war_librivox',
                    'title': 'The Art of War',
                    'creator': ['Sun Tzu'],
                    'language': 'English',
                    'runtime': '01:12:45',
                    'description': '<p>Ancient treatise on strategy.</p>',
                  },
                ],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (req.url.host == 'www.peppercarrot.com') {
          return http.Response(
            jsonEncode([
              {
                'name': 'ep01_Potion-of-Flight',
                'total_pages': 6,
                'translated_languages': ['en', 'fr'],
              },
              {
                'name': 'ep39_The-Tavern',
                'total_pages': 8,
                'translated_languages': ['en', 'ca', 'cn'],
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not found', 404);
      });

      final catalog = FreeCatalogService(client: mockClient);
      expect(FreeCatalogService.formatRuntime('01:12:45'), '1h 12m');
      expect(FreeCatalogService.formatRuntime('42:10'), '42m');

      final books = await catalog.browseLibriVox(query: 'Art of War', language: 'English');
      expect(books.single.identifier, 'art_of_war_librivox');
      expect(books.single.author, 'Sun Tzu');
      expect(books.single.runtimeLabel, '1h 12m');
      expect(books.single.synopsis, 'Ancient treatise on strategy.');
      expect(books.single.coverUrl, 'https://archive.org/services/img/art_of_war_librivox');

      final episodes = await catalog.fetchPepperCarrotEpisodes();
      // Sorted newest-first.
      expect(episodes.first.number, 39);
      expect(episodes.first.title, 'The Tavern');
      expect(
        episodes.first.coverUrl('en'),
        'https://www.peppercarrot.com/0_sources/ep39_The-Tavern/low-res/en_Pepper-and-Carrot_by-David-Revoy_E39.jpg',
      );
      expect(episodes.first.pageUrls('en').length, 9);
      expect(
        episodes.last.pageUrls('en').first,
        'https://www.peppercarrot.com/0_sources/ep01_Potion-of-Flight/low-res/en_Pepper-and-Carrot_by-David-Revoy_E01P00.jpg',
      );
    });
  });

  group('Phase 22: Scraper bug fixes & FanFicFare-compatible adapters', () {
    test('HtmlUtils extracts deeply nested divs, keeps inline punctuation, and ignores script tags containing </div>', () {
      const html = '''
      <div class="chapter-inner">
        <script>const x = "</div><div>fake";</script>
        <div class="outer-wrap">
          <div class="inner-wrap">
            <p>She whispered, <em>hello</em>, and stepped inside.</p>
            <p>A second paragraph survived nested divs.</p>
            <div>Text with<br><br>double break inside div.</div>
          </div>
        </div>
      </div>''';
      final frag = HtmlUtils.extractElementInnerHtml(
        html,
        RegExp(r'''<div[^>]+class=["']chapter-inner["'][^>]*>'''),
      )!;
      final paras = HtmlUtils.extractReadableParagraphs(frag);
      expect(paras, [
        'She whispered, hello, and stepped inside.',
        'A second paragraph survived nested divs.',
        'Text with',
        'double break inside div.',
      ]);
    });

    test('OtwArchiveAdapter preserves clone host and skips author notes to extract role=article chapter text', () {
      final importer = WebNovelImporter();
      const indexHtml = '''
      <html><body>
        <h2 class="title heading">Orbital Post</h2>
        <a rel="author" href="/users/dev">Dev</a>
        <select id="selected_id">
          <option value="101">1. Launch</option>
          <option value="102">2. Transit</option>
        </select>
      </body></html>''';
      final res = importer.parseHtmlEntry(
        indexHtml,
        Uri.parse('https://squidgeworld.org/collections/scifi/works/55'),
      );
      expect(res.novel.sourceName, 'SquidgeWorld');
      expect(
        res.novel.chapters.first.sourceUrl,
        'https://squidgeworld.org/works/55/chapters/101?view_adult=true',
      );

      const chapterHtml = '''
      <div id="chapters">
        <div class="notes module"><blockquote class="userstuff"><p>Author note noise.</p></blockquote></div>
        <div class="userstuff module" role="article">
          <h3 class="landmark heading">Chapter Text</h3>
          <p>The hatch sealed behind them with a crisp hiss.</p>
          <p>Outside, Jupiter filled half the glass.</p>
        </div>
      </div>''';
      final paras = importer.parseChapterHtml(
        chapterHtml,
        Uri.parse('https://archiveofourown.org/works/55/chapters/101'),
      );
      expect(paras, [
        'The hatch sealed behind them with a crisp hiss.',
        'Outside, Jupiter filled half the glass.',
      ]);
    });

    test('XenForoAdapter preserves #post fragments and extracts only the target threadmark post', () {
      final importer = WebNovelImporter();
      const tmHtml = '''
      <html><body>
        <h1 class="p-title-value">Clockwork Vanguard</h1>
        <div class="structItemContainer">
          <div class="structItem-title"><a href="/threads/clockwork.99/page-1#post-1001">Chapter 1: Ignition</a></div>
          <div class="structItem-title"><a href="/threads/clockwork.99/page-1#post-1002">Chapter 2: Descent</a></div>
        </div>
      </body></html>''';
      final index = importer.parseHtmlEntry(
        tmHtml,
        Uri.parse('https://forums.spacebattles.com/threads/clockwork.99/threadmarks'),
      );
      expect(index.novel.sourceName, 'SpaceBattles');
      expect(index.novel.chapters.length, 2);
      expect(
        index.novel.chapters[1].sourceUrl,
        'https://forums.spacebattles.com/threads/clockwork.99/page-1#post-1002',
      );

      const pageHtml = '''
      <article id="js-post-1001"><div class="bbWrapper"><p>Old chapter one.</p></div></article>
      <article id="js-post-1002"><div class="bbWrapper"><p>Exact target chapter two prose.</p></div></article>
      <article id="js-post-1003"><div class="bbWrapper"><p>Reader comment noise.</p></div></article>''';
      final paras = importer.parseChapterHtml(
        pageHtml,
        Uri.parse('https://forums.spacebattles.com/threads/clockwork.99/page-1#post-1002'),
      );
      expect(paras, ['Exact target chapter two prose.']);
    });

    test('eFiction, FanFiction.Net, FIMFiction, Wattpad, TTH, Quotev, and table-driven sites parse cleanly', () {
      final importer = WebNovelImporter();

      // eFiction TOC & chapter body
      const efHtml = '''
      <html><body>
        <div id="pagetitle">Harbor Echoes</div>
        <select name="chapter">
          <option value="1">1. Pier One</option>
          <option value="2">2. Low Tide</option>
        </select>
        <div id="story"><p>Salt mist drifted across the wooden pier.</p></div>
      </body></html>''';
      final efRes = importer.parseHtmlEntry(
        efHtml,
        Uri.parse('https://www.siye.co.uk/siye/viewstory.php?sid=77'),
      );
      expect(efRes.novel.chapters.length, 2);
      expect(
        efRes.novel.chapters[1].sourceUrl,
        'https://www.siye.co.uk/siye/viewstory.php?sid=77&chapter=2',
      );
      expect(
        importer.parseChapterHtml(
          efHtml,
          Uri.parse('https://www.siye.co.uk/siye/viewstory.php?sid=77&chapter=1'),
        ),
        ['Salt mist drifted across the wooden pier.'],
      );

      // FanFiction.Net / FictionPress
      const ffnHtml = '''
      <html><head><meta property="og:title" content="Skyline Run" /></head><body>
        <select id="chap_select">
          <option value="1">1. Rooftop</option>
          <option value="2">2. Subway</option>
        </select>
        <div id="storytext"><p>He jumped the gap just as the siren rose.</p></div>
      </body></html>''';
      final ffnRes = importer.parseHtmlEntry(
        ffnHtml,
        Uri.parse('https://www.fanfiction.net/s/4242/1/Skyline'),
      );
      expect(ffnRes.novel.chapters.length, 2);
      expect(
        ffnRes.novel.chapters[1].sourceUrl,
        'https://www.fanfiction.net/s/4242/2/',
      );
      expect(
        importer.parseChapterHtml(
          ffnHtml,
          Uri.parse('https://www.fanfiction.net/s/4242/1/'),
        ),
        ['He jumped the gap just as the siren rose.'],
      );

      // Wattpad <pre><p data-p-id="...">
      expect(
        importer.parseChapterHtml(
          '<div class="panel-reading"><pre><p data-p-id="a">First Wattpad line.</p><p data-p-id="b">Second Wattpad line.</p></pre></div>',
          Uri.parse('https://www.wattpad.com/12345-ch-1'),
        ),
        ['First Wattpad line.', 'Second Wattpad line.'],
      );

      // FIMFiction, TTH, Quotev, Ficbook, FanFiktion.de, SpiritFanfiction, AsianFanfics
      expect(
        importer.parseChapterHtml(
          '<div id="chapter-container"><p>FIMFiction text.</p></div>',
          Uri.parse('https://www.fimfiction.net/story/1/1/test'),
        ),
        ['FIMFiction text.'],
      );
      expect(
        importer.parseChapterHtml(
          '<div id="storyinnerbody"><p>TTH chapter body.</p></div>',
          Uri.parse('https://www.tthfanfic.org/Story-123'),
        ),
        ['TTH chapter body.'],
      );
      expect(
        importer.parseChapterHtml(
          '<div id="rescontent"><p>Quotev chapter body.</p></div>',
          Uri.parse('https://www.quotev.com/story/123'),
        ),
        ['Quotev chapter body.'],
      );
      expect(
        importer.parseChapterHtml(
          '<div class="js-part-text"><p>Ficbook paragraph.</p></div>',
          Uri.parse('https://ficbook.net/readfic/123/456'),
        ),
        ['Ficbook paragraph.'],
      );
      expect(
        importer.parseChapterHtml(
          '<div class="user-formatted-inner"><p>FanFiktion paragraph.</p></div>',
          Uri.parse('https://www.fanfiktion.de/s/abc/1'),
        ),
        ['FanFiktion paragraph.'],
      );
      expect(
        importer.parseChapterHtml(
          '<div class="texto-capitulo"><p>Spirit paragraph.</p></div>',
          Uri.parse('https://www.spiritfanfiction.com/historia/test-123'),
        ),
        ['Spirit paragraph.'],
      );
      expect(
        importer.parseChapterHtml(
          '<div id="user-submitted-body"><p>AsianFanfics paragraph.</p></div>',
          Uri.parse('https://www.asianfanfics.com/story/view/123'),
        ),
        ['AsianFanfics paragraph.'],
      );
    });
  });

  group('Phase 23: AO3 fixes, AdTrackerBlocker, EPUB export & multi-category', () {
    test('OtwArchiveAdapter handles view_adult, single-chapter DOM, /navigate fallback, view_full_work, and 429 retry', () async {
      expect(
        OtwArchiveAdapter.withViewAdult(Uri.parse('https://archiveofourown.org/works/10057010')).toString(),
        'https://archiveofourown.org/works/10057010?view_adult=true',
      );
      expect(
        OtwArchiveAdapter.withViewAdult(Uri.parse('https://archiveofourown.org/tags/Fantasy/works')).toString(),
        'https://archiveofourown.org/tags/Fantasy/works',
      );

      // Single-chapter work matching real AO3 2080878 DOM (no role="article" on inner div.userstuff).
      const singleHtml = '''
<html><body>
  <h2 class="title heading">Starlight Note</h2>
  <h3 class="byline heading"><a rel="author">Alice</a>, <a rel="author">Bob</a></h3>
  <div class="summary module"><h3 class="heading">Summary:</h3><blockquote class="userstuff"><p>A short tale.</p></blockquote></div>
  <div class="notes module"><h3 class="heading">Notes:</h3><blockquote class="userstuff"><p>Author note here.</p></blockquote></div>
  <dd class="chapters">1/1</dd>
  <div id="chapters" role="article">
    <h3 class="landmark heading" id="work">Work Text:</h3>
    <div class="userstuff"><p>First real sentence.</p><p>Second real sentence.</p></div>
  </div>
</body></html>''';
      final importer = WebNovelImporter();
      final singleRes = importer.parseHtmlEntry(
        singleHtml,
        Uri.parse('https://archiveofourown.org/works/2080878'),
      );
      expect(singleRes.novel.title, 'Starlight Note');
      expect(singleRes.novel.author, 'Alice, Bob');
      expect(singleRes.novel.synopsis, 'A short tale.');
      expect(singleRes.novel.chapters.single.paragraphs, [
        'First real sentence.',
        'Second real sentence.',
      ]);

      // view_full_work=true extraction.
      const fullHtml = '''
<html><body>
  <h2 class="title heading">Long Voyage</h2>
  <div id="chapters">
    <div class="chapter" id="chapter-1">
      <div class="chapter preface group"><h3 class="title"><a href="/works/55/chapters/101">Chapter 1</a>: Harbor</h3></div>
      <div class="notes module"><blockquote class="userstuff"><p>Ch1 note.</p></blockquote></div>
      <div class="userstuff module" role="article"><h3 class="landmark heading">Chapter Text</h3><p>Harbor dawn.</p></div>
    </div>
    <div class="chapter" id="chapter-2">
      <div class="chapter preface group"><h3 class="title"><a href="/works/55/chapters/102">Chapter 2</a>: Open Sea</h3></div>
      <div class="userstuff module" role="article"><p>Sails filled.</p></div>
    </div>
  </div>
</body></html>''';
      final fullRes = importer.parseHtmlEntry(
        fullHtml,
        Uri.parse('https://archiveofourown.org/works/55?view_full_work=true'),
      );
      expect(fullRes.novel.chapters.length, 2);
      expect(fullRes.novel.chapters[0].paragraphs, ['Harbor dawn.']);
      expect(fullRes.novel.chapters[1].paragraphs, ['Sails filled.']);
      expect(fullRes.novel.chapters[0].sourceUrl, contains('view_adult=true'));

      // /navigate fallback + HTTP 429 retry via MockClient.
      var attempts = 0;
      final mockClient = MockClient((req) async {
        expect(req.url.host, 'archiveofourown.org');
        if (req.url.path == '/works/99') {
          expect(req.url.queryParameters['view_adult'], 'true');
          attempts++;
          if (attempts == 1) {
            return http.Response('Retry later', 429, headers: {'retry-after': '1'});
          }
          return http.Response(
            '<html><body><h2 class="title">Nav Work</h2><dd class="chapters">2/2</dd><div id="chapters"><div class="userstuff"><p>Opening text.</p></div></div></body></html>',
            200,
          );
        }
        if (req.url.path == '/works/99/navigate') {
          return http.Response(
            '<ol class="chapter index group"><li><a href="/works/99/chapters/1001">1. Start</a></li><li><a href="/works/99/chapters/1002">2. End</a></li></ol>',
            200,
          );
        }
        return http.Response('Not found', 404);
      });
      const adapter = OtwArchiveAdapter();
      final navRes = await adapter.fetchNovel(
        Uri.parse('https://archiveofourown.org/works/99'),
        mockClient,
      );
      expect(attempts, 2);
      expect(navRes.novel.chapters.length, 2);
      expect(navRes.novel.chapters[0].sourceUrl,
          'https://archiveofourown.org/works/99/chapters/1001?view_adult=true');

      // Archive-locked work raises an honest error message.
      final lockedClient = MockClient(
        (_) async => http.Response(
          '<html><body><p>This work is only available to registered users of the archive.</p></body></html>',
          200,
        ),
      );
      await expectLater(
        adapter.fetchNovel(Uri.parse('https://archiveofourown.org/works/77'), lockedClient),
        throwsA(isA<ImportException>().having((e) => e.message, 'message', contains('archive-locked'))),
      );
    });

    test('AdTrackerBlocker blocks ad/tracker hosts, preserves first-party, strips ad HTML, and persists per-site shield state', () {
      final ao3 = Uri.parse('https://archiveofourown.org/works/2080878');
      expect(AdTrackerBlocker.shouldBlockRequest(Uri.parse('https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js'), pageUri: ao3), isTrue);
      expect(AdTrackerBlocker.shouldBlockRequest(Uri.parse('https://www.google-analytics.com/analytics.js'), pageUri: ao3), isTrue);
      expect(AdTrackerBlocker.shouldBlockRequest(Uri.parse('https://cdn.exoclick.com/pop.js'), pageUri: ao3), isTrue);
      expect(AdTrackerBlocker.shouldBlockRequest(Uri.parse('https://archiveofourown.org/works/2080878/chapters/1'), pageUri: ao3), isFalse);
      expect(AdTrackerBlocker.shouldBlockRequest(Uri.parse('https://example.org/assets/gtag/js?id=1'), pageUri: ao3), isTrue);

      const dirty = '<p>Chapter line.</p><ins class="adsbygoogle" data-ad-slot="123"></ins><div id="div-gpt-ad-1">ad</div><p>Next line.</p>';
      final cleaned = AdTrackerBlocker.stripAdElementsFromHtml(dirty);
      expect(cleaned, isNot(contains('adsbygoogle')));
      expect(cleaned, isNot(contains('div-gpt-ad-1')));
      expect(cleaned, contains('Chapter line.'));
      expect(cleaned, contains('Next line.'));

      const settings = ReaderSettings();
      expect(settings.isShieldUpForHost('https://archiveofourown.org/works/1'), isTrue);
      final paused = settings.copyWith(adBlockDisabledHosts: ['archiveofourown.org']);
      final restored = ReaderSettings.fromJson(paused.toJson());
      expect(restored.isShieldUpForHost('https://www.archiveofourown.org/'), isFalse);
      expect(restored.isShieldUpForHost('https://www.royalroad.com/'), isTrue);
    });

    test('EpubExporter produces valid EPUB 3 bytes that round-trip through EpubParser', () {
      const novel = Novel(
        id: 'exp-1',
        title: 'Salt & Lanterns',
        author: 'A. Writer',
        synopsis: 'A voyage across <foggy> waters.',
        chapters: [
          Chapter(
            id: 'c1',
            index: 0,
            title: 'Chapter 1: Harbor',
            paragraphs: ['Rain fell softly.', '"Ready?" she asked & smiled.'],
          ),
          Chapter(
            id: 'c2',
            index: 1,
            title: 'Chapter 2: Reef',
            paragraphs: ['The compass spun north.'],
          ),
        ],
      );
      final bytes = const EpubExporter().exportToBytes(novel);
      final parsed = const EpubParser().parseBytes(bytes);
      expect(parsed.title, 'Salt & Lanterns');
      expect(parsed.author, 'A. Writer');
      expect(parsed.chapters.length, 2);
      expect(parsed.chapters.first.paragraphs, contains('Rain fell softly.'));
      expect(parsed.chapters.first.paragraphs, contains('"Ready?" she asked & smiled.'));
    });

    test('Novel multi-category, deleteCategory cleanup, setCustomNovelOrder, and toggleShieldForHost', () {
      // Backwards compatibility with legacy single categoryId JSON.
      final legacy = Novel.fromJson({
        'id': 'legacy-1',
        'title': 'Legacy Book',
        'author': 'Author',
        'synopsis': '',
        'chapters': const [],
        'categoryId': 'cat-a',
      });
      expect(legacy.effectiveCategoryIds, ['cat-a']);
      expect(legacy.isInCategory('cat-a'), isTrue);

      final ctrl = AppController(storage: StorageService(backend: InMemoryStorageBackend()));
      ctrl.addCategory('AO3');
      ctrl.addCategory('Favorites');
      final cat1 = ctrl.categories[ctrl.categories.length - 2].id;
      final cat2 = ctrl.categories.last.id;
      ctrl.addImportedNovel(legacy);
      ctrl.updateNovelCategories([legacy.id], [cat1, cat2]);
      expect(ctrl.novelById(legacy.id)!.effectiveCategoryIds, [cat1, cat2]);

      ctrl.deleteCategory(cat1);
      expect(ctrl.novelById(legacy.id)!.effectiveCategoryIds, [cat2]);
      expect(ctrl.novelById(legacy.id)!.categoryId, cat2);

      // Shield toggle persists per host.
      expect(ctrl.toggleShieldForHost('https://archiveofourown.org/'), isFalse);
      expect(ctrl.settings.isShieldUpForHost('archiveofourown.org'), isFalse);
      expect(ctrl.toggleShieldForHost('https://archiveofourown.org/'), isTrue);
      expect(ctrl.settings.isShieldUpForHost('archiveofourown.org'), isTrue);

      // Custom shelf order updates atomically.
      const n2 = Novel(id: 'ord-2', title: 'Second', author: 'B', synopsis: '', chapters: []);
      ctrl.addImportedNovel(n2);
      ctrl.setCustomNovelOrder([n2.id, legacy.id]);
      expect(ctrl.novelById(n2.id)!.customOrder, 0);
      expect(ctrl.novelById(legacy.id)!.customOrder, 1);
      ctrl.dispose();
    });
  });

  group('Phase 26: Remade Modular Adapter System (Plugin System Removed)', () {
    test('buildDefaultAdapterRegistry registers all 184 unique adapters and excludes pirate/profanity mirrors', () {
      final reg = buildDefaultAdapterRegistry();
      expect(reg.allAdapters.length, 184);

      final ids = reg.allAdapters.map((a) => a.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'Duplicate adapter ID found');

      for (final fam in AdapterEngineFamily.values) {
        expect(
          reg.allAdapters.any((a) => a.metadata.family == fam),
          isTrue,
          reason: 'Missing adapter family: $fam',
        );
      }

      // Every single adapter resolves cleanly via its own primary domain.
      for (final a in reg.allAdapters) {
        final base = a.metadata.resolvedBaseUrl;
        final sampleUri = Uri.parse(
          base.contains('://') ? '$base/story/1' : 'https://$base/story/1',
        );
        final matched = reg.findForUri(sampleUri);
        expect(
          matched,
          isNotNull,
          reason: 'No adapter matched ${a.id} ($sampleUri)',
        );
        // Either matches itself directly or a higher-priority specialized adapter
        // covering the same domain (e.g. sufficientvelocity.com -> xenforo).
        expect(
          matched!.id == a.id ||
              (a.id == 'sufficientvelocity' && matched.id == 'xenforo'),
          isTrue,
          reason: 'Domain collision for ${a.id} ($sampleUri) -> ${matched.id}',
        );
      }

      // Language counts match screenshot totals.
      expect(
        reg.allAdapters.where((a) => a.metadata.language == 'zh').length,
        19,
      );
      expect(
        reg.allAdapters.where((a) => a.metadata.language == 'ja').length,
        7,
      );

      // Excluded pirate aggregators / explicit profanity mirror must NOT be bundled.
      for (final blocked in [
        'https://novelfull.com/test.html',
        'https://allnovelfull.net/test.html',
        'https://allnovel.org/test.html',
        'https://readnovelfull.com/test.html',
        'https://fucknovelpia.com/test',
      ]) {
        expect(reg.findForUri(Uri.parse(blocked)), isNull, reason: blocked);
      }

      // Commercial platforms explicitly carry public-preview status notes.
      for (final id in ['goodnovel', 'qidian', 'read-qq', 'faloo', 'dengekibunko']) {
        final note = reg.findById(id)?.metadata.statusNote ?? '';
        expect(note.toLowerCase(), contains('public'), reason: id);
      }

      // Syosetu.org (Hameln) stays distinct from Syosetu.com (Narou).
      expect(
        reg.findForUri(Uri.parse('https://ncode.syosetu.com/n1234ab/'))?.id,
        'syosetu',
      );
      expect(
        reg.findForUri(Uri.parse('https://syosetu.org/novel/123/'))?.id,
        'hameln',
      );
    });

    test('Every TemplateSourceAdapter can add a novel (TOC) and open a chapter cleanly via MockClient', () async {
      final reg = buildDefaultAdapterRegistry();
      final templates = reg.allAdapters.whereType<TemplateSourceAdapter>().toList();
      expect(templates.length, greaterThanOrEqualTo(160));

      for (final adapter in templates) {
        final domain = adapter.metadata.primaryDomain;
        final fam = adapter.metadata.family;
        final lang = adapter.metadata.language;
        final novelUrl = 'https://$domain/novel/sample-story/';
        final ch1Url = 'https://$domain/novel/sample-story/chapter-1/';
        final ch2Url = 'https://$domain/novel/sample-story/chapter-2/';

        final String novelHtml;
        final String chapterHtml;
        if (fam == AdapterEngineFamily.mediawiki) {
          novelHtml = '''
<html><body>
  <h1 id="firstHeading">Moonlight Volume</h1>
  <div class="mw-parser-output">
    <div class="toc"><ul><li><a href="#sec">Contents noise</a></li></ul></div>
    <ul>
      <li><a href="/wiki/File:Cover.jpg">File:Cover.jpg</a></li>
      <li><a href="/wiki/Special:Search">Special:Search</a></li>
      <li><a href="$ch1Url">Chapter 1: Dawn</a></li>
      <li><a href="$ch2Url">Chapter 2: Harbor</a></li>
    </ul>
  </div>
</body></html>''';
          chapterHtml = '''
<html><body>
  <h1 id="firstHeading">Chapter 1: Dawn</h1>
  <div class="mw-parser-output">
    <p>Morning mist drifted over the lantern harbor.<span class="mw-editsection">[edit]</span></p>
    <p>The lookout rang the brass bell twice before sunrise.</p>
  </div>
</body></html>''';
        } else if (lang == 'zh') {
          novelHtml = '''
<html><head><meta charset="utf-8" /></head><body>
  <h1 class="book-name">星海行纪</h1>
  <span class="author">林风</span>
  <div id="intro"><p>少年踏上前往群星海岸的旅程。</p></div>
  <div id="list">
    <dl>
      <dd><a href="$ch1Url">第一章 晨雾港</a></dd>
      <dd><a href="$ch2Url">第二章 灯塔钟声</a></dd>
    </dl>
  </div>
</body></html>''';
          chapterHtml = '''
<html><head><meta charset="utf-8" /></head><body>
  <div id="chaptercontent">
    <div class="txtinfo">作者：林风</div>
    <p>山雨欲来，灯火摇曳。</p>
    <p>少年推开木门，望向远处的石桥。</p>
  </div>
</body></html>''';
        } else if (lang == 'ja') {
          novelHtml = '''
<html><head><meta charset="utf-8" /></head><body>
  <h1 class="p-novel__title">星灯の港</h1>
  <div class="p-novel__author">佐藤健</div>
  <div class="p-novel__summary"><p>霧の港町から始まる静かな航海記。</p></div>
  <div class="index_box">
    <a href="$ch1Url">第1話 朝の霧</a>
    <a href="$ch2Url">第2話 港の鐘</a>
  </div>
</body></html>''';
          chapterHtml = '''
<html><head><meta charset="utf-8" /></head><body>
  <div class="p-novel__body">
    <div class="novel_bn"><a href="#">次へ</a></div>
    <p>朝の霧が石畳を包んでいた。</p>
    <p>旅人は静かにランタンを灯した。</p>
  </div>
</body></html>''';
        } else if (fam == AdapterEngineFamily.wordpress) {
          novelHtml = '''
<html><body>
  <div class="post-title"><h1>Amber Citadel</h1></div>
  <div class="author-content"><a href="#">L. Lin</a></div>
  <div class="summary__content"><p>A quiet tale across the hills.</p></div>
  <ul class="main version-chap">
    <li><a href="$ch2Url">Chapter 2: Salt Bell</a></li>
    <li><a href="$ch1Url">Chapter 1: Brass Map</a></li>
    <li><a href="https://$domain/wp-login.php">Login</a></li>
  </ul>
</body></html>''';
          chapterHtml = '''
<html><body>
  <div class="reading-content">
    <div class="ad-slot"><div class="inner">Ad noise</div></div>
    <p>Morning mist clung to the cobblestones around the harbor square.</p>
    <p>The courier tightened his satchel strap and looked up at the tower.</p>
  </div>
</body></html>''';
        } else {
          novelHtml = '''
<html><body>
  <h1 class="novel-title">Silver Meridian</h1>
  <span itemprop="author">N. Okafor</span>
  <div class="desc-text"><p>Cartographers mapping shifting islands at dawn.</p></div>
  <ul class="chapter-list">
    <li><a href="$ch1Url">Chapter 1: Brass Map</a></li>
    <li><a href="$ch2Url">Chapter 2: Reef Line</a></li>
    <li><a href="https://$domain/login">Login</a></li>
  </ul>
</body></html>''';
          chapterHtml = '''
<html><body>
  <div id="chr-content">
    <div class="adsbygoogle"><div class="inner">Sponsored</div></div>
    <p>The lantern flickered over the quiet canal as dawn broke.</p>
    <p>Footsteps echoed softly across the wet stone bridge.</p>
  </div>
</body></html>''';
        }

        final client = MockClient((req) async {
          final target = req.url.toString();
          if (target == novelUrl) {
            return http.Response(
              novelHtml,
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }
          if (target == ch1Url) {
            return http.Response(
              chapterHtml,
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }
          return http.Response('Not found', 404);
        });

        final importer = WebNovelImporter(client: client);
        final imported = await importer.importFromUrl(novelUrl);
        expect(
          imported.novel.chapters.length,
          2,
          reason: 'Expected 2 chapters when adding story from ${adapter.id} ($domain)',
        );
        expect(
          imported.novel.chapters.first.sourceUrl,
          ch1Url,
          reason: 'Expected Chapter 1 first (proper ordering) on ${adapter.id}',
        );
        expect(imported.novel.chapters.first.isDownloaded, isFalse);

        final opened = await importer.fetchChapter(imported.novel.chapters.first);
        expect(opened.isDownloaded, isTrue, reason: 'Failed to open chapter on ${adapter.id}');
        expect(
          opened.paragraphs.length,
          greaterThanOrEqualTo(2),
          reason: 'Empty/short chapter body on ${adapter.id}: ${opened.paragraphs}',
        );
        final joined = opened.paragraphs.join(' ');
        expect(joined, isNot(contains('Ad noise')), reason: 'Noise leaked on ${adapter.id}');
        expect(joined, isNot(contains('Sponsored')), reason: 'Ad leaked on ${adapter.id}');
      }
    });

    test('HtmlUtils balanced noise removal, unsupported charset error, and legacy plugin settings upgrade', () async {
      // Balanced noise removal must not truncate sibling paragraphs after nested div noise.
      const nestedNoiseHtml = '''
<div class="reading-content">
  <div class="ad-slot"><div class="ad-inner"><span>Buy now</span></div></div>
  <p>First clean story paragraph survives nested noise.</p>
  <p>Second clean story paragraph also survives intact.</p>
</div>''';
      final cleaned = HtmlUtils.removeElementsMatching(
        nestedNoiseHtml,
        RegExp(r'''<div[^>]+class=["'][^"']*\bad-slot\b[^"']*["'][^>]*>'''),
      );
      expect(cleaned, contains('First clean story paragraph'));
      expect(cleaned, contains('Second clean story paragraph'));
      expect(cleaned, isNot(contains('Buy now')));

      // Legacy GBK response containing replacement characters fails honestly instead of saving mojibake.
      final gbkClient = MockClient((_) async => http.Response.bytes(
            [0x3C, 0x68, 0x74, 0x6D, 0x6C, 0x3E, 0xC4, 0xE3, 0xBA, 0xC3, 0x3C, 0x2F, 0x68, 0x74, 0x6D, 0x6C, 0x3E],
            200,
            headers: {'content-type': 'text/html; charset=gbk'},
          ));
      final gbkImporter = WebNovelImporter(client: gbkClient);
      expect(
        () => gbkImporter.importFromUrl('https://www.69shuba.com/book/123.htm'),
        throwsA(isA<ImportException>().having(
          (e) => e.message.toLowerCase(),
          'message',
          contains('gbk'),
        )),
      );

      // Legacy settings JSON containing removed plugin keys deserializes cleanly without errors.
      final legacySettings = ReaderSettings.fromJson({
        'themePreset': 'sepia',
        'disabledPluginIds': ['baka-tsuki'],
        'customPluginManifests': ['{"id":"old"}'],
      });
      expect(legacySettings.themePreset, ReaderThemePreset.sepia);
      expect(legacySettings.toJson().containsKey('disabledPluginIds'), isFalse);
      expect(legacySettings.toJson().containsKey('customPluginManifests'), isFalse);

      // AppController merges newly added built-in adapter sources while preserving user favorites.
      final backend = InMemoryStorageBackend();
      final legacyBackup = AppBackup(
        exportedAt: DateTime(2026, 1, 1),
        scope: BackupScope.full,
        novels: const [],
        categories: SampleData.categories(),
        highlights: const [],
        bookmarks: const [],
        chapterNotes: const [],
        termRules: const [],
        glossary: const [],
        vocab: const [],
        sources: const [
          SourceDirectoryItem(
            id: 'src-my-custom',
            name: 'My Blog',
            domain: 'myblog.example',
            baseUrl: 'https://myblog.example',
            isFavorite: true,
            isCustom: true,
          ),
        ],
        activity: const ReadingActivity(),
      );
      await StorageService(backend: backend).saveState(legacyBackup.toJson());
      final ctrl = AppController(storage: StorageService(backend: backend));
      await ctrl.init();
      expect(ctrl.adapterRegistry.allAdapters.length, 184);
      expect(ctrl.sources.any((s) => s.id == 'src-my-custom' && s.isFavorite), isTrue);
      expect(ctrl.sources.any((s) => s.domain == 'baka-tsuki.org'), isTrue);
      expect(ctrl.sources.any((s) => s.domain == '69shuba.com'), isTrue);
      expect(ctrl.sources.any((s) => s.domain == 'syosetu.org'), isTrue);
      ctrl.dispose();
    });

    test('MediaWiki, Blogspot, Ranobes, Chinese, and Japanese HTML fixtures parse accurately', () {
      final importer = WebNovelImporter();

      // MediaWiki (Baka-Tsuki): strips .toc/.mw-editsection & skips File:/Special:/redlink.
      const btHtml = '''
<html><body>
  <h1 id="firstHeading">Moonlight Tale</h1>
  <div class="mw-parser-output">
    <div class="toc"><ul><li>Contents noise</li></ul></div>
    <p>Chapter opening paragraph.<span class="mw-editsection">[edit]</span></p>
    <p>Second clean paragraph.</p>
  </div>
</body></html>''';
      expect(
        importer.parseChapterHtml(
          btHtml,
          Uri.parse('https://www.baka-tsuki.org/project/index.php?title=Test:Ch1'),
        ),
        ['Chapter opening paragraph.', 'Second clean paragraph.'],
      );

      // Blogspot (Vagabond Storyteller)
      const blogHtml = '''
<html><body>
  <h3 class="post-title">Chapter 1: Lantern Road</h3>
  <div class="post-body entry-content-none">
    <p>Morning mist clung to the cobblestones.</p>
    <p>The courier tightened his satchel strap.</p>
  </div>
</body></html>''';
      expect(
        importer.parseChapterHtml(
          blogHtml,
          Uri.parse('https://vagabondstoryteller.blogspot.com/2026/01/ch1.html'),
        ),
        [
          'Morning mist clung to the cobblestones.',
          'The courier tightened his satchel strap.',
        ],
      );
      expect(
        NovelSearchService.buildSourceSearchUrl(
          const SourceDirectoryItem(
            id: 'src-vagabondstoryteller',
            name: 'Vagabond Storyteller',
            domain: 'vagabondstoryteller.blogspot.com',
            baseUrl: 'https://vagabondstoryteller.blogspot.com',
          ),
          'lantern road',
        ),
        'https://vagabondstoryteller.blogspot.com/search?q=lantern+road',
      );

      // Ranobes #arrticle container
      const ranobesHtml = '''
<html><body>
  <div id="arrticle">
    <p>The glass observatory rotated slowly above the cloud line.</p>
    <p>Below, the harbor lanterns blinked like constellations.</p>
  </div>
</body></html>''';
      expect(
        importer.parseChapterHtml(
          ranobesHtml,
          Uri.parse('https://ranobes.net/chapters/12345.html'),
        ),
        [
          'The glass observatory rotated slowly above the cloud line.',
          'Below, the harbor lanterns blinked like constellations.',
        ],
      );

      // Search URL template from adapter metadata.
      expect(
        NovelSearchService.buildSourceSearchUrl(
          const SourceDirectoryItem(
            id: 'src-baka-tsuki',
            name: 'Baka-Tsuki',
            domain: 'baka-tsuki.org',
            baseUrl: 'https://www.baka-tsuki.org',
          ),
          'Spice and Wolf',
        ),
        'https://www.baka-tsuki.org/project/index.php?search=Spice+and+Wolf',
      );
    });
  });
}
