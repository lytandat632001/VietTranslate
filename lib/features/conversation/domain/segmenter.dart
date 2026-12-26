/// Feed monotonic audio timestamps, never network response times.
/// A group ID does not create a visible message until a transcript exists.
class Segmenter {
  Segmenter({
    this.silence = const Duration(seconds: 10),
    this.maxSpeech = const Duration(seconds: 60),
    this.maxChars = 500,
  });
  final Duration silence, maxSpeech;
  final int maxChars;
  int _next = 0;
  int? active;
  Duration? _last, _start, _clock;
  bool _split = false;
  int speech(Duration at) {
    tick(at);
    if (_split) stop();
    _start ??= at;
    _last = at;
    return active ??= ++_next;
  }

  void tick(Duration at) {
    if (_clock != null && at < _clock!) {
      throw ArgumentError('Non-monotonic audio');
    }
    _clock = at;
    if (_last != null && at - _last! >= silence) stop();
  }

  /// Schedule length/time splits at utterance boundaries only.
  void boundary(int group, int characters) {
    if (active != group || _start == null) return;
    _split = characters >= maxChars || _last! - _start! >= maxSpeech;
  }

  void stop() {
    active = null;
    _last = _start = null;
    _split = false;
  }
}

class Transcript {
  final _groups = <int, Map<int, ({int revision, String text, bool done})>>{};
  void update(
    int group,
    int segment,
    int revision,
    String text, {
    bool done = false,
  }) {
    if (text.trim().isEmpty) return;
    final entries = _groups.putIfAbsent(group, () => {});
    final old = entries[segment];
    if (old != null && (old.done || old.revision >= revision)) return;
    entries[segment] = (revision: revision, text: text.trim(), done: done);
  }

  String read(int group) {
    final entries = _groups[group];
    if (entries == null) return '';
    return (entries.keys.toList()..sort())
        .map((i) => entries[i]!.text)
        .join(' ');
  }
}
