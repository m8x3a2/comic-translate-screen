import 'dart:convert';

import 'font_sets.dart';
import '../export/export_pages.dart';
import '../exchange/exchange_settings.dart';
import 'screen_tool_settings.dart';
import '../ocr/read_level.dart';
import '../ocr/text_prep.dart';
import '../export/strip_export.dart';
import '../inpainting/clean_level.dart';
import '../model/language.dart';
import '../plugins/engines.dart';
import '../plugins/settings_schema.dart' show SecretSetting;
import '../render/layout.dart';
import '../usage/usage_log.dart' show UsageSink;
import '../render/text_case.dart';
import '../render/upscale.dart';
import 'own_server_keys.dart';
import 'translation_profile.dart';
import 'request_template.dart';
import 'secret_store.dart' show pluginSecretKey;

/// What the pages are: each kind finds text its own way.
enum ContentKind {
  /// Comics, manga, webtoons: speech bubbles and captions.
  comics,

  /// Screenshots of sites, games and visual novels: lines of ordinary text.
  screens,
}

/// What "Translate" does with frames found but not read yet (no text). New
/// in this project.
enum EmptyFrames {
  /// Asks each time.
  ask,

  /// Reads them first.
  read,

  /// Translates the rest: they stay empty and are not sent.
  skip,
}

/// Named instructions for the network models, separate from manual chat exchange.
enum ModelPromptKind { ocr, translation }

/// User settings stored in `settings.json` (never secrets).
///
/// Defaults follow the original application (`app/ui/settings/settings_page.py`).
/// Unknown keys are kept in [extra] so that newer files survive a round trip
/// through an older build.
class AppSettings {
  AppSettings({
    this.detector = 'rtdetr_v2',
    this.contentKind = ContentKind.comics,
    this.screenDetector = 'ppocr_lines',
    this.ocr = 'default',
    this.translator = 'openrouter',
    this.inpainter = 'lama',
    this.textMask = comicTextDetectorId,
    this.colourLetters = true,
    this.useGpu = false,
    this.unloadBetweenSteps = false,
    this.idleUnloadMinutes,
    this.keepSentPictures = false,
    this.textPrep = 'fatality_comix',
    this.screenTextPrep = 'plain_x1_5',
    this.readLevel = ReadLevel.medium,
    this.screenReadLevel = ReadLevel.medium,
    this.indexVisionOcr = false,
    this.fixCyrillicLookalikes = false,
    this.splitGluedWords = false,
    this.checkLines = true,
    this.levelAuto = false,
    this.dictShowEnglish = true,
    this.textPrepSeconds = 60,
    this.emptyFrames = EmptyFrames.ask,
    this.inpaint = const InpaintConfig(),
    this.sourceLanguage = 'English',
    this.targetLanguage = 'Russian',
    this.extraContext = '',
    this.sendPageImage = false,
    this.rememberPages = 0,
    this.render = const RenderSettings(),
    this.upscale = const UpscaleSettings(),
    this.export = const ExportSettings(),
    this.exchange = const ExchangeSettings(),
    this.screenTool = const ScreenToolSettings(),
    this.modelsDir = '',
    this.theme = 'dark',
    this.uiLanguage = 'ru',
    Map<String, String>? shortcuts,
    Set<String>? hiddenPanels,
    Set<String>? lockedParts,
    Map<String, String>? gpuCpuModels,
    Map<String, int>? learnedMemoryMb,
    this.showLookInPanel = true,
    this.gridTileSize = 190,
    this.translateSelected = false,
    this.splitInside = 'auto',
    this.showNavigator = false,
    this.readerMode = '',
    this.settingsView = 'full',
    this.settingsLastView = 'full',
    this.phoneUi = 'phone',
    this.uiScale = 1.0,
    this.immersive = true,
    this.orientation = 'auto',
    this.guideSeen = true,
    this.languageAsked = true,
    this.appIcon = 'green',
    this.allowAccessibility = false,
    this.recentSources = const [],
    this.recentTargets = const [],
    this.fontFavorites = const [],
    this.fontSets = defaultFontSets,
    this.fontMatchSet = allFontsSet,
    this.lookParts,
    this.textPanelWidth,
    this.testMode = false,
    this.autoBugReport = true,
    this.projectAutosave = true,
    this.recoverySeconds = 60,
    List<String>? recentProjects,
    List<String>? pinnedProjects,
    Map<String, String>? readingPlaces,
    List<TranslationProfile>? translationProfiles,
    Map<String, Map<String, Object?>>? plugins,
    Map<String, String>? ownServerNames,
    this.ownServerProfile = '',
    this.ownServersByName = false,
    this.ownServerOcrProfile,
    Map<String, RequestTemplate>? requestTemplates,
    Map<ModelPromptKind, List<PromptPreset>>? modelPromptPresets,
    Map<String, OwnServerKeys>? ownServerKeys,
    Set<String>? approvedNetworkPlugins,
    Map<String, Object?>? extra,
  }) : shortcuts = shortcuts ?? {},
       hiddenPanels = hiddenPanels ?? {},
       lockedParts = lockedParts ?? {},
       gpuCpuModels = gpuCpuModels ?? {},
       learnedMemoryMb = learnedMemoryMb ?? {},
       recentProjects = recentProjects ?? [],
       pinnedProjects = pinnedProjects ?? [],
       readingPlaces = readingPlaces ?? {},
       translationProfiles = translationProfiles ?? [],
       plugins = plugins ?? {},
       ownServerNames = ownServerNames ?? {},
       requestTemplates = requestTemplates ?? {},
       modelPromptPresets = modelPromptPresets ?? {},
       ownServerKeys = ownServerKeys ?? {},
       approvedNetworkPlugins = approvedNetworkPlugins ?? {},
       extra = extra ?? {};

  /// 2: OpenRouter got a translator of its own (see [moveOwnServerToOpenRouter]).
  static const schemaVersion = 4;

  /// Selected plugin ids.
  String detector;

  /// What is being translated: comics (speech bubbles, [detector]) or
  /// screens — sites, games, visual novels (lines of ordinary text,
  /// [screenDetector]). New in this project.
  ContentKind contentKind;
  String screenDetector;

  /// The detector of the current [contentKind].
  String get activeDetector => contentKind == ContentKind.screens ? screenDetector : detector;
  String ocr;
  String translator;
  String inpainter;

