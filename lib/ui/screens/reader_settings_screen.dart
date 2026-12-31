import 'package:flutter/material.dart';

import '../../models/settings.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/pill_app_bar.dart';

/// Dedicated pill-header Reader Preferences screen with live preview card,
/// font/theme strip, clock/battery, text style, gestures, volume keys,
/// tap-to-toggle bars, and hold-selected-text action picker.
class ReaderSettingsScreen extends StatelessWidget {
  const ReaderSettingsScreen({super.key, required this.controller});
  final AppController controller;

  void _showGesturesGuide(BuildContext context, ReaderThemePalette palette) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gestures guide', style: TextStyle(fontFamily: 'serif')),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('• Tap center (1 or 2 taps): Show or hide reader bars.'),
            SizedBox(height: 6),
            Text('• Double-tap / long-press paragraph: Highlight, define, translate, or listen here.'),
            SizedBox(height: 6),
            Text('• Tap left/right (paged mode): Previous or next page.'),
            SizedBox(height: 6),
            Text('• Swipe sideways (if enabled): Switch chapter.'),
            SizedBox(height: 6),
            Text('• While listening + Tap to jump: Tap any paragraph to seek narration.'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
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

        final themeChips = <(ReaderThemePreset preset, String label, Color bg, Color fg)>[
          (ReaderThemePreset.light, 'Light', const Color(0xFFFAF9F6), const Color(0xFF1F1D1A)),
          (ReaderThemePreset.sepia, 'Sepia', const Color(0xFFF4ECDB), const Color(0xFF332619)),
          (ReaderThemePreset.sage, 'Sage', const Color(0xFFE6ECE2), const Color(0xFF202B22)),
          (ReaderThemePreset.dark, 'Dark', const Color(0xFF191917), const Color(0xFFEBE7E0)),
          (ReaderThemePreset.amoled, 'AMOLED', const Color(0xFF000000), const Color(0xFFECEAE6)),
          (ReaderThemePreset.eink, 'E-ink', const Color(0xFFFFFFFF), const Color(0xFF000000)),
        ];

        final indent = s.paragraphIndent ? '      ' : '';

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PillAppBar(title: 'Reader', palette: palette),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 48),
                    children: [
                      // Live preview card
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: s.themePreset == ReaderThemePreset.dark
                              ? const Color(0xFF1A1917)
                              : palette.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.dropCap
                                  ? 'The evening harbor settled beneath pale lantern light, calm and unhurried.'
                                  : '${indent}The evening harbor settled beneath pale lantern light, calm and unhurried.',
                              style: TextStyle(
                                fontFamily: s.fontOption.familyName,
                                fontSize: s.fontSize,
                                height: s.lineHeight,
                                color: palette.text,
                              ),
                            ),
                            SizedBox(height: s.paragraphSpacing * 0.7),
                            Text(
                              '$indent"Every good chapter feels like stepping into a quiet room," she murmured.',
                              style: TextStyle(
                                fontFamily: s.fontOption.familyName,
                                fontSize: s.fontSize,
                                height: s.lineHeight,
                                fontStyle: s.italicDialogue
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                                color: palette.text.withValues(alpha: 0.88),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      SubscreenSectionLabel('SIZE', palette: palette),
                      _card(
                        palette,
                        child: Row(
                          children: [
                            Text('A',
                                style: TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: 13,
                                    color: palette.mutedText)),
                            Expanded(
                              child: Slider(
                                value: s.fontSize,
                                min: 12,
                                max: 36,
                                divisions: 24,
                                onChanged: (v) => controller
                                    .updateSettings(s.copyWith(fontSize: v)),
                              ),
                            ),
                            Text('A',
                                style: TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: 22,
                                    color: palette.text)),
                            const SizedBox(width: 10),
                            Text(
                              '${s.fontSize.round()}',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                color: palette.accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SubscreenSectionLabel('FONT', palette: palette),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final f in ReaderFontOption.values) ...[
                              InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => controller
                                    .updateSettings(s.copyWith(fontOption: f)),
                                child: Container(
                                  width: 96,
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 12, horizontal: 8),
                                  decoration: BoxDecoration(
                                    color: s.fontOption == f
                                        ? palette.accent.withValues(alpha: 0.14)
                                        : palette.surfaceElevated,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: s.fontOption == f
                                          ? palette.accent
                                          : palette.border,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        'Aa',
                                        style: TextStyle(
                                          fontFamily: f.familyName,
                                          fontSize: 20,
                                          color: palette.text,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        f.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: s.fontOption == f
                                              ? palette.accent
                                              : palette.mutedText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SubscreenSectionLabel('THEME', palette: palette),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final t in themeChips) ...[
                              InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => controller.updateSettings(
                                  s.copyWith(
                                    themePreset: t.$1,
                                    amoledBlack:
                                        t.$1 == ReaderThemePreset.amoled,
                                    einkHighContrast:
                                        t.$1 == ReaderThemePreset.eink,
                                  ),
                                ),
                                child: Container(
                                  width: 66,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: t.$3,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: s.themePreset == t.$1
                                          ? palette.accent
                                          : palette.border,
                                      width: s.themePreset == t.$1 ? 2 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        'Aa',
                                        style: TextStyle(
                                          fontFamily: 'serif',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: t.$4,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        t.$2,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: t.$4.withValues(alpha: 0.78),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SubscreenSectionLabel('READING MODE', palette: palette),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final m in ReadingMode.values)
                            ChoiceChip(
                              label: Text(m.label),
                              selected: s.readingMode == m,
                              onSelected: (_) => controller
                                  .updateSettings(s.copyWith(readingMode: m)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SubscreenSectionLabel('CLOCK', palette: palette),
                      _card(
                        palette,
                        child: Column(
                          children: [
                            _segmentRow<String>(
                              options: const [
                                ('off', 'Off'),
                                ('bottom', 'Bottom'),
                                ('top', 'Top'),
                              ],
                              selected: s.clockPosition,
                              palette: palette,
                              onChanged: (v) => controller.updateSettings(
                                s.copyWith(
                                  clockPosition: v,
                                  showStatusStrip: v != 'off',
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Battery percentage'),
                              value: s.showBatteryInReader,
                              onChanged: (v) => controller.updateSettings(
                                s.copyWith(showBatteryInReader: v),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SubscreenSectionLabel('TEXT STYLE', palette: palette),
                      _card(
                        palette,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _boolToggleRow(
                              'Italic dialogue',
                              s.italicDialogue,
                              palette,
                              (v) => controller.updateSettings(
                                  s.copyWith(italicDialogue: v)),
                            ),
                            const SizedBox(height: 10),
                            _boolToggleRow(
                              'Drop cap',
                              s.dropCap,
                              palette,
                              (v) => controller
                                  .updateSettings(s.copyWith(dropCap: v)),
                            ),
                            const SizedBox(height: 10),
                            _boolToggleRow(
                              'Paragraph indent',
                              s.paragraphIndent,
                              palette,
                              (v) => controller.updateSettings(
                                  s.copyWith(paragraphIndent: v)),
                            ),
                            const SizedBox(height: 10),
                            _boolToggleRow(
                              'Bilingual view',
                              s.bilingualMode,
                              palette,
                              (v) => controller
                                  .updateSettings(s.copyWith(bilingualMode: v)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      _card(
                        palette,
                        child: InkWell(
                          onTap: () => _showGesturesGuide(context, palette),
                          child: Row(
                            children: [
                              Icon(Icons.touch_app_outlined,
                                  color: palette.accent),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Gestures guide',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w500,
                                            color: palette.text)),
                                    Text(
                                      'Every tap, swipe, and shortcut explained.',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: palette.mutedText),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded,
                                  color: palette.mutedText),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SubscreenSectionLabel(
                          'SWIPE TO CHANGE CHAPTER', palette: palette),
                      _card(
                        palette,
                        child: _boolToggleRow(
                          null,
                          s.swipeToChangeChapter,
                          palette,
                          (v) => controller.updateSettings(
                              s.copyWith(swipeToChangeChapter: v)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel(
                          'PINCH TO RESIZE TEXT', palette: palette),
                      _card(
                        palette,
                        child: _boolToggleRow(
                          null,
                          s.pinchToResizeText,
                          palette,
                          (v) => controller.updateSettings(
                              s.copyWith(pinchToResizeText: v)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel('TWO-FINGER TAP', palette: palette),
                      _card(
                        palette,
                        child: _chipGrid<String>(
                          options: const [
                            ('off', 'Off'),
                            ('listen', 'Listen'),
                            ('toolbar', 'Toolbar'),
                            ('bookmark', 'Bookmark'),
                            ('daynight', 'Day / night'),
                            ('speed', 'Speed read'),
                          ],
                          selected: s.twoFingerTapAction,
                          palette: palette,
                          onChanged: (v) => controller.updateSettings(
                              s.copyWith(twoFingerTapAction: v)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel(
                          'TWO-FINGER SWIPE', palette: palette),
                      _card(
                        palette,
                        child: _segmentRow<String>(
                          options: const [
                            ('off', 'Off'),
                            ('brightness', 'Brightness'),
                            ('chapter', 'Chapter'),
                          ],
                          selected: s.twoFingerSwipeAction,
                          palette: palette,
                          onChanged: (v) => controller.updateSettings(
                              s.copyWith(twoFingerSwipeAction: v)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel('VOLUME KEYS', palette: palette),
                      _card(
                        palette,
                        child: _segmentRow<String>(
                          options: const [
                            ('off', 'Off'),
                            ('page', 'Turn page'),
                            ('chapter', 'Chapter'),
                          ],
                          selected: s.volumeKeysAction,
                          palette: palette,
                          onChanged: (v) => controller.updateSettings(
                              s.copyWith(volumeKeysAction: v)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel(
                          'TAP TO SHOW THE BARS', palette: palette),
                      _card(
                        palette,
                        child: _segmentRow<int>(
                          options: const [(1, '1 tap'), (2, '2 taps')],
                          selected: s.tapBarsCount,
                          palette: palette,
                          onChanged: (v) => controller
                              .updateSettings(s.copyWith(tapBarsCount: v)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel(
                          'HOLD SELECTED TEXT', palette: palette),
                      _card(
                        palette,
                        child: _chipGrid<String>(
                          options: const [
                            ('off', 'Off'),
                            ('highlight', 'Highlight'),
                            ('copy', 'Copy'),
                            ('translate', 'Translate'),
                            ('dictionary', 'Dictionary'),
                            ('character', 'Character'),
                            ('search', 'Search'),
                            ('speak', 'Speak'),
                            ('listen', 'Listen here'),
                            ('speed', 'Speed read'),
                            ('replace', 'Replace'),
                          ],
                          selected: s.holdSelectedTextAction,
                          palette: palette,
                          onChanged: (v) => controller.updateSettings(
                              s.copyWith(holdSelectedTextAction: v)),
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

  Widget _card(ReaderThemePalette palette, {required Widget child}) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Material(type: MaterialType.transparency, child: child),
      );

  Widget _boolToggleRow(
    String? label,
    bool value,
    ReaderThemePalette palette,
    ValueChanged<bool> onChanged,
  ) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null) ...[
            Text(label,
                style: TextStyle(fontSize: 13.5, color: palette.mutedText)),
            const SizedBox(height: 6),
          ],
          _segmentRow<bool>(
            options: const [(true, 'On'), (false, 'Off')],
            selected: value,
            palette: palette,
            onChanged: onChanged,
          ),
        ],
      );

  Widget _segmentRow<T>({
    required List<(T, String)> options,
    required T selected,
    required ReaderThemePalette palette,
    required ValueChanged<T> onChanged,
  }) =>
      Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onChanged(options[i].$1),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected == options[i].$1
                        ? palette.accent.withValues(alpha: 0.16)
                        : palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected == options[i].$1
                          ? palette.accent
                          : palette.border,
                    ),
                  ),
                  child: Text(
                    options[i].$2,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected == options[i].$1
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: selected == options[i].$1
                          ? (palette.isDark ? palette.accent : palette.text)
                          : palette.mutedText,
                    ),
                  ),
                ),
              ),
            ),
            if (i != options.length - 1) const SizedBox(width: 8),
          ],
        ],
      );

  Widget _chipGrid<T>({
    required List<(T, String)> options,
    required T selected,
    required ReaderThemePalette palette,
    required ValueChanged<T> onChanged,
  }) =>
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final opt in options)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onChanged(opt.$1),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: selected == opt.$1
                      ? palette.accent.withValues(alpha: 0.16)
                      : palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected == opt.$1 ? palette.accent : palette.border,
                  ),
                ),
                child: Text(
                  opt.$2,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight:
                        selected == opt.$1 ? FontWeight.w600 : FontWeight.w500,
                    color: selected == opt.$1
                        ? (palette.isDark ? palette.accent : palette.text)
                        : palette.mutedText,
                  ),
                ),
              ),
            ),
        ],
      );
}
