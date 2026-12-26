// Conservative Vietnamese fallback. This is not a generative AI model.
// It receives only the current draft, never the other person's messages.
RegExp _rx(String pattern) =>
    RegExp(pattern, caseSensitive: false, unicode: true);

const _words = {
  'ko': 'không',
  'kô': 'không',
  'kh': 'không',
  'khong': 'không',
  'đc': 'được',
  'dc': 'được',
  'mik': 'mình',
  'ntn': 'như thế nào',
  'bây h': 'bây giờ',
  'bjo': 'bây giờ',
  'hnay': 'hôm nay',
  'hqua': 'hôm qua',
  'kiễm tra': 'kiểm tra',
  'hiễu': 'hiểu',
  'trã lời': 'trả lời',
  'chính tã': 'chính tả',
  'tiêng trung': 'tiếng Trung',
  'tiêng anh': 'tiếng Anh',
};

String cleanDraft(String raw) {
  return raw.trim().split('\n').map(_sentence).join('\n');
}

String _sentence(String input) {
  var v = input.trim();
  if (v.isEmpty || v.contains('://') || v.contains('@')) return v;
  v = v.replaceAll(RegExp(r'[ \t]+'), ' ');
  // Do not edit all-uppercase tokens (e.g. DC in an IT conversation).
  v = v.replaceAllMapped(
    _rx(r'(^|\s|[(,])(' + _words.keys.join('|') + r')(?=$|[\s,.!?;:)])'),
    (m) {
      final token = m[2]!;
      final lower = token.toLowerCase();
      if (lower != token && token.toUpperCase() == token) return m[0]!;
      return m[1]! + _words[lower]!;
    },
  );
  v = v.replaceAllMapped(RegExp(r' +([,!?])'), (m) => m[1]!);
  v = v.replaceAllMapped(
    _rx(r'\btiếng (trung|anh|việt|nhật|hàn)(?=\s|[,!?.;:]|$)'),
    (m) => 'tiếng ${_capital(m[1]!)}',
  );

  final ending = RegExp(r'[.!?…]+$').firstMatch(v)?.group(0) ?? '';
  final core = v.substring(0, v.length - ending.length);
  var result = core;
  if (core.isEmpty) return v;

  // Complete only recognisable, unambiguous fragments. In particular, a
  // pronoun followed by an imperative + "nha" can be a promise or request.
  // Preserve it instead of changing who will perform the action.
  final directQuestion = _rx(
    r'^(?:(anh|chị|bạn|em) )?(rảnh|bận|đi được|đến được|nghe rõ|hiểu) không( ạ)?$',
  ).firstMatch(core);
  final timed = _rx(
    r'^(sáng nay|chiều nay|tối nay|hôm nay|ngày mai|mai|sáng mai|chiều mai|tối mai|hôm qua|tuần sau|lát nữa|bây giờ)[, ]+(?:(tôi|mình|em|anh|chị|tớ) )?((?:(?:đang|vẫn|đã|sẽ|chưa|không|hơi|rất|cũng) )*(?:bận|mệt|rảnh|không đi được|không đến được|không tham gia được|chưa làm xong)(?: [^.!?…]+)?)$',
  ).firstMatch(core);
  final personal = _rx(
    r'^(?:(tôi|mình|em|anh|chị|tớ) )?((?:chưa hiểu(?: lắm)?|không hiểu(?: lắm)?|chưa nghe rõ|không nghe rõ|không nhớ(?: [^.!?…]+)?|hơi mệt|đang bận|bận quá|chưa làm xong|không đi được|không đến được|không tham gia được))$',
  ).firstMatch(core);
  final help = _rx(
    r'^(gửi|kiểm tra|xem|gọi|báo|nhắn|chuyển|đọc|dịch|giải thích|hướng dẫn|đổi|sửa|in|xác nhận|mở) ([^.!?…]+?)(?: (nhé|nha|với ạ))?$',
  ).firstMatch(core);

  if (directQuestion != null && (ending.isEmpty || ending == '?')) {
    return '${_capital(directQuestion[1] ?? "bạn")} ${directQuestion[2]} không${directQuestion[3] ?? ""}?';
  }
  if (!ending.contains('?')) {
    if (timed != null &&
        timed[1] != 'Mai' &&
        !_rx(
          r' (không|chưa|sao|à|hả|nhé|nha|đâu|khi nào|mấy giờ)$',
        ).hasMatch(core)) {
      final time = timed[1]!.toLowerCase() == 'mai' ? 'Ngày mai' : timed[1]!;
      final subject = timed[2] ?? 'mình';
      final action = timed[3]!.replaceFirstMapped(
        _rx(r'^((?:đang |hơi |rất )?bận) (không|chưa) '),
        (m) => '${m[1]} nên ${m[2]} ',
      );
      result = '$time $subject $action';
    } else if (personal != null) {
      result = '${personal[1] ?? "mình"} ${personal[2]}';
    } else if (help != null &&
        _rx(r'(^| )(giúp|giùm|hộ) (tôi|mình|em)( |$)').hasMatch(help[2]!) &&
        !_rx(
          r' (rồi|xong|chưa|không|đã|đừng|sẽ|đang|nhưng|nếu|thì|vì)( |$)',
        ).hasMatch(' $core ')) {
      // The beneficiary makes the request clear; use normal conversation.
      result =
          'Bạn ${help[1]} ${help[2]}${help[3] == null ? "" : " ${help[3]}"}';
    }
  }

  result = _capital(result);
  if (ending.isNotEmpty) return result + ending;
  if (RegExp(r'[\p{L}\d]$', unicode: true).hasMatch(result)) {
    final question = _rx(
      r' (không|chưa|bao lâu|như thế nào|lúc nào|mấy giờ|ở đâu|tại sao|được không|đâu|gì)( ạ)?$',
    ).hasMatch(result);
    final negativeStatement = _rx(
      r'^(không|chưa|đừng) | (không|chưa) (biết|hiểu|có|làm|thấy) gì$| (không|chưa) .+ đâu$',
    ).hasMatch(result);
    result += question && !negativeStatement ? '?' : '.';
  }
  return result;
}

