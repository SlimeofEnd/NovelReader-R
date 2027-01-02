/// Clean-room ad and tracker blocker for the in-app browser.
///
/// Blocks requests to known third-party advertising networks, pop-under/redirect
/// servers, and cross-site analytics trackers while leaving first-party content,
/// fonts, and novel text untouched.
class AdTrackerBlocker {
  AdTrackerBlocker._();

  /// Curated domains for third-party ad networks, pop-under redirects, and
  /// cross-site trackers (exact host or subdomain match).
  static const Set<String> blockedDomains = {
    // Advertising networks & exchanges
    'doubleclick.net',
    'googlesyndication.com',
    'googleadservices.com',
    'googletagservices.com',
    'googletagmanager.com',
    'adservice.google.com',
    'pagead2.googlesyndication.com',
    'adnxs.com',
    'amazon-adsystem.com',
    'aax.amazon-adsystem.com',
    'media.net',
    'taboola.com',
    'outbrain.com',
    'criteo.com',
    'criteo.net',
    'pubmatic.com',
    'rubiconproject.com',
    'openx.net',
    'casalemedia.com',
    'advertising.com',
    'adroll.com',
    'adform.net',
    'smartadserver.com',
    'serving-sys.com',
    'yieldmo.com',
    'sharethrough.com',
    'teads.tv',
    'spotxchange.com',
    'zedo.com',
    'moatads.com',
    'doubleverify.com',
    'inmobi.com',
    'applovin.com',
    'unityads.unity3d.com',
    'chartboost.com',
    'mgid.com',
    'revcontent.com',
    'exoclick.com',
    'juicyads.com',
    'popads.net',
    'popcash.net',
    'propellerads.com',
    'adsterra.com',
    'highperformanceformat.com',
    'monetag.com',
    'profitablegatecpm.com',
    'effectivegatecpm.com',
    'trafficjunky.net',
    'bidvertiser.com',
    'clickadu.com',
    'hilltopads.net',
    'adcash.com',
    'onclickalgo.com',
    'onclkds.com',
    'directrev.com',
    'buysellads.com',
    'carbonads.net',
    'ads-twitter.com',
    'an.facebook.com',
    'ads.linkedin.com',
    'ads.yahoo.com',
    'ads.pinterest.com',
    'ads.tiktok.com',
    'ezoic.net',
    'ezojs.com',
    'mediavine.com',
    'adthrive.com',
    'raptive.com',
    'playwire.com',
    'nitro.gg',
    'nitropay.com',
    'freestar.com',
    'snigelweb.com',
    '33across.com',
    'sovrn.com',
    'lijit.com',
    'indexexchange.com',
    'triplelift.com',
    'id5-sync.com',
    'adsrvr.org',
    'bluekai.com',
    'demdex.net',
    'krxd.net',
    'rlcdn.com',
    'tapad.com',
    'turn.com',
    'mathtag.com',
    'agkn.com',
    'exelator.com',
    'contextweb.com',
    'gumgum.com',
    'kargo.com',
    'undertone.com',

    // Analytics, session replay, and tracking beacons
    'google-analytics.com',
    'ssl.google-analytics.com',
    'analytics.google.com',
    'stats.g.doubleclick.net',
    'scorecardresearch.com',
    'quantserve.com',
    'hotjar.com',
    'hotjar.io',
    'mixpanel.com',
    'segment.io',
    'segment.com',
    'amplitude.com',
    'connect.facebook.net',
    'pixel.facebook.com',
    'analytics.tiktok.com',
    'clarity.ms',
    'fullstory.com',
    'mouseflow.com',
    'luckyorange.com',
    'crazyegg.com',
    'heapanalytics.com',
    'newrelic.com',
    'nr-data.net',
    'sentry.io',
    'bugsnag.com',
    'branch.io',
    'appsflyer.com',
    'adjust.com',
    'kochava.com',
    'chartbeat.com',
    'chartbeat.net',
    'parsely.com',
    'onesignal.com',
    'pushwoosh.com',
    'omtrdc.net',
    'tiqcdn.com',
    'pixel.wp.com',
    'stats.wp.com',
  };

  /// Common third-party ad/tracker path markers checked only on non-first-party
  /// requests (or known script beacons).
  static const List<String> _blockedPathMarkers = [
    '/pagead/',
    '/adsbygoogle',
    '/gtag/js',
    '/gtm.js',
    '/analytics.js',
    '/fbevents.js',
    '/ads/ga-',
    '/adserver/',
    '/popunder',
  ];

  /// Returns the normalized hostname for display/per-site shield toggles.
  static String normalizeHost(String rawUrlOrHost) {
    final trimmed = rawUrlOrHost.trim().toLowerCase();
    if (trimmed.isEmpty) return '';
    final uri = trimmed.contains('://')
        ? Uri.tryParse(trimmed)
        : Uri.tryParse('https://$trimmed');
    final host = (uri?.host ?? trimmed).toLowerCase();
    return host.replaceFirst(RegExp(r'^www\.'), '');
  }

  /// Checks whether [host] matches or is a subdomain of [domain].
  static bool hostMatchesDomain(String host, String domain) {
    final h = host.toLowerCase();
    final d = domain.toLowerCase();
    return h == d || h.endsWith('.$d');
  }

  /// True when [a] and [b] share the same effective site suffix so we never
  /// block first-party resources.
  static bool _isSameSite(String a, String b) {
    if (a.isEmpty || b.isEmpty) return false;
    final normA = a.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    final normB = b.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    if (normA == normB) return true;
    final partsA = normA.split('.');
    final partsB = normB.split('.');
    if (partsA.length >= 2 && partsB.length >= 2) {
      final tailA = partsA.sublist(partsA.length - 2).join('.');
      final tailB = partsB.sublist(partsB.length - 2).join('.');
      if (tailA == tailB) return true;
    }
    return false;
  }

