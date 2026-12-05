/// Whether the Screen Translator is on (the ball at the screen's edge, beside
/// the program window) and how it starts: from the main window's button or
/// `comic_translate.exe --screen`. Before starting, the models of the
/// screen are offered for download and a translator over the network is
/// asked about, as for pages.
library;

import 'dart:async';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart' show opusMtBigModels, resolveOfflineLevel;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_info.dart';
import '../l10n/app_localizations.dart';
import '../state/app_state.dart';
import '../state/batch.dart';
import '../state/worker_pool.dart';
import '../ui/shell_full/batch_dialogs.dart';
import 'screen_controller.dart' show ScreenOcrLabel;
import 'screen_native.dart';
import 'screen_pipeline.dart';
import 'screen_session.dart' show ScreenPackFailed;

/// Started with `--screen`: the Screen Translator at once.
final screenOnStartProvider = Provider<bool>((ref) => false);

/// The native half (a fake in tests).
final screenNativeProvider = Provider<ScreenNative>((ref) => ChannelScreenNative());

/// Asks before the screen's translator sends text off the device.
final _approveProvider = Provider<Future<({bool approved, String? key})> Function(BatchUi ui, AppSettings settings)>(
  (ref) => (ui, settings) async {
    final registry = ref.read(servicesProvider).registry;
    if (readingPlan(registry, settings)?.together == true) return (approved: true, key: null);
    String? key;
    final approved = await approvePluginNetwork(
      ref,
      ui,
      settings.translator,
      sendsImage: false,
      connection: settings,
      onAllowed: (value) => key = value,
    );
    return (approved: approved, key: key);
  },
);

final _approveOcrProvider = Provider<Future<bool> Function(BatchUi ui, AppSettings settings)>(
  (ref) => (ui, settings) async {
    final id = settings.ocr;
    return await checkPluginKey(ref, ui, id, connection: settings) &&
        await approvePluginNetwork(ref, ui, id, sendsImage: true, connection: settings);
  },
);

/// Whether the screen's translator may send text now: it sends nothing, or
/// its address was allowed "always", or for this session of the screen
/// (asked again only from the program).
final screenApprovedProvider = Provider<Future<bool> Function()>(
  (ref) => () async {
    final key = await _screenTranslatorApproval(ref);
    return key == null ||
        ref.read(settingsProvider).approvedNetworkPlugins.contains(key) ||
        ref.read(screenTranslatorApprovalProvider).contains(key);
  },
);

/// The key under which the screen's translator is allowed to send text (null:
/// it sends nothing, or the model translates).
Future<String?> _screenTranslatorApproval(Ref ref) async {
  final services = ref.read(servicesProvider);
  final settings = screenSettings(ref.read(settingsProvider));
  if (readingPlan(services.registry, settings)?.together == true) return null;
  final id = settings.translator;
  if (!services.registry.contains(id)) return null;
  final info = services.registry.info(id);
  return info.endpointFor(await services.pluginConfig(id, settings))?.approvalKey(info.id);
}

/// Reading and translating for the Screen Translator.
final screenPipelineProvider = Provider<ScreenPipeline>((ref) {
  final pipeline = ScreenPipeline(ref);
  ref.onDispose(pipeline.dispose);
  return pipeline;
});

/// What the main screen is asked to do for the Screen Translator (from the
/// settings or its menu): start it, or open its settings (at their main
/// part, "Recognition" or "History"). A new value each time.
enum ScreenRequest { start, settings, recognition, history }

final screenRequestProvider = NotifierProvider<ScreenRequestNotifier, (ScreenRequest, int)?>(ScreenRequestNotifier.new);

class ScreenRequestNotifier extends Notifier<(ScreenRequest, int)?> {
  var _n = 0;

  @override
  (ScreenRequest, int)? build() => null;

  void ask(ScreenRequest request) => state = (request, ++_n);
}

/// The keys of the Screen Translator that Windows refused (another program
/// has them): the settings say so.
final screenKeysRefusedProvider = NotifierProvider<ScreenKeysRefused, List<ScreenKeyAction>>(ScreenKeysRefused.new);

