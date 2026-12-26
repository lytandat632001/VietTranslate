import 'dart:js_interop';

@JS('SpeechSynthesisUtterance')
extension type Utterance._(JSObject _) implements JSObject {
  external Utterance(String text);
  external set lang(String language);
  external set rate(double value);
  external set onerror(JSFunction callback);
}
@JS('speechSynthesis.cancel')
external void cancel();
@JS('speechSynthesis.speak')
external void play(Utterance u);
void stopVoice() {
  try {
    cancel();
  } catch (_) {}
}

void speak(String text, String language, double rate, void Function() failed) {
  try {
    cancel();
    final u = Utterance(text)
      ..lang = language
      ..rate = rate
      ..onerror = ((JSAny? e) => failed()).toJS;
    play(u);
  } catch (_) {
    failed();
  }
}
