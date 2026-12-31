import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';

/// Clean-room modal bottom sheet listing curated public-domain EPUB/text
/// libraries. Tapping a card copies the library's official HTTPS URL so users
/// can download an EPUB in their browser and import it locally.
Future<void> showPublicDomainLibrariesSheet(
  BuildContext context,
  ReaderThemePalette palette,
) {
  const libraries = <({String monogram, String name, String subtitle, String url})>[
    (
      monogram: 'G',
      name: 'Project Gutenberg',
      subtitle: '75,000+ free ebooks · gutenberg.org',
      url: 'https://www.gutenberg.org',
    ),
    (
      monogram: 'S',
      name: 'Standard Ebooks',
      subtitle: 'Beautifully formatted classics · standardebooks.org',
      url: 'https://standardebooks.org',
    ),
    (
      monogram: 'A',
      name: 'Internet Archive',
      subtitle: 'Millions of texts · archive.org',
      url: 'https://archive.org',
    ),
    (
      monogram: 'M',
      name: 'ManyBooks',
      subtitle: 'Free & indie titles · manybooks.net',
      url: 'https://manybooks.net',
    ),
    (
      monogram: 'Gg',
      name: 'Global Grey',
      subtitle: 'Classics in EPUB, no account · globalgreyebooks.com',
      url: 'https://www.globalgreyebooks.com',
    ),
    (
      monogram: 'P',
      name: 'Public Domain Library',
      subtitle: 'EPUB, Kindle & Kobo · publicdomainlibrary.org',
      url: 'https://www.publicdomainlibrary.org',
    ),
  ];

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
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
                          Clipboard.setData(ClipboardData(text: lib.url));
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Copied ${lib.url} — download an EPUB and import it here.',
                              ),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(14),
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
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                                color: palette.mutedText,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    'Download an EPUB, then import it from the Books tab',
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
  );
}
