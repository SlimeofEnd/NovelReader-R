import '../models/annotations.dart';

/// Ordered per-novel find-and-replace engine applied to both display text and TTS.
class TermReplacer {
  const TermReplacer._();

  static String apply(String text, List<TermRule> rules) {
    var result = text;
    for (final rule in rules) {
      if (!rule.enabled || rule.pattern.isEmpty) continue;
      final escaped = RegExp.escape(rule.pattern);
      final pattern = rule.wholeWord ? r'\b' + escaped + r'\b' : escaped;
      final regex = RegExp(pattern, caseSensitive: rule.matchCase);
      result = result.replaceAll(regex, rule.replacement);
    }
    return result;
  }

  /// Parses `.txt` rules formatted as `word=replacement` (one per line).
  /// Blank lines and `#` comment lines are skipped.
  static List<TermRule> parseTxt(
    String raw, {
    required String novelId,
    bool matchCase = false,
    bool wholeWord = false,
  }) {
    final rules = <TermRule>[];
    final lines = raw.replaceAll('\r\n', '\n').split('\n');
    final now = DateTime.now().microsecondsSinceEpoch;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final eqIndex = line.indexOf('=');
      if (eqIndex <= 0) continue;
      final pattern = line.substring(0, eqIndex).trim();
      final replacement = line.substring(eqIndex + 1).trim();
      if (pattern.isEmpty) continue;
      rules.add(
        TermRule(
          id: 'term-$now-$i',
          novelId: novelId,
          pattern: pattern,
          replacement: replacement,
          matchCase: matchCase,
          wholeWord: wholeWord,
          enabled: true,
        ),
      );
    }
    return rules;
  }

  static String exportTxt(List<TermRule> rules) {
    final buffer = StringBuffer('# NovelReader-R Term Replacement List\n');
    for (final r in rules) {
      buffer.writeln('${r.pattern}=${r.replacement}');
    }
    return buffer.toString();
  }
}
