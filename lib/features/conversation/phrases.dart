import 'package:material_ui/material_ui.dart';
import '../../l10n/strings.dart';

const phrases = [
  [
    'Bạn có thể nói chậm hơn một chút được không?',
    'Could you speak a little more slowly?',
    '可以说慢一点吗？',
    '可以說慢一點嗎？',
    'もう少しゆっくり話していただけますか？',
    '조금만 더 천천히 말씀해 주시겠어요?',
  ],
  [
    'Bạn có thể nhắc lại được không?',
    'Could you repeat that?',
    '可以再说一遍吗？',
    '可以再說一遍嗎？',
    'もう一度お願いします。',
    '다시 말씀해 주시겠어요?',
  ],
  [
    'Vui lòng đợi tôi một chút.',
    'Please give me a moment.',
    '请稍等一下。',
    '請稍等一下。',
    '少々お待ちください。',
    '잠시만 기다려 주세요.',
  ],
  [
    'Cảm ơn bạn đã giúp tôi!',
    'Thank you for your help!',
    '谢谢你的帮助！',
    '謝謝你的幫助！',
    '助けていただきありがとうございます。',
    '도와주셔서 감사합니다.',
  ],
];
Future<String?> choosePhrase(
  BuildContext context,
  int mine,
  int other, {
  bool readOnly = false,
}) => showModalBottomSheet<String>(
  context: context,
  showDragHandle: true,
  useSafeArea: true,
  builder: (ctx) => SafeArea(
    child: ListView(
      shrinkWrap: true,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            Strings.of(ctx)!.phrases,
            style: Theme.of(ctx).textTheme.titleLarge,
          ),
        ),
        for (final p in phrases)
          ListTile(
            title: Text(p[mine]),
            subtitle: other < 0 ? null : SelectableText(p[other]),
            trailing: readOnly ? null : const Icon(Icons.add_rounded),
            onTap: readOnly ? null : () => Navigator.pop(ctx, p[mine]),
          ),
      ],
    ),
  ),
);
