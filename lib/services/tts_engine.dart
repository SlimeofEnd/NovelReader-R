import 'dart:async';

import '../models/novel.dart';

enum VoiceGender { female, male, neutral }

class VoiceProfile {
  const VoiceProfile({
    required this.id,
    required this.name,
    required this.languageCode,
    required this.languageLabel,
    required this.gender,
    required this.style,
    this.isOffline = true,
    this.sizeMb = 24,
  });

  final String id;
  final String name;
  final String languageCode;
  final String languageLabel;
  final VoiceGender gender;
  final String style;
  final bool isOffline;
  final int sizeMb;
}

class SleepTimerConfig {
  const SleepTimerConfig.off()
      : minutes = null,
        chapters = null;

  const SleepTimerConfig.minutes(this.minutes) : chapters = null;

  const SleepTimerConfig.chapters(this.chapters) : minutes = null;

  final int? minutes;
  final int? chapters;

  bool get isActive => minutes != null || chapters != null;

  String get label {
    if (minutes != null) {
      if (minutes! >= 60) {
        final hrs = minutes! ~/ 60;
        final rem = minutes! % 60;
        return rem == 0 ? '${hrs}h' : '${hrs}h ${rem}m';
      }
      return '${minutes}m';
    }
    if (chapters != null) {
      return chapters == 1 ? 'End of chapter' : '$chapters chapters';
    }
    return 'Off';
  }
}

/// Pluggable TTS catalog spanning representative offline & system voice profiles.
class VoiceCatalog {
  const VoiceCatalog._();

  static const List<VoiceProfile> voices = [
    VoiceProfile(
      id: 'en-heart-neural',
      name: 'Clara',
      languageCode: 'en-US',
      languageLabel: 'English (US)',
      gender: VoiceGender.female,
      style: 'Warm narrative',
      sizeMb: 28,
    ),
    VoiceProfile(
      id: 'en-owen-neural',
      name: 'Arthur',
      languageCode: 'en-GB',
      languageLabel: 'English (UK)',
      gender: VoiceGender.male,
      style: 'Crisp audiobook',
      sizeMb: 31,
    ),
    VoiceProfile(
      id: 'en-iris-hd',
      name: 'Iris HD',
      languageCode: 'en-US',
      languageLabel: 'English (US)',
      gender: VoiceGender.female,
      style: 'Clear & lively',
      sizeMb: 36,
    ),
    VoiceProfile(
      id: 'en-marcus-deep',
      name: 'Marcus',
      languageCode: 'en-US',
      languageLabel: 'English (US)',
      gender: VoiceGender.male,
      style: 'Deep & steady',
      sizeMb: 29,
    ),
    VoiceProfile(
      id: 'es-elena-neural',
      name: 'Elena',
      languageCode: 'es-ES',
      languageLabel: 'Español',
      gender: VoiceGender.female,
      style: 'Natural literary',
      sizeMb: 26,
    ),
    VoiceProfile(
      id: 'ja-sora-neural',
      name: 'Sora',
      languageCode: 'ja-JP',
      languageLabel: '日本語',
      gender: VoiceGender.female,
      style: 'Light novel',
      sizeMb: 34,
    ),
    VoiceProfile(
      id: 'ar-nadia-sys',
      name: 'Nadia (System)',
      languageCode: 'ar',
      languageLabel: 'العربية',
      gender: VoiceGender.female,
      style: 'Device voice',
      isOffline: true,
      sizeMb: 0,
    ),
    VoiceProfile(
      id: 'zh-lin-sys',
      name: 'Lin (System)',
      languageCode: 'zh-CN',
      languageLabel: '中文',
      gender: VoiceGender.female,
      style: 'Device voice',
      isOffline: true,
      sizeMb: 0,
    ),
    VoiceProfile(
      id: 'online-cast-neural',
      name: 'Neural Cast',
      languageCode: 'en-US',
      languageLabel: 'English (US)',
      gender: VoiceGender.neutral,
      style: 'High-quality neural voice (BYOK or device)',
      isOffline: false,
      sizeMb: 0,
    ),
  ];

  static VoiceProfile byId(String id) => voices.firstWhere(
        (v) => v.id == id,
        orElse: () => voices.first,
      );

  /// Picks voice for a paragraph based on dialogue speaker hints & user mappings.
  static VoiceProfile resolveForParagraph(
    String paragraph, {
    required String defaultVoiceId,
    required bool sameVoiceForAll,
    required List<CharacterNote> characters,
  }) {
    if (sameVoiceForAll || characters.isEmpty) {
      return byId(defaultVoiceId);
    }
    final isDialogue = paragraph.contains('"') ||
        paragraph.contains('“') ||
        paragraph.contains('「');
    if (isDialogue) {
      for (final c in characters) {
        if (c.voiceId == null || c.voiceId!.isEmpty) continue;
        final names = [c.name, ...c.aliases];
        final matched = names.any(
          (n) => n.isNotEmpty && paragraph.toLowerCase().contains(n.toLowerCase()),
        );
        if (matched) return byId(c.voiceId!);
      }
    }
    return byId(defaultVoiceId);
  }
}

