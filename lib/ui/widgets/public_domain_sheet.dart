import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../screens/free_classics_screen.dart';
import '../screens/in_app_browser_screen.dart';

/// Clean-room modal bottom sheet listing curated public-domain EPUB/text
/// libraries. Project Gutenberg opens the native [FreeClassicsScreen] catalog;
/// the remaining libraries open directly inside [InAppBrowserScreen], with a
/// secondary copy-link icon on each card.
Future<void> showPublicDomainLibrariesSheet(
  BuildContext context,
  AppController controller,
  ReaderThemePalette palette,
) {
  const libraries =
      <({String monogram, String name, String subtitle, String url, bool isNativeCatalog})>[
    (
      monogram: 'G',
      name: 'Project Gutenberg',
      subtitle: '75,000+ free ebooks · native catalog',
      url: 'https://www.gutenberg.org',
      isNativeCatalog: true,
    ),
    (
      monogram: 'S',
      name: 'Standard Ebooks',
      subtitle: 'Beautifully formatted classics · standardebooks.org',
      url: 'https://standardebooks.org',
      isNativeCatalog: false,
    ),
    (
      monogram: 'A',
      name: 'Internet Archive',
      subtitle: 'Millions of texts · archive.org',
      url: 'https://archive.org',
      isNativeCatalog: false,
    ),
    (
      monogram: 'M',
      name: 'ManyBooks',
      subtitle: 'Free & indie titles · manybooks.net',
      url: 'https://manybooks.net',
      isNativeCatalog: false,
    ),
    (
      monogram: 'Gg',
      name: 'Global Grey',
      subtitle: 'Classics in EPUB, no account · globalgreyebooks.com',
      url: 'https://www.globalgreyebooks.com',
      isNativeCatalog: false,
    ),
    (
      monogram: 'P',
      name: 'Public Domain Library',
      subtitle: 'EPUB, Kindle & Kobo · publicdomainlibrary.org',
      url: 'https://www.publicdomainlibrary.org',
      isNativeCatalog: false,
    ),
  ];

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Material(
      color: palette.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  children: [
                    Text(
                      'FREE TO DOWNLOAD',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        letterSpacing: 1.5,
                        color: palette.mutedText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    RichText(
                      text: TextSpan(
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 28,
                          height: 1.08,
                          color: palette.text,
                        ),
                        children: [
                          const TextSpan(text: 'Public-domain\n'),
                          TextSpan(
                            text: 'libraries',
                            style: TextStyle(
                              color: palette.accent,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final lib in libraries) ...[
                      Material(
                        color: palette.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            Navigator.pop(ctx);
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => lib.isNativeCatalog
                                    ? FreeClassicsScreen(controller: controller)
                                    : InAppBrowserScreen(
                                        controller: controller,
                                        initialUrl: lib.url,
                                        sourceName: lib.name,
                                      ),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: palette.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: palette.background,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: palette.border),
                                  ),
                                  child: Text(
                                    lib.monogram,
                                    style: TextStyle(
                                      fontFamily: 'serif',
                                      fontStyle: FontStyle.italic,
                                      fontSize: lib.monogram.length > 1 ? 16 : 19,
                                      color: palette.accent,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        lib.name,
                                        style: TextStyle(
                                          fontFamily: 'serif',
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: palette.text,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        lib.subtitle,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: palette.mutedText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Copy ${lib.name} link',
                                  icon: Icon(
                                    Icons.copy_rounded,
                                    size: 16,
                                    color: palette.mutedText,
                                  ),
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: lib.url),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Copied ${lib.url}'),
                                      ),
                                    );
                                  },
                                ),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 18,
                                  color: palette.mutedText,
                                ),
                                const SizedBox(width: 4),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      'Tap any library to browse or download free EPUBs right inside the app',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: palette.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