  /// The `TextMasker` that finds the letters for the inpainting network, or
  /// '' for the original's mask alone. Together with [inpainter] it makes
  /// the cleaning level (see `clean_level.dart`). New in this project.
  String textMask;

  /// Whether coloured letters the [textMask] finds on plain background are
  /// followed over the drawing by their colour (`colour_letters.dart`).
  /// New in this project.
  bool colourLetters;

  bool useGpu;

  /// Each step loads its model alone: the models of the step before are
  /// unloaded first (the owner, 2026-12-07: for devices with little memory).
  /// Slower (models load again for every page), the least memory. Off by
  /// default.
  bool unloadBetweenSteps;

  /// Minutes unused after which the loaded models are released (the owner,
  /// 2026-12-08); 0: never; null: the device's default
  /// ([defaultIdleUnloadMinutes]: 3 on a phone, 10 on a computer).
  int? idleUnloadMinutes;

  /// The history of requests keeps the pictures sent to the models too (the
  /// owner's idea of 2026-12-09: which part of the picture went, when a
  /// translation is wrong). Off by default: they take disk space and show
  /// what was on the screen.
  bool keepSentPictures;

  /// The memory runs really took, per set of models (the owner's idea of
  /// 2026-12-09: the estimate learns from the runs): the key says which
  /// models were loaded and how, the value the peak in MB. Shown instead of
  /// the estimate when the same models are chosen again. The last
  /// [learnedMemoryKeep] sets.
  Map<String, int> learnedMemoryMb;

  static const learnedMemoryKeep = 12;

  /// Remembers [mb] for the models of [key], the newest last.
  void putLearnedMemory(String key, int mb) {
    learnedMemoryMb.remove(key);
    learnedMemoryMb[key] = mb;
    while (learnedMemoryMb.length > learnedMemoryKeep) {
      learnedMemoryMb.remove(learnedMemoryMb.keys.first);
    }
  }

  /// The choices of [idleUnloadMinutes] (0: never).
  static const idleUnloadChoices = [0, 1, 3, 5, 10, 30];

  /// [idleUnloadMinutes] or the device's default.
  int idleUnloadOn({required bool phone}) => idleUnloadMinutes ?? defaultIdleUnloadMinutes(phone: phone);

  static int defaultIdleUnloadMinutes({required bool phone}) => phone ? 3 : 10;

  /// Models that failed on this computer's graphics card: model file name
  /// → why. With the GPU on they open on the processor right away. Cleared
  /// by "Try again" in the settings.
  Map<String, String> gpuCpuModels;

  /// How small text is prepared for reading (`TextUpscaler` plugin ids):
  /// for comics and for screens. New in this project (step 2 of the plan:
  /// a neural network for comics, plain ×1.5 for sharp screen fonts).
  String textPrep;
  String screenTextPrep;

  /// The text preparation of the current [contentKind].
  String get activeTextPrep => contentKind == ContentKind.screens ? screenTextPrep : textPrep;

  /// The recognition level (see `read_level.dart`) for comics and for
  /// screens. New in this project.
  ReadLevel readLevel;
  ReadLevel screenReadLevel;

  /// Use the visual Index-Translate models for the two highest OCR levels.
  bool indexVisionOcr;

  /// The recognition level of the current [contentKind].
  ReadLevel get activeReadLevel => contentKind == ContentKind.screens ? screenReadLevel : readLevel;

  /// For Cyrillic source languages, replace Latin look-alike letters that OCR
  /// returns in Cyrillic text ("HET" → "НЕТ"). Off by default: Latin words in
  /// the comic (signs, "OK") would become Cyrillic too. New in this project.
  bool fixCyrillicLookalikes;

  /// After OCR, split English words the recognizer glued together
  /// ("REALLIFE" → "REAL LIFE", see `glued_words.dart`). Off by default: the
  /// button in the text panel does it on demand. New in this project.
  bool splitGluedWords;

  /// Before OCR, check the lines the heuristics split comic blocks into and
  /// let the PP-OCR line detector redo the wrong ones (see `line_check.dart`).
  /// New in this project.
  bool checkLines;

  /// The recognition level is picked by the device's memory: the highest of
  /// "Simple", "Medium" and "High" that fits (the app sets [readLevel] and
  /// [screenReadLevel] at start and when this is switched on).
  bool levelAuto;

  /// The cards of the offline dictionary show English explanations too
  /// (folded, open by themselves when a word has no Russian). New in this
  /// project.
  bool dictShowEnglish;

  /// Lines are checked on these pages: [checkLines] is on and the pages are
  /// comics (the line detector of "Sites and games" finds exact lines).
  bool get checksLines => checkLines && contentKind == ContentKind.comics;

  /// Time a neural text preparation may spend on one page (seconds; 0: no
  /// limit), see `readingNeuralBudgetMs`. New in this project.
  int textPrepSeconds;

  /// What the "Translate" step does with frames that have no text (the
  /// answer remembered in its question, or chosen in the settings).
  EmptyFrames emptyFrames;
  InpaintConfig inpaint;

  /// Default languages for new pages (canonical English names).
  String sourceLanguage;
  String targetLanguage;

  /// Extra context about the comic sent to LLM translators.
  String extraContext;

  /// Send the page image to translators that accept it (off by default,
  /// as in the original).
  bool sendPageImage;

  /// How many earlier translated pages of the same chapter go to the
  /// translator with each page ("one conversation per chapter", an idea of
  /// Koharu): names, terms and tone stay the same. 0 = off (the default:
  /// paid translators are charged for the longer request).
  int rememberPages;

  /// Text rendering (font, sizes, colours, outline...), defaults of the
  /// original.
  RenderSettings render;

  /// Letter case of the drawn translations (the original has one switch,
  /// "Render text in upper case"; see [TextCase]).
  TextCase get textCase => render.textCase;
  set textCase(TextCase value) => render = render.copyWith(textCase: value);

  /// Enlarging small pages before the translation is drawn, so the letters
  /// stay readable. New in this project.
  UpscaleSettings upscale;

  /// Saving results (GUI export and the automatic export after a batch run).
  ExportSettings export;

  /// The exchange with a chat AI by hand (new in this project).
  ExchangeSettings exchange;

  /// The Screen Translator (step 12).
  ScreenToolSettings screenTool;

  /// How the Screen Translator reads: its own settings once it has them
  /// ([settleScreenSettings]); before, the comics' as the screen used them.
  ScreenOcrSettings get screenOcr => screenTool.ocr ?? deriveScreenOcr();