class ScreenKeysRefused extends Notifier<List<ScreenKeyAction>> {
  @override
  List<ScreenKeyAction> build() => const [];

  void set(List<ScreenKeyAction> keys) => state = keys;
}

/// The name of connection [profile] of "Own server" (the empty one: the
/// first): the one given to it, else its server's address, with its model.
String ownServerConnectionName(AppSettings settings, String profile, AppLocalizations l) {
  final values = settings.plugins[AppSettings.ownServerStorageId(profile)] ?? const <String, Object?>{};
  final name = ownServerConnectionTitle(settings, profile, l);
  final model = '${values['model'] ?? ''}'.trim();
  return model.isEmpty || model == name ? name : '$name · $model';
}

/// The name of connection [profile] of "Own server" alone: the one given to
/// it, else its server's address.
String ownServerConnectionTitle(AppSettings settings, String profile, AppLocalizations l) {
  final values = settings.plugins[AppSettings.ownServerStorageId(profile)] ?? const <String, Object?>{};
  final url = '${values['api_url'] ?? ''}'.trim();
  final host = Uri.tryParse(url)?.host ?? '';
  return settings.ownServerNames[profile] ?? (host.isNotEmpty ? host : l.ownServerOriginal);
}

/// The short name of OCR [id] in the screen's menu ("PP-OCR", "Own server");
/// [name] for the others. "Default" tells its scheme: it reads Japanese with
/// manga-ocr but free paragraphs and large blocks with PP-OCR, and with
/// "Auto" it picks by the script of each block (what each block got is in
/// the details of the last reading).
String screenOcrName(String id, String sourceLanguage, AppLocalizations l, String Function(String id) name) =>
    switch (id) {
      'default' => switch (sourceLanguage) {
        'Japanese' => l.screenOcrDefaultJapanese,
        Languages.auto => l.screenOcrDefaultAuto,
        _ => 'PP-OCR',
      },
      'ppocr' => 'PP-OCR',
      'manga_ocr' => 'manga-ocr',
      'windows_ocr' => 'Windows OCR',
      ScreenOcrSettings.openRouterOcrId => 'OpenRouter',
      ScreenOcrSettings.ownServerOcrId => l.screenOcrOwnServer,
      _ => name(id),
    };

/// The recognition level of [s] as the screen tells it: empty when it is not
/// of this OCR or "Simple"; with another language than English it changes
/// nothing (the second readers read English only) and says so.
String screenLevelLabel(AppSettings s, AppLocalizations l) {
  if (!leveledOcrIds.contains(s.ocr)) return '';
  final level = s.activeReadLevel;
  final name = switch (level) {
    ReadLevel.simple => '',
    ReadLevel.medium => l.readLevelMedium,
    ReadLevel.high => l.readLevelHigh,
    ReadLevel.ultra => l.readLevelUltra,
  };
  if (name.isEmpty) return '';
  return s.sourceLanguage == 'English' ? name : l.screenLevelEnglishOnly(name);
}

/// The translator of [s] (the screen's) as the user knows it, with its level
/// or model: "Offline · High (Index-Translate-9B) · quicker". [option]: the
/// label of a value of a plugin's setting.
String screenTranslatorLabel(
  AppSettings s,
  PluginRegistry registry,
  AppLocalizations l,
  String Function(String id) name, {
  String Function(String id, String key, String value)? option,
}) {
  final id = s.translator;
  if (!registry.contains(id)) return id;
  final info = registry.info(id);
  final config = PluginConfig.resolve(info.settings, s.pluginValues(id));
  final title = id == 'openai_compatible'
      ? '${name(id)}: ${ownServerConnectionName(s, s.ownServerProfile, l)}'
      : name(id);
  if (id == 'opus_mt') {
    final chosen = config.value<String>('level');
    final level = resolveOfflineLevel(chosen);
    String label(String v) => option?.call(id, 'level', v) ?? v;
    final shown = chosen == 'auto' ? l.screenOfflineAuto(label(level)) : label(level);
    return [title, shown, if (level == 'low' && config.value<bool>('quick')) l.screenOfflineQuick].join(' · ');
  }
  return title;
}

