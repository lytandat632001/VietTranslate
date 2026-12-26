/// A single proposal. 'ready' means the local model returned validated text.
class BlueResult {
  const BlueResult(
    this.state, {
    this.refined = '',
    this.translation = '',
    this.reading = '',
  });

  final String state, refined, translation, reading;
  bool get ready =>
      state == 'ready' && refined.isNotEmpty && translation.isNotEmpty;
}
