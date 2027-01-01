import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class ReaderBackgroundPreset {
  const ReaderBackgroundPreset({
    required this.id,
    required this.label,
    required this.isDark,
    this.primaryColor,
    this.secondaryColor,
    this.pattern = 'none',
  });

  final String id;
  final String label;
  final bool isDark;
  final Color? primaryColor;
  final Color? secondaryColor;
  final String pattern;

  static const List<ReaderBackgroundPreset> presets = [
    ReaderBackgroundPreset(id: 'none', label: 'None', isDark: false),
    ReaderBackgroundPreset(
      id: 'dusk',
      label: 'Dusk',
      isDark: true,
      primaryColor: Color(0xFF101824),
      secondaryColor: Color(0xFF1A2230),
    ),
    ReaderBackgroundPreset(
      id: 'midnight',
      label: 'Midnight',
      isDark: true,
      primaryColor: Color(0xFF0C1226),
      secondaryColor: Color(0xFF161D35),
    ),
    ReaderBackgroundPreset(
      id: 'slate',
      label: 'Slate',
      isDark: true,
      primaryColor: Color(0xFF1B1F27),
      secondaryColor: Color(0xFF282D37),
    ),
    ReaderBackgroundPreset(
      id: 'ember',
      label: 'Ember',
      isDark: true,
      primaryColor: Color(0xFF211410),
      secondaryColor: Color(0xFF311E17),
    ),
    ReaderBackgroundPreset(
      id: 'forest',
      label: 'Forest',
      isDark: true,
      primaryColor: Color(0xFF0F2018),
      secondaryColor: Color(0xFF183024),
    ),
    ReaderBackgroundPreset(
      id: 'rose',
      label: 'Rose',
      isDark: true,
      primaryColor: Color(0xFF241320),
      secondaryColor: Color(0xFF321B2D),
    ),
    ReaderBackgroundPreset(
      id: 'vignette',
      label: 'Vignette',
      isDark: true,
      primaryColor: Color(0xFF1B1A19),
      secondaryColor: Color(0xFF050505),
      pattern: 'vignette',
    ),
    ReaderBackgroundPreset(
      id: 'cream',
      label: 'Cream',
      isDark: false,
      primaryColor: Color(0xFFFCF7EC),
      secondaryColor: Color(0xFFF3ECDD),
    ),
    ReaderBackgroundPreset(
      id: 'parchment',
      label: 'Parchment',
      isDark: false,
      primaryColor: Color(0xFFF2E6CA),
      secondaryColor: Color(0xFFE5D4B0),
    ),
    ReaderBackgroundPreset(
      id: 'paper',
      label: 'Paper',
      isDark: false,
      primaryColor: Color(0xFFF4EFE4),
      secondaryColor: Color(0xFFEDE4D2),
      pattern: 'paper',
    ),
    ReaderBackgroundPreset(
      id: 'linen',
      label: 'Linen',
      isDark: false,
      primaryColor: Color(0xFFF5F1E8),
      secondaryColor: Color(0xFFECE5D8),
      pattern: 'linen',
    ),
  ];

  static ReaderBackgroundPreset? byId(String id) {
    if (id == 'none' || id.isEmpty) return null;
    for (final p in presets) {
      if (p.id == id) return p;
    }
    return null;
  }
}

/// Resolves an effective foreground/surface palette so text always maintains
/// readable contrast even when a dark texture is chosen over a light theme
/// (or vice versa).
ReaderThemePalette resolveReaderCanvasPalette(
  ReaderThemePalette base,
  String textureId,
) {
  final preset = ReaderBackgroundPreset.byId(textureId);
  if (preset == null || base.isEink) return base;
  if (preset.isDark && !base.isDark) {
    return ReaderThemePalette(
      background: preset.primaryColor ?? const Color(0xFF121211),
      surface: Color.lerp(preset.primaryColor ?? const Color(0xFF121211), Colors.white, 0.06)!,
      surfaceElevated:
          Color.lerp(preset.primaryColor ?? const Color(0xFF121211), Colors.white, 0.12)!,
      text: const Color(0xFFECE8E0),
      mutedText: const Color(0xFFA7A299),
      border: Colors.white.withValues(alpha: 0.14),
      accent: const Color(0xFFD4A36A),
      isDark: true,
    );
  }
  if (!preset.isDark && base.isDark) {
    return ReaderThemePalette(
      background: preset.primaryColor ?? const Color(0xFFF3EBD8),
      surface: const Color(0xFFFAF5EA),
      surfaceElevated: const Color(0xFFECE3D0),
      text: const Color(0xFF2E2419),
      mutedText: const Color(0xFF6E5E4B),
      border: const Color(0xFFD8CCB4),
      accent: const Color(0xFF8C5626),
      isDark: false,
    );
  }
  return base;
}

