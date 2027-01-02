import 'package:flutter/material.dart';

import '../../models/novel.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/pill_app_bar.dart';
import 'in_app_browser_screen.dart';

/// Clean-room vertical webtoon comic viewer with pinch-to-zoom for
/// image-backed comic entries (such as Pepper&Carrot CC BY 4.0 episodes).
class ComicReaderScreen extends StatefulWidget {
  const ComicReaderScreen({
    super.key,
    required this.controller,
    required this.novel,
  });

  final AppController controller;
  final Novel novel;

  @override
  State<ComicReaderScreen> createState() => _ComicReaderScreenState();
}

class _ComicReaderScreenState extends State<ComicReaderScreen> {
  bool _showChrome = true;

  @override
  Widget build(BuildContext context) {
    final palette = ReaderThemePalette.resolve(widget.controller.settings);
    final pages = widget.novel.chapters.isNotEmpty
        ? widget.novel.chapters.first.paragraphs
            .where((u) => u.startsWith('http://') || u.startsWith('https://'))
            .toList()
        : const <String>[];

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            if (pages.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.broken_image_outlined,
                        size: 40,
                        color: Colors.white54,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No comic pages found for "${widget.novel.displayTitle}".',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70),
                      ),
                      if (widget.novel.sourceUrl != null) ...[
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => InAppBrowserScreen(
                                controller: widget.controller,
                                initialUrl: widget.novel.sourceUrl!,
                                sourceName: widget.novel.sourceName ?? 'Comic',
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.public_rounded, size: 18),
                          label: const Text('Open source page'),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              GestureDetector(
                onTap: () => setState(() => _showChrome = !_showChrome),
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 3.5,
                  child: ListView.builder(
                    padding: const EdgeInsets.only(top: 68, bottom: 48),
                    itemCount: pages.length,
                    itemBuilder: (_, i) => Image.network(
                      pages[i],
                      fit: BoxFit.fitWidth,
                      loadingBuilder: (_, child, progress) {
                        if (progress == null) return child;
                        return SizedBox(
                          height: 360,
                          child: Center(
                            child: CircularProgressIndicator(
                              color: palette.accent,
                              value: progress.expectedTotalBytes != null
                                  ? progress.cumulativeBytesLoaded /
                                      progress.expectedTotalBytes!
                                  : null,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (_, _, _) => Container(
                        height: 220,
                        alignment: Alignment.center,
                        color: const Color(0xFF141414),
                        child: Text(
                          'Could not load page ${i + 1}',
                          style: const TextStyle(color: Colors.white54),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (_showChrome)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: PillAppBar(
                  title: widget.novel.displayTitle,
                  palette: palette,
                  trailing: widget.novel.sourceUrl != null
                      ? Material(
                          color: palette.surface,
                          shape: CircleBorder(
                            side: BorderSide(color: palette.border),
                          ),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => InAppBrowserScreen(
                                  controller: widget.controller,
                                  initialUrl: widget.novel.sourceUrl!,
                                  sourceName:
                                      widget.novel.sourceName ?? 'Comic',
                                ),
                              ),
                            ),
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: Icon(
                                Icons.public_rounded,
                                size: 20,
                                color: palette.text,
                              ),
                            ),
                          ),
                        )
                      : null,
                ),
              ),
            if (_showChrome && pages.isNotEmpty)
              Positioned(
                bottom: 16,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text(
                      '${pages.length} pages · Pinch to zoom · Tap to hide bars',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
