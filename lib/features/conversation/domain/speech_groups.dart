/// Groups the browser's revised speech fragments, keeping final text separate.
/// Browser speech callbacks can be delayed; elapsed time is an approximation.
class SpeechUpdate {
  const SpeechUpdate(this.id, this.text, this.finalText, this.interim);
  final int id;
  final String text, finalText;
  final bool interim;
}

class _Group {
  _Group(this.id);
  final int id;
  final parts = <int, ({String text, bool finalResult})>{};
}

class SpeechGroups {
  SpeechGroups(this.gap);
  final Duration gap;
  _Group? _active;
  Duration? last;
  int _group = 0, _part = 0;
  final _maps = <int, ({_Group group, int seq})>{};
  final _done = <int>{};
  void tick(Duration at) {
    if (last != null && at - last! >= gap) close();
  }

  void close() {
    _active = null;
    last = null;
  }

  void newEngineSession() {
    for (final m in _maps.values) {
      if (m.group.parts[m.seq]?.finalResult == false)
        m.group.parts.remove(m.seq);
    }
    _maps.clear();
    _done.clear();
  }

  void speech(Duration at) {
    if (_active != null) last = at;
  }

  SpeechUpdate? update(int index, String text, bool done, Duration at) {
    tick(at);
    if (text.trim().isEmpty || _done.contains(index)) return null;
    final m = _maps.putIfAbsent(
      index,
      () => (group: _active ??= _Group(++_group), seq: ++_part),
    );
    m.group.parts[m.seq] = (text: text.trim(), finalResult: done);
    if (done) _done.add(index);
    if (identical(m.group, _active)) last = at;
    final parts = m.group.parts.values;
    return SpeechUpdate(
      m.group.id,
      parts.map((p) => p.text).join(' '),
      parts.where((p) => p.finalResult).map((p) => p.text).join(' '),
      parts.any((p) => !p.finalResult),
    );
  }
}
