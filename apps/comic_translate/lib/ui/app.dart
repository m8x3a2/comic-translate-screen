import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_info.dart';
import '../bootstrap.dart';
import '../l10n/app_localizations.dart';
import '../pipeline/pipeline_worker.dart' show GpuFallback, gpuFallbacks;
import '../render/bundled_fonts.dart' show catalogCopiesOfBundled;
import '../state/app_icon.dart' show applyAppIcon;
import 'package:ct_core/ct_core.dart' show AppPaths;
import '../state/app_state.dart';
import '../state/gpu_check.dart' show shortGpuReason;
import '../state/window_mode.dart';
import 'app_strings.dart';
import 'common/fonts.dart' show addedFontsProvider, systemFontName;
import 'common/key_bindings.dart';
import 'common/phone_layout.dart';
import '../screen/screen_mode.dart';
import 'screen/screen_host.dart';
import 'shell_full/main_screen.dart' show MainScreen, showInExplorer;
import 'system_bars.dart';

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
          action: SnackBarAction(
            label: Platform.isAndroid ? l.saveCopy : l.showInFolder,
            onPressed: () => showInExplorer(zip.path),
          ),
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
                action: SnackBarAction(
                  label: Platform.isAndroid ? l.saveCopy : l.showInFolder,
                  onPressed: () => showInExplorer(zip.path),
                ),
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

class _ComicTranslateAppState extends ConsumerState<ComicTranslateApp> with WidgetsBindingObserver {
  static const _seed = Color(0xFF3B6FE0);
  late final StreamSubscription<GpuFallback> _gpuFallbackSub;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    // A model that failed on the graphics card opens on the processor from
    // now on (the notice is the main screen's).
    _gpuFallbackSub = gpuFallbacks.stream.listen(
      (f) => ref.read(settingsProvider.notifier).change((s) => s.gpuCpuModels[f.model] = shortGpuReason(f.reason)),
    );
    autoBugReportEnabled = ref.read(settingsProvider).autoBugReport;
    ref.listenManual(settingsProvider.select((s) => s.autoBugReport), (_, on) => autoBugReportEnabled = on);
    // The icon chosen in the settings (the exe itself always has the green one).
    final paths = ref.read(servicesProvider).paths;
    applyAppIcon(ref.read(settingsProvider).appIcon, paths);
    unawaited(_adoptBundledFonts(paths));
    setWindowAccessible(ref.read(settingsProvider).allowAccessibility);
    ref.listenManual(settingsProvider.select((s) => s.allowAccessibility), (_, on) => setWindowAccessible(on));
    ref.listenManual(settingsProvider.select((s) => s.appIcon), (_, icon) => applyAppIcon(icon, paths));
    // Android: full screen when chosen; again after the program comes back.
    WidgetsBinding.instance.addObserver(this);
    if (ref.read(settingsProvider).immersive) _bars.set(true);
    ref.listenManual(settingsProvider.select((s) => s.immersive), (_, on) => _bars.set(on));
    // Android: the screen held upright or on its side when chosen.
    applyOrientation(ref.read(settingsProvider).orientation);
    ref.listenManual(settingsProvider.select((s) => s.orientation), (_, o) => applyOrientation(o));
  }

  final _bars = SystemBars();

  /// Fonts of the catalog downloaded before they came with the program: the
  /// settings take the bundled font, the downloaded copy goes.
  Future<void> _adoptBundledFonts(AppPaths paths) async {
    final copies = catalogCopiesOfBundled(paths.fonts);
    if (copies.isEmpty) return;
    final byFile = {for (final (file, family) in copies) file: family};
    await ref.read(settingsProvider.notifier).change((s) {
      if (byFile[s.render.fontFamily] case final family?) s.render = s.render.copyWith(fontFamily: family);
      s.fontFavorites = [for (final f in s.fontFavorites) byFile[f] ?? f];
    });
    for (final file in byFile.keys) {
      try {
        await File(file).delete();
      } on FileSystemException {
        // In use now: the next start removes it.
      }
    }
    ref.invalidate(addedFontsProvider);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _bars.fullScreen) _bars.set(true);
  }

  /// The bars swiped in (the system padding grew): hidden again soon.
  @override
  void didChangeMetrics() {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty || SystemBars.reported) return;
    final p = views.first.viewPadding;
    _bars.barsChanged(barsShown: p.top > 0 || p.bottom > 0 || p.left > 0 || p.right > 0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bars.dispose();
    HardwareKeyboard.instance.removeHandler(_onKey);
    _gpuFallbackSub.cancel();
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
    final strings = ref.watch(appStringsProvider).value;
    final desktopOnPhone = ref.watch(settingsProvider.select((s) => s.phoneUi)) == 'desktop';
    final scale = ref.watch(settingsProvider.select((s) => s.uiScale));
    return MaterialApp(
      // The system's bars and the cutout never cover the program; inside
      // what is left, the interface is as large as chosen.
      builder: (context, child) => SystemBarsFrame(
        // The system font's name in the font lists, in the program's language.
        key: ValueKey(systemFontName = AppLocalizations.of(context).systemFont),
        child: AppScale(scale: scale, desktopOnPhone: desktopOnPhone, child: child!),
      ),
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
      locale: Locale(strings?.base ?? (language == 'ru' ? 'ru' : 'en')),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        // A language of the user's own, or the phone's wording, over the
        // built-in strings.
        AppStringsDelegate(strings?.overrides ?? const {}),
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

/// The system's bars (status, navigation, the camera cutout, in either
/// position) never cover the program: it is laid out inside them, their
/// strips in the program's colour with icons that can be read on it. Under
/// the keyboard the pages resize as before (their own [Scaffold]).
class SystemBarsFrame extends StatelessWidget {
  const SystemBarsFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: theme.colorScheme.surface,
      ),
      child: ColoredBox(
        color: theme.colorScheme.surface,
        child: SafeArea(child: child),
      ),
    );
  }
}

