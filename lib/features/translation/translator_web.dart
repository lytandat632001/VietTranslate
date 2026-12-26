import 'dart:js_interop';
import 'dart:js_interop_unsafe';

class _Entry {
  String state = 'loading';
  JSObject? instance;
  late Future<bool> future;
}

/// Chrome's on-device translation API. Never sends text to a cloud fallback.
class LocalTranslator {
  final _entries = <String, _Entry>{};
  bool _disposed = false;
  JSObject? get _api => globalContext.getProperty<JSObject?>('Translator'.toJS);
  bool get supported => !_disposed && _api != null;
  String _code(String language) => language == 'zh-Hans' ? 'zh' : language;
  String _key(String from, String to) => '${_code(from)}>${_code(to)}';
  String state(String from, String to) => from == to
      ? 'ready'
      : _entries[_key(from, to)]?.state ?? (supported ? 'off' : 'unsupported');
  Future<bool> prepare(String from, String to, void Function() changed) {
    if (from == to) return Future.value(true);
    if (!supported || from == 'auto' || to == 'auto')
      return Future.value(false);
    final key = _key(from, to), prev = _entries[key];
    if (prev != null && ['ready', 'loading'].contains(prev.state))
      return prev.future;
    final entry = _Entry();
    _entries[key] = entry;
    entry.future = _load(entry, from, to, changed);
    changed();
    return entry.future;
  }

  Future<bool> _load(
    _Entry entry,
    String from,
    String to,
    void Function() changed,
  ) async {
    try {
      final api = _api!;
      final options = JSObject();
      options.setProperty('sourceLanguage'.toJS, _code(from).toJS);
      options.setProperty('targetLanguage'.toJS, _code(to).toJS);
      final available = await api
          .callMethod<JSPromise<JSString>>('availability'.toJS, options)
          .toDart;
      if (available.toDart == 'unavailable') {
        entry.state = 'unavailable';
        return false;
      }
      final instance = await api
          .callMethod<JSPromise<JSObject>>('create'.toJS, options)
          .toDart;
      if (_disposed) {
        instance.callMethod<JSAny?>('destroy'.toJS);
        return false;
      }
      entry.instance = instance;
      entry.state = 'ready';
      return true;
    } catch (_) {
      entry.state = 'error';
      return false;
    } finally {
      if (!_disposed) changed();
    }
  }

  Future<String?> translate(String from, String to, String text) async {
    if (from == to) return text;
    final entry = _entries[_key(from, to)];
    if (entry == null) return null;
    if (!await entry.future || _disposed) return null;
    try {
      final value = await entry.instance!
          .callMethod<JSPromise<JSString>>('translate'.toJS, text.toJS)
          .toDart;
      return value.toDart.trim().isEmpty ? null : value.toDart;
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    _disposed = true;
    for (final e in _entries.values) {
      try {
        e.instance?.callMethod<JSAny?>('destroy'.toJS);
      } catch (_) {}
    }
    _entries.clear();
  }
}
