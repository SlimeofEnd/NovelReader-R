import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../models/novel.dart';
import '../../services/ad_tracker_blocker.dart';
import '../../services/html_utils.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/book_cover.dart';
import '../widgets/webview_html_loader.dart';
import 'reader_screen.dart';

class _CatalogNovelItem {
  const _CatalogNovelItem({
    required this.slug,
    required this.title,
    required this.author,
    required this.genre,
    required this.rating,
    required this.chapterCount,
    required this.synopsis,
    required this.coverColor,
    required this.chapterSamples,
  });

  final String slug;
  final String title;
  final String author;
  final String genre;
  final double rating;
  final int chapterCount;
  final String synopsis;
  final int coverColor;
  final List<(String title, List<String> paragraphs)> chapterSamples;

  Novel toNovel({required String sourceName, required String url}) {
    final now = DateTime.now();
    final id = 'browser-$slug-${now.microsecondsSinceEpoch}';
    return Novel(
      id: id,
      title: title,
      author: author,
      synopsis: synopsis,
      sourceKind: SourceKind.webNovel,
      sourceFormat: 'WEB',
      sourceUrl: url,
      sourceName: sourceName,
      coverColorValue: coverColor,
      tags: [genre, 'Web Novel'],
      status: ReadingStatus.planToRead,
      addedAt: now,
      chapters: [
        for (var i = 0; i < chapterSamples.length; i++)
          Chapter(
            id: '$id-ch-$i',
            index: i,
            title: chapterSamples[i].$1,
            paragraphs: chapterSamples[i].$2,
            sourceUrl: '$url/ch-${i + 1}',
            isDownloaded: true,
            updatedAt: now,
          ),
      ],
    );
  }
}

class _ParsedLink {
  const _ParsedLink({required this.label, required this.url});
  final String label;
  final String url;
}

class _BrowserPageState {
  const _BrowserPageState({
    required this.url,
    required this.title,
    this.isCatalogMode = false,
    this.selectedCatalogItem,
    this.detectedNovel,
    this.paragraphs = const [],
    this.links = const [],
    this.rawHtml,
    this.errorMessage,
  });

  final String url;
  final String title;
  final bool isCatalogMode;
  final _CatalogNovelItem? selectedCatalogItem;
  final Novel? detectedNovel;
  final List<String> paragraphs;
  final List<_ParsedLink> links;
  final String? rawHtml;
  final String? errorMessage;
}

/// Clean-room cross-platform in-app browser matching the reference Discover →
/// Browser → "Add Novel" selection flow (works across Android, iOS, Windows,
/// Linux, and Web with zero platform-breaking WebView plugins).
class InAppBrowserScreen extends StatefulWidget {
  const InAppBrowserScreen({
    super.key,
    required this.controller,
    required this.initialUrl,
    this.sourceName,
    this.saveToNovelId,
    this.saveToChapterIndex,
  });

  final AppController controller;
  final String initialUrl;
  final String? sourceName;
  final String? saveToNovelId;
  final int? saveToChapterIndex;

  @override
  State<InAppBrowserScreen> createState() => _InAppBrowserScreenState();
}

class _InAppBrowserScreenState extends State<InAppBrowserScreen> {
  static const _sampleCatalog = <_CatalogNovelItem>[
    _CatalogNovelItem(
      slug: 'clockwork-meridian',
      title: 'The Clockwork Meridian',
      author: 'S. Halvorsen',
      genre: 'Fantasy',
      rating: 4.7,
      chapterCount: 3,
      coverColor: 0xFF2B4C59,
      synopsis:
          'When a watchmaker inherits an uncharted astrolabe, every brass gear begins pointing toward cities erased from the harbor maps.',
      chapterSamples: [
        (
          'Chapter 1: The Brass Compass',
          [
            'Rain traced silver seams down the workshop glass as Lina lifted the astrolabe from its cedar box.',
            '"It does not point north," her apprentice whispered, leaning closer to the workbench lamp.',
            'Three delicate rings revolved softly by themselves, pausing only when the harbor bell struck seven.',
          ],
        ),
        (
          'Chapter 2: Salt & Gears',
          [
            'At low tide the old seawall revealed steps cut deeper than any modern pier.',
            'Lina matched the inscription on the stone arch against the coordinates hidden under the compass plate.',
          ],
        ),
        (
          'Chapter 3: Lantern Gate',
          [
            'Beyond the fog barrier floated a quiet terrace lit by amber oil lamps and humming brass turbines.',
          ],
        ),
      ],
    ),
    _CatalogNovelItem(
      slug: 'letters-from-saltmarsh',
      title: 'Letters from Saltmarsh',
      author: 'E. Takahashi',
      genre: 'Mystery',
      rating: 4.6,
      chapterCount: 2,
      coverColor: 0xFF5A3D4C,
      synopsis:
          'Every autumn a sealed letter arrives at a coastal post office dated twenty years ahead—signed by the village archivist.',
      chapterSamples: [
        (
          'Chapter 1: Unstamped Envelope',
          [
            'The morning ferry carried only cedar crates, two fishermen, and a single ivory envelope resting on the mail desk.',
            'Inside, the neat handwriting described a storm scheduled for the coming Tuesday.',
          ],
        ),
        (
          'Chapter 2: Archive Shelf Four',
          [
            'Checking the bound weather ledgers confirmed one impossible detail: the exact same gust pattern happened twice.',
          ],
        ),
      ],
    ),
    _CatalogNovelItem(
      slug: 'orchard-of-glass',
      title: 'Orchard of Glass',
      author: 'M. Haddad',
      genre: 'Slice of Life',
      rating: 4.8,
      chapterCount: 2,
      coverColor: 0xFF3E5C45,
      synopsis:
          'Inside a quiet hilltop conservatory, a retired botanist teaches travelers how to coax warmth from winter-blooming citrus trees.',
      chapterSamples: [
        (
          'Chapter 1: Morning Steam',
          [
            'Steam drifted along the cast-iron pipes before sunrise, misting the panes in soft gold.',
            '"Prune carefully," the caretaker said, handing over a pair of worn shears.',
          ],
        ),
        (
          'Chapter 2: Bitter Orange Tea',
          [
            'By afternoon the rain settled into a gentle patter, and everyone gathered around the long cedar table.',
          ],
        ),
      ],
    ),
    _CatalogNovelItem(
      slug: 'tidewater-almanac',
      title: 'Tidewater Almanac',
      author: 'N. Patel',
      genre: 'Sci-Fi',
      rating: 4.5,
      chapterCount: 2,
      coverColor: 0xFF3A445D,
      synopsis:
          'Oceanographers aboard a floating research buoy decode acoustic tides carrying fragments of an abandoned weather satellite log.',
      chapterSamples: [
        (
          'Chapter 1: Buoy Twelve',
          [
            'The hydrophone spiked twice before midnight, clean as a struck tuning fork beneath forty fathoms.',
            '"Check the archive filter," Maya called from the galley hatch.',
          ],
        ),
        (
          'Chapter 2: Mirror Drift',
          [
            'On the radar screen, the drift lines converged around an island absent from every satellite survey.',
          ],
        ),
      ],
    ),
  ];

