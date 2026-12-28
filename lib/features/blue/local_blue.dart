import 'blue_result.dart';

/// Native adapter placeholder until a tested mobile inference runtime exists.
class LocalBlue {
  bool get supported => false;
  String get status => 'unsupported';
  String get device => '';
  String get phase => '';
  double get progress => 0;
  Future<bool> prepare(void Function() changed, {String mode = 'auto'}) async =>
      false;
  Future<BlueResult> suggest(
    String draft,
    String source,
    String target,
  ) async => const BlueResult('unsupported');
  void cancel() {}
  void dispose() {}
}
