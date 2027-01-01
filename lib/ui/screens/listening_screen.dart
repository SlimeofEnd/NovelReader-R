import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/tts_engine.dart';
import '../../state/app_controller.dart';
import '../widgets/book_cover.dart';

class ListeningScreen extends StatelessWidget {
  const ListeningScreen({super.key, required this.controller});
  final AppController controller;

  void _showVoicePicker(BuildContext context) {
    VoiceGender? genderFilter;
    var loadingVoices = controller.deviceVoices.isEmpty;
    var requestedVoices = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!requestedVoices) {
            requestedVoices = true;
            controller.refreshDeviceVoices().whenComplete(() {
              if (ctx.mounted) {
                setSheetState(() => loadingVoices = false);
              }
            });
          }
          final filtered = VoiceCatalog.voices
              .where((v) => genderFilter == null || v.gender == genderFilter)
              .toList();
          final deviceVoices =
              genderFilter == null ? controller.deviceVoices : const [];
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Voices',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (loadingVoices)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        IconButton(
                          tooltip: 'Refresh device voices',
                          icon: const Icon(Icons.refresh_rounded, size: 20),
                          onPressed: () {
                            setSheetState(() => loadingVoices = true);
                            controller.refreshDeviceVoices().whenComplete(() {
                              if (ctx.mounted) {
                                setSheetState(() => loadingVoices = false);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: genderFilter == null,
                        onSelected: (_) => setSheetState(() => genderFilter = null),
                      ),
                      ChoiceChip(
                        label: const Text('Female'),
                        selected: genderFilter == VoiceGender.female,
                        onSelected: (_) => setSheetState(() => genderFilter = VoiceGender.female),
                      ),
                      ChoiceChip(
                        label: const Text('Male'),
                        selected: genderFilter == VoiceGender.male,
                        onSelected: (_) => setSheetState(() => genderFilter = VoiceGender.male),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Same voice for everyone'),
                    subtitle: const Text('Disable per-character dialogue voices'),
                    value: controller.settings.ttsSameVoiceForAll,
                    onChanged: (v) {
                      controller.updateSettings(
                        controller.settings.copyWith(ttsSameVoiceForAll: v),
                      );
                      setSheetState(() {});
                    },
                  ),
                  const Divider(),
                  Expanded(
                    child: ListView(
                      children: [
                        if (deviceVoices.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 6, bottom: 4),
                            child: Text(
                              'DEVICE VOICES (${deviceVoices.length})',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10.5,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          for (final dv in deviceVoices.take(40))
                            ListTile(
                              leading: const Icon(Icons.record_voice_over_outlined),
                              title: Text(dv.name),
                              subtitle: Text(
                                dv.locale.isNotEmpty
                                    ? '${dv.locale} · On-device audio'
                                    : 'On-device audio',
                              ),
                              trailing: controller.settings.selectedVoiceId == dv.id
                                  ? const Icon(Icons.check_circle)
                                  : const Icon(Icons.radio_button_unchecked),
                              onTap: () {
                                controller.updateSettings(
                                  controller.settings.copyWith(selectedVoiceId: dv.id),
                                );
                                Navigator.pop(ctx);
                              },
                            ),
                          const Divider(),
                        ],
                        const Padding(
                          padding: EdgeInsets.only(top: 6, bottom: 4),
                          child: Text(
                            'VOICE PROFILES',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        for (final v in filtered)
                          ListTile(
                            leading: Icon(
                              v.isOffline ? Icons.offline_pin_outlined : Icons.cloud_outlined,
                            ),
                            title: Text('${v.name} · ${v.languageLabel}'),
                            subtitle: Text(
                              '${v.style} · ${v.gender.name}'
                              '${v.sizeMb > 0 ? " · ${v.sizeMb} MB" : ""}',
                            ),
                            trailing: controller.settings.selectedVoiceId == v.id
                                ? const Icon(Icons.check_circle)
                                : const Icon(Icons.radio_button_unchecked),
                            onTap: () {
                              controller.updateSettings(
                                controller.settings.copyWith(selectedVoiceId: v.id),
                              );
                              Navigator.pop(ctx);
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showSleepTimerSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Sleep timer',
                style: TextStyle(fontFamily: 'serif', fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text(
                'Timer pauses automatically while narration is paused.',
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    label: const Text('Off'),
                    onPressed: () {
                      controller.setSleepTimer(const SleepTimerConfig.off());
                      Navigator.pop(ctx);
                    },
                  ),
                  for (final mins in const [15, 30, 45, 60, 120, 360, 720])
                    ActionChip(
                      label: Text(mins >= 60 ? '${mins ~/ 60}h' : '${mins}m'),
                      onPressed: () {
                        controller.setSleepTimer(SleepTimerConfig.minutes(mins));
                        Navigator.pop(ctx);
                      },
                    ),
                  for (final chs in const [1, 2, 3, 5])
                    ActionChip(
                      label: Text(chs == 1 ? 'End of chapter' : '$chs chapters'),
                      onPressed: () {
                        controller.setSleepTimer(SleepTimerConfig.chapters(chs));
                        Navigator.pop(ctx);
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAmbienceSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: controller,
        builder: (ctx, _) {
          final s = controller.settings;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ambient soundscapes',
                    style: TextStyle(fontFamily: 'serif', fontSize: 22, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  Text('Rain · ${(s.ambientRain * 100).round()}%'),
                  Slider(
                    value: s.ambientRain,
                    onChanged: (v) => controller.updateSettings(s.copyWith(ambientRain: v)),
                  ),
                  Text('Fireplace · ${(s.ambientFireplace * 100).round()}%'),
                  Slider(
                    value: s.ambientFireplace,
                    onChanged: (v) => controller.updateSettings(s.copyWith(ambientFireplace: v)),
                  ),
                  Text('Soft Piano · ${(s.ambientPiano * 100).round()}%'),
                  Slider(
                    value: s.ambientPiano,
                    onChanged: (v) => controller.updateSettings(s.copyWith(ambientPiano: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Audio ducking under voice'),
                    value: s.ambientDucking,
                    onChanged: (v) =>
                        controller.updateSettings(s.copyWith(ambientDucking: v)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final novel = (controller.ttsNovelId != null
                ? controller.novelById(controller.ttsNovelId!)
                : null) ??
            controller.mostRecentNovel;

        if (novel == null || novel.chapters.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: const Text('Listen')),
            body: const Center(child: Text('Open a novel to start listening.')),
          );
        }

        final chIdx = (controller.ttsNovelId == novel.id
                ? controller.ttsChapterIndex
                : novel.lastChapterIndex)
            .clamp(0, novel.chapters.length - 1);
        final chapter = novel.chapters[chIdx];
        final pIdx = (controller.ttsNovelId == novel.id
                ? controller.ttsParagraphIndex
                : novel.lastParagraphIndex)
            .clamp(0, math.max(0, chapter.paragraphs.length - 1))
            .toInt();
        final line = chapter.paragraphs.isNotEmpty
            ? controller.applyTerms(novel.id, chapter.paragraphs[pIdx])
            : '';
        final words = line.split(RegExp(r'\s+'));
        final activeW = controller.ttsWordIndex
            .clamp(0, math.max(0, words.length - 1))
            .toInt();
        final activeVoice = controller.currentVoiceForCurrentParagraph();
        final tint = Color(novel.coverColorValue);

        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(tint, Colors.black, 0.32)!,
                  const Color(0xFF121211),
                  const Color(0xFF0E0D0C),
                ],
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 22),
                child: Column(
                  children: [
                    Row(
                      children: [
                        if (Navigator.of(context).canPop())
                          IconButton(
                            color: Colors.white,
                            icon: const Icon(Icons.keyboard_arrow_down, size: 30),
                            onPressed: () => Navigator.pop(context),
                          )
                        else
                          const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                'NOW LISTENING',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.6),
                                  fontFamily: 'monospace',
                                  fontSize: 10,
                                  letterSpacing: 1.5,
                                ),
                              ),
                              Text(
                                '${chIdx + 1} / ${novel.chapters.length} · ${chapter.title}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Ambient mixer',
                          color: Colors.white,
                          icon: const Icon(Icons.graphic_eq),
                          onPressed: () => _showAmbienceSheet(context),
                        ),
                      ],
                    ),
                    const Spacer(),
                    BookCover(
                      novel: novel,
                      width: 170,
                      height: 244,
                      showProgress: false,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      novel.displayTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontFamily: 'serif',
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton.icon(
                      onPressed: () => _showVoicePicker(context),
                      icon: const Icon(Icons.record_voice_over_outlined, size: 17, color: Color(0xFFD4A36A)),
                      label: Text(
                        '${activeVoice.name} · ${activeVoice.languageLabel}',
                        style: const TextStyle(color: Color(0xFFD4A36A)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Synced live spoken line
                    Container(
                      constraints: const BoxConstraints(minHeight: 72),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                      ),
                      child: RichText(
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        text: TextSpan(
                          style: const TextStyle(
                            color: Colors.white70,
                            fontFamily: 'serif',
                            fontSize: 15.5,
                            height: 1.5,
                          ),
                          children: [
                            for (var i = 0; i < words.length; i++)
                              TextSpan(
                                text: i == words.length - 1 ? words[i] : '${words[i]} ',
                                style: controller.ttsPlaying && i == activeW
                                    ? const TextStyle(
                                        color: Colors.black,
                                        backgroundColor: Color(0xFFD4A36A),
                                        fontWeight: FontWeight.w700,
                                      )
                                    : null,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    // Speed & pause sliders
                    Row(
                      children: [
                        const Text('Speed', style: TextStyle(color: Colors.white70, fontSize: 12)),
                        Expanded(
                          child: Slider(
                            value: controller.settings.ttsRate,
                            min: 0.75,
                            max: 2.0,
                            divisions: 5,
                            activeColor: const Color(0xFFD4A36A),
                            onChanged: (v) => controller.updateSettings(
                              controller.settings.copyWith(ttsRate: v),
                            ),
                          ),
                        ),
                        Text(
                          '${controller.settings.ttsRate.toStringAsFixed(2)}×',
                          style: const TextStyle(color: Colors.white, fontFamily: 'monospace', fontSize: 12),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const Text('Pause', style: TextStyle(color: Colors.white70, fontSize: 12)),
                        Expanded(
                          child: Slider(
                            value: controller.settings.ttsParagraphPauseMs.toDouble(),
                            min: 0,
                            max: 1500,
                            divisions: 6,
                            activeColor: const Color(0xFFD4A36A),
                            onChanged: (v) => controller.updateSettings(
                              controller.settings
                                  .copyWith(ttsParagraphPauseMs: v.round()),
                            ),
                          ),
                        ),
                        Text(
                          '${controller.settings.ttsParagraphPauseMs}ms',
                          style: const TextStyle(color: Colors.white, fontFamily: 'monospace', fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Primary playback controls
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Previous paragraph',
                          color: Colors.white,
                          iconSize: 32,
                          icon: const Icon(Icons.skip_previous),
                          onPressed: () => controller.skipTtsParagraph(-1),
                        ),
                        const SizedBox(width: 18),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            shape: const CircleBorder(),
                            backgroundColor: const Color(0xFFD4A36A),
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.all(20),
                          ),
                          onPressed: () {
                            if (controller.ttsPlaying) {
                              controller.pauseTts();
                            } else if (controller.ttsNovelId == novel.id) {
                              controller.resumeTts();
                            } else {
                              controller.startTts(
                                novelId: novel.id,
                                chapterIndex: chIdx,
                                paragraphIndex: pIdx,
                              );
                            }
                          },
                          child: Icon(
                            controller.ttsPlaying ? Icons.pause : Icons.play_arrow,
                            size: 32,
                          ),
                        ),
                        const SizedBox(width: 18),
                        IconButton(
                          tooltip: 'Next paragraph',
                          color: Colors.white,
                          iconSize: 32,
                          icon: const Icon(Icons.skip_next),
                          onPressed: () => controller.skipTtsParagraph(1),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        TextButton.icon(
                          onPressed: () => _showSleepTimerSheet(context),
                          icon: const Icon(Icons.bedtime_outlined, color: Colors.white70, size: 18),
                          label: Text(
                            controller.sleepTimer.isActive
                                ? controller.sleepTimer.label
                                : 'Timer',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _showAmbienceSheet(context),
                          icon: const Icon(Icons.water_drop_outlined, color: Colors.white70, size: 18),
                          label: const Text('Ambience', style: TextStyle(color: Colors.white70)),
                        ),
                        TextButton.icon(
                          onPressed: () => _showVoicePicker(context),
                          icon: const Icon(Icons.tune, color: Colors.white70, size: 18),
                          label: const Text('Voices', style: TextStyle(color: Colors.white70)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
