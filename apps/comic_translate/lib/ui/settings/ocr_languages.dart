import 'package:ct_core/ct_core.dart';
import 'package:ct_ocr_windows/ct_ocr_windows.dart';
import 'package:ct_providers/ct_providers.dart' show windowsOcrLanguageTag;
import 'package:flutter/material.dart';

import '../common/labels.dart';
import '../common/language_menu.dart';
import '../common/plugin_strings.dart';

Future<void> showOcrLanguages(BuildContext context, PluginInfo info, AppSettings settings) async {
  final l = context.l10n;
  final windows = info.id == 'windows_ocr';
  var installed = const <String>[];
  if (windows) {
    try {
      installed = WindowsOcr.info().languages;
    } on WindowsOcrException {
      // Windows cannot report a usable list right now.
    } on ArgumentError {
      // The Windows OCR library may be missing from the build.
    }
  }
  final rows = <Widget>[];
  final model = info.field('model') == null
      ? ''
      : PluginConfig.resolve(info.settings, settings.pluginValues(info.id)).value<String>('model');
  if (info.readsLanguage != null || windows) {
    for (final language in Languages.sources) {
      final tag = windows ? windowsOcrLanguageTag(language.name, installed) : null;
      if (windows ? tag == null : !info.reads(language.name)) continue;
      final models = info.requiredModels(language.name).map((id) => ModelCatalog.byId(id)?.displayName ?? id);
      rows.add(
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: LanguageMenuLabel(language),
          subtitle: Text(tag ?? models.join(' · ')),
        ),
      );
    }
  }
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.ocrLanguagesAndModels),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(pluginName(context, info), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            if (model.isNotEmpty) Text(model),
            if (leveledOcrIds.contains(info.id))
              Text(settings.indexVisionOcr ? l.indexVisionOcrHelp : l.ocrLanguagesLevels),
            if (windows) Text(rows.isEmpty ? l.ocrNoWindowsLanguages : l.ocrWindowsLanguages),
            if (info.readsLanguage == null && !windows) Text(l.ocrLanguagesDependOnModel),
            ...rows,
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l.close))],
    ),
  );
}
