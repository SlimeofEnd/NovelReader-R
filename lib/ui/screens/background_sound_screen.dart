import 'package:flutter/material.dart';

import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/pill_app_bar.dart';

/// Dedicated pill-header Background Sound screen matching the clean-room
/// ambient sound & playback configuration layout.
class BackgroundSoundScreen extends StatelessWidget {
  const BackgroundSoundScreen({super.key, required this.controller});
  final AppController controller;

  void _showAudioLicense(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Audio license', style: TextStyle(fontFamily: 'serif')),
        content: const Text(
          'NovelReader-R bundles zero third-party copyrighted music or ambient recordings. '
          'Ambient layers and background music controls manage local/procedural playback hooks so you stay 100% offline and royalty-free.',
          style: TextStyle(height: 1.5),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.settings;
        final palette = ReaderThemePalette.resolve(
          s,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );
        final activeAmbient = <String>[
          if (s.ambientRain > 0) 'Rain ${(s.ambientRain * 100).round()}%',
          if (s.ambientFireplace > 0)
            'Fireplace ${(s.ambientFireplace * 100).round()}%',
        ];
        final ambientSubtitle = !s.ambientEnabled || activeAmbient.isEmpty
            ? 'Nothing playing'
            : activeAmbient.join(' · ');
        final musicSubtitle = !s.ambientMusicEnabled || s.ambientPiano <= 0
            ? 'Nothing playing'
            : 'Soft Piano ${(s.ambientPiano * 100).round()}%';

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PillAppBar(title: 'Background sound', palette: palette),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 48),
                    children: [
                      SubscreenSectionLabel('AMBIENT SOUNDS', palette: palette),
                      SettingsToggleTile(
                        icon: Icons.eco_outlined,
                        title: 'Ambient sounds',
                        subtitle: ambientSubtitle,
                        value: s.ambientEnabled,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(
                            ambientEnabled: v,
                            ambientRain: v && s.ambientRain == 0 ? 0.35 : s.ambientRain,
                          ),
                        ),
                      ),
                      if (s.ambientEnabled) ...[
                        _sliderCard(
                          palette,
                          children: [
                            Text(
                              'Rain · ${(s.ambientRain * 100).round()}%',
                              style: TextStyle(color: palette.text, fontSize: 13),
                            ),
                            Slider(
                              value: s.ambientRain,
                              onChanged: (v) => controller
                                  .updateSettings(s.copyWith(ambientRain: v)),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Fireplace · ${(s.ambientFireplace * 100).round()}%',
                              style: TextStyle(color: palette.text, fontSize: 13),
                            ),
                            Slider(
                              value: s.ambientFireplace,
                              onChanged: (v) => controller.updateSettings(
                                s.copyWith(ambientFireplace: v),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                      SettingsToggleTile(
                        icon: Icons.music_note_outlined,
                        title: 'Background music',
                        subtitle: musicSubtitle,
                        value: s.ambientMusicEnabled,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(
                            ambientMusicEnabled: v,
                            ambientPiano:
                                v && s.ambientPiano == 0 ? 0.30 : s.ambientPiano,
                          ),
                        ),
                      ),
                      if (s.ambientMusicEnabled) ...[
                        _sliderCard(
                          palette,
                          children: [
                            Text(
                              'Soft Piano · ${(s.ambientPiano * 100).round()}%',
                              style: TextStyle(color: palette.text, fontSize: 13),
                            ),
                            Slider(
                              value: s.ambientPiano,
                              onChanged: (v) => controller
                                  .updateSettings(s.copyWith(ambientPiano: v)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 16),
                      SubscreenSectionLabel('PLAYBACK', palette: palette),
                      SettingsToggleTile(
                        icon: Icons.play_circle_outline_rounded,
                        title: 'Start with the reader',
                        subtitle: 'Bring back your last sounds when a book opens',
                        value: s.ambientStartWithReader,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(ambientStartWithReader: v),
                        ),
                      ),
                      SettingsToggleTile(
                        icon: Icons.shuffle_rounded,
                        title: 'Shuffle music',
                        subtitle: 'Move to another track when one ends',
                        value: s.ambientShuffleMusic,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(ambientShuffleMusic: v),
                        ),
                      ),
                      SettingsToggleTile(
                        icon: Icons.volume_up_outlined,
                        title: 'Lower under narration',
                        subtitle: 'Drops the volume while the voice is speaking',
                        value: s.ambientDucking,
                        palette: palette,
                        onChanged: (v) => controller
                            .updateSettings(s.copyWith(ambientDucking: v)),
                      ),
                      const SizedBox(height: 14),
                      Divider(color: palette.border),
                      const SizedBox(height: 4),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _showAudioLicense(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline_rounded,
                                  color: palette.mutedText, size: 22),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Audio license',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                        color: palette.text,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Who made these tracks, and under what terms',
                                      style: TextStyle(
                                        color: palette.mutedText,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded,
                                  color: palette.mutedText, size: 20),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sliderCard(
    ReaderThemePalette palette, {
    required List<Widget> children,
  }) =>
      Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      );
}
