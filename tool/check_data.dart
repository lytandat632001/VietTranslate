import '../lib/features/storage/local_data.dart';
import '../lib/features/conversation/domain/speech_groups.dart';

void main() {
  final s = LocalData();
  s.lists.add(
    WordList(
      id: '1',
      name: 'IT',
      from: 'zh-Hans',
      to: 'vi',
      words: [WordEntry(id: '2', original: '网络', translation: 'Mạng')],
    ),
  );
  final d = LocalData.decode(s.encode());
  if (d.lookup('vi', 'zh-Hans', 'mạng') != '网络') throw StateError('lookup');
  final group = SpeechGroups(const Duration(seconds: 10));
  final a = group.update(0, '你好', false, Duration.zero)!;
  final b = group.update(0, '你好', true, const Duration(seconds: 1))!;
  group.newEngineSession();
  final c = group.update(0, '请问', true, const Duration(seconds: 2))!;
  final e = group.update(1, '再见', true, const Duration(seconds: 12))!;
  if (a.id != b.id || b.id != c.id || c.id == e.id || c.text != '你好 请问')
    throw StateError('grouping');
  final chat = SavedChat(
    id: '1',
    createdAt: DateTime.now(),
    from: 'zh-Hans',
    to: 'vi',
    messages: [
      ChatEntry(
        id: '1',
        role: 'peer',
        text: '你好?',
        finalText: '你好',
        interim: true,
      ),
    ],
  );
  if (!s.saveChat(chat) ||
      LocalData.decode(s.encode()).chats.single.messages.single.text != '你好')
    throw StateError('history');
}