  /// The screen's recognition as the screen worked before it had its own:
  /// the comics' engine, its model and connection, and the way the model
  /// read ("read and translate in one request", "translation only") when it
  /// was chosen. Not chosen, a model that sees pictures and has its model set
  /// reads from the picture with the translation only (the owner's wish of
  /// 2026-11-27); a reader on this computer reads and the translator
  /// translates.
  ScreenOcrSettings deriveScreenOcr() {
    final engine = ScreenOcrSettings.unfit.contains(ocr) ? 'default' : ocr;
    final values = <String, Map<String, Object?>>{
      for (final id in {...ScreenOcrSettings.modelReaders, engine})
        if (plugins[id] case final v?)
          id: {
            for (final e in v.entries)
              if (!ScreenOcrSettings.ownKeys.contains(e.key)) e.key: e.value,
          },
    };
    final own = plugins[engine] ?? const <String, Object?>{};
    final byModel = ScreenOcrSettings.modelReaders.contains(engine);
    final configured = byModel && '${own['model'] ?? ''}'.trim().isNotEmpty;
    return ScreenOcrSettings(
      engine: engine,
      profile: engine == ScreenOcrSettings.ownServerOcrId ? ownServerOcrProfile : null,
      values: values,
      fromImage: byModel && (own['together'] is bool ? own['together'] as bool : configured),
      onlyTranslation: own['only_translation'] is bool ? own['only_translation'] as bool : true,
    );
  }

  /// Once, for settings from before the screen had its own recognition (and
  /// on the first start): it gets [deriveScreenOcr], and its language of the
  /// text "as in the program" becomes that language. From then on the
  /// comics' recognition and language no longer change the screen's.
  void settleScreenSettings() {
    var tool = screenTool;
    if (tool.ocr == null) tool = tool.copyWith(ocr: deriveScreenOcr());
    if (tool.sourceLanguage.isEmpty) tool = tool.copyWith(sourceLanguage: sourceLanguage);
    screenTool = tool;
  }

  /// The screen reads through a connection of "Own server" that was deleted.
  bool get screenOcrConnectionMissing {
    final o = screenOcr;
    final profile = o.profile;
    return o.engine == ScreenOcrSettings.ownServerOcrId &&
        profile != null &&
        profile.isNotEmpty &&
        !ownServerNames.containsKey(profile);
  }

  /// Folder with downloaded models; empty = `models` in the data folder.
  String modelsDir;

  /// `dark`, `light` or `system`.
  String theme;
  String uiLanguage;

  /// Keyboard shortcuts changed by the user: action id → key combination
  /// (`Ctrl+Shift+S`; empty: no key). Actions not listed keep their
  /// default keys.
  Map<String, String> shortcuts;

  /// Editor panels folded away by the user (`pages`, `tools`, `text`).
  Set<String> hiddenPanels;

  /// Sections of the settings window under a lock: ready-made sets and
  /// templates leave them as they are (names of the app's `SettingsPart`).
  Set<String> lockedParts;

  /// The text panel shows the look of styled words (bold, colour, size...);
  /// off: plain text. Not in the original.
  bool showLookInPanel;

  /// Width of a page in the grid of all pages (logical pixels).
  int gridTileSize;

  /// "Translate all" translates only the picked pages when some are picked
  /// (the choice under its arrow).
  bool translateSelected;

  /// How "Find blocks inside" cuts a block (the choice under its arrow):
  /// `auto`, `columns` or `paragraphs` (an `InsideSplit` name).
  String splitInside;

  /// The mini view of the page (or the webtoon strip) is shown.
  bool showNavigator;

  /// How "Read" turns the pages: `pages` (left to right), `rtl` (right to
  /// left, as manga), `strip` (one long strip, as manhwa); empty: the strip
  /// for a webtoon project, pages for any other.
  String readerMode;

  /// How the settings open: `full` (over the whole window), `panel` (beside
  /// the page) or `last` (as the last time, [settingsLastView]).
  String settingsView;
  String settingsLastView;

  /// A phone held upright: `phone` (one panel at a time, two-row top bar)
  /// or `desktop` (the computer's layout made smaller to fit the width).
  String phoneUi;

  /// The whole interface larger or smaller ([uiScales]; 1: as designed), in
  /// every layout and position, dialogs and menus included. The page in the
  /// viewer keeps its own zoom.
  double uiScale;

  /// Android: the status and navigation bars hidden (full screen, as in
  /// games; on by default); a swipe from the edge shows them for a moment.
  bool immersive;

  /// Android: the screen turns with the phone (`auto`) or stays upright
  /// (`portrait`: the phone's layout) or on its side (`landscape`: the
  /// computer's layout).
  String orientation;

  static const orientations = ['auto', 'portrait', 'landscape'];

  /// The mini guide at the first start was seen (or "Don't show again"
  /// ticked). A new install starts without it ([SettingsStore.load] of no
  /// file); settings of before the guide count as seen.
  bool guideSeen;

  /// The program's language was asked at the first start (a new install
  /// asks it, English by default; settings of before took Russian then).
  bool languageAsked;

  /// The icon of the window and taskbar: [appIcons] — `green` (the program's
  /// own, the translator), `blue`/`navy` (the spare cats) or `custom` (the user's picture,
  /// [AppPaths.customIcon]).
  String appIcon;

  /// The sizes of the interface the settings offer ([uiScale]).
  static const uiScales = [0.6, 0.7, 0.8, 0.9, 1.0, 1.1, 1.25];

  static const appIcons = ['green', 'blue', 'navy', 'custom'];

  /// Other programs (the Narrator, voice access, automation tools) may read
  /// the window's buttons. Off by default: the Flutter engine can crash when
  /// such a program reads the window while it changes (2026-11-21, the mask
  /// crash; `windows/runner/flutter_window.cpp`).
  bool allowAccessibility;

  /// The source and target languages chosen last, newest first (the
  /// language menus show them on top). New in this project.
  List<String> recentSources;
  List<String> recentTargets;

  /// The fonts the user starred (font settings: families or files), first
  /// in the font lists and the "Favourites" filter of "All fonts…". New in
  /// this project (the owner's wish of 2026-12-05).
  List<String> fontFavorites;

  /// The sets of fonts "match the original's font" picks from ([FontSet]):
  /// the built-in ones until the user changes them. New in this project.
  List<FontSet> fontSets;

