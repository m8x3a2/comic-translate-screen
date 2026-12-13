/// Settings → Exchange with a chat.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/app_state.dart';
import '../../common/help_dialog.dart';
import '../../common/labels.dart';
import '../../common/plugin_form.dart';
import '../../shell_full/prompt_presets.dart';
import '../settings_controls.dart';

class ExchangeSection extends ConsumerStatefulWidget {
  const ExchangeSection({super.key});

  @override
  ConsumerState<ExchangeSection> createState() => _ExchangeSectionState();
}

class _ExchangeSectionState extends ConsumerState<ExchangeSection> {
  /// Changes when an instruction goes back to the built-in one.
  var _promptResets = 0;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final e = ref.watch(settingsProvider.select((s) => s.exchange));
    void set(ExchangeSettings Function(ExchangeSettings e) f) => changeSettings(ref, (s) => s.exchange = f(s.exchange));
    // The chosen styles with [id] turned on or off.
    List<String> turned(String id, bool on) => [
      for (final a in e.activeStyles)
        if (a != id) a,
      if (on) id,
    ];
    final kinds = {
      ExchangePrompt.both: l.chatModeBoth,
      ExchangePrompt.bothApart: l.chatPromptBothApart,
      ExchangePrompt.recognize: l.chatModeRecognize,
      ExchangePrompt.translate: l.chatModeTranslate,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          children: [
            Text(l.chatSettingsHelp, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => showHelp(context, HelpTopic.exchange),
                icon: const Icon(Icons.help_outline),
                label: Text(l.chatHelpSettings),
              ),
            ),
            const SizedBox(height: 8),
            settingsSwitch(
              l.chatTogether,
              e.together,
              (v) => set((e) => e.copyWith(together: v)),
              help: l.chatTogetherHelp,
            ),
            // Only where they mean something (the settings review of 2026-12-08):
            // both forms of the answer are of "one message", and two lists are
            // of the original and the translation.
            if (e.together)
              settingsSwitch(
                l.chatOnlyTranslation,
                e.onlyTranslation,
                (v) => set((e) => e.copyWith(onlyTranslation: v)),
                help: l.chatOnlyTranslationHelp,
              ),
            if (e.together && !e.onlyTranslation)
              settingsSwitch(l.chatApart, e.apart, (v) => set((e) => e.copyWith(apart: v)), help: l.chatApartHelp),
          ],
        ),
        SettingsGroup(
          title: l.chatPicturesTitle,
          children: [
            SettingsDropdown(
              label: l.chatImages,
              value: e.images,
              options: {
                ExchangeImages.sheets: l.chatImagesSheets,
                ExchangeImages.crops: l.chatImagesCrops,
                ExchangeImages.both: l.chatImagesBoth,
              },
              info: l.chatImagesInfo,
              onChanged: (v) => set((e) => e.copyWith(images: v)),
            ),
            if (e.images.hasSheets)
              SettingsDropdown(
                label: l.chatSheetLayout,
                value: e.sheetLayout,
                options: sheetLayoutLabels(l),
                onChanged: (v) => set((e) => e.copyWith(sheetLayout: v)),
              ),
            SettingsDropdown(
              label: l.chatSheets,
              value: e.grouping,
              options: {SheetGrouping.size: l.chatGroupingSize, SheetGrouping.count: l.chatGroupingCount},
              info: l.chatGroupingInfo,
              onChanged: (v) => set((e) => e.copyWith(grouping: v)),
            ),
            if (e.grouping == SheetGrouping.count)
              settingsNumber(
                'exchange.per_sheet',
                l.chatPerSheet,
                e.perSheet,
                (v) => set((e) => e.copyWith(perSheet: v.toInt().clamp(1, 200))),
              ),
            settingsNumber(
              'exchange.sheet_max_px',
              l.chatSheetSizePx,
              e.sheetMaxPx,
              (v) => set(
                (e) =>
                    e.copyWith(sheetMaxPx: v.toInt().clamp(ExchangeSettings.minSheetPx, ExchangeSettings.maxSheetPx)),
              ),
              info: l.chatSheetSizeInfo,
            ),
            settingsSwitch(l.chatSheetPerPage, e.sheetPerPage, (v) => set((e) => e.copyWith(sheetPerPage: v))),
            SettingsDropdown(
              label: l.chatContextImage,
              value: e.contextImage,
              options: {
                ContextImage.off: l.chatContextOff,
                ContextImage.separate: l.chatContextSeparate,
                ContextImage.onSheet: l.chatContextOnSheet,
              },
              info: l.chatContextInfo,
              onChanged: (v) => set((e) => e.copyWith(contextImage: v)),
            ),
            if (e.images.hasCrops)
              settingsNumber(
                'exchange.crops_per_folder',
                l.chatCropsPerFolder,
                e.cropsPerFolder,
                (v) => set((e) => e.copyWith(cropsPerFolder: v.toInt().clamp(1, 1000))),
              ),
          ],
        ),
        SettingsGroup(
          title: l.chatAnswerTitle,
          children: [
            SettingsDropdown(
              label: l.chatTextFiles,
              value: e.textFiles,
              options: {
                ExchangeTextFiles.all: l.chatTextFilesAll,
                ExchangeTextFiles.pages: l.chatTextFilesPages,
                ExchangeTextFiles.both: l.chatTextFilesBoth,
              },
              info: l.chatTextFilesInfo,
              onChanged: (v) => set((e) => e.copyWith(textFiles: v)),
            ),
            DebouncedTextField(
              key: const ValueKey('exchange.placeholder'),
              value: e.placeholder,
              label: l.chatPlaceholder,
              help: l.chatPlaceholderHelp,
              onChanged: (v) => set((e) => e.copyWith(placeholder: v)),
            ),
            settingsSwitch(
              l.chatSplitFiles,
              e.splitFiles,
              (v) => set((e) => e.copyWith(splitFiles: v)),
              help: l.chatSplitFilesHelp,
            ),
            settingsSwitch(
              l.chatSharedTexts,
              e.sharedTexts,
              (v) => set((e) => e.copyWith(sharedTexts: v)),
              help: l.chatSharedTextsHelp,
            ),
            settingsSwitch(
              l.chatAnswerFromClipboard,
              e.answerFromClipboard,
              (v) => set((e) => e.copyWith(answerFromClipboard: v)),
              help: l.chatAnswerFromClipboardHelp,
            ),
            settingsSwitch(
              l.chatCheckFit,
              e.checkFit,
              (v) => set((e) => e.copyWith(checkFit: v)),
              help: l.chatCheckFitHelp,
            ),
            DebouncedTextField(
              key: const ValueKey('exchange.separator'),
              value: e.separator,
              label: l.chatSeparator,
              help: l.chatSeparatorHelp,
              onChanged: (v) =>
                  set((e) => e.copyWith(separator: v.trim().isEmpty ? defaultExchangeSeparator : v.trim())),
            ),
            const SizedBox(height: 12),
            DebouncedTextField(
              key: const ValueKey('exchange.answer_marks'),
              value: e.answerMarks.join(' '),
              label: l.chatAnswerMarks,
              help: l.chatAnswerMarksHelp,
              onChanged: (v) => set((e) => e.copyWith(answerMarks: parseAnswerMarks(v))),
            ),
            if (!listEquals(e.answerMarks, defaultAnswerMarks))
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => set((e) => e.copyWith(answerMarks: defaultAnswerMarks)),
                  child: Text(l.chatAnswerMarksDefault),
                ),
              ),
          ],
        ),
        SettingsGroup(
          title: l.chatStylesTitle,
          children: [
            Text(l.chatStylesHelp, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            for (final style in builtInPromptStyles)
              settingsSwitch(
                promptStyleName(l, style),
                e.activeStyles.contains(style.id),
                (v) => set((e) => e.copyWith(activeStyles: turned(style.id, v))),
                help: style.text,
              ),
            for (final (i, style) in e.ownStyles.indexed)
              _OwnStyle(
                key: ValueKey(style.id),
                style: style,
                active: e.activeStyles.contains(style.id),
                onChanged: (s) => set((e) => e.copyWith(ownStyles: [...e.ownStyles]..[i] = s)),
                onActive: (v) => set((e) => e.copyWith(activeStyles: turned(style.id, v))),
                onDelete: () => set(
                  (e) => e.copyWith(ownStyles: [...e.ownStyles]..removeAt(i), activeStyles: turned(style.id, false)),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => set((e) {
                  final taken = {for (final s in e.ownStyles) s.id};
                  var n = 1;
                  while (taken.contains('own_$n')) {
                    n++;
                  }
                  return e.copyWith(ownStyles: [...e.ownStyles, PromptStyle('own_$n', '')]);
                }),
                icon: const Icon(Icons.add),
                label: Text(l.chatOwnStyleAdd),
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: l.chatPromptsTitle,
          children: [
            Text(
              l.chatPromptsHelp('{source}, {target}, {labels}, {lines}, {context}, {pictures}, {kind}, {separator}'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            for (final m in kinds.entries) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PromptPresetPicker(
                    settings: e,
                    kind: m.key,
                    onPick: (text) {
                      set((e) => e.withPrompt(m.key, text));
                      setState(() => _promptResets++);
                    },
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      final name = await askPresetName(context, initial: e.activePreset(m.key)?.name ?? '');
                      if (name == null) return;
                      final text = e.promptFor(m.key).isEmpty ? defaultExchangePrompts[m.key]! : e.promptFor(m.key);
                      set((e) => e.withPreset(m.key, PromptPreset(name, text)));
                    },
                    icon: const Icon(Icons.bookmark_add_outlined),
                    label: Text(l.chatPresetSave),
                  ),
                  if (e.activePreset(m.key) case final active?)
                    TextButton.icon(
                      onPressed: () => set((e) => e.withoutPreset(m.key, active.name)),
                      icon: const Icon(Icons.delete_outline),
                      label: Text(l.chatPresetDelete),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              DebouncedTextField(
                key: ValueKey('exchange.prompt.${m.key.name}.$_promptResets'),
                value: e.promptFor(m.key).isEmpty ? defaultExchangePrompts[m.key]! : e.promptFor(m.key),
                label: m.value,
                multiline: true,
                onChanged: (v) =>
                    set((e) => e.withPrompt(m.key, v.trim() == defaultExchangePrompts[m.key]!.trim() ? '' : v)),
              ),
              if (e.promptFor(m.key).isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      set((e) => e.withPrompt(m.key, ''));
                      setState(() => _promptResets++);
                    },
                    child: Text(l.chatPromptDefault),
                  ),
                ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ],
    );
  }
}

/// The exchange with a chat AI by hand.
/// A style of translation the user wrote: its name, what to ask, on or off.
class _OwnStyle extends StatelessWidget {
  const _OwnStyle({
    super.key,
    required this.style,
    required this.active,
    required this.onChanged,
    required this.onActive,
    required this.onDelete,
  });

  final PromptStyle style;
  final bool active;
  final ValueChanged<PromptStyle> onChanged;
  final ValueChanged<bool> onActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Switch(value: active, onChanged: onActive),
          const SizedBox(width: 8),
          SizedBox(
            width: 180,
            child: DebouncedTextField(
              value: style.name,
              label: l.chatOwnStyleName,
              onChanged: (v) => onChanged(PromptStyle(style.id, style.text, name: v)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DebouncedTextField(
              value: style.text,
              label: l.chatOwnStyleText,
              hint: 'Keep it short and punchy.',
              onChanged: (v) => onChanged(PromptStyle(style.id, v, name: style.name)),
            ),
          ),
          IconButton(tooltip: l.chatOwnStyleDelete, onPressed: onDelete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
    );
  }
}
