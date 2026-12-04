/// Under the settings of "Chat site in a browser": what it does and risks,
/// the program's browser window (open it, wipe the clean profile), the
/// extension for the user's own Chrome or Edge (its folder, the code, the
/// connection) and the recipes folder. New in this project.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:ct_providers/ct_providers.dart' show WebChatSettings, builtInWebRecipes, webChatOcrId;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import '../../state/app_state.dart';
import '../../state/batch.dart';
import '../shell_full/batch_dialogs.dart' show DialogBatchUi;
import '../../web_chat/extension_bridge.dart';
import '../../web_chat/web_chat_host.dart';
import '../../web_chat/web_chat_provider.dart';
import 'settings_screen.dart' show SettingsSection, settingsGoTo;
import 'web_chats_section.dart';
import '../../web_chat/recipe_library.dart';
import '../../web_chat/web_recording.dart';
import '../../web_chat/web_chat_runner.dart' show WebOpenState, WebOpenStatus;
import '../common/help_dialog.dart';
import '../common/labels.dart';
import '../shell_full/main_screen.dart' show showInExplorer;

/// "Check": the chat site asked one short question with the settings of
/// plugin [pluginId] (the permission to send asked for this check only, as
/// a run of its own); its answer, or null when the user did not allow it.
/// [connection]: the settings [ask] was made of, when they are not the
/// program's (the screen's own recipe): the permission is asked for the
/// site that is asked.
final webChatCheckProvider =
    Provider<Future<String?> Function(BatchUi ui, String pluginId, WebChatAsk ask, {AppSettings? connection})>(
      (ref) => (ui, pluginId, ask, {connection}) async {
        final network = NetworkRun(ref.read(onceApprovalsProvider));
        try {
          final pictures = ask.images.isNotEmpty;
          if (!await approvePluginNetwork(
            ref,
            ui,
            pluginId,
            sendsImage: pictures,
            run: network,
            connection: connection,
          )) {
            return null;
          }
          return await ref.read(webChatHostProvider).ask(ask, CancelToken());
        } finally {
          network.close();
        }
      },
    );

class WebChatPanel extends ConsumerWidget {
  const WebChatPanel(this.info, this.values, {this.write, this.settingsOf, super.key});

  /// The plugin (the reader or the translator) and its stored settings.
  final PluginInfo info;
  final Map<String, Object?> values;

  /// Where a changed value goes (the screen keeps its own); null: the
  /// program's settings of [info].
  final void Function(AppSettings s, String key, Object? value)? write;

  /// The settings [values] belong to (the screen's: `screenSettings`); null:
  /// the program's.
  final AppSettings Function(AppSettings s)? settingsOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final config = PluginConfig.resolve(info.settings, values);
    final browser = webBrowserHere(WebBrowser.values.byName(config.value<String>('browser')));
    final profile = WebProfile.values.byName(config.value<String>('profile'));
    final recipeId = config.value<String>('recipe');
    final recipeFile = '${values['recipe_file'] ?? ''}'.trim();
    final host = ref.read(webChatHostProvider);
    // Several values at once (the recipe: built-in, or a library entry with its file).
    void setValues(Map<String, Object?> all) => ref.read(settingsProvider.notifier).change((s) {
      for (final MapEntry(:key, :value) in all.entries) {
        if (write != null) {
          write!(s, key, value);
        } else {
          s.plugins[info.id] = {...?s.plugins[info.id], key: value};
        }
      }
    });
    // A recipe file: a library entry chosen by its id too; '' the program's.
    void useFile(String path) =>
        setValues({'recipe_file': path, libraryRecipeKey: path.isEmpty ? '' : host.library.byPath(path)?.id ?? ''});

