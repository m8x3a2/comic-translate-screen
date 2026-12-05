/// "Profiles and templates" (the owner's wish of 2026-12-05): translation
/// profiles — a translator and a reader under a name, switched in one go,
/// one list for the editor and the screen — with the ready-made sets and
/// the user's templates (moved here from "General").
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../screen/screen_mode.dart' show ownServerConnectionName;
import '../../state/app_state.dart';
import '../../state/translation_profiles.dart';
import '../../web_chat/recipe_library.dart' show libraryRecipeKey;
import '../../web_chat/web_chat_provider.dart';
import '../common/owned_fields.dart';
import '../common/plugin_strings.dart';
import 'settings_controls.dart' show SettingsGroup;
import 'settings_sets.dart';

/// What profile [p] translates and reads with, in words.
String profileSummary(BuildContext context, WidgetRef ref, TranslationProfile p) {
  final l = AppLocalizations.of(context);
  final s = ref.read(settingsProvider);
  final registry = ref.read(servicesProvider).registry;
  String name(String id) => registry.contains(id) ? pluginName(context, registry.info(id)) : id;
  String withRecipe(String id, Map<String, Object?> values) {
    final recipe = values[libraryRecipeKey];
    final entry = recipe is String ? ref.read(webChatHostProvider).library.byId(recipe) : null;
    return entry == null ? name(id) : '${name(id)} · ${entry.name}';
  }

  final translator = p.translator == 'openai_compatible'
      ? '${name(p.translator)}: ${ownServerConnectionName(s, p.ownServer, l)}'
      : withRecipe(p.translator, p.translatorValues);
  final reader = withRecipe(p.ocr, p.ocrValues);
  return p.fromImage ? l.profilesSummaryImage(reader) : l.profilesSummary(translator, reader);
}

/// The section: the profiles, then the sets and templates. [screen]: shown
/// on the screen's side (a profile is taken from and put in place for the
/// screen there).
class ProfilesSection extends ConsumerWidget {
  const ProfilesSection({super.key, required this.screen});

  final bool screen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final s = ref.watch(settingsProvider);
    final profiles = s.translationProfiles;
    final active = activeProfile(s, screen: screen);
    void change(void Function(AppSettings s) f) => ref.read(settingsProvider.notifier).change(f);
    void tell(String text) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));
    String? taken(String name, {String? except}) =>
        profiles.any((p) => p.name == name && p.name != except) ? l.profilesNameTaken : null;

    Future<void> save() async {
      final now = profileNow(ref.read(settingsProvider), screen: screen);
      final name = await askText(
        context,
        title: l.profilesSave,
        label: l.profilesName,
        help: screen ? l.profilesSaveFromScreen : l.profilesSaveFromEditor,
        above: profileSummary(context, ref, now),
        problem: (text) => taken(text),
      );
      if (name == null) return;
      change((s) => saveProfile(s, now.named(name)));
      tell(l.profilesSaved(name));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l.profilesTitle,
          children: [
            Text(l.profilesHelp, style: theme.textTheme.bodySmall),
            if (screen) ...[
              const SizedBox(height: 4),
              Text(
                screenHasOwn(s) ? l.profilesForScreenOwn : l.profilesForScreenEditor,
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 8),
            if (profiles.isEmpty) Text(l.profilesNone),
            for (final p in profiles)
              ListTile(
                key: ValueKey('profile/${p.name}'),
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  active?.name == p.name ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  color: active?.name == p.name ? theme.colorScheme.primary : null,
                ),
                title: Text(p.name),
                subtitle: Text(profileSummary(context, ref, p)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: active?.name == p.name
                          ? null
                          : () {
                              change((s) => applyProfile(s, p, screen: screen));
                              tell(l.profilesApplied(p.name));
                            },
                      child: Text(l.profilesApply),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (v) async {
                        switch (v) {
                          case 'update':
                            change((s) => saveProfile(s, profileNow(s, screen: screen, name: p.name)));
                            tell(l.profilesSaved(p.name));
                          case 'rename':
                            final name = await askText(
                              context,
                              title: l.profilesRename,
                              initial: p.name,
                              problem: (text) => taken(text, except: p.name),
                            );
                            if (name == null || name == p.name) break;
                            change(
                              (s) => s.translationProfiles = [
                                for (final x in s.translationProfiles) x.name == p.name ? x.named(name) : x,
                              ],
                            );
                          case 'delete':
                            change(
                              (s) => s.translationProfiles = [
                                for (final x in s.translationProfiles)
                                  if (x.name != p.name) x,
                              ],
                            );
                            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                              SnackBar(
                                content: Text(l.profilesDeleted(p.name)),
                                action: SnackBarAction(
                                  label: l.profilesUndo,
                                  onPressed: () => change((s) => saveProfile(s, p)),
                                ),
                              ),
                            );
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'update', child: Text(l.profilesUpdate)),
                        PopupMenuItem(value: 'rename', child: Text(l.profilesRename)),
                        PopupMenuItem(value: 'delete', child: Text(l.profilesDelete)),
                      ],
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: save,
                icon: const Icon(Icons.bookmark_add_outlined),
                label: Text(l.profilesSave),
              ),
            ),
          ],
        ),
        const SettingsSetsGroup(),
      ],
    );
  }
}