/// Lightweight, asset-free reader canvas background matching the reference
/// Look -> Background presets (solid gradients, vignette, speckled paper, linen).
class ReaderBackground extends StatelessWidget {
  const ReaderBackground({
    super.key,
    required this.textureId,
    required this.fallbackColor,
    required this.child,
  });

  final String textureId;
  final Color fallbackColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final preset = ReaderBackgroundPreset.byId(textureId);
    if (preset == null) {
      return ColoredBox(color: fallbackColor, child: child);
    }

    final c1 = preset.primaryColor ?? fallbackColor;
    final c2 = preset.secondaryColor ?? fallbackColor;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: preset.pattern == 'vignette'
            ? RadialGradient(
                radius: 0.95,
                colors: [c1, c2],
              )
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [c1, c2],
              ),
      ),
      child: preset.pattern == 'paper' || preset.pattern == 'linen'
          ? CustomPaint(
              painter: _TexturePainter(pattern: preset.pattern),
              child: child,
            )
          : child,
    );
  }
}

class _TexturePainter extends CustomPainter {
  const _TexturePainter({required this.pattern});
  final String pattern;

  @override
  void paint(Canvas canvas, Size size) {
    if (pattern == 'linen') {
      final paint = Paint()
        ..color = const Color(0xFF8C7A62).withValues(alpha: 0.08)
        ..strokeWidth = 0.7;
      const step = 16.0;
      for (double x = 0; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      }
      for (double y = 0; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
      return;
    }

    if (pattern == 'paper') {
      final rng = math.Random(42);
      final lightSpeck = Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.25);
      final warmSpeck = Paint()
        ..color = const Color(0xFF9C8460).withValues(alpha: 0.07);
      final count = (size.width * size.height / 2400).round().clamp(120, 420);
      for (var i = 0; i < count; i++) {
        final dx = rng.nextDouble() * size.width;
        final dy = rng.nextDouble() * size.height;
        final r = 0.6 + rng.nextDouble() * 1.1;
        canvas.drawCircle(
          Offset(dx, dy),
          r,
          i.isEven ? warmSpeck : lightSpeck,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TexturePainter oldDelegate) =>
      oldDelegate.pattern != pattern;
}

/// Small swatch preview tile used inside the Display -> Look -> Background grid.
class ReaderTextureSwatch extends StatelessWidget {
  const ReaderTextureSwatch({
    super.key,
    required this.preset,
    required this.selected,
    required this.borderColor,
    required this.selectedColor,
    required this.labelColor,
    required this.onTap,
  });

  final ReaderBackgroundPreset preset;
  final bool selected;
  final Color borderColor;
  final Color selectedColor;
  final Color labelColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isNone = preset.id == 'none';
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? selectedColor : borderColor,
                width: selected ? 2.2 : 1.0,
              ),
            ),
            child: isNone
                ? Center(
                    child: Icon(
                      Icons.block_rounded,
                      size: 18,
                      color: labelColor.withValues(alpha: 0.7),
                    ),
                  )
                : ReaderBackground(
                    textureId: preset.id,
                    fallbackColor: preset.primaryColor ?? Colors.transparent,
                    child: const SizedBox.expand(),
                  ),
          ),
          const SizedBox(height: 4),
          Text(
            preset.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: selected ? labelColor : labelColor.withValues(alpha: 0.78),
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
