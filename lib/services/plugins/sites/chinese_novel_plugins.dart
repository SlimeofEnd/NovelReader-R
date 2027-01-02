import '../source_plugin.dart';

/// Modular clean-room plugin definitions for Chinese (`zh`) web-novel portals
/// shown in the user's reference screenshots.
///
/// Commercial platforms (`qidian.com`, `read.qq.com`, `wap.faloo.com`) are
/// strictly marked for publicly accessible free chapters only; paid or VIP
/// chapters and anti-bot challenges are never bypassed.
class ChineseNovelPlugins {
  ChineseNovelPlugins._();

  static const DeclarativeHtmlProfile _zhNovelProfile = DeclarativeHtmlProfile(
    titlePatterns: [
      r'''<h1[^>]+class=["'][^"']*(?:book-name|booktitle|novel-title|title)[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*\bbookname\b[^"']*["'][^>]*>''',
      r'''<h1[^>]*>''',
    ],
    authorPatterns: [
      r'''<span[^>]+class=["'][^"']*(?:author|writer|book-author)[^"']*["'][^>]*>''',
      r'''<a[^>]+class=["'][^"']*(?:author|writer|book-author)[^"']*["'][^>]*>''',
      r'''<p[^>]+class=["'][^"']*(?:author|writer)[^"']*["'][^>]*>''',
    ],
    synopsisPatterns: [
      r'''<div[^>]+id=["'](?:intro|synopsis|bookintro)["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*(?:intro|book-intro|jianjie|synopsis|summary|description)[^"']*["'][^>]*>''',
    ],
    coverPatterns: [
      r'''<div[^>]+id=["'](?:fmimg|bookimg)["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*(?:book-img|imgbox|cover|pic|novel-cover)[^"']*["'][^>]*>''',
    ],
    tocContainerPatterns: [
      r'''<div[^>]+id=["'](?:list|chapterlist|catalog|dir)["'][^>]*>''',
      r'''<ul[^>]+class=["'][^"']*(?:chapter-list|chapters|list-chapter|catalog|dir|mulu)[^"']*["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*(?:chapter-list|chapters|list-chapter|catalog|dir|mulu|book_list|listmain)[^"']*["'][^>]*>''',
      r'''<dl\b[^>]*>''',
    ],
    chapterBodyPatterns: [
      r'''<div[^>]+id=["'](?:chaptercontent|content|BookText|htmlContent|article|txt|chapterText)["'][^>]*>''',
      r'''<div[^>]+class=["'][^"']*(?:txtnav|read-content|chapter-content|chaptercontent|content-body|bookcontent|article-content|showtxt|txt)[^"']*["'][^>]*>''',
      r'''<article\b[^>]*>''',
    ],
    stripNoiseClasses: [
      'adsbygoogle',
      'txtinfo',
      'bottem',
      'bottem1',
      'bottem2',
      'page_chapter',
      'readinline',
      'content_tip',
      'chapter-nav',
      'ad-slot',
    ],
  );

  static DeclarativeHtmlPlugin _zh({
    required String id,
    required String name,
    required String domain,
    int color = 0xFF334E68,
    String? letter,
    String? baseUrl,
    String? searchUrlTemplate,
    String? description,
    String? note,
  }) =>
      DeclarativeHtmlPlugin(
        metadata: SourcePluginMetadata(
          id: id,
          name: name,
          domains: [domain],
          baseUrl: baseUrl ?? 'https://$domain',
          language: 'zh',
          family: SourcePluginFamily.novelCms,
          badgeColorValue: color,
          iconLetter: letter,
          description: description ?? 'Chinese web novel portal plugin.',
          searchUrlTemplate: searchUrlTemplate,
          statusNote: note,
        ),
        profile: _zhNovelProfile,
      );

