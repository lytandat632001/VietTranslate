import 'package:flutter_test/flutter_test.dart';
import 'package:viet_translate/features/conversation/domain/segmenter.dart';

void main() {
  test('silence resets at 9.9 s and closes at exactly 10 s', () {
    final s = Segmenter();
    s.tick(Duration.zero);
    expect(s.active, isNull);
    final id = s.speech(Duration.zero);
    expect(s.speech(const Duration(milliseconds: 9900)), id);
    s.tick(const Duration(milliseconds: 19900));
    expect(s.active, isNull);
    expect(s.speech(const Duration(seconds: 20)), id + 1);
  });
  test('partial replacement, out of order finals and late revisions', () {
    final t = Transcript();
    t.update(1, 1, 1, 'bạn');
    t.update(1, 0, 1, 'Xin');
    t.update(1, 0, 2, 'Xin chào', done: true);
    t.update(2, 0, 1, 'Hello');
    t.update(1, 0, 3, 'Sai');
    t.update(1, 1, 0, 'cũ');
    t.update(1, 1, 2, 'bạn!', done: true);
    expect(t.read(1), 'Xin chào bạn!');
    expect(t.read(2), 'Hello');
  });
  test('split only at a boundary', () {
    final s = Segmenter();
    final id = s.speech(Duration.zero);
    s.boundary(id, 500);
    expect(s.speech(const Duration(seconds: 1)), id + 1);
  });
}
