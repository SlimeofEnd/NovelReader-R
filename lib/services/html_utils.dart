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

  /// Canonical names for legacy encodings not natively decoded by `dart:convert`.
  static const Map<String, String> _unsupportedCharsetAliases = {
    'gbk': 'gbk',
    'x-gbk': 'gbk',
    'gb2312': 'gb2312',
    'csgb2312': 'gb2312',
    'hz-gb-2312': 'gb2312',
    'gb18030': 'gb18030',
    'big5': 'big5',
    'big5-hkscs': 'big5',
    'csbig5': 'big5',
    'shift_jis': 'shift_jis',
    'shift-jis': 'shift_jis',
    'sjis': 'shift_jis',
    'x-sjis': 'shift_jis',
    'ms932': 'shift_jis',
    'cp932': 'shift_jis',
    'windows-31j': 'shift_jis',
    'euc-jp': 'euc-jp',
    'euc_jp': 'euc-jp',
    'x-euc-jp': 'euc-jp',
    'euc-kr': 'euc-kr',
    'euc_kr': 'euc-kr',
    'ks_c_5601-1987': 'euc-kr',
    'cp949': 'euc-kr',
  };

  /// Windows-1252 mapping for bytes 0x80..0x9F where CP1252 differs from ISO-8859-1.
  static const List<int> _windows1252HighMap = [
    0x20AC, 0x0081, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021,
    0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x008D, 0x017D, 0x008F,
    0x0090, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
    0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x009D, 0x017E, 0x0178,
  ];

  /// Detects a declared charset from the HTTP `Content-Type` header first, then
  /// from HTML `<meta charset="...">` or `<meta http-equiv="content-type" ...>`.
  static String? detectDeclaredCharset(
    String? contentTypeHeader,
    String rawBodyPreview,
  ) {
    if (contentTypeHeader != null && contentTypeHeader.isNotEmpty) {
      final headerMatch = RegExp(
        r'''charset\s*=\s*["']?\s*([a-zA-Z0-9._-]+)''',
        caseSensitive: false,
      ).firstMatch(contentTypeHeader);
      final value = headerMatch?.group(1)?.trim().toLowerCase();
      if (value != null && value.isNotEmpty) return value;
    }

    if (rawBodyPreview.isNotEmpty) {
      final metaCharset = RegExp(
        r'''<meta\b[^>]*\bcharset\s*=\s*["']?\s*([a-zA-Z0-9._-]+)''',
        caseSensitive: false,
      ).firstMatch(rawBodyPreview);
      final direct = metaCharset?.group(1)?.trim().toLowerCase();
      if (direct != null && direct.isNotEmpty) return direct;

      final httpEquivFirst = RegExp(
        r'''<meta\b[^>]*\bhttp-equiv\s*=\s*["']?\s*content-type\s*["']?[^>]*\bcontent\s*=\s*["'][^"']*\bcharset\s*=\s*([a-zA-Z0-9._-]+)''',
        caseSensitive: false,
      ).firstMatch(rawBodyPreview);
      final equiv1 = httpEquivFirst?.group(1)?.trim().toLowerCase();
      if (equiv1 != null && equiv1.isNotEmpty) return equiv1;

      final contentFirst = RegExp(
        r'''<meta\b[^>]*\bcontent\s*=\s*["'][^"']*\bcharset\s*=\s*([a-zA-Z0-9._-]+)[^"']*["'][^>]*\bhttp-equiv\s*=\s*["']?\s*content-type\s*["']?''',
        caseSensitive: false,
      ).firstMatch(rawBodyPreview);
      final equiv2 = contentFirst?.group(1)?.trim().toLowerCase();
      if (equiv2 != null && equiv2.isNotEmpty) return equiv2;
    }

    return null;
  }

  static String _headPreview(http.Response response) {
    final bytes = response.bodyBytes;
    if (bytes.isEmpty) return '';
    final len = bytes.length < 4096 ? bytes.length : 4096;
    return latin1.decode(bytes.sublist(0, len), allowInvalid: true);
  }

  /// Returns the canonical legacy charset name when [response] declares an
  /// encoding that cannot be losslessly decoded by `dart:convert`
  /// (`gbk`, `gb2312`, `gb18030`, `big5`, `shift_jis`, `euc-jp`, `euc-kr`).
  static String? detectUnsupportedCharset(http.Response response) {
    final declared = detectDeclaredCharset(
      response.headers['content-type'],
      _headPreview(response),
    );
    if (declared == null) return null;
    return _unsupportedCharsetAliases[declared.toLowerCase()];
  }

  static String _decodeWindows1252(List<int> bytes) {
    final codeUnits = List<int>.generate(bytes.length, (i) {
      final b = bytes[i] & 0xFF;
      if (b >= 0x80 && b <= 0x9F) {
        return _windows1252HighMap[b - 0x80];
      }
      return b;
    }, growable: false);
    return String.fromCharCodes(codeUnits);
  }

  /// Decodes HTTP response bytes using the declared Content-Type header or
  /// sniffed HTML `<meta charset>` declaration, falling back safely to UTF-8.
  static String decodeResponseBody(http.Response response) {
    final charset = detectDeclaredCharset(
          response.headers['content-type'],
          _headPreview(response),
        ) ??
        '';
    if (charset == 'windows-1252' || charset == 'cp1252') {
      return _decodeWindows1252(response.bodyBytes);
    }
    if (charset == 'latin1' ||
        charset == 'iso-8859-1' ||
        charset == 'iso8859-1') {
      return latin1.decode(response.bodyBytes, allowInvalid: true);
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  /// Detects common anti-bot / Cloudflare / WAF challenge responses so the app
  /// can surface a clear, honest message instead of saving junk HTML as Chapter 1.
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
    // AWS WAF challenge
    if (lower.contains('window.awswafcookiedomainlist') ||
        lower.contains('window.gokuprops') ||
        (lower.contains('challenge.js') &&
            (statusCode == 202 || statusCode == 405 || statusCode == 403))) {
      return true;
    }
    // Anubis proof-of-work bot check
    if (lower.contains("making sure you're not a bot!") ||
        lower.contains('making sure you&#39;re not a bot!') ||
        lower.contains('making sure you&#x27;re not a bot!') ||
        lower.contains('making sure you&apos;re not a bot!') ||
        lower.contains('id="anubis_challenge"') ||
        lower.contains("id='anubis_challenge'") ||
        lower.contains('anubis_challenge') ||
        lower.contains('/.within.website/x/cmd/anubis') ||
        (lower.contains('anubis') &&
            (statusCode == 403 || statusCode == 429 || statusCode == 503))) {
      return true;
    }
    // JavaScript browser_check cookie challenge
    if ((statusCode == 503 || statusCode == 403 || statusCode == 200) &&
        RegExp(
          r'''document\.cookie\s*=\s*["']browser_check=''',
          caseSensitive: false,
        ).hasMatch(html)) {
      return true;
    }
    return false;
  }

  /// Quote-aware HTML tag regex so `>` inside quoted attributes (such as
  /// Parsoid `data-mw="...&quot;>[[File:...]]"`) never prematurely ends a tag,
  /// while bare math comparisons like `a < b` stay untouched.
  static final RegExp _htmlTagRe = RegExp(
    r'''<[a-zA-Z!/](?:[^>"']|"[^"]*"|'[^']*')*>''',
  );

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
          r'<(form|button|select|textarea)[^>]*>[\s\S]*?</\1>',
          caseSensitive: false,
        ),
        ' ',
      );
    } else {
      out = out.replaceAll(
        RegExp(
          r'<(button|select|textarea)[^>]*>[\s\S]*?</\1>',
          caseSensitive: false,
        ),
        ' ',
      );
    }
    // Void tag `<input>` must be stripped standalone so it never pairs across
    // valid content with a stray `</input>`.
    out = out.replaceAll(
      RegExp(r'''<input\b(?:[^>"']|"[^"]*"|'[^']*')*>''', caseSensitive: false),
      ' ',
    );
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

  static String _stripCommentsAndScripts(String html) => html
      .replaceAll(RegExp(r'<!--[\s\S]*?-->'), ' ')
      .replaceAll(
        RegExp(
          r'<(script|style|noscript|svg|iframe|canvas|template)[^>]*>[\s\S]*?</\1>',
          caseSensitive: false,
        ),
        ' ',
      );

  static String _stripNonMarkupNoise(String html) =>
      _stripCommentsAndScripts(html).replaceAll(
        RegExp(r'<head[^>]*>[\s\S]*?</head>', caseSensitive: false),
        ' ',
      );

  static const Set<String> _voidTags = {
    'area',
    'base',
    'br',
    'col',
    'embed',
    'hr',
    'img',
    'input',
    'link',
    'meta',
    'param',
    'source',
    'track',
    'wbr',
  };

  static RegExp _tagTokenRegex(String tagName) => RegExp(
        '''<(/?)$tagName\\b(?:"[^"]*"|'[^']*'|[^>"'])*>''',
        caseSensitive: false,
      );

  static bool _isSelfClosingOpenTag(String tag, String tagName) =>
      _voidTags.contains(tagName) || RegExp(r'/\s*>$').hasMatch(tag);

  /// Removes every balanced HTML element whose opening tag matches
  /// [openTagPattern] (e.g. `<div class="ad-slot">` or `<span class="mw-editsection">`).
  /// Uses balanced tag-depth tracking after stripping comments/scripts so
  /// nested markup never truncates valid sibling or parent content.
  static String removeElementsMatching(
    String html,
    RegExp openTagPattern, {
    String replacement = ' ',
  }) {
    final safeHtml = _stripCommentsAndScripts(html);
    if (!openTagPattern.hasMatch(safeHtml)) return safeHtml;

    final buffer = StringBuffer();
    var cursor = 0;

    while (cursor < safeHtml.length) {
      final it = openTagPattern.allMatches(safeHtml, cursor).iterator;
      if (!it.moveNext()) {
        buffer.write(safeHtml.substring(cursor));
        break;
      }
      final match = it.current;
      buffer.write(safeHtml.substring(cursor, match.start));

      final fullOpenMatch = _htmlTagRe.matchAsPrefix(safeHtml, match.start);
      final openTag = fullOpenMatch?.group(0) ?? match.group(0)!;
      final openEnd = fullOpenMatch?.end ?? match.end;
      final tagMatch = RegExp(r'^<([a-zA-Z0-9]+)\b').firstMatch(openTag);
      if (tagMatch == null) {
        buffer.write(openTag);
        cursor = openEnd;
        continue;
      }
      final tagName = tagMatch.group(1)!.toLowerCase();
      if (_isSelfClosingOpenTag(openTag, tagName)) {
        buffer.write(replacement);
        cursor = openEnd;
        continue;
      }

      final tokenRe = _tagTokenRegex(tagName);
      var depth = 1;
      var endIndex = -1;
      for (final t in tokenRe.allMatches(safeHtml, openEnd)) {
        final token = t.group(0)!;
        final isClosing = t.group(1) == '/';
        if (!isClosing && _isSelfClosingOpenTag(token, tagName)) continue;
        if (isClosing) {
          depth--;
          if (depth == 0) {
            endIndex = t.end;
            break;
          }
        } else {
          depth++;
        }
      }

      buffer.write(replacement);
      // If closing tag is malformed/missing, drop only the opening tag so
      // sibling/parent markup that follows is never truncated.
      cursor = endIndex != -1 ? endIndex : openEnd;
    }

    return buffer.toString();
  }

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
    final fullOpenMatch = _htmlTagRe.matchAsPrefix(safeHtml, match.start);
    final openTag = fullOpenMatch?.group(0) ?? match.group(0)!;
    final tagMatch = RegExp(r'^<([a-zA-Z0-9]+)\b').firstMatch(openTag);
    if (tagMatch == null) return null;
    final tagName = tagMatch.group(1)!.toLowerCase();
    if (_isSelfClosingOpenTag(openTag, tagName)) return '';
    final contentStart = fullOpenMatch?.end ?? match.end;

    final tokenRe = _tagTokenRegex(tagName);
    var depth = 1;
    for (final t in tokenRe.allMatches(safeHtml, contentStart)) {
      final token = t.group(0)!;
      final isClosing = t.group(1) == '/';
      if (!isClosing && _isSelfClosingOpenTag(token, tagName)) continue;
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
    // Drop ruby furigana annotations so Japanese prose reads cleanly and TTS
    // does not pronounce kanji twice.
    body = body
        .replaceAll(
          RegExp(r'<(?:rt|rp)\b[^>]*>[\s\S]*?</(?:rt|rp)>',
              caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(
          RegExp(
            r'''</?(?:p|blockquote|li|h[1-6]|div|section|article|main|tr|td|th|pre|hr|table|tbody|thead|ul|ol|dl|dt|dd)\b(?:[^>"']|"[^"]*"|'[^']*')*>''',
            caseSensitive: false,
          ),
          '\n',
        )
        // Strip remaining (potentially multi-line or quoted-`>`) inline tags
        // BEFORE splitting on `\n` so attributes never leak as prose lines.
        .replaceAll(_htmlTagRe, '');

    final paragraphs = <String>[];
    for (final line in body.split('\n')) {
      final cleaned = normalizeWhitespace(decodeEntities(line));
      if (cleaned.length < minLength) continue;
      if (filterUiNoise && _isNoiseParagraph(cleaned)) continue;
      paragraphs.add(cleaned);
    }

    return paragraphs;
  }

  static bool _isNoiseParagraph(String text) {
    final lower = text.toLowerCase();
    return lower == 'advertisement' ||
        lower == 'loading...' ||
        lower == 'loading…' ||
        lower == 'previous chapter' ||
        lower == 'next chapter' ||
        lower == 'prev chapter' ||
        lower == 'table of contents' ||
        lower == 'skip to content' ||
        lower == 'click to expand...' ||
        lower == 'spoiler' ||
        text == '上一章' ||
        text == '下一章' ||
        text == '前一章' ||
        text == '后一章' ||
        text == '返回目录' ||
        text == '加入书签' ||
        text == '前のエピソード' ||
        text == '次のエピソード' ||
        text == '前の話' ||
        text == '次の話' ||
        text == '目次へ' ||
        text == '前へ' ||
        text == '次へ' ||
        text == 'この話を通報する';
  }

  /// Extracts `<a href="...">label</a>` links resolved against [baseUri],
  /// supporting double-quoted, single-quoted, and unquoted `href` attributes.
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
      r'''<a\b[^>]*\shref\s*=\s*(?:"([^"]+)"|'([^']+)'|([^\s>"']+))[^>]*>([\s\S]*?)</a>''',
      caseSensitive: false,
    ).allMatches(source)) {
      final rawHref = (m.group(1) ?? m.group(2) ?? m.group(3) ?? '').trim();
      final label = cleanText(m.group(4) ?? '');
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
  /// (e.g. `<em>hello</em>,` -> `hello,`). Uses quote-aware tag matching so
  /// `>` inside attributes (e.g. Parsoid `data-mw`) never leaks.
  static String cleanInlineText(String raw) => normalizeWhitespace(
        decodeEntities(
          raw.replaceAll(_htmlTagRe, ''),
        ),
      );

  static String cleanText(String raw) => normalizeWhitespace(
        decodeEntities(
          raw.replaceAll(_htmlTagRe, ' '),
        ),
      );

  static String normalizeWhitespace(String input) =>
      input.replaceAll(RegExp(r'[\s\u00A0\u3000\uFEFF]+'), ' ').trim();

  static const List<String> _knownTitleSuffixes = [
    'royal road',
    'archive of our own',
    'scribble hub',
    'project gutenberg',
    'standard ebooks',
    'wikisource',
    'baka-tsuki',
    'baka tsuki',
    'novel updates',
    'novelupdates',
    'free web novel',
    'freewebnovel',
    'novelfire',
    'novel fire',
    'wuxiaworld',
    'webnovel',
    'fanfiction',
    'wattpad',
    'quotev',
    'wordpress',
    'just another wordpress site',
    'blogspot',
    'blogger',
    'substack',
    'kakuyomu',
    'カクヨム',
    '小説家になろう',
    'ハーメルン',
    'ノベルアップ',
    'ノベルアップ＋',
    'アルファポリス',
    'エブリスタ',
    'pixiv',
    '小説を読む',
    '起点中文网',
    '晋江文学城',
    '纵横中文网',
    '飞卢小说网',
    '番茄小说',
    '刺猬猫',
    '轻小说文库',
    '笔趣阁',
    '69书吧',
    '六九书吧',
    '飘天文学',
    '铅笔小说',
    '八一中文网',
    '台湾小说网',
    'uu看书',
    '最新章节',
    '免费阅读',
    '全文阅读',
    '在线阅读',
    '无弹窗',
  ];

  static String cleanTitleSuffix(String title, String host) {
    var out = normalizeWhitespace(title);
    final strippedHost = host
        .toLowerCase()
        .replaceFirst(RegExp(r'^(?:www\d*|m|en|jp|ja|zh|tw|cn)\.'), '');
    final hostCore = strippedHost.split('.').first;
    final tailRe = RegExp(
      r'^(.*?)(?:\s+[|\-–—:]\s+|\s*[｜－–—]\s*|_)([^|\-–—:｜－_]+)$',
    );

    // Strip up to 3 trailing site/SEO suffixes (e.g. "Title - 免费阅读 - 笔趣阁").
    for (var i = 0; i < 3; i++) {
      final match = tailRe.firstMatch(out);
      if (match == null) break;
      final prefix = match.group(1)!.trim();
      final tail = match.group(2)!.trim().toLowerCase();
      if (prefix.isEmpty || tail.isEmpty) break;
      final matchesHost = (hostCore.length >= 3 && tail.contains(hostCore)) ||
          (strippedHost.length >= 4 && tail.contains(strippedHost));
      final matchesKnown = _knownTitleSuffixes.any(tail.contains);
      if (matchesHost || matchesKnown) {
        out = prefix;
      } else {
        break;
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
        .replaceAll('&bull;', '•')
        .replaceAll('&copy;', '©')
        .replaceAll('&reg;', '®')
        .replaceAll('&trade;', '™')
        .replaceAll('&times;', '×')
        .replaceAll('&minus;', '−')
        .replaceAll('&plusmn;', '±')
        .replaceAll('&deg;', '°')
        .replaceAll('&sect;', '§')
        .replaceAll('&para;', '¶')
        .replaceAll('&laquo;', '«')
        .replaceAll('&raquo;', '»')
        .replaceAll('&lsaquo;', '‹')
        .replaceAll('&rsaquo;', '›')
        .replaceAll('&iexcl;', '¡')
        .replaceAll('&iquest;', '¿')
        .replaceAll('&prime;', '′')
        .replaceAll('&Prime;', '″')
        .replaceAll('&frac12;', '½')
        .replaceAll('&frac14;', '¼')
        .replaceAll('&frac34;', '¾')
        .replaceAll('&sup2;', '²')
        .replaceAll('&sup3;', '³')
        .replaceAll('&eacute;', 'é')
        .replaceAll('&Eacute;', 'É')
        .replaceAll('&egrave;', 'è')
        .replaceAll('&ecirc;', 'ê')
        .replaceAll('&agrave;', 'à')
        .replaceAll('&aacute;', 'á')
        .replaceAll('&acirc;', 'â')
        .replaceAll('&auml;', 'ä')
        .replaceAll('&ouml;', 'ö')
        .replaceAll('&ocirc;', 'ô')
        .replaceAll('&oacute;', 'ó')
        .replaceAll('&uacute;', 'ú')
        .replaceAll('&uuml;', 'ü')
        .replaceAll('&ugrave;', 'ù')
        .replaceAll('&ccedil;', 'ç')
        .replaceAll('&ntilde;', 'ñ')
        .replaceAll('&szlig;', 'ß')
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
