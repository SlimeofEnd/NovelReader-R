enum ReaderThemePreset {
  light('Light'),
  sage('Sage'),
  sepia('Sepia'),
  dark('Dark'),
  voidDark('Void'),
  amoled('True Black'),
  eink('E-ink'),
  system('System'),
  custom('Custom');

  const ReaderThemePreset(this.label);
  final String label;
}

enum ReadingMode {
  scroll('Scroll'),
  pages('Pages'),
  curl('Paper Curl'),
  dualPage('Dual Page');

  const ReadingMode(this.label);
  final String label;
}

enum ReaderFontOption {
  serif('Newsreader', 'serif'),
  lora('Lora', 'serif'),
  georgia('Georgia', 'Georgia'),
  sans('Clean Sans', 'sans-serif'),
  humanist('Humanist', 'sans-serif'),
  mono('Mono', 'monospace');

  const ReaderFontOption(this.label, this.familyName);
  final String label;
  final String familyName;
}

enum AppTabId {
  library('Library'),
  discover('Discover'),
  stats('Stats'),
  settings('Settings'),
  notebook('Notebook'),
  vocab('Vocab'),
  audio('Listen');

  const AppTabId(this.label);
  final String label;
}

enum RankDisplayStyle {
  journey('Reader\'s Journey'),
  cultivation('Cultivation'),
  off('Off');

  const RankDisplayStyle(this.label);
  final String label;
}

enum TranslationProviderKind {
  offlineDemo('Offline Glossary / Demo'),
  openAiCompatible('OpenAI-Compatible (BYOK)'),
  gemini('Google Gemini (BYOK)'),
  deepseek('DeepSeek (BYOK)'),
  groq('Groq (BYOK)');

  const TranslationProviderKind(this.label);
  final String label;
}

class ReaderSettings {
  const ReaderSettings({
    this.themePreset = ReaderThemePreset.dark,
    this.customBackground = 0xFF1D2228,
    this.customText = 0xFFEAE6DF,
    this.accentColorValue = 0xFFD4A36A,
    this.fontOption = ReaderFontOption.serif,
    this.fontSize = 18.0,
    this.lineHeight = 1.65,
    this.paragraphSpacing = 16.0,
    this.horizontalMargin = 24.0,
    this.verticalMargin = 20.0,
    this.justifyText = false,
    this.readingMode = ReadingMode.scroll,
    this.dropCap = true,
    this.italicDialogue = true,
    this.showHeaderFooter = true,
    this.showStatusStrip = true,
    this.showReadingLamp = true,
    this.autoTurnEnabled = false,
    this.autoTurnSeconds = 20,
    this.tapScrollFraction = 0.78,
    this.speedReadWpm = 300,
    this.ttsRate = 1.0,
    this.ttsParagraphPauseMs = 350,
    this.ttsAutoAdvance = true,
    this.ttsPlayAlongsideOtherAudio = false,
    this.ttsOpenPlayerOnListen = false,
    this.ttsTapToJump = false,
    this.ttsDimOtherParagraphs = false,
    this.ttsHighlightWord = true,
    this.ttsReadChapterTitles = true,
    this.ttsSameVoiceForAll = false,
    this.selectedVoiceId = 'en-heart-neural',
    this.ambientRain = 0.0,
    this.ambientFireplace = 0.0,
    this.ambientPiano = 0.0,
    this.ambientDucking = true,
    this.bilingualMode = false,
    this.manualGlossaryOnly = true,
    this.translationProvider = TranslationProviderKind.offlineDemo,
    this.translationApiEndpoint = '',
    this.translationModel = '',
    this.translationApiKey = '',
    this.aiReasoningEffort = 'default',
    this.targetLanguage = 'English',
    this.dailyGoalMinutes = 20,
    this.floatingTabBar = true,
    this.swipeBetweenTabs = true,
    this.pullDownToSearch = true,
    this.visibleTabs = const [
      AppTabId.library,
      AppTabId.discover,
      AppTabId.stats,
      AppTabId.settings,
    ],
    this.startupCategoryId,
    this.appLanguage = 'System default',
    this.appIconVariant = 'Classic Amber',
    this.amoledBlack = false,
    this.einkHighContrast = false,
    this.visualEffectsLevel = 'automatic',
    this.seasonalDecorations = false,
    this.readerDisplayName = 'Local Reader',
    this.resumeOnLaunch = true,
    this.wifiOnlyDownloads = true,
    this.downloadAheadChapters = 0,
    this.removeReadChaptersKeep = 0,
    this.autoDownloadNewChapters = false,
    this.openBookAfterImport = true,
    this.autoDownloadAhead = false,
    this.notificationsEnabled = true,
    this.notifyDownloadComplete = true,
    this.notifyReadingReminders = false,
    this.notifyNewChapters = true,
    this.paragraphIndent = false,
    this.clockPosition = 'top',
    this.showBatteryInReader = false,
    this.swipeToChangeChapter = true,
    this.pinchToResizeText = true,
    this.twoFingerTapAction = 'off',
    this.twoFingerSwipeAction = 'off',
    this.volumeKeysAction = 'off',
    this.tapBarsCount = 1,
    this.holdSelectedTextAction = 'off',
    this.vocabTextScale = 1.0,
    this.rankDisplayStyle = RankDisplayStyle.journey,
    this.ttsVoiceSource = 'device',
    this.ttsDeviceVoiceTier = 'system',
    this.ttsSentencePauseCustom = false,
    this.ttsSentencePauseMs = 300,
    this.ttsParagraphPauseCustom = false,
    this.ttsFollowPosition = 'center',
    this.ambientEnabled = false,
    this.ambientMusicEnabled = false,
    this.ambientStartWithReader = false,
    this.ambientShuffleMusic = false,
    this.showHighlightColorsInToolbar = true,
    this.toolbarActionsPrimary = const [
      'copy',
      'translate',
      'search',
      'listen',
      'pronounce',
    ],
    this.toolbarActionsOverflow = const [
      'dictionary',
      'lookup',
      'character',
      'speak',
      'speed',
      'replace',
    ],
    this.toolbarActionsHidden = const [],
    this.showCoverRibbons = true,
    this.keepCurrentReadInGrid = false,
    this.stackSeries = true,
    this.mergeDuplicateNovels = false,
    this.matchDeviceTheme = false,
    this.showChapterEndNote = true,
    this.showPageChapterLine = true,
    this.showPageNumber = true,
    this.chapterLengthMode = 'off',
    this.keepToolbarForScreenReader = true,
    this.infiniteScroll = true,
    this.tapZonesMode = 'bottom',
    this.readerBackgroundTexture = 'none',
    this.pageEffect = 'slide',
    this.vibrateOnPageTurn = false,
    this.autoTranslateChapters = false,
    this.translationInstructions = '',
    this.translationMode = 'translate',
    this.adBlockEnabled = true,
    this.adBlockDisabledHosts = const [],
    this.disabledPluginIds = const [],
    this.customPluginManifests = const [],
  });