  late final TextEditingController _urlCtrl;
  late final FocusNode _urlFocus;
  bool _editingUrl = false;
  final List<_BrowserPageState> _history = [];
  int _historyIndex = -1;
  bool _loading = false;
  int _webProgress = 0;
  bool _showingWebView = false;
  bool _canWebBack = false;
  bool _canWebForward = false;
  String _liveWebUrl = '';
  bool _savingChapter = false;
  WebViewController? _webViewCtrl;
  int _blockedCount = 0;
  final Set<String> _blockedHosts = <String>{};

  bool get _isShieldUp =>
      widget.controller.settings.isShieldUpForHost(_currentUrl);

  void _recordBlocked(String rawHost) {
    final host = AdTrackerBlocker.normalizeHost(rawHost);
    if (host.isEmpty || !mounted) return;
    setState(() {
      _blockedCount++;
      _blockedHosts.add(host);
    });
  }

  void _toggleShield() {
    final host = AdTrackerBlocker.normalizeHost(_currentUrl);
    final nowUp = widget.controller.toggleShieldForHost(_currentUrl);
    if (!mounted) return;
    setState(() {
      if (nowUp) {
        _blockedCount = 0;
        _blockedHosts.clear();
      }
    });
    _showBrowserSnackBar(
      host.isEmpty
          ? (nowUp ? 'Shields UP · blocking ads & trackers' : 'Shields DOWN')
          : (nowUp
              ? 'Shields UP for $host'
              : 'Shields DOWN for $host'),
    );
    if (_showingWebView && _webViewCtrl != null) {
      unawaited(_webViewCtrl!.reload());
    } else if (!(_currentPage?.isCatalogMode ?? false)) {
      unawaited(_navigate(_currentUrl));
    }
  }

