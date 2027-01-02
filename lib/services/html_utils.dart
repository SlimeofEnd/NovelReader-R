import 'dart:convert';

import 'package:http/http.dart' as http;

/// Pure-Dart HTML utilities shared across web novel adapters and the in-app
/// browser. Works uniformly across Android, iOS, Windows, Linux, and Web.
class HtmlUtils {
  HtmlUtils._();

  /// Browser-like headers for public HTML pages (never bypasses logins,
  /// paywalls, or anti-bot challenges).
  static const Map<String, String> defaultHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36 NovelReaderR/1.2',
    'Accept':
        'text/html,application/xhtml+xml,application/xml;q=0.9,text/plain;q=0.8,*/*;q=0.5',
    'Accept-Language': 'en-US,en;q=0.9',
  };

  /// Decodes HTTP response bytes using declared charset header when available,
  /// falling back to UTF-8 (preventing garbled curly quotes and CJK text).
  static String decodeResponseBody(http.Response response) {
    final ct = response.headers['content-type'] ?? '';
    final charsetMatch = RegExp(
      r'charset=["\x27]?([a-zA-Z0-9._-]+)',
      caseSensitive: false,
    ).firstMatch(ct);
    final charset = charsetMatch?.group(1)?.toLowerCase() ?? '';
    if (charset == 'latin1' ||
        charset == 'iso-8859-1' ||
        charset == 'windows-1252') {
      return latin1.decode(response.bodyBytes, allowInvalid: true);
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  /// Detects common anti-bot / Cloudflare challenge responses so the app can
  /// surface a clear, honest message instead of saving junk HTML as Chapter 1.
  static bool looksLikeChallengePage(int statusCode, String html) {
    final lower = html.toLowerCase();
    if (statusCode == 403 || statusCode == 429 || statusCode == 503) {
      if (lower.contains('cloudflare') ||
          lower.contains('cf-browser-verification') ||
          lower.contains('just a moment') ||
          lower.contains('attention required') ||
          lower.contains('ddos-guard') ||
          lower.contains('enable javascript and cookies') ||
          lower.contains('captcha')) {
        return true;
      }
    }
    if (lower.contains('<title>just a moment...</title>') ||
        lower.contains('id="cf-challenge-running"') ||
        lower.contains('class="cf-turnstile"') ||
        lower.contains('checking your browser before accessing')) {
      return true;
    }
    return false;
  }

  /// Strips non-content sections (scripts, styles, nav, header, footer, aside,
  /// forms, SVGs, comments) so article/TOC extractors stay clean.
  static String stripChrome(
    String html, {
    bool stripLayoutLandmarks = true,
    bool stripForms = true,
  }) {
    var out = _stripNonMarkupNoise(html);
    if (stripForms) {
      out = out.replaceAll(
        RegExp(
          r'<(form|button|select|textarea|input)[^>]*>[\s\S]*?</\1>',
          caseSensitive: false,
        ),
        ' ',
      );
    } else {
      out = out.replaceAll(
        RegExp(
          r'<(button|select|textarea|input)[^>]*>[\s\S]*?</\1>',
          caseSensitive: false,
        ),
        ' ',
      );
    }
    if (stripLayoutLandmarks) {
      out = out.replaceAll(
        RegExp(
          r'<(nav|footer|aside)[^>]*>[\s\S]*?</\1>',
          caseSensitive: false,
        ),
        ' ',
      );
      // Only strip <header> blocks that appear to be site chrome (not novel headers).
      out = out.replaceAllMapped(
        RegExp(r'<header\b([^>]*)>([\s\S]*?)</header>', caseSensitive: false),
        (m) {
          final attrs = (m.group(1) ?? '').toLowerCase();
          final inner = (m.group(2) ?? '').toLowerCase();
          if (attrs.contains('site-header') ||
              attrs.contains('navbar') ||
              inner.contains('<nav')) {
            return ' ';
          }
          return m.group(0)!;
        },
      );
    }
    return out;
  }

  static String _stripNonMarkupNoise(String html) => html
      .replaceAll(RegExp(r'<!--[\s\S]*?-->'), ' ')
      .replaceAll(
        RegExp(
          r'<(script|style|noscript|svg|iframe|canvas|template|head)[^>]*>[\s\S]*?</\1>',
          caseSensitive: false,
        ),
        ' ',
      );

  /// Extracts a `<meta>` content attribute by matching `property` or `name`.
  static String? extractMeta(String html, List<String> keys) {
    final lowerKeys = keys.map((k) => k.toLowerCase()).toSet();
    for (final m in RegExp(
      r'<meta\b([^>]+)/?>',
      caseSensitive: false,
    ).allMatches(html)) {
      final attrs = m.group(1) ?? '';
      final keyMatch = RegExp(
        r'''(?:property|name|itemprop)\s*=\s*["']([^"']+)["']''',
        caseSensitive: false,
      ).firstMatch(attrs);
      final key = keyMatch?.group(1)?.trim().toLowerCase();
      if (key == null || !lowerKeys.contains(key)) continue;
      final contentMatch = RegExp(
        r'''content\s*=\s*(?:"([^"]*)"|'([^']*)')''',
        caseSensitive: false,
      ).firstMatch(attrs);
      final val = contentMatch?.group(1) ?? contentMatch?.group(2);
      if (val != null) {
        final cleaned = normalizeWhitespace(decodeEntities(val));
        if (cleaned.isNotEmpty) return cleaned;
      }
    }
    return null;
  }

  /// Extracts basic fields from `<script type="application/ld+json">` blocks.
  static Map<String, dynamic>? extractJsonLd(String html) {
    for (final m in RegExp(
      r'''<script[^>]*type\s*=\s*["']application/ld\+json["'][^>]*>([\s\S]*?)</script>''',
      caseSensitive: false,
    ).allMatches(html)) {
      final raw = (m.group(1) ?? '').trim();
      if (raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return decoded;
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) return item;
          }
        }
      } catch (_) {
        // Ignore malformed JSON-LD snippets.
      }
    }
    return null;
  }

  /// Extracts the inner HTML of the first balanced element whose opening tag
  /// matches [openTagPattern] (e.g. `id="chapters"` or `class="chapter-content"`).
  /// Strips comments/scripts first so embedded tag strings never break depth math.
  static String? extractElementInnerHtml(String html, RegExp openTagPattern) {
    final safeHtml = _stripNonMarkupNoise(html);
    final match = openTagPattern.firstMatch(safeHtml);
    if (match == null) return null;
    final tagMatch = RegExp(r'^<([a-zA-Z0-9]+)\b').firstMatch(match.group(0)!);
    if (tagMatch == null) return null;
    final tagName = tagMatch.group(1)!.toLowerCase();
    final contentStart = match.end;

    final tokenRe = RegExp(
      '<(/?)$tagName\\b[^>]*?(/?)>',
      caseSensitive: false,
    );
    var depth = 1;
    for (final t in tokenRe.allMatches(safeHtml, contentStart)) {
      final isClosing = t.group(1) == '/';
      final isSelfClosing = t.group(2) == '/';
      if (isSelfClosing) continue;
      if (isClosing) {
        depth--;
        if (depth == 0) {
          return safeHtml.substring(contentStart, t.start);
        }
      } else {
        depth++;
      }
    }
    // Fallback slice if closing tag was malformed.
    final fallbackEnd =
        (contentStart + 250000).clamp(contentStart, safeHtml.length);
    return safeHtml.substring(contentStart, fallbackEnd);
  }

  /// Extracts all clean paragraphs from an HTML fragment (typically a chapter
  /// body container). Uses block-boundary splitting instead of flat regex
  /// matching so arbitrarily nested `<div>`/`<p>`/`<pre>`/`<blockquote>`
  /// wrappers never swallow inner paragraphs.
  static List<String> extractReadableParagraphs(
    String fragment, {
    int minLength = 1,
    bool filterUiNoise = true,
    bool stripForms = false,
  }) {
    var body = stripChrome(fragment, stripForms: stripForms);
    body = body
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(
          RegExp(
            r'</?(?:p|blockquote|li|h[1-6]|div|section|article|main|tr|td|th|pre|hr|table|tbody|thead|ul|ol|dl|dt|dd)\b[^>]*>',
            caseSensitive: false,
          ),
          '\n',
        );

    final paragraphs = <String>[];
    for (final line in body.split('\n')) {
      final cleaned = cleanInlineText(line);
      if (cleaned.length < minLength) continue;
      if (filterUiNoise && _isNoiseParagraph(cleaned)) continue;
      paragraphs.add(cleaned);
    }

    return paragraphs;
  }

  static bool _isNoiseParagraph(String text) {
    final lower = text.toLowerCase();
    if (lower == 'advertisement' ||
        lower == 'loading...' ||
        lower == 'previous chapter' ||
        lower == 'next chapter' ||
        lower == 'table of contents' ||
        lower == 'skip to content' ||
        lower == 'click to expand...' ||
        lower == 'spoiler') {
      return true;
    }
    return false;
  }

  /// Extracts `<a href="...">label</a>` links resolved against [baseUri].
  static List<({String label, String url})> extractLinks(
    String html,
    Uri baseUri, {
    bool stripChromeFirst = true,
    bool preserveFragment = false,
  }) {
    final source = stripChromeFirst ? stripChrome(html) : html;
    final links = <({String label, String url})>[];
    final seen = <String>{};
    for (final m in RegExp(
      r'''<a\b[^>]*href\s*=\s*(?:"([^"]+)"|'([^']+)')[^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).allMatches(source)) {
      final rawHref = (m.group(1) ?? m.group(2) ?? '').trim();
      final label = cleanText(m.group(3) ?? '');
      if (rawHref.isEmpty || label.isEmpty) continue;
      final resolved = resolveUrl(
        baseUri,
        rawHref,
        preserveFragment: preserveFragment,
      );
      if (resolved == null) continue;
      if (seen.add(resolved)) {
        links.add((label: label, url: resolved));
      }
    }
    return links;
  }

  static String? resolveUrl(
    Uri baseUri,
    String? raw, {
    bool preserveFragment = false,
  }) {
    if (raw == null) return null;
    final trimmed = decodeEntities(raw).trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith('#') ||
        trimmed.toLowerCase().startsWith('javascript:') ||
        trimmed.toLowerCase().startsWith('mailto:') ||
        trimmed.toLowerCase().startsWith('tel:') ||
        trimmed.toLowerCase().startsWith('data:')) {
      return null;
    }
    try {
      final resolved = baseUri.resolve(trimmed);
      if (resolved.scheme != 'http' && resolved.scheme != 'https') return null;
      final str = resolved.toString();
      return preserveFragment ? str : str.split('#').first;
    } catch (_) {
      return null;
    }
  }

  /// Strips inline tags without inserting stray spaces before punctuation
  /// (e.g. `<em>hello</em>,` -> `hello,`).
  static String cleanInlineText(String raw) => normalizeWhitespace(
        decodeEntities(
          raw.replaceAll(RegExp(r'<[^>]+>'), ''),
        ),
      );

  static String cleanText(String raw) => normalizeWhitespace(
        decodeEntities(
          raw.replaceAll(RegExp(r'<[^>]+>'), ' '),
        ),
      );

  static String normalizeWhitespace(String input) =>
      input.replaceAll(RegExp(r'\s+'), ' ').trim();

  static String cleanTitleSuffix(String title, String host) {
    var out = normalizeWhitespace(title);
    final hostCore = host.replaceFirst(RegExp(r'^www\.'), '').split('.').first;
    final parts = out.split(RegExp(r'\s+[|\-–—:]\s+'));
    if (parts.length > 1) {
      final tail = parts.last.toLowerCase();
      if (tail.contains(hostCore.toLowerCase()) ||
          tail.contains('royal road') ||
          tail.contains('archive of our own') ||
          tail.contains('scribble hub') ||
          tail.contains('project gutenberg') ||
          tail.contains('standard ebooks') ||
          tail.contains('wikisource') ||
          tail.contains('kakuyomu') ||
          tail.contains('小説家になろう')) {
        parts.removeLast();
        out = parts.join(' - ').trim();
      }
    }
    return out;
  }

  /// Full HTML entity decoder supporting named entities plus decimal (`&#8217;`)
  /// and hexadecimal (`&#x2019;`) numeric character references.
  static String decodeEntities(String input) {
    var out = input
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&ldquo;', '\u201C')
        .replaceAll('&rdquo;', '\u201D')
        .replaceAll('&lsquo;', '\u2018')
        .replaceAll('&rsquo;', '\u2019')
        .replaceAll('&mdash;', '—')
        .replaceAll('&ndash;', '–')
        .replaceAll('&hellip;', '…')
        .replaceAll('&middot;', '·')
        .replaceAll('&copy;', '©')
        .replaceAll('&times;', '×')
        .replaceAll('&ensp;', ' ')
        .replaceAll('&emsp;', ' ');

    out = out.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m.group(1)!, radix: 16);
      return code != null && code > 0 && code <= 0x10FFFF
          ? String.fromCharCode(code)
          : m.group(0)!;
    });
    out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1)!);
      return code != null && code > 0 && code <= 0x10FFFF
          ? String.fromCharCode(code)
          : m.group(0)!;
    });
    return out;
  }
}
