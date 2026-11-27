/// The Screen Translator inside the program: an invisible widget that lives
/// while it is on and gives its [ScreenController] what it needs from the
/// program (settings, translator, history, the program window, the
/// clipboard, bug reports). The ball, the menu and the chooser are windows
/// of their own; the program window is never changed by them.
library;

import 'dart:async';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../l10n/app_localizations.dart';
import '../../screen/overlay_painter.dart';
import '../../screen/screen_controller.dart';
import '../../screen/screen_history.dart';
import '../../screen/screen_mode.dart';
import '../../screen/screen_native.dart';
import '../../screen/screen_pipeline.dart';
import '../../screen/screen_session.dart';
import '../../state/app_state.dart';
import '../app.dart' show notifyUnexpectedError;
import '../common/plugin_strings.dart';
import '../shell_full/main_screen.dart' show showInExplorer;

/// Errors of reading that are not the program's fault (the network, the
/// translator's server, a model not downloaded): logged, but no bug report.
bool expectedScreenError(Object e) =>
    e is TranslationException ||
    e is TimeoutException ||
    e is SocketException ||
    e is HttpException ||
    e is CancelledException ||
    e is ModelNotInstalledException ||
    (e is PlatformException && e.code == 'capture_failed');

class ScreenHostWidget extends ConsumerStatefulWidget {
  const ScreenHostWidget({super.key});

  @override
  ConsumerState<ScreenHostWidget> createState() => _ScreenHostState();
}

class _ScreenHostState extends ConsumerState<ScreenHostWidget> implements ScreenHost {
  late final ScreenNative _native = ref.read(screenNativeProvider);
  late final ScreenPipeline _pipeline = ref.read(screenPipelineProvider);
  late final ScreenController _controller = ScreenController(_native, this);
  late AppLocalizations _l;

