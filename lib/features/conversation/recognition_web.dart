import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

class Recognition {
  JSObject? _current;
  bool _running = false;
  Timer? _retry;
  int _failures = 0;
  JSFunction? get _constructor {
    final a = globalContext.getProperty<JSAny?>('SpeechRecognition'.toJS);
    final b = globalContext.getProperty<JSAny?>('webkitSpeechRecognition'.toJS);
    return (a ?? b) as JSFunction?;
  }

  bool get supported => _constructor != null;
  bool get running => _running;

  /// Ask only after explicit consent, then immediately release diagnostic tracks.
  Future<String> requestPermission() async {
    try {
      final doc = globalContext.getProperty<JSObject>('document'.toJS);
      final policy =
          doc.getProperty<JSObject?>('permissionsPolicy'.toJS) ??
          doc.getProperty<JSObject?>('featurePolicy'.toJS);
      if (policy != null &&
          !policy
              .callMethod<JSBoolean>('allowsFeature'.toJS, 'microphone'.toJS)
              .toDart)
        return 'policy-blocked';
      final nav = globalContext.getProperty<JSObject>('navigator'.toJS);
      final devices = nav.getProperty<JSObject?>('mediaDevices'.toJS);
      if (devices == null) return 'unsupported';
      final options = JSObject();
      options.setProperty('audio'.toJS, true.toJS);
      options.setProperty('video'.toJS, false.toJS);
      final stream = await devices
          .callMethod<JSPromise<JSObject>>('getUserMedia'.toJS, options)
          .toDart;
      try {
        return stream
                .callMethod<JSArray<JSObject>>('getAudioTracks'.toJS)
                .toDart
                .isEmpty
            ? 'audio-capture'
            : 'granted';
      } finally {
        for (final track
            in stream.callMethod<JSArray<JSObject>>('getTracks'.toJS).toDart) {
          track.callMethod<JSAny?>('stop'.toJS);
        }
      }
    } catch (_) {
      return 'permission-check-failed';
    }
  }

  void start(
    String locale, {
    required void Function(String) status,
    required void Function(int, String, bool) result,
    required void Function() startSession,
    required void Function() speech,
  }) {
    final ctor = _constructor;
    if (ctor == null) {
      status('unsupported');
      return;
    }
    if (_running) return;
    _running = true;
    _failures = 0;
    void launch() {
      if (!_running) return;
      try {
        final r = ctor.callAsConstructor<JSObject>();
        bool silence = false;
        _current = r;
        bool alive() => _running && identical(_current, r);
        r.setProperty('lang'.toJS, locale.toJS);
        r.setProperty('continuous'.toJS, true.toJS);
        r.setProperty('interimResults'.toJS, true.toJS);
        r.setProperty(
          'onstart'.toJS,
          ((JSAny? e) {
            if (alive()) {
              startSession();
              status('listening');
            }
          }).toJS,
        );
        r.setProperty(
          'onspeechstart'.toJS,
          ((JSAny? e) {
            if (alive()) speech();
          }).toJS,
        );
        r.setProperty(
          'onresult'.toJS,
          ((JSObject e) {
            if (!alive()) return;
            _failures = 0;
            final start = e.getProperty<JSNumber>('resultIndex'.toJS).toDartInt;
            final results = e.getProperty<JSObject>('results'.toJS);
            final count = results
                .getProperty<JSNumber>('length'.toJS)
                .toDartInt;
            for (var i = start; i < count; i++) {
              final item = results.getProperty<JSObject>(i.toJS);
              final alt = item.getProperty<JSObject>(0.toJS);
              result(
                i,
                alt.getProperty<JSString>('transcript'.toJS).toDart,
                item.getProperty<JSBoolean>('isFinal'.toJS).toDart,
              );
            }
          }).toJS,
        );
        r.setProperty(
          'onerror'.toJS,
          ((JSObject e) {
            if (!alive()) return;
            final code = e.getProperty<JSString>('error'.toJS).toDart;
            if (code == 'no-speech') {
              silence = true;
              _failures = 0;
              status('waiting');
              return;
            }
            _running = false;
            status(code);
          }).toJS,
        );
        r.setProperty(
          'onend'.toJS,
          ((JSAny? e) {
            if (!identical(_current, r)) return;
            _current = null;
            if (!_running) return;
            if (!silence && ++_failures > 5) {
              _running = false;
              status('stopped');
              return;
            }
            status('waiting');
            _retry = Timer(const Duration(milliseconds: 350), launch);
          }).toJS,
        );
        status('starting');
        r.callMethod<JSAny?>('start'.toJS);
      } catch (_) {
        _running = false;
        _current = null;
        status('error');
      }
    }

    launch();
  }

  void stop() {
    _running = false;
    _retry?.cancel();
    final r = _current;
    _current = null;
    try {
      r?.callMethod<JSAny?>('abort'.toJS);
    } catch (_) {}
  }
}