  /// The set the comics' "Suggest a font" and "Auto look" pick from
  /// ([allFontsSet]: every font but the effect ones).
  String fontMatchSet;

  /// [font] starred, or no more.
  void starFont(String font, bool starred) {
    final rest = fontFavorites.where((f) => f != font);
    fontFavorites = starred ? [...rest, font] : [...rest];
  }

  /// How many languages [recentSources] and [recentTargets] keep.
  static const recentLanguages = 3;

  /// Puts [source] and [target] (when given) first in the recent languages.
  /// "Auto" is always at the top of its menu and is not kept.
  void rememberLanguages({String? source, String? target}) {
    List<String> put(List<String> list, String name) =>
        [name, ...list.where((n) => n != name)].take(recentLanguages).toList();
    if (source != null && source != Languages.auto) recentSources = put(recentSources, source);
    if (target != null) recentTargets = put(recentTargets, target);
  }

  /// The parts ticked last in "Apply to others" (`LookPart` names); null:
  /// the usual ones.
  List<String>? lookParts;

  /// Width of the "Text" panel dragged by hand, in logical pixels; null:
  /// it follows the window.
  double? textPanelWidth;

  /// Save per-stage artifacts for every run (see docs/DIAGNOSTICS.md).
  bool testMode;

  /// An unexpected error builds a bug report by itself (kept on this
  /// computer only; on by default).
  bool autoBugReport;

  /// A project that has a file saves itself shortly after every change (on
  /// by default; the original's project auto-save is off by default).
  bool projectAutosave;

  /// How often work not saved in a project is copied for a crash
  /// ([recoveryChoices], seconds; the first copy comes a few seconds after
  /// the pages are opened anyway).
  int recoverySeconds;

  static const recoveryChoices = [15, 30, 60, 120, 300, 600];

  /// Recently opened or saved projects, most recent first.
  List<String> recentProjects;

  /// Projects pinned at the top of the projects page, in the order pinned.
  List<String> pinnedProjects;

  /// Where reading stopped in each project (its path: the page's id): the
  /// project opens there, «Читать» too (the owner, 2026-12-09). Kept here,
  /// not in the project, so reading does not make it unsaved; only the
  /// [recentProjects] keep theirs.
  Map<String, String> readingPlaces;

  /// Remembers page [pageId] of the project at [path] as where reading
  /// stopped.
  void putReadingPlace(String path, String pageId) {
    readingPlaces[path] = pageId;
    readingPlaces.removeWhere((k, _) => !recentProjects.contains(k));
  }

  /// Translation profiles (Settings → Profiles and templates): a translator
  /// and a reader under a name, switched in one go in the editor and on the
  /// screen.
  List<TranslationProfile> translationProfiles;

  static const maxRecentProjects = 12;

  /// Non-secret settings of each plugin: plugin id → key → value.
  Map<String, Map<String, Object?>> plugins;

  /// Plugins that send data off the device and that the user has approved.
  Set<String> approvedNetworkPlugins;

  Map<String, Object?> extra;

  /// Named connections have independent settings and API keys. The empty
  /// profile continues to use the original connection's storage keys.
  final Map<String, String> ownServerNames;
  String ownServerProfile;
  bool ownServersByName;

  /// Null keeps the independent OCR address used by older settings.
  String? ownServerOcrProfile;
  final Map<String, RequestTemplate> requestTemplates;
  final Map<ModelPromptKind, List<PromptPreset>> modelPromptPresets;
  final Map<String, OwnServerKeys> ownServerKeys;

  static const ownServerStoragePrefix = 'openai_compatible_';

  static String ownServerStorageId(String profile) =>
      profile.isEmpty ? 'openai_compatible' : '$ownServerStoragePrefix$profile';

  static String ownServerSecretKey(String storageId, String slot) =>
      pluginSecretKey(storageId, slot.isEmpty ? 'api_key' : 'api_key.$slot');

  OwnServerKeys keysForOwnServer(String storageId) => ownServerKeys[storageId] ?? OwnServerKeys();

  void setOwnServerKeys(String storageId, OwnServerKeys keys) {
    if (keys.isDefault) {
      ownServerKeys.remove(storageId);
    } else {
      ownServerKeys[storageId] = keys;
    }
  }

  String pluginStorageId(String id) => id == 'openai_compatible' && ownServerNames.containsKey(ownServerProfile)
      ? ownServerStorageId(ownServerProfile)
      : id;

  Map<String, Object?> pluginValues(String id) {
    final profile = ownServerOcrProfile;
    if (id == 'openai_compatible_ocr' && profile != null) {
      final connectionId = ownServerStorageId(profile);
      final connection = plugins[connectionId];
      final template = requestTemplateFor(connectionId);
      return {
        ...?plugins[id],
        'api_url': connection?['api_url'],
        'chat_path': template != null && template.chatPath.isNotEmpty ? template.chatPath : connection?['chat_path'],
        'models_path': template != null && template.modelsPath.isNotEmpty
            ? template.modelsPath
            : connection?['models_path'],
        if (template != null && template.http.isNotEmpty) RequestTemplate.httpSettingKey: jsonEncode(template.httpJson),
      };
    }
    if (id == 'openrouter_ocr') {
      final template = requestTemplateFor('openrouter');
      return {
        ...?plugins[id],
        if (template != null && template.http.isNotEmpty) RequestTemplate.httpSettingKey: jsonEncode(template.httpJson),
      };
    }
    return pluginValuesForStorage(pluginStorageId(id));
  }

  Map<String, Object?> pluginValuesForStorage(String storageId) {
    final values = plugins[storageId] ?? const <String, Object?>{};
    final template = requestTemplateFor(storageId);
    if (template == null) return values;
    return {
      ...values,
      ...template.overrides,
      RequestTemplate.keyStatusPathKey: template.keyStatusPath,
      RequestTemplate.keyStatusFieldsKey: jsonEncode(template.keyStatusFields),
      if (template.http.isNotEmpty) RequestTemplate.httpSettingKey: jsonEncode(template.httpJson),
    };
  }

  RequestTemplate? requestTemplateFor(String storageId) =>
      requestTemplates[plugins[storageId]?[RequestTemplate.selectionKey]];

  void removeRequestTemplate(String id) {
    requestTemplates.remove(id);
    plugins.updateAll(
      (_, values) =>
          values[RequestTemplate.selectionKey] == id ? ({...values}..remove(RequestTemplate.selectionKey)) : values,
    );
  }

