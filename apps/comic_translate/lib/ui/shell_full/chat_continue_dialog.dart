/// "Continue in a new chat": the package for a new conversation, seen and
/// edited before it is copied (see `state/chat_continue.dart`).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../../state/chat_continue.dart';
import '../../state/workspace.dart';
import '../common/labels.dart';

Future<void> showChatContinueDialog(BuildContext context, List<String> pageIds) =>
    showDialog<void>(context: context, builder: (_) => _ChatContinueDialog(pageIds));

class _ChatContinueDialog extends ConsumerStatefulWidget {
  const _ChatContinueDialog(this.pageIds);

  final List<String> pageIds;

  @override
  ConsumerState<_ChatContinueDialog> createState() => _ChatContinueDialogState();
}

class _ChatContinueDialogState extends ConsumerState<_ChatContinueDialog> {
  final _summary = TextEditingController();
  final _package = TextEditingController();

  /// The package was edited by hand: the summary no longer rewrites it.
  var _edited = false;
  String? _note;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_package.text.isEmpty) _package.text = _make();
  }

  @override
  void dispose() {
    _summary.dispose();
    _package.dispose();
    super.dispose();
  }

  String _make() {
    final l = context.l10n;
    final settings = ref.read(settingsProvider);
    final ws = ref.read(workspaceProvider);
    // The English names: every chat knows them.
    String name(String language) => language;
    return chatContinuePackage(
      ws,
      widget.pageIds,
      ChatContinueWords(
        lead: l.chatContinueLead(name(settings.sourceLanguage), name(settings.targetLanguage)),
        glossary: l.chatContinueGlossary,
        lines: l.chatContinueLines,
        summary: l.chatContinueSummary,
        end: l.chatContinueEnd,
      ),
      summary: _summary.text,
    );
  }

  Future<void> _copy(String text, String note) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) setState(() => _note = note);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final small = Theme.of(context).textTheme.bodySmall;
    return AlertDialog(
      title: Text(l.chatContinue),
      scrollable: true,
      content: SizedBox(
        width: 640,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.chatContinueHelp, style: small),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: const ValueKey('continue-ask-summary'),
                onPressed: () => _copy(l.chatContinueSummaryRequest, l.chatContinueSummaryCopied),
                icon: const Icon(Icons.summarize_outlined),
                label: Text(l.chatContinueAskSummary),
              ),
            ),
            const SizedBox(height: 2),
            Text(l.chatContinueAskSummaryHelp, style: small),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('continue-summary'),
              controller: _summary,
              minLines: 2,
              maxLines: 6,
              decoration: InputDecoration(labelText: l.chatContinueSummaryField, border: const OutlineInputBorder()),
              onChanged: (_) {
                if (!_edited) setState(() => _package.text = _make());
              },
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('continue-package'),
              controller: _package,
              minLines: 8,
              maxLines: 16,
              style: small,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              onChanged: (_) => _edited = true,
            ),
            if (_note != null) ...[
              const SizedBox(height: 8),
              Text(_note!, style: small?.copyWith(color: Theme.of(context).colorScheme.primary)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.close)),
        FilledButton.icon(
          onPressed: () => _copy(_package.text, l.chatContinueCopied),
          icon: const Icon(Icons.content_copy),
          label: Text(l.chatContinueCopy),
        ),
      ],
    );
  }
}