    Future<void> act(Future<void> Function() work, {String? done}) async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await work();
        if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
      } on TranslationException catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(l.webChatFailed(e.message)), showCloseIcon: true));
      } on Object catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(l.webChatFailed('$e')), showCloseIcon: true));
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.webChatHow, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(l.webChatRisk, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => showHelp(context, HelpTopic.webChat),
              icon: const Icon(Icons.description_outlined),
              label: Text(l.helpTitle),
            ),
          ),
          const SizedBox(height: 8),
          _ActiveRecipe(
            host: host,
            reads: info.id == webChatOcrId,
            recipeId: recipeId,
            recipeFile: recipeFile,
            use: useFile,
            useBuiltIn: (id) => setValues({'recipe': id, 'recipe_file': '', libraryRecipeKey: ''}),
          ),
          // A settings file brought from elsewhere may have "Clean" chosen.
          if (browser == WebBrowser.window && profile == WebProfile.clean && Platform.isAndroid)
            FutureBuilder<bool>(
              future: host.cleanAvailable(),
              builder: (context, snap) => snap.data == false
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        l.webChatCleanUnavailable,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          if (browser == WebBrowser.window) ...[
            _OpenWindowBox(
              host: host,
              profile: profile,
              recipeId: recipeId,
              recipeFile: recipeFile,
              check: ({List<Uint8List> images = const [], String? prompt}) => ref.read(webChatCheckProvider)(
                DialogBatchUi(context),
                info.id,
                WebChatAsk(
                  recipeId: recipeId,
                  recipeFile: recipeFile,
                  prompt: prompt ?? l.webChatCheckPrompt,
                  images: images,
                  browser: browser,
                  profile: profile,
                  timeout: WebChatSettings(config).timeout,
                  keepPage: WebChatSettings(config).keepPage,
                  host: WebChatSettings(config, pluginId: info.id).host,
                  pluginId: info.id,
                ),
                connection: settingsOf?.call(ref.read(settingsProvider)),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (browser == WebBrowser.window)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (webSessionTransferEnabled)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ask = WebChatAsk(
                        recipeId: recipeId,
                        recipeFile: recipeFile,
                        prompt: '',
                        browser: browser,
                        profile: profile,
                      );
                      final messenger = ScaffoldMessenger.of(context);
                      final pasted = await showDialog<String>(
                        context: context,
                        builder: (_) => _SessionDialog(recipe: host.recipeFor(ask)),
                      );
                      if (pasted == null) return;
                      await act(() async {
                        final r = await host.transferSession(ask, pasted);
                        final done = l.webChatSessionDone(r.cookies, r.storage);
                        final left = r.failed + r.refused;
                        messenger.showSnackBar(
                          SnackBar(content: Text(left > 0 ? '$done (−$left)' : done), showCloseIcon: true),
                        );
                      });
                    },
                    icon: const Icon(Icons.key_outlined),
                    label: Text(l.webChatSession),
                  ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final yes = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        content: Text(l.webChatResetAsk),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
                          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.webChatResetClean)),
                        ],
                      ),
                    );
                    if (yes == true) await act(() => host.resetProfile(WebProfile.clean), done: l.webChatResetDone);
                  },
                  icon: const Icon(Icons.cleaning_services_outlined),
                  label: Text(l.webChatResetClean),
                ),
              ],
            )
          else
            _ExtensionBox(host: host, act: act),
          const SizedBox(height: 8),
          // A phone has no folder to open: its recipes come by "Choose file…",
          // a recording or the settings brought from elsewhere.
          if (!Platform.isAndroid) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => act(() async {
                  await host.recipesDir.create(recursive: true);
                  await showInExplorer(host.recipesDir.path);
                }),
                icon: const Icon(Icons.folder_open_outlined),
                label: Text(l.webChatRecipesFolder),
              ),
            ),
            Text(l.webChatRecipesHelp, style: theme.textTheme.bodySmall),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => act(() async {
                final text = await host.aiPackage(
                  WebChatAsk(
                    recipeId: recipeId,
                    recipeFile: recipeFile,
                    prompt: '',
                    browser: browser,
                    profile: profile,
                  ),
                );
                await Clipboard.setData(ClipboardData(text: text));
              }, done: l.webChatAiPackageCopied),
              icon: const Icon(Icons.smart_toy_outlined),
              label: Text(l.webChatAiPackage),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => act(() async {
                final file = await host.saveAiPackage(
                  WebChatAsk(
                    recipeId: recipeId,
                    recipeFile: recipeFile,
                    prompt: '',
                    browser: browser,
                    profile: profile,
                  ),
                );
                await showInExplorer(file.path);
              }),
              icon: const Icon(Icons.save_alt_outlined),
              label: Text(l.webChatAiPackageSave),
            ),
          ),
          if (browser == WebBrowser.window) _RecordBox(host: host, profile: profile, use: useFile),
        ],
      ),
    );
  }
}

/// "Record what I do": the user readies the chat in the browser window and
/// asks one question as always; the program keeps which fields and buttons
/// were used (never the text) and makes a draft recipe of it.
class _RecordBox extends StatefulWidget {
  const _RecordBox({required this.host, required this.profile, required this.use});

