import 'dart:async';
import '../blue/blue_result.dart';
import '../blue/local_blue.dart'
    if (dart.library.js_interop) '../blue/local_blue_web.dart';
import 'recognition.dart' if (dart.library.js_interop) 'recognition_web.dart';
import 'domain/speech_groups.dart';
import '../translation/translator.dart'
    if (dart.library.js_interop) '../translation/translator_web.dart';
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
  final translator = LocalTranslator();
  final blueAi = LocalBlue();
  final _translationVersions = <String, int>{};
  final _translationTimers = <String, Timer>{};
  final _translationStates = <String, String>{};
  bool _checkingMic = false;
  int _micAttempt = 0;
  String get source => widget.conversation.from;
  String get target => widget.conversation.to;
  String get translationState {
    final states = [
      translator.state(source, target),
      translator.state(target, source),
    ];
    if (states.every((s) => s == 'ready')) return 'ready';
    if (states.contains('loading')) return 'loading';
    if (states.contains('off')) return 'off';
    return 'error';
  }

  Future<void> enableTranslation() async {
    if (!translator.supported || source == 'auto') return;
    void changed() {
      if (mounted) setState(() {});
    }

    final a = translator.prepare(target, source, changed),
        b = translator.prepare(source, target, changed);
    await Future.wait([a, b]);
    if (!mounted) return;
    for (final m in messages.where(
      (m) => m.role != 'user' && m.translation.isEmpty,
    )) {
      requestTranslation(m, immediate: true);
    }
    setState(() {});
  }

  void requestTranslation(ChatEntry m, {bool immediate = false}) {
    if (m.refinementSource == 'pending') return;
    _translationTimers.remove(m.id)?.cancel();
    final version = (_translationVersions[m.id] ?? 0) + 1;
    _translationVersions[m.id] = version;
    final from = m.role == 'peer' ? source : target,
        to = m.role == 'peer' ? target : source;
    final text = m.text, fromDict = widget.lookup(from, to, text);
    if (fromDict != null) {
      m.translation = fromDict;
      _translationStates[m.id] = 'ready';
      return;
    }
    final state = translator.state(from, to);
    _translationStates[m.id] = state;
    if (!['ready', 'loading'].contains(state)) return;
    _translationStates[m.id] = 'loading';
    Future<void> run() async {
      final value = await translator.translate(from, to, text);
      if (!mounted ||
          !messages.contains(m) ||
          m.text != text ||
          _translationVersions[m.id] != version)
        return;
      setState(() {
        m.translation = value ?? '';
        _translationStates[m.id] = value == null ? 'error' : 'ready';
      });
      widget.changed();
    }

    if (immediate) {
      unawaited(run());
    } else {
      _translationTimers[m.id] = Timer(const Duration(milliseconds: 350), run);
    }
  }

  String translationLabel(Strings t, String state) => switch (state) {
    'loading' => t.translationLoading,
    'ready' => t.translationReady,
    'off' => t.translationOff,
    _ => t.translationUnavailable,
  };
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
    _micAttempt++;
    _checkingMic = false;
    rec.stop();
    groups.close();
    groups.newEngineSession();
    discardInterims();
    widget.changed();
    if (refresh && mounted) setState(() => status = 'stopped');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && (rec.running || _checkingMic))
      stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker?.cancel();
    for (final timer in _translationTimers.values) timer.cancel();
    translator.dispose();
    blueAi.dispose();
    _micAttempt++;
    rec.stop();
    stopVoice();
    draft.dispose();
    super.dispose();
  }

  Future<void> enable() async {
    final t = Strings.of(context)!;
    if (rec.running || _checkingMic) {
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
    final attempt = ++_micAttempt;
    setState(() {
      _checkingMic = true;
      status = 'checking';
    });
    final permission = await rec.requestPermission();
    if (!mounted || attempt != _micAttempt) return;
    setState(() => _checkingMic = false);
    if (permission != 'granted') {
      setState(() => status = permission);
      if (mounted)
        showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(statusLabel(t)),
            content: Text(t.micGuide),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: Text(t.cancel),
              ),
            ],
          ),
        );
      return;
    }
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
          requestTranslation(m, immediate: finalResult);
        });
        if (finalResult) widget.changed();
      },
    );
  }

  String statusLabel(Strings t) => switch (status) {
    'listening' => t.micListening,
    'waiting' => t.micWaiting,
    'starting' => t.micStarting,
    'checking' => t.micChecking,
    'unsupported' => t.micUnavailable,
    'choose' => t.micChoose,
    'not-allowed' ||
    'service-not-allowed' ||
    'policy-blocked' ||
    'permission-check-failed' => t.micPermission,
    'stopped' => t.micStop,
    _ => t.micError,
  };
  void play(String text, String lang) {
    if (rec.running || _checkingMic) stop();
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

  String blueLabel(Strings t) {
    if (!blueAi.supported) return t.blueUnavailable;
    return switch (blueAi.status) {
      'ready' => '${t.blueReady} · ${blueAi.device.toUpperCase()}',
      'loading' =>
        blueAi.phase == 'testing'
            ? t.blueTesting
            : '${t.blueLoading} ${blueAi.device.toUpperCase()} ${(blueAi.progress * 100).round()}%',
      'off' => t.blueOff,
      _ => t.blueFailed,
    };
  }

  Future<void> configureBlue() async {
    if (['loading', 'ready'].contains(blueAi.status)) {
      blueAi.cancel();
      if (mounted) setState(() {});
      return;
    }
    if (!blueAi.supported) return;
    final t = Strings.of(context)!;
    final mode = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.blueDownload),
        content: Text(t.blueDownloadNotice),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t.cancel),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(context, 'cpu'),
            child: Text(t.blueCpu),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'auto'),
            child: Text(t.blueAuto),
          ),
        ],
      ),
    );
    if (mode == null || !mounted) return;
    await blueAi.prepare(() {
      if (mounted) setState(() {});
    }, mode: mode);
    if (mounted) setState(() {});
  }

  Future<void> suggestWithBlue(ChatEntry message, String raw) async {
    final BlueResult result = await blueAi.suggest(raw, target, source);
    if (!mounted ||
        !messages.contains(message) ||
        message.refinementSource != 'pending')
      return;
    setState(() {
      if (result.ready) {
        message.text = result.refined;
        final dictionary = widget.lookup(target, source, result.refined);
        message.translation = dictionary ?? result.translation;
        message.reading = dictionary == null ? result.reading : '';
        message.refinementSource = 'ai';
        _translationStates[message.id] = 'ready';
      } else {
        message.refinementSource = 'fallback';
        if (message.translation.isEmpty)
          requestTranslation(message, immediate: true);
      }
    });
    widget.changed();
  }

  void send() {
    if (draft.text.trim().isEmpty) return;
    final raw = draft.text;
    final useAi =
        widget.blue &&
        ['loading', 'ready'].contains(blueAi.status) &&
        source != 'auto';
    late ChatEntry proposal;
    setState(() {
      messages.add(ChatEntry(id: localId(), role: 'user', text: raw));
      final suggestion = widget.blue && widget.mine == 0
          ? suggestDraft(raw)
          : (2, raw, '', '');
      final refined = suggestion.$2;
      final dictionary = widget.lookup(target, source, refined);
      final sample = source == 'zh-Hans' ? suggestion.$3 : '';
      proposal = ChatEntry(
        id: localId(),
        role: widget.blue ? 'blue' : 'translated',
        text: refined,
        translation: dictionary ?? sample,
        reading: dictionary == null && sample.isNotEmpty ? suggestion.$4 : '',
        refinementSource: useAi
            ? 'pending'
            : widget.blue
            ? 'fallback'
            : '',
      );
      messages.add(proposal);
      if (!useAi && proposal.translation.isEmpty)
        requestTranslation(proposal, immediate: true);
      draft.clear();
    });
    widget.changed();
    if (useAi) unawaited(suggestWithBlue(proposal, raw));
  }

  Widget bubble(ChatEntry m, Strings t, ColorScheme colors) {
    final isUser = m.role == 'user', isPeer = m.role == 'peer';
    final pending = m.refinementSource == 'pending';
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
                isPeer
                    ? t.peer
                    : m.role == 'translated'
                    ? t.translationTitle
                    : pending
                    ? '✧ Blue · ${t.bluePending}'
                    : m.refinementSource == 'ai'
                    ? '✧ Blue · ${t.suggest}'
                    : widget.mine == 0
                    ? '✧ Blue · ${t.demoBlue}'
                    : '✧ Blue · ${t.blueUnchanged}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: foreground,
                ),
              ),
            if (pending)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(t.bluePending),
              )
            else if (isUser)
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
            if (!isUser && !pending) const Divider(height: 8),
            if (!isUser && !pending && m.translation.isEmpty)
              Text(
                translationLabel(
                  t,
                  _translationStates[m.id] ?? translationState,
                ),
                style: TextStyle(color: foreground, fontSize: 12),
              ),
            if (!pending && m.translation.isNotEmpty)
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
            if (!pending && m.reading.isNotEmpty)
              Text(
                m.refinementSource == 'ai'
                    ? '${m.reading} · ${t.blueAiReading}'
                    : m.reading,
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
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          translationLabel(t, translationState),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      TextButton(
                        onPressed:
                            translator.supported &&
                                source != 'auto' &&
                                !['ready', 'loading'].contains(translationState)
                            ? enableTranslation
                            : null,
                        child: Text(t.translationEnable),
                      ),
                    ],
                  ),
                ),
                if (widget.blue)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            blueLabel(t),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        if (blueAi.supported && source != 'auto')
                          TextButton(
                            onPressed: configureBlue,
                            child: Text(
                              ['loading', 'ready'].contains(blueAi.status)
                                  ? t.blueStop
                                  : t.blueDownload,
                            ),
                          ),
                      ],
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
                        tooltip: rec.running || _checkingMic
                            ? t.micStop
                            : t.micStart,
                        onPressed: enable,
                        icon: Icon(
                          rec.running || _checkingMic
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
                          if (rec.running || _checkingMic) stop();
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
