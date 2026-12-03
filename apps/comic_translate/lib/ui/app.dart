import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_info.dart';
import '../bootstrap.dart';
import '../l10n/app_localizations.dart';
import '../pipeline/pipeline_worker.dart' show GpuFallback, PipelineWorker, gpuFallbacks;
import '../state/app_icon.dart' show applyAppIcon;
import '../state/app_state.dart';
import '../state/gpu_check.dart' show shortGpuReason;
import '../state/window_mode.dart';
import '../web_chat/web_chat_provider.dart';
import 'common/key_bindings.dart';
import 'common/phone_layout.dart';
import '../screen/screen_mode.dart';
import 'screen/screen_host.dart';
import 'shell_full/main_screen.dart' show MainScreen, showInExplorer;

/// Shows messages from outside the widget tree (unexpected errors).
final appMessengerKey = GlobalKey<ScaffoldMessengerState>();

DateTime? _lastErrorNotice;
Timer? _gathering;

/// Settings → General: an unexpected error builds a bug report by itself.
/// Kept here because errors are reported from outside the widget tree.
bool autoBugReportEnabled = true;

/// How long errors that come together are gathered into one report.
Duration bugReportGatherTime = const Duration(seconds: 5);

const _errorNoticeTime = Duration(seconds: 30);

/// Tells the user that something failed unexpectedly; details are in the
/// log. With [autoBugReportEnabled] a bug report is built
/// [bugReportGatherTime] after the first error, so one report holds every
/// error of the burst (each later burst gets its own), and the message says
/// where it is. Otherwise the message offers to build one, at most one
/// message every 10 s.
void notifyUnexpectedError(AppServices services) {
  if (autoBugReportEnabled) {
    if (_gathering != null) return;
    _gathering = Timer(bugReportGatherTime, () {
      _gathering = null;
      _showErrorNotice(services, services.buildBugReport(auto: true).then<File?>((f) => f, onError: (_) => null));
    });
    return;
  }
  final now = DateTime.now();
  if (_lastErrorNotice != null && now.difference(_lastErrorNotice!) < const Duration(seconds: 10)) return;
  _lastErrorNotice = now;
  _showErrorNotice(services, null);
}

/// The message about an unexpected error: with the [report] being built, where it is; without, a button to build
/// one.
void _showErrorNotice(AppServices services, Future<File?>? report) {
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    final messenger = appMessengerKey.currentState;
    final context = appMessengerKey.currentContext;
    if (messenger == null || context == null) return;
    final l = AppLocalizations.of(context);
    final zip = await report;
    if (zip != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(l.unexpectedErrorReported(zip.path)),
          duration: _errorNoticeTime,
          showCloseIcon: true,
          action: SnackBarAction(label: l.showInFolder, onPressed: () => showInExplorer(zip.path)),
        ),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(l.unexpectedError),
        duration: _errorNoticeTime,
        showCloseIcon: true,
        action: SnackBarAction(
          label: l.bugReport,
          onPressed: () async {
            final zip = await services.buildBugReport();
            messenger.showSnackBar(
              SnackBar(
                content: Text(l.bugReportDone(zip.path)),
                duration: _errorNoticeTime,
                showCloseIcon: true,
                action: SnackBarAction(label: l.showInFolder, onPressed: () => showInExplorer(zip.path)),
              ),
            );
          },
        ),
      ),
    );
  });
  WidgetsBinding.instance.scheduleFrame();
}

class ComicTranslateApp extends ConsumerStatefulWidget {
  const ComicTranslateApp({super.key});

  @override
  ConsumerState<ComicTranslateApp> createState() => _ComicTranslateAppState();
}