  final WebChatHost host;
  final WebProfile profile;

  /// The saved draft chosen as this plugin's own recipe file.
  final void Function(String path) use;

  @override
  State<_RecordBox> createState() => _RecordBoxState();
}

class _RecordBoxState extends State<_RecordBox> {
  /// Going on: what was recorded so far (polled once a second).
  WebRecording? _now;
  bool _on = false;
  Timer? _poll;

  /// Stopped: what was recorded and its draft.
  WebRecording? _done;
  String _error = '';
  final _address = TextEditingController();

  /// The profile whose page records (fixed at the start: a profile changed
  /// meanwhile does not take the recording over).
  WebProfile? _recording;

  /// Each start, mark or stop: an answer to an older one is let go.
  var _op = 0;

  /// The page was asked to start and has not answered yet.
  bool _starting = false;

  /// The page of [_recording] stops recording (nothing waits for it).
  void _stopThere() {
    final profile = _recording;
    if (profile == null) return;
    unawaited(widget.host.record(profile, 'stop').then<void>((_) {}, onError: (Object _) {}));
  }

  @override
  void didUpdateWidget(_RecordBox old) {
    super.didUpdateWidget(old);
    // Another profile chosen while recording: that page stops, this panel
    // starts over.
    if (old.profile != widget.profile && (_on || _starting)) {
      _stopThere();
      _op++;
      _poll?.cancel();
      _on = _starting = false;
      _now = null;
      _recording = null;
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    // Left the settings while recording (or while it starts): the page stops
    // recording too.
    if (_on || _starting) _stopThere();
    _op++;
    _address.dispose();
    super.dispose();
  }

  Future<void> _openAddress() async {
    var text = _address.text.trim();
    if (text.isEmpty) return;
    if (!text.contains('://')) text = 'https://$text';
    try {
      await widget.host.openAddress(widget.profile, Uri.parse(text));
      if (mounted) setState(() => _error = '');
    } on Object catch (e) {
      if (mounted) setState(() => _error = WebChatHost.safeText('$e'));
    }
  }

  Future<void> _do(String op) async {
    final op0 = ++_op;
    final profile = op == 'start' ? widget.profile : _recording ?? widget.profile;
    if (op == 'start') {
      _recording = profile;
      setState(() => _starting = true);
    }
    try {
      final r = await widget.host.record(profile, op);
      if (op0 != _op || !mounted) {
        // Left (or another profile chosen) before the page answered: a start
        // that came late is stopped at once.
        if (op == 'start') unawaited(widget.host.record(profile, 'stop').then<void>((_) {}, onError: (Object _) {}));
        return;
      }
      setState(() {
        _error = '';
        _starting = false;
        switch (op) {
          case 'start':
            _on = true;
            _done = null;
            _now = r;
            _poll?.cancel();
            _poll = Timer.periodic(const Duration(seconds: 1), (_) => unawaited(_read()));
          case 'stop':
            _poll?.cancel();
            _on = false;
            _recording = null;
            // Another site's page keeps no recording of this one: the last read.
            _done = r ?? _now;
            _now = null;
          default:
            _now = r ?? _now;
        }
      });
    } on Object catch (e) {
      if (mounted && op0 == _op) {
        setState(() {
          _starting = false;
          _error = WebChatHost.safeText('$e');
        });
      }
    }
  }

  Future<void> _read() async {
    final profile = _recording;
    if (profile == null) return;
    final op0 = _op;
    try {
      final r = await widget.host.record(profile, 'read');
      if (mounted && op0 == _op && r != null) setState(() => _now = r);
    } on Object {
      // A page loading: next time.
    }
  }

  /// Where the draft was saved last (to choose it as the recipe).
  String? _saved;

  Future<void> _save(Map<String, Object?> recipe) async {
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    // A name of the user's (several recipes of one site: "DeepSeek —
    // translation", "DeepSeek — with search"); its id follows it.
    final name = await askRecipeName(context, '${recipe['name']}');
    if (name == null || !mounted) return;
    try {
      // Into the library of chat sites: there for the editor and the screen.
      final entry = widget.host.library.add(jsonEncode(recipe), name: name);
      final file = entry.file;
      if (mounted) setState(() => _saved = file.path);
      messenger.showSnackBar(SnackBar(content: Text(l.webChatRecordSaved(file.path)), showCloseIcon: true));
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.webChatFailed('$e')), showCloseIcon: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final small = Theme.of(context).textTheme.bodySmall;
    final now = _now;
    final done = _done;
    final draft = done == null || done.isEmpty ? null : draftRecipe(done);
    final question = now?.actions.isNotEmpty == true && now!.marked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text(l.webChatRecordHelp, style: small),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _address,
                decoration: InputDecoration(labelText: l.webChatRecordAddress, hintText: 'https://chat.example.com/'),
                keyboardType: TextInputType.url,
                onSubmitted: (_) => _openAddress(),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: _openAddress,
              icon: const Icon(Icons.open_in_browser),
              label: Text(l.webChatRecordOpen),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!_on)
              OutlinedButton.icon(
                onPressed: _starting ? null : () => _do('start'),
                icon: const Icon(Icons.fiber_manual_record, color: Colors.red),
                label: Text(l.webChatRecord),
              )
            else ...[
              Text(
                l.webChatRecording(
                  question ? l.webChatRecordQuestion : l.webChatRecordSetup,
                  '${now?.actions.length ?? 0}',
                ),
                style: small?.copyWith(color: Colors.red),
              ),
              if (!question)
                OutlinedButton.icon(
                  onPressed: () => _do('mark'),
                  icon: const Icon(Icons.skip_next),
                  label: Text(l.webChatRecordMark),
                ),
              FilledButton.tonalIcon(
                onPressed: () => _do('stop'),
                icon: const Icon(Icons.stop),
                label: Text(l.webChatRecordStop),
              ),
            ],
          ],
        ),
        if (_error.isNotEmpty)
          Text(l.webChatFailed(_error), style: small?.copyWith(color: Theme.of(context).colorScheme.error)),
        if (done != null && draft == null) Text(l.webChatRecordNothing, style: small),
        if (draft != null) ...[
          const SizedBox(height: 6),
          Text(l.webChatRecordDraft, style: small),
          for (final n in draft.notes) Text('• $n', style: small),
          const SizedBox(height: 4),
          Container(
            constraints: const BoxConstraints(maxHeight: 240),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(6),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                const JsonEncoder.withIndent('  ').convert(draft.recipe),
                style: small?.copyWith(fontFamily: 'monospace'),
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await Clipboard.setData(
                    ClipboardData(text: const JsonEncoder.withIndent('  ').convert(draft.recipe)),
                  );
                  messenger.showSnackBar(SnackBar(content: Text(l.webChatRecordCopied)));
                },
                icon: const Icon(Icons.copy),
                label: Text(l.webChatRecordCopy),
              ),
              TextButton.icon(
                onPressed: () => _save(draft.recipe),
                icon: const Icon(Icons.save_outlined),
                label: Text(l.webChatRecordSave),
              ),
              if (_saved case final saved?)
                FilledButton.tonalIcon(
                  onPressed: () => widget.use(saved),
                  icon: const Icon(Icons.check),
                  label: Text(l.webChatRecipeUse),
                ),
              TextButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    final text = await widget.host.recordingPackage(widget.profile, done!);
                    await Clipboard.setData(ClipboardData(text: text));
                    messenger.showSnackBar(SnackBar(content: Text(l.webChatAiPackageCopied)));
                  } on Object catch (e) {
                    messenger.showSnackBar(SnackBar(content: Text(l.webChatFailed('$e')), showCloseIcon: true));
                  }
                },
                icon: const Icon(Icons.smart_toy_outlined),
                label: Text(l.webChatRecordAiPackage),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The extension: where it is, the code to enter, whether it is connected.
