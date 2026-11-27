/// Whether the Screen Translator is on (the ball at the screen's edge, beside
/// the program window) and how it starts: from the main window's button or
/// `comic_translate.exe --screen`. Before starting, the models of the
/// screen are offered for download and a translator over the network is
/// asked about, as for pages.
library;

import 'dart:async';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../state/app_state.dart';
import '../state/batch.dart';
import '../state/worker_pool.dart';
import '../ui/shell_full/batch_dialogs.dart';
import 'screen_controller.dart' show ScreenOcrLabel;
import 'screen_native.dart';
import 'screen_pipeline.dart';

/// Started with `--screen`: the Screen Translator at once.
final screenOnStartProvider = Provider<bool>((ref) => false);

/// The native half (a fake in tests).
final screenNativeProvider = Provider<ScreenNative>((ref) => ChannelScreenNative());

/// Asks before the screen's translator sends text off the device.
final _approveProvider = Provider<Future<bool> Function(BatchUi ui, String id)>(
  (ref) => (ui, id) async {
    final registry = ref.read(servicesProvider).registry;
    final settings = screenSettings(ref.read(settingsProvider));
    if (readingPlan(registry, settings)?.together == true) return true;
    return approvePluginNetwork(ref, ui, id, sendsImage: false, connection: settings);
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
/// its address was allowed "always" (asked again only from the program).
final screenApprovedProvider = Provider<Future<bool> Function()>(
  (ref) => () async {
    final services = ref.read(servicesProvider);
    final settings = screenSettings(ref.read(settingsProvider));
    if (readingPlan(services.registry, settings)?.together == true) return true;
    final id = settings.translator;
    if (!services.registry.contains(id)) return true;
    final info = services.registry.info(id);
    final endpoint = info.endpointFor(await services.pluginConfig(id, settings));
    return endpoint == null || settings.approvedNetworkPlugins.contains(endpoint.approvalKey(info.id));
  },
);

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
/// [name] for the others.
String screenOcrName(String id, String sourceLanguage, AppLocalizations l, String Function(String id) name) =>
    switch (id) {
      'default' => switch (sourceLanguage) {
        'Japanese' => 'manga-ocr',
        Languages.auto => 'PP-OCR / manga-ocr',
        _ => 'PP-OCR',
      },
      'ppocr' => 'PP-OCR',
      'manga_ocr' => 'manga-ocr',
      'windows_ocr' => 'Windows OCR',
      ScreenOcrSettings.openRouterOcrId => 'OpenRouter',
      ScreenOcrSettings.ownServerOcrId => l.screenOcrOwnServer,
      _ => name(id),
    };

/// What reads the screen as its menu tells it: the engine, its model and
/// connection, whether the model translates too, its limit of pictures, and
/// what keeps it from reading.
ScreenOcrLabel screenOcrLabel(
  AppSettings settings,
  PluginRegistry registry,
  AppLocalizations l,
  String Function(String id) name,
) {
  final o = settings.screenOcr;
  final screen = screenSettings(settings);
  var connection = '';
  String? problem;
  if (o.engine == ScreenOcrSettings.ownServerOcrId) {
    if (settings.screenOcrConnectionMissing) {
      problem = l.screenOcrConnectionMissing;
    } else if (o.profile case final profile?) {
      connection = ownServerConnectionTitle(settings, profile, l);
    } else {
      connection = Uri.tryParse('${screen.pluginValues(o.engine)['api_url'] ?? ''}'.trim())?.host ?? '';
    }
  }
  final known = registry.contains(o.engine);
  final values = screen.pluginValues(o.engine);
  final model = o.byModel ? '${values['model'] ?? ''}'.trim() : '';
  if (!known) {
    problem ??= l.screenOcrUnknown;
  } else if (o.byModel && model.isEmpty) {
    problem ??= l.screenOcrNoModel;
  }
  final info = known ? registry.info(o.engine) : null;
  final maxPictures = info?.field('max_pictures') == null
      ? null
      : PluginConfig.resolve(info!.settings, values).value<int>('max_pictures');
  return ScreenOcrLabel(
    screenOcrName(o.engine, screen.sourceLanguage, l, name),
    model: model,
    connection: connection,
    byModel: o.byModel && known,
    together: o.together && known,
    maxPictures: maxPictures,
    problem: problem,
  );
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
  final model = ScreenOcrSettings.modelReaders.contains(engine);
  return ScreenOcrSettings(
    engine: engine,
    profile: own && o.profile == null && !address ? (s.ownServerOcrProfile ?? '') : o.profile,
    values: values,
    fromImage: model && (o.byModel ? o.fromImage : true),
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

/// The translator of the screen was changed in the settings while it works:
/// one that sends text off the device is asked about (as at the start).
Future<bool> approveScreenTranslator(BuildContext context, WidgetRef ref) async {
  if (await ref.read(screenApprovedProvider)()) return true;
  if (!context.mounted) return false;
  return ref.read(_approveProvider)(DialogBatchUi(context), screenTranslatorId(ref.read(settingsProvider)));
}

/// Checks the models and the translator of the screen, then turns the
/// Screen Translator on. Returns whether it did.
Future<bool> enterScreenMode(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (!Platform.isWindows) {
    messenger?.showSnackBar(SnackBar(content: Text(l.screenOnlyWindows)));
    return false;
  }
  final services = ref.read(servicesProvider);
  final ui = DialogBatchUi(context);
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
    final translator = screenTranslatorId(ref.read(settingsProvider));
    if (!context.mounted) return false;
    if (endpoint != null && !await ref.read(_approveOcrProvider)(ui, settings)) return false;
    if (!await ref.read(_approveProvider)(ui, translator)) return false;
    ref.read(screenOcrApprovalProvider)
      ..clear()
      ..addAll([?approval]);
  } on CancelledException {
    return false;
  } catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text(l.screenStartFailed('$e')), showCloseIcon: true));
    return false;
  }
  ref.read(screenModeProvider.notifier).set(true);
  return true;
}
