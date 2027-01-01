import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/annotations.dart';
import '../models/settings.dart';

class TranslationResult {
  const TranslationResult({
    required this.translatedText,
    required this.providerLabel,
    this.polished = false,
  });

  final String translatedText;
  final String providerLabel;
  final bool polished;
}

class TranslationService {
  TranslationService({this._client});

  final http.Client? _client;

  /// Builds glossary constraint lines respecting locked/ignored flags.
  static String buildGlossaryPrompt(List<GlossaryEntry> entries) {
    final active = entries.where((e) => !e.ignored && e.sourceTerm.isNotEmpty);
    if (active.isEmpty) return '';
    final lines = active.map((e) {
      final lockNote = e.locked ? ' [LOCKED]' : '';
      return '- ${e.sourceTerm} => ${e.targetTerm}$lockNote';
    });
    return 'Use these glossary mappings strictly:\n${lines.join('\n')}';
  }

  /// Translates (or polishes) a paragraph using the configured provider.
  /// Offline demo mode applies glossary mappings cleanly with zero network calls.
  Future<TranslationResult> translateParagraph(
    String text, {
    required ReaderSettings settings,
    List<GlossaryEntry> glossary = const [],
    bool polish = false,
    bool offlineOnly = false,
    String? targetLanguageOverride,
    String instructions = '',
  }) async {
    final activeGlossary =
        glossary.where((g) => !g.ignored && g.sourceTerm.isNotEmpty).toList();
    final targetLang = (targetLanguageOverride?.trim().isNotEmpty ?? false)
        ? targetLanguageOverride!.trim()
        : settings.targetLanguage;

    if (offlineOnly ||
        settings.translationProvider == TranslationProviderKind.offlineDemo ||
        settings.translationApiKey.trim().isEmpty) {
      var mapped = text;
      for (final g in activeGlossary) {
        mapped = mapped.replaceAll(
          RegExp(RegExp.escape(g.sourceTerm), caseSensitive: false),
          g.targetTerm,
        );
      }
      final modeTag = polish ? 'Polished (offline)' : '→ $targetLang';
      return TranslationResult(
        translatedText: '[$modeTag] $mapped',
        providerLabel: TranslationProviderKind.offlineDemo.label,
        polished: polish,
      );
    }

    final client = _client ?? http.Client();
    final endpoint = _defaultEndpoint(settings);
    final model = settings.translationModel.trim().isNotEmpty
        ? settings.translationModel.trim()
        : _defaultModel(settings.translationProvider);

    final systemPrompt = StringBuffer()
      ..writeln(
        polish
            ? 'Polish the following translated fiction paragraph into fluent, natural $targetLang prose while preserving meaning.'
            : 'Translate the following fiction paragraph into natural $targetLang. Return only the translation.',
      );
    final glossaryBlock = buildGlossaryPrompt(activeGlossary);
    if (glossaryBlock.isNotEmpty) {
      systemPrompt.writeln(glossaryBlock);
    }
    if (instructions.trim().isNotEmpty) {
      systemPrompt.writeln('Additional style instructions:\n${instructions.trim()}');
    }

    final body = <String, dynamic>{
      'model': model,
      'messages': [
        {'role': 'system', 'content': systemPrompt.toString()},
        {'role': 'user', 'content': text},
      ],
      'temperature': 0.2,
    };
    if (settings.aiReasoningEffort != 'default' &&
        settings.aiReasoningEffort != 'off' &&
        settings.aiReasoningEffort.isNotEmpty) {
      body['reasoning_effort'] = settings.aiReasoningEffort;
    }

    final res = await client
        .post(
          Uri.parse(endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${settings.translationApiKey.trim()}',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 25));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw StateError('Translation provider returned HTTP ${res.statusCode}.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>? ?? [];
    final first = choices.isNotEmpty ? choices.first : null;
    final message = first is Map<String, dynamic>
        ? first['message'] as Map<String, dynamic>?
        : null;
    final content = (message?['content'] as String?)?.trim();
    if (content == null || content.isEmpty) {
      throw StateError('Translation provider returned an empty response.');
    }

    return TranslationResult(
      translatedText: content,
      providerLabel: settings.translationProvider.label,
      polished: polish,
    );
  }

  /// Summarizes a chapter using either local extractive sentences (zero network)
  /// or the user's configured BYOK AI provider.
  Future<String> summarizeChapter({
    required String chapterTitle,
    required List<String> paragraphs,
    required ReaderSettings settings,
    bool offlineOnly = false,
  }) async {
    final nonEmpty = paragraphs.where((p) => p.trim().isNotEmpty).toList();
    if (nonEmpty.isEmpty) return 'No text available in this chapter to summarize.';

    if (offlineOnly ||
        settings.translationProvider == TranslationProviderKind.offlineDemo ||
        settings.translationApiKey.trim().isEmpty) {
      final first = nonEmpty.first.trim();
      final mid = nonEmpty.length > 2 ? nonEmpty[nonEmpty.length ~/ 2].trim() : null;
      final last = nonEmpty.length > 1 ? nonEmpty.last.trim() : null;
      final bullets = <String>[
        '• Opening: ${_clip(first, 150)}',
        if (mid != null) '• Mid-chapter: ${_clip(mid, 150)}',
        if (last != null) '• Ending: ${_clip(last, 150)}',
      ];
      return 'Offline extractive summary of "$chapterTitle" (${nonEmpty.length} paragraphs):\n\n${bullets.join('\n\n')}';
    }

    final joined = nonEmpty.take(40).join('\n\n');
    final res = await translateParagraph(
      'Summarize "$chapterTitle" in 3 concise spoiler-safe bullet points:\n\n$joined',
      settings: settings,
      instructions: 'Return only 3 short bullet points summarizing key events.',
    );
    return res.translatedText;
  }

  static String _clip(String text, int maxChars) {
    final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length <= maxChars) return clean;
    return '${clean.substring(0, maxChars).trimRight()}…';
  }

  /// Sends a lightweight validation request for the configured BYOK provider.
  Future<String> testProviderConnection(ReaderSettings settings) async {
    if (settings.translationProvider == TranslationProviderKind.offlineDemo) {
      return 'Offline glossary demo is active — zero API key required.';
    }
    if (settings.translationApiKey.trim().isEmpty) {
      throw StateError('Enter an API key first before testing.');
    }
    final res = await translateParagraph(
      'Ping.',
      settings: settings,
      glossary: const [],
    );
    return 'Connected to ${res.providerLabel} successfully.';
  }

  static List<String> modelOptions(TranslationProviderKind provider) {
    switch (provider) {
      case TranslationProviderKind.gemini:
        return const [
          'gemini-2.5-flash',
          'gemini-2.5-flash-lite',
          'gemini-2.0-flash',
          'gemini-2.5-pro',
        ];
      case TranslationProviderKind.deepseek:
        return const ['deepseek-chat', 'deepseek-reasoner'];
      case TranslationProviderKind.groq:
        return const ['llama-3.3-70b-versatile', 'llama-3.1-8b-instant'];
      case TranslationProviderKind.openAiCompatible:
        return const ['gpt-4o-mini', 'gpt-4.1-mini', 'gpt-4.1'];
      case TranslationProviderKind.offlineDemo:
        return const ['offline-glossary'];
    }
  }

  static String providerKeyHelpUrl(TranslationProviderKind provider) {
    switch (provider) {
      case TranslationProviderKind.gemini:
        return 'https://aistudio.google.com/app/apikey';
      case TranslationProviderKind.deepseek:
        return 'https://platform.deepseek.com/api_keys';
      case TranslationProviderKind.groq:
        return 'https://console.groq.com/keys';
      case TranslationProviderKind.openAiCompatible:
      case TranslationProviderKind.offlineDemo:
        return 'https://platform.openai.com/api-keys';
    }
  }

  static String _defaultEndpoint(ReaderSettings settings) {
    if (settings.translationApiEndpoint.trim().isNotEmpty) {
      return settings.translationApiEndpoint.trim();
    }
    switch (settings.translationProvider) {
      case TranslationProviderKind.deepseek:
        return 'https://api.deepseek.com/v1/chat/completions';
      case TranslationProviderKind.groq:
        return 'https://api.groq.com/openai/v1/chat/completions';
      case TranslationProviderKind.gemini:
        return 'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions';
      case TranslationProviderKind.openAiCompatible:
      case TranslationProviderKind.offlineDemo:
        return 'https://api.openai.com/v1/chat/completions';
    }
  }

  static String _defaultModel(TranslationProviderKind provider) {
    switch (provider) {
      case TranslationProviderKind.deepseek:
        return 'deepseek-chat';
      case TranslationProviderKind.groq:
        return 'llama-3.3-70b-versatile';
      case TranslationProviderKind.gemini:
        return 'gemini-2.5-flash';
      case TranslationProviderKind.openAiCompatible:
      case TranslationProviderKind.offlineDemo:
        return 'gpt-4o-mini';
    }
  }
}
