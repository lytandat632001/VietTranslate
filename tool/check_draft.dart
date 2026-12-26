import '../lib/features/conversation/clean_draft.dart';

void main() {
  const cases = {
    'mai bận ko đi đc': 'Ngày mai mình bận nên không đi được.',
    'rảnh không': 'Bạn rảnh không?',
    'chị rảnh không': 'Chị rảnh không?',
    'em chưa hiểu lắm': 'Em chưa hiểu lắm.',
    'chưa hiểu lắm': 'Mình chưa hiểu lắm.',
    'chị gửi file cho Minh lúc 15h nha': 'Chị gửi file cho Minh lúc 15h nha.',
    'em gửi file cho chị nha': 'Em gửi file cho chị nha.',
    'gửi file giúp tôi': 'Bạn gửi file giúp tôi.',
    'tôi ko thấy khó': 'Tôi không thấy khó.',
    'tôi không muốn nói chậm': 'Tôi không muốn nói chậm.',
    'tôi học tiếng Trung 3 năm rồi': 'Tôi học tiếng Trung 3 năm rồi.',
    'hnay mình chưa làm xong': 'Hôm nay mình chưa làm xong.',
    'kiễm tra giúp mình file': 'Bạn kiểm tra giúp mình file.',
    'tôi chưa hiễu lắm': 'Tôi chưa hiểu lắm.',
    'Mai bận không đi được': 'Mai bận không đi được.',
    'nói chậm chút!': 'Nói chậm chút!',
    'tôi trã lời sai': 'Tôi trả lời sai.',
    'tôi học tiêng trung': 'Tôi học tiếng Trung.',
    'mai tôi bận không đến được!': 'Ngày mai tôi bận nên không đến được!',
    'tôi chưa biết gì': 'Tôi chưa biết gì.',
    'DC chưa gửi file': 'DC chưa gửi file.',
    'giá 250.000 đồng': 'Giá 250.000 đồng.',
    'tôi sẽ đến lúc 15h hay 16h?': 'Tôi sẽ đến lúc 15h hay 16h?',
    'https://example.com/a?ko=dc': 'https://example.com/a?ko=dc',
    'chờ tôi một chút': 'Đợi tôi một chút nhé.',
    'nói chậm chút': 'Bạn nói chậm hơn một chút được không?',
    'tôi học tiếng trung 1 năm rồi': 'Tôi học tiếng Trung được một năm rồi.',
  };
  const samples = {
    'chờ tôi một chút',
    'nói chậm chút',
    'tôi học tiếng trung 1 năm rồi',
  };
  for (final item in cases.entries) {
    final before = suggestDraft(item.key);
    suggestDraft('Câu khác không liên quan');
    if (before.$2 != item.value ||
        before.$3.isNotEmpty != samples.contains(item.key) ||
        before.$4.isNotEmpty != samples.contains(item.key) ||
        suggestDraft(item.key) != before) {
      throw StateError('${item.key}: ${before.$2} (expected ${item.value})');
    }
  }
  print(
    'Draft correction, natural register, exact meaning and independence checks passed',
  );
}
