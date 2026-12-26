import 'package:material_ui/material_ui.dart';
import '../../l10n/strings.dart';
import '../conversation/voice.dart'
    if (dart.library.js_interop) '../conversation/voice_web.dart';
import 'local_data.dart';

const speechLocales = {
  'vi': 'vi-VN',
  'en': 'en-US',
  'zh-Hans': 'zh-CN',
  'zh-Hant': 'zh-TW',
  'ja': 'ja-JP',
  'ko': 'ko-KR',
};

Future<bool> confirmRemove(BuildContext context, String title) async {
  final t = Strings.of(context)!;
  return await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text('${t.delete}: $title?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(t.delete),
            ),
          ],
        ),
      ) ??
      false;
}

class DictionaryPanel extends StatefulWidget {
  const DictionaryPanel({
    super.key,
    required this.data,
    required this.names,
    required this.changed,
    required this.rate,
  });
  final LocalData data;
  final Map<String, String> names;
  final VoidCallback changed;
  final double rate;
  @override
  State<DictionaryPanel> createState() => _DictionaryPanelState();
}

class _DictionaryPanelState extends State<DictionaryPanel> {
  String? selected;
  String query = '';
  Future<void> listEditor([WordList? list]) async {
    final t = Strings.of(context)!;
    final form = GlobalKey<FormState>();
    final name = TextEditingController(text: list?.name);
    String from = list?.from ?? 'en', to = list?.to ?? 'vi';
    final result = await showDialog<WordList>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, change) => AlertDialog(
          title: Text(list == null ? t.newList : t.edit),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: name,
                    decoration: InputDecoration(labelText: t.listName),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? t.listName : null,
                  ),
                  for (final entry in [(t.fromLang, from), (t.toLang, to)])
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: entry.$2,
                      decoration: InputDecoration(labelText: entry.$1),
                      items: widget.names.entries
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                          )
                          .toList(),
                      onChanged: list != null
                          ? null
                          : (v) => change(() {
                              if (v != null) {
                                if (entry.$1 == t.fromLang)
                                  from = v;
                                else
                                  to = v;
                              }
                            }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(t.cancel),
            ),
            FilledButton(
              onPressed: from == to
                  ? null
                  : () {
                      if (form.currentState!.validate())
                        Navigator.pop(
                          c,
                          WordList(
                            id: list?.id ?? localId(),
                            name: name.text.trim(),
                            from: from,
                            to: to,
                            words: list?.words,
                          ),
                        );
                    },
              child: Text(t.save),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    if (!mounted || result == null) return;
    setState(() {
      if (list != null) widget.data.lists.remove(list);
      widget.data.lists.add(result);
      selected = result.id;
    });
    widget.changed();
  }

  Future<void> wordEditor(WordList list, [WordEntry? word]) async {
    final t = Strings.of(context)!;
    final form = GlobalKey<FormState>();
    final controls = [
      TextEditingController(text: word?.original),
      TextEditingController(text: word?.translation),
      TextEditingController(text: word?.reading),
      TextEditingController(text: word?.note),
    ];
    final result = await showDialog<WordEntry>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(word == null ? t.addWord : t.edit),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, label) in [
                  '${t.originalWord} · ${widget.names[list.from]}',
                  '${t.meaning} · ${widget.names[list.to]}',
                  t.reading,
                  t.note,
                ].indexed)
                  TextFormField(
                    controller: controls[i],
                    decoration: InputDecoration(labelText: label),
                    validator: (v) =>
                        i < 2 && (v == null || v.trim().isEmpty) ? label : null,
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(t.cancel)),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate())
                Navigator.pop(
                  c,
                  WordEntry(
                    id: word?.id ?? localId(),
                    original: controls[0].text.trim(),
                    translation: controls[1].text.trim(),
                    reading: controls[2].text.trim(),
                    note: controls[3].text.trim(),
                  ),
                );
            },
            child: Text(t.save),
          ),
        ],
      ),
    );
    for (final c in controls) c.dispose();
    if (!mounted || result == null) return;
    setState(() {
      if (word != null) list.words.remove(word);
      list.words.add(result);
    });
    widget.changed();
  }

  void play(String text, String lang) {
    speak(text, speechLocales[lang] ?? lang, widget.rate, () {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(Strings.of(context)!.offline)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context)!;
    final lists = widget.data.lists;
    final current = lists.where((l) => l.id == selected).firstOrNull;
    final q = query.trim().toLowerCase();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.localStorageOnly),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => listEditor(),
          icon: const Icon(Icons.create_new_folder_outlined),
          label: Text(t.newList),
        ),
        const SizedBox(height: 12),
        for (final list in lists)
          Card(
            child: ListTile(
              leading: Icon(
                list.id == selected ? Icons.folder_open : Icons.folder_outlined,
              ),
              title: Text(list.name),
              subtitle: Text(
                '${widget.names[list.from]} → ${widget.names[list.to]} · ${list.words.length}',
              ),
              onTap: () => setState(() => selected = list.id),
              trailing: PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'edit') {
                    await listEditor(list);
                  } else if (await confirmRemove(context, list.name) &&
                      mounted) {
                    setState(() {
                      lists.remove(list);
                      if (selected == list.id) selected = null;
                    });
                    widget.changed();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text(t.edit)),
                  PopupMenuItem(value: 'delete', child: Text(t.delete)),
                ],
              ),
            ),
          ),
        if (lists.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Center(child: Text(t.empty)),
          ),
        if (current != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => wordEditor(current),
            icon: const Icon(Icons.add),
            label: Text(t.addWord),
          ),
          const SizedBox(height: 8),
          TextField(
            onChanged: (v) => setState(() => query = v),
            decoration: InputDecoration(
              labelText: t.search,
              prefixIcon: const Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 8),
          for (final w in current.words.where(
            (w) => [
              w.original,
              w.translation,
              w.reading,
              w.note,
            ].any((s) => s.toLowerCase().contains(q)),
          ))
            Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            w.original,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: t.listen,
                          onPressed: () => play(w.original, current.from),
                          icon: const Icon(Icons.volume_up_outlined),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (v) async {
                            if (v == 'edit') {
                              await wordEditor(current, w);
                            } else if (await confirmRemove(
                                  context,
                                  w.original,
                                ) &&
                                mounted) {
                              setState(() => current.words.remove(w));
                              widget.changed();
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 'edit', child: Text(t.edit)),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(t.delete),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (w.reading.isNotEmpty) Text(w.reading),
                    Row(
                      children: [
                        Expanded(child: SelectableText(w.translation)),
                        IconButton(
                          tooltip: t.listen,
                          onPressed: () => play(w.translation, current.to),
                          icon: const Icon(Icons.volume_up_outlined),
                        ),
                      ],
                    ),
                    if (w.note.isNotEmpty) Text(w.note),
                  ],
                ),
              ),
            ),
          if (current.words.isEmpty) Text(t.empty),
        ],
      ],
    );
  }
}