/// The program listens on 127.0.0.1 only from the moment this is shown.
class _ExtensionBox extends StatefulWidget {
  const _ExtensionBox({required this.host, required this.act});

  final WebChatHost host;
  final Future<void> Function(Future<void> Function() work, {String? done}) act;

  @override
  State<_ExtensionBox> createState() => _ExtensionBoxState();
}

class _ExtensionBoxState extends State<_ExtensionBox> {
  ExtensionBridge? _bridge;
  StreamSubscription<ExtensionState>? _sub;

  /// Why listening for the extension failed (shown instead of the code).
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      final bridge = await widget.host.extension();
      if (!mounted) return;
      setState(() => _bridge = bridge);
      _sub = bridge.states.listen((_) {
        if (mounted) setState(() {});
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final bridge = _bridge;
    final connected = bridge?.state == ExtensionState.connected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.webChatExtensionTitle, style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(l.webChatExtensionSteps, style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: () => widget.act(() async => showInExplorer((await widget.host.writeExtension()).path)),
              icon: const Icon(Icons.extension_outlined),
              label: Text(l.webChatExtensionFolder),
            ),
            if (bridge != null) ...[
              SelectableText(l.webChatCode(bridge.code), style: const TextStyle(fontFamily: 'monospace')),
              IconButton(
                tooltip: l.webChatCopyCode,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: bridge.code));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.webChatCopied)));
                  }
                },
                icon: const Icon(Icons.copy),
              ),
              TextButton(
                onPressed: () => widget.act(() async {
                  await bridge.newCode();
                  if (mounted) setState(() {});
                }),
                child: Text(l.webChatNewCode),
              ),
            ],
          ],
        ),
        if (_error != null) Text(l.webChatFailed(_error!), style: TextStyle(color: theme.colorScheme.error)),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(
              connected ? Icons.check_circle : Icons.link_off,
              size: 18,
              color: connected ? Colors.green : theme.colorScheme.error,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                connected ? l.webChatConnected(_shortBrowser(bridge!.browser)) : l.webChatNotConnected,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// `Edge 131` or `Chrome 131` from a user agent.
String _shortBrowser(String agent) {
  final edge = RegExp(r'Edg/(\d+)').firstMatch(agent);
  if (edge != null) return 'Edge ${edge[1]}';
  final chrome = RegExp(r'Chrome/(\d+)').firstMatch(agent);
  if (chrome != null) return 'Chrome ${chrome[1]}';
  return agent.isEmpty ? '—' : agent;
}

/// "Transfer the sign-in": what to copy from the user's own browser, the
/// field to paste it in and the warning. Gives the text pasted, or null.
class _SessionDialog extends StatefulWidget {
  const _SessionDialog({required this.recipe});

  final Future<WebRecipe> recipe;

  @override
  State<_SessionDialog> createState() => _SessionDialogState();
}

class _SessionDialogState extends State<_SessionDialog> {
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return FutureBuilder<WebRecipe>(
      future: widget.recipe,
      builder: (context, snap) {
        final recipe = snap.data;
        final help = recipe?.session?.help ?? '';
        return AlertDialog(
          title: Text(recipe == null ? l.webChatSession : l.webChatSessionTitle(recipe.host)),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.webChatSessionHow),
                  if (help.isNotEmpty) ...[const SizedBox(height: 8), Text(l.webChatSessionSite(help))],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _field,
                    minLines: 3,
                    maxLines: 8,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.multiline,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    decoration: InputDecoration(labelText: l.webChatSessionField, border: const OutlineInputBorder()),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l.webChatSessionWarning,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
            FilledButton(
              onPressed: _field.text.trim().isEmpty ? null : () => Navigator.pop(context, _field.text),
              child: Text(l.webChatSessionApply),
            ),
          ],
        );
      },
    );
  }
}

