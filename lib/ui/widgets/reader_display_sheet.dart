import 'package:flutter/material.dart';

import '../../models/settings.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import 'reader_background.dart';

/// Reference-matched 3-tab Display modal bottom sheet (`Text` | `Look` | `Reading`)
/// implementing screenshots `jzcz8t`, `3hahe4`, `rytl2z`, `gkw8aw`, `1l9390`,
/// `had1gr`, and `t73p2d`.
Future<void> showReaderDisplaySheet({
  required BuildContext context,
  required AppController controller,
  required VoidCallback onSwitchReadingMode,
  required VoidCallback onSyncAutoTurn,
  required VoidCallback onOpenTermReplacement,
  required VoidCallback onOpenSpeedRead,
  required VoidCallback onOpenReaderSettings,
  required VoidCallback onReloadChapter,
  required bool canOpenSourcePage,
  required VoidCallback onOpenSourcePage,
  int termRuleCount = 0,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _ReaderDisplaySheetBody(
      controller: controller,
      onSwitchReadingMode: onSwitchReadingMode,
      onSyncAutoTurn: onSyncAutoTurn,
      onOpenTermReplacement: onOpenTermReplacement,
      onOpenSpeedRead: onOpenSpeedRead,
      onOpenReaderSettings: onOpenReaderSettings,
      onReloadChapter: onReloadChapter,
      canOpenSourcePage: canOpenSourcePage,
      onOpenSourcePage: onOpenSourcePage,
      termRuleCount: termRuleCount,
    ),
  );
}

class _ReaderDisplaySheetBody extends StatefulWidget {
  const _ReaderDisplaySheetBody({
    required this.controller,
    required this.onSwitchReadingMode,
    required this.onSyncAutoTurn,
    required this.onOpenTermReplacement,
    required this.onOpenSpeedRead,
    required this.onOpenReaderSettings,
    required this.onReloadChapter,
    required this.canOpenSourcePage,
    required this.onOpenSourcePage,
    required this.termRuleCount,
  });

  final AppController controller;
  final VoidCallback onSwitchReadingMode;
  final VoidCallback onSyncAutoTurn;
  final VoidCallback onOpenTermReplacement;
  final VoidCallback onOpenSpeedRead;
  final VoidCallback onOpenReaderSettings;
  final VoidCallback onReloadChapter;
  final bool canOpenSourcePage;
  final VoidCallback onOpenSourcePage;
  final int termRuleCount;

  @override
  State<_ReaderDisplaySheetBody> createState() =>
      _ReaderDisplaySheetBodyState();
}

class _ReaderDisplaySheetBodyState extends State<_ReaderDisplaySheetBody> {
  int _tab = 0; // 0: Text, 1: Look, 2: Reading
  String? _expandedCustom; // 'para', 'line', 'margin', 'vmargin'

