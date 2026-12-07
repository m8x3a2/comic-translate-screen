/// The mini guide at the first start (the owner's wish of 2026-12-05): a
/// few steps that show where things are, "Skip" at any time and "Don't
/// show again". Shown again from Settings → General.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';

/// One step: the icon of the button it is about, a title and a few lines.
typedef GuideStep = ({IconData icon, String title, String text});

/// The steps, in the program's language.
List<GuideStep> guideSteps(AppLocalizations l) => [
  (icon: Icons.auto_stories_outlined, title: l.guideWelcomeTitle, text: l.guideWelcomeText),
  (icon: Icons.folder_open, title: l.guideOpenTitle, text: l.guideOpenText),
  (icon: Icons.translate, title: l.guideTranslatorTitle, text: l.guideTranslatorText),
  (icon: Icons.play_arrow_rounded, title: l.guideTranslateTitle, text: l.guideTranslateText),
  (icon: Icons.screenshot_monitor_outlined, title: l.guideScreenTitle, text: l.guideScreenText),
  (icon: Icons.settings_outlined, title: l.guideSettingsTitle, text: l.guideSettingsText),
];

/// The guide when it is not seen yet (a new install).
Future<void> maybeShowOnboardingGuide(BuildContext context, WidgetRef ref) async {
  if (ref.read(settingsProvider).guideSeen) return;
  await showOnboardingGuide(context, ref);
}

/// The guide; on closing, "Don't show again" ticked marks it seen.
Future<void> showOnboardingGuide(BuildContext context, WidgetRef ref) async {
  final never = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const OnboardingGuide(),
  );
  if (never == true) await ref.read(settingsProvider.notifier).change((s) => s.guideSeen = true);
}

/// The guide's dialog; it closes with whether "Don't show again" is ticked.
class OnboardingGuide extends StatefulWidget {
  const OnboardingGuide({super.key});

  @override
  State<OnboardingGuide> createState() => _OnboardingGuideState();
}

class _OnboardingGuideState extends State<OnboardingGuide> {
  final _pages = PageController();
  var _at = 0;
  var _never = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int to) => _pages.animateToPage(to, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final steps = guideSteps(l);
    final last = _at == steps.length - 1;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: Text(l.guideTitle, style: theme.textTheme.titleMedium)),
                  TextButton(
                    key: const ValueKey('guide/skip'),
                    // Skipped: not shown again (the owner's choice of
                    // 2026-12-06; Settings → General shows it again).
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l.guideSkip),
                  ),
                ],
              ),
              Flexible(
                child: SizedBox(
                  height: 300,
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (i) => setState(() => _at = i),
                    children: [
                      for (final s in steps)
                        SingleChildScrollView(
                          child: Column(
                            children: [
                              const SizedBox(height: 12),
                              CircleAvatar(
                                radius: 32,
                                backgroundColor: theme.colorScheme.secondaryContainer,
                                child: Icon(s.icon, size: 34, color: theme.colorScheme.onSecondaryContainer),
                              ),
                              const SizedBox(height: 16),
                              Text(s.title, style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
                              const SizedBox(height: 10),
                              Text(s.text, style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < steps.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _at ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: i == _at ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              CheckboxListTile(
                key: const ValueKey('guide/never'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                value: _never,
                onChanged: (v) => setState(() => _never = v ?? false),
                title: Text(l.guideNever),
              ),
              Row(
                children: [
                  if (_at > 0) TextButton(onPressed: () => _go(_at - 1), child: Text(l.guideBack)),
                  const Spacer(),
                  FilledButton(
                    key: const ValueKey('guide/next'),
                    onPressed: last ? () => Navigator.pop(context, _never) : () => _go(_at + 1),
                    child: Text(last ? l.guideDone : l.guideNext),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
