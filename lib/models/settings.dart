enum ReaderThemePreset {
  light('Light'),
  sage('Sage'),
  sepia('Sepia'),
  dark('Dark'),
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
  serif('Literary Serif', 'serif'),
  sans('Clean Sans', 'sans-serif'),
  mono('Mono Study', 'monospace'),
  humanist('Wide Humanist', 'sans-serif');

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
    this.ttsHighlightWord = true,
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
    this.targetLanguage = 'English',
    this.dailyGoalMinutes = 20,
    this.floatingTabBar = true,
    this.visibleTabs = const [
      AppTabId.library,
      AppTabId.discover,
      AppTabId.stats,
      AppTabId.settings,
    ],
    this.startupCategoryId,
    this.appLanguage = 'System default',
    this.readerDisplayName = 'Local Reader',
    this.resumeOnLaunch = true,
    this.wifiOnlyDownloads = true,
    this.autoDownloadAhead = false,
    this.notificationsEnabled = true,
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
  final bool ttsHighlightWord;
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
  final String targetLanguage;
  final int dailyGoalMinutes;
  final bool floatingTabBar;
  final List<AppTabId> visibleTabs;
  final String? startupCategoryId;
  final String appLanguage;
  final String readerDisplayName;
  final bool resumeOnLaunch;
  final bool wifiOnlyDownloads;
  final bool autoDownloadAhead;
  final bool notificationsEnabled;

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
    String? targetLanguage,
    int? dailyGoalMinutes,
    bool? floatingTabBar,
    List<AppTabId>? visibleTabs,
    String? startupCategoryId,
    bool clearStartupCategory = false,
    String? appLanguage,
    String? readerDisplayName,
    bool? resumeOnLaunch,
    bool? wifiOnlyDownloads,
    bool? autoDownloadAhead,
    bool? notificationsEnabled,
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
      tapScrollFraction: (tapScrollFraction ?? this.tapScrollFraction).clamp(0.3, 0.95),
      speedReadWpm: (speedReadWpm ?? this.speedReadWpm).clamp(120, 900),
      ttsRate: (ttsRate ?? this.ttsRate).clamp(0.75, 2.0),
      ttsParagraphPauseMs:
          (ttsParagraphPauseMs ?? this.ttsParagraphPauseMs).clamp(0, 1500),
      ttsHighlightWord: ttsHighlightWord ?? this.ttsHighlightWord,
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
      targetLanguage: targetLanguage ?? this.targetLanguage,
      dailyGoalMinutes: (dailyGoalMinutes ?? this.dailyGoalMinutes).clamp(5, 360),
      floatingTabBar: floatingTabBar ?? this.floatingTabBar,
      visibleTabs: clampedTabs,
      startupCategoryId: clearStartupCategory
          ? null
          : (startupCategoryId ?? this.startupCategoryId),
      appLanguage: appLanguage ?? this.appLanguage,
      readerDisplayName: readerDisplayName ?? this.readerDisplayName,
      resumeOnLaunch: resumeOnLaunch ?? this.resumeOnLaunch,
      wifiOnlyDownloads: wifiOnlyDownloads ?? this.wifiOnlyDownloads,
      autoDownloadAhead: autoDownloadAhead ?? this.autoDownloadAhead,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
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
        'ttsHighlightWord': ttsHighlightWord,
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
        // Deliberately exclude API key from JSON backup by default for safety.
        'targetLanguage': targetLanguage,
        'dailyGoalMinutes': dailyGoalMinutes,
        'floatingTabBar': floatingTabBar,
        'visibleTabs': visibleTabs.map((t) => t.name).toList(),
        'startupCategoryId': startupCategoryId,
        'appLanguage': appLanguage,
        'readerDisplayName': readerDisplayName,
        'resumeOnLaunch': resumeOnLaunch,
        'wifiOnlyDownloads': wifiOnlyDownloads,
        'autoDownloadAhead': autoDownloadAhead,
        'notificationsEnabled': notificationsEnabled,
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
          ((json['tapScrollFraction'] as num?)?.toDouble() ?? 0.78).clamp(0.3, 0.95),
      speedReadWpm:
          ((json['speedReadWpm'] as num?)?.toInt() ?? 300).clamp(120, 900),
      ttsRate: ((json['ttsRate'] as num?)?.toDouble() ?? 1.0).clamp(0.75, 2.0),
      ttsParagraphPauseMs:
          ((json['ttsParagraphPauseMs'] as num?)?.toInt() ?? 350).clamp(0, 1500),
      ttsHighlightWord: json['ttsHighlightWord'] as bool? ?? true,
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
      targetLanguage: json['targetLanguage'] as String? ?? 'English',
      dailyGoalMinutes:
          ((json['dailyGoalMinutes'] as num?)?.toInt() ?? 20).clamp(5, 360),
      floatingTabBar: json['floatingTabBar'] as bool? ?? true,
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
      readerDisplayName: json['readerDisplayName'] as String? ?? 'Local Reader',
      resumeOnLaunch: json['resumeOnLaunch'] as bool? ?? true,
      wifiOnlyDownloads: json['wifiOnlyDownloads'] as bool? ?? true,
      autoDownloadAhead: json['autoDownloadAhead'] as bool? ?? false,
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
    );
  }
}
