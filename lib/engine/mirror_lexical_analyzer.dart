import '../domain/models/mirror_repetition.dart';

/// Pure-Dart lexical analyzer that tracks live captions and identifies repeated
/// bigrams and filler/content words (e.g. `"in the" × 4`, `"este" × 3`).
class MirrorLexicalAnalyzer {
  final List<String> _finalSegments = [];
  String _activePartial = '';

  String get latestCaption {
    if (_activePartial.isNotEmpty) return _activePartial;
    return _finalSegments.isEmpty ? '' : _finalSegments.last;
  }

  String get fullTranscript {
    final parts = [
      ..._finalSegments,
      if (_activePartial.isNotEmpty) _activePartial,
    ];
    return parts.join(' ').trim();
  }

  void updateCaption(String text, {required bool isFinal}) {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return;
    if (isFinal) {
      _finalSegments.add(cleaned);
      _activePartial = '';
    } else {
      _activePartial = cleaned;
    }
  }

  void reset() {
    _finalSegments.clear();
    _activePartial = '';
  }

  /// Returns repeated bigrams (2-word phrases) and standalone repeated words
  /// (`>= 3` characters) sorted by highest frequency first.
  List<MirrorRepetition> computeTopRepetitions({
    int minCount = 2,
    int maxItems = 5,
  }) {
    final transcript = fullTranscript;
    if (transcript.isEmpty) return const [];

    final tokens = RegExp(r"[\p{L}\p{N}']+", unicode: true)
        .allMatches(transcript.toLowerCase())
        .map((m) => m.group(0)!)
        .toList();

    if (tokens.length < 2) return const [];

    final counts = <String, int>{};

    // Bigrams (e.g. "in the", "es que", "o sea").
    for (var i = 0; i < tokens.length - 1; i++) {
      final bigram = '${tokens[i]} ${tokens[i + 1]}';
      counts[bigram] = (counts[bigram] ?? 0) + 1;
    }

    // Meaningful single-word repetitions (>= 4 chars) if not already covered by
    // a higher-count bigram.
    final wordCounts = <String, int>{};
    for (final t in tokens) {
      if (t.length >= 4) {
        wordCounts[t] = (wordCounts[t] ?? 0) + 1;
      }
    }

    final bigrams = counts.entries
        .where((e) => e.value >= minCount)
        .map((e) => MirrorRepetition(phrase: e.key, count: e.value))
        .toList()
      ..sort((a, b) {
        final c = b.count.compareTo(a.count);
        return c != 0 ? c : a.phrase.compareTo(b.phrase);
      });

    if (bigrams.length >= maxItems) {
      return bigrams.take(maxItems).toList();
    }

    final covered = bigrams.map((b) => b.phrase).join(' ');
    final singleWords = wordCounts.entries
        .where((e) => e.value >= minCount && !covered.contains(e.key))
        .map((e) => MirrorRepetition(phrase: e.key, count: e.value))
        .toList()
      ..sort((a, b) {
        final c = b.count.compareTo(a.count);
        return c != 0 ? c : a.phrase.compareTo(b.phrase);
      });

    return [...bigrams, ...singleWords].take(maxItems).toList();
  }
}
