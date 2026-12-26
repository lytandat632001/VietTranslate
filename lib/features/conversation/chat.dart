import 'package:material_ui/material_ui.dart';
import '../../l10n/strings.dart';

class Chat extends StatefulWidget {
  const Chat({super.key, required this.blue, required this.onBack});
  final bool blue;
  final VoidCallback onBack;
  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> {
  final draft = TextEditingController();
  final messages = <String>[];
  @override
  void dispose() {
    draft.dispose();
    super.dispose();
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
        title: Text(t.live),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(t.unavailable),
            ),
            Expanded(
              child: ListView.builder(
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
                    child: Text(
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
