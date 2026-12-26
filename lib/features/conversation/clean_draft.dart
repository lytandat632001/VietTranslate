String cleanDraft(String raw) {
  const words = {
    'ko': 'không',
    'kh': 'không',
    'đc': 'được',
    'dc': 'được',
    'mik': 'mình',
    'ntn': 'như thế nào',
    'bây h': 'bây giờ',
  };
  var v = raw
      .trim()
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceAllMapped(RegExp(r' +([,!?])'), (m) => m[1]!)
      .replaceAllMapped(
        RegExp(r'(^|\s)(ko|kh|đc|dc|mik|ntn|bây h)(?=\s|[,.?!]|$)'),
        (m) => m[1]! + words[m[2]]!,
      );
  if (v.isEmpty) return v;

  return v.split('\n').map(_sentence).join('\n');
}

RegExp _rx(String pattern) =>
    RegExp(pattern, caseSensitive: false, unicode: true);

String _sentence(String text) {
  final v = text.trim();
  if (v.isEmpty || v.contains('://') || v.contains('@')) return v;
  final core = v.replaceFirst(RegExp(r'[.!?]+$'), '');
  const when =
      r'(?:(sáng nay|chiều nay|tối nay|hôm nay|ngày mai|mai|sáng mai|chiều mai|tối mai|lát nữa|chút nữa|bây giờ|hôm qua|tuần sau|thứ [2-7])[, ]+)?';
  final request = _rx(
    r'^(?:(bạn|anh|chị|em) )?(gửi|kiểm tra|xem|gọi|báo|nhắn|chuyển|đọc|dịch|giải thích|hướng dẫn|đổi|sửa|in|xác nhận|mở) (.+?) (?:nhé|nha|giúp với|với ạ)$',
  ).firstMatch(core);
  final help = _rx(
    r'^(?:(bạn|anh|chị|em) )?(gửi|kiểm tra|xem|gọi|báo|nhắn|chuyển|đọc|dịch|giải thích|hướng dẫn|đổi|sửa|in|xác nhận|mở) (giúp|hộ|giùm) (tôi|mình|em|anh|chị)( .+)?$',
  ).firstMatch(core);
  final statement = _rx(
    '^' +
        when +
        r'(?:(tôi|mình|em|anh|chị|tớ) )?((?:(?:vẫn |đang |sẽ |đã |chưa |không |hơi |rất |có thể |chắc |cũng |muốn |cần |bị )*)(?:bận|rảnh|hiểu|nghe|biết|thấy|đi|đến|tham gia|tham dự|học|nhớ|làm|nói|nhận|gặp|về|muốn|cần|mệt|đồng ý|tiện|kịp)(?: .+)?)$',
  ).firstMatch(core);
  final ask = _rx(
    r'^(?:(anh|chị|bạn|em) )?(rảnh|bận|đi được|đến được|tham gia được|nghe rõ|hiểu) không( ạ)?$',
  ).firstMatch(core);
  String result = v;
  if (ask != null)
    return '${ask[1]?[0].toUpperCase() ?? "B"}${ask[1]?.substring(1) ?? "ạn"} có ${ask[2]} không${ask[3] ?? ""}?';

  if (request != null &&
      !_rx(
        r' (rồi|xong|chưa|không|đã|đừng|sẽ|đang|nhưng|nếu|thì|vì) ',
      ).hasMatch(' $core ')) {
    result =
        '${request[1] ?? "Bạn"} có thể ${request[2]} ${request[3]} được không?';
  } else if (help != null) {
    result =
        '${help[1] ?? "Bạn"} có thể ${help[2]} giúp ${help[4]}${help[5] ?? ""} được không?';
  } else if (statement != null &&
      !v.endsWith('?') &&
      !_rx(
        r' (không|chưa|sao|à|hả|nhé|nha|đi|đâu vậy|khi nào|mấy giờ|được không)$',
      ).hasMatch(core) &&
      !_rx(r'^(đi|đến|làm|nghe|nói|về|gặp) ').hasMatch(core)) {
    final time = statement[1]?.toLowerCase() == 'mai'
        ? 'Ngày mai'
        : statement[1];
    final subject = statement[2] ?? 'mình';
    final action = statement[3]!
        .replaceFirstMapped(
          _rx(r'^((?:đang |hơi |rất )?bận) (không|chưa) '),
          (m) => '${m[1]} nên ${m[2]} ',
        )
        .replaceFirstMapped(
          _rx(r'^(không) (đi|đến|tham gia|tham dự|làm|gặp|về) được(?= |$)'),
          (m) => 'không thể ${m[2]}',
        );
    result =
        '${time == null ? "" : "$time, "}$subject $action${v.substring(core.length)}';
  }
  result = result[0].toUpperCase() + result.substring(1);
  if (RegExp(r'[\p{L}\d]$', unicode: true).hasMatch(result)) {
    final question = _rx(
      r' (không|chưa|bao lâu|như thế nào|lúc nào|mấy giờ|ở đâu|tại sao|được không|đâu|gì)( ạ)?$',
    ).hasMatch(result);
    result +=
        question &&
            !_rx(
              r'^(không|chưa|đừng) | (không|chưa) (biết|hiểu|có|làm|thấy) gì$| (không|chưa) .+ đâu$',
            ).hasMatch(result)
        ? '?'
        : '.';
  }
  return result;
}

// Matching uses only this draft. No prior turn is supplied to the formatter.
(int, String, String, String) suggestDraft(String raw) {
  final key = raw
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceFirst(RegExp(r'[.!?]+$'), '');
  final index = _patterns.indexWhere((r) => r.hasMatch(key));
  if (index >= 0) return _replies[index];
  return (2, cleanDraft(raw), '', '');
}

const _replies = [
  (
    2,
    'Tôi đã học tiếng Trung được một năm.',
    '我学汉语一年了。',
    'Wǒ xué Hànyǔ yì nián le.',
  ),
  (
    2,
    'Tôi thấy hơi khó, đặc biệt là phát âm.',
    '我觉得有点难，特别是发音。',
    'Wǒ juéde yǒudiǎn nán, tèbié shì fāyīn.',
  ),
  (
    2,
    'Bạn có thể nói chậm hơn một chút được không?',
    '可以说慢一点吗？',
    'Kěyǐ shuō màn yìdiǎn ma?',
  ),
  (
    2,
    'Bạn có thể nhắc lại được không?',
    '可以再说一遍吗？',
    'Kěyǐ zài shuō yí biàn ma?',
  ),
  (2, 'Vui lòng đợi tôi một chút.', '请稍等一下。', 'Qǐng shāo děng yíxià.'),
  (2, 'Cảm ơn bạn đã giúp tôi!', '谢谢你的帮助！', 'Xièxie nǐ de bāngzhù!'),
];

final _patterns = [
  RegExp(r'^tôi (?:đã )?học tiếng trung (?:được )?(?:1|một) năm(?: rồi)?$'),
  RegExp(r'^(?:tôi thấy )?hơi khó, (?:nhất là|đặc biệt là) phát âm$'),
  RegExp(
    r'^(?:bạn )?(?:có thể )?nói chậm(?: hơn)? (?:một |1 )?chút(?: được không| nhé| nha)?$',
  ),
  RegExp(r'^(?:bạn )?(?:có thể )?(?:nói|nhắc) lại(?: được không| nhé| nha)?$'),
  RegExp(r'^(?:vui lòng |bạn )?(?:đợi|chờ) tôi (?:một |1 )?chút(?: nhé)?$'),
  RegExp(r'^cảm ơn bạn đã giúp tôi$'),
];
