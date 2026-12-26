import 'package:material_ui/material_ui.dart';
import '../../l10n/strings.dart';
import 'voice.dart' if (dart.library.js_interop) 'voice_web.dart';

class Example extends StatelessWidget {
  const Example({super.key, required this.rate, required this.blue});
  final double rate;
  final bool blue;
  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context)!;
    final c = Theme.of(context).colorScheme;
    Widget line(String text, String lang) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SelectableText(
            text,
            style: TextStyle(
              fontSize: lang == 'zh-CN' ? 16 : 14,
              fontWeight: lang == 'zh-CN' ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
        IconButton(
          tooltip: t.listen,
          iconSize: 17,
          visualDensity: VisualDensity.compact,
          onPressed: () => speak(text, lang, rate, () {
            if (context.mounted) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(t.offline)));
            }
          }),
          icon: Icon(Icons.volume_up_outlined, color: c.primary),
        ),
      ],
    );
    Widget bubble(int type, String a, [String b = '', String p = '']) => Align(
      alignment: type == 0 ? Alignment.centerLeft : Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: type == 0 ? 0.85 : 0.91,
        child: Align(
          alignment: type == 0 ? Alignment.centerLeft : Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.only(bottom: 7),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: type == 0
                  ? c.surface
                  : type == 1
                  ? c.primary
                  : c.secondaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: type == 1
                ? Text(a, style: TextStyle(color: c.onPrimary))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        type == 0
                            ? '${t.speaker} · 中文'
                            : '✧ Blue · ${t.suggest}',
                        style: TextStyle(
                          color: c.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      line(a, type == 0 ? 'zh-CN' : 'vi-VN'),
                      if (type == 2) const Divider(height: 1),
                      line(b, type == 0 ? 'vi-VN' : 'zh-CN'),
                      if (p.isNotEmpty)
                        Text(
                          p,
                          style: TextStyle(fontSize: 13, color: c.primary),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        bubble(0, '你学汉语多久了？', 'Bạn học tiếng Trung bao lâu rồi?'),
        bubble(1, 'Tôi học được một năm rồi.'),
        if (blue)
          bubble(
            2,
            'Tôi đã học tiếng Trung được một năm.',
            '我学汉语一年了。',
            'Wǒ xué Hànyǔ yì nián le.',
          ),
        bubble(0, '你觉得汉语难学吗？', 'Bạn thấy tiếng Trung có khó học không?'),
        bubble(1, 'Hơi khó, nhất là phát âm.'),
        if (blue)
          bubble(
            2,
            'Tôi thấy hơi khó, đặc biệt là phát âm.',
            '我觉得有点难，特别是发音。',
            'Wǒ juéde yǒudiǎn nán, tèbié shì fāyīn.',
          ),
        bubble(
          0,
          '没关系，我们可以慢慢说。',
          'Không sao, chúng ta có thể nói chuyện từ từ.',
        ),
      ],
    );
  }
}