  final ReaderThemePreset themePreset;
  final int customBackground;
  final int customText;
  final int accentColorValue;
  final ReaderFontOption fontOption;
  final double fontSize;
  final double lineHeight;
  final double paragraphSpacing;
  final double horizontalMargin;
  final double verticalMargin;
  final bool justifyText;
  final ReadingMode readingMode;
  final bool dropCap;
  final bool italicDialogue;
  final bool showHeaderFooter;
  final bool showStatusStrip;
  final bool showReadingLamp;
  final bool autoTurnEnabled;
  final int autoTurnSeconds;
  final double tapScrollFraction;
  final int speedReadWpm;
  final double ttsRate;
  final int ttsParagraphPauseMs;
  final bool ttsAutoAdvance;
  final bool ttsPlayAlongsideOtherAudio;
  final bool ttsOpenPlayerOnListen;
  final bool ttsTapToJump;
  final bool ttsDimOtherParagraphs;
  final bool ttsHighlightWord;
  final bool ttsReadChapterTitles;
  final bool ttsSameVoiceForAll;
  final String selectedVoiceId;
  final double ambientRain;
  final double ambientFireplace;
  final double ambientPiano;
  final bool ambientDucking;
  final bool bilingualMode;
  final bool manualGlossaryOnly;
  final TranslationProviderKind translationProvider;
  final String translationApiEndpoint;
  final String translationModel;
  final String translationApiKey;
  final String aiReasoningEffort;
  final String targetLanguage;
  final int dailyGoalMinutes;
  final bool floatingTabBar;
  final bool swipeBetweenTabs;
  final bool pullDownToSearch;
  final List<AppTabId> visibleTabs;
  final String? startupCategoryId;
  final String appLanguage;
  final String appIconVariant;
  final bool amoledBlack;
  final bool einkHighContrast;
  final String visualEffectsLevel;
  final bool seasonalDecorations;
  final String readerDisplayName;
  final bool resumeOnLaunch;
  final bool wifiOnlyDownloads;
  final int downloadAheadChapters;
  final int removeReadChaptersKeep;
  final bool autoDownloadNewChapters;
  final bool openBookAfterImport;
  final bool autoDownloadAhead;
  final bool notificationsEnabled;
  final bool notifyDownloadComplete;
  final bool notifyReadingReminders;
  final bool notifyNewChapters;
  final bool paragraphIndent;
  final String clockPosition;
  final bool showBatteryInReader;
  final bool swipeToChangeChapter;
  final bool pinchToResizeText;
  final String twoFingerTapAction;
  final String twoFingerSwipeAction;
  final String volumeKeysAction;
  final int tapBarsCount;
  final String holdSelectedTextAction;
  final double vocabTextScale;
  final RankDisplayStyle rankDisplayStyle;
  final String ttsVoiceSource;
  final String ttsDeviceVoiceTier;
  final bool ttsSentencePauseCustom;
  final int ttsSentencePauseMs;
  final bool ttsParagraphPauseCustom;
  final String ttsFollowPosition;
  final bool ambientEnabled;
  final bool ambientMusicEnabled;
  final bool ambientStartWithReader;
  final bool ambientShuffleMusic;
  final bool showHighlightColorsInToolbar;
  final List<String> toolbarActionsPrimary;
  final List<String> toolbarActionsOverflow;
  final List<String> toolbarActionsHidden;
  final bool showCoverRibbons;
  final bool keepCurrentReadInGrid;
  final bool stackSeries;
  final bool mergeDuplicateNovels;
  final bool matchDeviceTheme;
  final bool showChapterEndNote;
  final bool showPageChapterLine;
  final bool showPageNumber;
  final String chapterLengthMode;
  final bool keepToolbarForScreenReader;
  final bool infiniteScroll;
  final String tapZonesMode;
  final String readerBackgroundTexture;
  final String pageEffect;
  final bool vibrateOnPageTurn;
  final bool autoTranslateChapters;
  final String translationInstructions;
  final String translationMode;
  final bool adBlockEnabled;
  final List<String> adBlockDisabledHosts;
  final List<String> disabledPluginIds;
  final List<String> customPluginManifests;

