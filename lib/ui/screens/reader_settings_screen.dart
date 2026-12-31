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
                      const SizedBox(height: 14),
                      _card(
                        palette,
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Match device',
                            style: TextStyle(
                              color: palette.text,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          value: s.matchDeviceTheme,
                          onChanged: (v) => controller.updateSettings(
                            s.copyWith(
                              matchDeviceTheme: v,
                              themePreset: v
                                  ? ReaderThemePreset.system
                                  : s.themePreset,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SubscreenSectionLabel('ALIGN', palette: palette),
                      _card(
                        palette,
                        child: _segmentRow<bool>(
                          options: const [(false, 'Left'), (true, 'Justify')],
                          selected: s.justifyText,
                          palette: palette,
                          onChanged: (v) => controller
                              .updateSettings(s.copyWith(justifyText: v)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel(
                          'PARAGRAPH SPACING', palette: palette),
                      _card(
                        palette,
                        child: Column(
                          children: [
                            _segmentRow<double>(
                              options: const [
                                (10.0, 'Tight'),
                                (16.0, 'Normal'),
                                (26.0, 'Loose'),
                              ],
                              selected: (s.paragraphSpacing - 10).abs() < 1.5
                                  ? 10.0
                                  : ((s.paragraphSpacing - 26).abs() < 1.5
                                      ? 26.0
                                      : 16.0),
                              palette: palette,
                              onChanged: (v) => controller.updateSettings(
                                  s.copyWith(paragraphSpacing: v)),
                            ),
                            Slider(
                              value: s.paragraphSpacing,
                              min: 4,
                              max: 40,
                              divisions: 18,
                              onChanged: (v) => controller.updateSettings(
                                  s.copyWith(paragraphSpacing: v)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel('LINE SPACING', palette: palette),
                      _card(
                        palette,
                        child: Column(
                          children: [
                            _segmentRow<double>(
                              options: const [
                                (1.3, 'Tight'),
                                (1.65, 'Normal'),
                                (2.0, 'Loose'),
                              ],
                              selected: (s.lineHeight - 1.3).abs() < 0.1
                                  ? 1.3
                                  : ((s.lineHeight - 2.0).abs() < 0.1
                                      ? 2.0
                                      : 1.65),
                              palette: palette,
                              onChanged: (v) => controller
                                  .updateSettings(s.copyWith(lineHeight: v)),
                            ),
                            Slider(
                              value: s.lineHeight,
                              min: 1.1,
                              max: 2.4,
                              divisions: 13,
                              onChanged: (v) => controller
                                  .updateSettings(s.copyWith(lineHeight: v)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel('MARGIN', palette: palette),
                      _card(
                        palette,
                        child: Column(
                          children: [
                            _segmentRow<double>(
                              options: const [
                                (14.0, 'Narrow'),
                                (24.0, 'Normal'),
                                (38.0, 'Wide'),
                              ],
                              selected: (s.horizontalMargin - 14).abs() < 3
                                  ? 14.0
                                  : ((s.horizontalMargin - 38).abs() < 3
                                      ? 38.0
                                      : 24.0),
                              palette: palette,
                              onChanged: (v) => controller.updateSettings(
                                  s.copyWith(horizontalMargin: v)),
                            ),
                            Slider(
                              value: s.horizontalMargin,
                              min: 8,
                              max: 64,
                              divisions: 14,
                              onChanged: (v) => controller.updateSettings(
                                  s.copyWith(horizontalMargin: v)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel('TOP & BOTTOM', palette: palette),
                      _card(
                        palette,
                        child: Column(
                          children: [
                            _segmentRow<bool>(
                              options: const [(true, 'Auto'), (false, 'Custom')],
                              selected: (s.verticalMargin - 20).abs() < 0.5,
                              palette: palette,
                              onChanged: (auto) => controller.updateSettings(
                                s.copyWith(verticalMargin: auto ? 20.0 : 36.0),
                              ),
                            ),
                            if ((s.verticalMargin - 20).abs() >= 0.5)
                              Slider(
                                value: s.verticalMargin,
                                min: 8,
                                max: 72,
                                divisions: 16,
                                onChanged: (v) => controller.updateSettings(
                                    s.copyWith(verticalMargin: v)),
                              ),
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
                      const SizedBox(height: 14),
                      SubscreenSectionLabel(
                          'CHAPTER-END NOTE', palette: palette),
                      _card(
                        palette,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _segmentRow<bool>(
                              options: const [(true, 'Show'), (false, 'Hide')],
                              selected: s.showChapterEndNote,
                              palette: palette,
                              onChanged: (v) => controller.updateSettings(
                                  s.copyWith(showChapterEndNote: v)),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'A local note line after every chapter in Scroll mode. Stored strictly on this device.',
                              style: TextStyle(
                                color: palette.mutedText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel('PAGE LABELS', palette: palette),
                      _card(
                        palette,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Chapter line',
                                style: TextStyle(
                                    fontSize: 13, color: palette.mutedText)),
                            const SizedBox(height: 6),
                            _segmentRow<bool>(
                              options: const [(true, 'Show'), (false, 'Hide')],
                              selected: s.showPageChapterLine,
                              palette: palette,
                              onChanged: (v) => controller.updateSettings(
                                  s.copyWith(showPageChapterLine: v)),
                            ),
                            const SizedBox(height: 10),
                            Text('Page number',
                                style: TextStyle(
                                    fontSize: 13, color: palette.mutedText)),
                            const SizedBox(height: 6),
                            _segmentRow<bool>(
                              options: const [(true, 'Show'), (false, 'Hide')],
                              selected: s.showPageNumber,
                              palette: palette,
                              onChanged: (v) => controller.updateSettings(
                                  s.copyWith(showPageNumber: v)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel('CHAPTER LENGTH', palette: palette),
                      _card(
                        palette,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _segmentRow<String>(
                              options: const [
                                ('off', 'Off'),
                                ('words', 'Words'),
                                ('time', 'Time'),
                              ],
                              selected: s.chapterLengthMode,
                              palette: palette,
                              onChanged: (v) => controller.updateSettings(
                                  s.copyWith(chapterLengthMode: v)),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Shows chapter word count or estimated time left next to the progress bar.',
                              style: TextStyle(
                                color: palette.mutedText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel('AUTO-TURN', palette: palette),
                      _card(
                        palette,
                        child: _boolToggleRow(
                          null,
                          s.autoTurnEnabled,
                          palette,
                          (v) => controller
                              .updateSettings(s.copyWith(autoTurnEnabled: v)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel(
                          'SCREEN READER TOOLBAR', palette: palette),
                      _card(
                        palette,
                        child: _segmentRow<bool>(
                          options: const [
                            (true, 'Keep on-screen'),
                            (false, 'Auto-hide'),
                          ],
                          selected: s.keepToolbarForScreenReader,
                          palette: palette,
                          onChanged: (v) => controller.updateSettings(
                              s.copyWith(keepToolbarForScreenReader: v)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel(
                          'INFINITE SCROLL', palette: palette),
                      _card(
                        palette,
                        child: _boolToggleRow(
                          null,
                          s.infiniteScroll,
                          palette,
                          (v) => controller
                              .updateSettings(s.copyWith(infiniteScroll: v)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel('TAP SCROLL', palette: palette),
                      _card(
                        palette,
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Slider(
                                    value: s.tapScrollFraction,
                                    min: 0.3,
                                    max: 1.0,
                                    divisions: 14,
                                    onChanged: (v) => controller.updateSettings(
                                        s.copyWith(tapScrollFraction: v)),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${(s.tapScrollFraction * 100).round()}%',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    color: palette.accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            _segmentRow<double>(
                              options: const [
                                (0.45, 'Short'),
                                (0.60, 'Half page'),
                                (0.90, 'Full page'),
                              ],
                              selected: (s.tapScrollFraction - 0.45).abs() < 0.08
                                  ? 0.45
                                  : ((s.tapScrollFraction - 0.60).abs() < 0.08
                                      ? 0.60
                                      : 0.90),
                              palette: palette,
                              onChanged: (v) => controller.updateSettings(
                                  s.copyWith(tapScrollFraction: v)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel('TAP ZONES', palette: palette),
                      _card(
                        palette,
                        child: _segmentRow<String>(
                          options: const [
                            ('bottom', 'Bottom only'),
                            ('both', 'Top + bottom'),
                            ('off', 'Off'),
                          ],
                          selected: s.tapZonesMode,
                          palette: palette,
                          onChanged: (v) => controller
                              .updateSettings(s.copyWith(tapZonesMode: v)),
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
                      const SizedBox(height: 18),
                      SubscreenSectionLabel(
                        'BUTTONS ON THE SELECTION TOOLBAR',
                        palette: palette,
                      ),
                      _card(
                        palette,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              secondary: Icon(Icons.brush_outlined,
                                  color: palette.text, size: 20),
                              title: Text(
                                'Highlight colours',
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: palette.text,
                                ),
                              ),
                              value: s.showHighlightColorsInToolbar,
                              onChanged: (v) => controller.updateSettings(
                                s.copyWith(showHighlightColorsInToolbar: v),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _toolbarBucket(
                              context,
                              palette: palette,
                              title: 'ON THE TOOLBAR',
                              bucketId: 'primary',
                              items: s.toolbarActionsPrimary,
                              highlighted: true,
                              emptyHint: 'Tap an action below to add here',
                            ),
                            const SizedBox(height: 14),
                            _toolbarBucket(
                              context,
                              palette: palette,
                              title: 'UNDER ...',
                              bucketId: 'overflow',
                              items: s.toolbarActionsOverflow,
                              highlighted: false,
                              emptyHint: 'No overflow actions',
                            ),
                            const SizedBox(height: 14),
                            _toolbarBucket(
                              context,
                              palette: palette,
                              title: 'HIDDEN',
                              bucketId: 'hidden',
                              items: s.toolbarActionsHidden,
                              highlighted: false,
                              emptyHint: 'Tap an action to move it here',
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Tap any action to move it between the toolbar, overflow menu, or hidden bucket. The toolbar keeps the order you set.',
                              style: TextStyle(
                                color: palette.mutedText,
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                          ],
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

  static const _toolbarLabels = <String, (String, IconData)>{
    'copy': ('Copy', Icons.copy_rounded),
    'translate': ('Translate', Icons.translate_rounded),
    'search': ('Search', Icons.search_rounded),
    'listen': ('Listen here', Icons.play_circle_outline_rounded),
    'pronounce': ('Pronounce', Icons.record_voice_over_outlined),
    'dictionary': ('Dictionary', Icons.menu_book_outlined),
    'lookup': ('Look up online', Icons.public_rounded),
    'character': ('Character', Icons.badge_outlined),
    'speak': ('Speak', Icons.volume_up_outlined),
    'speed': ('Speed read here', Icons.speed_rounded),
    'replace': ('Replace', Icons.find_replace_rounded),
  };

  void _moveToolbarAction(
    BuildContext context,
    ReaderThemePalette palette,
    String actionId,
    String fromBucket,
  ) {
    final label = _toolbarLabels[actionId]?.$1 ?? actionId;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Move "$label"',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 20,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 10),
              for (final dest in const [
                ('primary', 'On the toolbar'),
                ('overflow', 'Under ...'),
                ('hidden', 'Hidden'),
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    fromBucket == dest.$1
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: fromBucket == dest.$1
                        ? palette.accent
                        : palette.mutedText,
                  ),
                  title: Text(dest.$2),
                  onTap: () {
                    final s = controller.settings;
                    final primary = List<String>.from(s.toolbarActionsPrimary)
                      ..remove(actionId);
                    final overflow = List<String>.from(s.toolbarActionsOverflow)
                      ..remove(actionId);
                    final hidden = List<String>.from(s.toolbarActionsHidden)
                      ..remove(actionId);
                    switch (dest.$1) {
                      case 'primary':
                        primary.add(actionId);
                      case 'overflow':
                        overflow.add(actionId);
                      default:
                        hidden.add(actionId);
                    }
                    controller.updateSettings(
                      s.copyWith(
                        toolbarActionsPrimary: primary,
                        toolbarActionsOverflow: overflow,
                        toolbarActionsHidden: hidden,
                      ),
                    );
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolbarBucket(
    BuildContext context, {
    required ReaderThemePalette palette,
    required String title,
    required String bucketId,
    required List<String> items,
    required bool highlighted,
    required String emptyHint,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 10.5,
              letterSpacing: 1.4,
              color: palette.mutedText,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.background.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: highlighted
                    ? palette.accent.withValues(alpha: 0.45)
                    : palette.border,
              ),
            ),
            child: items.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                      child: Text(
                        emptyHint,
                        style: TextStyle(
                          color: palette.mutedText,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final id in items)
                        InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => _moveToolbarAction(
                            context,
                            palette,
                            id,
                            bucketId,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surfaceElevated,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: palette.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _toolbarLabels[id]?.$2 ??
                                      Icons.tune_rounded,
                                  size: 14,
                                  color: palette.text,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _toolbarLabels[id]?.$1 ?? id,
                                  style: TextStyle(
                                    color: palette.text,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      );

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
