import 'dart:convert';

import 'package:http/http.dart' as http;

/// One LibriVox public-domain audiobook entry retrieved via the Internet Archive
/// Advanced Search API (`collection:librivoxaudio`).
class FreeAudiobookItem {
  const FreeAudiobookItem({
    required this.identifier,
    required this.title,
    required this.author,
    required this.language,
    required this.runtimeLabel,
    required this.coverUrl,
    required this.pageUrl,
    this.synopsis = '',
  });

  final String identifier;
  final String title;
  final String author;
  final String language;
  final String runtimeLabel;
  final String coverUrl;
  final String pageUrl;
  final String synopsis;
}

/// One Pepper&Carrot CC BY 4.0 comic episode from the official public
/// `episodes.json` index (`https://www.peppercarrot.com/0_sources/episodes.json`).
class FreeComicEpisode {
  const FreeComicEpisode({
    required this.dirName,
    required this.number,
    required this.title,
    required this.totalPages,
    required this.translatedLanguages,
  });

  final String dirName;
  final int number;
  final String title;
  final int totalPages;
  final List<String> translatedLanguages;

  String get _epPadded => number.toString().padLeft(2, '0');

  String coverUrl(String lang, {String res = 'low-res'}) =>
      'https://www.peppercarrot.com/0_sources/$dirName/$res/'
      '${lang}_Pepper-and-Carrot_by-David-Revoy_E$_epPadded.jpg';

  List<String> pageUrls(String lang, {String res = 'low-res'}) => [
        for (var p = 0; p <= totalPages; p++)
          'https://www.peppercarrot.com/0_sources/$dirName/$res/'
              '${lang}_Pepper-and-Carrot_by-David-Revoy_E${_epPadded}P${p.toString().padLeft(2, '0')}.jpg',
      ];

  String episodeUrl(String lang) =>
      'https://www.peppercarrot.com/$lang/webcomic/$dirName.html';
}

/// Official public catalog client for LibriVox (Internet Archive JSON API)
/// and Pepper&Carrot (CC BY 4.0 `episodes.json`).
class FreeCatalogService {
  FreeCatalogService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const Map<String, String> pepperCarrotLanguageLabels = {
    'en': 'English',
    'ca': 'Català',
    'cn': '中文',
    'kw': 'Kernewek',
    'hr': 'Hrvatski',
    'fr': 'Français',
    'de': 'Deutsch',
    'es': 'Español',
    'it': 'Italiano',
    'pt': 'Português',
    'nl': 'Nederlands',
    'ru': 'Русский',
    'ja': '日本語',
    'pl': 'Polski',
    'cs': 'Čeština',
    'uk': 'Українська',
    'ar': 'العربية',
    'eo': 'Esperanto',
    'fi': 'Suomi',
    'sv': 'Svenska',
    'hu': 'Magyar',
    'vi': 'Tiếng Việt',
    'ko': '한국어',
    'id': 'Bahasa Indonesia',
    'fa': 'فارسی',
    'hi': 'हिन्दी',
  };

  static String comicLanguageLabel(String code) =>
      pepperCarrotLanguageLabels[code] ?? code.toUpperCase();

  /// Formats Internet Archive runtime strings like `"01:12:45"` or `"42:10"`
  /// into compact display labels (`"1h 12m"`, `"42m"`).
  static String formatRuntime(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return '';
    final parts = clean.split(':').map(int.tryParse).toList();
    if (parts.any((p) => p == null)) return clean;
    if (parts.length == 3) {
      final h = parts[0]!;
      final m = parts[1]!;
      if (h > 0) return m > 0 ? '${h}h ${m}m' : '${h}h';
      return '${m}m';
    }
    if (parts.length == 2) {
      final m = parts[0]!;
      return m > 0 ? '${m}m' : '${parts[1]!}s';
    }
    return clean;
  }

  static String _firstString(dynamic value) {
    if (value == null) return '';
    if (value is String) return value.trim();
    if (value is List && value.isNotEmpty) return value.first.toString().trim();
    return value.toString().trim();
  }

