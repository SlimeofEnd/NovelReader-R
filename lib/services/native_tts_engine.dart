import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'tts_engine.dart';

/// Represents a real voice reported by the device OS or browser Web Speech API.
class DeviceTtsVoice {
  const DeviceTtsVoice({
    required this.name,
    required this.locale,
  });

  final String name;
  final String locale;

  String get id => 'device::$name::$locale';
}

/// Real cross-platform TTS audio wrapper backed by `flutter_tts` on Android,
/// iOS, macOS, Windows, and Web SpeechSynthesis. Safely no-ops on Linux and
/// headless unit tests so [SimulatedTtsEngine] drives timing cleanly there.
class NativeTtsBridge {
  NativeTtsBridge({
    this.onWordRange,
    this.onComplete,
    this.onError,
  });

  final void Function(int startOffset, int endOffset, String word)? onWordRange;
  final VoidCallback? onComplete;
  final void Function(String message)? onError;

  FlutterTts? _tts;
  bool _initialized = false;
  bool _available = false;

  /// True on platforms where `flutter_tts` provides native audio output.
  static bool get isSupportedPlatform {
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.windows;
  }

  bool get isAvailable => _available;

  Future<bool> init() async {
    if (_initialized) return _available;
    _initialized = true;
    if (!isSupportedPlatform) {
      _available = false;
      return false;
    }
    try {
      final tts = FlutterTts();
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        await tts.setSharedInstance(true);
        await tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
            IosTextToSpeechAudioCategoryOptions.mixWithOthers,
          ],
          IosTextToSpeechAudioMode.spokenAudio,
        );
      }
      await tts.awaitSpeakCompletion(false);
      tts.setProgressHandler((String text, int start, int end, String word) {
        onWordRange?.call(start, end, word);
      });
      tts.setCompletionHandler(() {
        onComplete?.call();
      });
      tts.setErrorHandler((dynamic msg) {
        onError?.call(msg?.toString() ?? 'TTS error');
      });
      _tts = tts;
      _available = true;
    } catch (_) {
      _tts = null;
      _available = false;
    }
    return _available;
  }

  Future<List<DeviceTtsVoice>> listDeviceVoices() async {
    final ok = await init();
    if (!ok || _tts == null) return const [];
    try {
      final raw = await _tts!.getVoices;
      if (raw is! List) return const [];
      final out = <DeviceTtsVoice>[];
      for (final item in raw) {
        if (item is Map) {
          final name = item['name']?.toString() ?? '';
          final locale = item['locale']?.toString() ?? '';
          if (name.isNotEmpty) {
            out.add(DeviceTtsVoice(name: name, locale: locale));
          }
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Speaks [text] using platform audio. Maps UI speed (`0.75x–3.0x`) cleanly
  /// into `flutter_tts` normalized speech rate (`0.5` = 1.0x on mobile).
  Future<bool> speak({
    required String text,
    required double rate,
    String? languageCode,
    String? voiceProfileId,
  }) async {
    final ok = await init();
    if (!ok || _tts == null || text.trim().isEmpty) return false;
    try {
      final mappedRate = kIsWeb
          ? rate.clamp(0.5, 2.5)
          : (0.5 * rate).clamp(0.25, 1.0);
      await _tts!.stop();
      await _tts!.setSpeechRate(mappedRate);
      await _tts!.setPitch(1.0);
      await _tts!.setVolume(1.0);

      if (voiceProfileId != null && voiceProfileId.startsWith('device::')) {
        final parts = voiceProfileId.split('::');
        if (parts.length >= 3) {
          await _tts!.setVoice({'name': parts[1], 'locale': parts[2]});
        }
      } else {
        final lang = languageCode ??
            (voiceProfileId != null
                ? VoiceCatalog.byId(voiceProfileId).languageCode
                : null);
        if (lang != null && lang.isNotEmpty) {
          await _tts!.setLanguage(lang);
        }
      }
      await _tts!.speak(text);
      return true;
    } catch (e) {
      onError?.call(e.toString());
      return false;
    }
  }

  Future<void> pause() async {
    if (!_available || _tts == null) return;
    try {
      await _tts!.pause();
    } catch (_) {}
  }

  Future<void> stop() async {
    if (!_available || _tts == null) return;
    try {
      await _tts!.stop();
    } catch (_) {}
  }
}
