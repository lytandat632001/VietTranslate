import 'features/conversation/example.dart';
import 'features/conversation/phrases.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'features/auth/account.dart';
import 'l10n/strings.dart';
import 'theme.dart';
import 'workspace.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final account = await Account.open();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [darkProvider.overrideWith((ref) => prefs.getBool("dark"))],
      child: VietTranslate(account, prefs),
    ),
  );
}

class VietTranslate extends StatefulWidget {
  const VietTranslate(this.account, this.prefs, {super.key});
  final Account account;
  final SharedPreferences prefs;
  @override
  State<VietTranslate> createState() => _AppState();
}

class _AppState extends State<VietTranslate> {
  late final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => SessionGate(widget.account)),
    ],
  );
  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Consumer(
    builder: (context, ref, _) {
      final language =
          ref.watch(languageProvider) ??
          widget.prefs.getString('locale') ??
          'vi';
      final dark = ref.watch(darkProvider);
      return MaterialApp.router(
        routerConfig: router,
        debugShowCheckedModeBanner: false,
        title: 'Viet Translate',
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        themeMode: dark == null
            ? ThemeMode.system
            : dark
            ? ThemeMode.dark
            : ThemeMode.light,
        locale: languages[language] ?? languages['vi'],
        supportedLocales: languages.values,
        localizationsDelegates: const [
          Strings.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
      );
    },
  );
}

class SessionGate extends StatefulWidget {
  const SessionGate(this.account, {super.key});
  final Account account;
  @override
  State<SessionGate> createState() => _GateState();
}

class _GateState extends State<SessionGate> {
  late final sessions = widget.account.sessions;
  bool busy = false, failed = false;
  Future<void> signIn() async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await widget.account.login();
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context)!;
    final theme = Theme.of(context);
    return StreamBuilder<String?>(
      stream: sessions,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasData) {
          return Workspace(
            key: ValueKey(snapshot.data),
            storageScope: snapshot.data,
            logout: widget.account.logout,
          );
        }
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Column(
                    children: [
                      Icon(
                        Icons.spatial_audio_off_rounded,
                        size: 72,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Viet Translate',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: busy || widget.account.auth == null
                              ? null
                              : signIn,
                          child: Text(t.login),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (busy) const CircularProgressIndicator(),
                      if (widget.account.auth == null) Text(t.setup),
                      if (failed || snapshot.hasError) Text(t.error),
                      const LocaleMenu(),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.forum_outlined),
                        label: Text(t.sample),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                const Example(rate: 1, blue: true, gap: 10),
                          ),
                        ),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: Text(t.phrases),
                        onPressed: () {
                          final i = names.keys.toList().indexOf(
                            Localizations.localeOf(context).toLanguageTag(),
                          );
                          choosePhrase(
                            context,
                            i,
                            i == 1 ? 0 : 1,
                            readOnly: true,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
