import 'dart:js_interop';
import '../lib/features/conversation/clean_draft.dart';

@JS('refine')
external set refine(JSFunction f);
void main() {
  refine = ((JSString text) {
    final r = suggestDraft(text.toDart);
    return [r.$2.toJS, r.$3.toJS, r.$4.toJS].toJS;
  }).toJS;
}
