/// Clean adapter interfaces & capability metadata for extended formats and sync
/// documented in ArcReader's public specification (roadmap phases beyond Core MVP).
enum AdapterCapabilityState {
  ready('Available'),
  adapterSpec('Adapter Interface Ready'),
  planned('Roadmap');

  const AdapterCapabilityState(this.label);
  final String label;
}

class AdapterDescriptor {
  const AdapterDescriptor({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.state,
  });

  final String id;
  final String title;
  final String category;
  final String description;
  final AdapterCapabilityState state;
}

abstract class OpdsCatalogAdapter {
  Future<List<OpdsCatalogEntry>> fetchFeed(
    Uri serverUri, {
    String? username,
    String? password,
  });
}

class OpdsCatalogEntry {
  const OpdsCatalogEntry({
    required this.id,
    required this.title,
    required this.author,
    required this.downloadUrl,
    this.format = 'EPUB',
  });

  final String id;
  final String title;
  final String author;
  final Uri downloadUrl;
  final String format;
}

/// Validates OPDS transport rule from public spec:
/// allow plain http:// only on local private LAN/localhost addresses; require https:// remotely.
bool isAllowedOpdsEndpoint(Uri uri) {
  if (uri.scheme == 'https') return true;
  if (uri.scheme != 'http') return false;
  final host = uri.host.toLowerCase();
  if (host == 'localhost' || host == '127.0.0.1' || host.endsWith('.local')) {
    return true;
  }
  return host.startsWith('192.168.') ||
      host.startsWith('10.') ||
      RegExp(r'^172\.(1[6-9]|2\d|3[0-1])\.').hasMatch(host);
}

abstract class ProgressSyncAdapter {
  String get providerName;
  Future<void> pushProgress({
    required String documentId,
    required int chapterIndex,
    required double percentage,
  });
  Future<({int chapterIndex, double percentage})?> pullProgress(
    String documentId,
  );
}

class ExtensionAdapterRegistry {
  const ExtensionAdapterRegistry._();

  static const List<AdapterDescriptor> descriptors = [
    AdapterDescriptor(
      id: 'epub-txt',
      title: 'EPUB & TXT Importers',
      category: 'Formats',
      description: 'Pure-Dart ZIP/OPF/NCX/XHTML EPUB parser and chapter-splitting TXT reader.',
      state: AdapterCapabilityState.ready,
    ),
    AdapterDescriptor(
      id: 'web-url',
      title: 'Web Novel URL Importer',
      category: 'Formats',
      description: 'SourceAdapter registry with Royal Road, Generic HTML, and offline demo feeds.',
      state: AdapterCapabilityState.ready,
    ),
    AdapterDescriptor(
      id: 'pdf-mobi-docx',
      title: 'PDF, MOBI & DOCX Importers',
      category: 'Formats',
      description: 'Native/codec document import adapters queued behind unified importer contract.',
      state: AdapterCapabilityState.planned,
    ),
    AdapterDescriptor(
      id: 'comics-cbz',
      title: 'Comics (CBZ / CBR / CBT)',
      category: 'Media',
      description: 'Archive image reader supporting manga RTL, webtoon vertical scroll, and spreads.',
      state: AdapterCapabilityState.adapterSpec,
    ),
    AdapterDescriptor(
      id: 'audiobooks-m4b',
      title: 'Audiobooks (M4B / MP3)',
      category: 'Media',
      description: 'Chapter-aware local audiobook playback sharing sleep timer and ambient mixer.',
      state: AdapterCapabilityState.adapterSpec,
    ),
    AdapterDescriptor(
      id: 'opds-calibre',
      title: 'OPDS / Calibre / Komga / Kavita',
      category: 'Catalogs',
      description: 'Self-hosted library server client enforcing HTTPS for remote endpoints.',
      state: AdapterCapabilityState.adapterSpec,
    ),
    AdapterDescriptor(
      id: 'gutenberg',
      title: 'Project Gutenberg Classics',
      category: 'Catalogs',
      description: 'Public-domain catalog adapter for offline classics browsing.',
      state: AdapterCapabilityState.adapterSpec,
    ),
    AdapterDescriptor(
      id: 'koreader-sync',
      title: 'KOReader & Cloud Sync',
      category: 'Sync',
      description: 'Optional progress sync interface. Core reading always works with zero account.',
      state: AdapterCapabilityState.adapterSpec,
    ),
    AdapterDescriptor(
      id: 'byok-translation',
      title: 'BYOK AI Translation',
      category: 'Language',
      description: 'OpenAI-compatible, Gemini, DeepSeek, and Groq adapters with local glossary control.',
      state: AdapterCapabilityState.ready,
    ),
    AdapterDescriptor(
      id: 'neural-tts',
      title: 'On-Device Neural TTS Hook',
      category: 'Audio',
      description: 'Deterministic word-sync engine with pluggable Kokoro/AVSpeech/Android TTS slots.',
      state: AdapterCapabilityState.ready,
    ),
  ];
}