  /// Where the API keys of OpenRouter are listed ([keysForOwnServer]): its
  /// translator and its OCR share them; the first one is the key kept
  /// before there could be several.
  static const openRouterKeysId = 'openrouter';

  /// [sink] counting each request of OpenRouter for the API key chosen now
  /// (the usage counter shows the spending of each key).
  UsageSink? countUsageTo(UsageSink? sink) {
    if (sink == null) return null;
    final key = keysForOwnServer(openRouterKeysId).activeId;
    return (usage) =>
        sink(usage.plugin == 'openrouter' || usage.plugin == 'openrouter_ocr' ? usage.withKey(key) : usage);
  }

  String? pluginSettingSecretKey(String id, SecretSetting field) {
    final profile = ownServerOcrProfile;
    final connection = switch (id) {
      'openai_compatible' => pluginStorageId(id),
      'openai_compatible_ocr' when profile != null => ownServerStorageId(profile),
      'openrouter' || 'openrouter_ocr' => openRouterKeysId,
      _ => null,
    };
    if (connection != null && field.key == 'api_key') {
      final slot = keysForOwnServer(connection).activeId;
      return slot == null ? null : ownServerSecretKey(connection, slot);
    }
    return field.storeKey(pluginStorageId(id));
  }

  /// The "Own server" translator's [values] point at OpenRouter: its address,
  /// or none (which meant OpenRouter before it had a translator of its own).
  static bool ownServerIsOpenRouter(Map<String, Object?> values) {
    final url = (values['api_url'] as String? ?? '').trim();
    return url.isEmpty || Uri.tryParse(url)?.host.toLowerCase() == 'openrouter.ai';
  }

  Map<String, Object?> toJson() => {
    ...extra,
    'schema_version': schemaVersion,
    'tools': {
      'detector': detector,
      'content': contentKind.name,
      'screen_detector': screenDetector,
      'ocr': ocr,
      'translator': translator,
      'inpainter': inpainter,
      'text_mask': textMask,
      'colour_letters': colourLetters,
      'use_gpu': useGpu,
      'unload_between_steps': unloadBetweenSteps,
      'idle_unload_min': ?idleUnloadMinutes,
      if (keepSentPictures) 'keep_sent_pictures': true,
      if (gpuCpuModels.isNotEmpty) 'gpu_cpu_models': gpuCpuModels,
      if (learnedMemoryMb.isNotEmpty) 'memory_learned': learnedMemoryMb,
      'text_prep': textPrep,
      'screen_text_prep': screenTextPrep,
      'read_level': readLevel.name,
      'screen_read_level': screenReadLevel.name,
      'index_vision_ocr': indexVisionOcr,
      'fix_cyrillic_lookalikes': fixCyrillicLookalikes,
      'split_glued_words': splitGluedWords,
      'check_lines': checkLines,
      'level_auto': levelAuto,
      'dict_show_english': dictShowEnglish,
      'text_prep_seconds': textPrepSeconds,
      'empty_frames': emptyFrames.name,
    },
    'inpaint': inpaint.toJson(),
    'languages': {'source': sourceLanguage, 'target': targetLanguage},
    'llm': {'extra_context': extraContext, 'send_page_image': sendPageImage, 'remember_pages': rememberPages},
    'render': render.toJson(),
    'upscale': upscale.toJson(),
    'export': export.toJson(),
    'exchange': exchange.toJson(),
    // As the screen works now: its recognition and language of the text are
    // written even before [settleScreenSettings] (a copy made through JSON
    // keeps them).
    'screen_tool': {
      ...screenTool.toJson(),
      'ocr': screenOcr.toJson(),
      if (screenTool.sourceLanguage.isEmpty) 'source_language': sourceLanguage,
    },
    'models': {'dir': modelsDir},
    'ui': {
      'theme': theme,
      'language': uiLanguage,
      if (shortcuts.isNotEmpty) 'shortcuts': shortcuts,
      if (hiddenPanels.isNotEmpty) 'hidden_panels': [...hiddenPanels],
      if (lockedParts.isNotEmpty) 'locked_parts': [...lockedParts],
      if (!showLookInPanel) 'show_look_in_panel': false,
      if (gridTileSize != 190) 'grid_tile_size': gridTileSize,
      if (translateSelected) 'translate_selected': true,
      if (splitInside != 'auto') 'split_inside': splitInside,
      if (showNavigator) 'show_navigator': true,
      if (readerMode.isNotEmpty) 'reader_mode': readerMode,
      if (settingsView != 'full') 'settings_view': settingsView,
      if (settingsLastView != 'full') 'settings_last_view': settingsLastView,
      if (phoneUi != 'phone') 'phone_ui': phoneUi,
      if (uiScale != 1.0) 'ui_scale': uiScale,
      if (!immersive) 'immersive': false,
      if (orientation != 'auto') 'orientation': orientation,
      if (!guideSeen) 'guide_seen': false,
      if (!languageAsked) 'language_asked': false,
      if (appIcon != 'green') 'app_icon': appIcon,
      if (allowAccessibility) 'accessibility': true,
      if (recentSources.isNotEmpty) 'recent_sources': [...recentSources],
      if (recentTargets.isNotEmpty) 'recent_targets': [...recentTargets],
      if (fontFavorites.isNotEmpty) 'font_favorites': [...fontFavorites],
      // Kept only once changed: new built-in sets reach those who kept theirs.
      if (!_sameSets(fontSets, defaultFontSets)) 'font_sets': [for (final s in fontSets) s.toJson()],
      if (fontMatchSet != allFontsSet) 'font_match_set': fontMatchSet,
      if (lookParts != null) 'look_parts': lookParts,
      if (textPanelWidth != null) 'text_panel_width': textPanelWidth,
    },
    'test_mode': testMode,
    'auto_bug_report': autoBugReport,
    'projects': {
      'autosave': projectAutosave,
      if (recoverySeconds != 60) 'recovery_seconds': recoverySeconds,
      'recent': recentProjects,
      if (pinnedProjects.isNotEmpty) 'pinned': pinnedProjects,
      if (readingPlaces.isNotEmpty) 'reading_places': readingPlaces,
    },
    if (translationProfiles.isNotEmpty) 'translation_profiles': [for (final p in translationProfiles) p.toJson()],
    'plugins': plugins,
    if (modelPromptPresets.isNotEmpty)
      'model_prompt_presets': {
        for (final entry in modelPromptPresets.entries)
          entry.key.name: [for (final preset in entry.value) preset.toJson()],
      },
    if (requestTemplates.isNotEmpty)
      'request_templates': {for (final entry in requestTemplates.entries) entry.key: entry.value.toJson()},
    if (ownServerKeys.isNotEmpty)
      'own_server_keys': {for (final entry in ownServerKeys.entries) entry.key: entry.value.toJson()},
    if (ownServerNames.isNotEmpty || ownServersByName || ownServerOcrProfile != null)
      'own_servers': {
        'active': ownServerProfile,
        'names': ownServerNames,
        'by_name': ownServersByName,
        if (ownServerOcrProfile != null) 'ocr_profile': ownServerOcrProfile,
      },
    'approved_network_plugins': approvedNetworkPlugins.toList()..sort(),
  };

