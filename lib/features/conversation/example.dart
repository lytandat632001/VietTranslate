import 'dart:async';
import 'phrases.dart';
import 'clean_draft.dart';
import '../../theme.dart';
import 'package:material_ui/material_ui.dart';
import '../../l10n/strings.dart';
import 'voice.dart' if (dart.library.js_interop) 'voice_web.dart';

typedef _Turn = (int, String, String, String);
const _questions = [
  (0, '你学汉语多久了？', 'Bạn học tiếng Trung bao lâu rồi?', ''),
  (0, '你觉得汉语难学吗？', 'Bạn thấy tiếng Trung có khó học không?', ''),
  (0, '没关系，我们可以慢慢说。', 'Không sao, chúng ta có thể nói chuyện từ từ.', ''),
  (0, '你想练习什么？', 'Bạn muốn luyện tập gì?', ''),
  (0, '我们明天再练习吧。', 'Ngày mai chúng ta luyện tiếp nhé.', ''),
];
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
  RegExp(
    r'^(?:tôi|mình) (?:đã )?học tiếng trung (?:được )?(?:1|một) năm(?: rồi)?$',
  ),
  RegExp(r'^(?:tôi thấy )?hơi khó, (?:nhất là|đặc biệt là) phát âm$'),
  RegExp(
    r'^(?:bạn )?(?:có thể )?nói chậm(?: hơn)? (?:một |1 )?chút(?: được không| nhé| nha)?$',
  ),
  RegExp(r'^(?:bạn )?(?:có thể )?(?:nói|nhắc) lại(?: được không| nhé| nha)?$'),
  RegExp(r'^(?:vui lòng |bạn )?(?:đợi|chờ) tôi (?:một |1 )?chút(?: nhé)?$'),
  RegExp(r'^cảm ơn bạn đã giúp tôi$'),
];

class Example extends StatefulWidget {
  const Example({
    super.key,
    required this.rate,
    required this.blue,
    required this.gap,
  });
  final double rate;
  final bool blue;
  final int gap;
  @override
  State<Example> createState() => _ExampleState();
}

class _ExampleState extends State<Example> {
  final draft = TextEditingController();
  final turns = <_Turn>[_questions.first];
  int next = 1, seconds = 0;
  bool paused = false;
  Brightness? mode;
  Timer? timer;
  void run() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (paused) return;
      setState(() {
        if (++seconds >= widget.gap) {
          seconds = 0;
          turns.insert(0, _questions[next++]);
          if (next == _questions.length) timer.cancel();
        }
      });
    });
  }

  @override
  void initState() {
    super.initState();
    run();
  }

  @override
  void dispose() {
    timer?.cancel();
    stopVoice();
    draft.dispose();
    super.dispose();
  }

  void send() {
    final raw = draft.text;
    if (raw.trim().isEmpty) return;
    final v = cleanDraft(raw);
    final key = v.toLowerCase().replaceFirst(RegExp(r'[.!?]+$'), '');
    final index = _patterns.indexWhere((r) => r.hasMatch(key));
    setState(() {
      turns.insert(0, (1, raw, '', ''));
      if (widget.blue) {
        turns.insert(0, index < 0 ? (2, v, '', '') : _replies[index]);
      }
    });
    draft.clear();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: appTheme(mode ?? Theme.of(context).brightness),
    child: Builder(builder: screen),
  );
  Widget screen(BuildContext context) {
    final t = Strings.of(context)!;
    final c = Theme.of(context).colorScheme;
    final done = next == _questions.length;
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
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 36, height: 34),
          style: IconButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            minimumSize: Size.zero,
          ),
          onPressed: () => speak(text, lang, widget.rate, () {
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
            margin: const EdgeInsets.only(bottom: 5),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: type == 0
                  ? c.surface
                  : type == 1
                  ? c.primary
                  : c.secondaryContainer,
              borderRadius: BorderRadius.circular(14).copyWith(
                topLeft: type == 0 ? const Radius.circular(4) : null,
                topRight: type != 0 ? const Radius.circular(4) : null,
              ),
            ),
            child: type == 1
                ? Text(a, style: TextStyle(color: c.onPrimary))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        type == 0 ? '${t.peer} · 中文' : '✧ Blue · ${t.demoBlue}',
                        style: TextStyle(
                          color: c.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      line(a, type == 0 ? 'zh-CN' : 'vi-VN'),
                      if (b.isEmpty)
                        Text(
                          t.offline,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (type == 2 && b.isNotEmpty) const Divider(height: 1),
                      if (b.isNotEmpty) line(b, type == 0 ? 'vi-VN' : 'zh-CN'),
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
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).closeButtonTooltip,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Viet Translate',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                          Text(
                            t.sample,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: t.appearance,
                      onPressed: () => setState(
                        () => mode = c.brightness == Brightness.light
                            ? Brightness.dark
                            : Brightness.light,
                      ),
                      icon: Icon(
                        c.brightness == Brightness.light
                            ? Icons.dark_mode_outlined
                            : Icons.light_mode_outlined,
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: Row(
                    children: [
                      for (final lang in ['CN  中文', 'VN  Tiếng Việt']) ...[
                        if (lang.startsWith('VN'))
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Icon(Icons.arrow_forward, size: 16),
                          ),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              lang,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                    itemCount: turns.length,
                    itemBuilder: (_, i) {
                      final m = turns[i];
                      return bubble(m.$1, m.$2, m.$3, m.$4);
                    },
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Row(
                    children: [
                      Icon(Icons.mic_none_rounded, size: 17, color: c.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          done
                              ? t.sample
                              : paused
                              ? t.pauseDemo
                              : t.sim,
                          style: TextStyle(
                            color: c.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (!done)
                        Text(
                          '$seconds / ${widget.gap} s',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      IconButton(
                        tooltip: done
                            ? t.again
                            : paused
                            ? t.resumeDemo
                            : t.pauseDemo,
                        onPressed: () => setState(() {
                          if (done) {
                            next = 1;
                            seconds = 0;
                            turns.insert(0, _questions.first);
                            run();
                          } else {
                            paused = !paused;
                          }
                        }),
                        icon: Icon(
                          done
                              ? Icons.replay
                              : paused
                              ? Icons.play_arrow
                              : Icons.pause,
                          size: 19,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 8, 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: t.phrases,
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () async {
                          final v = await choosePhrase(context, 0, 2);
                          if (mounted && v != null) {
                            draft.text = [
                              if (draft.text.isNotEmpty) draft.text,
                              v,
                            ].join(' ');
                          }
                        },
                      ),
                      Expanded(
                        child: TextField(
                          controller: draft,
                          minLines: 1,
                          maxLines: 4,
                          decoration: InputDecoration(
                            hintText: t.reply,
                            fillColor: c.surface,
                            isDense: true,
                          ),
                        ),
                      ),
                      IconButton.filled(
                        tooltip: t.send,
                        onPressed: send,
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