  /// Returns true when the browser ad & tracker shield is active for [rawHostOrUrl].
  bool isShieldUpForHost(String rawHostOrUrl) {
    if (!adBlockEnabled) return false;
    final clean = rawHostOrUrl.trim().toLowerCase();
    if (clean.isEmpty) return true;
    final uri = clean.contains('://')
        ? Uri.tryParse(clean)
        : Uri.tryParse('https://$clean');
    final host = (uri?.host ?? clean).toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    if (host.isEmpty) return true;
    return !adBlockDisabledHosts.any(
      (h) => h.toLowerCase().replaceFirst(RegExp(r'^www\.'), '') == host,
    );
  }

  ReaderSettings copyWith({
    ReaderThemePreset? themePreset,
    int? customBackground,
    int? customText,
    int? accentColorValue,
    ReaderFontOption? fontOption,
    double? fontSize,
    double? lineHeight,
    double? paragraphSpacing,
    double? horizontalMargin,
    double? verticalMargin,
    bool? justifyText,
    ReadingMode? readingMode,
    bool? dropCap,
    bool? italicDialogue,
    bool? showHeaderFooter,
    bool? showStatusStrip,
    bool? showReadingLamp,
    bool? autoTurnEnabled,
    int? autoTurnSeconds,
    double? tapScrollFraction,
    int? speedReadWpm,
    double? ttsRate,
    int? ttsParagraphPauseMs,
    bool? ttsHighlightWord,
    bool? ttsAutoAdvance,
    bool? ttsPlayAlongsideOtherAudio,
    bool? ttsOpenPlayerOnListen,
    bool? ttsTapToJump,
    bool? ttsDimOtherParagraphs,
    bool? ttsReadChapterTitles,
    bool? ttsSameVoiceForAll,
    String? selectedVoiceId,
    double? ambientRain,
    double? ambientFireplace,
    double? ambientPiano,
    bool? ambientDucking,
    bool? bilingualMode,
    bool? manualGlossaryOnly,
    TranslationProviderKind? translationProvider,
    String? translationApiEndpoint,
    String? translationModel,
    String? translationApiKey,
    String? aiReasoningEffort,
    String? targetLanguage,
    int? dailyGoalMinutes,
    bool? floatingTabBar,
    bool? swipeBetweenTabs,
    bool? pullDownToSearch,
    List<AppTabId>? visibleTabs,
    String? startupCategoryId,
    bool clearStartupCategory = false,
    String? appLanguage,
    String? appIconVariant,
    bool? amoledBlack,
    bool? einkHighContrast,
    String? visualEffectsLevel,
    bool? seasonalDecorations,
    String? readerDisplayName,
    bool? resumeOnLaunch,
    bool? wifiOnlyDownloads,
    int? downloadAheadChapters,
    int? removeReadChaptersKeep,
    bool? autoDownloadNewChapters,
    bool? openBookAfterImport,
    bool? autoDownloadAhead,
    bool? notificationsEnabled,
    bool? notifyDownloadComplete,
    bool? notifyReadingReminders,
    bool? notifyNewChapters,
    bool? paragraphIndent,
    String? clockPosition,
    bool? showBatteryInReader,
    bool? swipeToChangeChapter,
    bool? pinchToResizeText,
    String? twoFingerTapAction,
    String? twoFingerSwipeAction,
    String? volumeKeysAction,
    int? tapBarsCount,
    String? holdSelectedTextAction,
    double? vocabTextScale,
    RankDisplayStyle? rankDisplayStyle,
    String? ttsVoiceSource,
    String? ttsDeviceVoiceTier,
    bool? ttsSentencePauseCustom,
    int? ttsSentencePauseMs,
    bool? ttsParagraphPauseCustom,
    String? ttsFollowPosition,
    bool? ambientEnabled,
    bool? ambientMusicEnabled,
    bool? ambientStartWithReader,
    bool? ambientShuffleMusic,
    bool? showHighlightColorsInToolbar,
    List<String>? toolbarActionsPrimary,
    List<String>? toolbarActionsOverflow,
    List<String>? toolbarActionsHidden,
    bool? showCoverRibbons,
    bool? keepCurrentReadInGrid,
    bool? stackSeries,
    bool? mergeDuplicateNovels,
    bool? matchDeviceTheme,
    bool? showChapterEndNote,
    bool? showPageChapterLine,
    bool? showPageNumber,
    String? chapterLengthMode,
    bool? keepToolbarForScreenReader,
    bool? infiniteScroll,
    String? tapZonesMode,
    String? readerBackgroundTexture,
    String? pageEffect,
    bool? vibrateOnPageTurn,
    bool? autoTranslateChapters,
    String? translationInstructions,
    String? translationMode,
    bool? adBlockEnabled,
    List<String>? adBlockDisabledHosts,
    List<String>? disabledPluginIds,
    List<String>? customPluginManifests,
  }) {
    final nextTabs = visibleTabs ?? this.visibleTabs;
    final clampedTabs = nextTabs.length < 4
        ? const [
            AppTabId.library,
            AppTabId.discover,
            AppTabId.stats,
            AppTabId.settings,
          ]
        : (nextTabs.length > 6 ? nextTabs.sublist(0, 6) : nextTabs);

    return ReaderSettings(
      themePreset: themePreset ?? this.themePreset,
      customBackground: customBackground ?? this.customBackground,
      customText: customText ?? this.customText,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      fontOption: fontOption ?? this.fontOption,
      fontSize: (fontSize ?? this.fontSize).clamp(12.0, 36.0),
      lineHeight: (lineHeight ?? this.lineHeight).clamp(1.1, 2.4),
      paragraphSpacing: (paragraphSpacing ?? this.paragraphSpacing).clamp(4.0, 40.0),
      horizontalMargin: (horizontalMargin ?? this.horizontalMargin).clamp(8.0, 64.0),
      verticalMargin: (verticalMargin ?? this.verticalMargin).clamp(8.0, 72.0),
      justifyText: justifyText ?? this.justifyText,
      readingMode: readingMode ?? this.readingMode,
      dropCap: dropCap ?? this.dropCap,
      italicDialogue: italicDialogue ?? this.italicDialogue,
      showHeaderFooter: showHeaderFooter ?? this.showHeaderFooter,
      showStatusStrip: showStatusStrip ?? this.showStatusStrip,
      showReadingLamp: showReadingLamp ?? this.showReadingLamp,
      autoTurnEnabled: autoTurnEnabled ?? this.autoTurnEnabled,
      autoTurnSeconds: (autoTurnSeconds ?? this.autoTurnSeconds).clamp(5, 180),
      tapScrollFraction: (tapScrollFraction ?? this.tapScrollFraction).clamp(0.3, 1.0),
      speedReadWpm: (speedReadWpm ?? this.speedReadWpm).clamp(120, 900),
      ttsRate: (ttsRate ?? this.ttsRate).clamp(0.75, 3.0),
      ttsParagraphPauseMs:
          (ttsParagraphPauseMs ?? this.ttsParagraphPauseMs).clamp(0, 1500),
      ttsAutoAdvance: ttsAutoAdvance ?? this.ttsAutoAdvance,
      ttsPlayAlongsideOtherAudio:
          ttsPlayAlongsideOtherAudio ?? this.ttsPlayAlongsideOtherAudio,
      ttsOpenPlayerOnListen:
          ttsOpenPlayerOnListen ?? this.ttsOpenPlayerOnListen,
      ttsTapToJump: ttsTapToJump ?? this.ttsTapToJump,
      ttsDimOtherParagraphs:
          ttsDimOtherParagraphs ?? this.ttsDimOtherParagraphs,
      ttsHighlightWord: ttsHighlightWord ?? this.ttsHighlightWord,
      ttsReadChapterTitles: ttsReadChapterTitles ?? this.ttsReadChapterTitles,
      ttsSameVoiceForAll: ttsSameVoiceForAll ?? this.ttsSameVoiceForAll,
      selectedVoiceId: selectedVoiceId ?? this.selectedVoiceId,
      ambientRain: (ambientRain ?? this.ambientRain).clamp(0.0, 1.0),
      ambientFireplace: (ambientFireplace ?? this.ambientFireplace).clamp(0.0, 1.0),
      ambientPiano: (ambientPiano ?? this.ambientPiano).clamp(0.0, 1.0),
      ambientDucking: ambientDucking ?? this.ambientDucking,
      bilingualMode: bilingualMode ?? this.bilingualMode,
      manualGlossaryOnly: manualGlossaryOnly ?? this.manualGlossaryOnly,
      translationProvider: translationProvider ?? this.translationProvider,
      translationApiEndpoint:
          translationApiEndpoint ?? this.translationApiEndpoint,
      translationModel: translationModel ?? this.translationModel,
      translationApiKey: translationApiKey ?? this.translationApiKey,
      aiReasoningEffort: aiReasoningEffort ?? this.aiReasoningEffort,
      targetLanguage: targetLanguage ?? this.targetLanguage,
      dailyGoalMinutes: (dailyGoalMinutes ?? this.dailyGoalMinutes).clamp(5, 360),
      floatingTabBar: floatingTabBar ?? this.floatingTabBar,
      swipeBetweenTabs: swipeBetweenTabs ?? this.swipeBetweenTabs,
      pullDownToSearch: pullDownToSearch ?? this.pullDownToSearch,
      visibleTabs: clampedTabs,
      startupCategoryId: clearStartupCategory
          ? null
          : (startupCategoryId ?? this.startupCategoryId),
      appLanguage: appLanguage ?? this.appLanguage,
      appIconVariant: appIconVariant ?? this.appIconVariant,
      amoledBlack: amoledBlack ?? this.amoledBlack,
      einkHighContrast: einkHighContrast ?? this.einkHighContrast,
      visualEffectsLevel: visualEffectsLevel ?? this.visualEffectsLevel,
      seasonalDecorations: seasonalDecorations ?? this.seasonalDecorations,
      readerDisplayName: readerDisplayName ?? this.readerDisplayName,
      resumeOnLaunch: resumeOnLaunch ?? this.resumeOnLaunch,
      wifiOnlyDownloads: wifiOnlyDownloads ?? this.wifiOnlyDownloads,
      downloadAheadChapters:
          (downloadAheadChapters ?? this.downloadAheadChapters).clamp(0, 30),
      removeReadChaptersKeep:
          (removeReadChaptersKeep ?? this.removeReadChaptersKeep).clamp(0, 20),
      autoDownloadNewChapters:
          autoDownloadNewChapters ?? this.autoDownloadNewChapters,
      openBookAfterImport: openBookAfterImport ?? this.openBookAfterImport,
      autoDownloadAhead: autoDownloadAhead ?? this.autoDownloadAhead,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      notifyDownloadComplete:
          notifyDownloadComplete ?? this.notifyDownloadComplete,
      notifyReadingReminders:
          notifyReadingReminders ?? this.notifyReadingReminders,
      notifyNewChapters: notifyNewChapters ?? this.notifyNewChapters,
      paragraphIndent: paragraphIndent ?? this.paragraphIndent,
      clockPosition: clockPosition ?? this.clockPosition,
      showBatteryInReader: showBatteryInReader ?? this.showBatteryInReader,
      swipeToChangeChapter: swipeToChangeChapter ?? this.swipeToChangeChapter,
      pinchToResizeText: pinchToResizeText ?? this.pinchToResizeText,
      twoFingerTapAction: twoFingerTapAction ?? this.twoFingerTapAction,
      twoFingerSwipeAction: twoFingerSwipeAction ?? this.twoFingerSwipeAction,
      volumeKeysAction: volumeKeysAction ?? this.volumeKeysAction,
      tapBarsCount: (tapBarsCount ?? this.tapBarsCount).clamp(1, 2),
      holdSelectedTextAction:
          holdSelectedTextAction ?? this.holdSelectedTextAction,
      vocabTextScale: (vocabTextScale ?? this.vocabTextScale).clamp(0.8, 1.4),
      rankDisplayStyle: rankDisplayStyle ?? this.rankDisplayStyle,
      ttsVoiceSource: ttsVoiceSource ?? this.ttsVoiceSource,
      ttsDeviceVoiceTier: ttsDeviceVoiceTier ?? this.ttsDeviceVoiceTier,
      ttsSentencePauseCustom:
          ttsSentencePauseCustom ?? this.ttsSentencePauseCustom,
      ttsSentencePauseMs:
          (ttsSentencePauseMs ?? this.ttsSentencePauseMs).clamp(0, 1500),
      ttsParagraphPauseCustom:
          ttsParagraphPauseCustom ?? this.ttsParagraphPauseCustom,
      ttsFollowPosition: ttsFollowPosition ?? this.ttsFollowPosition,
      ambientEnabled: ambientEnabled ?? this.ambientEnabled,
      ambientMusicEnabled: ambientMusicEnabled ?? this.ambientMusicEnabled,
      ambientStartWithReader:
          ambientStartWithReader ?? this.ambientStartWithReader,
      ambientShuffleMusic: ambientShuffleMusic ?? this.ambientShuffleMusic,
      showHighlightColorsInToolbar:
          showHighlightColorsInToolbar ?? this.showHighlightColorsInToolbar,
      toolbarActionsPrimary:
          toolbarActionsPrimary ?? this.toolbarActionsPrimary,
      toolbarActionsOverflow:
          toolbarActionsOverflow ?? this.toolbarActionsOverflow,
      toolbarActionsHidden: toolbarActionsHidden ?? this.toolbarActionsHidden,
      showCoverRibbons: showCoverRibbons ?? this.showCoverRibbons,
      keepCurrentReadInGrid:
          keepCurrentReadInGrid ?? this.keepCurrentReadInGrid,
      stackSeries: stackSeries ?? this.stackSeries,
      mergeDuplicateNovels: mergeDuplicateNovels ?? this.mergeDuplicateNovels,
      matchDeviceTheme: matchDeviceTheme ?? this.matchDeviceTheme,
      showChapterEndNote: showChapterEndNote ?? this.showChapterEndNote,
      showPageChapterLine: showPageChapterLine ?? this.showPageChapterLine,
      showPageNumber: showPageNumber ?? this.showPageNumber,
      chapterLengthMode: chapterLengthMode ?? this.chapterLengthMode,
      keepToolbarForScreenReader:
          keepToolbarForScreenReader ?? this.keepToolbarForScreenReader,
      infiniteScroll: infiniteScroll ?? this.infiniteScroll,
      tapZonesMode: tapZonesMode ?? this.tapZonesMode,
      readerBackgroundTexture:
          readerBackgroundTexture ?? this.readerBackgroundTexture,
      pageEffect: pageEffect ?? this.pageEffect,
      vibrateOnPageTurn: vibrateOnPageTurn ?? this.vibrateOnPageTurn,
      autoTranslateChapters:
          autoTranslateChapters ?? this.autoTranslateChapters,
      translationInstructions:
          translationInstructions ?? this.translationInstructions,
      translationMode: translationMode ?? this.translationMode,
      adBlockEnabled: adBlockEnabled ?? this.adBlockEnabled,
      adBlockDisabledHosts:
          adBlockDisabledHosts ?? this.adBlockDisabledHosts,
      disabledPluginIds: disabledPluginIds ?? this.disabledPluginIds,
      customPluginManifests:
          customPluginManifests ?? this.customPluginManifests,
    );
  }