  void _showShieldSheet(ReaderThemePalette palette) {
    final host = AdTrackerBlocker.normalizeHost(_currentUrl);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ListenableBuilder(
        listenable: widget.controller,
        builder: (ctx, _) {
          final isUp = widget.controller.settings.isShieldUpForHost(_currentUrl);
          final globalOn = widget.controller.settings.adBlockEnabled;
          final shieldColor = isUp ? const Color(0xFFD4A36A) : palette.mutedText;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: palette.mutedText.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Icon(
                        isUp ? Icons.shield_rounded : Icons.shield_outlined,
                        size: 32,
                        color: shieldColor,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isUp ? 'Shields are UP' : 'Shields are DOWN',
                              style: TextStyle(
                                fontFamily: 'serif',
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                                color: palette.text,
                              ),
                            ),
                            Text(
                              host.isEmpty ? 'All web sources' : host,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: palette.mutedText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: isUp,
                        activeThumbColor: const Color(0xFFD4A36A),
                        onChanged: (_) {
                          Navigator.pop(ctx);
                          _toggleShield();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$_blockedCount',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: shieldColor,
                          ),
                        ),
                        Text(
                          'Ads & trackers blocked on this session',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: palette.mutedText,
                          ),
                        ),
                        if (_blockedHosts.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: _blockedHosts
                                .take(8)
                                .map(
                                  (h) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.surface,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: palette.border),
                                    ),
                                    child: Text(
                                      h,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: palette.mutedText,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Block ads & trackers globally'),
                    subtitle: Text(
                      'Golden shield = UP, hollow shield = DOWN',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.mutedText,
                      ),
                    ),
                    value: globalOn,
                    activeThumbColor: const Color(0xFFD4A36A),
                    onChanged: (v) {
                      widget.controller.updateSettings(
                        widget.controller.settings.copyWith(adBlockEnabled: v),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  bool get _isSavingChapter =>
      widget.saveToNovelId != null && widget.saveToChapterIndex != null;

  static bool get _supportsEmbeddedWebView => supportsEmbeddedWebView;

  String get _currentUrl => _showingWebView && _liveWebUrl.isNotEmpty
      ? _liveWebUrl
      : (_historyIndex >= 0 ? _history[_historyIndex].url : widget.initialUrl);

  _BrowserPageState? get _currentPage =>
      _historyIndex >= 0 ? _history[_historyIndex] : null;

  String get _resolvedSourceName {
    final explicit = widget.sourceName?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final uri = Uri.tryParse(_currentUrl);
    if (uri != null && uri.host.isNotEmpty) return uri.host;
    return 'Web Source';
  }

  @override
  void initState() {
    super.initState();
    final start = widget.initialUrl.trim().isEmpty
        ? 'demo://signal-horizon'
        : widget.initialUrl.trim();
    _urlCtrl = TextEditingController(text: start);
    _liveWebUrl = start;
    _urlFocus = FocusNode()
      ..addListener(() {
        if (!_urlFocus.hasFocus && _editingUrl && mounted) {
          setState(() => _editingUrl = false);
        }
      });
    unawaited(_navigate(start));
  }

  @override
  void dispose() {
    _urlFocus.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _injectShieldScript(String url) async {
    final ctrl = _webViewCtrl;
    if (ctrl == null) return;
    if (!widget.controller.settings.isShieldUpForHost(url)) return;
    final uri = Uri.tryParse(url);
    try {
      await ctrl.runJavaScript(AdTrackerBlocker.cosmeticAndInterceptorScript(uri));
    } catch (_) {
      // Ignore if page has not initialized a JS context yet.
    }
  }

  WebViewController _ensureWebViewController() {
    final existing = _webViewCtrl;
    if (existing != null) return existing;
    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(HtmlUtils.defaultHeaders['User-Agent'])
      ..addJavaScriptChannel(
        'NovelReaderShield',
        onMessageReceived: (msg) {
          _recordBlocked(msg.message);
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (req) {
            final pageUri = Uri.tryParse(_liveWebUrl);
            final targetUri = Uri.tryParse(req.url);
            if (targetUri != null &&
                widget.controller.settings.isShieldUpForHost(_liveWebUrl) &&
                AdTrackerBlocker.shouldBlockRequest(
                  targetUri,
                  pageUri: pageUri,
                )) {
              _recordBlocked(targetUri.host);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onProgress: (progress) {
            if (!mounted) return;
            setState(() {
              _webProgress = progress;
              _loading = progress < 100;
            });
          },
          onPageStarted: (url) {
            if (!mounted) return;
            final prevHost = AdTrackerBlocker.normalizeHost(_liveWebUrl);
            final nextHost = AdTrackerBlocker.normalizeHost(url);
            setState(() {
              _loading = true;
              _liveWebUrl = url;
              if (!_editingUrl) _urlCtrl.text = url;
              if (prevHost != nextHost) {
                _blockedCount = 0;
                _blockedHosts.clear();
              }
            });
            unawaited(_injectShieldScript(url));
          },
          onUrlChange: (change) {
            final url = change.url;
            if (url == null || !mounted) return;
            setState(() {
              _liveWebUrl = url;
              if (!_editingUrl) _urlCtrl.text = url;
            });
          },
          onPageFinished: (url) async {
            if (!mounted) return;
            unawaited(_injectShieldScript(url));
            final canBack = await _webViewCtrl?.canGoBack() ?? false;
            final canFwd = await _webViewCtrl?.canGoForward() ?? false;
            if (!mounted) return;
            setState(() {
              _loading = false;
              _webProgress = 100;
              _liveWebUrl = url;
              if (!_editingUrl) _urlCtrl.text = url;
              _canWebBack = canBack;
              _canWebForward = canFwd;
            });
            await _inspectCurrentWebViewDom();
          },
        ),
      );
    _webViewCtrl = ctrl;
    return ctrl;
  }

  Future<({String url, String html})?> _captureWebViewHtml() async {
    final ctrl = _webViewCtrl;
    if (ctrl == null || !_showingWebView) return null;
    try {
      final raw = await ctrl.runJavaScriptReturningResult(
        '''(function(){
          return JSON.stringify({
            url: window.location.href,
            title: document.title || '',
            html: document.documentElement ? document.documentElement.outerHTML : ''
          });
        })();''',
      );
      if (raw is! String && raw.toString().isEmpty) return null;
      final payloadStr = raw.toString();
      // Android WebView returns a JSON-encoded string literal; decode twice if needed.
      dynamic decoded = jsonDecode(payloadStr);
      if (decoded is String) decoded = jsonDecode(decoded);
      if (decoded is! Map<String, dynamic>) return null;
      final urlStr = (decoded['url'] as String? ?? _liveWebUrl).trim();
      final html = decoded['html'] as String? ?? '';
      if (html.isEmpty) return null;
      return (url: urlStr, html: html);
    } catch (_) {
      return null;
    }
  }

  /// Reads the live rendered DOM from the embedded WebView and feeds it into
  /// our shared [WebNovelImporter.parseHtmlEntry] extractor so JS-rendered
  /// pages, search results, and multi-chapter TOCs are detected accurately.
  Future<Novel?> _inspectCurrentWebViewDom() async {
    final snap = await _captureWebViewHtml();
    if (snap == null) return null;
    final uri = Uri.tryParse(snap.url);
    if (uri == null) return null;

    final parsed = _parseHtmlPage(snap.html, uri);
    if (!mounted) return parsed.detectedNovel;
    setState(() {
      _liveWebUrl = snap.url;
      if (!_editingUrl) _urlCtrl.text = snap.url;
      _pushPage(parsed);
    });
    return parsed.detectedNovel;
  }

  Future<void> _saveCurrentPageAsChapter() async {
    final novelId = widget.saveToNovelId;
    final chIdx = widget.saveToChapterIndex;
    if (novelId == null || chIdx == null || _savingChapter) return;
    setState(() => _savingChapter = true);
    try {
      var targetUrl = _currentUrl;
      String? html;
      if (_showingWebView) {
        final snap = await _captureWebViewHtml();
        if (snap != null) {
          targetUrl = snap.url;
          html = snap.html;
        }
      } else {
        html = _currentPage?.rawHtml;
      }

      if ((html == null || html.isEmpty) &&
          (targetUrl.startsWith('http://') ||
              targetUrl.startsWith('https://'))) {
        final uri = Uri.tryParse(targetUrl);
        if (uri != null) {
          final resp = await http
              .get(uri, headers: HtmlUtils.defaultHeaders)
              .timeout(const Duration(seconds: 12));
          html = HtmlUtils.decodeResponseBody(resp);
        }
      }

      if (!mounted) return;
      if (html == null || html.isEmpty) {
        _showBrowserSnackBar(
          'Page content is still loading. Wait for the chapter text, then tap Save chapter.',
        );
        return;
      }
      if (HtmlUtils.looksLikeChallengePage(200, html)) {
        _showBrowserSnackBar(
          'This page is still showing a verification check. Wait until the chapter text is visible, then try again.',
        );
        return;
      }
      final saved = widget.controller.saveRenderedChapterHtml(
        novelId,
        chIdx,
        html,
        sourceUrl: targetUrl,
      );
      if (saved == null || saved.paragraphs.isEmpty) {
        _showBrowserSnackBar(
          'Could not find chapter prose on this page. Navigate to the chapter text first.',
        );
        return;
      }
      final nav = Navigator.of(context);
      _showBrowserSnackBar(
        'Saved ${saved.wordCount} words to Ch. ${chIdx + 1}.',
      );
      nav.pop(true);
    } catch (_) {
      if (mounted) {
        _showBrowserSnackBar(
          'Could not extract chapter text from this page.',
        );
      }
    } finally {
      if (mounted) setState(() => _savingChapter = false);
    }
  }

  Future<void> _openExternally(String rawUrl) async {
    final normalized =
        rawUrl.contains('://') ? rawUrl.trim() : 'https://${rawUrl.trim()}';
    final uri = Uri.tryParse(normalized);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) _showBrowserSnackBar('Could not launch external browser.');
    }
  }

  void _showBrowserSnackBar(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 84),
          content: Text(message),
          action: action,
        ),
      );
  }

  void _pushPage(_BrowserPageState page) {
    if (_historyIndex < _history.length - 1) {
      _history.removeRange(_historyIndex + 1, _history.length);
    }
    _history.add(page);
    _historyIndex = _history.length - 1;
    if (!_editingUrl) _urlCtrl.text = page.url;
  }

  void _goBack() {
    if (_showingWebView && _canWebBack) {
      unawaited(_webViewCtrl?.goBack());
      return;
    }
    if (_historyIndex <= 0) return;
    setState(() {
      _historyIndex--;
      _urlCtrl.text = _history[_historyIndex].url;
    });
  }

  void _goForward() {
    if (_showingWebView && _canWebForward) {
      unawaited(_webViewCtrl?.goForward());
      return;
    }
    if (_historyIndex >= _history.length - 1) return;
    setState(() {
      _historyIndex++;
      _urlCtrl.text = _history[_historyIndex].url;
    });
  }

  void _openCatalogHome(String url) {
    setState(() {
      _showingWebView = false;
      _loading = false;
      _pushPage(
        _BrowserPageState(
          url: url,
          title: _resolvedSourceName,
          isCatalogMode: true,
        ),
      );
    });
  }

  void _openCatalogNovel(_CatalogNovelItem item) {
    final base = _currentUrl.split('#').first;
    final novelUrl = '$base#novel/${item.slug}';
    setState(() {
      _pushPage(
        _BrowserPageState(
          url: novelUrl,
          title: item.title,
          isCatalogMode: true,
          selectedCatalogItem: item,
        ),
      );
    });
  }

  Future<void> _navigate(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return;

    // Match offline catalog URLs (including demo:// feeds) directly.
    if (trimmed.startsWith('demo://')) {
      _openCatalogHome(trimmed);
      return;
    }

    final normalized =
        trimmed.startsWith('http://') || trimmed.startsWith('https://')
            ? trimmed
            : 'https://$trimmed';
    final uri = Uri.tryParse(normalized);
    if (uri == null || uri.host.isEmpty) {
      setState(() {
        _showingWebView = false;
        _pushPage(
          _BrowserPageState(
            url: trimmed,
            title: 'Invalid URL',
            errorMessage:
                'Enter a valid website address (e.g., https://www.gutenberg.org or demo://catalog).',
          ),
        );
      });
      return;
    }

    // Use the real embedded Chromium/WebKit WebView on Android & iOS.
    if (_supportsEmbeddedWebView) {
      final ctrl = _ensureWebViewController();
      setState(() {
        _showingWebView = true;
        _loading = true;
        _webProgress = 10;
        _liveWebUrl = normalized;
        _urlCtrl.text = normalized;
      });
      await ctrl.loadRequest(uri);
      return;
    }

    // Fallback live HTTP preview for Windows / Linux / Web.
    setState(() {
      _showingWebView = false;
      _loading = true;
      _urlCtrl.text = normalized;
    });

    try {
      final resp = await http
          .get(
            uri,
            headers: HtmlUtils.defaultHeaders,
          )
          .timeout(const Duration(seconds: 12));
      if (!mounted) return;
      final body = HtmlUtils.decodeResponseBody(resp);
      if (HtmlUtils.looksLikeChallengePage(resp.statusCode, body)) {
        setState(() {
          _loading = false;
          _pushPage(
            _BrowserPageState(
              url: normalized,
              title: uri.host,
              errorMessage:
                  '${uri.host} returned a bot-protection / challenge page (HTTP ${resp.statusCode}). '
                  'NovelReader-R never bypasses anti-bot gates. Try another public source or import an EPUB/TXT copy.',
            ),
          );
        });
        return;
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        setState(() {
          _loading = false;
          _pushPage(
            _BrowserPageState(
              url: normalized,
              title: uri.host,
              errorMessage:
                  'This site returned HTTP ${resp.statusCode}. Only publicly accessible pages can be previewed in-app.',
            ),
          );
        });
        return;
      }

      final parsed = _parseHtmlPage(body, uri);
      setState(() {
        _loading = false;
        _pushPage(parsed);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _pushPage(
          _BrowserPageState(
            url: normalized,
            title: uri.host,
            errorMessage:
                'Direct fetch was blocked (common on Web due to CORS or offline mode). Use the Android/Desktop app for direct public HTML fetching, preview the demo catalog below, or paste a novel link into Add Novel.',
          ),
        );
      });
    }
  }

  _BrowserPageState _parseHtmlPage(String html, Uri baseUri) {
    final shieldUp =
        widget.controller.settings.isShieldUpForHost(baseUri.toString());
    final cleanHtml =
        shieldUp ? AdTrackerBlocker.stripAdElementsFromHtml(html) : html;
    final importRes =
        widget.controller.webImporter.parseHtmlEntry(cleanHtml, baseUri);
    final detected = importRes.novel;
    final rawLinks = HtmlUtils.extractLinks(cleanHtml, baseUri);

    // Prioritize chapter/story links ahead of general navigation links.
    final novelLinks = <_ParsedLink>[];
    final otherLinks = <_ParsedLink>[];
    final chapterRe = RegExp(
      r'/(?:chapter|chap|ch|episode|ep|fiction|works|read|story|book)[/\-_]?\d*',
      caseSensitive: false,
    );
    final labelRe = RegExp(
      r'\b(?:chapter|chap|ch|episode|ep|part|prologue|epilogue)\b',
      caseSensitive: false,
    );
    for (final l in rawLinks) {
      if (l.label.length < 3) continue;
      if (shieldUp) {
        final linkUri = Uri.tryParse(l.url);
        if (linkUri != null &&
            AdTrackerBlocker.shouldBlockRequest(linkUri, pageUri: baseUri)) {
          _recordBlocked(linkUri.host);
          continue;
        }
      }
      final item = _ParsedLink(label: l.label, url: l.url);
      if (chapterRe.hasMatch(l.url) || labelRe.hasMatch(l.label)) {
        novelLinks.add(item);
      } else {
        otherLinks.add(item);
      }
    }
    final links = [...novelLinks, ...otherLinks].take(40).toList();

    final firstChapterParas =
        detected.chapters.isNotEmpty ? detected.chapters.first.paragraphs : const <String>[];
    final paragraphs = firstChapterParas.isNotEmpty
        ? firstChapterParas.take(18).toList()
        : HtmlUtils.extractReadableParagraphs(cleanHtml, minLength: 24)
            .take(16)
            .toList();

    return _BrowserPageState(
      url: baseUri.toString(),
      title: detected.displayTitle.isEmpty ? baseUri.host : detected.displayTitle,
      detectedNovel: detected,
      paragraphs: paragraphs,
      links: links,
      rawHtml: cleanHtml,
    );
  }

  void _showAddNovelSheet(ReaderThemePalette palette) {
    final page = _currentPage;
    final sheetUrlCtrl = TextEditingController(text: _currentUrl);
    _CatalogNovelItem? detectedCatalog = page?.selectedCatalogItem;
    Novel? detectedRemote = page?.detectedNovel;
    bool busy = false;
    bool fetchingPreview = false;
    String? errMsg;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final darkOnAccent = palette.accent.computeLuminance() > 0.35
              ? const Color(0xFF1A1510)
              : Colors.white;
          final displayTitle = detectedCatalog?.title ??
              detectedRemote?.displayTitle ??
              (page?.title ?? _resolvedSourceName);
          final displayAuthor = detectedCatalog?.author ??
              detectedRemote?.sourceName ??
              _resolvedSourceName;
          final chapterCount = detectedCatalog?.chapterCount ??
              detectedRemote?.chapters.length ??
              0;
          final chapterLabel = detectedCatalog != null
              ? '${detectedCatalog!.chapterCount} chapters'
              : (detectedRemote != null
                  ? (chapterCount >= 2
                      ? '$chapterCount chapters'
                      : (detectedRemote!.chapters.isNotEmpty &&
                              detectedRemote!.chapters.first.paragraphs.isNotEmpty
                          ? '1 chapter (${detectedRemote!.chapters.first.wordCount} words)'
                          : '1 chapter (web import)'))
                  : 'Tap Go to inspect chapters');
          final previewNovel = detectedCatalog?.toNovel(
                sourceName: _resolvedSourceName,
                url: sheetUrlCtrl.text.trim(),
              ) ??
              detectedRemote ??
              Novel(
                id: 'preview',
                title: displayTitle,
                author: displayAuthor,
                synopsis: '',
                chapters: const [],
                sourceKind: SourceKind.webNovel,
                sourceFormat: 'WEB',
                coverColorValue: 0xFF334E68,
                addedAt: DateTime.now(),
              );

          Future<void> addCurrent() async {
            setSheetState(() {
              busy = true;
              errMsg = null;
            });
            try {
              final Novel added;
              if (detectedCatalog != null) {
                added = widget.controller.addImportedNovel(
                  detectedCatalog!.toNovel(
                    sourceName: _resolvedSourceName,
                    url: sheetUrlCtrl.text.trim(),
                  ),
                );
              } else if (detectedRemote != null &&
                  detectedRemote!.sourceUrl == sheetUrlCtrl.text.trim()) {
                added = widget.controller.addImportedNovel(detectedRemote!);
              } else {
                final res = await widget.controller
                    .importWebNovelUrl(sheetUrlCtrl.text.trim());
                added = res.novel;
              }
              if (!mounted) return;
              if (ctx.mounted) Navigator.pop(ctx);
              _showBrowserSnackBar(
                'Added "${added.displayTitle}" (${added.chapters.length} ch) to Library.',
                action: SnackBarAction(
                  label: 'Open',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ReaderScreen(
                        controller: widget.controller,
                        novelId: added.id,
                      ),
                    ),
                  ),
                ),
              );
            } catch (e) {
              setSheetState(() {
                busy = false;
                errMsg = e.toString();
              });
            }
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(
                  top: BorderSide(color: palette.border),
                  left: BorderSide(color: palette.border),
                  right: BorderSide(color: palette.border),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Add Novel',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: sheetUrlCtrl,
                            style: TextStyle(color: palette.text, fontSize: 13.5),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: true,
                              fillColor: palette.surfaceElevated,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: palette.border),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: palette.accent),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () async {
                            final data = await Clipboard.getData('text/plain');
                            if (data?.text != null &&
                                data!.text!.trim().isNotEmpty) {
                              setSheetState(
                                () => sheetUrlCtrl.text = data.text!.trim(),
                              );
                            }
                          },
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette.surfaceElevated,
                              border: Border.all(color: palette.border),
                            ),
                            child: Icon(Icons.paste_rounded,
                                size: 18, color: palette.text),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accent,
                            foregroundColor: darkOnAccent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: fetchingPreview
                              ? null
                              : () async {
                                  final typed = sheetUrlCtrl.text.trim();
                                  if (typed.isEmpty) return;
                                  final match = _sampleCatalog.where(
                                    (n) => typed.contains(n.slug),
                                  );
                                  if (match.isNotEmpty) {
                                    setSheetState(() {
                                      detectedCatalog = match.first;
                                      detectedRemote = null;
                                      errMsg = null;
                                    });
                                    return;
                                  }
                                  setSheetState(() {
                                    fetchingPreview = true;
                                    errMsg = null;
                                  });
                                  try {
                                    final res = await widget.controller.webImporter
                                        .importFromUrl(typed);
                                    if (!ctx.mounted) return;
                                    setSheetState(() {
                                      fetchingPreview = false;
                                      detectedCatalog = null;
                                      detectedRemote = res.novel;
                                      sheetUrlCtrl.text =
                                          res.novel.sourceUrl ?? typed;
                                    });
                                  } catch (e) {
                                    if (!ctx.mounted) return;
                                    setSheetState(() {
                                      fetchingPreview = false;
                                      errMsg = e.toString();
                                    });
                                  }
                                },
                          child: fetchingPreview
                              ? SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: darkOnAccent,
                                  ),
                                )
                              : const Text(
                                  'Go',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        BookCover(
                          novel: previewNovel,
                          width: 64,
                          height: 92,
                          showBadge: false,
                          showProgress: false,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: palette.text,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                detectedRemote?.sourceName ?? _resolvedSourceName,
                                style: TextStyle(
                                  color: palette.mutedText,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                chapterLabel,
                                style: TextStyle(
                                  color: palette.mutedText,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (errMsg != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errMsg!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.accent,
                          foregroundColor: darkOnAccent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: busy ? null : addCurrent,
                        icon: busy
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: darkOnAccent,
                                ),
                              )
                            : const Icon(Icons.library_add_rounded, size: 19),
                        label: Text(
                          busy ? 'Adding...' : 'Add to Library',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCatalogBody(ReaderThemePalette palette) {
    final selected = _currentPage?.selectedCatalogItem;
    if (selected != null) {
      return _buildCatalogNovelDetail(selected, palette);
    }

    final hero = _sampleCatalog.first;
    final rest = _sampleCatalog.sublist(1);
    final darkOnAccent = palette.accent.computeLuminance() > 0.35
        ? const Color(0xFF1A1510)
        : Colors.white;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
      children: [
        // Source banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              colors: [
                palette.accent.withValues(alpha: 0.22),
                palette.surfaceElevated,
              ],
            ),
            border: Border.all(color: palette.accent.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _resolvedSourceName.toUpperCase(),
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  letterSpacing: 1.8,
                  color: palette.accent,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Browse & pick books to add to your library',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 21,
                  color: palette.text,
                  height: 1.18,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Offline interactive catalog preview — tap any title to inspect chapters and add it to Library.',
                style: TextStyle(color: palette.mutedText, fontSize: 12.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Featured Fiction',
          style: TextStyle(
            fontFamily: 'serif',
            fontSize: 19,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
        ),
        const SizedBox(height: 10),
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openCatalogNovel(hero),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BookCover(
                  novel: hero.toNovel(
                    sourceName: _resolvedSourceName,
                    url: _currentUrl,
                  ),
                  width: 82,
                  height: 118,
                  showBadge: false,
                  showProgress: false,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hero.title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: palette.text,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${hero.genre} · ★ ${hero.rating.toStringAsFixed(1)} · ${hero.chapterCount} ch',
                        style: TextStyle(
                          color: palette.accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        hero.synopsis,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.mutedText,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'More on this site',
          style: TextStyle(
            fontFamily: 'serif',
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
        ),
        const SizedBox(height: 10),
        for (final item in rest) ...[
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _openCatalogNovel(item),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                children: [
                  BookCover(
                    novel: item.toNovel(
                      sourceName: _resolvedSourceName,
                      url: _currentUrl,
                    ),
                    width: 48,
                    height: 68,
                    showBadge: false,
                    showProgress: false,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: palette.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.author} · ${item.genre} · ${item.chapterCount} ch',
                          style: TextStyle(
                            color: palette.mutedText,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent.withValues(alpha: 0.16),
                      foregroundColor:
                          palette.isDark ? palette.accent : darkOnAccent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                    ),
                    onPressed: () {
                      _openCatalogNovel(item);
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => _showAddNovelSheet(palette),
                      );
                    },
                    child: const Text('Add'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildCatalogNovelDetail(
    _CatalogNovelItem item,
    ReaderThemePalette palette,
  ) {
    final previewNovel = item.toNovel(
      sourceName: _resolvedSourceName,
      url: _currentUrl,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(
              novel: previewNovel,
              width: 100,
              height: 146,
              showBadge: false,
              showProgress: false,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.author,
                    style: TextStyle(color: palette.mutedText, fontSize: 13.5),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Chip(
                        label: Text(item.genre, style: const TextStyle(fontSize: 11.5)),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        label: Text(
                          '★ ${item.rating.toStringAsFixed(1)}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          'SYNOPSIS',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 11,
            letterSpacing: 1.5,
            color: palette.mutedText,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          item.synopsis,
          style: TextStyle(color: palette.text, fontSize: 14.5, height: 1.5),
        ),
        const SizedBox(height: 20),
        Text(
          'CHAPTERS (${item.chapterCount})',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 11,
            letterSpacing: 1.5,
            color: palette.mutedText,
          ),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < item.chapterSamples.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: [
                Text(
                  '${i + 1}',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: palette.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.chapterSamples[i].$1,
                    style: TextStyle(color: palette.text, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildLiveBody(ReaderThemePalette palette) {
    final page = _currentPage;
    if (page == null) return const SizedBox.shrink();

    if (page.errorMessage != null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 110),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.public_off_rounded, color: palette.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        page.title,
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 20,
                          color: palette.text,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  page.errorMessage!,
                  style: TextStyle(
                    color: palette.mutedText,
                    fontSize: 13.5,
                    height: 1.48,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: () => unawaited(_openExternally(page.url)),
                      icon: const Icon(Icons.open_in_browser_rounded, size: 17),
                      label: const Text('Open in browser'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openCatalogHome(page.url),
                      icon: const Icon(Icons.auto_stories_rounded, size: 17),
                      label: const Text('Browse demo catalog'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: page.url));
                        _showBrowserSnackBar('Copied URL to clipboard.');
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Copy URL'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _showAddNovelSheet(palette),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Add Novel sheet'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        Text(
          page.title,
          style: TextStyle(
            fontFamily: 'serif',
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          page.url,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 11.5,
            color: palette.mutedText,
          ),
        ),
        if (page.paragraphs.isNotEmpty) ...[
          const SizedBox(height: 16),
          for (final p in page.paragraphs) ...[
            Text(
              p,
              style: TextStyle(
                color: palette.text,
                fontSize: 14.5,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
        if (page.links.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'LINKS ON THIS PAGE (${page.links.length})',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              letterSpacing: 1.4,
              color: palette.mutedText,
            ),
          ),
          const SizedBox(height: 8),
          for (final link in page.links)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => unawaited(_navigate(link.url)),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.link_rounded, size: 17, color: palette.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        link.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: palette.text, fontSize: 13.5),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        size: 18, color: palette.mutedText),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final palette = ReaderThemePalette.resolve(
          widget.controller.settings,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );
        final page = _currentPage;
        final liveDetected = page?.detectedNovel;
        final currentUri = Uri.tryParse(_currentUrl);
        final isSingleWorkPage = liveDetected != null &&
            liveDetected.chapters.length == 1 &&
            liveDetected.chapters.first.paragraphs.isNotEmpty &&
            currentUri != null &&
            RegExp(r'/works/\d+').hasMatch(currentUri.path);
        final hasLiveEntry = liveDetected != null &&
            (liveDetected.chapters.length >= 2 || isSingleWorkPage);
        final isNovelDetail = page?.selectedCatalogItem != null || hasLiveEntry;
        final isShieldUp = _isShieldUp;
        final isFav = widget.controller.isSourceFavoritedUrl(_currentUrl);
        final darkOnAccent = palette.accent.computeLuminance() > 0.35
            ? const Color(0xFF1A1510)
            : Colors.white;

        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    // Top Browser Pill Address Bar matching omhcf6.jpg
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                      child: Row(
                        children: [
                          InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              ScaffoldMessenger.of(context).hideCurrentSnackBar();
                              Navigator.of(context).pop();
                            },
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: palette.surface,
                                border: Border.all(color: palette.border),
                              ),
                              child: Icon(Icons.close_rounded,
                                  size: 20, color: palette.text),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              height: 42,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: palette.surface,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: palette.border),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.lock_outline_rounded,
                                    size: 16,
                                    color: palette.mutedText,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: _editingUrl
                                        ? TextField(
                                            controller: _urlCtrl,
                                            focusNode: _urlFocus,
                                            autofocus: true,
                                            textInputAction: TextInputAction.go,
                                            onSubmitted: (v) {
                                              setState(() => _editingUrl = false);
                                              unawaited(_navigate(v));
                                            },
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              color: palette.text,
                                            ),
                                            decoration: const InputDecoration(
                                              border: InputBorder.none,
                                              isDense: true,
                                              contentPadding: EdgeInsets.zero,
                                              hintText: 'Enter site URL...',
                                            ),
                                          )
                                        : GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: () {
                                              setState(() => _editingUrl = true);
                                              WidgetsBinding.instance
                                                  .addPostFrameCallback((_) {
                                                if (mounted) {
                                                  _urlFocus.requestFocus();
                                                  _urlCtrl.selection =
                                                      TextSelection(
                                                    baseOffset: 0,
                                                    extentOffset:
                                                        _urlCtrl.text.length,
                                                  );
                                                }
                                              });
                                            },
                                            child: Text(
                                              _urlCtrl.text.isEmpty
                                                  ? 'Enter site URL...'
                                                  : _urlCtrl.text,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                color: _urlCtrl.text.isEmpty
                                                    ? palette.mutedText
                                                    : palette.text,
                                              ),
                                            ),
                                          ),
                                  ),
                                  const SizedBox(width: 6),
                                  Tooltip(
                                    message: isShieldUp
                                        ? 'Shields UP · tap to turn off'
                                        : 'Shields DOWN · tap to turn on',
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: _toggleShield,
                                      onLongPress: () =>
                                          _showShieldSheet(palette),
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Icon(
                                          isShieldUp
                                              ? Icons.shield_rounded
                                              : Icons.shield_outlined,
                                          size: 18,
                                          color: isShieldUp
                                              ? const Color(0xFFD4A36A)
                                              : palette.mutedText,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: () {
                                      if (_showingWebView && _webViewCtrl != null) {
                                        unawaited(_webViewCtrl!.reload());
                                      } else {
                                        unawaited(_navigate(_urlCtrl.text));
                                      }
                                    },
                                    child: Icon(
                                      Icons.refresh_rounded,
                                      size: 19,
                                      color: palette.text,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          PopupMenuButton<String>(
                            tooltip: 'Browser actions',
                            onSelected: (v) async {
                              if (v == 'copy') {
                                Clipboard.setData(
                                    ClipboardData(text: _currentUrl));
                                _showBrowserSnackBar('Copied URL to clipboard.');
                              } else if (v == 'shields') {
                                _showShieldSheet(palette);
                              } else if (v == 'add') {
                                if (_showingWebView) {
                                  await _inspectCurrentWebViewDom();
                                }
                                if (!mounted) return;
                                _showAddNovelSheet(palette);
                              } else if (v == 'external') {
                                await _openExternally(_currentUrl);
                              } else if (v == 'catalog') {
                                _openCatalogHome(_currentUrl);
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'shields',
                                child: Text(
                                  isShieldUp
                                      ? 'Shields UP ($_blockedCount blocked)'
                                      : 'Shields DOWN · manage',
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'add',
                                child: Text('Add Novel sheet'),
                              ),
                              const PopupMenuItem(
                                value: 'external',
                                child: Text('Open in system browser'),
                              ),
                              const PopupMenuItem(
                                value: 'catalog',
                                child: Text('Preview demo catalog'),
                              ),
                              const PopupMenuItem(
                                value: 'copy',
                                child: Text('Copy URL'),
                              ),
                            ],
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: palette.surface,
                                border: Border.all(color: palette.border),
                              ),
                              child: Icon(
                                Icons.ios_share_rounded,
                                size: 19,
                                color: palette.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_loading)
                      LinearProgressIndicator(
                        minHeight: 2,
                        value: _showingWebView && _webProgress > 0 && _webProgress < 100
                            ? _webProgress / 100.0
                            : null,
                        backgroundColor: palette.border,
                        valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
                      ),
                    Expanded(
                      child: _showingWebView && _webViewCtrl != null
                          ? Padding(
                              padding: const EdgeInsets.only(bottom: 84),
                              child: WebViewWidget(controller: _webViewCtrl!),
                            )
                          : (_loading && page == null
                              ? const Center(child: CircularProgressIndicator())
                              : (page?.isCatalogMode == true
                                  ? _buildCatalogBody(palette)
                                  : _buildLiveBody(palette))),
                    ),
                  ],
                ),
                // Bottom Floating Navigation & Primary Action Bar matching omhcf6.jpg
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(color: palette.border),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Back',
                              onPressed: (_showingWebView
                                      ? _canWebBack
                                      : _historyIndex > 0)
                                  ? _goBack
                                  : null,
                              icon: Icon(
                                Icons.chevron_left_rounded,
                                color: (_showingWebView
                                        ? _canWebBack
                                        : _historyIndex > 0)
                                    ? palette.text
                                    : palette.mutedText.withValues(alpha: 0.38),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Forward',
                              onPressed: (_showingWebView
                                      ? _canWebForward
                                      : _historyIndex < _history.length - 1)
                                  ? _goForward
                                  : null,
                              icon: Icon(
                                Icons.chevron_right_rounded,
                                color: (_showingWebView
                                        ? _canWebForward
                                        : _historyIndex < _history.length - 1)
                                    ? palette.text
                                    : palette.mutedText.withValues(alpha: 0.38),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accent,
                            foregroundColor: darkOnAccent,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(28),
                            ),
                            elevation: 6,
                          ),
                          onPressed: _isSavingChapter
                              ? (_savingChapter
                                  ? null
                                  : () => unawaited(_saveCurrentPageAsChapter()))
                              : () async {
                                  if (isNovelDetail) {
                                    if (_showingWebView) {
                                      await _inspectCurrentWebViewDom();
                                    }
                                    if (!mounted) return;
                                    _showAddNovelSheet(palette);
                                  } else {
                                    final added = widget.controller
                                        .toggleOrAddFavoriteSource(
                                      url: _currentUrl,
                                      name: _resolvedSourceName,
                                    );
                                    _showBrowserSnackBar(
                                      added
                                          ? 'Added $_resolvedSourceName to Top picks.'
                                          : 'Removed $_resolvedSourceName from Top picks.',
                                    );
                                  }
                                },
                          icon: _isSavingChapter && _savingChapter
                              ? SizedBox(
                                  width: 17,
                                  height: 17,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: darkOnAccent,
                                  ),
                                )
                              : Icon(
                                  _isSavingChapter
                                      ? Icons.save_alt_rounded
                                      : (isNovelDetail
                                          ? Icons.library_add_rounded
                                          : (isFav
                                              ? Icons.star_rounded
                                              : Icons.star_outline_rounded)),
                                  size: 19,
                                ),
                          label: Text(
                            _isSavingChapter
                                ? (_savingChapter ? 'Saving...' : 'Save chapter')
                                : (isNovelDetail
                                    ? 'Add to Library'
                                    : (isFav
                                        ? 'Favorited source'
                                        : 'Add to favorite source')),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
