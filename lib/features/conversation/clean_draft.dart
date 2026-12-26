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
  v = v.replaceFirstMapped(
    RegExp(
      r'^(bạn|anh|chị|em) (gửi|kiểm tra|xem|gọi|báo|nhắn) (.+?) (?:nhé|nha)[.!]?$',
      caseSensitive: false,
    ),
    (m) => '${m[1]} có thể ${m[2]} ${m[3]} được không?',
  );
  v = v[0].toUpperCase() + v.substring(1);
  if (RegExp(r'[\p{L}\d]$', unicode: true).hasMatch(v)) {
    v +=
        RegExp(
          r' (không|chưa|bao lâu|như thế nào|lúc nào|mấy giờ|ở đâu|tại sao)$',
          caseSensitive: false,
        ).hasMatch(v)
        ? '?'
        : '.';
  }
  return v;
}
