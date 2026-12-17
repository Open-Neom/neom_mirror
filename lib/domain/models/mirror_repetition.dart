/// Repeated word or short phrase detected in the session's live captions.
class MirrorRepetition {
  const MirrorRepetition({
    required this.phrase,
    required this.count,
  });

  final String phrase;
  final int count;

  Map<String, dynamic> toJson() => {
    'phrase': phrase,
    'count': count,
  };
}