/// Why the screen's translator cannot translate its language now (the
/// offline translator at "Low" knows English and Russian only), with what
/// to do; null when it can or the language is told by the text ("Auto").
String? screenPairProblem(AppSettings settings, PluginRegistry registry, AppLocalizations l) {
  final s = screenSettings(settings);
  if (s.translator != 'opus_mt' || !registry.contains('opus_mt') || s.sourceLanguage == Languages.auto) return null;
  if (readingPlan(registry, s)?.together == true) return null;
  final config = PluginConfig.resolve(registry.info('opus_mt').settings, s.pluginValues('opus_mt'));
  if (resolveOfflineLevel(config.value<String>('level')) != 'low') return null;
  final pair = opusMtBigModels[s.sourceLanguage];
  if (pair != null && pair.$2 == s.targetLanguage) return null;
  return l.screenOfflinePairProblem(
    Languages.byName(s.sourceLanguage)?.nativeLabel ?? s.sourceLanguage,
    Languages.byName(s.targetLanguage)?.nativeLabel ?? s.targetLanguage,
  );
}

/// What reads the screen as its menu tells it: the profile, the engine, its
/// model and connection, whether the model translates too, its limit of
/// pictures, the level, how text is found, the translator, and what keeps it
/// from reading. Of the settings the screen works with now ("as in the
/// editor": the editor's).
ScreenOcrLabel screenOcrLabel(
  AppSettings settings,
  PluginRegistry registry,
  AppLocalizations l,
  String Function(String id) name, {
  String Function(String id, String key, String value)? option,
  ({String name, bool images})? Function(Map<String, Object?> values)? recipe,
}) {
  final editor = settings.screenTool.profile == ScreenProfile.editor;
  final screen = screenSettings(settings);
  final engine = screen.ocr;
  final byModel = ScreenOcrSettings.modelReaders.contains(engine);
  var connection = '';
  String? problem;
  if (engine == ScreenOcrSettings.ownServerOcrId) {
    if (!editor && settings.screenOcrConnectionMissing) {
      problem = l.screenOcrConnectionMissing;
    } else if (screen.ownServerOcrProfile case final profile?) {
      connection = ownServerConnectionTitle(settings, profile, l);
    } else {
      connection = Uri.tryParse('${screen.pluginValues(engine)['api_url'] ?? ''}'.trim())?.host ?? '';
    }
  }
  final known = registry.contains(engine);
  final values = screen.pluginValues(engine);
  final model = byModel ? '${values['model'] ?? ''}'.trim() : '';
  if (!known) {
    problem ??= l.screenOcrUnknown;
  } else if (byModel && model.isEmpty) {
    problem ??= l.screenOcrNoModel;
  }
  // A chat site reads from pictures: a recipe that takes none is told before
  // a picture is taken, not after (the owner's wish).
  if (engine == ScreenOcrSettings.webChatOcrId) {
    if (recipe?.call(values) case (:final name, images: false)) problem ??= l.screenOcrRecipeNoPictures(name);
  }
  final info = known ? registry.info(engine) : null;
  final maxPictures = info?.field('max_pictures') == null
      ? null
      : PluginConfig.resolve(info!.settings, values).value<int>('max_pictures');
  final together = known && (readingPlan(registry, screen)?.together ?? false);
  final whole = known && registry.readsWholePage(engine);
  String nameOf(String id) => registry.contains(id) ? name(id) : id;
  return ScreenOcrLabel(
    screenOcrName(engine, screen.sourceLanguage, l, name),
    model: model,
    connection: connection,
    // Its mode switch works (a model by key, a chat site).
    byModel: ScreenOcrSettings.togetherReaders.contains(engine) && known,
    together: together,
    maxPictures: maxPictures,
    problem: problem ?? (together ? null : screenPairProblem(settings, registry, l)),
    editorProfile: editor,
    detector: nameOf(screen.activeDetector),
    level: whole ? '' : screenLevelLabel(screen, l),
    textPrep: whole ? '' : nameOf(screen.activeTextPrep),
    source: screen.sourceLanguage == Languages.auto
        ? l.screenSourceAuto
        : Languages.byName(screen.sourceLanguage)?.nativeLabel ?? screen.sourceLanguage,
    translator: together ? '' : screenTranslatorLabel(screen, registry, l, name, option: option),
  );
}