  factory AppSettings.fromJson(Map<String, Object?> json) {
    Map<String, Object?> group(String key) => (json[key] as Map?)?.cast<String, Object?>() ?? const {};
    T pick<T>(Map<String, Object?> m, String key, T fallback) {
      final v = m[key];
      return v is T ? v : fallback;
    }

    final defaults = AppSettings();
    final tools = group('tools');
    final inpaint = group('inpaint');
    final languages = group('languages');
    final llm = group('llm');
    final ui = group('ui');
    final render = group('render');
    final upscale = group('upscale');
    final export = group('export');
    final exchange = group('exchange');
    final screenTool = group('screen_tool');
    final models = group('models');
    final projects = group('projects');
    final ownServers = group('own_servers');
    const known = {
      'schema_version',
      'tools',
      'inpaint',
      'languages',
      'llm',
      'render',
      'upscale',
      'export',
      'exchange',
      'screen_tool',
      'models',
      'ui',
      'test_mode',
      'auto_bug_report',
      'translation_profiles',
      'plugins', //
      'own_servers',
      'request_templates',
      'model_prompt_presets',
      'own_server_keys',
      'approved_network_plugins', 'projects',
    };
    // Before step 2.1 a switch turned the enlarging of small text off.
    final oldOff = tools['upscale_small_text'] == false;
    final strategyName = pick<String>(inpaint, 'strategy', defaults.inpaint.strategy.name);
    final settings = AppSettings(
      detector: pick(tools, 'detector', defaults.detector),
      contentKind: ContentKind.values.asNameMap()[tools['content']] ?? defaults.contentKind,
      screenDetector: pick(tools, 'screen_detector', defaults.screenDetector),
      ocr: pick(tools, 'ocr', defaults.ocr),
      translator: pick(tools, 'translator', defaults.translator),
      // Files from before the cleaning levels (no text_mask) left on the old
      // default AOT get the new default level.
      inpainter: tools.containsKey('text_mask') || tools['inpainter'] != 'aot'
          ? pick(tools, 'inpainter', defaults.inpainter)
          : defaults.inpainter,
      textMask: pick(tools, 'text_mask', defaults.textMask),
      colourLetters: pick(tools, 'colour_letters', defaults.colourLetters),
      useGpu: pick(tools, 'use_gpu', defaults.useGpu),
      unloadBetweenSteps: pick(tools, 'unload_between_steps', defaults.unloadBetweenSteps),
      keepSentPictures: tools['keep_sent_pictures'] == true,
      idleUnloadMinutes: switch (tools['idle_unload_min']) {
        final num n when AppSettings.idleUnloadChoices.contains(n.toInt()) => n.toInt(),
        _ => null,
      },
      gpuCpuModels: {
        for (final e in ((tools['gpu_cpu_models'] as Map?) ?? const {}).entries)
          if (e.key is String && e.value is String) e.key as String: e.value as String,
      },
      learnedMemoryMb: {
        for (final e in ((tools['memory_learned'] as Map?) ?? const {}).entries)
          if (e.key is String && e.value is num && (e.value as num) > 0) e.key as String: (e.value as num).toInt(),
      },
      textPrep: pick(tools, 'text_prep', oldOff ? textPrepOffId : defaults.textPrep),
      screenTextPrep: pick(tools, 'screen_text_prep', oldOff ? textPrepOffId : defaults.screenTextPrep),
      readLevel: ReadLevel.values.asNameMap()[tools['read_level']] ?? defaults.readLevel,
      screenReadLevel: ReadLevel.values.asNameMap()[tools['screen_read_level']] ?? defaults.screenReadLevel,
      indexVisionOcr: pick(tools, 'index_vision_ocr', defaults.indexVisionOcr),
      fixCyrillicLookalikes: pick(tools, 'fix_cyrillic_lookalikes', defaults.fixCyrillicLookalikes),
      splitGluedWords: pick(tools, 'split_glued_words', defaults.splitGluedWords),
      checkLines: pick(tools, 'check_lines', defaults.checkLines),
      levelAuto: pick(tools, 'level_auto', defaults.levelAuto),
      dictShowEnglish: pick(tools, 'dict_show_english', defaults.dictShowEnglish),
      textPrepSeconds: pick(tools, 'text_prep_seconds', defaults.textPrepSeconds),
      emptyFrames: EmptyFrames.values.asNameMap()[tools['empty_frames']] ?? defaults.emptyFrames,
      inpaint: InpaintConfig(
        strategy: HdStrategy.values.firstWhere((s) => s.name == strategyName, orElse: () => HdStrategy.resize),
        resizeLimit: pick<num>(inpaint, 'resize_limit', defaults.inpaint.resizeLimit).toInt(),
        cropMargin: pick<num>(inpaint, 'crop_margin', defaults.inpaint.cropMargin).toInt(),
        cropTriggerSize: pick<num>(inpaint, 'crop_trigger_size', defaults.inpaint.cropTriggerSize).toInt(),
      ),
      sourceLanguage: pick(languages, 'source', defaults.sourceLanguage),
      targetLanguage: pick(languages, 'target', defaults.targetLanguage),
      extraContext: pick(llm, 'extra_context', defaults.extraContext),
      sendPageImage: pick(llm, 'send_page_image', defaults.sendPageImage),
      rememberPages: pick(llm, 'remember_pages', defaults.rememberPages),
      render: RenderSettings.fromJson(render),
      upscale: UpscaleSettings.fromJson(upscale),
      export: ExportSettings.fromJson(export),
      exchange: ExchangeSettings.fromJson(exchange),
      screenTool: ScreenToolSettings.fromJson(screenTool),
      modelsDir: pick(models, 'dir', defaults.modelsDir),
      theme: pick(ui, 'theme', defaults.theme),
      uiLanguage: pick(ui, 'language', defaults.uiLanguage),
      shortcuts: {
        for (final e in ((ui['shortcuts'] as Map?) ?? const {}).entries)
          if (e.key is String && e.value is String) e.key as String: e.value as String,
      },
      hiddenPanels: {...?(ui['hidden_panels'] as List?)?.whereType<String>()},
      lockedParts: {...?(ui['locked_parts'] as List?)?.whereType<String>()},
      showLookInPanel: ui['show_look_in_panel'] != false,
      gridTileSize: ((ui['grid_tile_size'] as num?)?.toInt() ?? 190).clamp(100, 400),
      translateSelected: ui['translate_selected'] == true,
      splitInside: const {'columns', 'paragraphs'}.contains(ui['split_inside']) ? ui['split_inside'] as String : 'auto',
      showNavigator: ui['show_navigator'] == true,
      readerMode: const {'pages', 'rtl', 'strip'}.contains(ui['reader_mode']) ? ui['reader_mode'] as String : '',
      settingsView: const {'panel', 'last'}.contains(ui['settings_view']) ? ui['settings_view'] as String : 'full',
      settingsLastView: ui['settings_last_view'] == 'panel' ? 'panel' : 'full',
      phoneUi: ui['phone_ui'] == 'desktop' ? 'desktop' : 'phone',
      uiScale: switch (ui['ui_scale']) {
        final num v when AppSettings.uiScales.contains(v.toDouble()) => v.toDouble(),
        _ => 1.0,
      },
      immersive: ui['immersive'] != false,
      orientation: orientations.contains(ui['orientation']) ? ui['orientation'] as String : 'auto',
      guideSeen: ui['guide_seen'] != false,
      languageAsked: ui['language_asked'] != false,
      appIcon: appIcons.contains(ui['app_icon']) ? ui['app_icon'] as String : 'green',
      allowAccessibility: ui['accessibility'] == true,
      recentSources: [...?(ui['recent_sources'] as List?)?.whereType<String>()],
      recentTargets: [...?(ui['recent_targets'] as List?)?.whereType<String>()],
      fontFavorites: [...?(ui['font_favorites'] as List?)?.whereType<String>()],
      fontSets: ui['font_sets'] is List
          ? [for (final j in ui['font_sets'] as List) ?FontSet.fromJson(j)]
          : defaultFontSets,
      fontMatchSet: ui['font_match_set'] is String ? ui['font_match_set'] as String : allFontsSet,
      lookParts: ui['look_parts'] is List ? [...(ui['look_parts'] as List).whereType<String>()] : null,
      textPanelWidth: (ui['text_panel_width'] as num?)?.toDouble().clamp(200.0, 1200.0),
      testMode: pick(json, 'test_mode', defaults.testMode),
      autoBugReport: pick(json, 'auto_bug_report', defaults.autoBugReport),
      projectAutosave: pick(projects, 'autosave', defaults.projectAutosave),
      recoverySeconds: recoveryChoices.contains(projects['recovery_seconds'])
          ? projects['recovery_seconds'] as int
          : 60,
      recentProjects: [...?(projects['recent'] as List?)?.whereType<String>()],
      pinnedProjects: [...?(projects['pinned'] as List?)?.whereType<String>()],
      readingPlaces: {
        for (final MapEntry(:key, :value) in ((projects['reading_places'] as Map?) ?? const {}).entries)
          if (key is String && value is String) key: value,
      },
      translationProfiles: [
        for (final p in (json['translation_profiles'] as List?) ?? const []) ?TranslationProfile.fromJson(p),
      ],
      plugins: {
        for (final e in group('plugins').entries)
          if (e.value is Map) e.key: (e.value as Map).cast<String, Object?>(),
      },
      ownServerNames: {
        for (final e in (ownServers['names'] as Map? ?? const {}).entries)
          if (e.key is String && (e.key as String).isNotEmpty && e.value is String) e.key as String: e.value as String,
      },
      ownServerProfile: pick(ownServers, 'active', ''),
      ownServersByName: ownServers['by_name'] == true,
      ownServerOcrProfile: ownServers['ocr_profile'] is String ? ownServers['ocr_profile'] as String : null,
      modelPromptPresets: {
        if (json['model_prompt_presets'] case final Map all)
          for (final kind in ModelPromptKind.values)
            if (all[kind.name] case final List list) kind: [for (final item in list) ?PromptPreset.fromJson(item)],
      },
      requestTemplates: {
        if (json['request_templates'] case final Map templates)
          for (final entry in templates.entries)
            if (entry.key case final String id when id.isNotEmpty) id: ?RequestTemplate.fromJson(entry.value),
      },
      ownServerKeys: {
        if (json['own_server_keys'] case final Map keys)
          for (final entry in keys.entries)
            if (entry.key case final String id) id: ?OwnServerKeys.fromJson(entry.value),
      },
      approvedNetworkPlugins: {...?(json['approved_network_plugins'] as List?)?.whereType<String>()},
      extra: {
        for (final e in json.entries)
          if (!known.contains(e.key)) e.key: e.value,
      },
    );
    final version = (json['schema_version'] as num?) ?? 1;
    if (version < 2) settings.moveOwnServerToOpenRouter();
    // Once: the Screen Translator shows in screenshots (the owner's wish of
    // 2026-12-05). The old default "hidden" was saved by everyone; a choice
    // made after this update stays.
    if (version < 4) settings.screenTool = settings.screenTool.copyWith(showInShots: true);
    settings.settleScreenSettings();
    return settings;
  }

