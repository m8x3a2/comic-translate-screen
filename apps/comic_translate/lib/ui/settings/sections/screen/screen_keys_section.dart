/// Settings → Screen → Keys and the ball.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../state/app_state.dart';
import '../../../common/labels.dart';
import '../../screen_settings_parts.dart';
import '../../settings_controls.dart';

/// "Screen → Keys and the ball".
class ScreenKeysSection extends ConsumerWidget {
  const ScreenKeysSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(settingsProvider).screenTool;
    void tool(ScreenToolSettings Function(ScreenToolSettings t) change) =>
        changeSettings(ref, (s) => s.screenTool = change(s.screenTool));
    return _keys(context, context.l10n, Theme.of(context), t, tool);
  }

  Widget _keys(
    BuildContext context,
    AppLocalizations l,
    ThemeData theme,
    ScreenToolSettings t,
    void Function(ScreenToolSettings Function(ScreenToolSettings t)) tool,
  ) {
    Widget ring(Color c, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: c, width: 4),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A phone has no global keys.
        if (!Platform.isAndroid)
          SettingsGroup(
            children: [
              settingsSwitch(
                l.screenHotKeys,
                t.hotKeys,
                (v) => tool((t) => t.copyWith(hotKeys: v)),
                help: l.screenHotKeysHelp,
              ),
              const ScreenKeysEditor(),
            ],
          ),
        SettingsGroup(
          children: [
            settingsSwitch(
              l.screenShowInShots,
              t.showInShots,
              (v) => tool((t) => t.copyWith(showInShots: v)),
              help: l.screenShowInShotsHelp,
            ),
            settingsSwitch(l.screenBallRight, t.ballRight, (v) => tool((t) => t.copyWith(ballRight: v))),
            settingsSwitch(
              l.screenKeyButton,
              t.keyButton,
              (v) => tool((t) => t.copyWith(keyButton: v)),
              help: l.screenKeyButtonHelp,
            ),
          ],
        ),
        SettingsGroup(
          title: l.screenBallColours,
          children: [
            ring(theme.colorScheme.outline, l.screenBallIdle),
            ring(Colors.lightBlueAccent, l.screenBallBusy),
            ring(Colors.greenAccent, l.screenBallWatching),
            ring(Colors.orange.shade300, l.screenBallEmpty),
            ring(theme.colorScheme.error, l.screenBallError),
          ],
        ),
      ],
    );
  }
}
