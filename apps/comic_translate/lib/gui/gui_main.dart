import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../app_info.dart';
import '../bootstrap.dart';
import '../pipeline/word_list_extract.dart';
import '../screen/screen_mode.dart';
import '../state/app_state.dart';
import '../ui/app.dart';

Future<void> guiMain(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android has no home folder for the program: its own one, which the
  // system gives it (removed with the app), is the standard folder; the
  // data may be moved to the shared storage from there (Settings → About).
  final services = AppServices.create(
    standardDir: Platform.isAndroid ? (await getApplicationSupportDirectory()).path : null,
  );
  await services.init();
  final log = services.appLog.child(stage: 'gui');
  // The word list of the recognition levels, out of the APK.
  if (Platform.isAndroid) {
    try {
      await extractWordList(Directory(p.join(services.paths.root.path, 'assets')));
    } catch (e, st) {
      log.error('word_list_extract_failed', e, st);
    }
  }

  // Every unhandled error ends up in logs/app.jsonl (redacted).
  FlutterError.onError = (details) {
    log.error('flutter_error', details.exception, details.stack, {
      'library': details.library,
      'context': details.context?.toString(),
    });
    FlutterError.presentError(details);
    // Pictures that fail to load show a broken-image icon instead.
    if (details.library != 'image resource service') notifyUnexpectedError(services);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    log.error('uncaught_error', error, stack);
    notifyUnexpectedError(services);
    return true;
  };

  final settings = await services.settingsStore.load();
  log.info('gui_start', {'version': AppInfo.version});
  runApp(
    ProviderScope(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(settings),
        initialInputsProvider.overrideWithValue([
          for (final a in args)
            if (FileSystemEntity.typeSync(a) != FileSystemEntityType.notFound) a,
        ]),
        translateOnStartProvider.overrideWithValue(args.contains('--translate')),
        screenOnStartProvider.overrideWithValue(args.contains('--screen')),
        settingsOnStartProvider.overrideWithValue(
          args.where((a) => a.startsWith('--settings=')).map((a) => a.substring(11)).firstOrNull,
        ),
      ],
      child: const ComicTranslateApp(),
    ),
  );
}