  /// Once, for settings from before OpenRouter had a translator of its own:
  /// the "Own server" translator pointed at OpenRouter (or at nothing, which
  /// meant it) moves there with its model and the rest. The key moves in the
  /// secure storage at start (`AppServices.init`).
  void moveOwnServerToOpenRouter() {
    final own = plugins['openai_compatible'];
    if (!ownServerIsOpenRouter(own ?? const {})) return;
    if (own != null) {
      plugins['openrouter'] = {
        for (final e in own.entries)
          if (e.key != 'api_url' && e.key != 'token_limit_param') e.key: e.value,
        ...?plugins['openrouter'],
      };
    }
    if (translator == 'openai_compatible') translator = 'openrouter';
    if (approvedNetworkPlugins.contains('openai_compatible@openrouter.ai')) {
      approvedNetworkPlugins.add('openrouter@openrouter.ai');
    }
  }
}

/// How results are saved. As in the original, a batch run can also save the
/// recognized text, the translations and the cleaned pages automatically, to
/// `comic_translate_<timestamp>` next to the input ([rawText],
/// [translatedText], [cleanedImage]). The other fields keep the last
/// choices of the Export window, when it is told to [remember] them.
class ExportSettings {
  const ExportSettings({
    this.imageFormat = 'source',
    this.rawText = false,
    this.translatedText = false,
    this.cleanedImage = false,
    this.container = ExportContainer.folder,
    this.withTranslated = true,
    this.withCleaned = false,
    this.withRawText = false,
    this.withTranslatedText = false,
    this.byChapter = true,
    this.strip = StripExport.pages,
    this.sliceHeight = 1280,
    this.namesByTemplate = false,
    this.namePrefix = '',
    this.nameStart = '001',
    this.remember = false,
  });

