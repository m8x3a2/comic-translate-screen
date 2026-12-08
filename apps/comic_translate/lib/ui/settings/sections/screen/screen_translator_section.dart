/// Settings → Screen → Translator (the owner's wish of 2026-12-05, idea 15):
/// the comics' translator tab with the Screen Translator's own settings, a tab
/// of its own. Before (2026-12-06) it stood under the screen's recognition,
/// where its settings ("Continue in the open chat", "Pages in one message")
/// looked like the recognition's own and were changed instead of them.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../screen/screen_mode.dart';
import '../../../../screen/screen_spend.dart';
import '../../../../state/app_state.dart';
import '../../../common/labels.dart';
import '../../settings_controls.dart';
import '../../settings_section.dart';
import '../../usage_section.dart' show formatMoney;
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
        const ScreenSpendPanel(),
        Text(l.screenTranslatorTabHelp, style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        const ScreenOwnScope(child: TranslatorSection(forScreen: true)),
      ],
    );
  }
}

/// The spend of the session and what one reading may cost (the owner,
/// 2026-12-08): the screen's longest answer, the requests and tokens since
/// it was turned on, and a warning when a model spent some on thinking.
class ScreenSpendPanel extends ConsumerWidget {
  const ScreenSpendPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final cap = ref.watch(settingsProvider.select((s) => s.screenTool.maxTokens));
    final on = ref.watch(screenModeProvider);
    final spend = ref.watch(screenSpendProvider);
    final small = theme.textTheme.bodySmall;
    return SettingsGroup(
      title: l.screenSpendTitle,
      children: [
        SettingsDropdown<int>(
          key: const ValueKey('screen-max-tokens'),
          label: l.screenMaxTokens,
          value: ScreenToolSettings.maxTokensChoices.contains(cap) ? cap : ScreenToolSettings.defaultMaxTokens,
          options: {for (final n in ScreenToolSettings.maxTokensChoices) n: n == 0 ? l.screenMaxTokensOff : '$n'},
          help: l.screenMaxTokensHelp,
          info: l.screenMaxTokensInfo,
          onChanged: (v) => changeSettings(ref, (s) => s.screenTool = s.screenTool.copyWith(maxTokens: v)),
        ),
        Text(
          !on
              ? l.screenSpendOff
              : spend.isEmpty
              ? l.screenSpendNone
              : screenSpendText(context, spend, thinking: false),
          style: small?.copyWith(fontWeight: spend.isEmpty ? null : FontWeight.w600),
        ),
        if (on && spend.thinking > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l.screenSpendThinking(_count(context, spend.thinking)),
              style: small?.copyWith(color: theme.colorScheme.error),
            ),
          ),
      ],
    );
  }
}

String _count(BuildContext context, int n) =>
    NumberFormat.decimalPattern(Localizations.localeOf(context).toString()).format(n);

/// [spend] in a line (with the warning about thinking when [thinking]).
String screenSpendText(BuildContext context, ScreenSpend spend, {bool thinking = true}) {
  final l = context.l10n;
  final line = [
    l.screenSpendLine(_count(context, spend.requests), '${spend.estimated ? '≈' : ''}${_count(context, spend.tokens)}'),
    if (spend.cost case final cost?) formatMoney(context, cost),
  ].join(' · ');
  return thinking && spend.thinking > 0 ? '$line. ${l.screenSpendThinking(_count(context, spend.thinking))}' : line;
}