  /// Unexpected errors already reported (one bug report each, not one per
  /// reading).
  final _reported = <String>{};
  DateTime? _lastEmptySaved;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final settings = ref.read(settingsProvider).screenTool;
      unawaited(
        _controller.start(showInShots: settings.showInShots || Platform.environment['CTS_SCREEN_SHOW_IN_SHOTS'] == '1'),
      );
    });
    // Settings changed in the program window while the Screen Translator works.
    ref.listenManual(settingsProvider.select((s) => s.screenTool), (before, now) => unawaited(_changed(before, now)));
    // What reading depends on changed, also outside the screen's own settings
    // (the program's translator, its model, the language translated to).
    ref.listenManual(settingsProvider.select(screenReadingKey), (before, now) {
      if (before != null && before != now) _controller.readingChanged();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _l = AppLocalizations.of(context);
  }

  Future<void> _changed(ScreenToolSettings? before, ScreenToolSettings now) async {
    if (before == null) return;
    // Another recognition that sends pictures off the device: asked about
    // as at the start; refused, the one before stays.
    if (before.ocr != now.ocr && mounted && !await approveScreenOcr(context, ref)) {
      if (mounted) await change((s) => s.copyWith(ocr: before.ocr));
      return;
    }
    if (!await _controller.settingsChanged(before, now) || !mounted) return;
    // Another translator chosen in the settings: one that sends text off the
    // device is asked about (as at the start).
    if (await approveScreenTranslator(context, ref)) return;
    if (!mounted) return;
    await change((s) => s.copyWith(translator: before.translator));
  }

  @override
  void dispose() {
    final controller = _controller;
    final pipeline = _pipeline;
    unawaited(controller.dispose().whenComplete(pipeline.dispose));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();

  // ScreenHost

  @override
  AppLocalizations get l => _l;

  @override
  ScreenToolSettings get settings => ref.read(settingsProvider).screenTool;

  @override
  Future<void> change(ScreenToolSettings Function(ScreenToolSettings s) change) =>
      ref.read(settingsProvider.notifier).change((s) => s.screenTool = change(s.screenTool));

  @override
  String translatorName(String id) {
    final registry = ref.read(servicesProvider).registry;
    final s = ref.read(settingsProvider);
    final own = id.startsWith(ScreenToolSettings.ownServerPrefix);
    final plugin = own ? 'openai_compatible' : id;
    final name = registry.contains(plugin) && mounted ? pluginName(context, registry.info(plugin)) : plugin;
    // "Own server": which of its connections.
    if (own) return '$name: ${ownServerConnectionName(s, id.substring(ScreenToolSettings.ownServerPrefix.length), _l)}';
    if (id == 'openai_compatible') return '$name: ${ownServerConnectionName(s, s.ownServerProfile, _l)}';
    return name;
  }

  @override
  String get programTranslator => ref.read(settingsProvider).translator;

  @override
  ScreenOcrSettings get ocr => ref.read(settingsProvider).screenOcr;

  @override
  ScreenOcrLabel get ocrLabel {
    final registry = ref.read(servicesProvider).registry;
    return screenOcrLabel(
      ref.read(settingsProvider),
      registry,
      _l,
      (id) => registry.contains(id) && mounted ? pluginName(context, registry.info(id)) : id,
    );
  }

  @override
  Future<bool> translatorApproved() => ref.read(screenApprovedProvider)();

  @override
  void resetPipeline() => _pipeline.reset();

  @override
  ScreenSession newSession(void Function(ScreenSessionState state) onChange) {
    final services = ref.read(servicesProvider);
    final log = services.appLog.child(stage: 'screen');
    return ScreenSession(
      native: _native,
      reader: _pipeline.read,
      packReader: _pipeline.readMany,
      painter: (blocks, w, h, settings, area, scale) {
        final style = PlateStyle.of(settings, scale: scale);
        return paintPlates(layoutPlates(blocks, w, h, measureWithSystemFont, style: style), w, h, style, area: area);
      },
      settings: settings,
      onChange: onChange,
      log: log,
      onTranslated: (text, translation) {
        if (!mounted || !settings.history) return;
        final history = ScreenHistory(services.paths.screenHistoryFile);
        // Read with "translation only": no original.
        final read = text.split('\n').where((t) => t.trim().isNotEmpty && t != onlyTranslationText).join('\n');
        unawaited(history.add(ScreenHistoryEntry(DateTime.now(), read, translation)));
      },
      onError: (e, st) {
        final expected = expectedScreenError(e);
        log.error('screen_error', e, st, {'expected': expected});
        // An unexpected one builds a bug report (once for each kind).
        if (expected || !_reported.add('${e.runtimeType}: $e')) return;
        notifyUnexpectedError(services);
      },
      onEmpty: (shot, reason) {
        // The picture of the last frame that showed nothing, to look at it
        // (or open it in the editor): logs/screen_last_empty.png.
        final now = DateTime.now();
        if (_lastEmptySaved != null && now.difference(_lastEmptySaved!) < const Duration(seconds: 3)) return;
        _lastEmptySaved = now;
        final file = File(p.join(services.paths.logs.path, 'screen_last_empty.png'));
        unawaited(
          ImageCodec.writeFile(file.path, shot.toRgb()).then(
            (_) => log.info('screen_empty_picture', {'file': file.path, 'reason': reason.name}),
            onError: (Object e) => log.warn('screen_empty_picture_failed', {'error': '$e'}),
          ),
        );
      },
    );
  }

  @override
  void openProgram({required bool settings}) {
    unawaited(_native.showProgram(true));
    if (settings && mounted) ref.read(screenRequestProvider.notifier).ask(ScreenRequest.settings);
  }

  @override
  void openSettings(ScreenSettingsPage page) {
    unawaited(_native.showProgram(true));
    if (!mounted) return;
    ref.read(screenRequestProvider.notifier).ask(switch (page) {
      ScreenSettingsPage.main => ScreenRequest.settings,
      ScreenSettingsPage.recognition => ScreenRequest.recognition,
      ScreenSettingsPage.history => ScreenRequest.history,
    });
  }

  @override
  void turnOff() {
    if (mounted) ref.read(screenModeProvider.notifier).set(false);
  }

  @override
  void copyText(String text) => unawaited(Clipboard.setData(ClipboardData(text: text)));

  @override
  Future<void> bugReport() async {
    final services = ref.read(servicesProvider);
    try {
      final zip = await services.buildBugReport(note: 'Screen Translator');
      await showInExplorer(zip.path);
    } catch (e, st) {
      services.appLog.error('screen_bug_report_failed', e, st);
    }
  }

  @override
  void keysRefused(List<ScreenKeyAction> actions) {
    if (mounted) ref.read(screenKeysRefusedProvider.notifier).set(actions);
  }
}
