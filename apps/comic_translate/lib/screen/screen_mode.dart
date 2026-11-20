/// Whether the program is the Screen Translator now (the ball at the
/// screen's edge) and how it gets there: from the main window's button or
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
import '../ui/shell_full/batch_dialogs.dart';
import 'screen_native.dart';
import 'screen_pipeline.dart';

/// Started with `--screen`: the Screen Translator at once.
final screenOnStartProvider = Provider<bool>((ref) => false);

/// The native half (a fake in tests).
final screenNativeProvider = Provider<ScreenNative>((ref) => ChannelScreenNative());

/// Asks before the screen's translator sends text off the device.
final _approveProvider = Provider<Future<bool> Function(BatchUi ui, String id)>(
  (ref) =>
      (ui, id) =>
          approvePluginNetwork(ref, ui, id, sendsImage: false, connection: screenSettings(ref.read(settingsProvider))),
);

/// Whether the screen's translator may send text now: it sends nothing, or
/// its address was allowed "always" (asked again only from the program).
final screenApprovedProvider = Provider<Future<bool> Function()>(
  (ref) => () async {
    final services = ref.read(servicesProvider);
    final settings = screenSettings(ref.read(settingsProvider));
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
/// settings or the panel, whose widgets go away meanwhile): start it, or open
/// its settings. A new value each time.
/// [ball]: the program window goes, the Screen Translator stays (the ball);
/// [program]: the program window opens beside it.
enum ScreenRequest { start, settings, ball, program }

final screenRequestProvider = NotifierProvider<ScreenRequestNotifier, (ScreenRequest, int)?>(ScreenRequestNotifier.new);

class ScreenRequestNotifier extends Notifier<(ScreenRequest, int)?> {
  var _n = 0;

  @override
  (ScreenRequest, int)? build() => null;

  void ask(ScreenRequest request) => state = (request, ++_n);
}

final screenModeProvider = NotifierProvider<ScreenModeNotifier, bool>(ScreenModeNotifier.new);

/// The program window is open while the Screen Translator keeps working (its
/// ball and translations stay on the screen; the owner's wish of 2026-11-20).
final screenProgramProvider = NotifierProvider<ScreenModeNotifier, bool>(ScreenModeNotifier.new);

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
/// program into the Screen Translator. Returns whether it did.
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
    final missing = await missingModels(
      services.registry,
      services.models,
      screenSettings(ref.read(settingsProvider)),
      parts: screenParts,
    );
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
    if (!await ref.read(_approveProvider)(ui, translator)) return false;
  } on CancelledException {
    return false;
  } catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text(l.screenStartFailed('$e')), showCloseIcon: true));
    return false;
  }
  ref.read(screenModeProvider.notifier).set(true);
  return true;
}
