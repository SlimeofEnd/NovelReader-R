import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../models/novel.dart';

class EpubParseException implements Exception {
  const EpubParseException(this.message);
  final String message;

  @override
  String toString() => 'EpubParseException: $message';
}

/// Pure-Dart EPUB importer supporting EPUB 2 & 3 archives across all platforms.
class EpubParser {
  const EpubParser();

  Novel parseBytes(
    Uint8List bytes, {
    String? fallbackTitle,
    String? idOverride,
  }) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (e) {
      throw EpubParseException('Invalid EPUB archive: $e');
    }

    final filesByPath = <String, ArchiveFile>{};
    for (final file in archive.files) {
      if (file.isFile) {
        filesByPath[_normalizePath(file.name)] = file;
      }
    }

    // 1. Locate OPF package document from META-INF/container.xml.
    final containerFile = filesByPath['META-INF/container.xml'];
    if (containerFile == null) {
      throw const EpubParseException('Missing META-INF/container.xml');
    }
    final containerXml = XmlDocument.parse(_readText(containerFile));
    final rootfile = containerXml.findAllElements('rootfile').firstOrNull;
    final opfPathRaw = rootfile?.getAttribute('full-path');
    if (opfPathRaw == null || opfPathRaw.trim().isEmpty) {
      throw const EpubParseException('Missing rootfile full-path in container.xml');
    }

    final opfPath = _normalizePath(opfPathRaw);
    final opfDir = _dirname(opfPath);
    final opfFile = filesByPath[opfPath];
    if (opfFile == null) {
      throw EpubParseException('OPF document not found at $opfPath');
    }

    final opfXml = XmlDocument.parse(_readText(opfFile));

    // 2. Parse metadata.
    final title = _firstTextByLocalName(opfXml, 'title')?.trim().isNotEmpty == true
        ? _firstTextByLocalName(opfXml, 'title')!.trim()
        : (fallbackTitle ?? 'Imported EPUB');
    final author =
        _firstTextByLocalName(opfXml, 'creator')?.trim().isNotEmpty == true
            ? _firstTextByLocalName(opfXml, 'creator')!.trim()
            : 'Unknown Author';
    final description = _stripHtml(
      _firstTextByLocalName(opfXml, 'description') ?? '',
    ).trim();
    final language =
        (_firstTextByLocalName(opfXml, 'language') ?? 'en').toLowerCase();
    final rtl = language.startsWith('ar') ||
        language.startsWith('he') ||
        language.startsWith('fa');

    // 3. Build manifest id -> resolved href map.
    final manifest = <String, String>{};
    final manifestMediaTypes = <String, String>{};
    for (final item in _findAllByLocalName(opfXml, 'item')) {
      final id = item.getAttribute('id');
      final href = item.getAttribute('href');
      if (id != null && href != null) {
        manifest[id] = _resolvePath(opfDir, href);
        manifestMediaTypes[id] = item.getAttribute('media-type') ?? '';
      }
    }

    // 4. Optional TOC titles from NCX if present.
    final tocTitles = <String, String>{};
    final ncxEntry = manifestMediaTypes.entries
        .where((e) => e.value.contains('dtbncx'))
        .firstOrNull;
    if (ncxEntry != null) {
      final ncxPath = manifest[ncxEntry.key];
      final ncxFile = ncxPath != null ? filesByPath[ncxPath] : null;
      if (ncxFile != null) {
        try {
          final ncxDir = _dirname(ncxPath!);
          final ncxXml = XmlDocument.parse(_readText(ncxFile));
          for (final navPoint in _findAllByLocalName(ncxXml, 'navPoint')) {
            final label = navPoint
                .descendants
                .whereType<XmlElement>()
                .where((e) => e.localName == 'text')
                .firstOrNull
                ?.innerText
                .trim();
            final src = navPoint
                .descendants
                .whereType<XmlElement>()
                .where((e) => e.localName == 'content')
                .firstOrNull
                ?.getAttribute('src');
            if (label != null && label.isNotEmpty && src != null) {
              final cleanSrc = src.split('#').first;
              tocTitles[_resolvePath(ncxDir, cleanSrc)] = label;
            }
          }
        } catch (_) {
          // Best-effort NCX labels.
        }
      }
    }

    // 5. Walk spine items in reading order.
    final chapters = <Chapter>[];
    final spineItems = _findAllByLocalName(opfXml, 'itemref');
    final now = DateTime.now();
    final novelId = idOverride ?? 'epub-${now.microsecondsSinceEpoch}';

    for (final itemref in spineItems) {
      final idref = itemref.getAttribute('idref');
      if (idref == null) continue;
      final chapterPath = manifest[idref];
      if (chapterPath == null) continue;
      final chapterFile = filesByPath[chapterPath];
      if (chapterFile == null) continue;

      final xhtml = _readText(chapterFile);
      final extracted = extractParagraphsAndTitle(xhtml);
      if (extracted.paragraphs.isEmpty) continue;

      final index = chapters.length;
      final chapterTitle = tocTitles[chapterPath] ??
          extracted.title ??
          'Chapter ${index + 1}';

      chapters.add(
        Chapter(
          id: '$novelId-ch-$index',
          index: index,
          title: chapterTitle,
          paragraphs: extracted.paragraphs,
          isDownloaded: true,
          updatedAt: now,
        ),
      );
    }

