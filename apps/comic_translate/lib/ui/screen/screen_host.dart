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

import '../../screen/screen_spend.dart';
import '../settings/sections/screen/screen_translator_section.dart' show screenSpendText;
import '../../l10n/app_localizations.dart';
import '../../screen/overlay_painter.dart';
import '../../screen/screen_controller.dart';
import '../../screen/screen_fonts.dart';
import '../../screen/screen_history.dart';
import '../../screen/screen_mode.dart';
import '../../screen/screen_native.dart';
import '../../screen/screen_pipeline.dart';
import '../../screen/screen_session.dart';
import '../../state/app_state.dart';
import '../../state/translation_profiles.dart' as profiles_;
import '../app.dart' show notifyUnexpectedError;
import '../common/labels.dart' show translationErrorLabel;
import '../common/plugin_strings.dart';
import '../settings/usage_section.dart' show keyStatusShort;
import '../shell_full/main_screen.dart' show showInExplorer;

/// Errors of reading that are not the program's fault (the network, the
/// translator's server, a model not downloaded): logged, but no bug report.
bool expectedScreenError(Object error) => _expected(screenErrorCause(error));

bool _expected(Object e) =>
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
      _pipeline.onWait = (wait) => _controller.session?.waiting(wait);
      _allowedOcr = settings.ocr;
      _allowedTranslator = settings.translator;
      unawaited(_controller.start(forceShowInShots: Platform.environment['CTS_SCREEN_SHOW_IN_SHOTS'] == '1'));
      // What the session spends: told on the menu as it changes.
      ref.listenManual(screenSpendProvider, (_, _) => _controller.menuChanged());
      // Turned off from anywhere: the windows go at once, frame or not.
      ref.listenManual(screenModeProvider, (_, on) {
        if (!on) unawaited(_controller.dispose());
      });
    });
    // Settings changed in the program window while the Screen Translator works.
    ref.listenManual(settingsProvider.select((s) => s.screenTool), (before, now) => unawaited(_changed(before, now)));
    unawaited(_loadFont(ref.read(settingsProvider).screenTool));
    ref.listenManual(settingsProvider.select((s) => (s.screenTool.font, s.screenTool.autoFont)), (before, now) {
      if (before != now) unawaited(_loadFont(ref.read(settingsProvider).screenTool));
    });
    // What reading depends on changed, also outside the screen's own settings
    // (the program's translator, its model, the language translated to).
    ref.listenManual(settingsProvider.select(screenReadingKey), (before, now) {
      if (before != null && before != now) _controller.readingChanged();
    });
    // Where pictures and text go changed (the screen's own choice, another
    // connection, or the editor's followed "as in the editor"): asked about
    // before anything is sent there, as at the start.
    ref.listenManual(settingsProvider.select(screenOcrKey), (before, now) {
      if (before != null && before != now) unawaited(_ocrChanged(now));
    });
    ref.listenManual(settingsProvider.select(screenTranslatorKey), (before, now) {
      if (before != null && before != now) unawaited(_translatorChanged(now));
    });
  }

  /// The translations' font, ready to draw: the chosen family (null: the
  /// system's); with "Match the original's font" each piece's own, found
  /// when it is read (2026-12-06), wins.
  String? _fontFamily;
  var _autoFont = false;

  /// Makes the font of [tool] ready (its file loaded) and draws the
  /// translations again with it.
  Future<void> _loadFont(ScreenToolSettings tool) async {
    final family = await screenFontFamily(tool.font);
    if (!mounted) return;
    if (family == _fontFamily && tool.autoFont == _autoFont) return;
    _fontFamily = family;
    _autoFont = tool.autoFont;
    await _controller.session?.repaint();
  }

  /// The screen's own recognition allowed last (a refusal goes back to it).
  ScreenOcrSettings? _allowedOcr;
  String? _allowedTranslator;

  Future<void> _ocrChanged(String key) async {
    if (!mounted) return;
    final approved = await approveScreenOcr(context, ref);
    if (!mounted || screenOcrKey(ref.read(settingsProvider)) != key) return;
    if (approved) {
      _allowedOcr = ref.read(settingsProvider).screenTool.ocr;
      return;
    }
    // Refused: the screen's own choice goes back; the editor's stays the
    // editor's, and the screen sends nothing there (each reading checks).
    final tool = ref.read(settingsProvider).screenTool;
    final back = _allowedOcr;
    if (mounted && tool.profile == ScreenProfile.own && back != null && back != tool.ocr) {
      await change((s) => s.copyWith(ocr: back));
    }
  }

  Future<void> _translatorChanged(String key) async {
    if (!mounted) return;
    final approved = await approveScreenTranslator(context, ref);
    if (!mounted || screenTranslatorKey(ref.read(settingsProvider)) != key) return;
    if (approved) {
      _allowedTranslator = ref.read(settingsProvider).screenTool.translator;
      return;
    }
    final tool = ref.read(settingsProvider).screenTool;
    final back = _allowedTranslator;
    if (mounted && tool.profile == ScreenProfile.own && back != null && back != tool.translator) {
      await change((s) => s.copyWith(translator: back));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _l = AppLocalizations.of(context);
  }

  Future<void> _changed(ScreenToolSettings? before, ScreenToolSettings now) async {
    if (before == null) return;
    _allowedOcr ??= before.ocr;
    _allowedTranslator ??= before.translator;
    // Where pictures and text go is asked about by the listeners above.
    await _controller.settingsChanged(before, now);
  }

  @override
  void dispose() {
    final controller = _controller;
    final pipeline = _pipeline..onWait = null;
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
    String name(String id) => registry.contains(id) && mounted ? pluginName(context, registry.info(id)) : id;
    return screenOcrLabel(
      ref.read(settingsProvider),
      registry,
      _l,
      name,
      option: (id, key, value) {
        final info = registry.contains(id) ? registry.info(id) : null;
        final field = info?.field(key);
        return info == null || field == null || !mounted ? value : optionLabel(context, info, field, value, value);
      },
    );
  }

  @override
  String? get spendLine {
    final spend = ref.read(screenSpendProvider);
    return spend.isEmpty || !mounted ? null : screenSpendText(context, spend);
  }

  /// The screen's model by key whose service tells about its key: the
  /// reading model when it translates too, else the translator. Not a
  /// request of one's own (that one asks first, in the settings).
  (String, PluginInfo)? _keyTarget() {
    final app = ref.read(settingsProvider);
    if (!app.screenTool.keyButton) return null;
    final screen = screenSettings(app);
    final registry = ref.read(servicesProvider).registry;
    final id = ocrLabel.together ? screen.ocr : screen.translator;
    if (!registry.contains(id)) return null;
    final info = registry.info(id);
    final query = info.keyStatus?.call(PluginConfig.resolve(info.settings, screen.pluginValues(id)));
    return query == null || query.custom ? null : (id, info);
  }

  @override
  bool get hasKeyStatus => _keyTarget() != null;

  @override
  Future<({String text, bool error})> keyStatusLine() async {
    final l = _l;
    final services = ref.read(servicesProvider);
    final target = _keyTarget();
    if (target == null) return (text: l.screenKeyStatus, error: false);
    final (id, info) = target;
    try {
      final config = await services.pluginConfig(id, screenSettings(ref.read(settingsProvider)));
      final query = info.keyStatus?.call(config);
      if (query == null || !query.hasKey) return (text: l.keyStatusNeedsKey, error: true);
      services.appLog.info('key_status_request', {'plugin': id, 'host': query.host, 'from': 'screen_menu'});
      final status = await query.run();
      if (!mounted) return (text: l.screenKeyStatus, error: false);
      return (text: keyStatusShort(context, status), error: false);
    } on TranslationException catch (e) {
      services.appLog.warn('key_status_failed', {'kind': e.kind.name, 'error': e.message});
      return (text: l.keyStatusFailed(translationErrorLabel(l, e.kind)), error: true);
    } catch (error, stack) {
      services.appLog.error('key_status_failed', error, stack);
      return (text: l.keyStatusFailed(l.trErrOther), error: true);
    }
  }

  /// [e] as the frame and the menu tell it, in the program's language.
  String describeError(Object e) => screenErrorText(_l, e);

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
        final style = PlateStyle.of(
          settings,
          scale: scale,
        ).withFont(_fontFamily, of: _autoFont ? (b) => b.style?.fontFamily : null);
        return paintPlates(
          layoutPlates(blocks, w, h, measureWithSystemFont, style: style, lineWidth: widthWithSystemFont),
          w,
          h,
          style,
          area: area,
        );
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
        // In the history too (the owner's wish, 2026-12-08), as the screen
        // shows it.
        if (mounted && settings.history && settings.historyErrors) {
          final history = ScreenHistory(services.paths.screenHistoryFile);
          unawaited(history.add(ScreenHistoryEntry(DateTime.now(), '', '', error: describeError(e))));
        }
        // An unexpected one builds a bug report (once for each kind).
        if (expected || !_reported.add('${e.runtimeType}: $e')) return;
        notifyUnexpectedError(services);
      },
      describeError: describeError,
      onEmpty: (shot, reason) {
        // The picture of the last frame that showed nothing, to look at it
        // (or open it in the editor): logs/screen_last_empty.png. Only while
        // the history is kept (what the screen saw stays on this computer
        // then), never a picture of one colour; "Clear" removes it too.
        if (!mounted || !settings.history || reason == EmptyReason.blank) return;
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
    // The windows go now: with the program in the background (Android) no
    // frame is drawn, so this widget would only go when it comes back.
    unawaited(_controller.dispose());
    if (mounted) ref.read(screenModeProvider.notifier).set(false);
  }

  @override
  void copyText(String text) => unawaited(Clipboard.setData(ClipboardData(text: text)));

  @override
  Future<void> bugReport() async {
    final services = ref.read(servicesProvider);
    try {
      final zip = await services.buildBugReport(note: 'Screen Translator');
      // Android: the picker that saves it opens over the program.
      if (Platform.isAndroid) await _native.showProgram(true);
      await showInExplorer(zip.path);
    } catch (e, st) {
      services.appLog.error('screen_bug_report_failed', e, st);
    }
  }

  @override
  List<TranslationProfile> get profiles => ref.read(settingsProvider).translationProfiles;

  @override
  TranslationProfile? get activeProfile => profiles_.activeProfile(ref.read(settingsProvider), screen: true);

  @override
  Future<void> useProfile(TranslationProfile p) =>
      ref.read(settingsProvider.notifier).change((s) => profiles_.applyProfile(s, p, screen: true));

  @override
  void keysRefused(List<ScreenKeyAction> actions) {
    if (mounted) ref.read(screenKeysRefusedProvider.notifier).set(actions);
  }
}
