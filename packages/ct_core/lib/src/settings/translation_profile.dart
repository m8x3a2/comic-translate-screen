/// Translation profiles (the owner's idea of 2026-12-05): a translator and
/// a reader saved under a name and switched in one go, say "My key" and
/// "DeepSeek" for when the key stops working. One list for the editor and
/// the screen; the keys stay where they are (a profile names the
/// translator and the connection, never a key).
library;

import 'dart:convert';

import 'app_settings.dart';
import 'screen_tool_settings.dart';

/// The "Own server" translator (its settings live with each connection).
const _ownServerTranslator = 'openai_compatible';

/// A translator and a reader with their settings, under a name.
class TranslationProfile {
  const TranslationProfile({
    required this.name,
    required this.translator,
    this.ownServer = '',
    this.translatorValues = const {},
    required this.ocr,
    this.ocrOwnServer,
    this.ocrValues = const {},
    this.fromImage = false,
    this.onlyTranslation = true,
  });

  final String name;

  /// The translator plugin.
  final String translator;

  /// The connection of "Own server" when [translator] is it ('' the first).
  final String ownServer;

  /// The translator's settings (none for "Own server": its connection
  /// holds them). Never keys: they stay in the protected storage.
  final Map<String, Object?> translatorValues;

  /// The reader (OCR plugin).
  final String ocr;

  /// The connection of "Own server" the reader goes through, when it is
  /// that one (see [ScreenOcrSettings.profile]).
  final String? ocrOwnServer;

  /// The reader's settings, without those of the way below.
  final Map<String, Object?> ocrValues;

  /// A reader that can translate as it reads: from the picture in one
  /// request ([ScreenOcrSettings.fromImage]), only the translation written.
  final bool fromImage;
  final bool onlyTranslation;

  /// What [s] translates and reads with now (the editor's way of keeping
  /// it: [AppSettings.translator], its plugin settings, the connections).
  factory TranslationProfile.of(AppSettings s, {String name = ''}) {
    final values = {...?s.plugins[s.ocr]}..removeWhere((k, _) => ScreenOcrSettings.ownKeys.contains(k));
    final reader = s.plugins[s.ocr] ?? const {};
    return TranslationProfile(
      name: name,
      translator: s.translator,
      ownServer: s.translator == _ownServerTranslator ? s.ownServerProfile : '',
      translatorValues: s.translator == _ownServerTranslator ? const {} : {...?s.plugins[s.translator]},
      ocr: s.ocr,
      ocrOwnServer: s.ocr == ScreenOcrSettings.ownServerOcrId ? s.ownServerOcrProfile : null,
      ocrValues: values,
      fromImage: reader['together'] == true,
      onlyTranslation: reader['only_translation'] != false,
    );
  }

  /// The same under another name.
  TranslationProfile named(String name) => TranslationProfile.fromJson({...toJson(), 'name': name})!;

  /// The same with other settings of the translator or of the reader.
  TranslationProfile withValues({Map<String, Object?>? translator, Map<String, Object?>? ocr}) => TranslationProfile(
    name: name,
    translator: this.translator,
    ownServer: ownServer,
    translatorValues: translator ?? translatorValues,
    ocr: this.ocr,
    ocrOwnServer: ocrOwnServer,
    ocrValues: ocr ?? ocrValues,
    fromImage: fromImage,
    onlyTranslation: onlyTranslation,
  );

  /// [s] translating and reading as this profile says (the editor's
  /// settings). A connection of "Own server" that is gone is not chosen.
  void applyTo(AppSettings s) {
    s.translator = translator;
    if (translator == _ownServerTranslator) {
      if (ownServer.isEmpty || s.ownServerNames.containsKey(ownServer)) s.ownServerProfile = ownServer;
    } else {
      s.plugins[translator] = {...translatorValues};
    }
    s.ocr = ocr;
    s.plugins[ocr] = {
      ...ocrValues,
      if (ScreenOcrSettings.togetherReaders.contains(ocr)) ...{
        'together': fromImage,
        'only_translation': onlyTranslation,
      },
    };
    // The reader's connection as it was (null: an address of its own); one
    // that is gone: the first.
    if (ocr == ScreenOcrSettings.ownServerOcrId) s.ownServerOcrProfile = _connection(ocrOwnServer, s);
  }

  /// [id] when this device has that connection of "Own server" (null and ''
  /// as they are), else the first one ('').
  static String? _connection(String? id, AppSettings s) =>
      id == null || id.isEmpty || s.ownServerNames.containsKey(id) ? id : '';

  /// [t] (the screen's own settings) translating and reading as this
  /// profile says; [s] tells which connections there are.
  ScreenToolSettings applyToScreen(ScreenToolSettings t, AppSettings s) {
    final ownTranslator = translator == _ownServerTranslator;
    final connection = ownServer.isEmpty || s.ownServerNames.containsKey(ownServer) ? ownServer : '';
    final old = t.ocr ?? s.screenOcr;
    return t.copyWith(
      translator: ownTranslator ? '${ScreenToolSettings.ownServerPrefix}$connection' : translator,
      translatorValues: ownTranslator
          ? null
          : {
              ...t.translatorValues,
              translator: {...translatorValues},
            },
      ocr: ScreenOcrSettings(
        engine: ocr,
        profile: ocr == ScreenOcrSettings.ownServerOcrId ? _connection(ocrOwnServer, s) : null,
        values: {
          ...old.values,
          ocr: {...ocrValues},
        },
        fromImage: ScreenOcrSettings.togetherReaders.contains(ocr) && fromImage,
        onlyTranslation: onlyTranslation,
      ),
    );
  }

  /// The same translator and reader with the same settings as [other],
  /// whatever the names.
  bool sameAs(TranslationProfile other) =>
      jsonEncode({...toJson(), 'name': ''}) == jsonEncode({...other.toJson(), 'name': ''});

  Map<String, Object?> toJson() => {
    'name': name,
    'translator': translator,
    if (ownServer.isNotEmpty) 'own_server': ownServer,
    if (translatorValues.isNotEmpty) 'translator_values': _sorted(translatorValues),
    'ocr': ocr,
    'ocr_own_server': ?ocrOwnServer,
    if (ocrValues.isNotEmpty) 'ocr_values': _sorted(ocrValues),
    if (fromImage) 'from_image': true,
    if (!onlyTranslation) 'only_translation': false,
  };

  static TranslationProfile? fromJson(Object? json) {
    if (json is! Map) return null;
    final name = json['name'], translator = json['translator'], ocr = json['ocr'];
    if (name is! String || translator is! String || translator.isEmpty || ocr is! String || ocr.isEmpty) {
      return null;
    }
    Map<String, Object?> map(Object? v) => v is Map ? {for (final e in v.entries) '${e.key}': e.value} : const {};
    return TranslationProfile(
      name: name.trim(),
      translator: translator,
      ownServer: json['own_server'] is String ? json['own_server'] as String : '',
      translatorValues: map(json['translator_values']),
      ocr: ocr,
      ocrOwnServer: json['ocr_own_server'] is String ? json['ocr_own_server'] as String : null,
      ocrValues: map(json['ocr_values']),
      fromImage: json['from_image'] == true,
      onlyTranslation: json['only_translation'] != false,
    );
  }

  /// Keys in order, so the same settings compare the same.
  static Map<String, Object?> _sorted(Map<String, Object?> m) => {for (final k in m.keys.toList()..sort()) k: m[k]};
}
