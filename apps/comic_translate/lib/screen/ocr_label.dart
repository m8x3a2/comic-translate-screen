/// What reads the screen, as the ball's menu tells it in one line.
library;

import '../l10n/app_localizations.dart';

/// What reads the screen, for the menu's line: the engine's short name, its
/// model (or connection) and whether that model translates too.
class ScreenOcrLabel {
  const ScreenOcrLabel(
    this.engine, {
    this.model = '',
    this.connection = '',
    this.byModel = false,
    this.together = false,
    this.maxPictures,
    this.problem,
    this.editorProfile = false,
    this.detector = '',
    this.level = '',
    this.textPrep = '',
    this.source = '',
    this.translator = '',
  });

  /// "PP-OCR", "Own server", "OpenRouter" ("Default" tells its scheme:
  /// manga-ocr with PP-OCR for large text, by script with "Auto").
  final String engine;

  /// The settings are the editor's ("as in the editor").
  final bool editorProfile;

  /// How text is found, the recognition level (empty: not of this OCR), the
  /// preparation of small text and the language of the text, as shown.
  final String detector;
  final String level;
  final String textPrep;
  final String source;

  /// The translator with its level or model ("Offline · High ·
  /// index-translate-9b-q4"); empty when the model translates.
  final String translator;
  final String model;

  /// The connection of "Own server" (its name or address).
  final String connection;

  /// A model by key that sees pictures (it can translate while it reads).
  final bool byModel;

  /// "From the picture": the model reads and translates in one request.
  final bool together;

  /// The model's "Pictures in one request" (null: not a model).
  final int? maxPictures;

  /// What keeps it from reading ("the connection was deleted", "no model").
  final String? problem;
}

/// [name] shortened to [max] characters for one line: the vendor prefix of
/// a model id goes (`google/gemini-2.5-flash` → `gemini-2.5-flash`), then the
/// middle (`qwen2.5-vl-7b-instruct-q4_k_m` → `qwen2.5-vl-7…-q4_k_m`).
String shortModelName(String name, {int max = 20}) {
  var n = name.trim();
  final slash = n.lastIndexOf('/');
  if (n.length > max && slash > 0 && slash < n.length - 1) n = n.substring(slash + 1);
  if (n.length <= max) return n;
  final keep = max - 1;
  final head = (keep * 0.6).ceil(), tail = keep - head;
  return '${n.substring(0, head)}…${n.substring(n.length - tail)}';
}

/// The menu's line of what reads the screen ([full]: everything, for its
/// help: the profile, how text is found, the level, the language, the
/// translator and what the last reading used).
String ocrLine(AppLocalizations l, ScreenOcrLabel o, {bool full = false}) {
  final detail = o.model.isNotEmpty
      ? (full ? o.model : shortModelName(o.model))
      : (full ? o.connection : shortModelName(o.connection));
  final name = [o.engine, if (detail.isNotEmpty) detail, if (o.level.isNotEmpty) o.level, ?o.problem].join(' · ');
  if (!full) return o.together ? l.screenOcrLineImage(name) : l.screenOcrLine(name);
  final what = [
    o.engine,
    if (o.connection.isNotEmpty && o.model.isNotEmpty) l.screenOcrConnection(o.connection),
    if (o.model.isNotEmpty) l.screenOcrModel(o.model),
    if (o.level.isNotEmpty) l.screenOcrLevel(o.level),
  ].join(', ');
  // Four lines of help in the menu: the rest (how text is found, what the
  // last reading used) is in "Screen → Recognition" and "History".
  return [
    '${o.editorProfile ? l.screenProfileEditor : l.screenProfileOwn}.',
    o.together ? l.screenOcrHelpImage(what) : l.screenOcrHelp(what),
    if (!o.together && o.translator.isNotEmpty) l.screenDetailsTranslator(o.translator),
    ?o.problem,
    l.screenOcrOpen,
  ].join(' ');
}