/// "Open the browser window" with the short way there, where opening stands
/// (the site, loading, opened, sign in, failed) and, when it is stuck, load
/// again, the usual browser and the diagnostics for an AI.
class _OpenWindowBox extends StatefulWidget {
  const _OpenWindowBox({
    required this.host,
    required this.profile,
    required this.recipeId,
    required this.recipeFile,
    required this.check,
  });

  /// Asks the site one short question (with [images]: pictures attached);
  /// its answer (null: not allowed).
  final Future<String?> Function({List<Uint8List> images, String? prompt}) check;

  final WebChatHost host;
  final WebProfile profile;
  final String recipeId;
  final String recipeFile;

  @override
  State<_OpenWindowBox> createState() => _OpenWindowBoxState();
}

class _OpenWindowBoxState extends State<_OpenWindowBox> {
  WebOpenStatus? _status;
  String _error = '';
  bool _opening = false;

  WebChatAsk get _ask =>
      WebChatAsk(recipeId: widget.recipeId, recipeFile: widget.recipeFile, prompt: '', profile: widget.profile);

  Future<void> _open({bool again = false}) async {
    setState(() {
      _opening = true;
      _error = '';
    });
    try {
      final last = await widget.host.openWindow(
        widget.profile,
        widget.recipeId,
        recipeFile: widget.recipeFile,
        again: again,
        onState: (s) {
          if (mounted) setState(() => _status = s);
        },
      );
      if (mounted) setState(() => _status = last);
    } on TranslationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _inBrowser() async {
    try {
      final recipe = await widget.host.recipeFor(_ask);
      await launchUrl(recipe.start, mode: LaunchMode.externalApplication);
    } on Object catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  bool _checking = false;
  String? _answer;

  /// The recipe's own word on pictures (the check with a picture is offered
  /// only for one that takes them).
  late Future<WebRecipe> _recipe = widget.host.recipeFor(_ask);

  @override
  void didUpdateWidget(_OpenWindowBox old) {
    super.didUpdateWidget(old);
    if (old.recipeId != widget.recipeId || old.recipeFile != widget.recipeFile) {
      _recipe = widget.host.recipeFor(_ask);
      _answer = null;
      _pictureAnswer = null;
    }
  }

  /// The check with a picture: what it came to (null: not made).
  ({bool ok, String text})? _pictureAnswer;

  /// A picture of a short code the site must read back: a text check does
  /// not tell whether pictures get there.
  Future<void> _checkPicture() async {
    final l = context.l10n;
    setState(() {
      _checking = true;
      _pictureAnswer = null;
      _error = '';
    });
    try {
      final code = 'CTS ${1000 + math.Random().nextInt(9000)}';
      final png = await codePicture(code);
      final answer = await widget.check(images: [png], prompt: l.webChatCheckImagePrompt);
      if (!mounted || answer == null) return;
      final read = answer.replaceAll(RegExp(r'\s+'), ' ').toUpperCase().contains(code);
      final short = answer.trim().length > 200 ? '${answer.trim().substring(0, 200)}…' : answer.trim();
      setState(
        () =>
            _pictureAnswer = (ok: read, text: read ? l.webChatCheckImageOk(code) : l.webChatCheckImageNo(code, short)),
      );
    } on TranslationException catch (e) {
      if (mounted) setState(() => _error = WebChatHost.safeText(e.message));
    } on Object catch (e) {
      if (mounted) setState(() => _error = WebChatHost.safeText('$e'));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _answer = null;
      _error = '';
    });
    try {
      final answer = await widget.check();
      if (mounted && answer != null) setState(() => _answer = answer.trim());
    } on TranslationException catch (e) {
      if (mounted) setState(() => _error = WebChatHost.safeText(e.message));
    } on Object catch (e) {
      if (mounted) setState(() => _error = WebChatHost.safeText('$e'));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _diagnostics() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final text = await widget.host.diagnostics(_ask, request: l.webChatDiagnosticsRequest);
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(SnackBar(content: Text(l.webChatDiagnosticsCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final status = _status;
    final failed = _error.isNotEmpty || status?.state == WebOpenState.failed;
    final (IconData icon, Color? color, String text) = switch (status) {
      _ when _error.isNotEmpty => (Icons.error_outline, theme.colorScheme.error, l.webChatOpenFailed(_error)),
      null => (Icons.info_outline, null, ''),
      WebOpenStatus(state: WebOpenState.loading) => (Icons.hourglass_top, null, l.webChatOpenLoading),
      WebOpenStatus(state: WebOpenState.opened, kept: true) => (
        Icons.check_circle_outline,
        Colors.green,
        l.webChatOpenKept,
      ),
      WebOpenStatus(state: WebOpenState.opened) => (Icons.check_circle_outline, Colors.green, l.webChatOpenOpened),
      WebOpenStatus(state: WebOpenState.signIn) => (Icons.login, theme.colorScheme.tertiary, l.webChatOpenSignIn),
      WebOpenStatus(state: WebOpenState.check) => (
        Icons.fact_check_outlined,
        theme.colorScheme.tertiary,
        l.webChatOpenCheck,
      ),
      WebOpenStatus(state: WebOpenState.failed, :final detail) => (
        Icons.error_outline,
        theme.colorScheme.error,
        l.webChatOpenFailed(detail),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.webChatSteps, style: small),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonalIcon(
              onPressed: _opening ? null : _open,
              icon: const Icon(Icons.open_in_browser),
              label: Text(l.webChatOpenWindow),
            ),
            OutlinedButton.icon(
              onPressed: _opening || _checking ? null : _check,
              icon: _checking
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.quiz_outlined),
              label: Text(l.webChatCheck),
            ),
            FutureBuilder<WebRecipe>(
              future: _recipe,
              builder: (context, snap) => snap.data?.images == true
                  ? OutlinedButton.icon(
                      onPressed: _opening || _checking ? null : _checkPicture,
                      icon: const Icon(Icons.image_search),
                      label: Text(l.webChatCheckImage),
                    )
                  : const SizedBox.shrink(),
            ),
            if (status != null) Text(l.webChatOpenSite(status.site), style: small),
          ],
        ),
        if (_pictureAnswer case final picture?) ...[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                picture.ok ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                size: 18,
                color: picture.ok ? Colors.green : theme.colorScheme.error,
              ),
              const SizedBox(width: 8),
              Expanded(child: SelectableText(picture.text, style: small)),
            ],
          ),
        ],
        if (_answer case final answer?) ...[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.check_circle_outline, size: 18, color: Colors.green),
              const SizedBox(width: 8),
              Expanded(
                child: SelectableText(
                  '${l.webChatCheckAnswer(answer.length > 300 ? '${answer.substring(0, 300)}…' : answer)}\n'
                  '${l.webChatCheckTextOnly}',
                  style: small,
                ),
              ),
            ],
          ),
        ],
        if (text.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_opening && status?.state == WebOpenState.loading)
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              else
                Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(text, style: small?.copyWith(color: color)),
              ),
            ],
          ),
        ],
        if (failed)
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: _opening ? null : () => _open(again: true),
                icon: const Icon(Icons.refresh),
                label: Text(l.webChatOpenRetry),
              ),
              TextButton.icon(
                onPressed: _inBrowser,
                icon: const Icon(Icons.public),
                label: Text(l.webChatOpenInBrowser),
              ),
            ],
          ),
        const SizedBox(height: 4),
        Text(l.webChatStuck, style: small),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: _diagnostics,
              icon: const Icon(Icons.medical_information_outlined),
              label: Text(l.webChatDiagnostics),
            ),
            TextButton.icon(
              onPressed: () => showHelp(context, HelpTopic.webChat),
              icon: const Icon(Icons.help_outline),
              label: Text(l.helpTitle),
            ),
            if (widget.host.hasDevTools)
              TextButton.icon(
                onPressed: () async {
                  try {
                    await widget.host.openDevTools(widget.profile);
                  } on Object catch (e) {
                    if (mounted) setState(() => _error = WebChatHost.safeText('$e'));
                  }
                },
                icon: const Icon(Icons.code),
                label: Text(l.webChatDevTools),
              ),
          ],
        ),
      ],
    );
  }
}

