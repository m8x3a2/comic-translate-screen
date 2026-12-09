/// Panels of the editor window that fold away (the owner's site Learn-words
/// does the same): a "☰" button hides a panel, which leaves a narrow strip
/// with the same button to bring it back. Which panels are hidden is kept in
/// the settings (`ui.hidden_panels`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import 'labels.dart';
import 'phone_layout.dart';

/// The panels that fold.
abstract final class Panels {
  static const pages = 'pages';
  static const tools = 'tools';
  static const text = 'text';

  /// The view's buttons in the page's corner (zoom, mini view, shelf,
  /// reader): folded into one button (the owner's wish).
  static const zoom = 'zoom';

  /// The page arrows on the view's bar (the owner's wish, 2026-12-09):
  /// hidden by its "more" menu.
  static const pageArrows = 'page_arrows';
}

/// On a phone held upright the tools over the page are folded until opened
/// (the owner's choice of 2026-12-06: the page gets the room); kept apart
/// from the computer's choice.
const _phoneToolsOpen = 'phone_tools_open';

/// Panel [id] is hidden (on a phone held upright the tools: unless opened).
bool panelHidden(WidgetRef ref, String id, [BuildContext? context]) {
  if (id == Panels.tools && context != null && isPhoneLayout(context)) {
    return !ref.watch(settingsProvider.select((s) => s.hiddenPanels.contains(_phoneToolsOpen)));
  }
  return ref.watch(settingsProvider.select((s) => s.hiddenPanels.contains(id)));
}

/// Hides panel [id] or shows it again.
void togglePanel(WidgetRef ref, String id, [BuildContext? context]) {
  final key = id == Panels.tools && context != null && isPhoneLayout(context) ? _phoneToolsOpen : id;
  ref.read(settingsProvider.notifier).change((s) {
    if (!s.hiddenPanels.remove(key)) s.hiddenPanels.add(key);
  });
}

/// The "☰" button of panel [id].
class PanelToggle extends ConsumerWidget {
  const PanelToggle(this.id, {super.key, required this.label});

  final String id;

  /// The panel's name, for the tooltip.
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = panelHidden(ref, id, context);
    return IconButton(
      tooltip: hidden ? context.l10n.panelShow(label) : context.l10n.panelHide(label),
      visualDensity: VisualDensity.compact,
      onPressed: () => togglePanel(ref, id, context),
      icon: const Icon(Icons.menu),
    );
  }
}

/// What is left of a hidden side panel: a narrow column with the "☰" button
/// and the panel's name written upwards.
class FoldedSidePanel extends StatelessWidget {
  const FoldedSidePanel(this.id, {super.key, required this.label});

  final String id;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 40,
      child: Column(
        children: [
          const SizedBox(height: 4),
          PanelToggle(id, label: label),
          const SizedBox(height: 8),
          RotatedBox(
            quarterTurns: 3,
            child: Text(label, style: theme.textTheme.labelMedium?.copyWith(color: theme.hintColor)),
          ),
        ],
      ),
    );
  }
}

/// What is left of the hidden tool bar: a thin row with the "☰" button.
class FoldedToolBar extends StatelessWidget {
  const FoldedToolBar({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          PanelToggle(Panels.tools, label: label),
          Text(label, style: theme.textTheme.labelMedium?.copyWith(color: theme.hintColor)),
        ],
      ),
    );
  }
}
