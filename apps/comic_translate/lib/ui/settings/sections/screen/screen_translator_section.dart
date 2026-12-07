/// Settings → Screen → Translator (the owner's wish of 2026-12-05, idea 15):
/// the comics' translator tab with the Screen Translator's own settings, a tab
/// of its own. Before (2026-12-06) it stood under the screen's recognition,
/// where its settings ("Continue in the open chat", "Pages in one message")
/// looked like the recognition's own and were changed instead of them.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../state/app_state.dart';
import '../../../common/labels.dart';
import '../../settings_controls.dart';
import '../../settings_section.dart';
import '../translator_section.dart';
import 'screen_own_scope.dart';

class ScreenTranslatorSection extends ConsumerWidget {
  const ScreenTranslatorSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final o = ref.watch(settingsProvider.select((s) => s.screenOcr));
    // "From the picture": what reads translates too, in the same request.
    final unused = o.canTogether && o.fromImage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (unused)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(l.screenTranslatorUnused),
              trailing: TextButton(
                onPressed: () => SettingsJump.to(context, SettingsSection.screenRead, l.screenPartRead),
                child: Text(l.screenPartRead),
              ),
            ),
          ),
        Text(l.screenTranslatorTabHelp, style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        const ScreenOwnScope(child: TranslatorSection(forScreen: true)),
      ],
    );
  }
}
