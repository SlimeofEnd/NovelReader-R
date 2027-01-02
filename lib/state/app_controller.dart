import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/annotations.dart';
import '../models/backup.dart';
import '../models/novel.dart';
import '../models/settings.dart';
import '../models/source_item.dart';
import '../models/stats.dart';
import '../services/backup_service.dart';
import '../services/dictionary_service.dart';
import '../services/epub_parser.dart';
import '../services/gamification_service.dart';
import '../services/native_tts_engine.dart';
import '../services/plugins/source_plugin.dart';
import '../services/recap_service.dart';
import '../services/sample_data.dart';
import '../services/storage_service.dart';
import '../services/sync_service.dart';
import '../services/term_replacer.dart';
import '../services/translation_service.dart';
import '../services/tts_engine.dart';
import '../services/txt_parser.dart';
import '../services/web_novel_importer.dart';

class AppController extends ChangeNotifier {
  AppController({
    StorageService? storage,
    EpubParser? epubParser,
    TxtParser? txtParser,
    WebNovelImporter? webImporter,
    DictionaryService? dictionaryService,
    TranslationService? translationService,
    RecapService? recapService,
    EncryptedSyncService? syncService,
    NativeTtsBridge? nativeTts,
  })  : _storage = storage ?? StorageService(),
        _epubParser = epubParser ?? const EpubParser(),
        _txtParser = txtParser ?? const TxtParser(),
        _webImporter = webImporter ?? WebNovelImporter(),
        _dictionaryService = dictionaryService ?? DictionaryService(),
        _translationService = translationService ?? TranslationService(),
        _recapService = recapService ?? const RecapService(),
        _syncService = syncService ?? EncryptedSyncService() {
    _tts = SimulatedTtsEngine(
      onWordTick: _handleTtsWordTick,
      onParagraphEnd: _handleTtsParagraphEnd,
      onSleepTimerExpired: _handleSleepTimerExpired,
    );
    _nativeTts = nativeTts ??
        NativeTtsBridge(
          onWordRange: _handleNativeWordRange,
          onComplete: _handleNativeComplete,
          onError: (_) {},
        );
  }

  final StorageService _storage;
  final EpubParser _epubParser;
  final TxtParser _txtParser;
  final WebNovelImporter _webImporter;
  final DictionaryService _dictionaryService;
  final TranslationService _translationService;
  final RecapService _recapService;
  final EncryptedSyncService _syncService;
  late final SimulatedTtsEngine _tts;
  late final NativeTtsBridge _nativeTts;

  bool _nativeTtsActive = false;
  bool _batchDownloadCancelled = false;
  List<DeviceTtsVoice> _deviceVoices = const [];
  List<DeviceTtsVoice> get deviceVoices => List.unmodifiable(_deviceVoices);
  Future<List<DeviceTtsVoice>> refreshDeviceVoices() async {
    _deviceVoices = await _nativeTts.listDeviceVoices();
    notifyListeners();
    return _deviceVoices;
  }

  bool _initialized = false;
  bool get initialized => _initialized;

  List<Novel> _novels = [];
  List<ShelfCategory> _categories = [];
  List<Highlight> _highlights = [];
  List<Bookmark> _bookmarks = [];
  List<ChapterNote> _chapterNotes = [];
  List<TermRule> _termRules = [];
  List<GlossaryEntry> _glossary = [];
  List<VocabCard> _vocab = [];
  List<SourceDirectoryItem> _sources = [];
  ReadingActivity _activity = const ReadingActivity();
  ReaderSettings _settings = const ReaderSettings();

  // Active TTS state
  String? _ttsNovelId;
  int _ttsChapterIndex = 0;
  int _ttsParagraphIndex = 0;
  int _ttsWordIndex = 0;
  String _ttsSpokenText = '';
  bool _ttsPlaying = false;
  SleepTimerConfig _sleepTimer = const SleepTimerConfig.off();
  DateTime? _ttsSessionStart;

  // Reading tab navigation state
  int _currentTabIndex = 0;
  int get currentTabIndex => _currentTabIndex;
  void setTabIndex(int idx) {
    final max = _settings.visibleTabs.length - 1;
    final clamped = idx.clamp(0, max);
    if (clamped == _currentTabIndex) return;
    _currentTabIndex = clamped;
    notifyListeners();
  }

  // Last removed novel id for instant Undo
  String? _lastRemovedNovelId;
  String? get lastRemovedNovelId => _lastRemovedNovelId;

  // Getters
  List<Novel> get allNovels => List.unmodifiable(_novels);
  List<Novel> get activeNovels => _novels.where((n) => !n.isRemoved).toList()
    ..sort((a, b) => a.customOrder.compareTo(b.customOrder));
  List<Novel> get removedNovels => _novels.where((n) => n.isRemoved).toList();
  List<ShelfCategory> get categories => List.unmodifiable(
        List<ShelfCategory>.from(_categories)
          ..sort((a, b) => a.order.compareTo(b.order)),
      );
  List<Highlight> get highlights => List.unmodifiable(_highlights);
  List<Bookmark> get bookmarks => List.unmodifiable(_bookmarks);
  List<ChapterNote> get chapterNotes => List.unmodifiable(_chapterNotes);
  List<TermRule> get termRules => List.unmodifiable(_termRules);
  List<GlossaryEntry> get glossary => List.unmodifiable(_glossary);
  List<VocabCard> get vocab => List.unmodifiable(_vocab);
  List<SourceDirectoryItem> get sources => List.unmodifiable(_sources);
  int get unreadUpdatesCount =>
      activeNovels.where((n) => n.hasNewChapters).length;
  ReadingActivity get activity => _activity;
  ReaderSettings get settings => _settings;

  DictionaryService get dictionary => _dictionaryService;
  RecapService get recapService => _recapService;

  String? get ttsNovelId => _ttsNovelId;
  int get ttsChapterIndex => _ttsChapterIndex;
  int get ttsParagraphIndex => _ttsParagraphIndex;
  int get ttsWordIndex => _ttsWordIndex;
  bool get ttsPlaying => _ttsPlaying;
  SleepTimerConfig get sleepTimer => _sleepTimer;
  int get remainingSleepSeconds => _tts.remainingSleepSeconds;
  int get remainingSleepChapters => _tts.remainingSleepChapters;

  bool get isLampLitToday =>
      _activity.lastLampDate == GamificationService.dateKey(DateTime.now());

  Novel? novelById(String id) {
    for (final n in _novels) {
      if (n.id == id) return n;
    }
    return null;
  }

  Novel? get mostRecentNovel {
    final candidates = activeNovels.where((n) => n.lastReadAt != null).toList();
    if (candidates.isEmpty) {
      return activeNovels.isNotEmpty ? activeNovels.first : null;
    }
    candidates.sort((a, b) => b.lastReadAt!.compareTo(a.lastReadAt!));
    return candidates.first;
  }

  Future<void> init() async {
    final saved = await _storage.loadState();
    if (saved != null) {
      try {
        final backup = AppBackup.fromJson(saved);
        _novels = List<Novel>.from(backup.novels);
        _categories = List<ShelfCategory>.from(backup.categories);
        _highlights = List<Highlight>.from(backup.highlights);
        _bookmarks = List<Bookmark>.from(backup.bookmarks);
        _chapterNotes = List<ChapterNote>.from(backup.chapterNotes);
        _termRules = List<TermRule>.from(backup.termRules);
        _glossary = List<GlossaryEntry>.from(backup.glossary);
        _vocab = List<VocabCard>.from(backup.vocab);
        _sources = backup.sources.isNotEmpty
            ? _mergeBuiltinSources(backup.sources)
            : SampleData.sources();
        _activity = backup.activity;
        _settings = backup.settings ?? const ReaderSettings();
        _webImporter.reloadPlugins(
          disabledPluginIds: _settings.disabledPluginIds,
          customManifestsJson: _settings.customPluginManifests,
        );
        final purged = _purgeBundledSamples();
        if (purged) {
          unawaited(_persist());
        }
      } catch (_) {
        _seedInitialState();
      }
    } else {
      _seedInitialState();
    }
    _initialized = true;
    notifyListeners();
  }

  static List<SourceDirectoryItem> _mergeBuiltinSources(
    List<SourceDirectoryItem> saved,
  ) {
    final merged = List<SourceDirectoryItem>.from(saved);
    final existingIds = saved.map((s) => s.id).toSet();
    final existingDomains = saved
        .map((s) => s.domain.toLowerCase().replaceFirst(RegExp(r'^www\.'), ''))
        .toSet();
    for (final builtIn in SampleData.sources()) {
      final normDom =
          builtIn.domain.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
      if (existingIds.contains(builtIn.id) ||
          existingDomains.contains(normDom)) {
        continue;
      }
      merged.add(builtIn);
    }
    return merged;
  }

  SourcePluginRegistry get pluginRegistry => _webImporter.pluginRegistry;