/// Where the screen sends pictures now: its reading engine, connection and
/// address (the editor's, "as in the editor"). A change is asked about
/// before a picture goes.
String screenOcrKey(AppSettings settings) {
  final s = screenSettings(settings);
  return '${s.ocr}|${s.ownServerOcrProfile}|${s.pluginValues(s.ocr)['api_url'] ?? ''}';
}

/// Where the screen sends text now: its translator, connection and address.
String screenTranslatorKey(AppSettings settings) {
  final s = screenSettings(settings);
  return '${s.translator}|${s.ownServerProfile}|${s.pluginValues(s.translator)['api_url'] ?? ''}';
}

/// [e] as the frame and the menu tell it, in the program's language: what
/// failed (reading or translating) and why, with what to do when the
/// screen knows.
/// The recipe's name when [message] is the chat site's refusal of pictures
/// (`WebChatRunner`: "NAME takes no pictures: …"), else null.
String? webRecipeNoPictures(String message) {
  final m = RegExp(r'^(?:\w+: )?(.+?) takes no pictures').firstMatch(message);
  return m?.group(1);
}

String screenErrorText(AppLocalizations l, Object e) {
  final cause = screenErrorCause(e);
  final why = switch (cause) {
    ScreenOfflinePairUnsupported(:final source, :final target) => l.screenOfflinePairProblem(
      Languages.byName(source)?.nativeLabel ?? source,
      Languages.byName(target)?.nativeLabel ?? target,
    ),
    ScreenNotApproved(:final host, :final images) =>
      images ? l.screenNotApprovedImages(host) : l.screenNotApprovedText(host),
    ScreenConnectionMissing() => l.screenOcrMissingTitle,
    TranslationException(:final message) when webRecipeNoPictures(message) != null => l.screenRecipeNoPictures(
      webRecipeNoPictures(message)!,
    ),
    _ => '$cause',
  };
  if (e is ScreenPackFailed) return l.screenPackFailed(e.frames, screenErrorText(l, e.cause));
  return switch (e) {
    ScreenStageException(stage: ScreenStage.read) when cause is! ScreenNotApproved => l.screenErrorRead(why),
    ScreenStageException(stage: ScreenStage.translate) when cause is! ScreenOfflinePairUnsupported =>
      l.screenErrorTranslate(why),
    _ => why,
  };
}

/// What the last reading used and gave, for the details (no text): the
/// profile, how text was found, the OCR of the blocks, the language told to
/// the translator and its model, the counts and the time.
String screenDetailsText(AppLocalizations l, ScreenReadingDetails d, String Function(String id) name) {
  String language(String n) => n == Languages.auto ? l.screenSourceAuto : Languages.byName(n)?.nativeLabel ?? n;
  final engines = d.engines.isEmpty
      ? name(d.ocr)
      : [for (final e in d.engines.entries) '${e.key} ×${e.value}'].join(', ');
  return [
    d.editorProfile ? l.screenProfileEditor : l.screenProfileOwn,
    if (!d.together) l.screenDetailsFind(name(d.detector), d.textPrep.isEmpty ? '—' : name(d.textPrep)),
    l.screenDetailsOcr(engines, d.level),
    if (d.checkLines) l.screenDetailsCheckLines,
    l.screenDetailsLanguages(language(d.source), d.translatedFrom.isEmpty ? '—' : language(d.translatedFrom)),
    l.screenDetailsTranslator([name(d.translator), if (d.translatorModel.isNotEmpty) d.translatorModel].join(' · ')),
    l.screenDetailsCounts(d.found, d.read, d.translated, d.remembered, d.ms),
  ].join('\n');
}