  Map<String, dynamic> toJson() => {
        'themePreset': themePreset.name,
        'customBackground': customBackground,
        'customText': customText,
        'accentColorValue': accentColorValue,
        'fontOption': fontOption.name,
        'fontSize': fontSize,
        'lineHeight': lineHeight,
        'paragraphSpacing': paragraphSpacing,
        'horizontalMargin': horizontalMargin,
        'verticalMargin': verticalMargin,
        'justifyText': justifyText,
        'readingMode': readingMode.name,
        'dropCap': dropCap,
        'italicDialogue': italicDialogue,
        'showHeaderFooter': showHeaderFooter,
        'showStatusStrip': showStatusStrip,
        'showReadingLamp': showReadingLamp,
        'autoTurnEnabled': autoTurnEnabled,
        'autoTurnSeconds': autoTurnSeconds,
        'tapScrollFraction': tapScrollFraction,
        'speedReadWpm': speedReadWpm,
        'ttsRate': ttsRate,
        'ttsParagraphPauseMs': ttsParagraphPauseMs,
        'ttsAutoAdvance': ttsAutoAdvance,
        'ttsPlayAlongsideOtherAudio': ttsPlayAlongsideOtherAudio,
        'ttsOpenPlayerOnListen': ttsOpenPlayerOnListen,
        'ttsTapToJump': ttsTapToJump,
        'ttsDimOtherParagraphs': ttsDimOtherParagraphs,
        'ttsHighlightWord': ttsHighlightWord,
        'ttsReadChapterTitles': ttsReadChapterTitles,
        'ttsSameVoiceForAll': ttsSameVoiceForAll,
        'selectedVoiceId': selectedVoiceId,
        'ambientRain': ambientRain,
        'ambientFireplace': ambientFireplace,
        'ambientPiano': ambientPiano,
        'ambientDucking': ambientDucking,
        'bilingualMode': bilingualMode,
        'manualGlossaryOnly': manualGlossaryOnly,
        'translationProvider': translationProvider.name,
        'translationApiEndpoint': translationApiEndpoint,
        'translationModel': translationModel,
        'aiReasoningEffort': aiReasoningEffort,
        // Deliberately exclude API key from JSON backup by default for safety.
        'targetLanguage': targetLanguage,
        'dailyGoalMinutes': dailyGoalMinutes,
        'floatingTabBar': floatingTabBar,
        'swipeBetweenTabs': swipeBetweenTabs,
        'pullDownToSearch': pullDownToSearch,
        'visibleTabs': visibleTabs.map((t) => t.name).toList(),
        'startupCategoryId': startupCategoryId,
        'appLanguage': appLanguage,
        'appIconVariant': appIconVariant,
        'amoledBlack': amoledBlack,
        'einkHighContrast': einkHighContrast,
        'visualEffectsLevel': visualEffectsLevel,
        'seasonalDecorations': seasonalDecorations,
        'readerDisplayName': readerDisplayName,
        'resumeOnLaunch': resumeOnLaunch,
        'wifiOnlyDownloads': wifiOnlyDownloads,
        'downloadAheadChapters': downloadAheadChapters,
        'removeReadChaptersKeep': removeReadChaptersKeep,
        'autoDownloadNewChapters': autoDownloadNewChapters,
        'openBookAfterImport': openBookAfterImport,
        'autoDownloadAhead': autoDownloadAhead,
        'notificationsEnabled': notificationsEnabled,
        'notifyDownloadComplete': notifyDownloadComplete,
        'notifyReadingReminders': notifyReadingReminders,
        'notifyNewChapters': notifyNewChapters,
        'paragraphIndent': paragraphIndent,
        'clockPosition': clockPosition,
        'showBatteryInReader': showBatteryInReader,
        'swipeToChangeChapter': swipeToChangeChapter,
        'pinchToResizeText': pinchToResizeText,
        'twoFingerTapAction': twoFingerTapAction,
        'twoFingerSwipeAction': twoFingerSwipeAction,
        'volumeKeysAction': volumeKeysAction,
        'tapBarsCount': tapBarsCount,
        'holdSelectedTextAction': holdSelectedTextAction,
        'vocabTextScale': vocabTextScale,
        'rankDisplayStyle': rankDisplayStyle.name,
        'ttsVoiceSource': ttsVoiceSource,
        'ttsDeviceVoiceTier': ttsDeviceVoiceTier,
        'ttsSentencePauseCustom': ttsSentencePauseCustom,
        'ttsSentencePauseMs': ttsSentencePauseMs,
        'ttsParagraphPauseCustom': ttsParagraphPauseCustom,
        'ttsFollowPosition': ttsFollowPosition,
        'ambientEnabled': ambientEnabled,
        'ambientMusicEnabled': ambientMusicEnabled,
        'ambientStartWithReader': ambientStartWithReader,
        'ambientShuffleMusic': ambientShuffleMusic,
        'showHighlightColorsInToolbar': showHighlightColorsInToolbar,
        'toolbarActionsPrimary': toolbarActionsPrimary,
        'toolbarActionsOverflow': toolbarActionsOverflow,
        'toolbarActionsHidden': toolbarActionsHidden,
        'showCoverRibbons': showCoverRibbons,
        'keepCurrentReadInGrid': keepCurrentReadInGrid,
        'stackSeries': stackSeries,
        'mergeDuplicateNovels': mergeDuplicateNovels,
        'matchDeviceTheme': matchDeviceTheme,
        'showChapterEndNote': showChapterEndNote,
        'showPageChapterLine': showPageChapterLine,
        'showPageNumber': showPageNumber,
        'chapterLengthMode': chapterLengthMode,
        'keepToolbarForScreenReader': keepToolbarForScreenReader,
        'infiniteScroll': infiniteScroll,
        'tapZonesMode': tapZonesMode,
        'readerBackgroundTexture': readerBackgroundTexture,
        'pageEffect': pageEffect,
        'vibrateOnPageTurn': vibrateOnPageTurn,
        'autoTranslateChapters': autoTranslateChapters,
        'translationInstructions': translationInstructions,
        'translationMode': translationMode,
        'adBlockEnabled': adBlockEnabled,
        'adBlockDisabledHosts': adBlockDisabledHosts,
        'disabledPluginIds': disabledPluginIds,
        'customPluginManifests': customPluginManifests,
      };

