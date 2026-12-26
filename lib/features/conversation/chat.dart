import 'dart:async';
import 'recognition.dart' if (dart.library.js_interop) 'recognition_web.dart';
import 'domain/speech_groups.dart';
import '../storage/local_data.dart';
import '../storage/panels.dart' show speechLocales;
import 'clean_draft.dart';
import 'example.dart';
import 'voice.dart' if (dart.library.js_interop) 'voice_web.dart';
import 'phrases.dart';
import 'package:material_ui/material_ui.dart';
import '../../l10n/strings.dart';

class Chat extends StatefulWidget {
  const Chat({
    super.key,
    required this.initial,
    required this.blue,
    required this.rate,
    required this.gap,
    required this.conversation,
    required this.lookup,
    required this.changed,
    required this.save,
    required this.pair,
    required this.mine,
    required this.other,
    required this.onBack,
  });
  final String initial, pair;
  final bool blue;
  final double rate;
  final SavedChat conversation;
  final String? Function(String, String, String) lookup;
  final VoidCallback changed;
  final Future<bool> Function() save;
  final int mine, other, gap;
  final VoidCallback onBack;
  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> with WidgetsBindingObserver {
  late final draft = TextEditingController(text: widget.initial);
  late final messages = widget.conversation.messages;
  late final groups = SpeechGroups(Duration(seconds: widget.gap));
  final rec = Recognition();
  final clock = Stopwatch()..start();
  Timer? ticker;
  String status = 'stopped';
  int engine = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (rec.running && mounted) setState(() => groups.tick(clock.elapsed));
    });
  }

  void discardInterims() {
    messages.removeWhere((m) => m.interim && m.finalText.trim().isEmpty);
    for (final m in messages.where((m) => m.interim)) {
      m.text = m.finalText;
      m.interim = false;
      m.translation =
          widget.lookup(
            widget.conversation.from,
            widget.conversation.to,
            m.text,
          ) ??
          '';
    }
  }

  void stop({bool refresh = true}) {
    rec.stop();
    groups.close();
    groups.newEngineSession();
    discardInterims();
    widget.changed();
    if (refresh && mounted) setState(() => status = 'stopped');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && rec.running) stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker?.cancel();
    rec.stop();
    stopVoice();
    draft.dispose();
    super.dispose();
  }

  Future<void> enable() async {
    final t = Strings.of(context)!;
    if (rec.running) {
      stop();
      return;
    }
    if (!rec.supported) {
      setState(() => status = 'unsupported');
      return;
    }
    if (!speechLocales.containsKey(widget.conversation.from)) {
      setState(() => status = 'choose');
      return;
    }
    final consent = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.micStart),
        content: Text(t.micConsent),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t.micStart),
          ),
        ],
      ),
    );
    if (consent != true || !mounted) return;
    stopVoice();
    engine++;
    rec.start(
      speechLocales[widget.conversation.from]!,
      status: (s) {
        if (!mounted) return;
        setState(() {
          status = s;
          if (!rec.running) {
            groups.close();
            groups.newEngineSession();
            discardInterims();
          }
        });
      },
      startSession: () {
        if (!mounted) return;
        setState(() {
          groups.newEngineSession();
          discardInterims();
        });
      },
      speech: () => groups.speech(clock.elapsed),
      result: (index, text, finalResult) {
        if (!mounted) return;
        final u = groups.update(index, text, finalResult, clock.elapsed);
        if (u == null) return;
        final id = 'peer-${engine}-${u.id}';
        setState(() {
          final found = messages.where((m) => m.id == id).firstOrNull;
          final m = found ?? ChatEntry(id: id, role: 'peer', text: u.text);
          m.text = u.text;
          m.finalText = u.finalText;
          m.interim = u.interim;
          m.translation =
              widget.lookup(
                widget.conversation.from,
                widget.conversation.to,
                u.text,
              ) ??
              '';
          if (found == null) messages.add(m);
        });
        if (finalResult) widget.changed();
      },
    );
  }

  String statusLabel(Strings t) => switch (status) {
    'listening' => t.micListening,
    'waiting' => t.micWaiting,
    'starting' => t.micStarting,
    'unsupported' => t.micUnavailable,
    'choose' => t.micChoose,
    'not-allowed' || 'service-not-allowed' => t.micPermission,
    'stopped' => t.micStop,
    _ => t.micError,
  };
  void play(String text, String lang) {
    if (rec.running) stop();
    speak(text, speechLocales[lang] ?? lang, widget.rate, () {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(Strings.of(context)!.offline)));
    });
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
    final raw = draft.text;
    setState(() {
      messages.add(ChatEntry(id: localId(), role: 'user', text: raw));
      if (widget.blue && widget.mine == 0) {
        final suggestion = suggestDraft(raw);
        final refined = suggestion.$2;
        final translated =
            widget.lookup(
              widget.conversation.to,
              widget.conversation.from,
              refined,
            ) ??
            widget.lookup(
              widget.conversation.to,
              widget.conversation.from,
              raw,
            ) ??
            (widget.conversation.from == 'zh-Hans' ? suggestion.$3 : '');
        messages.add(
          ChatEntry(
            id: localId(),
            role: 'blue',
            text: refined,
            translation: translated,
          ),
        );
      }
      draft.clear();
    });
    widget.changed();
  }

  Widget bubble(ChatEntry m, Strings t, ColorScheme colors) {
    final isUser = m.role == 'user', isPeer = m.role == 'peer';
    final foreground = isUser
        ? colors.onPrimary
        : isPeer
        ? colors.onSurface
        : colors.onSecondaryContainer;
    return Align(
      alignment: isPeer ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: EdgeInsets.fromLTRB(isPeer ? 8 : 32, 4, isPeer ? 32 : 8, 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isUser
              ? colors.primary
              : isPeer
              ? colors.surface
              : colors.secondaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser)
              Text(
                isPeer ? t.peer : '✧ Blue · ${t.demoBlue}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: foreground,
                ),
              ),
            if (isUser)
              SelectableText(m.text, style: TextStyle(color: foreground))
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SelectableText(
                      m.text,
                      style: TextStyle(color: foreground),
                    ),
                  ),
                  IconButton(
                    tooltip: t.listen,
                    icon: Icon(
                      Icons.volume_up_outlined,
                      size: 17,
                      color: foreground,
                    ),
                    onPressed: () => play(
                      m.text,
                      isPeer
                          ? widget.conversation.from
                          : widget.conversation.to,
                    ),
                  ),
                ],
              ),
            if (m.interim)
              Text(
                t.micInterim,
                style: TextStyle(color: foreground, fontSize: 12),
              ),
            if (!isUser) const Divider(height: 8),
            if (!isUser && m.translation.isEmpty)
              Text(
                t.noTranslation,
                style: TextStyle(color: foreground, fontSize: 12),
              ),
            if (m.translation.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SelectableText(
                      m.translation,
                      style: TextStyle(color: foreground),
                    ),
                  ),
                  IconButton(
                    tooltip: t.listen,
                    icon: Icon(
                      Icons.volume_up_outlined,
                      size: 17,
                      color: foreground,
                    ),
                    onPressed: () => play(
                      m.translation,
                      isPeer
                          ? widget.conversation.to
                          : widget.conversation.from,
                    ),
                  ),
                ],
              ),
            if (m.reading.isNotEmpty)
              Text(
                m.reading,
                style: TextStyle(color: foreground, fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context)!;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () {
            stop();
            widget.onBack();
          },
        ),
        actions: [
          IconButton(
            tooltip: t.saveChat,
            icon: const Icon(Icons.save_outlined),
            onPressed: () async {
              final ok = await widget.save();
              if (mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(ok ? t.savedChat : t.saveFailed)),
                );
            },
          ),
        ],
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
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SafeArea(
            child: Column(
              children: [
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
                          itemBuilder: (_, i) => bubble(
                            messages[messages.length - 1 - i],
                            t,
                            colors,
                          ),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: rec.running ? t.micStop : t.micStart,
                        onPressed: enable,
                        icon: Icon(
                          rec.running
                              ? Icons.pause_circle_outline
                              : Icons.mic_none_rounded,
                          color: colors.primary,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              rec.running
                                  ? statusLabel(t)
                                  : status == 'stopped'
                                  ? t.micStart
                                  : statusLabel(t),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (rec.running && groups.last != null)
                              Text(
                                '${((clock.elapsed - groups.last!).inMilliseconds / 1000).clamp(0, widget.gap).toStringAsFixed(1)} / ${widget.gap}s',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          if (rec.running) stop();
                          stopVoice();
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => Example(
                                rate: widget.rate,
                                blue: widget.blue,
                                gap: widget.gap,
                              ),
                            ),
                          );
                        },
                        icon: Icon(Icons.forum_outlined, size: 17),
                        label: Text(t.sample),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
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
        ),
      ),
    );
  }
}
