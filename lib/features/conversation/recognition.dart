class Recognition {
  bool get supported => false;
  bool get running => false;
  Future<String> requestPermission() async => "unsupported";
  void start(
    String locale, {
    required void Function(String) status,
    required void Function(int, String, bool) result,
    required void Function() startSession,
    required void Function() speech,
  }) => status('unsupported');
  void stop() {}
}