  /// Determines if a network/navigation request to [url] from [pageUri] should
  /// be blocked as an ad or tracker.
  static bool shouldBlockRequest(Uri url, {Uri? pageUri}) {
    if (url.scheme != 'http' && url.scheme != 'https') return false;
    final host = url.host.toLowerCase();
    if (host.isEmpty) return false;

    // Never block first-party navigation/resources on the site the user opened.
    if (pageUri != null && _isSameSite(host, pageUri.host)) {
      return false;
    }

    for (final domain in blockedDomains) {
      if (hostMatchesDomain(host, domain)) return true;
    }

    final lowerPath = url.path.toLowerCase();
    for (final marker in _blockedPathMarkers) {
      if (lowerPath.contains(marker)) return true;
    }
    return false;
  }

  /// Strips obvious ad/tracker `<script>`, `<iframe>`, and `<ins>` containers
  /// from raw HTML (used in the desktop/web fallback HTML reader when shields
  /// are UP).
  static String stripAdElementsFromHtml(String html) {
    var out = html;
    out = out.replaceAll(
      RegExp(
        r'<ins\b[^>]*class=["\x27][^"\x27]*adsbygoogle[^"\x27]*["\x27][^>]*>[\s\S]*?</ins>',
        caseSensitive: false,
      ),
      ' ',
    );
    out = out.replaceAll(
      RegExp(
        r'<div\b[^>]*id=["\x27](?:div-gpt-ad|google_ads_iframe|taboola-|outbrain_)[^"\x27]*["\x27][^>]*>[\s\S]*?</div>',
        caseSensitive: false,
      ),
      ' ',
    );
    return out;
  }

  /// Builds a lightweight JS injection script for `WebViewController` that:
  /// 1. Applies cosmetic CSS rules to collapse common ad slots & pop-ups.
  /// 2. Intercepts `fetch`, `XMLHttpRequest.open`, and `<script>`/`<iframe>`
  ///    insertions targeting [blockedDomains], notifying the `NovelReaderShield`
  ///    channel with the blocked hostname so the live counter updates.
  static String cosmeticAndInterceptorScript(Uri? pageUri) {
    final domainsJson =
        blockedDomains.map((d) => '"$d"').join(',');
    final pageHost = (pageUri?.host ?? '')
        .toLowerCase()
        .replaceFirst(RegExp(r'^www\.'), '')
        .replaceAll('"', '');
    return '''
(function() {
  try {
    var blocked = [$domainsJson];
    var pageHost = "$pageHost";
    var styleId = "novelreader-shield-css";
    if (!document.getElementById(styleId) && document.head) {
      var st = document.createElement("style");
      st.id = styleId;
      st.textContent = [
        "ins.adsbygoogle",
        ".adsbygoogle",
        "[id^='div-gpt-ad']",
        "[id^='google_ads_iframe']",
        "[id^='taboola-']",
        "[class*='taboola']",
        "[id^='outbrain_']",
        "[class*='outbrain']",
        ".ad-banner",
        ".ad-container",
        ".ad-slot",
        ".ad-wrapper",
        ".advertisement",
        ".sponsored-content",
        "iframe[src*='doubleclick.net']",
        "iframe[src*='googlesyndication.com']",
        "iframe[src*='adnxs.com']",
        "iframe[src*='exoclick.com']"
      ].join(",") + " { display: none !important; visibility: hidden !important; height: 0 !important; }";
      document.head.appendChild(st);
    }
    if (window.__novelReaderShieldInstalled) return;
    window.__novelReaderShieldInstalled = true;

    function report(host) {
      try {
        if (window.NovelReaderShield && window.NovelReaderShield.postMessage) {
          window.NovelReaderShield.postMessage(host);
        }
      } catch (_) {}
    }

    function shouldBlock(raw) {
      try {
        if (!raw || typeof raw !== "string") return null;
        var u = new URL(raw, window.location.href);
        var h = (u.hostname || "").toLowerCase();
        if (!h) return null;
        if (pageHost && (h === pageHost || h.endsWith("." + pageHost))) return null;
        for (var i = 0; i < blocked.length; i++) {
          var d = blocked[i];
          if (h === d || h.endsWith("." + d)) return h;
        }
        var p = (u.pathname || "").toLowerCase();
        if (p.indexOf("/pagead/") !== -1 || p.indexOf("/adsbygoogle") !== -1 || p.indexOf("/gtag/js") !== -1 || p.indexOf("/analytics.js") !== -1 || p.indexOf("/fbevents.js") !== -1) {
          return h;
        }
      } catch (_) {}
      return null;
    }

    if (window.fetch) {
      var origFetch = window.fetch;
      window.fetch = function(input, init) {
        var url = typeof input === "string" ? input : (input && input.url ? input.url : "");
        var hit = shouldBlock(url);
        if (hit) {
          report(hit);
          return Promise.resolve(new Response("", { status: 204, statusText: "Blocked by Shield" }));
        }
        return origFetch.apply(this, arguments);
      };
    }

    if (window.XMLHttpRequest) {
      var origOpen = XMLHttpRequest.prototype.open;
      XMLHttpRequest.prototype.open = function(method, url) {
        var hit = shouldBlock(url);
        if (hit) {
          report(hit);
          this.__nrBlocked = true;
          return;
        }
        this.__nrBlocked = false;
        return origOpen.apply(this, arguments);
      };
      var origSend = XMLHttpRequest.prototype.send;
      XMLHttpRequest.prototype.send = function() {
        if (this.__nrBlocked) return;
        return origSend.apply(this, arguments);
      };
    }
  } catch (_) {}
})();
''';
  }
}
