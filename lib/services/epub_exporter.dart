import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../models/novel.dart';

/// Pure-Dart clean-room EPUB 3 exporter using `package:archive`.
/// Works uniformly across Android, iOS, Windows, Linux, and Web.
class EpubExporter {
  const EpubExporter();

  /// Generates a valid EPUB 3 archive containing [novel]'s metadata, table of
  /// contents (`nav.xhtml` + legacy `toc.ncx`), stylesheet, and every chapter.
  Uint8List exportToBytes(Novel novel) {
    final archive = Archive();
    final bookUid = 'urn:novelreader-r:${_escapeXml(novel.id)}';
    final title = novel.displayTitle.trim().isEmpty
        ? 'Untitled'
        : novel.displayTitle.trim();
    final author = novel.author.trim().isEmpty
        ? 'Unknown Author'
        : novel.author.trim();
    final modified =
        (novel.lastReadAt ?? novel.addedAt ?? DateTime.now()).toUtc();
    final modifiedIso =
        '${modified.year.toString().padLeft(4, '0')}-'
        '${modified.month.toString().padLeft(2, '0')}-'
        '${modified.day.toString().padLeft(2, '0')}T'
        '${modified.hour.toString().padLeft(2, '0')}:'
        '${modified.minute.toString().padLeft(2, '0')}:'
        '${modified.second.toString().padLeft(2, '0')}Z';

    // 1. mimetype MUST be the first entry and uncompressed (stored).
    final mimeBytes = utf8.encode('application/epub+zip');
    archive.addFile(
      ArchiveFile.noCompress('mimetype', mimeBytes.length, mimeBytes),
    );

    // 2. META-INF/container.xml
    _addTextFile(
      archive,
      'META-INF/container.xml',
      '''<?xml version="1.0" encoding="UTF-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''',
    );

    // 3. OEBPS/style.css
    _addTextFile(
      archive,
      'OEBPS/style.css',
      '''body { font-family: serif; line-height: 1.6; margin: 1.2em; }
h1 { font-size: 1.4em; margin-bottom: 1em; }
p { margin: 0 0 0.9em 0; text-align: left; }''',
    );

    // 4. Chapters (fall back to a single synopsis chapter if empty).
    final chapters = novel.chapters.isNotEmpty
        ? novel.chapters
        : [
            Chapter(
              id: '${novel.id}-ch-0',
              index: 0,
              title: title,
              paragraphs: [
                novel.displaySynopsis.trim().isEmpty
                    ? 'No chapter text downloaded yet.'
                    : novel.displaySynopsis.trim(),
              ],
            ),
          ];

    final manifestItems = StringBuffer()
      ..writeln(
        '    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>',
      )
      ..writeln(
        '    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>',
      )
      ..writeln(
        '    <item id="css" href="style.css" media-type="text/css"/>',
      );
    final spineItems = StringBuffer();
    final navLinks = StringBuffer();
    final ncxPoints = StringBuffer();

    for (var i = 0; i < chapters.length; i++) {
      final ch = chapters[i];
      final fileName = 'chapter_${(i + 1).toString().padLeft(4, '0')}.xhtml';
      final itemId = 'ch${i + 1}';
      final chTitle =
          ch.title.trim().isEmpty ? 'Chapter ${i + 1}' : ch.title.trim();

      final bodyParas = ch.paragraphs.isNotEmpty
          ? ch.paragraphs
          : ['[Chapter not yet downloaded]'];
      final paraBuffer = StringBuffer();
      for (final p in bodyParas) {
        final trimmed = p.trim();
        if (trimmed.isEmpty) continue;
        paraBuffer.writeln('  <p>${_escapeXml(trimmed)}</p>');
      }

      _addTextFile(
        archive,
        'OEBPS/$fileName',
        '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="en"${novel.rtl ? ' dir="rtl"' : ''}>
<head>
  <meta charset="utf-8"/>
  <title>${_escapeXml(chTitle)}</title>
  <link rel="stylesheet" type="text/css" href="style.css"/>
</head>
<body>
  <h1>${_escapeXml(chTitle)}</h1>
$paraBuffer</body>
</html>''',
      );

      manifestItems.writeln(
        '    <item id="$itemId" href="$fileName" media-type="application/xhtml+xml"/>',
      );
      spineItems.writeln('    <itemref idref="$itemId"/>');
      navLinks.writeln(
        '      <li><a href="$fileName">${_escapeXml(chTitle)}</a></li>',
      );
      ncxPoints.writeln(
        '''    <navPoint id="np-${i + 1}" playOrder="${i + 1}">
      <navLabel><text>${_escapeXml(chTitle)}</text></navLabel>
      <content src="$fileName"/>
    </navPoint>''',
      );
    }

    // 5. OEBPS/nav.xhtml
    _addTextFile(
      archive,
      'OEBPS/nav.xhtml',
      '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" xml:lang="en">
<head>
  <meta charset="utf-8"/>
  <title>${_escapeXml(title)}</title>
</head>
<body>
  <nav epub:type="toc" id="toc">
    <h1>Table of Contents</h1>
    <ol>
$navLinks    </ol>
  </nav>
</body>
</html>''',
    );

    // 6. OEBPS/toc.ncx
    _addTextFile(
      archive,
      'OEBPS/toc.ncx',
      '''<?xml version="1.0" encoding="UTF-8"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <head>
    <meta name="dtb:uid" content="$bookUid"/>
  </head>
  <docTitle><text>${_escapeXml(title)}</text></docTitle>
  <navMap>
$ncxPoints  </navMap>
</ncx>''',
    );

    // 7. OEBPS/content.opf
    _addTextFile(
      archive,
      'OEBPS/content.opf',
      '''<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="uid">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="uid">$bookUid</dc:identifier>
    <dc:title>${_escapeXml(title)}</dc:title>
    <dc:creator>${_escapeXml(author)}</dc:creator>
    <dc:language>en</dc:language>
    <dc:description>${_escapeXml(novel.displaySynopsis)}</dc:description>
    <meta property="dcterms:modified">$modifiedIso</meta>
  </metadata>
  <manifest>
$manifestItems  </manifest>
  <spine toc="ncx">
$spineItems  </spine>
</package>''',
    );

    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }

  static void _addTextFile(Archive archive, String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  static String _escapeXml(String input) => input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}
