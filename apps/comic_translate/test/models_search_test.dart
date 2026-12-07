// Settings → Models: the search keeps the models whose name, purpose, file
// or licence has every word typed.

import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/ui/common/labels.dart' show modelText;
import 'package:comic_translate/ui/settings/models_section.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l = lookupAppLocalizations(const Locale('ru'));
  List<String> found(String query) => [
    for (final m in ModelCatalog.all)
      if (modelFitsSearch(m, query, title: modelText(l, m).$1, info: modelText(l, m).$2)) m.id,
  ];

  test('every word must be found; case aside; nothing typed keeps all', () {
    expect(found(''), hasLength(ModelCatalog.all.length));
    final one = ModelCatalog.all.first;
    expect(found(one.displayName.toUpperCase()), contains(one.id));
    expect(found(one.displayName).length, lessThan(ModelCatalog.all.length));
    // By its Russian title too.
    final title = modelText(l, one).$1;
    expect(found(title.split(' ').first), contains(one.id));
    expect(found('zzzz nothing'), isEmpty);
    expect(found('${one.displayName} zzzz'), isEmpty, reason: 'every word');
  });

  test('by the names of its files and their site (Codex: RT-DETR)', () {
    const m = ModelCatalog.rtdetrV2;
    final name = m.files.first.name;
    expect(name, 'detector-v4-s_int8.onnx');
    expect(found(name), contains(m.id));
    expect(found('DETECTOR-V4 huggingface.co'), contains(m.id));
    expect(found('rtdetr-v2-int8 huggingface.co'), contains(m.id));
  });
}