/// [o] reading with [engine] now. The first time the screen uses it, its
/// settings (the model chosen) start as the comics' and "Own server" reads
/// through the comics' connection; from then on they are the screen's own.
/// A model that sees pictures chosen after a reader on this computer reads
/// from the picture (the way the screen is set up for such a model).
ScreenOcrSettings screenOcrWithEngine(AppSettings s, ScreenOcrSettings o, String engine) {
  if (engine == o.engine) return o;
  var values = o.values;
  final comics = s.plugins[engine];
  if (!values.containsKey(engine) && comics != null) {
    values = {
      ...values,
      engine: {
        for (final e in comics.entries)
          if (!ScreenOcrSettings.ownKeys.contains(e.key)) e.key: e.value,
      },
    };
  }
  final own = engine == ScreenOcrSettings.ownServerOcrId;
  final address = '${values[engine]?['api_url'] ?? ''}'.trim().isNotEmpty;
  final model = ScreenOcrSettings.togetherReaders.contains(engine);
  return ScreenOcrSettings(
    engine: engine,
    profile: own && o.profile == null && !address ? (s.ownServerOcrProfile ?? '') : o.profile,
    values: values,
    fromImage: model && (o.canTogether ? o.fromImage : true),
    onlyTranslation: o.onlyTranslation,
  );
}

/// The recognition of the screen was changed in the settings while it works:
/// one that sends pictures off the device is asked about (as at the start).
/// Returns whether it may be used.
Future<bool> approveScreenOcr(BuildContext context, WidgetRef ref) async {
  final services = ref.read(servicesProvider);
  final settings = screenSettings(ref.read(settingsProvider));
  if (!services.registry.contains(settings.ocr)) return true;
  final info = services.registry.info(settings.ocr);
  final PluginEndpoint? endpoint;
  try {
    endpoint = info.endpointFor(await services.pluginConfig(info.id, settings));
  } catch (_) {
    return true; // Told when it reads.
  }
  final approval = endpoint?.approvalKey(info.id);
  if (approval == null ||
      settings.approvedNetworkPlugins.contains(approval) ||
      ref.read(screenOcrApprovalProvider).contains(approval)) {
    return true;
  }
  if (!context.mounted) return false;
  final ok = await ref.read(_approveOcrProvider)(DialogBatchUi(context), settings);
  if (ok) ref.read(screenOcrApprovalProvider).add(approval);
  return ok;
}

final screenModeProvider = NotifierProvider<ScreenModeNotifier, bool>(ScreenModeNotifier.new);

class ScreenModeNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool on) => state = on;
}

/// The translator of the screen was changed while it works (in its settings,
/// or the editor's followed "as in the editor"): one that sends text off the
/// device is asked about (as at the start); allowed once, for this session.
Future<bool> approveScreenTranslator(BuildContext context, WidgetRef ref) async {
  final settings = screenSettings(ref.read(settingsProvider));
  if (await ref.read(screenApprovedProvider)()) return true;
  if (!context.mounted) return false;
  final (approved: ok, :key) = await ref.read(_approveProvider)(DialogBatchUi(context), settings);
  if (!context.mounted) return false;
  if (ok && key != null) ref.read(screenTranslatorApprovalProvider).add(key);
  return ok;
}

