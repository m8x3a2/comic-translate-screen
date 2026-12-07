/// Settings → Screen → Frame sets.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../state/app_state.dart';
import '../../../common/labels.dart';
import '../../../common/plugin_form.dart';
import '../../settings_controls.dart';

/// "Screen → Frame sets".
class ScreenSetsSection extends ConsumerWidget {
  const ScreenSetsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(settingsProvider).screenTool;
    void tool(ScreenToolSettings Function(ScreenToolSettings t) change) =>
        changeSettings(ref, (s) => s.screenTool = change(s.screenTool));
    return _sets(context, context.l10n, Theme.of(context), t, tool);
  }

  Widget _sets(
    BuildContext context,
    AppLocalizations l,
    ThemeData theme,
    ScreenToolSettings t,
    void Function(ScreenToolSettings Function(ScreenToolSettings t)) tool,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(l.screenSetsIntro, style: theme.textTheme.bodySmall),
      const SizedBox(height: 12),
      if (t.sets.isEmpty) Text(l.screenSetsNone, style: theme.textTheme.bodySmall),
      for (final (i, set) in t.sets.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: DebouncedTextField(
                  key: ValueKey(('set', i, t.sets.length)),
                  value: set.name,
                  label: l.screenSetFrames(set.frames.length, set.frames.where((f) => f.watch).length),
                  onChanged: (v) => tool((t) {
                    final sets = [...t.sets];
                    if (i < sets.length && v.trim().isNotEmpty) sets[i] = ScreenFrameSet(v.trim(), sets[i].frames);
                    return t.copyWith(sets: sets);
                  }),
                ),
              ),
              IconButton(
                tooltip: l.screenSetDelete,
                onPressed: () => tool((t) => t.copyWith(sets: [...t.sets]..removeAt(i))),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
    ],
  );
}