  /// Queries LibriVox audiobooks sorted by popularity via Internet Archive.
  Future<List<FreeAudiobookItem>> browseLibriVox({
    String query = '',
    String language = 'English',
    int rows = 24,
  }) async {
    final clauses = <String>['collection:librivoxaudio'];
    final cleanLang = language.trim();
    if (cleanLang.isNotEmpty) {
      clauses.add('language:$cleanLang');
    }
    final cleanQuery = query.trim();
    if (cleanQuery.isNotEmpty) {
      final escaped = cleanQuery.replaceAll('"', '');
      clauses.add('(title:("$escaped") OR creator:("$escaped"))');
    }
    final q = clauses.join(' AND ');
    final uri = Uri(
      scheme: 'https',
      host: 'archive.org',
      path: '/advancedsearch.php',
      query: 'q=${Uri.encodeQueryComponent(q)}'
          '&fl[]=identifier&fl[]=title&fl[]=creator&fl[]=description'
          '&fl[]=language&fl[]=runtime&sort[]=downloads+desc'
          '&rows=$rows&output=json',
    );
    final resp = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes, allowMalformed: true))
        as Map<String, dynamic>;
    final responseObj = data['response'] as Map<String, dynamic>? ?? const {};
    final docs = responseObj['docs'] as List<dynamic>? ?? const [];
    final out = <FreeAudiobookItem>[];
    for (final raw in docs) {
      if (raw is! Map<String, dynamic>) continue;
      final id = _firstString(raw['identifier']);
      final title = _firstString(raw['title']);
      if (id.isEmpty || title.isEmpty) continue;
      final author = _firstString(raw['creator']);
      final lang = _firstString(raw['language']);
      final runtime = formatRuntime(_firstString(raw['runtime']));
      final desc = _firstString(raw['description'])
          .replaceAll(RegExp(r'<[^>]+>'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      out.add(
        FreeAudiobookItem(
          identifier: id,
          title: title,
          author: author.isNotEmpty ? author : 'LibriVox Volunteers',
          language: lang.isNotEmpty ? lang : cleanLang,
          runtimeLabel: runtime,
          coverUrl: 'https://archive.org/services/img/$id',
          pageUrl: 'https://archive.org/details/$id',
          synopsis: desc,
        ),
      );
    }
    return out;
  }

  /// Parses `ep39_The-Tavern` into `(number: 39, title: "The Tavern")`.
  static ({int number, String title}) parseEpisodeDir(String dirName) {
    final match = RegExp(r'^ep(\d+)_(.+)$').firstMatch(dirName.trim());
    if (match == null) {
      return (number: 0, title: dirName.replaceAll('-', ' ').trim());
    }
    final numVal = int.tryParse(match.group(1)!) ?? 0;
    final rawTitle = match.group(2)!.replaceAll('-', ' ').trim();
    return (number: numVal, title: rawTitle);
  }

  /// Loads Pepper&Carrot episodes (sorted newest-first) from the official API.
  Future<List<FreeComicEpisode>> fetchPepperCarrotEpisodes() async {
    final uri = Uri.https('www.peppercarrot.com', '/0_sources/episodes.json');
    final resp = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode}');
    }
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes, allowMalformed: true));
    if (decoded is! List) return const [];
    final out = <FreeComicEpisode>[];
    for (final raw in decoded) {
      if (raw is! Map<String, dynamic>) continue;
      final dirName = (raw['name'] as String? ?? '').trim();
      if (dirName.isEmpty) continue;
      final parsed = parseEpisodeDir(dirName);
      final totalPages = (raw['total_pages'] as num?)?.toInt() ?? 0;
      final langs = (raw['translated_languages'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList();
      out.add(
        FreeComicEpisode(
          dirName: dirName,
          number: parsed.number,
          title: parsed.title,
          totalPages: totalPages,
          translatedLanguages: langs,
        ),
      );
    }
    out.sort((a, b) => b.number.compareTo(a.number));
    return out;
  }
}
