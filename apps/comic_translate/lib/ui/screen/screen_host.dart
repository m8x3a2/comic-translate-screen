/// The Screen Translator inside the program: an invisible widget that lives
/// while it is on and gives its [ScreenController] what it needs from the
/// program (settings, translator, history, the program window). The ball,
/// the menu and the chooser are windows of their own; the program window is
/// never changed by them.
library;

import 'dart:async';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../screen/overlay_painter.dart';
import '../../screen/screen_controller.dart';
import '../../screen/screen_history.dart';
import '../../screen/screen_mode.dart';
import '../../screen/screen_native.dart';
import '../../screen/screen_pipeline.dart';
import '../../screen/screen_session.dart';
import '../../state/app_state.dart';
import '../common/plugin_strings.dart';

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
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _l = AppLocalizations.of(context);
  }

  Future<void> _changed(ScreenToolSettings? before, ScreenToolSettings now) async {
    if (before == null) return;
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
    return registry.contains(id) && mounted ? pluginName(context, registry.info(id)) : id;
  }

  @override
  String get programTranslator => ref.read(settingsProvider).translator;

  @override
  Future<bool> translatorApproved() => ref.read(screenApprovedProvider)();

  @override
  void resetPipeline() => _pipeline.reset();

  @override
  ScreenSession newSession(void Function(ScreenSessionState state) onChange) {
    final services = ref.read(servicesProvider);
    return ScreenSession(
      native: _native,
      reader: _pipeline.read,
      painter: (blocks, w, h, look, area) => paintPlates(
        layoutPlates(
          blocks,
          w,
          h,
          measureWithSystemFont,
          widthOf: measureWidthWithSystemFont,
          sizeEach: settings.sizeEach,
        ),
        w,
        h,
        look,
        area: area,
      ),
      settings: settings,
      onChange: onChange,
      log: services.appLog.child(stage: 'screen'),
      onTranslated: (text, translation) {
        if (!mounted || !settings.history) return;
        final history = ScreenHistory(services.paths.screenHistoryFile);
        unawaited(
          history.add(ScreenHistoryEntry(DateTime.now(), text == onlyTranslationText ? '' : text, translation)),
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
  void turnOff() {
    if (mounted) ref.read(screenModeProvider.notifier).set(false);
  }
}
