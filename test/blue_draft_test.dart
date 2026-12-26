import 'package:flutter_test/flutter_test.dart';
import '../tool/check_draft.dart' as checks;

void main() {
  test(
    'Blue edits only the current draft and preserves conversational tone',
    checks.main,
  );
}