  void _showCustomThemeDialog(
    BuildContext context,
    ReaderSettings s,
    ReaderThemePalette palette,
  ) {
    final bgCtrl = TextEditingController(
      text: s.customBackground.toRadixString(16).substring(2).toUpperCase(),
    );
    final fgCtrl = TextEditingController(
      text: s.customText.toRadixString(16).substring(2).toUpperCase(),
    );
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Custom theme'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: bgCtrl,
              decoration: const InputDecoration(
                labelText: 'Background hex (RRGGBB)',
                prefixText: '#',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: fgCtrl,
              decoration: const InputDecoration(
                labelText: 'Text hex (RRGGBB)',
                prefixText: '#',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final bg = int.tryParse('FF${bgCtrl.text.trim()}', radix: 16);
              final fg = int.tryParse('FF${fgCtrl.text.trim()}', radix: 16);
              if (bg != null && fg != null) {
                widget.controller.updateSettings(
                  s.copyWith(
                    themePreset: ReaderThemePreset.custom,
                    customBackground: bg,
                    customText: fg,
                    readerBackgroundTexture: 'none',
                  ),
                );
              }
              Navigator.pop(ctx);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (ctx, _) {
        final s = widget.controller.settings;
        final palette = ReaderThemePalette.resolve(
          s,
          systemBrightness: MediaQuery.platformBrightnessOf(ctx),
        );
        final sheetBg = palette.surface;
        final chipBg = palette.surfaceElevated;

        return Material(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.62,
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                // Drag handle
                Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(top: 10, bottom: 14),
                  decoration: BoxDecoration(
                    color: palette.mutedText.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                // 3-tab segmented pill bar: Text | Look | Reading
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: chipBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        _segmentTab(
                          palette: palette,
                          selected: _tab == 0,
                          icon: Icons.text_fields_rounded,
                          label: 'Text',
                          onTap: () => setState(() => _tab = 0),
                        ),
                        _segmentTab(
                          palette: palette,
                          selected: _tab == 1,
                          icon: Icons.palette_outlined,
                          label: 'Look',
                          onTap: () => setState(() => _tab = 1),
                        ),
                        _segmentTab(
                          palette: palette,
                          selected: _tab == 2,
                          icon: Icons.menu_book_outlined,
                          label: 'Reading',
                          onTap: () => setState(() => _tab = 2),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    children: [
                      if (_tab == 0) ..._buildTextTab(s, palette),
                      if (_tab == 1) ..._buildLookTab(ctx, s, palette),
                      if (_tab == 2) ..._buildReadingTab(ctx, s, palette),
                    ],
                  ),
                ),
              ],
            ),
            ),
          ),
        );
      },
    );
  }

  Widget _segmentTab({
    required ReaderThemePalette palette,
    required bool selected,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? palette.background : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: palette.isDark ? 0.25 : 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? palette.accent : palette.mutedText,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? palette.text : palette.mutedText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildTextTab(ReaderSettings s, ReaderThemePalette palette) {
    final paraPreset = _matchSpacing(s.paragraphSpacing, 8, 16, 26);
    final linePreset = _matchDouble(s.lineHeight, 1.35, 1.65, 2.0);
    final marginPreset = _matchSpacing(s.horizontalMargin, 14, 24, 38);
    final isVAuto = (s.verticalMargin - 20).abs() < 1.5;

    return [
      // Size row: A | slider | A 20
      Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(
              'Size',
              style: TextStyle(
                color: palette.text,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
          Text('A', style: TextStyle(fontSize: 12, color: palette.mutedText)),
          Expanded(
            child: Slider(
              value: s.fontSize.clamp(12.0, 36.0),
              min: 12,
              max: 36,
              divisions: 24,
              onChanged: (v) =>
                  widget.controller.updateSettings(s.copyWith(fontSize: v)),
            ),
          ),
          Text(
            'A',
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 20,
              color: palette.text,
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 24,
            child: Text(
              '${s.fontSize.round()}',
              textAlign: TextAlign.end,
              style: TextStyle(
                color: palette.accent,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      // Font horizontal chips
      _labeledRow(
        palette: palette,
        label: 'Font',
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in ReaderFontOption.values) ...[
                _optionChip(
                  palette: palette,
                  label: f.label,
                  selected: s.fontOption == f,
                  fontFamily: f.familyName,
                  onTap: () => widget.controller
                      .updateSettings(s.copyWith(fontOption: f)),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      // Align: Left | Justify
      _labeledRow(
        palette: palette,
        label: 'Align',
        child: Row(
          children: [
            Expanded(
              child: _optionChip(
                palette: palette,
                label: 'Left',
                icon: Icons.format_align_left_rounded,
                selected: !s.justifyText,
                onTap: () => widget.controller
                    .updateSettings(s.copyWith(justifyText: false)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _optionChip(
                palette: palette,
                label: 'Justify',
                icon: Icons.format_align_justify_rounded,
                selected: s.justifyText,
                onTap: () => widget.controller
                    .updateSettings(s.copyWith(justifyText: true)),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      // Paragraph spacing
      _labeledRow(
        palette: palette,
        label: 'Paragraph\nspacing',
        child: Row(
          children: [
            for (final item in [
              ('Tight', 8.0),
              ('Normal', 16.0),
              ('Loose', 26.0),
            ]) ...[
              Expanded(
                child: _optionChip(
                  palette: palette,
                  label: item.$1,
                  selected: paraPreset == item.$1 && _expandedCustom != 'para',
                  compact: true,
                  onTap: () {
                    setState(() => _expandedCustom = null);
                    widget.controller
                        .updateSettings(s.copyWith(paragraphSpacing: item.$2));
                  },
                ),
              ),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: _optionChip(
                palette: palette,
                label: 'Custom',
                selected: paraPreset == 'Custom' || _expandedCustom == 'para',
                compact: true,
                onTap: () => setState(
                  () => _expandedCustom =
                      _expandedCustom == 'para' ? null : 'para',
                ),
              ),
            ),
          ],
        ),
      ),
      if (_expandedCustom == 'para')
        Slider(
          value: s.paragraphSpacing.clamp(4.0, 40.0),
          min: 4,
          max: 40,
          divisions: 18,
          label: '${s.paragraphSpacing.round()} px',
          onChanged: (v) =>
              widget.controller.updateSettings(s.copyWith(paragraphSpacing: v)),
        ),
      const SizedBox(height: 12),
      // Line spacing
      _labeledRow(
        palette: palette,
        label: 'Line spacing',
        child: Row(
          children: [
            for (final item in [
              ('Tight', 1.35),
              ('Normal', 1.65),
              ('Loose', 2.0),
            ]) ...[
              Expanded(
                child: _optionChip(
                  palette: palette,
                  label: item.$1,
                  selected: linePreset == item.$1 && _expandedCustom != 'line',
                  compact: true,
                  onTap: () {
                    setState(() => _expandedCustom = null);
                    widget.controller
                        .updateSettings(s.copyWith(lineHeight: item.$2));
                  },
                ),
              ),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: _optionChip(
                palette: palette,
                label: 'Custom',
                selected: linePreset == 'Custom' || _expandedCustom == 'line',
                compact: true,
                onTap: () => setState(
                  () => _expandedCustom =
                      _expandedCustom == 'line' ? null : 'line',
                ),
              ),
            ),
          ],
        ),
      ),
      if (_expandedCustom == 'line')
        Slider(
          value: s.lineHeight.clamp(1.1, 2.4),
          min: 1.1,
          max: 2.4,
          divisions: 13,
          label: s.lineHeight.toStringAsFixed(2),
          onChanged: (v) =>
              widget.controller.updateSettings(s.copyWith(lineHeight: v)),
        ),
      const SizedBox(height: 12),
      // Margin
      _labeledRow(
        palette: palette,
        label: 'Margin',
        child: Row(
          children: [
            for (final item in [
              ('Narrow', 14.0),
              ('Normal', 24.0),
              ('Wide', 38.0),
            ]) ...[
              Expanded(
                child: _optionChip(
                  palette: palette,
                  label: item.$1,
                  selected:
                      marginPreset == item.$1 && _expandedCustom != 'margin',
                  compact: true,
                  onTap: () {
                    setState(() => _expandedCustom = null);
                    widget.controller
                        .updateSettings(s.copyWith(horizontalMargin: item.$2));
                  },
                ),
              ),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: _optionChip(
                palette: palette,
                label: 'Custom',
                selected:
                    marginPreset == 'Custom' || _expandedCustom == 'margin',
                compact: true,
                onTap: () => setState(
                  () => _expandedCustom =
                      _expandedCustom == 'margin' ? null : 'margin',
                ),
              ),
            ),
          ],
        ),
      ),
      if (_expandedCustom == 'margin')
        Slider(
          value: s.horizontalMargin.clamp(8.0, 64.0),
          min: 8,
          max: 64,
          divisions: 14,
          label: '${s.horizontalMargin.round()} px',
          onChanged: (v) =>
              widget.controller.updateSettings(s.copyWith(horizontalMargin: v)),
        ),
      const SizedBox(height: 12),
      // Top & bottom
      _labeledRow(
        palette: palette,
        label: 'Top & bottom',
        child: Row(
          children: [
            Expanded(
              child: _optionChip(
                palette: palette,
                label: 'Auto',
                selected: isVAuto && _expandedCustom != 'vmargin',
                onTap: () {
                  setState(() => _expandedCustom = null);
                  widget.controller
                      .updateSettings(s.copyWith(verticalMargin: 20));
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _optionChip(
                palette: palette,
                label: 'Custom',
                selected: !isVAuto || _expandedCustom == 'vmargin',
                onTap: () => setState(
                  () => _expandedCustom =
                      _expandedCustom == 'vmargin' ? null : 'vmargin',
                ),
              ),
            ),
          ],
        ),
      ),
      if (_expandedCustom == 'vmargin')
        Slider(
          value: s.verticalMargin.clamp(8.0, 72.0),
          min: 8,
          max: 72,
          divisions: 16,
          label: '${s.verticalMargin.round()} px',
          onChanged: (v) =>
              widget.controller.updateSettings(s.copyWith(verticalMargin: v)),
        ),
      const SizedBox(height: 8),
      Divider(color: palette.border.withValues(alpha: 0.6)),
      _switchRow(
        palette: palette,
        label: 'Italic dialogue',
        value: s.italicDialogue,
        onChanged: (v) =>
            widget.controller.updateSettings(s.copyWith(italicDialogue: v)),
      ),
      _switchRow(
        palette: palette,
        label: 'Drop cap',
        value: s.dropCap,
        onChanged: (v) =>
            widget.controller.updateSettings(s.copyWith(dropCap: v)),
      ),
      _switchRow(
        palette: palette,
        label: 'Paragraph indent',
        value: s.paragraphIndent,
        onChanged: (v) =>
            widget.controller.updateSettings(s.copyWith(paragraphIndent: v)),
      ),
    ];
  }

  List<Widget> _buildLookTab(
    BuildContext context,
    ReaderSettings s,
    ReaderThemePalette palette,
  ) {
    final themes = <(ReaderThemePreset, String, Color, Color)>[
      (ReaderThemePreset.light, 'Light', const Color(0xFFFAF9F6), const Color(0xFF1F1D1A)),
      (ReaderThemePreset.sepia, 'Sepia', const Color(0xFFF3EBD8), const Color(0xFF2F2418)),
      (ReaderThemePreset.sage, 'Sage', const Color(0xFFE6ECE2), const Color(0xFF202B22)),
      (ReaderThemePreset.dark, 'Dark', const Color(0xFF121211), const Color(0xFFEBE7E0)),
      (ReaderThemePreset.voidDark, 'Void', const Color(0xFF23252A), const Color(0xFFEAE8E3)),
      (ReaderThemePreset.amoled, 'AMOLED', const Color(0xFF000000), const Color(0xFFECEAE6)),
      (ReaderThemePreset.eink, 'E-ink', const Color(0xFFFFFFFF), const Color(0xFF000000)),
    ];

    final row1 = ReaderBackgroundPreset.presets.take(7).toList();
    final row2 = ReaderBackgroundPreset.presets.skip(7).toList();

    return [
      _sectionHeader(palette, 'Theme'),
      const SizedBox(height: 10),
      GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.45,
        children: [
          for (final t in themes)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => widget.controller.updateSettings(
                s.copyWith(
                  themePreset: t.$1,
                  amoledBlack: t.$1 == ReaderThemePreset.amoled,
                  einkHighContrast: t.$1 == ReaderThemePreset.eink,
                  matchDeviceTheme: false,
                ),
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: t.$3,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: s.themePreset == t.$1
                        ? palette.accent
                        : palette.border,
                    width: s.themePreset == t.$1 ? 2.2 : 1.0,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Aa',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 17,
                        color: t.$4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      t.$2,
                      style: TextStyle(
                        fontSize: 11,
                        color: t.$4.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _showCustomThemeDialog(context, s, palette),
            child: Container(
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: s.themePreset == ReaderThemePreset.custom
                      ? palette.accent
                      : palette.border,
                  width: s.themePreset == ReaderThemePreset.custom ? 2.2 : 1.0,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_rounded, size: 18, color: palette.accent),
                  Text(
                    'New',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.mutedText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      _switchRow(
        palette: palette,
        label: 'Match device',
        value: s.matchDeviceTheme,
        onChanged: (v) => widget.controller.updateSettings(
          s.copyWith(
            matchDeviceTheme: v,
            themePreset: v ? ReaderThemePreset.system : s.themePreset,
          ),
        ),
      ),
      const SizedBox(height: 8),
      _sectionHeader(palette, 'Background'),
      const SizedBox(height: 10),
      Wrap(
        spacing: 10,
        runSpacing: 12,
        children: [
          for (final p in [...row1, ...row2])
            ReaderTextureSwatch(
              preset: p,
              selected: s.readerBackgroundTexture == p.id,
              borderColor: palette.border,
              selectedColor: palette.accent,
              labelColor: palette.text,
              onTap: () => widget.controller
                  .updateSettings(s.copyWith(readerBackgroundTexture: p.id)),
            ),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _showCustomThemeDialog(context, s, palette),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.border),
                  ),
                  child: Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 18,
                    color: palette.accent,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Add',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: palette.text.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _buildReadingTab(
    BuildContext context,
    ReaderSettings s,
    ReaderThemePalette palette,
  ) {
    final isScroll = s.readingMode == ReadingMode.scroll;
    return [
      _sectionHeader(palette, 'Layout'),
      const SizedBox(height: 10),
      _labeledRow(
        palette: palette,
        label: 'Reading mode',
        child: Row(
          children: [
            Expanded(
              child: _optionChip(
                palette: palette,
                label: 'Scroll',
                selected: isScroll,
                onTap: () {
                  widget.controller
                      .updateSettings(s.copyWith(readingMode: ReadingMode.scroll));
                  widget.onSwitchReadingMode();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _optionChip(
                palette: palette,
                label: 'Pages',
                selected: !isScroll,
                onTap: () {
                  final nextMode = s.pageEffect == 'curl'
                      ? ReadingMode.curl
                      : ReadingMode.pages;
                  widget.controller
                      .updateSettings(s.copyWith(readingMode: nextMode));
                  widget.onSwitchReadingMode();
                },
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      _switchRow(
        palette: palette,
        label: 'Chapter line',
        value: s.showPageChapterLine,
        onChanged: (v) =>
            widget.controller.updateSettings(s.copyWith(showPageChapterLine: v)),
      ),
      _switchRow(
        palette: palette,
        label: 'Page number',
        value: s.showPageNumber,
        onChanged: (v) =>
            widget.controller.updateSettings(s.copyWith(showPageNumber: v)),
      ),
      _switchRow(
        palette: palette,
        label: 'Bilingual view',
        value: s.bilingualMode,
        onChanged: (v) =>
            widget.controller.updateSettings(s.copyWith(bilingualMode: v)),
      ),
      const SizedBox(height: 12),
      _sectionHeader(palette, 'Turning pages'),
      const SizedBox(height: 10),
      _labeledRow(
        palette: palette,
        label: 'Page effect',
        child: Row(
          children: [
            for (final eff in [
              ('slide', 'Slide'),
              ('curl', 'Curl'),
              ('fade', 'Fade'),
              ('cover', 'Cover'),
            ]) ...[
              Expanded(
                child: _optionChip(
                  palette: palette,
                  label: eff.$2,
                  compact: true,
                  selected: s.pageEffect == eff.$1,
                  onTap: () {
                    final nextMode = eff.$1 == 'curl' && !isScroll
                        ? ReadingMode.curl
                        : (eff.$1 != 'curl' && s.readingMode == ReadingMode.curl
                            ? ReadingMode.pages
                            : s.readingMode);
                    widget.controller.updateSettings(
                      s.copyWith(pageEffect: eff.$1, readingMode: nextMode),
                    );
                  },
                ),
              ),
              if (eff.$1 != 'cover') const SizedBox(width: 6),
            ],
          ],
        ),
      ),
      const SizedBox(height: 6),
      _switchRow(
        palette: palette,
        label: 'Vibrate on page turn',
        value: s.vibrateOnPageTurn,
        onChanged: (v) =>
            widget.controller.updateSettings(s.copyWith(vibrateOnPageTurn: v)),
      ),
      _switchRow(
        palette: palette,
        label: 'Battery percentage',
        value: s.showBatteryInReader,
        onChanged: (v) =>
            widget.controller.updateSettings(s.copyWith(showBatteryInReader: v)),
      ),
      _switchRow(
        palette: palette,
        label: 'Auto-turn pages',
        value: s.autoTurnEnabled,
        onChanged: (v) {
          widget.controller.updateSettings(s.copyWith(autoTurnEnabled: v));
          widget.onSyncAutoTurn();
        },
      ),
      const SizedBox(height: 6),
      _labeledRow(
        palette: palette,
        label: 'Chapter length',
        child: Row(
          children: [
            for (final mode in [
              ('off', 'Off'),
              ('words', 'Words'),
              ('time', 'Time'),
            ]) ...[
              Expanded(
                child: _optionChip(
                  palette: palette,
                  label: mode.$2,
                  compact: true,
                  selected: s.chapterLengthMode == mode.$1,
                  onTap: () => widget.controller
                      .updateSettings(s.copyWith(chapterLengthMode: mode.$1)),
                ),
              ),
              if (mode.$1 != 'time') const SizedBox(width: 6),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      _sectionHeader(palette, 'Tools'),
      _navRow(
        palette: palette,
        label: 'Term replacement',
        value: widget.termRuleCount == 0
            ? 'None yet'
            : '${widget.termRuleCount} rule(s)',
        onTap: () {
          Navigator.pop(context);
          widget.onOpenTermReplacement();
        },
      ),
      _navRow(
        palette: palette,
        label: 'Speed Read (RSVP)',
        value: '${s.speedReadWpm} WPM',
        onTap: () {
          Navigator.pop(context);
          widget.onOpenSpeedRead();
        },
      ),
      _navRow(
        palette: palette,
        label: 'Toolbar buttons',
        value: '${s.toolbarActionsPrimary.length}',
        onTap: () {
          Navigator.pop(context);
          widget.onOpenReaderSettings();
        },
      ),
      const SizedBox(height: 12),
      _sectionHeader(palette, 'This chapter'),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.refresh_rounded, color: palette.accent, size: 20),
        title: Text(
          'Reload chapter',
          style: TextStyle(color: palette.text, fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          'Fetch this chapter again from the source. Use it when the text looks wrong or incomplete.',
          style: TextStyle(color: palette.mutedText, fontSize: 12),
        ),
        trailing: Icon(Icons.chevron_right_rounded, color: palette.mutedText),
        onTap: () {
          Navigator.pop(context);
          widget.onReloadChapter();
        },
      ),
      if (widget.canOpenSourcePage)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading:
              Icon(Icons.open_in_browser_rounded, color: palette.accent, size: 20),
          title: Text(
            'Open source page',
            style: TextStyle(color: palette.text, fontWeight: FontWeight.w500),
          ),
          subtitle: Text(
            'Inspect or re-save this chapter manually in the in-app browser.',
            style: TextStyle(color: palette.mutedText, fontSize: 12),
          ),
          trailing: Icon(Icons.chevron_right_rounded, color: palette.mutedText),
          onTap: () {
            Navigator.pop(context);
            widget.onOpenSourcePage();
          },
        ),
    ];
  }

  Widget _sectionHeader(ReaderThemePalette palette, String text) {
    return Row(
      children: [
        Text(
          text,
          style: TextStyle(
            color: palette.text,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Divider(
            height: 1,
            color: palette.border.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }

  Widget _labeledRow({
    required ReaderThemePalette palette,
    required String label,
    required Widget child,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 88,
          child: Text(
            label,
            style: TextStyle(
              color: palette.text,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              height: 1.15,
            ),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }

  Widget _optionChip({
    required ReaderThemePalette palette,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
    String? fontFamily,
    bool compact = false,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 14,
          vertical: compact ? 9 : 10,
        ),
        decoration: BoxDecoration(
          color: selected
              ? palette.accent.withValues(alpha: palette.isDark ? 0.22 : 0.14)
              : palette.surfaceElevated,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected ? palette.accent : Colors.transparent,
            width: 1.4,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 15,
                color: selected ? palette.accent : palette.mutedText,
              ),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: fontFamily,
                  fontSize: compact ? 12 : 13,
                  color: selected ? palette.accent : palette.mutedText,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _switchRow({
    required ReaderThemePalette palette,
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: palette.text,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: palette.accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _navRow({
    required ReaderThemePalette palette,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Text(
              value,
              style: TextStyle(color: palette.mutedText, fontSize: 13),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 18, color: palette.mutedText),
          ],
        ),
      ),
    );
  }

  String _matchSpacing(double val, double a, double b, double c) {
    if ((val - a).abs() < 1.5) return 'Tight';
    if ((val - b).abs() < 1.5) return 'Normal';
    if ((val - c).abs() < 1.5) return 'Loose';
    return 'Custom';
  }

  String _matchDouble(double val, double a, double b, double c) {
    if ((val - a).abs() < 0.06) return 'Tight';
    if ((val - b).abs() < 0.06) return 'Normal';
    if ((val - c).abs() < 0.06) return 'Loose';
    return 'Custom';
  }
}