/// The id a recipe named [name] gets: Latin letters, digits and `_`
/// ([fallback] when the name has none).
String recipeIdOf(String name, {required String fallback}) {
  final id = name.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  return id.isEmpty ? fallback : id;
}

/// Asks the name to save a recipe under ([initial] offered).
Future<String?> askRecipeName(BuildContext context, String initial) {
  final l = context.l10n;
  final field = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(l.webChatRecipeName),
      content: TextField(
        controller: field,
        autofocus: true,
        decoration: InputDecoration(helperText: l.webChatRecipeNameHelp, helperMaxLines: 3),
        onSubmitted: (v) => Navigator.pop(c, v.trim().isEmpty ? null : v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(c, field.text.trim().isEmpty ? null : field.text.trim()),
          child: Text(l.webChatRecordSave),
        ),
      ],
    ),
  ).whenComplete(field.dispose);
}

/// Which recipe the next question uses: one of the program's or of the
/// library of chat sites (Settings → Chat sites), chosen in a list; what it
/// is (its site, pictures or not); a file gone told, never replaced by the
/// program's own silently. "Choose a file…" and "Paste a recipe…" put a
/// recipe into the library and choose it.
class _ActiveRecipe extends StatefulWidget {
  const _ActiveRecipe({
    required this.host,
    required this.reads,
    required this.recipeId,
    required this.recipeFile,
    required this.use,
    required this.useBuiltIn,
  });

