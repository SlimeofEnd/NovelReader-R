import 'dart:convert';

import 'package:http/http.dart' as http;

class DictionaryEntry {
  const DictionaryEntry({
    required this.word,
    required this.partOfSpeech,
    required this.definition,
    this.example,
    this.fromNetwork = false,
  });

  final String word;
  final String partOfSpeech;
  final String definition;
  final String? example;
  final bool fromNetwork;
}

/// Offline-first dictionary with optional Free Dictionary API lookup adapter.
class DictionaryService {
  DictionaryService({this._client});

  final http.Client? _client;

  static const Map<String, DictionaryEntry> _offlineLexicon = {
    'astrolabe': DictionaryEntry(
      word: 'astrolabe',
      partOfSpeech: 'noun',
      definition:
          'An ancient astronomical instrument used to measure altitude and predict star positions.',
      example: 'She tilted the brass astrolabe toward the northern horizon.',
    ),
    'lantern': DictionaryEntry(
      word: 'lantern',
      partOfSpeech: 'noun',
      definition: 'A portable lamp with a transparent case protecting its light.',
      example: 'A steady lantern burned above the harbor gate.',
    ),
    'ephemeral': DictionaryEntry(
      word: 'ephemeral',
      partOfSpeech: 'adjective',
      definition: 'Lasting for a very short time; fleeting.',
      example: 'Morning mist over the valley was ephemeral.',
    ),
    'chronicle': DictionaryEntry(
      word: 'chronicle',
      partOfSpeech: 'noun',
      definition: 'A factual written account of events in order of occurrence.',
      example: 'The old chronicle named three forgotten kingdoms.',
    ),
    'cartographer': DictionaryEntry(
      word: 'cartographer',
      partOfSpeech: 'noun',
      definition: 'A person who draws or produces maps.',
      example: 'The cartographer inked every reef along the strait.',
    ),
    'meridian': DictionaryEntry(
      word: 'meridian',
      partOfSpeech: 'noun',
      definition:
          'A circle of constant longitude passing through a place on Earth.',
      example: 'They set sail along the eastern meridian.',
    ),
    'cairn': DictionaryEntry(
      word: 'cairn',
      partOfSpeech: 'noun',
      definition: 'A mound of rough stones built as a landmark or trail marker.',
      example: 'A snow-dusted cairn marked the mountain pass.',
    ),
    'vermilion': DictionaryEntry(
      word: 'vermilion',
      partOfSpeech: 'noun / adjective',
      definition: 'A brilliant red pigment or color leaning toward orange.',
      example: 'The seal was stamped in vermilion wax.',
    ),
    'barometer': DictionaryEntry(
      word: 'barometer',
      partOfSpeech: 'noun',
      definition:
          'An instrument measuring atmospheric pressure to forecast weather.',
      example: 'A falling barometer warned of the coming squall.',
    ),
    'cadence': DictionaryEntry(
      word: 'cadence',
      partOfSpeech: 'noun',
      definition: 'A rhythmic modulation or rise and fall of a voice or sound.',
      example: 'Her calm cadence steadied the entire room.',
    ),
    'sanctuary': DictionaryEntry(
      word: 'sanctuary',
      partOfSpeech: 'noun',
      definition: 'A place of refuge, quiet shelter, or safety.',
      example: 'The cliffside archive served as a sanctuary from the storm.',
    ),
    'almanac': DictionaryEntry(
      word: 'almanac',
      partOfSpeech: 'noun',
      definition:
          'An annual handbook containing tides, calendars, and astronomical data.',
      example: 'He tucked the tattered almanac inside his satchel.',
    ),
  };

  static String normalizeWord(String raw) =>
      raw.toLowerCase().replaceAll(RegExp(r'[^a-zA-Z\-]'), '').trim();

  DictionaryEntry? lookupOffline(String raw) {
    final word = normalizeWord(raw);
    if (word.isEmpty) return null;
    if (_offlineLexicon.containsKey(word)) return _offlineLexicon[word];
    // Simple stem fallback.
    for (final suffix in const ['s', 'es', 'ed', 'ing']) {
      if (word.length > suffix.length + 2 && word.endsWith(suffix)) {
        final stem = word.substring(0, word.length - suffix.length);
        if (_offlineLexicon.containsKey(stem)) return _offlineLexicon[stem];
      }
    }
    return null;
  }

  Future<DictionaryEntry> lookup(String raw, {bool allowNetwork = false}) async {
    final word = normalizeWord(raw);
    final offline = lookupOffline(word);
    if (offline != null) return offline;

    if (allowNetwork && word.isNotEmpty) {
      final client = _client ?? http.Client();
      try {
        final uri = Uri.parse(
          'https://api.dictionaryapi.dev/api/v2/entries/en/${Uri.encodeComponent(word)}',
        );
        final res = await client.get(uri);
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          if (data is List && data.isNotEmpty) {
            final meanings = data.first['meanings'] as List<dynamic>?;
            final firstMeaning =
                meanings != null && meanings.isNotEmpty ? meanings.first : null;
            final defs = firstMeaning?['definitions'] as List<dynamic>?;
            final firstDef = defs != null && defs.isNotEmpty ? defs.first : null;
            final defText = firstDef?['definition'] as String?;
            if (defText != null && defText.isNotEmpty) {
              return DictionaryEntry(
                word: word,
                partOfSpeech: firstMeaning?['partOfSpeech'] as String? ?? 'word',
                definition: defText,
                example: firstDef?['example'] as String?,
                fromNetwork: true,
              );
            }
          }
        }
      } catch (_) {
        // Fall through to offline fallback notice.
      }
    }

    return DictionaryEntry(
      word: word.isEmpty ? raw.trim() : word,
      partOfSpeech: 'note',
      definition:
          'Not found in the built-in offline starter lexicon. Enable online lookup or save it as a custom flashcard definition.',
    );
  }
}