String _capital(String value) =>
    value.isEmpty ? value : value[0].toUpperCase() + value.substring(1);

// Only exact or narrow, meaning-preserving sample matches receive a bundled
// Chinese translation. Every other draft is translated by the real adapter.
(int, String, String, String) suggestDraft(String raw) {
  final cleaned = cleanDraft(raw);
  final key = cleaned.toLowerCase().replaceFirst(RegExp(r'[.!?]+$'), '');
  final index = _patterns.indexWhere((r) => r.hasMatch(key));
  if (cleaned.endsWith('!') && index != 5) return (2, cleaned, '', '');
  if (index >= 0) return _replies[index];
  return (2, cleaned, '', '');
}

const _replies = [
  (
    2,
    'Tôi học tiếng Trung được một năm rồi.',
    '我学汉语一年了。',
    'Wǒ xué Hànyǔ yì nián le.',
  ),
  (
    2,
    'Tôi thấy hơi khó, nhất là phát âm.',
    '我觉得有点难，尤其是发音。',
    'Wǒ juéde yǒudiǎn nán, yóuqí shì fāyīn.',
  ),
  (
    2,
    'Bạn nói chậm hơn một chút được không?',
    '可以说慢一点吗？',
    'Kěyǐ shuō màn yìdiǎn ma?',
  ),
  (
    2,
    'Bạn nói lại một lần nữa được không?',
    '可以再说一遍吗？',
    'Kěyǐ zài shuō yí biàn ma?',
  ),
  (2, 'Đợi tôi một chút nhé.', '等我一下吧。', 'Děng wǒ yíxià ba.'),
  (2, 'Cảm ơn bạn đã giúp tôi!', '谢谢你的帮助！', 'Xièxie nǐ de bāngzhù!'),
];

final _patterns = [
  _rx(r'^tôi (?:đã )?học tiếng trung (?:được )?(?:1|một) năm(?: rồi)?$'),
  _rx(r'^(?:tôi thấy )?hơi khó, (?:nhất là|đặc biệt là) phát âm$'),
  _rx(
    r'^(?:bạn )?(?:có thể )?nói chậm(?: hơn)? (?:một |1 )?chút(?: được không| nhé| nha)?$',
  ),
  _rx(r'^(?:bạn )?(?:có thể )?nói lại(?: một lần nữa| được không| nhé| nha)?$'),
  _rx(r'^(?:vui lòng |bạn )?(?:đợi|chờ) tôi (?:một |1 )?chút(?: nhé)?$'),
  _rx(r'^cảm ơn bạn đã giúp tôi$'),
];