  factory ReaderSettings.fromJson(Map<String, dynamic> json) {
    final tabsRaw = (json['visibleTabs'] as List<dynamic>?)
            ?.map((e) => AppTabId.values.firstWhere(
                  (t) => t.name == e,
                  orElse: () => AppTabId.library,
                ))
            .toSet()
            .toList() ??
        const [
          AppTabId.library,
          AppTabId.discover,
          AppTabId.stats,
          AppTabId.settings,
        ];
    return ReaderSettings(
      themePreset: ReaderThemePreset.values.firstWhere(
        (t) => t.name == json['themePreset'],
        orElse: () => ReaderThemePreset.dark,
      ),
      customBackground: (json['customBackground'] as num?)?.toInt() ?? 0xFF1D2228,
      customText: (json['customText'] as num?)?.toInt() ?? 0xFFEAE6DF,
      accentColorValue: (json['accentColorValue'] as num?)?.toInt() ?? 0xFFD4A36A,
      fontOption: ReaderFontOption.values.firstWhere(
        (f) => f.name == json['fontOption'],
        orElse: () => ReaderFontOption.serif,
      ),
      fontSize: ((json['fontSize'] as num?)?.toDouble() ?? 18.0).clamp(12.0, 36.0),
      lineHeight:
          ((json['lineHeight'] as num?)?.toDouble() ?? 1.65).clamp(1.1, 2.4),
      paragraphSpacing:
          ((json['paragraphSpacing'] as num?)?.toDouble() ?? 16.0).clamp(4.0, 40.0),
      horizontalMargin:
          ((json['horizontalMargin'] as num?)?.toDouble() ?? 24.0).clamp(8.0, 64.0),
      verticalMargin:
          ((json['verticalMargin'] as num?)?.toDouble() ?? 20.0).clamp(8.0, 72.0),
      justifyText: json['justifyText'] as bool? ?? false,
      readingMode: ReadingMode.values.firstWhere(
        (m) => m.name == json['readingMode'],
        orElse: () => ReadingMode.scroll,
      ),
      dropCap: json['dropCap'] as bool? ?? true,
      italicDialogue: json['italicDialogue'] as bool? ?? true,
      showHeaderFooter: json['showHeaderFooter'] as bool? ?? true,
      showStatusStrip: json['showStatusStrip'] as bool? ?? true,
      showReadingLamp: json['showReadingLamp'] as bool? ?? true,
      autoTurnEnabled: json['autoTurnEnabled'] as bool? ?? false,
      autoTurnSeconds:
          ((json['autoTurnSeconds'] as num?)?.toInt() ?? 20).clamp(5, 180),
      tapScrollFraction:
          ((json['tapScrollFraction'] as num?)?.toDouble() ?? 0.78).clamp(0.3, 1.0),
      speedReadWpm:
          ((json['speedReadWpm'] as num?)?.toInt() ?? 300).clamp(120, 900),
      ttsRate: ((json['ttsRate'] as num?)?.toDouble() ?? 1.0).clamp(0.75, 3.0),
      ttsParagraphPauseMs:
          ((json['ttsParagraphPauseMs'] as num?)?.toInt() ?? 350).clamp(0, 1500),
      ttsAutoAdvance: json['ttsAutoAdvance'] as bool? ?? true,
      ttsPlayAlongsideOtherAudio:
          json['ttsPlayAlongsideOtherAudio'] as bool? ?? false,
      ttsOpenPlayerOnListen: json['ttsOpenPlayerOnListen'] as bool? ?? false,
      ttsTapToJump: json['ttsTapToJump'] as bool? ?? false,
      ttsDimOtherParagraphs: json['ttsDimOtherParagraphs'] as bool? ?? false,
      ttsHighlightWord: json['ttsHighlightWord'] as bool? ?? true,
      ttsReadChapterTitles: json['ttsReadChapterTitles'] as bool? ?? true,
      ttsSameVoiceForAll: json['ttsSameVoiceForAll'] as bool? ?? false,
      selectedVoiceId: json['selectedVoiceId'] as String? ?? 'en-heart-neural',
      ambientRain:
          ((json['ambientRain'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
      ambientFireplace:
          ((json['ambientFireplace'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
      ambientPiano:
          ((json['ambientPiano'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
      ambientDucking: json['ambientDucking'] as bool? ?? true,
      bilingualMode: json['bilingualMode'] as bool? ?? false,
      manualGlossaryOnly: json['manualGlossaryOnly'] as bool? ?? true,
      translationProvider: TranslationProviderKind.values.firstWhere(
        (p) => p.name == json['translationProvider'],
        orElse: () => TranslationProviderKind.offlineDemo,
      ),
      translationApiEndpoint: json['translationApiEndpoint'] as String? ?? '',
      translationModel: json['translationModel'] as String? ?? '',
      aiReasoningEffort: json['aiReasoningEffort'] as String? ?? 'default',
      targetLanguage: json['targetLanguage'] as String? ?? 'English',
      dailyGoalMinutes:
          ((json['dailyGoalMinutes'] as num?)?.toInt() ?? 20).clamp(5, 360),
      floatingTabBar: json['floatingTabBar'] as bool? ?? true,
      swipeBetweenTabs: json['swipeBetweenTabs'] as bool? ?? true,
      pullDownToSearch: json['pullDownToSearch'] as bool? ?? true,
      visibleTabs: tabsRaw.length >= 4 && tabsRaw.length <= 6
          ? tabsRaw
          : const [
              AppTabId.library,
              AppTabId.discover,
              AppTabId.stats,
              AppTabId.settings,
            ],
      startupCategoryId: json['startupCategoryId'] as String?,
      appLanguage: json['appLanguage'] as String? ?? 'System default',
      appIconVariant: json['appIconVariant'] as String? ?? 'Classic Amber',
      amoledBlack: json['amoledBlack'] as bool? ?? false,
      einkHighContrast: json['einkHighContrast'] as bool? ?? false,
      visualEffectsLevel: json['visualEffectsLevel'] as String? ?? 'automatic',
      seasonalDecorations: json['seasonalDecorations'] as bool? ?? false,
      readerDisplayName: json['readerDisplayName'] as String? ?? 'Local Reader',
      resumeOnLaunch: json['resumeOnLaunch'] as bool? ?? true,
      wifiOnlyDownloads: json['wifiOnlyDownloads'] as bool? ?? true,
      downloadAheadChapters:
          ((json['downloadAheadChapters'] as num?)?.toInt() ?? 0).clamp(0, 30),
      removeReadChaptersKeep:
          ((json['removeReadChaptersKeep'] as num?)?.toInt() ?? 0).clamp(0, 20),
      autoDownloadNewChapters:
          json['autoDownloadNewChapters'] as bool? ?? false,
      openBookAfterImport: json['openBookAfterImport'] as bool? ?? true,
      autoDownloadAhead: json['autoDownloadAhead'] as bool? ?? false,
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      notifyDownloadComplete: json['notifyDownloadComplete'] as bool? ?? true,
      notifyReadingReminders: json['notifyReadingReminders'] as bool? ?? false,
      notifyNewChapters: json['notifyNewChapters'] as bool? ?? true,
      paragraphIndent: json['paragraphIndent'] as bool? ?? false,
      clockPosition: json['clockPosition'] as String? ?? 'top',
      showBatteryInReader: json['showBatteryInReader'] as bool? ?? false,
      swipeToChangeChapter: json['swipeToChangeChapter'] as bool? ?? true,
      pinchToResizeText: json['pinchToResizeText'] as bool? ?? true,
      twoFingerTapAction: json['twoFingerTapAction'] as String? ?? 'off',
      twoFingerSwipeAction: json['twoFingerSwipeAction'] as String? ?? 'off',
      volumeKeysAction: json['volumeKeysAction'] as String? ?? 'off',
      tapBarsCount: ((json['tapBarsCount'] as num?)?.toInt() ?? 1).clamp(1, 2),
      holdSelectedTextAction:
          json['holdSelectedTextAction'] as String? ?? 'off',
      vocabTextScale:
          ((json['vocabTextScale'] as num?)?.toDouble() ?? 1.0).clamp(0.8, 1.4),
      rankDisplayStyle: RankDisplayStyle.values.firstWhere(
        (r) => r.name == json['rankDisplayStyle'],
        orElse: () => RankDisplayStyle.journey,
      ),
      ttsVoiceSource: json['ttsVoiceSource'] as String? ?? 'device',
      ttsDeviceVoiceTier: json['ttsDeviceVoiceTier'] as String? ?? 'system',
      ttsSentencePauseCustom: json['ttsSentencePauseCustom'] as bool? ?? false,
      ttsSentencePauseMs:
          ((json['ttsSentencePauseMs'] as num?)?.toInt() ?? 300).clamp(0, 1500),
      ttsParagraphPauseCustom: json['ttsParagraphPauseCustom'] as bool? ?? false,
      ttsFollowPosition: json['ttsFollowPosition'] as String? ?? 'center',
      ambientEnabled: json['ambientEnabled'] as bool? ?? false,
      ambientMusicEnabled: json['ambientMusicEnabled'] as bool? ?? false,
      ambientStartWithReader: json['ambientStartWithReader'] as bool? ?? false,
      ambientShuffleMusic: json['ambientShuffleMusic'] as bool? ?? false,
      showHighlightColorsInToolbar:
          json['showHighlightColorsInToolbar'] as bool? ?? true,
      toolbarActionsPrimary: (json['toolbarActionsPrimary'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const ['copy', 'translate', 'search', 'listen', 'pronounce'],
      toolbarActionsOverflow: (json['toolbarActionsOverflow'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const ['dictionary', 'lookup', 'character', 'speak', 'speed', 'replace'],
      toolbarActionsHidden: (json['toolbarActionsHidden'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      showCoverRibbons: json['showCoverRibbons'] as bool? ?? true,
      keepCurrentReadInGrid: json['keepCurrentReadInGrid'] as bool? ?? false,
      stackSeries: json['stackSeries'] as bool? ?? true,
      mergeDuplicateNovels: json['mergeDuplicateNovels'] as bool? ?? false,
      matchDeviceTheme: json['matchDeviceTheme'] as bool? ?? false,
      showChapterEndNote: json['showChapterEndNote'] as bool? ?? true,
      showPageChapterLine: json['showPageChapterLine'] as bool? ?? true,
      showPageNumber: json['showPageNumber'] as bool? ?? true,
      chapterLengthMode: json['chapterLengthMode'] as String? ?? 'off',
      keepToolbarForScreenReader:
          json['keepToolbarForScreenReader'] as bool? ?? true,
      infiniteScroll: json['infiniteScroll'] as bool? ?? true,
      tapZonesMode: json['tapZonesMode'] as String? ?? 'bottom',
      readerBackgroundTexture:
          json['readerBackgroundTexture'] as String? ?? 'none',
      pageEffect: json['pageEffect'] as String? ?? 'slide',
      vibrateOnPageTurn: json['vibrateOnPageTurn'] as bool? ?? false,
      autoTranslateChapters: json['autoTranslateChapters'] as bool? ?? false,
      translationInstructions:
          json['translationInstructions'] as String? ?? '',
      translationMode: json['translationMode'] as String? ?? 'translate',
      adBlockEnabled: json['adBlockEnabled'] as bool? ?? true,
      adBlockDisabledHosts: (json['adBlockDisabledHosts'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      disabledPluginIds: (json['disabledPluginIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      customPluginManifests: (json['customPluginManifests'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }
}