/// Checks the models and the translator of the screen, then turns the
/// Screen Translator on. Returns whether it did.
Future<bool> enterScreenMode(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (!Platform.isWindows && !Platform.isAndroid) {
    messenger?.showSnackBar(SnackBar(content: Text(l.screenOnlyWindows)));
    return false;
  }
  // Android: windows over other apps are allowed in the system's settings
  // (once); the notification of the running Translator is asked for.
  if (Platform.isAndroid && !await _androidOverlaysAllowed(context)) return false;
  if (!context.mounted) return false;
  final services = ref.read(servicesProvider);
  final ui = DialogBatchUi(context);
  // The offline translator at "Low" for Japanese and the like: said now,
  // with what to do (nothing is downloaded for a pair it cannot translate).
  final pair = screenPairProblem(ref.read(settingsProvider), services.registry, l);
  if (pair != null) {
    messenger?.showSnackBar(SnackBar(content: Text(pair), showCloseIcon: true, duration: const Duration(seconds: 12)));
    return false;
  }
  try {
    final settings = screenSettings(ref.read(settingsProvider));
    final missing = await screenMissingModels(services.registry, services.models, settings);
    final ocr = services.registry.info(settings.ocr);
    final endpoint = ocr.endpointFor(await services.pluginConfig(ocr.id, settings));
    final approval = endpoint?.approvalKey(ocr.id);
    final needsOcrApproval = approval != null && !settings.approvedNetworkPlugins.contains(approval);
    // Something to ask: the program window comes forward (with `--screen` it
    // starts on the taskbar).
    if (missing.isNotEmpty || needsOcrApproval || !await ref.read(screenApprovedProvider)()) {
      await ref.read(screenNativeProvider).showProgram(true);
    }
    if (missing.isNotEmpty) {
      if (!context.mounted || !await ui.confirmDownload(missing) || !context.mounted) return false;
      final progress = ValueNotifier<double>(0);
      final cancel = CancelToken();
      unawaited(
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (c) => AlertDialog(
            title: Text(l.screenTool),
            content: ValueListenableBuilder<double>(
              valueListenable: progress,
              builder: (_, v, _) => LinearProgressIndicator(value: v),
            ),
            actions: [TextButton(onPressed: cancel.cancel, child: Text(MaterialLocalizations.of(c).cancelButtonLabel))],
          ),
        ),
      );
      final total = missing.fold<int>(0, (a, m) => a + m.files.fold(0, (b, f) => b + f.size));
      var before = 0;
      try {
        for (final spec in missing) {
          await services.models.download(
            spec,
            cancel: cancel,
            onProgress: (d) => progress.value = (before + d.received) / total,
          );
          before += spec.files.fold(0, (b, f) => b + f.size);
        }
      } finally {
        if (context.mounted) Navigator.of(context).pop();
      }
    }
    if (!context.mounted) return false;
    if (endpoint != null && !await ref.read(_approveOcrProvider)(ui, settings)) return false;
    final (approved: translatorApproved, key: translatorKey) = await ref.read(_approveProvider)(ui, settings);
    if (!translatorApproved || !context.mounted) return false;
    ref.read(screenOcrApprovalProvider)
      ..clear()
      ..addAll([?approval]);
    ref.read(screenTranslatorApprovalProvider)
      ..clear()
      ..addAll([?translatorKey]);
  } on CancelledException {
    return false;
  } catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text(l.screenStartFailed('$e')), showCloseIcon: true));
    return false;
  }
  if (Platform.isAndroid) {
    // The system asks whether the screen may be captured (each time); no:
    // nothing is turned on.
    try {
      // The notification of the running Translator in the program's language.
      await const MethodChannel('comic_translate/screen')
          .invokeMethod<void>('notificationTexts', {
            'title': AppInfo.name,
            'text': l.screenNotificationText,
            'stop': l.screenNotificationStop,
            'ball': l.screenNotificationBall,
          })
          .catchError((Object _) {});
      await ref.read(screenNativeProvider).setActive(true);
    } on PlatformException catch (e) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(e.code == 'projection' ? l.screenCaptureDenied : l.screenStartFailed(e.message ?? e.code)),
          showCloseIcon: true,
        ),
      );
      return false;
    }
  }
  ref.read(screenModeProvider.notifier).set(true);
  if (Platform.isAndroid) {
    // The ball floats over the app to translate: the program steps back.
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 600), () => ref.read(screenNativeProvider).showProgram(false)),
    );
  }
  return true;
}

/// Android: whether the program may show windows over other apps; if not,
/// says why and opens the system's page for it (the user comes back and
/// turns the Translator on again).
Future<bool> _androidOverlaysAllowed(BuildContext context) async {
  const channel = MethodChannel('comic_translate/screen');
  final l = AppLocalizations.of(context);
  Map<Object?, Object?>? granted;
  try {
    granted = await channel.invokeMapMethod<Object?, Object?>('permissions');
  } on MissingPluginException {
    return true;
  }
  if (granted?['notifications'] != true) unawaited(channel.invokeMethod<void>('requestNotifications'));
  if (granted?['overlay'] == true) return true;
  if (!context.mounted) return false;
  final open = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(l.screenTool),
      content: Text(l.screenOverlayNeeded),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.screenOverlayOpen)),
      ],
    ),
  );
  if (open == true) await channel.invokeMethod<void>('openOverlaySettings');
  return false;
}
