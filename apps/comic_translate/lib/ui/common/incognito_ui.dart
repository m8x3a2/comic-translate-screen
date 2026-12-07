/// Incognito in the program's window: entering and leaving it (from the
/// file menu or the badge on the top bar) and, after a crash in it, the
/// choice of its work ([incognitoProvider]).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../state/incognito.dart';
import '../../state/project.dart';
import '../../state/workspace.dart';
import 'help_dialog.dart';
import 'labels.dart';

/// Enters incognito, or leaves it after asking (its pages close and what
/// was done meanwhile goes).
Future<void> toggleIncognito(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final notifier = ref.read(incognitoProvider.notifier);
  if (!ref.read(incognitoProvider)) {
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.visibility_off_outlined),
        title: Text(l.incognitoOn),
        content: Text(l.incognitoOnBody),
        actions: [
          TextButton(onPressed: () => showHelp(c, HelpTopic.work), child: Text(l.workHelp)),
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.incognitoStart)),
        ],
      ),
    );
    if (go == true) await notifier.enter();
    return;
  }
  final pages = ref.read(workspaceProvider).pages.length;
  final leave = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.visibility_outlined),
      title: Text(l.incognitoOff),
      content: Text(l.incognitoOffBody('$pages')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.incognitoLeave)),
      ],
    ),
  );
  if (leave == true) await notifier.leave();
}

/// After a crash or a hang in incognito: its work restored (and incognito
/// goes on) or all of it removed. Whether the work was restored.
Future<bool> offerIncognitoCrash(BuildContext context, WidgetRef ref) async {
  final notifier = ref.read(incognitoProvider.notifier);
  final started = notifier.crashed();
  if (started == null) return false;
  final l = context.l10n;
  final when = DateFormat.yMd(Localizations.localeOf(context).toString()).add_Hm().format(started);
  final recovery = ref.read(projectProvider.notifier).findRecovery();
  final restore = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.visibility_off_outlined),
      title: Text(l.incognitoCrashTitle),
      content: Text(
        recovery == null ? l.incognitoCrashBodyNoWork(when) : l.incognitoCrashBody(when, '${recovery.pages}'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.incognitoCrashRemove)),
        if (recovery != null)
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.incognitoCrashRestore)),
      ],
    ),
  );
  if (restore != true) {
    await notifier.leave();
    return false;
  }
  notifier.resume();
  await ref.read(projectProvider.notifier).restoreRecovery();
  return true;
}

/// On the top bar while incognito is on; a tap leaves it.
class IncognitoBadge extends ConsumerWidget {
  const IncognitoBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(incognitoProvider)) return const SizedBox.shrink();
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return IconButton.filledTonal(
      tooltip: '${l.incognitoBadge}\n${l.incognitoOff}',
      style: IconButton.styleFrom(
        backgroundColor: scheme.tertiaryContainer,
        foregroundColor: scheme.onTertiaryContainer,
      ),
      onPressed: () => toggleIncognito(context, ref),
      icon: const Icon(Icons.visibility_off_outlined),
    );
  }
}
