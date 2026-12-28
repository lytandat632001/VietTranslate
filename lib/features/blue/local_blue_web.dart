import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'blue_result.dart';

@JS('createVtBlue')
external JSObject _createBlue(JSFunction changed);

/// Shared browser worker, also used by the independent Web review.
class LocalBlue {
  LocalBlue() {
    try {
      _engine = _createBlue(
        (() {
          if (!_disposed) _changed?.call();
        }).toJS,
      );
    } catch (_) {
      _engine = null;
    }
  }
  JSObject? _engine;
  void Function()? _changed;
  bool _disposed = false;

  String _text(JSObject? object, String key, [String fallback = '']) =>
      object?.getProperty<JSString?>(key.toJS)?.toDart ?? fallback;

  bool get supported =>
      !_disposed &&
      (_engine?.getProperty<JSBoolean?>('supported'.toJS)?.toDart ?? false);
  String get status => _text(_engine, 'status', 'unsupported');
  String get device => _text(_engine, 'device');
  String get phase => _text(_engine, 'phase');
  double get progress =>
      _engine?.getProperty<JSNumber?>('progress'.toJS)?.toDartDouble ?? 0;
  Future<bool> prepare(void Function() changed, {String mode = 'auto'}) async {
    if (_disposed || !supported) return false;
    _changed = changed;
    try {
      return (await _engine!
              .callMethod<JSPromise<JSBoolean>>('prepare'.toJS, mode.toJS)
              .toDart)
          .toDart;
    } catch (_) {
      return false;
    }
  }

  Future<BlueResult> suggest(String draft, String source, String target) async {
    if (_disposed || _engine == null) return const BlueResult('unsupported');
    try {
      final result = await _engine!
          .callMethod<JSPromise<JSObject>>(
            'suggest'.toJS,
            draft.toJS,
            source.toJS,
            target.toJS,
          )
          .toDart;
      return BlueResult(
        _text(result, 'state', 'error'),
        refined: _text(result, 'refined'),
        translation: _text(result, 'translation'),
        reading: _text(result, 'reading'),
      );
    } catch (_) {
      return const BlueResult('error');
    }
  }

  void cancel() {
    try {
      _engine?.callMethod<JSAny?>('cancel'.toJS);
    } catch (_) {}
  }

  void dispose() {
    _disposed = true;
    _changed = null;
    cancel();
    _engine = null;
  }
}
