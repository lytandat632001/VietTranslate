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
  bool blue = true, remember = false;
  double gap = 10, rate = 1;
  final history = <String>[];
  String source = 'auto', target = 'vi', query = '';
  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context)!;
    final theme = Theme.of(context);
    final titles = [
      t.home,
      t.history,
      t.dictionary,
      t.settings,
      t.translateText,
    ];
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
          gap: gap.round(),
          initial: initial,
          blue: blue,
          rate: rate,
          onSend: (v) {
            if (remember) history.insert(0, v);
          },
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
          Row(
            children: [
              const SizedBox(width: 8),
              Icon(Icons.translate, size: 19, color: theme.colorScheme.primary),
              const SizedBox(width: 18),
              Expanded(
                child: Text(
                  'Viet Translate',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.graphic_eq_rounded,
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          t.live,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  picker(t.speaker, source, {
                    'auto': t.auto,
                    ...names,
                  }, (s) => source = s),
                  const Divider(height: 1),
                  picker(t.mine, target, names, (s) {
                    target = s;
                    if (source == s) source = 'auto';
                  }),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: source == target ? null : () => openChat(),
                    icon: const Icon(Icons.mic_none_rounded, size: 19),
                    label: Text(
                      t.start,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              secondary: CircleAvatar(
                radius: 17,
                backgroundColor: theme.colorScheme.secondaryContainer,
                child: Icon(
                  Icons.auto_awesome_outlined,
                  color: theme.colorScheme.primary,
                  size: 17,
                ),
              ),
              title: Text(
                'Blue AI',
                style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                '${t.refine} · ${t.offline}',
                style: theme.textTheme.bodySmall,
              ),
              value: blue,
              onChanged: (v) {
                setState(() => blue = v);
                if (v) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(t.unavailable)));
                }
              },
            ),
          ),
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < 2; i++) ...[
                    if (i == 1) const VerticalDivider(width: 1),
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => tab = i == 0 ? 4 : 2),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 18,
                            horizontal: 4,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                i == 0
                                    ? Icons.description_outlined
                                    : Icons.menu_book_outlined,
                                size: 20,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(height: 9),
                              Text(
                                i == 0 ? t.translateText : t.dictionary,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      4 => Column(
        children: [
          TextField(
            minLines: 4,
            maxLines: 9,
            decoration: InputDecoration(hintText: t.translateText),
          ),
          const SizedBox(height: 12),
          Text(t.unavailable),
        ],
      ),
      1 =>
        history.isEmpty
            ? Center(child: Text(t.empty))
            : Column(
                children: [
                  Text(t.localOnly),
                  for (final v in history) ListTile(title: SelectableText(v)),
                ],
              ),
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
      _ => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          section(t.appearance),
          Card(
            child: Column(
              children: [
                ListTile(
                  title: Text(t.appearance),
                  trailing: DropdownButton<int>(
                    value: switch (ref.watch(darkProvider)) {
                      null => 0,
                      false => 1,
                      true => 2,
                    },
                    items: [
                      for (final (i, v) in [t.system, t.light, t.dark].indexed)
                        DropdownMenuItem(value: i, child: Text(v)),
                    ],
                    onChanged: (i) async {
                      final v = i == 0 ? null : i == 2;
                      ref.read(darkProvider.notifier).state = v;
                      final prefs = await SharedPreferences.getInstance();
                      if (v == null) {
                        await prefs.remove('dark');
                      } else {
                        await prefs.setBool('dark', v);
                      }
                    },
                  ),
                ),
                ListTile(
                  title: Text(t.language),
                  subtitle: const Align(
                    alignment: Alignment.centerLeft,
                    child: LocaleMenu(),
                  ),
                ),
              ],
            ),
          ),
          section(t.sound),
          control(
            t.gap,
            '${gap.round()} s',
            gap,
            2,
            20,
            18,
            (v) => setState(() => gap = v),
          ),
          const SizedBox(height: 10),
          control(
            t.speed,
            '${rate.toStringAsFixed(1)}×',
            rate,
            .5,
            2,
            15,
            (v) => setState(() => rate = v),
          ),
          const SizedBox(height: 10),
          Card(
            child: ListTile(
              title: const Text('AI Provider'),
              subtitle: Text(t.offline),
              trailing: const Icon(Icons.cloud_off_outlined),
            ),
          ),
          section(t.privacy),
          Card(
            child: SwitchListTile(
              title: Text(t.remember),
              value: remember,
              onChanged: (v) => setState(() {
                remember = v;
                if (!v) history.clear();
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(t.localOnly, style: theme.textTheme.bodySmall),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(t.logout),
            onTap: widget.logout,
          ),
        ],
      ),
    };
    return Scaffold(
      appBar: tab == 0
          ? null
          : AppBar(
              title: Text(tab == 0 ? 'Viet Translate' : titles[tab]),
              leading: tab == 0
                  ? const Icon(Icons.translate)
                  : BackButton(onPressed: () => setState(() => tab = 0)),
            ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 470),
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
            constraints: const BoxConstraints(maxWidth: 442),
            child: Material(
              color: theme.colorScheme.surface,
              elevation: 2,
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
                          child: Tooltip(
                            message: titles[i],
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(icons[i], size: 18),
                                if (i == tab)
                                  Flexible(
                                    child: Text(
                                      " ${titles[i]}",
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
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
    );
  }

  Widget section(String label) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 12),
    child: Text(
      label,
      style: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
    ),
  );
  Widget control(
    String label,
    String unit,
    double value,
    double min,
    double max,
    int divisions,
    ValueChanged<double> change,
  ) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            children: [
              Text(label),
              Text(
                unit,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            label: unit,
            onChanged: change,
          ),
        ],
      ),
    ),
  );
  Widget picker(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> update,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        Icon(
          options.containsKey('auto')
              ? Icons.center_focus_weak
              : Icons.translate,
          size: 18,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              icon: const SizedBox.shrink(),
              itemHeight: null,
              selectedItemBuilder: (ctx) => [
                for (final v in options.values)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(label, style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(
                        v,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
              ],
              items: [
                for (final e in options.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => update(v));
              },
            ),
          ),
        ),
      ],
    ),
  );
}