/// Cross-platform deterministic word-highlighting TTS engine adapter.
/// Native implementations (AVSpeechSynthesizer / Android TTS / Kokoro ONNX)
/// plug into the same callback contract.
class SimulatedTtsEngine {
  SimulatedTtsEngine({
    this.onWordTick,
    this.onParagraphEnd,
    this.onSleepTimerExpired,
  });

  final void Function(int paragraphIndex, int wordIndex)? onWordTick;
  final void Function(int paragraphIndex)? onParagraphEnd;
  final void Function()? onSleepTimerExpired;

  Timer? _wordTimer;
  Timer? _sleepTimer;
  bool _isPlaying = false;
  int _remainingSleepSeconds = 0;
  int _chaptersRemaining = 0;
  bool _hasChapterLimit = false;
  int _paragraphIndex = 0;
  int _wordIndex = 0;
  List<String> _currentWords = const [];
  double _rate = 1.0;
  int _paragraphPauseMs = 350;

  bool get isPlaying => _isPlaying;
  int get paragraphIndex => _paragraphIndex;
  int get wordIndex => _wordIndex;
  int get remainingSleepSeconds => _remainingSleepSeconds;
  int get remainingSleepChapters => _chaptersRemaining;
  bool get hasChapterSleepLimit => _hasChapterLimit;

  void configureSleepTimer(SleepTimerConfig config) {
    _sleepTimer?.cancel();
    _remainingSleepSeconds = 0;
    _chaptersRemaining = 0;
    _hasChapterLimit = false;

    if (config.minutes != null) {
      _remainingSleepSeconds = (config.minutes! * 60).clamp(60, 12 * 3600);
      if (_isPlaying) _startSleepCountdown();
    } else if (config.chapters != null) {
      _hasChapterLimit = true;
      _chaptersRemaining = config.chapters!.clamp(1, 5);
    }
  }

  void _startSleepCountdown() {
    _sleepTimer?.cancel();
    if (_remainingSleepSeconds <= 0) return;
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isPlaying) {
        // Documented spec: sleep timer pauses while narration is paused.
        timer.cancel();
        return;
      }
      _remainingSleepSeconds--;
      if (_remainingSleepSeconds <= 0) {
        timer.cancel();
        pause();
        onSleepTimerExpired?.call();
      }
    });
  }

  void startParagraph({
    required int paragraphIndex,
    required String text,
    int startWord = 0,
    double rate = 1.0,
    int paragraphPauseMs = 350,
  }) {
    _wordTimer?.cancel();
    _paragraphIndex = paragraphIndex;
    _rate = rate.clamp(0.75, 3.0);
    _paragraphPauseMs = paragraphPauseMs.clamp(0, 1500);
    _currentWords = text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    _wordIndex = startWord.clamp(0, _currentWords.isEmpty ? 0 : _currentWords.length - 1);
    _isPlaying = true;
    _startSleepCountdown();
    _scheduleNextWord(immediate: true);
  }

  void _scheduleNextWord({bool immediate = false}) {
    if (!_isPlaying) return;
    if (_currentWords.isEmpty) {
      onParagraphEnd?.call(_paragraphIndex);
      return;
    }

    if (immediate) {
      onWordTick?.call(_paragraphIndex, _wordIndex);
    }

    final msPerWord = (280 / _rate).round().clamp(110, 480);
    _wordTimer = Timer(Duration(milliseconds: msPerWord), () {
      if (!_isPlaying) return;
      _wordIndex++;
      if (_wordIndex >= _currentWords.length) {
        _wordTimer = Timer(Duration(milliseconds: _paragraphPauseMs), () {
          if (_isPlaying) {
            onParagraphEnd?.call(_paragraphIndex);
          }
        });
      } else {
        onWordTick?.call(_paragraphIndex, _wordIndex);
        _scheduleNextWord();
      }
    });
  }

  /// Called when playback advances across a chapter boundary. Returns true if sleep timer stops playback.
  bool notifyChapterAdvanced() {
    if (!_hasChapterLimit) return false;
    _chaptersRemaining--;
    if (_chaptersRemaining <= 0) {
      _hasChapterLimit = false;
      pause();
      onSleepTimerExpired?.call();
      return true;
    }
    return false;
  }

  void pause() {
    _isPlaying = false;
    _wordTimer?.cancel();
    _sleepTimer?.cancel();
  }

  void dispose() {
    pause();
  }
}
