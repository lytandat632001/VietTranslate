import 'phrases.dart';
import 'package:material_ui/material_ui.dart';
import '../../l10n/strings.dart';

class Chat extends StatefulWidget {
  const Chat({
    super.key,
    required this.initial,
    required this.pair,
    required this.mine,
    required this.other,
    required this.onBack,
  });
  final String initial, pair;
  final int mine, other;
  final VoidCallback onBack;
  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> {
  late final draft = TextEditingController(text: widget.initial);
  final messages = <String>[];
  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  Future<void> pick() async {
    final value = await choosePhrase(context, widget.mine, widget.other);
    if (!mounted || value == null) return;
    final text = [if (draft.text.isNotEmpty) draft.text, value].join(' ');
    draft.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void send() {
    if (draft.text.trim().isEmpty) return;
    setState(() => messages.insert(0, draft.text));
    draft.clear();
  }

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context)!;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: widget.onBack),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.live, style: Theme.of(context).textTheme.titleMedium),
            Text(
              widget.pair,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                t.unavailable,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            Expanded(
              child: messages.isEmpty
                  ? Center(
                      child: TextButton.icon(
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: Text(t.phrases),
                        onPressed: pick,
                      ),
                    )
                  : ListView.builder(
                      reverse: true,
                      itemCount: messages.length,
                      itemBuilder: (_, i) => Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          margin: const EdgeInsets.all(8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: SelectableText(
                            messages[i],
                            style: TextStyle(color: colors.onPrimary),
                          ),
                        ),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  IconButton(
                    tooltip: t.phrases,
                    onPressed: pick,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                  Expanded(
                    child: TextField(
                      controller: draft,
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: t.reply,
                        filled: true,
                        fillColor: colors.surface,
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
    );
  }
}
