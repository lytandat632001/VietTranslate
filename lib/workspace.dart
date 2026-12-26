import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'l10n/strings.dart';
import 'features/conversation/chat.dart';
import 'features/conversation/phrases.dart';

const languages = {
  'vi': Locale('vi'),
  'en': Locale('en'),
  'zh-Hans': Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  'zh-Hant': Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  'ja': Locale('ja'),
  'ko': Locale('ko'),
};
const names = {
  'vi': 'Tiếng Việt',
  'en': 'English',
  'zh-Hans': '简体中文',
  'zh-Hant': '繁體中文',
  'ja': '日本語',
  'ko': '한국어',
};
final languageProvider = StateProvider<String?>((_) => null);
final darkProvider = StateProvider<bool?>((_) => null);

class LocaleMenu extends ConsumerWidget {
  const LocaleMenu({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => DropdownButton<String>(
    value: Localizations.localeOf(context).toLanguageTag(),
    items: names.entries
        .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
        .toList(),
    onChanged: (v) async {
      if (v == null) return;
      ref.read(languageProvider.notifier).state = v;
      (await SharedPreferences.getInstance()).setString('locale', v);
    },
  );
}

class Workspace extends ConsumerStatefulWidget {
  const Workspace({super.key, required this.logout});
  final Future<void> Function() logout;
  @override
  ConsumerState<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends ConsumerState<Workspace> {
  int tab = 0;
  bool chat = false, savedOnly = false;
  final saved = <String>{};
  final words = const [
    'IP · Địa chỉ IP · IP 地址',
    'Network cable · Dây mạng · 网线',
    'Printer · Máy in · 打印机',
    'Router · Bộ định tuyến · 路由器',
    'Password · Mật khẩu · 密码',
    'Server · Máy chủ · 服务器',
  ];
  String initial = '';
  void openChat([String value = '']) => setState(() {
    initial = value;
    chat = true;
  });
  Future<void> pick() async {
    final v = await choosePhrase(
      context,
      names.keys.toList().indexOf(target),
      names.keys.toList().indexOf(source),
    );
    if (mounted && v != null) openChat(v);
  }

  String source = 'auto', target = 'vi', query = '';
  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context)!;
    final theme = Theme.of(context);
    final titles = [t.home, t.history, t.dictionary, t.settings];
    const icons = [
      Icons.home_outlined,
      Icons.history,
      Icons.menu_book_outlined,
      Icons.settings_outlined,
    ];
    if (chat) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => chat = false);
        },
        child: Chat(
          initial: initial,
          pair: "${names[source] ?? t.auto}  →  ${names[target]}",
          mine: names.keys.toList().indexOf(target),
          other: names.keys.toList().indexOf(source),
          onBack: () => setState(() => chat = false),
        ),
      );
    }
    final page = switch (tab) {
      0 => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: theme.colorScheme.secondaryContainer,
                        child: Icon(
                          Icons.graphic_eq_rounded,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          t.live,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  picker(t.speaker, source, {
                    'auto': t.auto,
                    ...names,
                  }, (s) => source = s),
                  const SizedBox(height: 12),
                  picker(t.mine, target, names, (s) {
                    target = s;
                    if (source == s) source = 'auto';
                  }),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: source == target ? null : () => openChat(),
                    icon: const Icon(Icons.forum_outlined),
                    label: Text(t.start),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final entry in [
                (
                  Icons.chat_bubble_outline_rounded,
                  t.phrases,
                  source == target ? null : pick,
                ),
                (
                  Icons.menu_book_rounded,
                  t.dictionary,
                  () => setState(() => tab = 2),
                ),
              ])
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: entry.$2 == t.phrases ? 6 : 0,
                      left: entry.$2 == t.dictionary ? 6 : 0,
                    ),
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: entry.$3,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(entry.$1, color: theme.colorScheme.primary),
                              const SizedBox(height: 10),
                              Text(entry.$2, style: theme.textTheme.titleSmall),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: Icon(
                Icons.auto_awesome,
                color: theme.colorScheme.primary,
              ),
              title: Text(
                'Blue AI',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              subtitle: Text(t.refine),
              trailing: Icon(
                Icons.cloud_off_outlined,
                semanticLabel: t.offline,
              ),
              onTap: () => ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(t.unavailable))),
            ),
          ),
        ],
      ),
      1 => Center(child: Text(t.empty)),
      2 => Column(
        children: [
          TextFormField(
            initialValue: query,
            decoration: InputDecoration(
              labelText: t.search,
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => query = v),
          ),
          Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilterChip(
                label: Text(t.saved),
                selected: savedOnly,
                onSelected: (v) => setState(() => savedOnly = v),
              ),
              Text(t.localOnly, style: theme.textTheme.bodySmall),
            ],
          ),
          for (final word in words.where(
            (w) =>
                (!savedOnly || saved.contains(w)) &&
                w.toLowerCase().contains(query.trim().toLowerCase()),
          ))
            ListTile(
              title: SelectableText(word),
              trailing: IconButton(
                tooltip: t.saved,
                isSelected: saved.contains(word),
                selectedIcon: const Icon(Icons.bookmark),
                icon: const Icon(Icons.bookmark_border),
                onPressed: () => setState(() {
                  if (!saved.add(word)) saved.remove(word);
                }),
              ),
            ),
          if (!words.any(
            (w) =>
                (!savedOnly || saved.contains(w)) &&
                w.toLowerCase().contains(query.trim().toLowerCase()),
          ))
            Text(t.empty),
        ],
      ),
      _ => Card(
        child: Column(
          children: [
            ListTile(
              title: Text(t.language),
              subtitle: const Align(
                alignment: Alignment.centerLeft,
                child: LocaleMenu(),
              ),
            ),
            SwitchListTile(
              title: Text(t.dark),
              value: theme.brightness == Brightness.dark,
              onChanged: (v) async {
                ref.read(darkProvider.notifier).state = v;
                (await SharedPreferences.getInstance()).setBool('dark', v);
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(t.logout),
              onTap: widget.logout,
            ),
          ],
        ),
      ),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(tab == 0 ? 'Viet Translate' : titles[tab]),
        leading: tab == 0
            ? const Icon(Icons.translate)
            : BackButton(onPressed: () => setState(() => tab = 0)),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [page],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(14),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Material(
              color: theme.colorScheme.surface,
              elevation: 5,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Row(
                  children: [
                    for (int i = 0; i < 4; i++)
                      Expanded(
                        flex: i == tab ? 2 : 1,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            backgroundColor: i == tab
                                ? theme.colorScheme.secondaryContainer
                                : null,
                          ),
                          onPressed: () => setState(() => tab = i),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                icons[i],
                                semanticLabel: i == tab ? null : titles[i],
                              ),
                              if (i == tab)
                                Flexible(
                                  child: Text(
                                    ' ${titles[i]}',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                            ],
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
    );
  }

  Widget picker(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> update,
  ) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      floatingLabelBehavior: FloatingLabelBehavior.always,
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        isDense: true,
        items: options.entries
            .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
            .toList(),
        onChanged: (v) {
          if (v != null) setState(() => update(v));
        },
      ),
    ),
  );
}