    if (chapters.isEmpty) {
      throw const EpubParseException('No readable chapters found in EPUB');
    }

    return Novel(
      id: novelId,
      title: title,
      author: author,
      synopsis: description.isEmpty
          ? 'Imported from EPUB (${chapters.length} chapters).'
          : description,
      chapters: chapters,
      sourceKind: SourceKind.importedBook,
      sourceFormat: 'EPUB',
      sourceName: 'Local EPUB',
      coverColorValue: _paletteFromTitle(title),
      tags: const ['EPUB', 'Imported'],
      status: ReadingStatus.planToRead,
      rtl: rtl,
      addedAt: now,
    );
  }

  static ({String? title, List<String> paragraphs}) extractParagraphsAndTitle(
    String xhtml,
  ) {
    String? title;
    final headingMatch = RegExp(
      r'<(?:h1|h2|title)[^>]*>([\s\S]*?)</(?:h1|h2|title)>',
      caseSensitive: false,
    ).firstMatch(xhtml);
    if (headingMatch != null) {
      final candidate = _decodeEntities(_stripHtml(headingMatch.group(1) ?? '')).trim();
      if (candidate.isNotEmpty) title = candidate;
    }

    // Remove script/style/head blocks before extracting paragraphs.
    var body = xhtml
        .replaceAll(
          RegExp(r'<(script|style|head)[^>]*>[\s\S]*?</\1>', caseSensitive: false),
          '',
        );

    final blockMatches = RegExp(
      r'<(?:p|div|h1|h2|h3|blockquote)[^>]*>([\s\S]*?)</(?:p|div|h1|h2|h3|blockquote)>',
      caseSensitive: false,
    ).allMatches(body);

    final paragraphs = <String>[];
    for (final m in blockMatches) {
      final raw = m.group(1) ?? '';
      // Skip outer wrapper divs that contain nested paragraphs.
      if (RegExp(r'<p\b|<div\b', caseSensitive: false).hasMatch(raw)) {
        continue;
      }
      final cleaned = _normalizeWhitespace(_decodeEntities(_stripHtml(raw)));
      if (cleaned.isNotEmpty) {
        paragraphs.add(cleaned);
      }
    }

    if (paragraphs.isEmpty) {
      final fallback = _normalizeWhitespace(
        _decodeEntities(_stripHtml(body.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n'))),
      );
      if (fallback.isNotEmpty) {
        paragraphs.addAll(
          fallback
              .split('\n')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty),
        );
      }
    }

    return (title: title, paragraphs: paragraphs);
  }

  static String _readText(ArchiveFile file) {
    final content = file.content;
    return utf8.decode(content, allowMalformed: true);
  }

  static Iterable<XmlElement> _findAllByLocalName(
    XmlDocument doc,
    String localName,
  ) =>
      doc.descendants
          .whereType<XmlElement>()
          .where((e) => e.localName == localName);

  static String? _firstTextByLocalName(XmlDocument doc, String localName) =>
      _findAllByLocalName(doc, localName).firstOrNull?.innerText;

  static String _normalizePath(String path) =>
      path.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');

  static String _dirname(String path) {
    final idx = path.lastIndexOf('/');
    return idx < 0 ? '' : path.substring(0, idx);
  }

  static String _resolvePath(String baseDir, String relative) {
    final decoded = Uri.decodeComponent(relative.trim());
    final combined = baseDir.isEmpty ? decoded : '$baseDir/$decoded';
    final parts = combined.split('/');
    final out = <String>[];
    for (final part in parts) {
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (out.isNotEmpty) out.removeLast();
      } else {
        out.add(part);
      }
    }
    return out.join('/');
  }

  static String _stripHtml(String input) =>
      input.replaceAll(RegExp(r'<[^>]+>'), ' ');

  static String _decodeEntities(String input) => input
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&#8217;', "'")
      .replaceAll('&#8216;', "'")
      .replaceAll('&#8220;', '"')
      .replaceAll('&#8221;', '"')
      .replaceAll('&#8212;', '—');

  static String _normalizeWhitespace(String input) =>
      input.replaceAll(RegExp(r'\s+'), ' ').trim();

  static int _paletteFromTitle(String title) {
    const swatches = [
      0xFF334E68,
      0xFF4A3F35,
      0xFF2D5A4B,
      0xFF5C374C,
      0xFF3E4C59,
      0xFF6B4C3B,
      0xFF2F4858,
      0xFF4F5D2F,
    ];
    var hash = 0;
    for (final unit in title.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    return swatches[hash % swatches.length];
  }
}