/// The whole interface [scale] times as large (Settings → General), and
/// "As on the computer" on a phone held upright: the computer's layout laid
/// out [desktopWidth] wide and drawn smaller to fit the screen. Dialogs and
/// menus too; the taps land where they are drawn.
class AppScale extends StatelessWidget {
  const AppScale({super.key, required this.scale, required this.desktopOnPhone, required this.child});

  /// The narrowest computer window.
  static const desktopWidth = 1024.0;

  final double scale;
  final bool desktopOnPhone;
  final Widget child;

  /// How much smaller (below 1) or larger the interface is drawn in a
  /// window [width] logical pixels wide. The window it is laid out in is
  /// never between the phone's layout and the narrowest computer one
  /// ([desktopMinWidth]): there the computer's toolbars would not fit, so
  /// it is drawn a little smaller (or, nearer the phone's, a little larger
  /// in the phone's layout).
  static double factorFor(double width, {required double scale, required bool desktopOnPhone}) {
    if (width <= 0) return 1.0;
    final factor = desktopOnPhone && width < phoneLayoutWidth ? scale * width / desktopWidth : scale;
    final laid = width / factor;
    if (laid < phoneLayoutWidth || laid >= desktopMinWidth) return factor;
    final towardsPhone = !desktopOnPhone && laid < (phoneLayoutWidth + desktopMinWidth) / 2;
    return towardsPhone ? width / (phoneLayoutWidth - 1) : width / desktopMinWidth;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final mq = MediaQuery.of(context);
      // What is left inside the system's bars, not the whole screen.
      final room = c.biggest.isFinite ? c.biggest : mq.size;
      if (room.isEmpty) return child;
      final factor = factorFor(room.width, scale: scale, desktopOnPhone: desktopOnPhone);
      final size = room / factor;
      final data = mq.copyWith(
        size: size,
        devicePixelRatio: mq.devicePixelRatio * factor,
        padding: mq.padding / factor,
        viewPadding: mq.viewPadding / factor,
        viewInsets: mq.viewInsets / factor,
        systemGestureInsets: mq.systemGestureInsets / factor,
      );
      if (factor == 1.0) return MediaQuery(data: data, child: child);
      // FittedBox scales the drawing and the taps alike.
      return FittedBox(
        fit: BoxFit.contain,
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: size,
          child: MediaQuery(data: data, child: child),
        ),
      );
    },
  );
}
