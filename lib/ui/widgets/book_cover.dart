import 'package:flutter/material.dart';

import '../../models/novel.dart';

/// Tactile cloth-bound book cover fallback with spine crease, format badge,
/// optional stacked-series silhouette, and slim bottom progress bar.
class BookCover extends StatelessWidget {
  const BookCover({
    super.key,
    required this.novel,
    this.width = 112,
    this.height = 160,
    this.seriesCount = 1,
    this.showBadge = true,
    this.showProgress = true,
    this.showRibbon = false,
  });

  final Novel novel;
  final double width;
  final double height;
  final int seriesCount;
  final bool showBadge;
  final bool showProgress;
  final bool showRibbon;

  Color _ribbonColor(ReadingStatus status) => switch (status) {
        ReadingStatus.reading => const Color(0xFF4F9B66),
        ReadingStatus.marinating => const Color(0xFFD1873A),
        ReadingStatus.planToRead => const Color(0xFF5A80B8),
        ReadingStatus.completed => const Color(0xFFD4A36A),
        ReadingStatus.paused => const Color(0xFF8A857C),
        ReadingStatus.dropped => const Color(0xFFC15550),
        ReadingStatus.none => const Color(0xFF6E6B66),
      };

  @override
  Widget build(BuildContext context) {
    final baseColor = Color(novel.coverColorValue);
    final darker = Color.lerp(baseColor, Colors.black, 0.35)!;
    final lighter = Color.lerp(baseColor, Colors.white, 0.14)!;
    final progress = novel.progress;

    final coverUrl = novel.coverUrl?.trim() ?? '';
    final hasRemoteCover =
        coverUrl.startsWith('http://') || coverUrl.startsWith('https://');

    final clothLayers = <Widget>[
      // Subtle cloth spine crease on the left edge.
      Positioned(
        left: 0,
        top: 0,
        bottom: 0,
        width: 10,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.black.withValues(alpha: 0.38),
                Colors.white.withValues(alpha: 0.08),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ),
      // Ornamental hairline frame.
      Positioned.fill(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.18),
                width: 0.9,
              ),
            ),
          ),
        ),
      ),
      // Title & author typography (or monogram on mini thumbnails).
      if (width < 68)
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 13, 15),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                novel.displayTitle.isNotEmpty
                    ? novel.displayTitle.substring(0, 1).toUpperCase()
                    : 'N',
                style: TextStyle(
                  color: const Color(0xFFFAF6F0),
                  fontFamily: 'serif',
                  fontSize: width * 0.38,
                  fontWeight: FontWeight.w700,
                  height: 1.0,
                ),
              ),
            ),
          ),
        )
      else
        Padding(
          padding: width < 110
              ? const EdgeInsets.fromLTRB(14, 12, 13, 14)
              : const EdgeInsets.fromLTRB(18, 16, 17, 16),
          child: Column(
            crossAxisAlignment:
                novel.rtl ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (showBadge)
                Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.42),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      seriesCount > 1 ? '$seriesCount VOL' : novel.sourceFormat,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: width < 96 ? 7.5 : 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                )
              else
                const SizedBox(height: 8),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: novel.rtl
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    Flexible(
                      child: Text(
                        novel.displayTitle,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textDirection:
                            novel.rtl ? TextDirection.rtl : TextDirection.ltr,
                        style: TextStyle(
                          color: const Color(0xFFFAF6F0),
                          fontFamily: 'serif',
                          fontSize:
                              width < 96 ? 10.5 : (width < 110 ? 11.5 : 13.5),
                          fontWeight: FontWeight.w600,
                          height: 1.16,
                        ),
                      ),
                    ),
                    if (height >= 140) ...[
                      const SizedBox(height: 4),
                      Text(
                        novel.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: width < 96 ? 8.5 : 10,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
    ];

    final cover = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [lighter, baseColor, darker],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasRemoteCover)
            Image.network(
              coverUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Stack(
                fit: StackFit.expand,
                children: clothLayers,
              ),
            )
          else
            ...clothLayers,
          if (showBadge && hasRemoteCover && width >= 68)
            Positioned(
              right: 8,
              top: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.56),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  seriesCount > 1 ? '$seriesCount VOL' : novel.sourceFormat,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: width < 96 ? 7.5 : 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ),
          if (showRibbon && width >= 68)
            Positioned(
              left: 11,
              top: -2,
              child: Icon(
                Icons.bookmark_rounded,
                size: 20,
                color: _ribbonColor(novel.status),
                shadows: [
                  Shadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 4,
                  ),
                ],
              ),
            ),
          if (showProgress && progress > 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 3.5,
                backgroundColor: Colors.black.withValues(alpha: 0.35),
                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFD4A36A)),
              ),
            ),
        ],
      ),
    );

    if (seriesCount <= 1) return cover;

    return SizedBox(
      width: width + 8,
      height: height + 6,
      child: Stack(
        children: [
          Positioned(
            right: 0,
            top: 4,
            child: Container(
              width: width - 4,
              height: height - 2,
              decoration: BoxDecoration(
                color: darker,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
            ),
          ),
          Positioned(left: 0, top: 0, child: cover),
        ],
      ),
    );
  }
}
