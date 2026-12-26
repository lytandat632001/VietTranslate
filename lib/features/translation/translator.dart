class LocalTranslator {
  bool get supported => false;
  String state(String from, String to) => 'unsupported';
  Future<bool> prepare(String from, String to, void Function() changed) async =>
      false;
  Future<String?> translate(String from, String to, String text) async => null;
  void dispose() {}
}
