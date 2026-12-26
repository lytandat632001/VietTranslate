import '../lib/features/conversation/clean_draft.dart';

void main() {
  const cases = {
    'mai bận ko đi đc': 'Ngày mai, mình bận nên không đi được.',
    'rảnh không': 'Bạn có rảnh không?',
    'em chưa hiểu lắm': 'Em chưa hiểu lắm.',
    'chị gửi file cho Minh lúc 15h nha':
        'Chị có thể gửi file cho Minh lúc 15h được không?',
    'tôi ko thấy khó': 'Tôi không thấy khó.',
    'tôi không muốn nói chậm': 'Tôi không muốn nói chậm.',
    'tôi học tiếng Trung 3 năm rồi': 'Tôi học tiếng Trung 3 năm rồi.',
  };
  for (final item in cases.entries) {
    final before = suggestDraft(item.key);
    final other = suggestDraft('Nói chậm chút');
    if (before.$2 != item.value ||
        before.$3.isNotEmpty ||
        other.$3 != '可以说慢一点吗？' ||
        suggestDraft(item.key) != before) {
      throw StateError(item.key);
    }
  }
}
