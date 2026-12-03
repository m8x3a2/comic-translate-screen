/// Under the settings of "Chat site in a browser": what it does and risks,
/// the program's browser window (open it, wipe the clean profile), the
/// extension for the user's own Chrome or Edge (its folder, the code, the
/// connection) and the recipes folder. New in this project.
library;

import 'dart:async';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../web_chat/extension_bridge.dart';
import '../../web_chat/web_chat_host.dart';
import '../../web_chat/web_chat_provider.dart';
import '../common/labels.dart';
import '../shell_full/main_screen.dart' show showInExplorer;

class WebChatPanel extends ConsumerWidget {
  const WebChatPanel(this.info, this.values, {super.key});

  /// The plugin (the reader or the translator) and its stored settings.
  final PluginInfo info;
  final Map<String, Object?> values;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final config = PluginConfig.resolve(info.settings, values);
    final browser = WebBrowser.values.byName(config.value<String>('browser'));
    final profile = WebProfile.values.byName(config.value<String>('profile'));
    final recipeId = config.value<String>('recipe');
    final recipeFile = '${values['recipe_file'] ?? ''}'.trim();
    final host = ref.read(webChatHostProvider);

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
          const SizedBox(height: 8),
          if (browser == WebBrowser.window)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => act(() => host.openWindow(profile, recipeId, recipeFile: recipeFile)),
                  icon: const Icon(Icons.open_in_browser),
                  label: Text(l.webChatOpenWindow),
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
        ],
      ),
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