  final WebChatHost host;

  /// For reading (OCR): the site gets pictures, so the recipe must take them.
  final bool reads;
  final String recipeId;
  final String recipeFile;

  /// A recipe file chosen (a library entry's), or '' for the program's.
  final void Function(String path) use;

  /// One of the program's recipes chosen.
  final void Function(String id) useBuiltIn;

  @override
  State<_ActiveRecipe> createState() => _ActiveRecipeState();
}

class _ActiveRecipeState extends State<_ActiveRecipe> {
  late Future<WebRecipe> _recipe = _load();

  Future<WebRecipe> _load() =>
      widget.host.recipeFor(WebChatAsk(recipeId: widget.recipeId, recipeFile: widget.recipeFile, prompt: ''));

  @override
  void didUpdateWidget(_ActiveRecipe old) {
    super.didUpdateWidget(old);
    if (old.recipeId != widget.recipeId || old.recipeFile != widget.recipeFile) _recipe = _load();
  }

  Future<void> _add(Future<LibraryRecipe?> Function() how) async {
    final entry = await how();
    if (entry != null) widget.use(entry.file.path);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final library = widget.host.library;
    final mine = library.list();
    final file = widget.recipeFile;
    final entry = library.byPath(file);
    final missing = file.isNotEmpty && !File(file).existsSync();
    // The list: the program's recipes, the library's; a file outside (an
    // old choice not yet copied in) as it is.
    final value = file.isEmpty ? 'builtin:${widget.recipeId}' : (entry != null ? 'lib:${entry.id}' : 'file');
    final where = file.isEmpty
        ? l.webChatRecipeBuiltIn
        : entry != null
        ? l.settingsWebChats
        : l.webChatRecipeExternal(p.basename(file));
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            key: ValueKey('${value}_${mine.length}'),
            initialValue: value,
            isExpanded: true,
            decoration: InputDecoration(labelText: l.webChatRecipeChooser),
            items: [
              for (final MapEntry(key: id, value: r) in builtInWebRecipes.entries)
                DropdownMenuItem(value: 'builtin:$id', child: Text('${r.name} · ${l.webChatRecipeBuiltIn}')),
              for (final r in mine)
                DropdownMenuItem(
                  value: 'lib:${r.id}',
                  child: Text('${library.siteOf(r.recipe)?.name ?? r.host} — ${r.name}${r.images ? ' · 🖼' : ''}', overflow: TextOverflow.ellipsis),
                ),
              if (value == 'file')
                DropdownMenuItem(value: 'file', child: Text(l.webChatRecipeExternal(p.basename(file)))),
            ],
            onChanged: (v) {
              if (v == null || v == value) return;
              if (v.startsWith('builtin:')) widget.useBuiltIn(v.substring(8));
              if (v.startsWith('lib:')) {
                final chosen = library.byId(v.substring(4));
                if (chosen != null) widget.use(chosen.file.path);
              }
            },
          ),
          const SizedBox(height: 4),
          if (missing)
            Text(l.webChatRecipeMissing(file), style: small?.copyWith(color: theme.colorScheme.error))
          else
            FutureBuilder<WebRecipe>(
              future: _recipe,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Text(
                    l.webChatRecipeBroken(where, WebChatHost.safeText('${snap.error}')),
                    style: small?.copyWith(color: theme.colorScheme.error),
                  );
                }
                final r = snap.data;
                if (r == null) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l.webChatRecipeActive(
                        r.name,
                        where,
                        r.images ? l.webChatRecipeImagesYes : l.webChatRecipeImagesNo,
                      ),
                      style: small,
                    ),
                    Text(l.webChatRecipeSendsTo(r.recipientLabel), style: small),
                    // Reading sends pictures: a recipe of text alone cannot read.
                    if (widget.reads && !r.images)
                      Text(l.webChatRecipeTextOnlyForOcr, style: small?.copyWith(color: theme.colorScheme.error)),
                  ],
                );
              },
            ),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: () => _add(() => importRecipeFile(context, library)),
                icon: const Icon(Icons.file_open_outlined),
                label: Text(missing ? l.webChatRecipeFind : l.webChatRecipeChoose),
              ),
              TextButton.icon(
                onPressed: () => _add(() => pasteRecipe(context, library)),
                icon: const Icon(Icons.content_paste),
                label: Text(l.webChatsPaste),
              ),
              TextButton.icon(
                onPressed: () => settingsGoTo.value = SettingsSection.webChats,
                icon: const Icon(Icons.travel_explore),
                label: Text(l.webChatRecipeLibrary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A picture of [code] in large black letters on white (PNG), for the check
/// with a picture.
Future<Uint8List> codePicture(String code) async {
  const w = 520.0, h = 180.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, w, h));
  canvas.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = Colors.white);
  final text = TextPainter(
    text: TextSpan(
      text: code,
      style: const TextStyle(color: Colors.black, fontSize: 72, fontWeight: FontWeight.bold),
    ),
    textDirection: ui.TextDirection.ltr,
  )..layout();
  text.paint(canvas, Offset((w - text.width) / 2, (h - text.height) / 2));
  final image = await recorder.endRecording().toImage(w.toInt(), h.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}
