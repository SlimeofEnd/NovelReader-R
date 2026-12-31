import 'package:flutter/material.dart';

import '../../models/settings.dart';
import '../../services/gamification_service.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/pill_app_bar.dart';

/// "Your reading so far" screen letting users pick Reader's Journey,
/// Cultivation progression fantasy realms, or Off (keeping history intact).
class RankStyleScreen extends StatefulWidget {
  const RankStyleScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<RankStyleScreen> createState() => _RankStyleScreenState();
}

class _RankStyleScreenState extends State<RankStyleScreen> {
  late RankDisplayStyle _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.controller.settings.rankDisplayStyle;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final palette = ReaderThemePalette.resolve(
      c.settings,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );
    final xp = GamificationService.computeXp(
      c.activity,
      highlights: c.highlights.length,
      vocab: c.vocab.length,
    );
    final rank = GamificationService.computeRank(xp);
    final darkOnAccent = palette.accent.computeLuminance() > 0.35
        ? const Color(0xFF1A1510)
        : Colors.white;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            PillAppBar(title: 'Your reading so far', palette: palette),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Text(
                    'Everything you\'ve read already counts. Pick how you\'d like it shown.',
                    style: TextStyle(
                      color: palette.mutedText,
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _optionCard(
                    style: RankDisplayStyle.journey,
                    palette: palette,
                    emblem: rank.romanNumeral,
                    eyebrow: "READER'S JOURNEY",
                    title: '${rank.rankName} · Level ${rank.level}',
                    subtitle:
                        'Earn XP for every chapter, keep a daily streak, and rank up from Novice to Mythic.',
                  ),
                  const SizedBox(height: 12),
                  _optionCard(
                    style: RankDisplayStyle.cultivation,
                    palette: palette,
                    emblem: GamificationService.cultivationEmblem(rank),
                    eyebrow: 'CULTIVATION',
                    title:
                        '${GamificationService.cultivationName(rank)} · Stage ${rank.level}',
                    subtitle:
                        'Gather focus, maintain streaks, and break through realms. Ideal for progression fantasy fans.',
                  ),
                  const SizedBox(height: 12),
                  _optionCard(
                    style: RankDisplayStyle.off,
                    palette: palette,
                    emblem: null,
                    eyebrow: 'OFF',
                    title: 'Off',
                    subtitle:
                        'Hide rank badges everywhere. Your reading stats and history stay saved locally.',
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded,
                          size: 16, color: palette.mutedText),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'You can switch rank themes anytime without losing any reading XP or unlocked badges.',
                          style: TextStyle(
                            color: palette.mutedText,
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: darkOnAccent,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    c.updateSettings(
                      c.settings.copyWith(rankDisplayStyle: _selected),
                    );
                    Navigator.pop(context);
                  },
                  child: const Text(
                    'Continue',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _optionCard({
    required RankDisplayStyle style,
    required ReaderThemePalette palette,
    required String? emblem,
    required String eyebrow,
    required String title,
    required String subtitle,
  }) {
    final selected = _selected == style;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => setState(() => _selected = style),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected
              ? palette.accent.withValues(alpha: 0.1)
              : palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? palette.accent : palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (emblem != null) ...[
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Color.lerp(palette.accent, Colors.white, 0.35)!,
                          palette.accent,
                          Color.lerp(palette.accent, Colors.black, 0.35)!,
                        ],
                      ),
                    ),
                    child: Text(
                      emblem,
                      style: const TextStyle(
                        color: Color(0xFF1A1510),
                        fontFamily: 'serif',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (emblem != null)
                        Text(
                          eyebrow,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 10,
                            letterSpacing: 1.3,
                            color: palette.mutedText,
                          ),
                        ),
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: palette.text,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? palette.accent : palette.mutedText,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              style: TextStyle(
                color: palette.mutedText,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