  static final List<SourcePlugin> all = [
    _zh(
      id: '69shuba',
      name: '69書吧',
      domain: '69shuba.com',
      color: 0xFF2B5B84,
      letter: '69',
      note: 'Often serves GBK encoding or Cloudflare checks; open in the in-app browser if text appears garbled or gated.',
    ),
    _zh(
      id: '8book',
      name: '無限小說 (8book)',
      domain: '8book.com',
      color: 0xFF4A3F5C,
      letter: '8',
      note: 'Open in the in-app browser if served with legacy Big5/GBK encoding or JS rendering.',
    ),
    _zh(
      id: 'biquge-tw',
      name: '笔趣阁',
      domain: 'biquge.tw',
      color: 0xFF2D5A4B,
      letter: '笔',
      searchUrlTemplate: 'https://biquge.tw/search.php?q={query}',
    ),
    _zh(
      id: 'dmxs',
      name: '耽美小说网 dmxs',
      domain: 'dmxs.org',
      color: 0xFF8E4A62,
      letter: '耽',
      note: 'Open in the in-app browser if served with legacy GBK encoding.',
    ),
    _zh(
      id: 'hetushu',
      name: '和图书 Hetushu',
      domain: 'hetushu.com',
      color: 0xFF5D4632,
      letter: '和',
      note: 'Uses client-side paragraph ordering on some pages; open in the in-app browser if needed.',
    ),
    _zh(
      id: 'ixdzs-hk',
      name: '愛下電子書',
      domain: 'ixdzs.hk',
      color: 0xFF1F5D7A,
      letter: '愛',
      note: 'Open in the in-app browser if served with legacy Big5/GBK encoding or JS rendering.',
    ),
    _zh(
      id: 'jpxs123',
      name: '精品小说 jpxs123',
      domain: 'jpxs123.com',
      color: 0xFF6B4226,
      letter: '精',
      note: 'Often serves GBK encoding; open in the in-app browser if text appears garbled.',
    ),
    _zh(
      id: 'lcoptech',
      name: 'lcoptech.cc',
      domain: 'lcoptech.cc',
      color: 0xFF3E4C59,
      letter: 'L',
    ),
    _zh(
      id: 'wfxs-tw',
      name: '微風小說網',
      domain: 'm.wfxs.tw',
      color: 0xFF2C6E73,
      letter: '微',
    ),
    _zh(
      id: 'novelia-cc',
      name: '轻小说机翻机器人 (Novelia)',
      domain: 'n.novelia.cc',
      color: 0xFF3B4D61,
      letter: 'N',
      description: 'Light novel translation web app plugin.',
      note: 'Client-rendered SPA; open in the in-app browser if direct fetch is empty.',
    ),
    _zh(
      id: 'qidian',
      name: '起点中文网 (Qidian)',
      domain: 'qidian.com',
      color: 0xFFA63D2F,
      letter: '起',
      searchUrlTemplate: 'https://www.qidian.com/so/{query}.html',
      description: 'Commercial Chinese web fiction platform (public free chapters only).',
      note: 'Public free chapters only; paid VIP chapters are never bypassed.',
    ),
    _zh(
      id: 'read-qq',
      name: 'QQ阅读女生网',
      domain: 'read.qq.com',
      color: 0xFFB85D79,
      letter: 'Q',
      description: 'Commercial Chinese reading portal (public free chapters only).',
      note: 'Public free chapters only; paid chapters are never bypassed.',
    ),
    _zh(
      id: 'shu-tw',
      name: 'TW看書網',
      domain: 'shu.tw',
      color: 0xFF1F3A5F,
      letter: '看',
      note: 'Open in the in-app browser if served with legacy Big5/GBK encoding or JS rendering.',
    ),
    _zh(
      id: 'shuhaoxs',
      name: '书耗小说网',
      domain: 'shuhaoxs.com',
      color: 0xFF4F5D2F,
      letter: '耗',
    ),
    _zh(
      id: 'spudnovel',
      name: '土豆小说网 (SpudNovel)',
      domain: 'spudnovel.com',
      color: 0xFF8C5327,
      letter: '豆',
    ),
    _zh(
      id: 'twkan',
      name: '台灣小說網',
      domain: 'twkan.com',
      color: 0xFF28536B,
      letter: '台',
      note: 'Open in the in-app browser if served with legacy Big5/GBK encoding or JS rendering.',
    ),
    _zh(
      id: 'faloo',
      name: 'Faloo 飞卢小说',
      domain: 'wap.faloo.com',
      color: 0xFF563473,
      letter: '飞',
      description: 'Commercial Chinese web fiction platform (public free chapters only).',
      note: 'Public free chapters only; paid VIP chapters are never bypassed.',
    ),
    _zh(
      id: 'wenku8',
      name: '轻小说文库 wenku8',
      domain: 'wenku8.net',
      color: 0xFF345E99,
      letter: '文',
      description: 'Chinese light novel archive plugin.',
      note: 'Often serves GBK encoding or Cloudflare checks; open in the in-app browser if text appears garbled or gated.',
    ),
    _zh(
      id: 'zhenhunxiaoshuo',
      name: '镇魂小说网',
      domain: 'zhenhunxiaoshuo.com',
      color: 0xFF4C2A69,
      letter: '镇',
      searchUrlTemplate: 'https://www.zhenhunxiaoshuo.com/?s={query}',
    ),
  ];
}
