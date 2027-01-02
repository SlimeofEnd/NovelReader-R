import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../services/html_utils.dart';

/// Whether the current platform supports `webview_flutter` (Android & iOS).
bool get supportsEmbeddedWebView =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Invisible 1×1 WebView host used as a fallback chapter loader on Android/iOS
/// when direct `http.get` fails (e.g., JS-rendered SPAs, session cookies, or
/// browser TLS checks). Never solves or bypasses CAPTCHAs or login gates.
class WebViewHtmlLoader extends StatefulWidget {
  const WebViewHtmlLoader({
    super.key,
    required this.url,
    required this.onHtmlReady,
    required this.onError,
    this.hasContent,
    this.timeout = const Duration(seconds: 20),
  });

  final String url;
  final void Function(String url, String html) onHtmlReady;
  final void Function(String message) onError;
  final bool Function(String url, String html)? hasContent;
  final Duration timeout;

  @override
  State<WebViewHtmlLoader> createState() => _WebViewHtmlLoaderState();
}

class _WebViewHtmlLoaderState extends State<WebViewHtmlLoader> {
  WebViewController? _ctrl;
  Timer? _timeoutTimer;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    if (!supportsEmbeddedWebView) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_completed && mounted) {
          _completed = true;
          widget.onError('Embedded WebView is only available on Android and iOS.');
        }
      });
      return;
    }
    _startLoad();
  }

  @override
  void didUpdateWidget(covariant WebViewHtmlLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _timeoutTimer?.cancel();
      _completed = false;
      _loadUrl(widget.url);
    }
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    super.dispose();
  }

  void _startLoad() {
    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(HtmlUtils.defaultHeaders['User-Agent'])
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (url) => unawaited(_attemptExtract(url)),
          onWebResourceError: (err) {
            if (err.isForMainFrame == true && !_completed && mounted) {
              _completed = true;
              _timeoutTimer?.cancel();
              widget.onError('WebView failed to load page: ${err.description}');
            }
          },
        ),
      );
    _ctrl = ctrl;
    _loadUrl(widget.url);
  }

  void _loadUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      _completed = true;
      widget.onError('Invalid chapter URL.');
      return;
    }
    _timeoutTimer?.cancel();
    _timeoutTimer = Timer(widget.timeout, () {
      if (!_completed && mounted) {
        _completed = true;
        widget.onError('Timed out waiting for chapter page to render.');
      }
    });
    unawaited(_ctrl?.loadRequest(uri));
  }

  Future<void> _attemptExtract(String finishedUrl) async {
    if (_completed || !mounted || _ctrl == null) return;
    // Retry briefly for JS-rendered chapter bodies (e.g., SPAs / hydration).
    for (var attempt = 0; attempt < 5; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(const Duration(milliseconds: 900));
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 450));
      }
      if (_completed || !mounted || _ctrl == null) return;
      try {
        final raw = await _ctrl!.runJavaScriptReturningResult(
          '''(function(){
            return JSON.stringify({
              url: window.location.href,
              textLen: document.body ? (document.body.innerText || '').trim().length : 0,
              html: document.documentElement ? document.documentElement.outerHTML : ''
            });
          })();''',
        );
        dynamic decoded = jsonDecode(raw.toString());
        if (decoded is String) decoded = jsonDecode(decoded);
        if (decoded is! Map<String, dynamic>) continue;
        final textLen = (decoded['textLen'] as num?)?.toInt() ?? 0;
        final html = decoded['html'] as String? ?? '';
        final url = (decoded['url'] as String? ?? finishedUrl).trim();
        if (HtmlUtils.looksLikeChallengePage(200, html)) {
          if (attempt == 4) {
            _completed = true;
            _timeoutTimer?.cancel();
            widget.onError(
              'This site showed a challenge/verification page. Open it in the in-app browser to view manually.',
            );
          }
          continue;
        }
        final ready = widget.hasContent != null
            ? widget.hasContent!(url, html)
            : textLen >= 180;
        if (ready || attempt == 4) {
          _completed = true;
          _timeoutTimer?.cancel();
          widget.onHtmlReady(url, html);
          return;
        }
      } catch (_) {
        if (attempt == 4 && !_completed && mounted) {
          _completed = true;
          _timeoutTimer?.cancel();
          widget.onError('Could not read rendered chapter HTML from WebView.');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!supportsEmbeddedWebView || _ctrl == null) {
      return const SizedBox.shrink();
    }
    return Positioned(
      left: -2,
      top: -2,
      width: 1,
      height: 1,
      child: IgnorePointer(
        child: Opacity(
          opacity: 0.01,
          child: WebViewWidget(controller: _ctrl!),
        ),
      ),
    );
  }
}