class HistoryPanel extends StatefulWidget {
  const HistoryPanel({
    super.key,
    required this.data,
    required this.names,
    required this.changed,
  });
  final LocalData data;
  final Map<String, String> names;
  final VoidCallback changed;
  @override
  State<HistoryPanel> createState() => _HistoryPanelState();
}

class _HistoryPanelState extends State<HistoryPanel> {
  String query = '';
  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context)!;
    final chats = widget.data.chats
        .where(
          (c) => c.messages.any(
            (m) => '${m.text} ${m.translation}'.toLowerCase().contains(
              query.toLowerCase(),
            ),
          ),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.localStorageOnly),
        SwitchListTile(
          title: Text(t.remember),
          value: widget.data.remember,
          onChanged: (v) {
            setState(() => widget.data.remember = v);
            widget.changed();
          },
        ),
        TextField(
          decoration: InputDecoration(
            labelText: t.search,
            prefixIcon: const Icon(Icons.search),
          ),
          onChanged: (v) => setState(() => query = v),
        ),
        const SizedBox(height: 12),
        if (chats.isEmpty) Center(child: Text(t.empty)),
        for (final chat in chats)
          Card(
            child: ListTile(
              title: Text(
                chat.messages.first.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${widget.names[chat.from] ?? t.auto} → ${widget.names[chat.to]}\n${chat.createdAt.toLocal().toString().substring(0, 16)} · ${chat.messages.length}',
              ),
              trailing: IconButton(
                tooltip: t.delete,
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (await confirmRemove(context, t.history) && mounted) {
                    setState(() => widget.data.chats.remove(chat));
                    widget.changed();
                  }
                },
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => Scaffold(
                    appBar: AppBar(title: Text(t.history)),
                    body: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final m in chat.messages)
                          Align(
                            alignment: m.role == 'peer'
                                ? Alignment.centerLeft
                                : Alignment.centerRight,
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      m.role == 'blue'
                                          ? m.refinementSource == 'ai'
                                                ? 'Blue · ${t.suggest}'
                                                : 'Blue · ${t.demoBlue}'
                                          : m.role == 'peer'
                                          ? t.peer
                                          : t.mine,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelMedium,
                                    ),
                                    SelectableText(m.text),
                                    if (m.translation.isNotEmpty)
                                      SelectableText(m.translation),
                                    if (m.reading.isNotEmpty) Text(m.reading),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
