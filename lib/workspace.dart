import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'l10n/strings.dart';
import 'features/conversation/chat.dart';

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
  bool blue = true, chat = false;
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
        child: Chat(blue: blue, onBack: () => setState(() => chat = false)),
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
                  Icon(
                    Icons.graphic_eq_rounded,
                    size: 44,
                    color: theme.colorScheme.primary,
                  ),
                  Text(
                    t.live,
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  picker(t.speaker, source, {
                    'auto': t.auto,
                    ...names,
                  }, (s) => source = s),
                  picker(t.mine, target, names, (s) {
                    target = s;
                    if (source == s) source = 'auto';
                  }),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: source == target
                        ? null
                        : () => setState(() => chat = true),
                    icon: const Icon(Icons.forum_outlined),
                    label: Text(t.start),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.auto_awesome),
              title: const Text('Blue AI'),
              subtitle: Text(t.refine),
              value: blue,
              onChanged: (v) => setState(() => blue = v),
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
          for (final word in const [
            'IP · Địa chỉ IP · IP 地址',
            'Network cable · Dây mạng · 网线',
            'Printer · Máy in · 打印机',
          ])
            if (word.toLowerCase().contains(query.trim().toLowerCase()))
              ListTile(title: Text(word)),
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
              elevation: 3,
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
    decoration: InputDecoration(labelText: label),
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