  static const formats = ['source', 'png', 'jpg', 'webp', 'psd'];

  /// `source` (same as the input page), `png`, `jpg`, `webp` or `psd`
  /// (layered Photoshop files, made by the app: see [ExportOptions.imageFormat]).
  final String imageFormat;
  final bool rawText;
  final bool translatedText;
  final bool cleanedImage;

  final ExportContainer container;
  final bool withTranslated;
  final bool withCleaned;
  final bool withRawText;
  final bool withTranslatedText;

  /// One file per chapter (source archive) when there are several.
  final bool byChapter;

  /// Webtoons: pages as they are, one picture, or cut again into parts of
  /// about [sliceHeight] rows.
  final StripExport strip;
  final int sliceHeight;

  /// File names "text + number" instead of the page names ([NameTemplate]).
  final bool namesByTemplate;
  final String namePrefix;
  final String nameStart;

  /// The Export window opens with these choices; off: with the defaults
  /// (new, 2026-11-05).
  final bool remember;

  /// What the Export window opens with: these choices when [remember] is
  /// on, else the defaults (the automatic export keeps its own).
  ExportSettings get forWindow =>
      remember ? this : ExportSettings(rawText: rawText, translatedText: translatedText, cleanedImage: cleanedImage);

  bool get anyAutomatic => rawText || translatedText || cleanedImage;

  /// The Export window's choices.
  ExportOptions get options => ExportOptions(
    container: container,
    imageFormat: imageFormat,
    translated: withTranslated,
    cleaned: withCleaned,
    recognizedText: withRawText,
    translatedText: withTranslatedText,
    byChapter: byChapter,
    strip: strip,
    sliceHeight: sliceHeight,
    names: namesByTemplate ? NameTemplate(namePrefix, nameStart) : null,
  );

  ExportSettings copyWith({
    String? imageFormat,
    bool? rawText,
    bool? translatedText,
    bool? cleanedImage,
    ExportContainer? container,
    bool? withTranslated,
    bool? withCleaned,
    bool? withRawText,
    bool? withTranslatedText,
    bool? byChapter,
    StripExport? strip,
    int? sliceHeight,
    bool? namesByTemplate,
    String? namePrefix,
    String? nameStart,
    bool? remember,
  }) => ExportSettings(
    imageFormat: imageFormat ?? this.imageFormat,
    rawText: rawText ?? this.rawText,
    translatedText: translatedText ?? this.translatedText,
    cleanedImage: cleanedImage ?? this.cleanedImage,
    container: container ?? this.container,
    withTranslated: withTranslated ?? this.withTranslated,
    withCleaned: withCleaned ?? this.withCleaned,
    withRawText: withRawText ?? this.withRawText,
    withTranslatedText: withTranslatedText ?? this.withTranslatedText,
    byChapter: byChapter ?? this.byChapter,
    strip: strip ?? this.strip,
    sliceHeight: sliceHeight ?? this.sliceHeight,
    namesByTemplate: namesByTemplate ?? this.namesByTemplate,
    namePrefix: namePrefix ?? this.namePrefix,
    nameStart: nameStart ?? this.nameStart,
    remember: remember ?? this.remember,
  );

  Map<String, Object?> toJson() => {
    'image_format': imageFormat,
    'raw_text': rawText,
    'translated_text': translatedText,
    'cleaned_image': cleanedImage,
    'container': container.name,
    'with_translated': withTranslated,
    'with_cleaned': withCleaned,
    'with_raw_text': withRawText,
    'with_translated_text': withTranslatedText,
    'by_chapter': byChapter,
    'strip': strip.name,
    'slice_height': sliceHeight,
    'names_by_template': namesByTemplate,
    'name_prefix': namePrefix,
    'name_start': nameStart,
    'remember': remember,
  };

  factory ExportSettings.fromJson(Map<String, Object?> json) {
    const d = ExportSettings();
    bool flag(String key, bool fallback) => json[key] is bool ? json[key] as bool : fallback;
    final format = json['image_format'];
    return ExportSettings(
      imageFormat: format is String && formats.contains(format) ? format : d.imageFormat,
      rawText: flag('raw_text', d.rawText),
      translatedText: flag('translated_text', d.translatedText),
      cleanedImage: flag('cleaned_image', d.cleanedImage),
      container: ExportContainer.parse(json['container'] as String?),
      withTranslated: flag('with_translated', d.withTranslated),
      withCleaned: flag('with_cleaned', d.withCleaned),
      withRawText: flag('with_raw_text', d.withRawText),
      withTranslatedText: flag('with_translated_text', d.withTranslatedText),
      byChapter: flag('by_chapter', d.byChapter),
      strip: StripExport.parse(json['strip'] as String?),
      sliceHeight: (json['slice_height'] as num?)?.toInt().clamp(minSliceHeight, maxSliceHeight) ?? d.sliceHeight,
      namesByTemplate: flag('names_by_template', d.namesByTemplate),
      namePrefix: json['name_prefix'] is String ? json['name_prefix'] as String : d.namePrefix,
      nameStart: json['name_start'] is String && NameTemplate.validStart(json['name_start'] as String)
          ? json['name_start'] as String
          : d.nameStart,
      remember: flag('remember', d.remember),
    );
  }
}

bool _sameSets(List<FontSet> a, List<FontSet> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