class _ComicTranslateAppState extends ConsumerState<ComicTranslateApp> {
  static const _seed = Color(0xFF3B6FE0);
  late final StreamSubscription<GpuFallback> _gpuFallbackSub;
  late final StreamSubscription<String> _webChatNoticeSub;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    // A model that failed on the graphics card opens on the processor from
    // now on (the notice is the main screen's).
    _gpuFallbackSub = gpuFallbacks.stream.listen(
      (f) => ref.read(settingsProvider.notifier).change((s) => s.gpuCpuModels[f.model] = shortGpuReason(f.reason)),
    );
    // Plugins in the background workers ask chat sites through this
    // window's browser; the site waiting for the user is told here.
    PipelineWorker.webChat = ref.read(webChatHostProvider).ask;
    _webChatNoticeSub = webChatNotices.stream.listen((text) {
      appMessengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 10), showCloseIcon: true),
      );
    });
    autoBugReportEnabled = ref.read(settingsProvider).autoBugReport;
    ref.listenManual(settingsProvider.select((s) => s.autoBugReport), (_, on) => autoBugReportEnabled = on);
    // The icon chosen in the settings (the exe itself always has the green one).
    final paths = ref.read(servicesProvider).paths;
    applyAppIcon(ref.read(settingsProvider).appIcon, paths);
    setWindowAccessible(ref.read(settingsProvider).allowAccessibility);
    ref.listenManual(settingsProvider.select((s) => s.allowAccessibility), (_, on) => setWindowAccessible(on));
    ref.listenManual(settingsProvider.select((s) => s.appIcon), (_, icon) => applyAppIcon(icon, paths));
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _gpuFallbackSub.cancel();
    _webChatNoticeSub.cancel();
    PipelineWorker.webChat = null;
    super.dispose();
  }

  /// Full screen (F11, or the key chosen in the settings) works everywhere:
  /// on every screen and under dialogs.
  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || capturingShortcut) return false;
    final combo = KeyCombo.ofEvent(e, HardwareKeyboard.instance);
    final keys = KeyBindings.of(ref.read(settingsProvider));
    if (combo == null || keys.actionOf(combo) != ShortcutAction.fullScreen) return false;
    ref.read(fullScreenProvider.notifier).toggle().then((on) {
      final messenger = appMessengerKey.currentState;
      final context = appMessengerKey.currentContext;
      if (!on || messenger == null || context == null || !context.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).fullScreenOn), duration: const Duration(seconds: 3)),
      );
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(settingsProvider.select((s) => s.theme));
    final language = ref.watch(settingsProvider.select((s) => s.uiLanguage));
    final desktopOnPhone = ref.watch(settingsProvider.select((s) => s.phoneUi)) == 'desktop';
    return MaterialApp(
      builder: desktopOnPhone ? (context, child) => DesktopScale(child: child!) : null,
      title: AppInfo.name,
      scaffoldMessengerKey: appMessengerKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: _seed, brightness: Brightness.light),
      darkTheme: ThemeData(colorSchemeSeed: _seed, brightness: Brightness.dark),
      themeMode: switch (theme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      locale: Locale(language == 'en' ? 'en' : 'ru'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const _Home(),
    );
  }
}

/// The program window; while the Screen Translator is on, its invisible host
/// lives beside it (the ball, the menu and the chooser are windows of their
/// own, the program window stays as it is).
class _Home extends ConsumerWidget {
  const _Home();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final screen = ref.watch(screenModeProvider);
    return Stack(children: [const MainScreen(), if (screen) const ScreenHostWidget()]);
  }
}

/// "As on the computer" on a phone held upright: the computer's layout
/// laid out [desktopWidth] wide and drawn smaller to fit the screen (dialogs
/// and menus too). On its side, or on a computer, nothing changes.
class DesktopScale extends StatelessWidget {
  const DesktopScale({super.key, required this.child});

  /// The narrowest computer window.
  static const desktopWidth = 1024.0;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width >= phoneLayoutWidth) return child;
    final scale = mq.size.width / desktopWidth;
    final size = mq.size / scale;
    // FittedBox scales the drawing and the taps alike.
    return FittedBox(
      fit: BoxFit.contain,
      alignment: Alignment.topLeft,
      child: SizedBox.fromSize(
        size: size,
        child: MediaQuery(
          data: mq.copyWith(
            size: size,
            devicePixelRatio: mq.devicePixelRatio * scale,
            padding: mq.padding / scale,
            viewPadding: mq.viewPadding / scale,
            viewInsets: mq.viewInsets / scale,
          ),
          child: child,
        ),
      ),
    );
  }
}