  void togglePlugin(String pluginId, bool enabled) {
    final disabled = Set<String>.from(_settings.disabledPluginIds);
    if (enabled) {
      disabled.remove(pluginId);
    } else {
      disabled.add(pluginId);
    }
    _settings = _settings.copyWith(
      disabledPluginIds: disabled.toList()..sort(),
    );
    _webImporter.pluginRegistry.setEnabled(pluginId, enabled);
    _commit();
  }

  SourcePlugin importCustomPluginJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Plugin JSON root must be an object.');
    }
    final plugin = DeclarativeHtmlPlugin.fromManifestJson(decoded);
    final normalized = jsonEncode(plugin.toManifestJson());
    final updatedManifests = <String>[
      for (final existing in _settings.customPluginManifests)
        if (_manifestId(existing) != plugin.id) existing,
      normalized,
    ];
    _settings = _settings.copyWith(customPluginManifests: updatedManifests);
    _webImporter.reloadPlugins(
      disabledPluginIds: _settings.disabledPluginIds,
      customManifestsJson: _settings.customPluginManifests,
    );
    final dirItem = plugin.metadata.toSourceDirectoryItem(isCustom: true);
    if (!_sources.any((s) => s.id == dirItem.id)) {
      _sources = [..._sources, dirItem];
    }
    _commit();
    return plugin;
  }

  void removeCustomPlugin(String pluginId) {
    final updatedManifests = _settings.customPluginManifests
        .where((raw) => _manifestId(raw) != pluginId)
        .toList();
    final disabled = _settings.disabledPluginIds
        .where((id) => id != pluginId)
        .toList();
    _settings = _settings.copyWith(
      customPluginManifests: updatedManifests,
      disabledPluginIds: disabled,
    );
    _webImporter.reloadPlugins(
      disabledPluginIds: disabled,
      customManifestsJson: updatedManifests,
    );
    _sources = _sources.where((s) => s.id != 'src-$pluginId').toList();
    _commit();
  }

  static String? _manifestId(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final rawId = (decoded['id'] as String? ?? '').trim();
        if (rawId.isNotEmpty) return rawId;
        final domains = decoded['domains'] as List<dynamic>?;
        if (domains != null && domains.isNotEmpty) {
          return 'custom-${domains.first.toString().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}';
        }
      }
    } catch (_) {}
    return null;
  }

  /// Removes starter sample books/annotations bundled in v1.0.0–v1.2.0 while
  /// preserving every title, note, highlight, and stat added by the user.
  bool _purgeBundledSamples() {
    final beforeNovels = _novels.length;
    final beforeHl = _highlights.length;
    final beforeBm = _bookmarks.length;
    final beforeTerms = _termRules.length;
    final beforeGlossary = _glossary.length;
    final beforeVocab = _vocab.length;
    final beforeSecs = _activity.novelSeconds.length;

    _novels =
        _novels.where((n) => !SampleData.bundledNovelIds.contains(n.id)).toList();
    _highlights = _highlights
        .where((h) =>
            !SampleData.bundledHighlightIds.contains(h.id) &&
            !SampleData.bundledNovelIds.contains(h.novelId))
        .toList();
    _bookmarks = _bookmarks
        .where((b) =>
            !SampleData.bundledBookmarkIds.contains(b.id) &&
            !SampleData.bundledNovelIds.contains(b.novelId))
        .toList();
    _termRules = _termRules
        .where((t) =>
            !SampleData.bundledTermRuleIds.contains(t.id) &&
            !SampleData.bundledNovelIds.contains(t.novelId))
        .toList();
    _glossary = _glossary
        .where((g) =>
            !SampleData.bundledGlossaryIds.contains(g.id) &&
            !SampleData.bundledNovelIds.contains(g.novelId))
        .toList();
    _vocab = _vocab
        .where((v) =>
            !SampleData.bundledVocabIds.contains(v.id) &&
            !SampleData.bundledNovelIds.contains(v.novelId))
        .toList();

    final cleanedNovelSeconds = Map<String, int>.from(_activity.novelSeconds)
      ..removeWhere((k, _) => SampleData.bundledNovelIds.contains(k));
    if (cleanedNovelSeconds.length != beforeSecs) {
      _activity = _activity.copyWith(novelSeconds: cleanedNovelSeconds);
    }

    return _novels.length != beforeNovels ||
        _highlights.length != beforeHl ||
        _bookmarks.length != beforeBm ||
        _termRules.length != beforeTerms ||
        _glossary.length != beforeGlossary ||
        _vocab.length != beforeVocab ||
        cleanedNovelSeconds.length != beforeSecs;
  }

  void _seedInitialState() {
    _categories = SampleData.categories();
    _novels = [];
    _highlights = [];
    _bookmarks = [];
    _chapterNotes = [];
    _termRules = [];
    _glossary = [];
    _vocab = [];
    _sources = SampleData.sources();
    _activity = const ReadingActivity();
    _settings = const ReaderSettings();
  }

  Future<void> _persist() async {
    final backup = AppBackup(
      exportedAt: DateTime.now(),
      scope: BackupScope.full,
      novels: _novels,
      categories: _categories,
      highlights: _highlights,
      bookmarks: _bookmarks,
      chapterNotes: _chapterNotes,
      termRules: _termRules,
      glossary: _glossary,
      vocab: _vocab,
      sources: _sources,
      activity: _activity,
      settings: _settings,
    );
    await _storage.saveState(backup.toJson());
  }

  void _commit() {
    notifyListeners();
    unawaited(_persist());
  }

  // --- Settings & Themes ---

  void updateSettings(ReaderSettings next) {
    final themeChanged = next.themePreset != _settings.themePreset;
    final activeTab = _settings.visibleTabs[
        _currentTabIndex.clamp(0, _settings.visibleTabs.length - 1)];
    _settings = next;
    if (themeChanged) {
      final used = {..._activity.themesUsed, next.themePreset.name}.toList();
      _activity = _activity.copyWith(themesUsed: used);
    }
    final relocated = _settings.visibleTabs.indexOf(activeTab);
    if (relocated >= 0) {
      _currentTabIndex = relocated;
    } else if (_currentTabIndex >= _settings.visibleTabs.length) {
      _currentTabIndex = 0;
    }
    _commit();
  }

  bool get isDailyRewardClaimedToday =>
      _activity.lastRewardClaimDate == GamificationService.dateKey(DateTime.now());

  int get nextDailyRewardDay {
    final today = DateTime.now();
    final yesterday = GamificationService.dateKey(
      today.subtract(const Duration(days: 1)),
    );
    final last = _activity.lastRewardClaimDate;
    if (last == GamificationService.dateKey(today)) {
      return _activity.dailyRewardStreak.clamp(1, 9999);
    }
    if (last == yesterday) {
      return _activity.dailyRewardStreak + 1;
    }
    return 1;
  }

  /// Claims today's free escalating daily XP reward (zero ads, zero coins).
  /// Returns the XP awarded, or `0` if already claimed today.
  int claimDailyReward() {
    final today = GamificationService.dateKey(DateTime.now());
    if (_activity.lastRewardClaimDate == today) return 0;
    final day = nextDailyRewardDay;
    final xp = GamificationService.rewardXpForDay(day);
    final daily = Map<String, DailyStat>.from(_activity.daily);
    final existing = daily[today] ?? DailyStat(dateKey: today);
    daily[today] = existing.copyWith(lampLit: true);
    _activity = _activity.copyWith(
      daily: daily,
      lastLampDate: today,
      dailyRewardStreak: day,
      lastRewardClaimDate: today,
      bonusXp: _activity.bonusXp + xp,
    );
    _commit();
    return xp;
  }

  void lightReadingLamp() {
    final today = GamificationService.dateKey(DateTime.now());
    final daily = Map<String, DailyStat>.from(_activity.daily);
    final existing = daily[today] ?? DailyStat(dateKey: today);
    daily[today] = existing.copyWith(lampLit: true);
    _activity = _activity.copyWith(daily: daily, lastLampDate: today);
    _commit();
  }

  // --- Library CRUD, Categories, Series, History ---

  Future<ImportResult> importWebNovelUrl(String url) async {
    final result = await _webImporter.importFromUrl(url);
    final placed = result.novel.copyWith(customOrder: _novels.length);
    _novels = [..._novels, placed];
    _commit();
    return result;
  }

  Novel importEpubBytes(Uint8List bytes, {String? fallbackTitle}) {
    final imported = _epubParser.parseBytes(bytes, fallbackTitle: fallbackTitle);
    final placed = imported.copyWith(customOrder: _novels.length);
    _novels = [..._novels, placed];
    _commit();
    return placed;
  }

  Novel importTxtContent(String content, {required String title, String author = 'Local Import'}) {
    final imported = _txtParser.parseText(content, title: title, author: author);
    final placed = imported.copyWith(customOrder: _novels.length);
    _novels = [..._novels, placed];
    _commit();
    return placed;
  }

  /// Re-imports local book content while preserving reading position, notes, and bookmarks.
  Novel reimportBook({
    required String existingNovelId,
    required List<Chapter> newChapters,
    String? newTitle,
  }) {
    final idx = _novels.indexWhere((n) => n.id == existingNovelId);
    if (idx < 0) throw StateError('Book not found');
    final existing = _novels[idx];
    final updated = existing.copyWith(
      title: newTitle ?? existing.title,
      chapters: newChapters,
      lastChapterIndex:
          existing.lastChapterIndex.clamp(0, max(0, newChapters.length - 1)),
    );
    _novels = [..._novels]..[idx] = updated;
    _commit();
    return updated;
  }

  void updateNovel(Novel updated) {
    final idx = _novels.indexWhere((n) => n.id == updated.id);
    if (idx < 0) return;
    _novels = [..._novels]..[idx] = updated;
    _commit();
  }

  void removeNovel(String novelId) {
    final idx = _novels.indexWhere((n) => n.id == novelId);
    if (idx < 0) return;
    _novels = [..._novels]..[idx] = _novels[idx].copyWith(isRemoved: true);
    _lastRemovedNovelId = novelId;
    if (_ttsNovelId == novelId) pauseTts();
    _commit();
  }

  void batchRemoveNovels(Iterable<String> novelIds) {
    final set = novelIds.toSet();
    _novels = _novels
        .map((n) => set.contains(n.id) ? n.copyWith(isRemoved: true) : n)
        .toList();
    if (_ttsNovelId != null && set.contains(_ttsNovelId)) pauseTts();
    _commit();
  }

  void restoreNovel(String novelId) {
    final idx = _novels.indexWhere((n) => n.id == novelId);
    if (idx < 0) return;
    _novels = [..._novels]..[idx] = _novels[idx].copyWith(isRemoved: false);
    if (_lastRemovedNovelId == novelId) _lastRemovedNovelId = null;
    _commit();
  }

  void undoLastRemove() {
    final id = _lastRemovedNovelId;
    if (id != null) restoreNovel(id);
  }

  void reorderNovels(int oldIndex, int newIndex) {
    final list = activeNovels;
    if (oldIndex < 0 || oldIndex >= list.length) return;
    var target = newIndex;
    if (target > oldIndex) target--;
    target = target.clamp(0, list.length - 1);
    final moved = list.removeAt(oldIndex);
    list.insert(target, moved);
    final orderMap = <String, int>{
      for (var i = 0; i < list.length; i++) list[i].id: i,
    };
    _novels = _novels
        .map((n) =>
            orderMap.containsKey(n.id) ? n.copyWith(customOrder: orderMap[n.id]!) : n)
        .toList();
    _commit();
  }

  /// Persists an explicit ordered list of active novel IDs in a single commit.
  void setCustomNovelOrder(List<String> orderedIds) {
    final orderMap = <String, int>{
      for (var i = 0; i < orderedIds.length; i++) orderedIds[i]: i,
    };
    _novels = _novels
        .map(
          (n) => orderMap.containsKey(n.id)
              ? n.copyWith(customOrder: orderMap[n.id]!)
              : n,
        )
        .toList();
    _commit();
  }

  /// Toggles the browser ad/tracker shield for a specific hostname.
  bool toggleShieldForHost(String rawHostOrUrl) {
    final uri = rawHostOrUrl.contains('://')
        ? Uri.tryParse(rawHostOrUrl.trim())
        : Uri.tryParse('https://${rawHostOrUrl.trim()}');
    final host = (uri?.host ?? rawHostOrUrl.trim())
        .toLowerCase()
        .replaceFirst(RegExp(r'^www\.'), '');
    if (host.isEmpty) {
      final next = !_settings.adBlockEnabled;
      _settings = _settings.copyWith(adBlockEnabled: next);
      _commit();
      return next;
    }
    final disabled = _settings.adBlockDisabledHosts
        .map((h) => h.toLowerCase().replaceFirst(RegExp(r'^www\.'), ''))
        .toSet();
    final isCurrentlyUp = _settings.isShieldUpForHost(host);
    if (isCurrentlyUp) {
      disabled.add(host);
      _settings = _settings.copyWith(
        adBlockDisabledHosts: disabled.toList()..sort(),
      );
      _commit();
      return false;
    } else {
      disabled.remove(host);
      _settings = _settings.copyWith(
        adBlockEnabled: true,
        adBlockDisabledHosts: disabled.toList()..sort(),
      );
      _commit();
      return true;
    }
  }

  void assignCategory(Iterable<String> novelIds, String? categoryId) {
    final set = novelIds.toSet();
    _novels = _novels.map((n) {
      if (!set.contains(n.id)) return n;
      return categoryId == null
          ? n.copyWith(clearCategoryId: true, categoryIds: const [])
          : n.copyWith(categoryId: categoryId, categoryIds: [categoryId]);
    }).toList();
    _commit();
  }

  /// Assigns multiple category IDs at once (matching the multi-select sheet).
  void updateNovelCategories(
    Iterable<String> novelIds,
    List<String> categoryIds,
  ) {
    final set = novelIds.toSet();
    final clean = categoryIds.where((id) => id.isNotEmpty).toSet().toList();
    _novels = _novels.map((n) {
      if (!set.contains(n.id)) return n;
      return clean.isEmpty
          ? n.copyWith(clearCategoryId: true, categoryIds: const [])
          : n.copyWith(categoryId: clean.first, categoryIds: clean);
    }).toList();
    _commit();
  }

  void addCategory(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return;
    final cat = ShelfCategory(
      id: 'cat-${DateTime.now().microsecondsSinceEpoch}',
      name: clean,
      order: _categories.length,
    );
    _categories = [..._categories, cat];
    _commit();
  }

  void updateCategory(ShelfCategory updated) {
    final idx = _categories.indexWhere((c) => c.id == updated.id);
    if (idx < 0) return;
    _categories = [..._categories]..[idx] = updated;
    _commit();
  }

  void deleteCategory(String categoryId) {
    _categories = _categories.where((c) => c.id != categoryId).toList();
    _novels = _novels.map((n) {
      if (!n.isInCategory(categoryId)) return n;
      final remaining =
          n.effectiveCategoryIds.where((id) => id != categoryId).toList();
      return remaining.isEmpty
          ? n.copyWith(clearCategoryId: true, categoryIds: const [])
          : n.copyWith(categoryId: remaining.first, categoryIds: remaining);
    }).toList();
    if (_settings.startupCategoryId == categoryId) {
      _settings = _settings.copyWith(clearStartupCategory: true);
    }
    _commit();
  }

  /// Auto-groups ungrouped titles sharing a common prefix or "Vol."/"Book" pattern.
  int autoDetectSeries() {
    final grouped = <String, List<Novel>>{};
    final volRegex = RegExp(
      r'^(.*?)\s*(?:vol(?:ume)?\.?|book|part|#)\s*(\d+)\s*$',
      caseSensitive: false,
    );
    for (final n in activeNovels) {
      if (n.seriesId != null) continue;
      final match = volRegex.firstMatch(n.title.trim());
      if (match != null) {
        final key = match.group(1)!.trim().toLowerCase();
        grouped.putIfAbsent(key, () => []).add(n);
      }
    }
    var updatedCount = 0;
    final updatedNovels = List<Novel>.from(_novels);
    for (final entry in grouped.entries) {
      if (entry.value.length < 2) continue;
      final seriesId = 'series-${entry.key.replaceAll(RegExp(r'\W+'), '-')}';
      final seriesTitle =
          volRegex.firstMatch(entry.value.first.title.trim())!.group(1)!.trim();
      for (final n in entry.value) {
        final vol =
            int.tryParse(volRegex.firstMatch(n.title.trim())!.group(2) ?? '1') ?? 1;
        final i = updatedNovels.indexWhere((x) => x.id == n.id);
        if (i >= 0) {
          updatedNovels[i] = updatedNovels[i].copyWith(
            seriesId: seriesId,
            seriesTitle: seriesTitle,
            volumeNumber: vol,
          );
          updatedCount++;
        }
      }
    }
    if (updatedCount > 0) {
      _novels = updatedNovels;
      _commit();
    }
    return updatedCount;
  }

  Novel? pickRandomNovel({Random? random}) {
    final pool = activeNovels
        .where((n) => n.status != ReadingStatus.completed)
        .toList();
    final source = pool.isNotEmpty ? pool : activeNovels;
    if (source.isEmpty) return null;
    return source[(random ?? Random()).nextInt(source.length)];
  }

  /// Checks updates (simulating appending a new chapter without shifting completed status).
  void checkUpdatesForNovel(String novelId, {List<Chapter>? incomingChapters}) {
    final novel = novelById(novelId);
    if (novel == null) return;
    final nextIdx = novel.chapters.length;
    final fetched = incomingChapters ??
        [
          Chapter(
            id: '$novelId-ch-$nextIdx',
            index: nextIdx,
            title: 'Chapter ${nextIdx + 1}: New Dispatch',
            sourceUrl: '${novel.sourceUrl ?? "local"}/ch-${nextIdx + 1}',
            updatedAt: DateTime.now(),
            paragraphs: const [
              'A fresh dispatch arrived at the station just after midnight, bearing the wax seal of the outer harbor.',
              'Every reader who had paused at the previous finale now had another horizon waiting to open.',
            ],
          ),
        ];
    final merged = WebNovelImporter.mergeUpdatedChapters(novel, fetched);
    updateNovel(merged);
  }

  /// Exposes the shared importer so InAppBrowserScreen can reuse site adapters.
  WebNovelImporter get webImporter => _webImporter;

  /// Fetches real chapter paragraphs on demand for undownloaded web novel chapters.
  Future<Chapter> fetchChapterIfNeeded(
    String novelId,
    int chapterIndex, {
    bool force = false,
  }) async {
    final novel = novelById(novelId);
    if (novel == null || chapterIndex < 0 || chapterIndex >= novel.chapters.length) {
      throw const ImportException('Chapter not found.');
    }
    final existing = novel.chapters[chapterIndex];
    final hasRemoteUrl = existing.sourceUrl != null &&
        (existing.sourceUrl!.startsWith('http://') ||
            existing.sourceUrl!.startsWith('https://'));
    if (!hasRemoteUrl) return existing;
    if (!force && existing.isDownloaded && existing.paragraphs.isNotEmpty) {
      return existing;
    }

    final fetched = await _webImporter.fetchChapter(existing);
    final freshNovel = novelById(novelId);
    if (freshNovel == null || chapterIndex >= freshNovel.chapters.length) {
      return fetched;
    }
    final updatedChapters = List<Chapter>.from(freshNovel.chapters);
    updatedChapters[chapterIndex] = fetched;
    updateNovel(freshNovel.copyWith(chapters: updatedChapters));
    return fetched;
  }

  /// Checks whether [html] yields readable chapter paragraphs via the matching
  /// site adapter or Readability prose-density fallback.
  bool hasReadableChapterHtml(String html, String sourceUrl) {
    final uri = Uri.tryParse(sourceUrl) ?? Uri.parse('https://example.org');
    return _webImporter.parseChapterHtml(html, uri).isNotEmpty;
  }

  /// Extracts readable chapter paragraphs from live WebView-rendered HTML and
  /// saves them offline on [chapterIndex]. Returns `null` if no prose matched.
  Chapter? saveRenderedChapterHtml(
    String novelId,
    int chapterIndex,
    String html, {
    String? sourceUrl,
  }) {
    final novel = novelById(novelId);
    if (novel == null || chapterIndex < 0 || chapterIndex >= novel.chapters.length) {
      return null;
    }
    final existing = novel.chapters[chapterIndex];
    final effectiveUrl = sourceUrl ?? existing.sourceUrl ?? novel.sourceUrl ?? 'https://example.org';
    final uri = Uri.tryParse(effectiveUrl) ?? Uri.parse('https://example.org');
    final paragraphs = _webImporter.parseChapterHtml(html, uri);
    if (paragraphs.isEmpty) return null;

    final updated = existing.copyWith(
      paragraphs: paragraphs,
      isDownloaded: true,
      sourceUrl: existing.sourceUrl ?? sourceUrl,
      updatedAt: DateTime.now(),
    );
    final updatedChapters = List<Chapter>.from(novel.chapters);
    updatedChapters[chapterIndex] = updated;
    updateNovel(novel.copyWith(chapters: updatedChapters));
    return updated;
  }

  void cancelBatchDownload() {
    _batchDownloadCancelled = true;
  }

  /// Downloads pending web novel chapters sequentially with a polite delay.
  /// Pass `all: true` for unlimited full-novel downloads; call [cancelBatchDownload]
  /// anytime to stop gracefully without losing saved chapters.
  Future<({int downloaded, int failed, bool cancelled, String? lastError})>
      downloadChaptersBatch(
    String novelId, {
    int limit = 25,
    bool all = false,
    void Function(int done, int total)? onProgress,
  }) async {
    _batchDownloadCancelled = false;
    final novel = novelById(novelId);
    if (novel == null) {
      return (downloaded: 0, failed: 0, cancelled: false, lastError: null);
    }

    final pendingIndices = <int>[];
    for (var i = 0; i < novel.chapters.length; i++) {
      final ch = novel.chapters[i];
      final hasRemote = ch.sourceUrl != null &&
          (ch.sourceUrl!.startsWith('http://') ||
              ch.sourceUrl!.startsWith('https://'));
      if (hasRemote && (!ch.isDownloaded || ch.paragraphs.isEmpty)) {
        pendingIndices.add(i);
        if (!all && pendingIndices.length >= limit) break;
      }
    }

    var downloaded = 0;
    var failed = 0;
    var cancelled = false;
    String? lastError;
    for (var p = 0; p < pendingIndices.length; p++) {
      if (_batchDownloadCancelled) {
        cancelled = true;
        break;
      }
      final idx = pendingIndices[p];
      try {
        await fetchChapterIfNeeded(novelId, idx);
        downloaded++;
      } catch (e) {
        failed++;
        lastError = e.toString();
        if (lastError.contains('429') ||
            lastError.toLowerCase().contains('rate-limiting')) {
          cancelled = true;
          break;
        }
      }
      onProgress?.call(p + 1, pendingIndices.length);
      if (p + 1 < pendingIndices.length && !_batchDownloadCancelled) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
    }
    return (
      downloaded: downloaded,
      failed: failed,
      cancelled: cancelled,
      lastError: lastError,
    );
  }

  /// Re-fetches the real TOC and metadata from [novel.sourceUrl] and merges
  /// any new chapters while keeping reading position and Completed status intact.
  Future<({int added, String? error, bool skippedDemo})> refreshNovelFromSource(
    String novelId,
  ) async {
    final novel = novelById(novelId);
    if (novel == null) return (added: 0, error: 'Novel not found.', skippedDemo: false);
    final url = novel.sourceUrl?.trim() ?? '';
    if (url.isEmpty || (!url.startsWith('http://') && !url.startsWith('https://'))) {
      return (added: 0, error: null, skippedDemo: true);
    }

    try {
      final res = await _webImporter.importFromUrl(url);
      final fresh = novelById(novelId);
      if (fresh == null) return (added: 0, error: null, skippedDemo: false);

      final before = fresh.chapters.length;
      final merged = WebNovelImporter.mergeUpdatedChapters(
        fresh.copyWith(
          coverUrl: (fresh.coverUrl == null || fresh.coverUrl!.isEmpty)
              ? res.novel.coverUrl
              : fresh.coverUrl,
          author: (fresh.author.isEmpty || fresh.author == Uri.tryParse(url)?.host)
              ? res.novel.author
              : fresh.author,
          synopsis: fresh.synopsis.startsWith('Imported from ')
              ? res.novel.synopsis
              : fresh.synopsis,
        ),
        res.novel.chapters,
      );
      updateNovel(merged);
      return (
        added: merged.chapters.length - before,
        error: null,
        skippedDemo: false,
      );
    } catch (e) {
      return (added: 0, error: e.toString(), skippedDemo: false);
    }
  }

  /// Downloads and parses a remote public-domain EPUB (e.g., from Gutendex or
  /// Standard Ebooks) into the local offline library.
  Future<Novel> importEpubFromUrl(
    String epubUrl, {
    String? fallbackTitle,
    String? coverUrl,
    String? sourceUrl,
    String? sourceName,
  }) async {
    final uri = Uri.parse(epubUrl.trim());
    final novel = await _webImporter.fetchEpubAsNovel(
      uri,
      fallbackTitle: fallbackTitle,
      coverUrl: coverUrl,
      sourceUrl: sourceUrl,
      sourceName: sourceName,
    );
    return addImportedNovel(novel);
  }

  // --- Reading Progress & Chapter Read State ---

  void saveReadingPosition({
    required String novelId,
    required int chapterIndex,
    required int paragraphIndex,
    bool markOpened = true,
  }) {
    final novel = novelById(novelId);
    if (novel == null || novel.chapters.isEmpty) return;
    final clampedCh = chapterIndex.clamp(0, novel.chapters.length - 1);
    final ch = novel.chapters[clampedCh];
    final clampedP =
        ch.paragraphs.isEmpty ? 0 : paragraphIndex.clamp(0, ch.paragraphs.length - 1);
    final nextStatus =
        novel.status == ReadingStatus.completed ? ReadingStatus.completed : ReadingStatus.reading;
    updateNovel(
      novel.copyWith(
        lastChapterIndex: clampedCh,
        lastParagraphIndex: clampedP,
        lastReadAt: markOpened ? DateTime.now() : novel.lastReadAt,
        status: nextStatus,
        hasNewChapters: false,
      ),
    );
  }

  void setChapterRead(String novelId, int chapterIndex, bool isRead) {
    final novel = novelById(novelId);
    if (novel == null || chapterIndex < 0 || chapterIndex >= novel.chapters.length) {
      return;
    }
    final ch = novel.chapters[chapterIndex];
    final wasRead = ch.isRead;
    final updatedChapters = List<Chapter>.from(novel.chapters);
    updatedChapters[chapterIndex] = ch.copyWith(isRead: isRead);
    final allRead = updatedChapters.every((c) => c.isRead);
    updateNovel(
      novel.copyWith(
        chapters: updatedChapters,
        status: allRead ? ReadingStatus.completed : novel.status,
      ),
    );
    if (isRead && !wasRead) {
      recordReadingDelta(
        novelId: novelId,
        secondsRead: max(60, ch.estimatedMinutes() * 30),
        wordsRead: ch.wordCount,
        chaptersCompleted: 1,
      );
    }
  }

  void recordReadingDelta({
    String? novelId,
    int secondsRead = 0,
    int secondsListened = 0,
    int wordsRead = 0,
    int chaptersCompleted = 0,
    bool speedReadSession = false,
  }) {
    final now = DateTime.now();
    final today = GamificationService.dateKey(now);
    final daily = Map<String, DailyStat>.from(_activity.daily);
    final existing = daily[today] ?? DailyStat(dateKey: today);
    daily[today] = existing.copyWith(
      secondsRead: existing.secondsRead + secondsRead,
      secondsListened: existing.secondsListened + secondsListened,
      wordsRead: existing.wordsRead + wordsRead,
      chaptersCompleted: existing.chaptersCompleted + chaptersCompleted,
      lampLit: existing.lampLit || secondsRead >= 60 || secondsListened >= 60,
    );
    final deltaSecs = secondsRead + secondsListened;
    final hourly = Map<int, int>.from(_activity.hourlySeconds);
    if (deltaSecs > 0) {
      hourly[now.hour] = (hourly[now.hour] ?? 0) + deltaSecs;
    }
    final perNovel = Map<String, int>.from(_activity.novelSeconds);
    if (novelId != null && deltaSecs > 0) {
      perNovel[novelId] = (perNovel[novelId] ?? 0) + deltaSecs;
    }
    _activity = _activity.copyWith(
      daily: daily,
      hourlySeconds: hourly,
      novelSeconds: perNovel,
      speedReadSessions:
          _activity.speedReadSessions + (speedReadSession ? 1 : 0),
    );
    _commit();
  }

  // --- Discover Sources Directory ---

  void toggleSourceFavorite(String sourceId) {
    _sources = _sources
        .map((s) => s.id == sourceId ? s.copyWith(isFavorite: !s.isFavorite) : s)
        .toList();
    _commit();
  }

  void toggleSourceHidden(String sourceId) {
    _sources = _sources
        .map((s) => s.id == sourceId ? s.copyWith(isHidden: !s.isHidden) : s)
        .toList();
    _commit();
  }

  /// Toggles favorite for an existing source matching [url], or adds it as a
  /// favorited custom source if opened from an arbitrary URL in the browser.
  bool toggleOrAddFavoriteSource({required String url, String? name}) {
    final cleanUrl = url.trim();
    final uri = Uri.tryParse(cleanUrl);
    final domain =
        (uri != null && uri.host.isNotEmpty) ? uri.host.toLowerCase() : cleanUrl;
    final existingIdx = _sources.indexWhere(
      (s) =>
          s.baseUrl.toLowerCase() == cleanUrl.toLowerCase() ||
          (domain.isNotEmpty && s.domain.toLowerCase() == domain),
    );
    if (existingIdx >= 0) {
      final current = _sources[existingIdx];
      final nextFav = !current.isFavorite;
      _sources = [..._sources]..[existingIdx] = current.copyWith(isFavorite: nextFav);
      _commit();
      return nextFav;
    }
    final cleanName = (name != null && name.trim().isNotEmpty) ? name.trim() : domain;
    if (cleanName.isEmpty) return false;
    final item = SourceDirectoryItem(
      id: 'src-custom-${DateTime.now().microsecondsSinceEpoch}',
      name: cleanName,
      domain: domain,
      baseUrl: cleanUrl,
      badgeColorValue: 0xFF3E4C59,
      iconLetter: cleanName.substring(0, 1).toUpperCase(),
      isFavorite: true,
      isCustom: true,
    );
    _sources = [..._sources, item];
    _commit();
    return true;
  }

  bool isSourceFavoritedUrl(String url) {
    final cleanUrl = url.trim().toLowerCase();
    final uri = Uri.tryParse(cleanUrl);
    final domain = (uri != null && uri.host.isNotEmpty) ? uri.host : cleanUrl;
    return _sources.any(
      (s) =>
          s.isFavorite &&
          (s.baseUrl.toLowerCase() == cleanUrl ||
              (domain.isNotEmpty && s.domain.toLowerCase() == domain)),
    );
  }

  Novel addImportedNovel(Novel novel) {
    final placed = novel.copyWith(customOrder: _novels.length);
    _novels = [..._novels, placed];
    _commit();
    return placed;
  }

  void addCustomSource({
    required String name,
    required String baseUrl,
    int badgeColorValue = 0xFF3E4C59,
  }) {
    final cleanName = name.trim();
    final cleanUrl = baseUrl.trim();
    if (cleanName.isEmpty || cleanUrl.isEmpty) return;
    final uri = Uri.tryParse(cleanUrl);
    final domain = (uri != null && uri.host.isNotEmpty) ? uri.host : cleanUrl;
    final item = SourceDirectoryItem(
      id: 'src-custom-${DateTime.now().microsecondsSinceEpoch}',
      name: cleanName,
      domain: domain,
      baseUrl: cleanUrl,
      badgeColorValue: badgeColorValue,
      iconLetter: cleanName.substring(0, 1).toUpperCase(),
      isCustom: true,
    );
    _sources = [..._sources, item];
    _commit();
  }

  void deleteCustomSource(String sourceId) {
    _sources = _sources.where((s) => s.id != sourceId).toList();
    _commit();
  }

  int checkAllWebUpdates() {
    var updated = 0;
    for (final n in activeNovels) {
      if (n.sourceKind == SourceKind.webNovel) {
        final before = n.chapters.length;
        checkUpdatesForNovel(n.id);
        final after = novelById(n.id)?.chapters.length ?? before;
        if (after > before) updated += (after - before);
      }
    }
    return updated;
  }

  // --- Text Processing, Term Replacement & Translation ---

  List<TermRule> termsForNovel(String novelId) =>
      _termRules.where((t) => t.novelId == novelId).toList();

  String applyTerms(String novelId, String text) =>
      TermReplacer.apply(text, termsForNovel(novelId));

  void addTermRule(TermRule rule) {
    _termRules = [..._termRules, rule];
    _commit();
  }

  void updateTermRule(TermRule updated) {
    final idx = _termRules.indexWhere((r) => r.id == updated.id);
    if (idx < 0) return;
    _termRules = [..._termRules]..[idx] = updated;
    _commit();
  }

  void deleteTermRule(String id) {
    _termRules = _termRules.where((r) => r.id != id).toList();
    _commit();
  }

  int importTermsTxt(String novelId, String rawTxt) {
    final parsed = TermReplacer.parseTxt(rawTxt, novelId: novelId);
    if (parsed.isEmpty) return 0;
    _termRules = [..._termRules, ...parsed];
    _commit();
    return parsed.length;
  }

  String exportTermsTxt(String novelId) =>
      TermReplacer.exportTxt(termsForNovel(novelId));

  List<GlossaryEntry> glossaryForNovel(String novelId) =>
      _glossary.where((g) => g.novelId == novelId).toList();

  void addGlossaryEntry(GlossaryEntry entry) {
    _glossary = [..._glossary, entry];
    _commit();
  }

  void updateGlossaryEntry(GlossaryEntry updated) {
    final idx = _glossary.indexWhere((g) => g.id == updated.id);
    if (idx < 0) return;
    _glossary = [..._glossary]..[idx] = updated;
    _commit();
  }

  void deleteGlossaryEntries(Iterable<String> ids) {
    final set = ids.toSet();
    _glossary = _glossary.where((g) => !set.contains(g.id)).toList();
    _commit();
  }

  Future<String> translateParagraph({
    required String novelId,
    required int chapterIndex,
    required int paragraphIndex,
    bool polish = false,
  }) async {
    final novel = novelById(novelId);
    if (novel == null || chapterIndex >= novel.chapters.length) return '';
    final ch = novel.chapters[chapterIndex];
    if (paragraphIndex >= ch.paragraphs.length) return '';
    final raw = applyTerms(novelId, ch.paragraphs[paragraphIndex]);
    final res = await _translationService.translateParagraph(
      raw,
      settings: _settings,
      glossary: glossaryForNovel(novelId),
      polish: polish,
      instructions: _settings.translationInstructions,
    );
    final nextMap = Map<int, String>.from(ch.translatedParagraphs)
      ..[paragraphIndex] = res.translatedText;
    final nextChapters = List<Chapter>.from(novel.chapters);
    nextChapters[chapterIndex] = ch.copyWith(translatedParagraphs: nextMap);
    updateNovel(novel.copyWith(chapters: nextChapters));
    return res.translatedText;
  }

  /// Translates (or polishes) all paragraphs in [chapterIndex], saving progress
  /// into [Chapter.translatedParagraphs]. Returns number of translated paragraphs.
  Future<int> translateChapter({
    required String novelId,
    required int chapterIndex,
    bool polish = false,
    bool offlineOnly = false,
    String? targetLanguage,
    void Function(int done, int total)? onProgress,
  }) async {
    final novel = novelById(novelId);
    if (novel == null || chapterIndex < 0 || chapterIndex >= novel.chapters.length) {
      return 0;
    }
    final ch = novel.chapters[chapterIndex];
    if (ch.paragraphs.isEmpty) return 0;

    final nextMap = Map<int, String>.from(ch.translatedParagraphs);
    final glossary = glossaryForNovel(novelId);
    final total = ch.paragraphs.length;
    var done = 0;

    for (var i = 0; i < total; i++) {
      final raw = applyTerms(novelId, ch.paragraphs[i]);
      if (raw.trim().isEmpty) {
        done++;
        onProgress?.call(done, total);
        continue;
      }
      final res = await _translationService.translateParagraph(
        raw,
        settings: _settings,
        glossary: glossary,
        polish: polish,
        offlineOnly: offlineOnly,
        targetLanguageOverride: targetLanguage,
        instructions: _settings.translationInstructions,
      );
      nextMap[i] = res.translatedText;
      done++;
      onProgress?.call(done, total);
    }

    final latest = novelById(novelId);
    if (latest != null && chapterIndex < latest.chapters.length) {
      final updatedChapters = List<Chapter>.from(latest.chapters);
      updatedChapters[chapterIndex] =
          latest.chapters[chapterIndex].copyWith(translatedParagraphs: nextMap);
      updateNovel(latest.copyWith(chapters: updatedChapters));
    }
    return done;
  }

  Future<String> summarizeChapter({
    required String novelId,
    required int chapterIndex,
    bool offlineOnly = false,
  }) async {
    final novel = novelById(novelId);
    if (novel == null || chapterIndex < 0 || chapterIndex >= novel.chapters.length) {
      return 'Chapter not found.';
    }
    final ch = novel.chapters[chapterIndex];
    return _translationService.summarizeChapter(
      chapterTitle: ch.title,
      paragraphs: ch.paragraphs,
      settings: _settings,
      offlineOnly: offlineOnly,
    );
  }

  Future<void> translateNovelTitle(String novelId) async {
    final novel = novelById(novelId);
    if (novel == null) return;
    final g = glossaryForNovel(novelId);
    final titleRes = await _translationService.translateParagraph(
      novel.title,
      settings: _settings,
      glossary: g,
    );
    final synRes = await _translationService.translateParagraph(
      novel.synopsis,
      settings: _settings,
      glossary: g,
    );
    updateNovel(
      novel.copyWith(
        translatedTitle: titleRes.translatedText,
        translatedSynopsis: synRes.translatedText,
        showTranslatedTitle: true,
      ),
    );
  }

  void removeTranslatedTitle(String novelId) {
    final novel = novelById(novelId);
    if (novel == null) return;
    updateNovel(
      novel.copyWith(
        clearTranslatedTitle: true,
        clearTranslatedSynopsis: true,
        showTranslatedTitle: false,
      ),
    );
  }

  // --- Characters ---

  void upsertCharacter(String novelId, CharacterNote note) {
    final novel = novelById(novelId);
    if (novel == null) return;
    final list = List<CharacterNote>.from(novel.characters);
    final idx = list.indexWhere((c) => c.id == note.id);
    if (idx >= 0) {
      list[idx] = note;
    } else {
      list.add(note);
    }
    updateNovel(novel.copyWith(characters: list));
  }

  void deleteCharacter(String novelId, String charId) {
    final novel = novelById(novelId);
    if (novel == null) return;
    updateNovel(
      novel.copyWith(
        characters: novel.characters.where((c) => c.id != charId).toList(),
      ),
    );
  }

  // --- Highlights, Bookmarks, Chapter Notes ---

  void addHighlight({
    required String novelId,
    required int chapterIndex,
    required int paragraphIndex,
    required String quote,
    required HighlightColor color,
    String note = '',
  }) {
    final hl = Highlight(
      id: 'hl-${DateTime.now().microsecondsSinceEpoch}',
      novelId: novelId,
      chapterIndex: chapterIndex,
      paragraphIndex: paragraphIndex,
      quote: quote.trim(),
      color: color,
      note: note.trim(),
      createdAt: DateTime.now(),
    );
    _highlights = [hl, ..._highlights];
    _commit();
  }

  void updateHighlight(Highlight updated) {
    final idx = _highlights.indexWhere((h) => h.id == updated.id);
    if (idx < 0) return;
    _highlights = [..._highlights]..[idx] = updated;
    _commit();
  }

  void deleteHighlight(String id) {
    _highlights = _highlights.where((h) => h.id != id).toList();
    _commit();
  }

  void addBookmark({
    required String novelId,
    required int chapterIndex,
    required int paragraphIndex,
    required String label,
    String preview = '',
  }) {
    final bm = Bookmark(
      id: 'bm-${DateTime.now().microsecondsSinceEpoch}',
      novelId: novelId,
      chapterIndex: chapterIndex,
      paragraphIndex: paragraphIndex,
      label: label.trim().isEmpty ? 'Bookmark' : label.trim(),
      preview: preview,
      createdAt: DateTime.now(),
    );
    _bookmarks = [bm, ..._bookmarks];
    _commit();
  }

  void deleteBookmark(String id) {
    _bookmarks = _bookmarks.where((b) => b.id != id).toList();
    _commit();
  }

  ChapterNote? getChapterNote(String novelId, int chapterIndex) {
    final key = '$novelId::$chapterIndex';
    for (final n in _chapterNotes) {
      if (n.key == key) return n;
    }
    return null;
  }

  void saveChapterNote(String novelId, int chapterIndex, String text) {
    final key = '$novelId::$chapterIndex';
    final remaining = _chapterNotes.where((n) => n.key != key).toList();
    if (text.trim().isNotEmpty) {
      remaining.add(
        ChapterNote(
          novelId: novelId,
          chapterIndex: chapterIndex,
          text: text.trim(),
          updatedAt: DateTime.now(),
        ),
      );
    }
    _chapterNotes = remaining;
    _commit();
  }

  String exportNotebookMarkdown(String novelId) {
    final novel = novelById(novelId);
    if (novel == null) return '';
    final buf = StringBuffer('# ${novel.displayTitle} — Notebook\n')
      ..writeln('_by ${novel.author}_\n');

    final hls = _highlights.where((h) => h.novelId == novelId).toList();
    if (hls.isNotEmpty) {
      buf.writeln('## Highlights');
      for (final h in hls) {
        final chTitle = h.chapterIndex < novel.chapters.length
            ? novel.chapters[h.chapterIndex].title
            : 'Chapter ${h.chapterIndex + 1}';
        buf.writeln('- **[${h.color.label}]** ($chTitle): "${h.quote}"');
        if (h.note.isNotEmpty) buf.writeln('  - Note: ${h.note}');
      }
      buf.writeln();
    }

    final bms = _bookmarks.where((b) => b.novelId == novelId).toList();
    if (bms.isNotEmpty) {
      buf.writeln('## Bookmarks');
      for (final b in bms) {
        buf.writeln('- **${b.label}** (Chapter ${b.chapterIndex + 1})');
      }
      buf.writeln();
    }

    final notes = _chapterNotes.where((n) => n.novelId == novelId).toList()
      ..sort((a, b) => a.chapterIndex.compareTo(b.chapterIndex));
    if (notes.isNotEmpty) {
      buf.writeln('## Chapter Notes');
      for (final n in notes) {
        buf.writeln('### Chapter ${n.chapterIndex + 1}\n${n.text}\n');
      }
    }
    return buf.toString();
  }

  // --- Vocabulary Flashcards ---

  void addVocabCard({
    required String word,
    required String definition,
    String partOfSpeech = '',
    String contextSentence = '',
    String? novelId,
  }) {
    final clean = word.trim();
    if (clean.isEmpty) return;
    if (_vocab.any((v) => v.word.toLowerCase() == clean.toLowerCase())) return;
    final card = VocabCard(
      id: 'vc-${DateTime.now().microsecondsSinceEpoch}',
      word: clean,
      definition: definition.trim(),
      partOfSpeech: partOfSpeech,
      contextSentence: contextSentence,
      novelId: novelId,
      createdAt: DateTime.now(),
    );
    _vocab = [card, ..._vocab];
    _commit();
  }

  void reviewVocabCard(String id, {required int quality}) {
    // quality: 0 = Again, 1 = Good, 2 = Easy
    final idx = _vocab.indexWhere((v) => v.id == id);
    if (idx < 0) return;
    final card = _vocab[idx];
    final nextMastery = quality == 0
        ? 0
        : (card.masteryLevel + quality).clamp(0, 5);
    final days = quality == 0 ? 0 : (nextMastery * 2);
    _vocab = [..._vocab]
      ..[idx] = card.copyWith(
        reviews: card.reviews + 1,
        masteryLevel: nextMastery,
        nextReviewAt: DateTime.now().add(Duration(days: days)),
      );
    _activity = _activity.copyWith(vocabReviews: _activity.vocabReviews + 1);
    _commit();
  }

  void deleteVocabCard(String id) {
    _vocab = _vocab.where((v) => v.id != id).toList();
    _commit();
  }

  // --- Text-to-Speech & Sleep Timer ---

  void startTts({
    required String novelId,
    required int chapterIndex,
    int paragraphIndex = 0,
    int wordIndex = 0,
  }) {
    final novel = novelById(novelId);
    if (novel == null || novel.chapters.isEmpty) return;
    final chIdx = chapterIndex.clamp(0, novel.chapters.length - 1);
    final ch = novel.chapters[chIdx];
    if (ch.paragraphs.isEmpty) return;
    final pIdx = paragraphIndex.clamp(0, ch.paragraphs.length - 1);

    _ttsNovelId = novelId;
    _ttsChapterIndex = chIdx;
    _ttsParagraphIndex = pIdx;
    _ttsWordIndex = wordIndex;
    _ttsPlaying = true;
    _ttsSessionStart ??= DateTime.now();

    final rawPara = applyTerms(novelId, ch.paragraphs[pIdx]);
    final spokenText = (pIdx == 0 &&
            _settings.ttsReadChapterTitles &&
            !rawPara.toLowerCase().startsWith(ch.title.toLowerCase()))
        ? '${ch.title}. $rawPara'
        : rawPara;
    _ttsSpokenText = spokenText;

    final selectedVoice = VoiceCatalog.resolveForParagraph(
      rawPara,
      defaultVoiceId: _settings.selectedVoiceId,
      sameVoiceForAll: _settings.ttsSameVoiceForAll,
      characters: novel.characters,
    );

    if (NativeTtsBridge.isSupportedPlatform) {
      unawaited(
        _nativeTts
            .speak(
          text: spokenText,
          rate: _settings.ttsRate,
          voiceProfileId: _settings.selectedVoiceId.startsWith('device::')
              ? _settings.selectedVoiceId
              : selectedVoice.id,
        )
            .then((started) {
          _nativeTtsActive = started;
          if (!started &&
              _ttsPlaying &&
              _ttsNovelId == novelId &&
              _ttsChapterIndex == chIdx &&
              _ttsParagraphIndex == pIdx) {
            _tts.startParagraph(
              paragraphIndex: pIdx,
              text: spokenText,
              startWord: wordIndex,
              rate: _settings.ttsRate,
              paragraphPauseMs: _settings.ttsParagraphPauseMs,
            );
          }
        }),
      );
    } else {
      _nativeTtsActive = false;
      _tts.startParagraph(
        paragraphIndex: pIdx,
        text: spokenText,
        startWord: wordIndex,
        rate: _settings.ttsRate,
        paragraphPauseMs: _settings.ttsParagraphPauseMs,
      );
    }
    saveReadingPosition(
      novelId: novelId,
      chapterIndex: chIdx,
      paragraphIndex: pIdx,
    );
    notifyListeners();
  }

  void pauseTts() {
    _flushListenDuration();
    _ttsPlaying = false;
    _tts.pause();
    if (_nativeTtsActive) {
      unawaited(_nativeTts.pause());
    }
    notifyListeners();
  }

  void resumeTts() {
    final novelId = _ttsNovelId ?? mostRecentNovel?.id;
    if (novelId == null) return;
    startTts(
      novelId: novelId,
      chapterIndex: _ttsChapterIndex,
      paragraphIndex: _ttsParagraphIndex,
      wordIndex: _ttsWordIndex,
    );
  }

  void stopTts() {
    _flushListenDuration();
    _ttsPlaying = false;
    _tts.pause();
    if (_nativeTtsActive) {
      unawaited(_nativeTts.stop());
      _nativeTtsActive = false;
    }
    _ttsNovelId = null;
    notifyListeners();
  }

  void skipTtsParagraph(int delta) {
    final novelId = _ttsNovelId;
    if (novelId == null) return;
    final novel = novelById(novelId);
    if (novel == null) return;
    final ch = novel.chapters[_ttsChapterIndex];
    final nextP = _ttsParagraphIndex + delta;
    if (nextP >= 0 && nextP < ch.paragraphs.length) {
      startTts(novelId: novelId, chapterIndex: _ttsChapterIndex, paragraphIndex: nextP);
    } else if (nextP >= ch.paragraphs.length && _ttsChapterIndex + 1 < novel.chapters.length) {
      startTts(novelId: novelId, chapterIndex: _ttsChapterIndex + 1, paragraphIndex: 0);
    } else if (nextP < 0 && _ttsChapterIndex > 0) {
      final prevCh = novel.chapters[_ttsChapterIndex - 1];
      startTts(
        novelId: novelId,
        chapterIndex: _ttsChapterIndex - 1,
        paragraphIndex: max(0, prevCh.paragraphs.length - 1),
      );
    }
  }

  void setSleepTimer(SleepTimerConfig config) {
    _sleepTimer = config;
    _tts.configureSleepTimer(config);
    notifyListeners();
  }

  VoiceProfile currentVoiceForCurrentParagraph() {
    if (_settings.selectedVoiceId.startsWith('device::')) {
      final parts = _settings.selectedVoiceId.split('::');
      final name = parts.length >= 2 && parts[1].isNotEmpty ? parts[1] : 'Device voice';
      final locale = parts.length >= 3 && parts[2].isNotEmpty ? parts[2] : 'system';
      return VoiceProfile(
        id: _settings.selectedVoiceId,
        name: name,
        languageCode: locale,
        languageLabel: locale,
        gender: VoiceGender.neutral,
        style: 'On-device voice',
        sizeMb: 0,
      );
    }
    final novel = _ttsNovelId != null ? novelById(_ttsNovelId!) : null;
    if (novel == null || _ttsChapterIndex >= novel.chapters.length) {
      return VoiceCatalog.byId(_settings.selectedVoiceId);
    }
    final ch = novel.chapters[_ttsChapterIndex];
    if (_ttsParagraphIndex >= ch.paragraphs.length) {
      return VoiceCatalog.byId(_settings.selectedVoiceId);
    }
    return VoiceCatalog.resolveForParagraph(
      ch.paragraphs[_ttsParagraphIndex],
      defaultVoiceId: _settings.selectedVoiceId,
      sameVoiceForAll: _settings.ttsSameVoiceForAll,
      characters: novel.characters,
    );
  }

  void _handleTtsWordTick(int paragraphIndex, int wordIndex) {
    _ttsParagraphIndex = paragraphIndex;
    _ttsWordIndex = wordIndex;
    notifyListeners();
  }

  void _handleTtsParagraphEnd(int paragraphIndex) {
    final novelId = _ttsNovelId;
    if (novelId == null) return;
    final novel = novelById(novelId);
    if (novel == null) return;
    final ch = novel.chapters[_ttsChapterIndex];
    if (paragraphIndex + 1 < ch.paragraphs.length) {
      startTts(
        novelId: novelId,
        chapterIndex: _ttsChapterIndex,
        paragraphIndex: paragraphIndex + 1,
      );
    } else if (_ttsChapterIndex + 1 < novel.chapters.length &&
        _settings.ttsAutoAdvance) {
      if (_tts.notifyChapterAdvanced()) {
        _sleepTimer = const SleepTimerConfig.off();
        return;
      }
      setChapterRead(novelId, _ttsChapterIndex, true);
      startTts(
        novelId: novelId,
        chapterIndex: _ttsChapterIndex + 1,
        paragraphIndex: 0,
      );
    } else {
      setChapterRead(novelId, _ttsChapterIndex, true);
      pauseTts();
    }
  }

  // --- AI Provider Test, Storage Cache & History Helpers ---

  Future<String> testAiProvider(ReaderSettings candidate) =>
      _translationService.testProviderConnection(candidate);

  int _clearedImageCacheOverride = 0;

  int get imageCacheCount {
    if (_clearedImageCacheOverride == -1) return 0;
    return activeNovels.length * 4;
  }

  int get imageCacheBytes {
    if (_clearedImageCacheOverride == -1) return 0;
    return activeNovels.length * 64 * 1024;
  }

  int novelStorageBytes(Novel novel) {
    var chars = 0;
    for (final ch in novel.chapters) {
      for (final p in ch.paragraphs) {
        chars += p.length;
      }
      for (final t in ch.translatedParagraphs.values) {
        chars += t.length;
      }
    }
    return chars;
  }

  int get totalNovelStorageBytes =>
      activeNovels.fold<int>(0, (sum, n) => sum + novelStorageBytes(n));

  int get totalCachedStorageBytes => totalNovelStorageBytes + imageCacheBytes;

  void clearImageCache() {
    _clearedImageCacheOverride = -1;
    notifyListeners();
  }

  /// Clears cached translation text and optional read chapter bodies outside protected annotations.
  int clearNovelCachedData(String novelId) {
    final novel = novelById(novelId);
    if (novel == null) return 0;
    final protectedCh = {
      for (final h in _highlights.where((h) => h.novelId == novelId))
        h.chapterIndex,
      for (final b in _bookmarks.where((b) => b.novelId == novelId))
        b.chapterIndex,
    };
    var cleared = 0;
    final nextChapters = <Chapter>[];
    for (final ch in novel.chapters) {
      if (ch.translatedParagraphs.isNotEmpty && !protectedCh.contains(ch.index)) {
        for (final t in ch.translatedParagraphs.values) {
          cleared += t.length;
        }
        nextChapters.add(ch.copyWith(translatedParagraphs: const {}));
      } else {
        nextChapters.add(ch);
      }
    }
    if (cleared > 0) {
      updateNovel(novel.copyWith(chapters: nextChapters));
    }
    return cleared;
  }

  void clearAllCaches() {
    clearImageCache();
    for (final n in List<Novel>.from(activeNovels)) {
      clearNovelCachedData(n.id);
    }
  }

  /// Counts read chapters eligible for pruning while keeping the last [keep]
  /// and always preserving chapters with highlights or bookmarks.
  int eligibleReadChaptersToPrune(String novelId) {
    final keep = _settings.removeReadChaptersKeep;
    if (keep <= 0) return 0;
    final novel = novelById(novelId);
    if (novel == null) return 0;
    final protectedCh = {
      for (final h in _highlights.where((h) => h.novelId == novelId))
        h.chapterIndex,
      for (final b in _bookmarks.where((b) => b.novelId == novelId))
        b.chapterIndex,
    };
    final read = novel.chapters
        .where((c) => c.isRead && c.index < novel.lastChapterIndex)
        .toList();
    if (read.length <= keep) return 0;
    final candidates = read.sublist(0, read.length - keep);
    return candidates.where((c) => !protectedCh.contains(c.index)).length;
  }

  void restoreAllRemovedNovels() {
    _novels = _novels.map((n) => n.isRemoved ? n.copyWith(isRemoved: false) : n).toList();
    _lastRemovedNovelId = null;
    _commit();
  }

  void clearHistoryTimestamps() {
    _novels = _novels.map((n) => n.isRemoved ? n : n.copyWith(clearLastReadAt: true)).toList();
    _commit();
  }

  void _handleSleepTimerExpired() {
    _flushListenDuration();
    _ttsPlaying = false;
    _sleepTimer = const SleepTimerConfig.off();
    notifyListeners();
  }

  void _flushListenDuration() {
    if (_ttsSessionStart == null) return;
    final secs = DateTime.now().difference(_ttsSessionStart!).inSeconds;
    _ttsSessionStart = null;
    if (secs >= 5) {
      recordReadingDelta(secondsListened: secs);
    }
  }

  // --- Backup & Restore ---

  String exportBackupJson({BackupScope scope = BackupScope.full}) {
    final filteredNovels = switch (scope) {
      BackupScope.full => _novels,
      BackupScope.novelsOnly =>
        _novels.where((n) => n.sourceKind == SourceKind.webNovel).toList(),
      BackupScope.booksOnly =>
        _novels.where((n) => n.sourceKind != SourceKind.webNovel).toList(),
    };
    _activity = _activity.copyWith(backupsCreated: _activity.backupsCreated + 1);
    final backup = AppBackup(
      exportedAt: DateTime.now(),
      scope: scope,
      novels: filteredNovels,
      categories: _categories,
      highlights: _highlights,
      bookmarks: _bookmarks,
      chapterNotes: _chapterNotes,
      termRules: _termRules,
      glossary: _glossary,
      vocab: _vocab,
      activity: _activity,
      settings: _settings,
    );
    _commit();
    return BackupService.encodeBackup(backup);
  }

  void _handleNativeWordRange(int startOffset, int endOffset, String word) {
    if (!_ttsPlaying) return;
    if (_ttsSpokenText.isEmpty) return;
    final prefix = _ttsSpokenText.substring(
      0,
      startOffset.clamp(0, _ttsSpokenText.length),
    );
    final wordIdx = prefix.trim().isEmpty
        ? 0
        : prefix.trim().split(RegExp(r'\s+')).length;
    _ttsWordIndex = wordIdx;
    notifyListeners();
  }

  void _handleNativeComplete() {
    if (!_ttsPlaying) return;
    _handleTtsParagraphEnd(_ttsParagraphIndex);
  }

  AppBackup _buildBackup({BackupScope scope = BackupScope.full}) {
    final filteredNovels = switch (scope) {
      BackupScope.full => _novels,
      BackupScope.novelsOnly =>
        _novels.where((n) => n.sourceKind == SourceKind.webNovel).toList(),
      BackupScope.booksOnly =>
        _novels.where((n) => n.sourceKind != SourceKind.webNovel).toList(),
    };
    return AppBackup(
      exportedAt: DateTime.now(),
      scope: scope,
      novels: filteredNovels,
      categories: _categories,
      highlights: _highlights,
      bookmarks: _bookmarks,
      chapterNotes: _chapterNotes,
      termRules: _termRules,
      glossary: _glossary,
      vocab: _vocab,
      sources: _sources,
      activity: _activity,
      settings: _settings,
    );
  }

  void _applyBackup(AppBackup backup, {required RestoreMode mode}) {
    final current = RestoreSnapshot(
      novels: _novels,
      categories: _categories,
      highlights: _highlights,
      bookmarks: _bookmarks,
      chapterNotes: _chapterNotes,
      termRules: _termRules,
      glossary: _glossary,
      vocab: _vocab,
      activity: _activity,
      settings: _settings,
    );
    final next = BackupService.applyBackup(
      current: current,
      backup: backup,
      mode: mode,
    );
    _novels = next.novels;
    _categories = next.categories;
    _highlights = next.highlights;
    _bookmarks = next.bookmarks;
    _chapterNotes = next.chapterNotes;
    _termRules = next.termRules;
    _glossary = next.glossary;
    _vocab = next.vocab;
    _activity = next.activity;
    _settings = next.settings;
    _commit();
  }

  Future<String> exportEncryptedBackup(
    String passphrase, {
    BackupScope scope = BackupScope.full,
  }) async {
    _activity = _activity.copyWith(backupsCreated: _activity.backupsCreated + 1);
    final backup = _buildBackup(scope: scope);
    final encrypted = await _syncService.encryptBackup(backup, passphrase);
    _commit();
    return encrypted;
  }

  Future<void> importEncryptedBackup(
    String envelopeJson, {
    required String passphrase,
    required RestoreMode mode,
  }) async {
    final backup = await _syncService.decryptBackup(envelopeJson, passphrase);
    _applyBackup(backup, mode: mode);
  }

  Future<void> pushEncryptedSync({
    required Uri endpoint,
    required String passphrase,
    String? authHeader,
  }) async {
    _activity = _activity.copyWith(backupsCreated: _activity.backupsCreated + 1);
    final backup = _buildBackup();
    await _syncService.pushToEndpoint(
      endpoint: endpoint,
      passphrase: passphrase,
      backup: backup,
      bearerOrBasicAuth: authHeader,
    );
    _commit();
  }

  Future<void> pullEncryptedSync({
    required Uri endpoint,
    required String passphrase,
    required RestoreMode mode,
    String? authHeader,
  }) async {
    final backup = await _syncService.pullFromEndpoint(
      endpoint: endpoint,
      passphrase: passphrase,
      bearerOrBasicAuth: authHeader,
    );
    _applyBackup(backup, mode: mode);
  }

  void restoreBackupJson(String jsonString, {required RestoreMode mode}) {
    final backup = BackupService.decodeBackup(jsonString);
    _applyBackup(backup, mode: mode);
  }

  @override
  void dispose() {
    _tts.dispose();
    unawaited(_nativeTts.stop());
    super.dispose();
  }
}
