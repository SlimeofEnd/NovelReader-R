import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/settings.dart';
import '../../services/translation_service.dart';
import '../../services/tts_engine.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/book_cover.dart';
import '../widgets/pill_app_bar.dart';
import 'listening_screen.dart';

// ---------------------------------------------------------------------------
// 1. Listening Settings Screen
// ---------------------------------------------------------------------------

class ListeningSettingsScreen extends StatelessWidget {
  const ListeningSettingsScreen({super.key, required this.controller});
  final AppController controller;

  void _showPronunciationSheet(BuildContext context, ReaderThemePalette palette) {
    final rules = controller.termRules;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pronunciation rules',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 22,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Active Term Replacement rules also customize how names and terms are read aloud offline.',
                style: TextStyle(color: palette.mutedText, fontSize: 13),
              ),
              const SizedBox(height: 14),
              if (rules.isEmpty)
                Text(
                  'No pronunciation or replacement rules yet. Open any novel\'s Tools → Term Replacement to add rules.',
                  style: TextStyle(color: palette.mutedText, fontSize: 13.5),
                )
              else
                for (final r in rules.take(6))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(
                          r.enabled
                              ? Icons.check_circle_outline_rounded
                              : Icons.pause_circle_outline_rounded,
                          size: 18,
                          color: r.enabled ? palette.accent : palette.mutedText,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${r.pattern}  →  ${r.replacement}',
                            style: TextStyle(color: palette.text, fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showVoicePicker(BuildContext context, ReaderThemePalette palette) {
    final s = controller.settings;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select narrator voice',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 22,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 10),
              for (final v in VoiceCatalog.voices)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    s.selectedVoiceId == v.id
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: s.selectedVoiceId == v.id
                        ? palette.accent
                        : palette.mutedText,
                  ),
                  title: Text(v.name),
                  subtitle: Text('${v.languageLabel} · ${v.style}'),
                  onTap: () {
                    controller.updateSettings(
                      s.copyWith(selectedVoiceId: v.id),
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

  @override
  Widget build(BuildContext context) {
    const speedPresets = <double>[0.75, 1.0, 1.5, 2.0, 2.5, 3.0];

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final s = controller.settings;
        final palette = ReaderThemePalette.resolve(
          s,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );
        final voice = VoiceCatalog.byId(s.selectedVoiceId);
        final isOnline = s.ttsVoiceSource == 'online';
        final activeRules = controller.termRules.where((r) => r.enabled).length;
        final totalRules = controller.termRules.length;

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PillAppBar(title: 'Listening settings', palette: palette),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 110),
                    children: [
                      // VOICE SOURCE header + EXPERIMENTAL badge
                      Row(
                        children: [
                          Expanded(
                            child: SubscreenSectionLabel(
                              'VOICE SOURCE',
                              palette: palette,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: palette.border),
                              color: palette.surface,
                            ),
                            child: Text(
                              'EXPERIMENTAL',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10,
                                letterSpacing: 1.0,
                                color: palette.mutedText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _segmentBar<String>(
                        palette: palette,
                        selected: s.ttsVoiceSource,
                        options: const [
                          ('device', 'On device', Icons.phone_android_rounded),
                          ('online', 'Online', Icons.cloud_outlined),
                        ],
                        onChanged: (v) => controller
                            .updateSettings(s.copyWith(ttsVoiceSource: v)),
                      ),
                      const SizedBox(height: 12),
                      if (!isOnline) ...[
                        _radioRow(
                          palette: palette,
                          icon: Icons.phone_android_rounded,
                          title: 'System voices',
                          subtitle: 'Free · built into your device',
                          selected: s.ttsDeviceVoiceTier == 'system',
                          onTap: () => controller.updateSettings(
                            s.copyWith(ttsDeviceVoiceTier: 'system'),
                          ),
                        ),
                        _radioRow(
                          palette: palette,
                          icon: Icons.auto_awesome_outlined,
                          title: 'Natural voices',
                          subtitle: 'Download once · works offline',
                          selected: s.ttsDeviceVoiceTier == 'natural',
                          onTap: () => controller.updateSettings(
                            s.copyWith(ttsDeviceVoiceTier: 'natural'),
                          ),
                        ),
                        _navRow(
                          palette: palette,
                          icon: Icons.graphic_eq_rounded,
                          title: 'Speech engine',
                          subtitle: 'Device default (local TTS adapter)',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  ListeningScreen(controller: controller),
                            ),
                          ),
                        ),
                        _navRow(
                          palette: palette,
                          icon: Icons.record_voice_over_outlined,
                          title: 'System voice',
                          subtitle: '${voice.name} · ${voice.languageLabel}',
                          trailingLabel: 'Change',
                          onTap: () => _showVoicePicker(context, palette),
                        ),
                        const SizedBox(height: 8),
                        _infoNote(
                          palette,
                          Icons.bolt_rounded,
                          'Works without a connection. Uses more battery.',
                        ),
                      ] else ...[
                        InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => _showVoicePicker(context, palette),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: palette.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            voice.name,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              color: palette.text,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${voice.style} · ${voice.languageLabel}',
                                            style: TextStyle(
                                              color: palette.mutedText,
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(Icons.chevron_right_rounded,
                                        color: palette.mutedText),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _infoNote(
                                  palette,
                                  Icons.swap_vert_rounded,
                                  'If the connection drops, this device\'s local voice reads on seamlessly (clean-room offline fallback).',
                                ),
                                const SizedBox(height: 6),
                                _infoNote(
                                  palette,
                                  Icons.data_usage_rounded,
                                  'Preview mode runs locally — zero proprietary cloud servers or coin billing.',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      _infoNote(
                        palette,
                        Icons.info_outline_rounded,
                        'Changing the source restarts this paragraph.',
                      ),
                      const SizedBox(height: 18),
                      SubscreenSectionLabel('SPEED', palette: palette),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          children: [
                            for (final rate in speedPresets)
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () => controller.updateSettings(
                                    s.copyWith(ttsRate: rate),
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: (s.ttsRate - rate).abs() < 0.05
                                          ? palette.accent
                                              .withValues(alpha: 0.16)
                                          : palette.surfaceElevated,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: (s.ttsRate - rate).abs() < 0.05
                                            ? palette.accent
                                            : Colors.transparent,
                                      ),
                                    ),
                                    child: Text(
                                      rate == rate.roundToDouble()
                                          ? '${rate.round()}×'
                                          : '$rate×',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: (s.ttsRate - rate).abs() < 0.05
                                            ? (palette.isDark
                                                ? palette.accent
                                                : palette.text)
                                            : palette.mutedText,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      SubscreenSectionLabel('PAUSES', palette: palette),
                      _pauseRow(
                        palette: palette,
                        label: 'After a sentence',
                        custom: s.ttsSentencePauseCustom,
                        ms: s.ttsSentencePauseMs,
                        onToggleCustom: (v) => controller.updateSettings(
                          s.copyWith(ttsSentencePauseCustom: v),
                        ),
                        onChangedMs: (v) => controller.updateSettings(
                          s.copyWith(ttsSentencePauseMs: v.round()),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _pauseRow(
                        palette: palette,
                        label: 'After a paragraph',
                        custom: s.ttsParagraphPauseCustom,
                        ms: s.ttsParagraphPauseMs,
                        onToggleCustom: (v) => controller.updateSettings(
                          s.copyWith(ttsParagraphPauseCustom: v),
                        ),
                        onChangedMs: (v) => controller.updateSettings(
                          s.copyWith(ttsParagraphPauseMs: v.round()),
                        ),
                      ),
                      const SizedBox(height: 18),
                      SubscreenSectionLabel('PLAYBACK', palette: palette),
                      SettingsToggleTile(
                        icon: Icons.skip_next_rounded,
                        title: 'Auto-advance chapters',
                        subtitle:
                            'Continue to the next chapter when the reading ends',
                        value: s.ttsAutoAdvance,
                        palette: palette,
                        onChanged: (v) => controller
                            .updateSettings(s.copyWith(ttsAutoAdvance: v)),
                      ),
                      SettingsToggleTile(
                        icon: Icons.music_note_rounded,
                        title: 'Play alongside other apps\' audio',
                        subtitle:
                            'Music or podcasts keep playing while the narrator reads',
                        value: s.ttsPlayAlongsideOtherAudio,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(ttsPlayAlongsideOtherAudio: v),
                        ),
                      ),
                      SettingsToggleTile(
                        icon: Icons.open_in_full_rounded,
                        title: 'Open player on Listen',
                        subtitle:
                            'Jump to the full-screen player when you start listening, instead of staying on the page',
                        value: s.ttsOpenPlayerOnListen,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(ttsOpenPlayerOnListen: v),
                        ),
                      ),
                      SettingsToggleTile(
                        icon: Icons.touch_app_outlined,
                        title: 'Tap to jump',
                        subtitle:
                            'While listening, tap a paragraph to carry on reading from there',
                        value: s.ttsTapToJump,
                        palette: palette,
                        onChanged: (v) => controller
                            .updateSettings(s.copyWith(ttsTapToJump: v)),
                      ),
                      SettingsToggleTile(
                        icon: Icons.blur_on_rounded,
                        title: 'Dim other paragraphs',
                        subtitle:
                            'Fade every paragraph except the one being read so the page stays visible',
                        value: s.ttsDimOtherParagraphs,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(ttsDimOtherParagraphs: v),
                        ),
                      ),
                      SettingsToggleTile(
                        icon: Icons.text_format_rounded,
                        title: 'Highlight the spoken word',
                        subtitle: 'Tint each word as it is read aloud',
                        value: s.ttsHighlightWord,
                        palette: palette,
                        onChanged: (v) => controller
                            .updateSettings(s.copyWith(ttsHighlightWord: v)),
                      ),
                      SettingsToggleTile(
                        icon: Icons.title_rounded,
                        title: 'Read chapter titles',
                        subtitle:
                            'Say the title before each chapter unless the first line already repeats it',
                        value: s.ttsReadChapterTitles,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(ttsReadChapterTitles: v),
                        ),
                      ),
                      SettingsToggleTile(
                        icon: Icons.theater_comedy_outlined,
                        title: 'Character voices',
                        subtitle:
                            'Dialogue is read in each character\'s own voice, narration in the narrator\'s.',
                        value: !s.ttsSameVoiceForAll,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(ttsSameVoiceForAll: !v),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SubscreenSectionLabel('FOLLOW POSITION', palette: palette),
                      _segmentBar<String>(
                        palette: palette,
                        selected: s.ttsFollowPosition,
                        options: const [
                          ('center', 'Center', null),
                          ('top', 'Top', null),
                        ],
                        onChanged: (v) => controller
                            .updateSettings(s.copyWith(ttsFollowPosition: v)),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Where the sentence being read sits on screen while the page follows the voice.',
                        style: TextStyle(
                          color: palette.mutedText,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Divider(color: palette.border),
                      _navRow(
                        palette: palette,
                        icon: Icons.filter_alt_outlined,
                        title: 'Pronunciation',
                        subtitle: totalRules == 0
                            ? 'Manage spoken term replacements'
                            : '$activeRules of $totalRules active',
                        onTap: () => _showPronunciationSheet(context, palette),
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

  Widget _segmentBar<T>({
    required ReaderThemePalette palette,
    required T selected,
    required List<(T, String, IconData?)> options,
    required ValueChanged<T> onChanged,
  }) =>
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            for (final opt in options)
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onChanged(opt.$1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: selected == opt.$1
                          ? palette.accent.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected == opt.$1
                            ? palette.accent
                            : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (opt.$3 != null) ...[
                          Icon(
                            opt.$3,
                            size: 16,
                            color: selected == opt.$1
                                ? (palette.isDark
                                    ? palette.accent
                                    : palette.text)
                                : palette.mutedText,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          opt.$2,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: selected == opt.$1
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: selected == opt.$1
                                ? (palette.isDark
                                    ? palette.accent
                                    : palette.text)
                                : palette.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _pauseRow({
    required ReaderThemePalette palette,
    required String label,
    required bool custom,
    required int ms,
    required ValueChanged<bool> onToggleCustom,
    required ValueChanged<double> onChangedMs,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: palette.text,
                  ),
                ),
              ),
              Text(
                custom ? '$ms ms' : 'Voice\'s own',
                style: TextStyle(color: palette.mutedText, fontSize: 12.5),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _segmentBar<bool>(
            palette: palette,
            selected: custom,
            options: const [
              (false, 'Voice\'s own', null),
              (true, 'Custom', null),
            ],
            onChanged: onToggleCustom,
          ),
          if (custom)
            Slider(
              value: ms.toDouble(),
              min: 0,
              max: 1500,
              divisions: 15,
              onChanged: onChangedMs,
            ),
        ],
      );

  Widget _radioRow({
    required ReaderThemePalette palette,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) =>
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            children: [
              Icon(icon, color: palette.mutedText, size: 21),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: palette.text,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(color: palette.mutedText, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: selected ? palette.accent : palette.mutedText,
              ),
            ],
          ),
        ),
      );

  Widget _navRow({
    required ReaderThemePalette palette,
    required IconData icon,
    required String title,
    required String subtitle,
    String? trailingLabel,
    required VoidCallback onTap,
  }) =>
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          child: Row(
            children: [
              Icon(icon, color: palette.mutedText, size: 21),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: palette.text,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(color: palette.mutedText, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              if (trailingLabel != null) ...[
                Text(
                  trailingLabel,
                  style: TextStyle(
                    color: palette.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 2),
              ],
              Icon(
                Icons.chevron_right_rounded,
                color: trailingLabel != null ? palette.accent : palette.mutedText,
                size: 19,
              ),
            ],
          ),
        ),
      );

  Widget _infoNote(ReaderThemePalette palette, IconData icon, String text) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 15, color: palette.mutedText),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: palette.mutedText, fontSize: 12),
              ),
            ),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
// 2. AI Features (BYOK Translation & Summarization)
// ---------------------------------------------------------------------------

class AiFeaturesScreen extends StatefulWidget {
  const AiFeaturesScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<AiFeaturesScreen> createState() => _AiFeaturesScreenState();
}

class _AiFeaturesScreenState extends State<AiFeaturesScreen> {
  late TranslationProviderKind _provider;
  late TextEditingController _keyCtrl;
  late TextEditingController _modelCtrl;
  late TextEditingController _endpointCtrl;
  late TextEditingController _langCtrl;
  late String _reasoning;
  bool _obscureKey = true;
  bool _manualModel = false;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _provider = s.translationProvider;
    _keyCtrl = TextEditingController(text: s.translationApiKey);
    _modelCtrl = TextEditingController(
      text: s.translationModel.isNotEmpty
          ? s.translationModel
          : TranslationService.modelOptions(_provider).first,
    );
    _endpointCtrl = TextEditingController(text: s.translationApiEndpoint);
    _langCtrl = TextEditingController(text: s.targetLanguage);
    _reasoning = s.aiReasoningEffort;
    final options = TranslationService.modelOptions(_provider);
    _manualModel = !options.contains(_modelCtrl.text);
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    _modelCtrl.dispose();
    _endpointCtrl.dispose();
    _langCtrl.dispose();
    super.dispose();
  }

  ReaderSettings _buildCandidate() => widget.controller.settings.copyWith(
        translationProvider: _provider,
        translationApiKey: _keyCtrl.text.trim(),
        translationModel: _modelCtrl.text.trim(),
        translationApiEndpoint: _endpointCtrl.text.trim(),
        targetLanguage:
            _langCtrl.text.trim().isEmpty ? 'English' : _langCtrl.text.trim(),
        aiReasoningEffort: _reasoning,
      );

  Future<void> _testKey() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _testing = true);
    try {
      final msg = await widget.controller.testAiProvider(_buildCandidate());
      messenger.showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Test failed: $e')));
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  String _providerShortName(TranslationProviderKind p) => switch (p) {
        TranslationProviderKind.gemini => 'GEMINI',
        TranslationProviderKind.deepseek => 'DEEPSEEK',
        TranslationProviderKind.groq => 'GROQ',
        TranslationProviderKind.openAiCompatible => 'OPENAI',
        TranslationProviderKind.offlineDemo => 'OFFLINE DEMO',
      };

  @override
  Widget build(BuildContext context) {
    final palette = ReaderThemePalette.resolve(
      widget.controller.settings,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );
    final models = TranslationService.modelOptions(_provider);
    final selectedModel =
        models.contains(_modelCtrl.text) ? _modelCtrl.text : models.first;

    final darkOnAccent = palette.accent.computeLuminance() > 0.35
        ? const Color(0xFF1A1510)
        : Colors.white;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            PillAppBar(title: 'AI features', palette: palette),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: palette.accent.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: palette.accent.withValues(alpha: 0.16),
                              ),
                              child: Icon(
                                Icons.offline_bolt_outlined,
                                color: palette.accent,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Local Offline Mode',
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: palette.text,
                                ),
                              ),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: palette.accent,
                                foregroundColor: darkOnAccent,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () {
                                setState(() {
                                  _provider =
                                      TranslationProviderKind.offlineDemo;
                                  _modelCtrl.text =
                                      TranslationService.modelOptions(
                                    _provider,
                                  ).first;
                                  _manualModel = false;
                                });
                                widget.controller
                                    .updateSettings(_buildCandidate());
                              },
                              child: const Text(
                                'Use Offline',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Glossary substitution, bilingual stacking, and spoiler-free Story so far recaps work locally with zero API key or daily limit.',
                          style: TextStyle(
                            color: palette.mutedText,
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SubscreenSectionLabel('PROVIDER', palette: palette),
                  DropdownButtonFormField<TranslationProviderKind>(
                    initialValue: _provider,
                    isExpanded: true,
                    decoration: _fieldDecoration(palette),
                    items: TranslationProviderKind.values
                        .map((p) => DropdownMenuItem(
                              value: p,
                              child: Text(p.label),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _provider = v;
                        final nextModels = TranslationService.modelOptions(v);
                        _modelCtrl.text = nextModels.first;
                        _manualModel = false;
                      });
                    },
                  ),
                  const SizedBox(height: 18),
                  SubscreenSectionLabel(
                    '${_providerShortName(_provider)} API KEY',
                    palette: palette,
                  ),
                  TextField(
                    controller: _keyCtrl,
                    obscureText: _obscureKey,
                    decoration: _fieldDecoration(palette).copyWith(
                      hintText: _provider == TranslationProviderKind.offlineDemo
                          ? 'Not required for offline demo'
                          : 'Paste your API key',
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: _obscureKey ? 'Show key' : 'Hide key',
                            icon: Icon(
                              _obscureKey
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: palette.mutedText,
                            ),
                            onPressed: () =>
                                setState(() => _obscureKey = !_obscureKey),
                          ),
                          IconButton(
                            tooltip: 'Paste key',
                            icon: Icon(
                              Icons.content_paste_outlined,
                              color: palette.mutedText,
                            ),
                            onPressed: () async {
                              final data =
                                  await Clipboard.getData(Clipboard.kTextPlain);
                              if (data?.text != null && mounted) {
                                setState(
                                    () => _keyCtrl.text = data!.text!.trim());
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      SubscreenSectionLabel('MODEL', palette: palette),
                      const Spacer(),
                      TextButton(
                        onPressed: () =>
                            setState(() => _manualModel = !_manualModel),
                        child: Text(
                          _manualModel ? 'Use list' : 'Enter manually',
                          style: TextStyle(color: palette.accent, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  if (_manualModel)
                    TextField(
                      controller: _modelCtrl,
                      decoration: _fieldDecoration(palette).copyWith(
                        hintText: 'e.g. gemini-2.5-flash',
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue: selectedModel,
                      isExpanded: true,
                      decoration: _fieldDecoration(palette),
                      items: models
                          .map((m) => DropdownMenuItem(
                                value: m,
                                child: Text(
                                  m,
                                  style: const TextStyle(fontFamily: 'monospace'),
                                ),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _modelCtrl.text = v);
                      },
                    ),
                  const SizedBox(height: 18),
                  SubscreenSectionLabel('TARGET LANGUAGE', palette: palette),
                  TextField(
                    controller: _langCtrl,
                    decoration: _fieldDecoration(palette).copyWith(
                      hintText: 'English',
                    ),
                  ),
                  const SizedBox(height: 18),
                  SubscreenSectionLabel('REASONING EFFORT', palette: palette),
                  DropdownButtonFormField<String>(
                    initialValue: _reasoning,
                    isExpanded: true,
                    decoration: _fieldDecoration(palette),
                    items: const [
                      DropdownMenuItem(value: 'default', child: Text('App default')),
                      DropdownMenuItem(value: 'off', child: Text('Off')),
                      DropdownMenuItem(value: 'low', child: Text('Low')),
                      DropdownMenuItem(value: 'medium', child: Text('Medium')),
                      DropdownMenuItem(value: 'high', child: Text('High')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _reasoning = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'How long the model thinks before answering. Higher can help with rough text, but is slower and costs more. Models without reasoning ignore it.',
                    style: TextStyle(
                      color: palette.mutedText,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  if (_provider ==
                      TranslationProviderKind.openAiCompatible) ...[
                    const SizedBox(height: 18),
                    SubscreenSectionLabel(
                      'CUSTOM ENDPOINT (OPTIONAL)',
                      palette: palette,
                    ),
                    TextField(
                      controller: _endpointCtrl,
                      decoration: _fieldDecoration(palette).copyWith(
                        hintText: 'https://api.openai.com/v1/chat/completions',
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: darkOnAccent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          widget.controller.updateSettings(_buildCandidate());
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('AI settings saved on this device.'),
                            ),
                          );
                        },
                        child: const Text(
                          'Save',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: palette.border),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _testing ? null : _testKey,
                        child: _testing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(
                                'Test key',
                                style: TextStyle(color: palette.text),
                              ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => _keyCtrl.clear());
                          widget.controller.updateSettings(
                            widget.controller.settings.copyWith(
                              translationApiKey: '',
                            ),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('API key removed.')),
                          );
                        },
                        child: Text(
                          'Remove key',
                          style: TextStyle(color: palette.mutedText),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      final url =
                          TranslationService.providerKeyHelpUrl(_provider);
                      Clipboard.setData(ClipboardData(text: url));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Copied key portal URL: $url')),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            Icons.open_in_new_rounded,
                            size: 16,
                            color: palette.accent,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Copy API key portal link (${_providerShortName(_provider)})',
                              style: TextStyle(
                                color: palette.accent,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Your key is stored only on this device (excluded from JSON backups) and is sent straight to the provider you choose — never to any NovelReader-R server.',
                    style: TextStyle(
                      color: palette.mutedText,
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(ReaderThemePalette palette) =>
      InputDecoration(
        filled: true,
        fillColor: palette.surfaceElevated,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
      );
}

// ---------------------------------------------------------------------------
// 3. Download Settings Screen
// ---------------------------------------------------------------------------

class DownloadSettingsScreen extends StatelessWidget {
  const DownloadSettingsScreen({super.key, required this.controller});
  final AppController controller;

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

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PillAppBar(title: 'Download settings', palette: palette),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 40),
                    children: [
                      SettingsToggleTile(
                        icon: Icons.wifi_rounded,
                        title: 'Download on Wi-Fi only',
                        subtitle: 'Prevent downloads on mobile data',
                        value: s.wifiOnlyDownloads,
                        palette: palette,
                        onChanged: (v) => controller
                            .updateSettings(s.copyWith(wifiOnlyDownloads: v)),
                      ),
                      const SizedBox(height: 12),
                      _segmentedControl(
                        icon: Icons.download_for_offline_outlined,
                        title: 'Download ahead',
                        subtitle:
                            'Keeps the next chapters on your device as you read.',
                        options: const [0, 5, 10, 20, 30],
                        selected: s.downloadAheadChapters,
                        palette: palette,
                        onSelected: (v) => controller.updateSettings(
                          s.copyWith(
                            downloadAheadChapters: v,
                            autoDownloadAhead: v > 0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      _segmentedControl(
                        icon: Icons.auto_delete_outlined,
                        title: 'Remove read chapters',
                        subtitle:
                            'Prunes older finished chapters while keeping the last few behind you. Chapters with highlights or bookmarks are always kept.',
                        options: const [0, 5, 10, 20],
                        selected: s.removeReadChaptersKeep,
                        palette: palette,
                        onSelected: (v) => controller.updateSettings(
                          s.copyWith(removeReadChaptersKeep: v),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SettingsToggleTile(
                        icon: Icons.new_releases_outlined,
                        title: 'Auto-download new chapters',
                        subtitle:
                            'When a novel gets new chapters, download them right away. The Wi-Fi rule applies.',
                        value: s.autoDownloadNewChapters,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(autoDownloadNewChapters: v),
                        ),
                      ),
                      SettingsToggleTile(
                        icon: Icons.menu_book_outlined,
                        title: 'Open book after importing',
                        subtitle:
                            'Turn off to let imported books land quietly on your Library shelf.',
                        value: s.openBookAfterImport,
                        palette: palette,
                        onChanged: (v) => controller
                            .updateSettings(s.copyWith(openBookAfterImport: v)),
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

  Widget _segmentedControl({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<int> options,
    required int selected,
    required ReaderThemePalette palette,
    required ValueChanged<int> onSelected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: palette.mutedText, size: 22),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: palette.mutedText,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < options.length; i++) ...[
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelected(options[i]),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected == options[i]
                          ? palette.accent.withValues(alpha: 0.14)
                          : palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected == options[i]
                            ? palette.accent
                            : palette.border,
                      ),
                    ),
                    child: Text(
                      options[i] == 0 ? 'Off' : '${options[i]}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: selected == options[i]
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: selected == options[i]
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
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 4. Storage Screen
// ---------------------------------------------------------------------------

class StorageScreen extends StatelessWidget {
  const StorageScreen({super.key, required this.controller});
  final AppController controller;

  static String _fmtBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '$bytes B';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final palette = ReaderThemePalette.resolve(
          controller.settings,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );
        final novels = controller.activeNovels;
        final novelBytes = controller.totalNovelStorageBytes;
        final imgBytes = controller.imageCacheBytes;
        final totalBytes = novelBytes + imgBytes;
        final novelFrac = totalBytes == 0 ? 0.5 : novelBytes / totalBytes;
        const imgColor = Color(0xFF3E9C72);
        const clearColor = Color(0xFFD27664);

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PillAppBar(
                  title: 'Storage',
                  palette: palette,
                  trailing: PillActionButton(
                    label: 'Clear all',
                    textColor: clearColor,
                    palette: palette,
                    onTap: () {
                      controller.clearAllCaches();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Cleared image & unannotated translation caches. Library progress and highlights kept.',
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
                    children: [
                      // Summary card with stacked bar
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.layers_rounded,
                                    color: palette.accent, size: 28),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _fmtBytes(totalBytes),
                                        style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 24,
                                          fontWeight: FontWeight.w700,
                                          color: palette.text,
                                        ),
                                      ),
                                      Text(
                                        '${novels.length} titles stored locally · no eviction cap',
                                        style: TextStyle(
                                          color: palette.mutedText,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: SizedBox(
                                height: 8,
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: (novelFrac * 1000)
                                          .round()
                                          .clamp(1, 1000),
                                      child: Container(color: palette.accent),
                                    ),
                                    if (imgBytes > 0)
                                      Expanded(
                                        flex: ((1 - novelFrac) * 1000)
                                            .round()
                                            .clamp(1, 1000),
                                        child: Container(color: imgColor),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 16,
                              runSpacing: 6,
                              children: [
                                _legendDot(
                                  palette.accent,
                                  'Novels · ${_fmtBytes(novelBytes)}',
                                  palette,
                                ),
                                _legendDot(
                                  imgColor,
                                  'Images · ${_fmtBytes(imgBytes)}',
                                  palette,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Image cache row
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: palette.accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.image_outlined,
                                color: palette.accent,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        'Image cache',
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w500,
                                          color: palette.text,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: palette.surfaceElevated,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border:
                                              Border.all(color: palette.border),
                                        ),
                                        child: Text(
                                          'CACHE',
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 9.5,
                                            color: palette.mutedText,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${controller.imageCacheCount} images · ${_fmtBytes(imgBytes)}',
                                    style: TextStyle(
                                      color: palette.mutedText,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                controller.clearImageCache();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Image cache cleared.'),
                                  ),
                                );
                              },
                              child: const Text(
                                'Clear',
                                style: TextStyle(color: clearColor),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(color: palette.border),
                      for (final n in novels)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 10),
                          child: Row(
                            children: [
                              BookCover(
                                novel: n,
                                width: 46,
                                height: 56,
                                showBadge: false,
                                showProgress: false,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      n.displayTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                        color: palette.text,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${n.chapters.length} ${n.chapters.length == 1 ? "chapter" : "chapters"} · ${_fmtBytes(controller.novelStorageBytes(n))}',
                                      style: TextStyle(
                                        color: palette.mutedText,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  final freed =
                                      controller.clearNovelCachedData(n.id);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        freed > 0
                                            ? 'Cleared ${_fmtBytes(freed)} cached translation text.'
                                            : 'No optional cache to clear for "${n.displayTitle}" (annotations & chapters kept).',
                                      ),
                                    ),
                                  );
                                },
                                child: const Text(
                                  'Clear',
                                  style: TextStyle(color: clearColor),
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

  Widget _legendDot(Color color, String label, ReaderThemePalette palette) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(color: palette.mutedText, fontSize: 12.5),
          ),
        ],
      );
}

// ---------------------------------------------------------------------------
// 5. Appearance Screen
// ---------------------------------------------------------------------------

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key, required this.controller});
  final AppController controller;

  static const _iconVariants = [
    'Classic Amber',
    'Midnight Ink',
    'Parchment',
    'First Snow',
  ];

  void _pickCustomAccent(BuildContext context, ReaderSettings s) {
    final hexCtrl = TextEditingController(
      text: s.accentColorValue
          .toRadixString(16)
          .padLeft(8, '0')
          .substring(2)
          .toUpperCase(),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Custom accent hex'),
        content: TextField(
          controller: hexCtrl,
          decoration: const InputDecoration(
            prefixText: '#',
            hintText: 'D4A36A',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final cleaned = hexCtrl.text.trim().replaceFirst('#', '');
              final parsed = int.tryParse(cleaned, radix: 16);
              if (parsed != null && cleaned.length == 6) {
                controller.updateSettings(
                  s.copyWith(accentColorValue: 0xFF000000 | parsed),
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

  void _pickChoiceSheet({
    required BuildContext context,
    required String title,
    required List<String> options,
    required String current,
    required ValueChanged<String> onPick,
  }) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              for (final opt in options)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(opt),
                  trailing: opt == current
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () {
                    onPick(opt);
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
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
        final activeSwatchName = AccentSwatches.options
                .where((o) => o.value == s.accentColorValue)
                .map((o) => o.label)
                .firstOrNull ??
            'Custom';

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PillAppBar(title: 'Appearance', palette: palette),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                    children: [
                      Row(
                        children: [
                          Icon(Icons.contrast_rounded,
                              color: palette.mutedText, size: 20),
                          const SizedBox(width: 10),
                          Text(
                            'App theme',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                              color: palette.text,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _themeCard(
                            icon: Icons.wb_sunny_outlined,
                            label: 'Light',
                            selected: s.themePreset == ReaderThemePreset.light,
                            palette: palette,
                            onTap: () => controller.updateSettings(
                              s.copyWith(
                                themePreset: ReaderThemePreset.light,
                                amoledBlack: false,
                                einkHighContrast: false,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _themeCard(
                            icon: Icons.dark_mode_rounded,
                            label: 'Dark',
                            selected: s.themePreset == ReaderThemePreset.dark ||
                                s.themePreset == ReaderThemePreset.amoled,
                            palette: palette,
                            onTap: () => controller.updateSettings(
                              s.copyWith(
                                themePreset: ReaderThemePreset.dark,
                                einkHighContrast: false,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _themeCard(
                            icon: Icons.brightness_auto_outlined,
                            label: 'Auto',
                            selected: s.themePreset == ReaderThemePreset.system,
                            palette: palette,
                            onTap: () => controller.updateSettings(
                              s.copyWith(
                                themePreset: ReaderThemePreset.system,
                                einkHighContrast: false,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          Icon(Icons.palette_outlined,
                              color: palette.mutedText, size: 20),
                          const SizedBox(width: 10),
                          Text(
                            'Accent color',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                              color: palette.text,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            activeSwatchName,
                            style: TextStyle(
                              color: palette.accent,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final sw in AccentSwatches.options)
                            InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => controller.updateSettings(
                                s.copyWith(accentColorValue: sw.value),
                              ),
                              child: Container(
                                width: 34,
                                height: 34,
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: s.accentColorValue == sw.value
                                        ? Color(sw.value)
                                        : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Color(sw.value),
                                    shape: BoxShape.circle,
                                  ),
                                  child: s.accentColorValue == sw.value
                                      ? const Icon(
                                          Icons.check_rounded,
                                          size: 16,
                                          color: Color(0xFF1A1510),
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => _pickCustomAccent(context, s),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: SweepGradient(
                                  colors: [
                                    Colors.redAccent,
                                    Colors.amber,
                                    Colors.greenAccent,
                                    Colors.cyan,
                                    Colors.purpleAccent,
                                    Colors.redAccent,
                                  ],
                                ),
                              ),
                              padding: const EdgeInsets.all(2.2),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: palette.background,
                                ),
                                child: Icon(
                                  Icons.add_rounded,
                                  size: 16,
                                  color: palette.text,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Divider(color: palette.border),
                      const SizedBox(height: 4),
                      _navRow(
                        icon: Icons.grid_view_rounded,
                        title: 'App icon',
                        subtitle: s.appIconVariant,
                        palette: palette,
                        onTap: () => _pickChoiceSheet(
                          context: context,
                          title: 'App icon variant',
                          options: _iconVariants,
                          current: s.appIconVariant,
                          onPick: (v) => controller.updateSettings(
                            s.copyWith(appIconVariant: v),
                          ),
                        ),
                      ),
                      SettingsToggleTile(
                        icon: Icons.nightlight_outlined,
                        title: 'AMOLED black',
                        subtitle:
                            'True black everywhere — saves power on OLED screens',
                        value: s.amoledBlack,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(
                            amoledBlack: v,
                            einkHighContrast: v ? false : s.einkHighContrast,
                          ),
                        ),
                      ),
                      SettingsToggleTile(
                        icon: Icons.invert_colors_rounded,
                        title: 'E-ink high contrast',
                        subtitle: 'Pure black-on-white for e-ink devices',
                        value: s.einkHighContrast,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(
                            einkHighContrast: v,
                            amoledBlack: v ? false : s.amoledBlack,
                          ),
                        ),
                      ),
                      _navRow(
                        icon: Icons.grain_rounded,
                        title: 'Visual effects',
                        subtitle: _cap(s.visualEffectsLevel),
                        palette: palette,
                        onTap: () => _pickChoiceSheet(
                          context: context,
                          title: 'Visual effects',
                          options: const [
                            'automatic',
                            'full',
                            'reduced',
                            'off',
                          ],
                          current: s.visualEffectsLevel,
                          onPick: (v) => controller.updateSettings(
                            s.copyWith(visualEffectsLevel: v),
                          ),
                        ),
                      ),
                      SettingsToggleTile(
                        icon: Icons.ac_unit_rounded,
                        title: 'Seasonal decorations',
                        subtitle:
                            'Subtle seasonal accent touches on the Library in dark mode',
                        value: s.seasonalDecorations,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(seasonalDecorations: v),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SubscreenSectionLabel(
                        'EXTRA PAPER PALETTES',
                        palette: palette,
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final preset in const [
                            ReaderThemePreset.sage,
                            ReaderThemePreset.sepia,
                            ReaderThemePreset.custom,
                          ])
                            ChoiceChip(
                              label: Text(preset.label),
                              selected: s.themePreset == preset,
                              onSelected: (_) => controller.updateSettings(
                                s.copyWith(
                                  themePreset: preset,
                                  amoledBlack: false,
                                  einkHighContrast: false,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SettingsToggleTile(
                        icon: Icons.local_fire_department_outlined,
                        title: 'Show Reading Lamp on Library',
                        subtitle: 'Keep the daily streak lamp button at top',
                        value: s.showReadingLamp,
                        palette: palette,
                        onChanged: (v) => controller
                            .updateSettings(s.copyWith(showReadingLamp: v)),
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

  String _cap(String v) =>
      v.isEmpty ? v : '${v[0].toUpperCase()}${v.substring(1)}';

  Widget _themeCard({
    required IconData icon,
    required String label,
    required bool selected,
    required ReaderThemePalette palette,
    required VoidCallback onTap,
  }) =>
      Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: selected
                  ? palette.accent.withValues(alpha: 0.14)
                  : palette.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? palette.accent : palette.border,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  icon,
                  color: selected ? palette.accent : palette.mutedText,
                  size: 20,
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? (palette.isDark ? palette.accent : palette.text)
                        : palette.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _navRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required ReaderThemePalette palette,
    required VoidCallback onTap,
  }) =>
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
          child: Row(
            children: [
              Icon(icon, color: palette.mutedText, size: 22),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(color: palette.mutedText, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: palette.mutedText),
            ],
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// 6. Tab Bar Settings Screen
// ---------------------------------------------------------------------------

class TabBarSettingsScreen extends StatelessWidget {
  const TabBarSettingsScreen({super.key, required this.controller});
  final AppController controller;

  IconData _iconFor(AppTabId t) => switch (t) {
        AppTabId.library => Icons.menu_book_outlined,
        AppTabId.discover => Icons.explore_outlined,
        AppTabId.stats => Icons.auto_graph_rounded,
        AppTabId.settings => Icons.tune_rounded,
        AppTabId.notebook => Icons.bookmark_border,
        AppTabId.vocab => Icons.style_outlined,
        AppTabId.audio => Icons.headphones_outlined,
      };

  void _swapMiddleTab(BuildContext context, int index, ReaderSettings s) {
    final unused =
        AppTabId.values.where((t) => !s.visibleTabs.contains(t)).toList();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tab ${index + 1}',
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 21,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              for (final candidate in unused)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(_iconFor(candidate)),
                  title: Text('Switch to ${candidate.label}'),
                  onTap: () {
                    final next = List<AppTabId>.from(s.visibleTabs);
                    next[index] = candidate;
                    controller.updateSettings(s.copyWith(visibleTabs: next));
                    Navigator.pop(ctx);
                  },
                ),
              if (s.visibleTabs.length > 4)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.remove_circle_outline),
                  title: const Text('Remove from bar'),
                  onTap: () {
                    final prev = List<AppTabId>.from(s.visibleTabs);
                    final removed = prev[index];
                    final next = List<AppTabId>.from(prev)..removeAt(index);
                    controller.updateSettings(s.copyWith(visibleTabs: next));
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('${removed.label} left the bar'),
                        action: SnackBarAction(
                          label: 'Undo',
                          onPressed: () => controller
                              .updateSettings(s.copyWith(visibleTabs: prev)),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _setTabCount(ReaderSettings s, int targetCount) {
    final defaults = [
      AppTabId.library,
      AppTabId.discover,
      AppTabId.stats,
      AppTabId.notebook,
      AppTabId.vocab,
      AppTabId.settings,
    ];
    final next = List<AppTabId>.from(s.visibleTabs);
    if (!next.contains(AppTabId.library)) next.insert(0, AppTabId.library);
    if (!next.contains(AppTabId.settings)) next.add(AppTabId.settings);
    while (next.length > targetCount) {
      final removeIdx = next.lastIndexWhere(
        (t) => t != AppTabId.library && t != AppTabId.settings,
      );
      if (removeIdx < 0) break;
      next.removeAt(removeIdx);
    }
    for (final candidate in defaults) {
      if (next.length >= targetCount) break;
      if (!next.contains(candidate)) {
        next.insert(next.length - 1, candidate);
      }
    }
    controller.updateSettings(s.copyWith(visibleTabs: next));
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
        final isNarrow = MediaQuery.of(context).size.width < 460;
        final foldOverflow = isNarrow && s.visibleTabs.length >= 6;
        final overflowSet = foldOverflow
            ? {
                for (var i = 3; i < s.visibleTabs.length - 1; i++)
                  s.visibleTabs[i],
              }
            : const <AppTabId>{};

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PillAppBar(title: 'Tab bar', palette: palette),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 40),
                    children: [
                      // Live preview dock
                      Container(
                        height: 54,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            for (var i = 0; i < s.visibleTabs.length; i++) ...[
                              if (!overflowSet.contains(s.visibleTabs[i])) ...[
                                if (foldOverflow &&
                                    i == s.visibleTabs.length - 1)
                                  Icon(
                                    Icons.more_horiz_rounded,
                                    color: palette.accent,
                                    size: 20,
                                  ),
                                Icon(
                                  _iconFor(s.visibleTabs[i]),
                                  size: 20,
                                  color: (s.visibleTabs[i] ==
                                              AppTabId.library ||
                                          s.visibleTabs[i] == AppTabId.settings)
                                      ? palette.mutedText
                                      : palette.accent,
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      SubscreenSectionLabel(
                        'TABS ON THE BAR',
                        palette: palette,
                      ),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: palette.surfaceElevated,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          children: [
                            for (final count in const [4, 5, 6])
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: () => _setTabCount(s, count),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: s.visibleTabs.length == count
                                          ? palette.accent
                                              .withValues(alpha: 0.22)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      '$count',
                                      style: TextStyle(
                                        fontWeight:
                                            s.visibleTabs.length == count
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                        color: s.visibleTabs.length == count
                                            ? (palette.isDark
                                                ? palette.accent
                                                : palette.text)
                                            : palette.mutedText,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (foldOverflow) ...[
                        Text(
                          'Some tabs fold into More on this screen.',
                          style: TextStyle(
                            color: palette.mutedText,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        'Pick the tabs between Library and Settings.',
                        style: TextStyle(
                          color: palette.mutedText,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < s.visibleTabs.length; i++)
                        _tabRow(
                          index: i,
                          tab: s.visibleTabs[i],
                          locked: s.visibleTabs[i] == AppTabId.library ||
                              s.visibleTabs[i] == AppTabId.settings,
                          inMore: overflowSet.contains(s.visibleTabs[i]),
                          palette: palette,
                          onTap: () => _swapMiddleTab(context, i, s),
                        ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => controller.updateSettings(
                            s.copyWith(
                              visibleTabs: const [
                                AppTabId.library,
                                AppTabId.discover,
                                AppTabId.stats,
                                AppTabId.settings,
                              ],
                            ),
                          ),
                          icon: Icon(
                            Icons.refresh_rounded,
                            color: palette.accent,
                            size: 18,
                          ),
                          label: Text(
                            'Reset to default',
                            style: TextStyle(color: palette.accent),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SubscreenSectionLabel('STYLE', palette: palette),
                      _styleRadio(
                        title: 'Floating',
                        subtitle:
                            'A compact dock over the page that folds away as you scroll.',
                        selected: s.floatingTabBar,
                        palette: palette,
                        onTap: () => controller
                            .updateSettings(s.copyWith(floatingTabBar: true)),
                      ),
                      _styleRadio(
                        title: 'Classic',
                        subtitle:
                            'A full-width bar along the bottom, every label showing.',
                        selected: !s.floatingTabBar,
                        palette: palette,
                        onTap: () => controller
                            .updateSettings(s.copyWith(floatingTabBar: false)),
                      ),
                      const SizedBox(height: 16),
                      SubscreenSectionLabel('GESTURES', palette: palette),
                      SettingsToggleTile(
                        icon: Icons.swipe_rounded,
                        title: 'Swipe between tabs',
                        subtitle:
                            'Swipe sideways on a tab to go to the next one.',
                        value: s.swipeBetweenTabs,
                        palette: palette,
                        onChanged: (v) => controller
                            .updateSettings(s.copyWith(swipeBetweenTabs: v)),
                      ),
                      SettingsToggleTile(
                        icon: Icons.manage_search_rounded,
                        title: 'Pull down to search',
                        subtitle:
                            'Pull down at the top of a tab to search your whole library.',
                        value: s.pullDownToSearch,
                        palette: palette,
                        onChanged: (v) => controller
                            .updateSettings(s.copyWith(pullDownToSearch: v)),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Tip: tap a middle tab between Library and Settings to swap or remove it.',
                        style: TextStyle(
                          color: palette.mutedText,
                          fontSize: 12.5,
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

  Widget _tabRow({
    required int index,
    required AppTabId tab,
    required bool locked,
    required bool inMore,
    required ReaderThemePalette palette,
    required VoidCallback onTap,
  }) =>
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: locked ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
          child: Row(
            children: [
              Icon(
                _iconFor(tab),
                color: locked ? palette.mutedText : palette.accent,
                size: 22,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          tab.label,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w500,
                            color: palette.text,
                          ),
                        ),
                        if (inMore)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surfaceElevated,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: palette.border),
                            ),
                            child: Text(
                              'More',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: palette.mutedText,
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      'Tab ${index + 1}',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: palette.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                locked
                    ? Icons.lock_outline_rounded
                    : Icons.chevron_right_rounded,
                color: palette.mutedText,
                size: 20,
              ),
            ],
          ),
        ),
      );

  Widget _styleRadio({
    required String title,
    required String subtitle,
    required bool selected,
    required ReaderThemePalette palette,
    required VoidCallback onTap,
  }) =>
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? palette.accent : palette.mutedText,
                size: 24,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w500,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(color: palette.mutedText, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// 7. Notifications Settings Screen (Clean-Room Channels Only)
// ---------------------------------------------------------------------------

class NotificationsSettingsScreen extends StatelessWidget {
  const NotificationsSettingsScreen({super.key, required this.controller});
  final AppController controller;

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

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Column(
              children: [
                PillAppBar(title: 'Notifications', palette: palette),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                    children: [
                      SubscreenSectionLabel('CHANNELS', palette: palette),
                      SettingsToggleTile(
                        icon: Icons.download_done_rounded,
                        title: 'Download complete',
                        subtitle: 'When chapters finish downloading offline',
                        value: s.notifyDownloadComplete,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(
                            notifyDownloadComplete: v,
                            notificationsEnabled: v ||
                                s.notifyReadingReminders ||
                                s.notifyNewChapters,
                          ),
                        ),
                      ),
                      SettingsToggleTile(
                        icon: Icons.menu_book_outlined,
                        title: 'Reading reminders',
                        subtitle: 'A gentle nudge to keep your streak alive',
                        value: s.notifyReadingReminders,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(
                            notifyReadingReminders: v,
                            notificationsEnabled: v ||
                                s.notifyDownloadComplete ||
                                s.notifyNewChapters,
                          ),
                        ),
                      ),
                      SettingsToggleTile(
                        icon: Icons.auto_stories_outlined,
                        title: 'New chapters',
                        subtitle: 'When novels in your library update',
                        value: s.notifyNewChapters,
                        palette: palette,
                        onChanged: (v) => controller.updateSettings(
                          s.copyWith(
                            notifyNewChapters: v,
                            notificationsEnabled: v ||
                                s.notifyDownloadComplete ||
                                s.notifyReadingReminders,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.border),
                        ),
                        child: Text(
                          'Clean-room note: Coin reminders, subscription alerts, and promotional push channels are intentionally omitted — NovelReader-R is completely ad-free, account-optional, and coin-free.',
                          style: TextStyle(
                            color: palette.mutedText,
                            fontSize: 12.5,
                            height: 1.45,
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
}
