/// "Proofread with a chat" (the owner's idea, 2026-12-09): the originals and
/// the finished translation go to a second chat by hand; its answer has only
/// corrections by label, and the user takes them one by one.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../../state/exchange.dart';
import '../../state/workspace.dart';
import '../common/labels.dart';

/// Opens the proofreading of the picked pages (all of them when fewer than
/// two are picked).
Future<void> showProofreadDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _ProofreadDialog());

class _ProofreadDialog extends ConsumerStatefulWidget {
  const _ProofreadDialog();

  @override
  ConsumerState<_ProofreadDialog> createState() => _ProofreadDialogState();
}

class _ProofreadDialogState extends ConsumerState<_ProofreadDialog> {
  late final List<ExchangeItem> _items;
  late final String _prompt;
  final _answer = TextEditingController();
  List<ProofreadFix> _fixes = const [];
  final _skipped = <ProofreadFix>{};
  String? _note;

  @override
  void initState() {
    super.initState();
    final ws = ref.read(workspaceProvider);
    final settings = ref.read(settingsProvider);
    final picked = ws.selectedPages;
    // In page order.
    final ids = [
      for (final p in ws.pages)
        if (picked.length < 2 || picked.contains(p.id)) p.id,
    ];
    _items = [
      for (final it in exchangeItems(
        exchangePages(ws, ExchangeRequest(pageIds: ids, mode: ExchangeMode.translate)),
        ExchangeMode.translate,
      ))
        if (it.translation.trim().isNotEmpty) it,
    ];
    _prompt = proofreadPrompt(
      _items,
      sourceLanguage: settings.sourceLanguage,
      targetLanguage: settings.targetLanguage,
      glossary: ws.glossary,
      extraContext: settings.extraContext,
    );
  }

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  void _parse(String text) => setState(() {
    _fixes = parseProofread(text, _items);
    _skipped.removeWhere((f) => !_fixes.contains(f));
  });

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _prompt));
    if (mounted) setState(() => _note = context.l10n.proofreadCopied);
  }

  Future<void> _apply() async {
    final taken = [
      for (final f in _fixes)
        if (!_skipped.contains(f)) f,
    ];
    if (taken.isEmpty) return;
    final match = ExchangeMatch(
      replies: {for (final f in taken) f.item.label: ExchangeReply(translation: f.translation)},
      missing: const [],
      unknown: const [],
    );
    final result = await applyExchange(
      ref.read(workspaceProvider.notifier),
      ref.read(workspaceProvider),
      [for (final f in taken) f.item],
      match,
      ExchangeMode.translate,
    );
    ref.read(servicesProvider).appLog.child(stage: 'exchange').info('proofread_applied', {
      'fixes': _fixes.length,
      'taken': taken.length,
      'changed': result.changed,
    });
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l10n;
    Navigator.pop(context);
    messenger?.showSnackBar(SnackBar(content: Text(l.proofreadApplied(result.changed))));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final taken = _fixes.where((f) => !_skipped.contains(f)).length;
    return AlertDialog(
      title: Text(l.proofreadTitle),
      content: SizedBox(
        width: 760,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.proofreadHelp, style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              if (_items.isEmpty)
                Text(l.proofreadNothing, style: TextStyle(color: theme.colorScheme.error))
              else ...[
                Wrap(
                  spacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.tonalIcon(
                      key: const ValueKey('proofread-copy'),
                      onPressed: _copy,
                      icon: const Icon(Icons.content_copy),
                      label: Text(l.chatCopyPrompt),
                    ),
                    Text(l.proofreadLines(_items.length), style: theme.textTheme.bodySmall),
                    if (_note != null)
                      Text(_note!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary)),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('proofread-answer'),
                  controller: _answer,
                  minLines: 3,
                  maxLines: 8,
                  onChanged: _parse,
                  decoration: InputDecoration(
                    labelText: l.proofreadAnswer,
                    hintText: '[01-003] …',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                if (_answer.text.trim().isNotEmpty)
                  Text(l.proofreadFound(_fixes.length), style: theme.textTheme.bodySmall),
                for (final f in _fixes)
                  CheckboxListTile(
                    key: ValueKey('proofread-fix-${f.item.label.code}'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: !_skipped.contains(f),
                    onChanged: (v) => setState(() => v == true ? _skipped.remove(f) : _skipped.add(f)),
                    title: Text('${f.item.label} ${f.translation}'),
                    subtitle: Text([l.proofreadWas(f.item.translation), if (f.why.isNotEmpty) f.why].join('\n')),
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.close)),
        FilledButton(
          key: const ValueKey('proofread-apply'),
          onPressed: taken == 0 ? null : _apply,
          child: Text(l.proofreadApply(taken)),
        ),
      ],
    );
  }
}
