/// Settings → Export.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/app_state.dart';
import '../../common/labels.dart';
import '../settings_controls.dart';

class ExportSection extends ConsumerWidget {
  const ExportSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final e = ref.watch(settingsProvider.select((s) => s.export));
    void set(ExportSettings Function(ExportSettings e) f) => changeSettings(ref, (s) => s.export = f(s.export));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          children: [
            SettingsDropdown(
              label: l.imageFormat,
              info: l.imageFormatInfo,
              value: e.imageFormat,
              options: {'source': l.formatSource, 'png': 'PNG', 'jpg': 'JPG', 'webp': 'WEBP', 'psd': l.formatPsd},
              onChanged: (v) => set((e) => e.copyWith(imageFormat: v)),
            ),
          ],
        ),
        SettingsGroup(
          title: l.autoExport,
          children: [
            Text(l.autoExportHelp, style: Theme.of(context).textTheme.bodySmall),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.exportRawText),
              value: e.rawText,
              onChanged: (v) => set((e) => e.copyWith(rawText: v)),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.exportTranslatedText),
              value: e.translatedText,
              onChanged: (v) => set((e) => e.copyWith(translatedText: v)),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.exportCleaned),
              value: e.cleanedImage,
              onChanged: (v) => set((e) => e.copyWith(cleanedImage: v)),
            ),
          ],
        ),
      ],
    );
  }
}
