/// The main window: toolbar, page list, page viewer, text panel, status bar.
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' show AppExitResponse;

import 'package:ct_core/ct_core.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import '../../app_info.dart';
import '../../services/file_clipboard.dart';
import '../../services/user_files.dart';
import '../../pipeline/pipeline_worker.dart' show GpuFallback, gpuFallbacks;
import '../../screen/screen_mode.dart';
import '../../state/app_state.dart';
import '../../state/batch.dart';
import '../../state/block_looks.dart';
import '../../state/editor.dart';
import '../../state/exchange.dart';
import '../../state/memory_need.dart' show applyAutoLevel;
import '../../state/export.dart';
import '../../state/incognito.dart';
import '../../state/project.dart';
import '../../state/steps.dart';
import '../../state/translation_profiles.dart';
import '../../state/window_mode.dart';
import '../../state/worker_pool.dart';
import '../../state/workspace.dart';
import '../../state/work_log.dart';
import '../common/work_log_view.dart';
import '../settings/language_section.dart' show maybeAskLanguage;
import '../common/help_dialog.dart';
import '../common/key_bindings.dart';
import '../common/last_crash_dialog.dart';
import '../common/incognito_ui.dart';
import '../common/labels.dart';
import '../common/memory_button.dart';
import '../common/language_menu.dart';
import '../common/onboarding_guide.dart';
import '../common/open_menus.dart';
import '../common/panels.dart';
import '../common/phone_layout.dart';
import '../common/plugin_strings.dart';
import '../settings/settings_place.dart';
import '../settings/settings_screen.dart';
import '../settings/settings_sets.dart' show applySettingsTemplate, settingsTemplatesProvider;
import '../settings/settings_search.dart';
import 'batch_dialogs.dart';
import 'exchange_dialog.dart';
import 'dictionary_dialog.dart';
import 'glossary_dialog.dart';
import 'projects_dialog.dart';
import 'proofread_dialog.dart';
import 'export_dialog.dart';
import 'home_view.dart';
import 'page_grid.dart';
import 'page_list.dart';
import '../chats/chats_screen.dart';
import 'page_viewer.dart';
import 'picture_options.dart';
import 'repeats_dialog.dart';
import 'shortcuts_dialog.dart';
import 'text_export_dialog.dart';
import 'text_import_dialog.dart';
import 'text_panel.dart';
import 'translation_review.dart';

/// A copy of the file [path] saved where the user chooses (the system's
/// picker); where it went, or null.
Future<String?> saveCopyOf(String path) async {
  final name = p.basename(path);
  return saveUserFile(
    name: name,
    extension: p.extension(name).replaceFirst('.', ''),
    label: name,
    bytes: await File(path).readAsBytes(),
  );
}

/// Opens [path] in Windows Explorer (selecting it when it is a file). On
/// Android, which has no folder to open, a file is saved where the user
/// chooses (the system's picker) instead.
Future<void> showInExplorer(String path) async {
  if (Platform.isAndroid) {
    if (!FileSystemEntity.isFileSync(path)) return;
    await saveCopyOf(path);
    return;
  }
  if (!Platform.isWindows) return;
  if (FileSystemEntity.isFileSync(path)) {
    await Process.run('explorer.exe', ['/select,', path]);
  } else {
    await Process.run('explorer.exe', [path]);
  }
}

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  bool _dragging = false;
  String? _title;
  late final _memory = _MemoryPressure(_onMemoryPressure);

  /// The system is short of memory and may close the program soon: unsaved
  /// work is kept at once, the models not in use and the pictures in memory
  /// are let go (they load again when needed).
  Future<void> _onMemoryPressure() async {
    final unloaded = await ref.read(workerPoolProvider).unload();
    PaintingBinding.instance.imageCache.clear();
    ref.read(servicesProvider).appLog.info('memory_pressure', {'models_unloaded': unloaded});
    await ref.read(projectProvider.notifier).keepNow();
  }

  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onExitRequested: _confirmExit,
    // Gone to the background: unsaved work is kept at once.
    onHide: () => unawaited(ref.read(projectProvider.notifier).keepNow()),
  );

  /// Closing asks about unsaved work (a project with autosave saves itself
  /// first); a normal exit removes the recovery copy.
  Future<AppExitResponse> _confirmExit() async {
    // Incognito: closing the program leaves it, what was done goes (the
    // pages of incognito are not offered for saving).
    if (ref.read(incognitoProvider)) {
      await ref.read(incognitoProvider.notifier).leave();
      return AppExitResponse.exit;
    }
    if (!await _settleUnsaved()) return AppExitResponse.cancel;
    await ref.read(projectProvider.notifier).discardRecovery();
    return AppExitResponse.exit;
  }

  /// Before the open pages go away (exit, closing all, opening a project):
  /// saves them, or lets the user choose. False: stay.
  Future<bool> _settleUnsaved() async {
    final project = ref.read(projectProvider);
    if (ref.read(workspaceProvider).pages.isEmpty || !project.dirty) return true;
    if (project.path != null &&
        ref.read(settingsProvider).projectAutosave &&
        await ref.read(projectProvider.notifier).save()) {
      return true;
    }
    if (!mounted) return false;
    final l = context.l10n;
    final choice = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.unsavedTitle),
        content: Text(project.path == null ? l.unsavedNew : l.unsavedProject(project.name!)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
          TextButton(onPressed: () => Navigator.pop(c, 'discard'), child: Text(l.dontSave)),
          FilledButton(
            onPressed: () => Navigator.pop(c, 'save'),
            child: Text(project.path == null ? l.saveAs : l.save),
          ),
        ],
      ),
    );
    return switch (choice) {
      'discard' => true,
      'save' => _saveProject(),
      _ => false,
    };
  }

  /// Ctrl+S: into the project's file (a new one the first time).
  Future<bool> _saveProject({bool asNew = false}) async {
    if (ref.read(workspaceProvider).pages.isEmpty) return false;
    String? to;
    if (asNew || ref.read(projectProvider).path == null) {
      to = await _askProjectPath();
      if (to == null) return false;
    }
    final ok = await ref.read(projectProvider.notifier).save(to: to);
    if (!ok && mounted) _snack(context.l10n.projectSaveFailed(ref.read(projectProvider).error ?? ''));
    return ok;
  }

  Future<String?> _askProjectPath() async {
    final l = context.l10n;
    final ws = ref.read(workspaceProvider);
    final project = ref.read(projectProvider);
    final first = ws.pages.first;
    final cache = ref.read(servicesProvider).paths.cache.path;
    final from = first.source ?? first.path;
    final String name;
    if (project.name != null) {
      name = project.name!;
    } else if (first.source != null) {
      name = p.basenameWithoutExtension(first.source!);
    } else {
      name = ws.pages.length > 1 ? p.basename(p.dirname(first.path)) : p.basenameWithoutExtension(first.name);
    }
    if (Platform.isAndroid) return _askAndroidProjectPath(name);
    final location = await getSaveLocation(
      acceptedTypeGroups: [
        XTypeGroup(label: l.projectFileType, extensions: [ProjectFile.extension.substring(1)]),
      ],
      initialDirectory: project.path != null
          ? p.dirname(project.path!)
          : p.isWithin(cache, from)
          ? null
          : p.dirname(from),
      suggestedName: '$name${ProjectFile.extension}',
      confirmButtonText: l.save,
    );
    if (location == null) return null;
    return isProjectPath(location.path) ? location.path : '${location.path}${ProjectFile.extension}';
  }

  /// Android has no "Save as" picker that gives a path to keep saving into:
  /// the project goes into the program's own folder under a name the user
  /// gives ([suggested] first); the recent projects list it.
  Future<String?> _askAndroidProjectPath(String suggested) async {
    final l = context.l10n;
    final field = TextEditingController(text: safeFileStem(suggested));
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.projectNameTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: field,
              autofocus: true,
              decoration: InputDecoration(labelText: l.projectNameTitle),
              onSubmitted: (v) => Navigator.pop(context, v),
            ),
            const SizedBox(height: 8),
            Text(l.projectNameHelp, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, field.text), child: Text(l.save)),
        ],
      ),
    );
    field.dispose();
    final stem = safeFileStem((name ?? '').trim());
    if (name == null || stem.isEmpty) return null;
    final dir = ref.read(servicesProvider).paths.projects..createSync(recursive: true);
    // Another project of that name is not written over.
    var path = p.join(dir.path, '$stem${ProjectFile.extension}');
    for (var n = 2; File(path).existsSync() && path != ref.read(projectProvider).path; n++) {
      path = p.join(dir.path, '$stem ($n)${ProjectFile.extension}');
    }
    return path;
  }

  /// Opens a project ([path], or one the user picks) instead of the open
  /// pages.
  Future<void> _openProject([String? path]) async {
    final l = context.l10n;
    path ??= (await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: l.projectFileType, extensions: [ProjectFile.extension.substring(1)]),
      ],
    ))?.path;
    if (path == null || !mounted || !await _settleUnsaved() || !mounted) return;
    // Android gives a copy in the cache for a file picked elsewhere: it goes
    // into the program's projects, so saving it keeps working.
    final projects = ref.read(servicesProvider).paths.projects;
    if (Platform.isAndroid && !p.isWithin(projects.path, path)) {
      projects.createSync(recursive: true);
      final stem = p.basenameWithoutExtension(path);
      var to = p.join(projects.path, '$stem${ProjectFile.extension}');
      for (var n = 2; File(to).existsSync(); n++) {
        to = p.join(projects.path, '$stem ($n)${ProjectFile.extension}');
      }
      try {
        path = (await File(path).copy(to)).path;
      } on FileSystemException {
        // Opened where it is then.
      }
    }
    final notifier = ref.read(projectProvider.notifier);
    try {
      await _withProgress(l.openingProject, (_) => notifier.open(path!));
    } on Object catch (e, st) {
      ref.read(servicesProvider).appLog.error('project_open_failed', e, st);
      if (!mounted) return;
      final why = switch (e) {
        ProjectFormatException(newerVersion: true) => l.projectNewer,
        ProjectFormatException(:final message) when message.contains('damaged') => l.projectDamaged,
        ProjectFormatException() => l.projectNotProject,
        FileSystemException(osError: null) => l.fileNotFound,
        FileSystemException(:final osError) => osError!.message,
        _ => '$e',
      };
      _snack(l.projectOpenFailed(why));
    }
  }

  /// After a crash: offers the copy of the unsaved work.
  Future<void> _offerRecovery() async {
    final notifier = ref.read(projectProvider.notifier);
    final recovery = notifier.findRecovery();
    if (recovery == null || !mounted || ref.read(workspaceProvider).pages.isNotEmpty) return;
    final l = context.l10n;
    final locale = Localizations.localeOf(context).toString();
    final when = recovery.saved == null ? '' : DateFormat.yMd(locale).add_Hm().format(recovery.saved!);
    final restore = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.restore),
        title: Text(l.recoveryTitle),
        content: Text(l.recoveryBody('${recovery.pages}', when)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.recoveryDiscard)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.recoveryRestore)),
        ],
      ),
    );
    if (!mounted) return;
    if (restore != true) {
      await notifier.discardRecovery();
      return;
    }
    try {
      await _withProgress(l.openingProject, (_) => notifier.restoreRecovery());
      if (mounted) _snack(l.recoveryRestored);
    } on Object catch (e, st) {
      ref.read(servicesProvider).appLog.error('recovery_restore_failed', e, st);
      if (mounted) _snack(l.projectOpenFailed('$e'));
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _gpuFallbackSub.cancel();
    _lifecycle.dispose();
    WidgetsBinding.instance.removeObserver(_memory);
    _memory.stop();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    _gpuFallbackSub = gpuFallbacks.stream.listen(_onGpuFallback);
    _lifecycle;
    WidgetsBinding.instance.addObserver(_memory);
    _memory.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        applyAutoLevel(
          ref.read(settingsProvider),
          ref.read(settingsProvider.notifier).change,
          ref.read(servicesProvider).registry,
        ),
      );
    });
    final section = ref.read(settingsOnStartProvider);
    if (section != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openSettings(
          SettingsSection.values.asNameMap()[section == 'tools' ? 'ocr' : section] ?? SettingsSection.general,
        ),
      );
    }
    final inputs = ref.read(initialInputsProvider);
    if (ref.read(screenOnStartProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(enterScreenMode(context, ref)));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await showLastCrash(context, ref);
      if (!mounted) return;
      // A crash in incognito: its work restored or removed, not offered as
      // the usual copy.
      if (!await offerIncognitoCrash(context, ref) && mounted) await _offerRecovery();
      // A new install: the mini guide, unless started to do something
      // (files to open, the Screen Translator).
      if (inputs.isEmpty && !ref.read(screenOnStartProvider) && mounted) {
        // The language first (a new install), then the guide in it.
        await maybeAskLanguage(context, ref);
        if (mounted) await maybeShowOnboardingGuide(context, ref);
      }
      if (inputs.isEmpty || !mounted) return;
      await _open(inputs);
      if (mounted && ref.read(translateOnStartProvider)) await _translate();
    });
  }

  late final StreamSubscription<GpuFallback> _gpuFallbackSub;

  /// Models that failed on the graphics card since the notice was closed.
  final _gpuFailedModels = <String>{};

  /// A model failed on the graphics card and went on on the processor: a
  /// notice that stays until it is closed.
  void _onGpuFallback(GpuFallback f) {
    if (!mounted || f.speedTest) return;
    final l = context.l10n;
    _gpuFailedModels.add(modelFileLabel(l, f.model));
    final messenger = ScaffoldMessenger.of(context);
    void close() {
      _gpuFailedModels.clear();
      messenger.hideCurrentMaterialBanner();
    }

    messenger
      ..removeCurrentMaterialBanner()
      ..showMaterialBanner(
        MaterialBanner(
          leading: const Icon(Icons.warning_amber_rounded),
          content: Text('${l.gpuFallback(_gpuFailedModels.join(', '))}\n${l.gpuFallbackHint}'),
          actions: [
            TextButton(
              onPressed: () async {
                final zip = await ref.read(servicesProvider).buildBugReport(note: 'GPU fallback: ${f.reason}');
                if (mounted) {
                  _snack(
                    l.bugReportDone(zip.path),
                    action: SnackBarAction(
                      label: Platform.isAndroid ? l.saveCopy : l.showInFolder,
                      onPressed: () => showInExplorer(zip.path),
                    ),
                  );
                }
              },
              child: Text(l.bugReport),
            ),
            TextButton(
              onPressed: () {
                ref.read(settingsProvider.notifier).change((s) => s.useGpu = false);
                close();
              },
              child: Text(l.gpuTurnOff),
            ),
            TextButton(onPressed: close, child: Text(l.close)),
          ],
        ),
      );
  }

  /// [replace]: the message shown now goes at once (quick key actions).
  void _snack(String text, {SnackBarAction? action, bool replace = false}) {
    final messenger = ScaffoldMessenger.of(context);
    if (replace) messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(text), action: action, showCloseIcon: true));
  }

  /// Opens [paths] as pages at [at] (the end by default); [open] goes to the
  /// first one. A project among them is opened instead.
  Future<void> _open(List<String> paths, {int? at, bool open = false}) async {
    if (paths.isEmpty) return;
    final project = paths.where(isProjectPath).firstOrNull;
    if (project != null) {
      await _openProject(project);
      return;
    }
    final l = context.l10n;
    final outcome = await ref
        .read(workspaceProvider.notifier)
        .addInputs(
          paths,
          at: at,
          open: open,
          chooseRepeats: (repeats) async => mounted ? showRepeatsDialog(context, repeats) : const {},
        );
    if (!mounted) return;
    if (outcome.repeatsLeft > 0) _snack(l.repeatsLeft('${outcome.repeatsLeft}'));
    for (final e in outcome.errors.entries) {
      final why = switch (e.value) {
        ArchiveToolMissingException() => Platform.isAndroid ? l.needsArchiveToolPhone : l.needsArchiveTool,
        ArchivePasswordException() => l.archivePassword,
        final other => '$other',
      };
      _snack(l.importFailed(p.basename(e.key), why));
    }
    for (final MapEntry(key: name, value: notices) in outcome.notices.entries) {
      for (final n in notices) {
        _snack(switch (n) {
          PsdForeign() => l.psdImportForeign(name),
          PsdUnsupported(:final features) => l.psdImportUnsupported(
            name,
            [
              for (final f in features)
                switch (f) {
                  'smart objects' => l.psdFeatureSmartObjects,
                  'masks' => l.psdFeatureMasks,
                  'clipping masks' => l.psdFeatureClipping,
                  'adjustment layers' => l.psdFeatureAdjustments,
                  'blend modes' => l.psdFeatureBlendModes,
                  'layer opacity' => l.psdFeatureOpacity,
                  _ => f,
                },
            ].join(', '),
          ),
        });
      }
    }
    if (outcome.skipped.isNotEmpty) _snack(l.skippedFiles(outcome.skipped.map(p.basename).join(', ')));
    if (outcome.added == 0 && outcome.errors.isEmpty && outcome.skipped.isEmpty && outcome.repeatsLeft == 0) {
      _snack(l.noPagesFound);
    }
  }

  /// Ctrl+V: copied files or a copied picture become pages at [at] (the end
  /// by default); a pasted picture is opened.
  Future<void> _paste({int? at}) async {
    final l = context.l10n;
    switch (readClipboardPages()) {
      case ClipboardFiles(:final paths):
        await _open(paths, at: at);
      case final ClipboardPicture picture:
        String two(int n) => n.toString().padLeft(2, '0');
        final t = DateTime.now();
        final name = l.pastedPageName(
          '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}-${two(t.minute)}-${two(t.second)}',
        );
        final dir = Directory(p.join(ref.read(workspaceProvider.notifier).sessionDir.path, 'pasted'));
        var file = File(p.join(dir.path, '$name.png'));
        for (var n = 2; file.existsSync(); n++) {
          file = File(p.join(dir.path, '$name ($n).png'));
        }
        try {
          final png = await _pngInBackground(picture);
          await dir.create(recursive: true);
          await file.writeAsBytes(png);
        } catch (e) {
          if (mounted) _snack(l.importFailed(p.basename(file.path), '$e'));
          return;
        }
        if (mounted) await _open([file.path], at: at, open: true);
      case null:
        _snack(l.pasteNothing);
    }
  }

  /// Ctrl+V in the pictures tool: the picture of the clipboard (or its
  /// first picture file) is laid on the current page.
  Future<void> _pastePicture() async {
    final l = context.l10n;
    String? error;
    switch (readClipboardPages()) {
      case ClipboardFiles(:final paths):
        final file = paths.where((f) => pictureTypes.contains(p.extension(f).toLowerCase().replaceFirst('.', '')));
        if (file.isEmpty) {
          _snack(l.pasteNoPicture);
          return;
        }
        error = await layPicture(ref, source: file.first);
      case final ClipboardPicture picture:
        try {
          error = await layPicture(ref, png: await _pngInBackground(picture));
        } catch (e) {
          error = '$e';
        }
      case null:
        _snack(l.pasteNoPicture);
        return;
    }
    if (error != null && mounted) _snack(l.pictureUnreadable(error));
  }

  /// The file window; the pages go to [at] (the end by default).
  Future<void> _pickFiles({int? at}) async {
    final files = await openFiles(
      acceptedTypeGroups: [
        XTypeGroup(
          label: context.l10n.supportedFormats,
          extensions: [
            for (final e in [
              ...imageExtensions,
              ...archiveExtensions,
              ...pdfExtensions,
              ...psdExtensions,
              ProjectFile.extension,
            ])
              e.substring(1),
          ],
        ),
      ],
    );
    await _open([for (final f in files) f.path], at: at);
  }

  Future<void> _pickFolder() async {
    if (Platform.isAndroid) return _pickAndroidFolder();
    final dir = await getDirectoryPath();
    if (dir != null) await _open([dir]);
  }

  /// Android gives no path a program may read for a chosen folder: its files
  /// are copied into the program's cache (under the folder's name, which
  /// names the chapter) and opened from there.
  Future<void> _pickAndroidFolder() async {
    final l = context.l10n;
    final UserPlace? place;
    try {
      place = await pickUserFolder();
    } on PlatformException catch (e) {
      if (mounted) _snack(l.openFailed(e.message ?? e.code));
      return;
    }
    if (place == null || !mounted) return;
    final dir = p.join(
      ref.read(servicesProvider).paths.cache.path,
      'opened',
      '${DateTime.now().millisecondsSinceEpoch}',
      safeFileStem(place.name).isEmpty ? 'folder' : safeFileStem(place.name),
    );
    try {
      await _withProgress(l.openingFolder, (_) => copyFromUserFolder(place!, dir));
    } on PlatformException catch (e) {
      if (mounted) _snack(l.openFailed(e.message ?? e.code));
      return;
    }
    if (mounted) await _open([dir]);
  }

  /// The chat buttons: [mode] through a chat for the selected pages.
  Future<void> _chat(ExchangeMode mode) => ref
      .read(stepsProvider.notifier)
      .run(
        mode == ExchangeMode.recognize ? ManualStep.recognize : ManualStep.translate,
        DialogBatchUi(context),
        chat: mode,
      );

  /// Android: the exchanges are in the program's own folder, which the
  /// system's picker does not show (and a folder it gives is no path): a
  /// list of them, the newest first.
  Future<String?> _pickExchangeFolder(String root) async {
    final dirs = Directory(root).existsSync()
        ? (Directory(root).listSync().whereType<Directory>().toList()
            ..sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified)))
        : <Directory>[];
    final l = context.l10n;
    if (dirs.isEmpty) {
      _snack(l.chatNotExchangeFolder);
      return null;
    }
    return showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(l.chatMenuFolder),
        children: [
          for (final d in dirs)
            SimpleDialogOption(onPressed: () => Navigator.pop(c, d.path), child: Text(p.basename(d.path))),
        ],
      ),
    );
  }

  /// Opens the folder of an earlier exchange to paste the chat's answer.
  Future<void> _chatFolder() async {
    final l = context.l10n;
    final root = p.join(ref.read(servicesProvider).paths.root.path, 'exchange');
    final dir = Platform.isAndroid ? await _pickExchangeFolder(root) : await getDirectoryPath(initialDirectory: root);
    if (dir == null || !mounted) return;
    final folder = Directory(dir);
    // Where it stood (answers taken, the parts); an exchange in parts has no
    // folder of its own pictures, only its parts and this.
    final draft = await ExchangeDraft.read(folder);
    ExchangeManifest? manifest;
    try {
      manifest = await ExchangeManifest.read(folder);
    } on Object {
      manifest = null;
    }
    if (!mounted) return;
    if (manifest == null && (draft == null || draft.parts.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.chatNotExchangeFolder)));
      return;
    }
    await showExchangeDialog(
      context,
      manifest != null
          ? ExchangeRequest(pageIds: manifest.pages.keys.toList(), mode: manifest.mode)
          : ExchangeRequest(pageIds: [for (final part in draft!.parts) ...part], mode: draft.mode),
      existing: manifest,
      draft: draft,
      root: folder,
    );
  }

  /// "Translate all", or only the picked pages ([selectedOnly]; by default
  /// as chosen under the button's arrow).
  Future<void> _translate({bool? selectedOnly}) async {
    final l = context.l10n;
    BatchReport? lastReport() => switch (ref.read(batchProvider)) {
      BatchIdle(:final last) => last,
      _ => null,
    };
    final before = lastReport();
    final picked = ref.read(workspaceProvider).selectedPages;
    final only = (selectedOnly ?? ref.read(settingsProvider).translateSelected) && picked.length > 1;
    await ref.read(batchProvider.notifier).run(DialogBatchUi(context), only: only ? picked : null);
    if (!mounted) return;
    final report = lastReport();
    // Not run (cancelled before starting): no report of an earlier run.
    if (report == null || identical(report, before)) return;
    if (report.skipped.isNotEmpty ||
        report.unread.isNotEmpty ||
        report.cancelled ||
        report.exportDirs.isNotEmpty ||
        report.thinkingTokens > 0) {
      await showBatchReport(context, report);
    } else {
      _snack(l.reportSummary('${report.done}', '${report.total}', formatDuration(report.duration)));
    }
  }

  /// The Export window, then the files.
  Future<void> _export() async {
    final l = context.l10n;
    final ws = ref.read(workspaceProvider);
    final done = [
      for (final page in ws.pages)
        if (page.isDone) page,
    ];
    if (done.isEmpty) {
      _snack(l.nothingToExport);
      return;
    }
    final current = ws.currentPage;
    final choice = await showExportDialog(
      context,
      initial: ref.read(settingsProvider).export.forWindow,
      pageCount: done.length,
      chapters: chapterCount(done),
      currentAvailable: current != null && current.isDone,
      hasSevenZip: findSevenZip() != null,
      webtoon: ws.webtoon,
      allCount: ws.pages.length,
      doneIndexes: {
        for (final (i, page) in ws.pages.indexed)
          if (page.isDone) i,
      },
      picked: ws.selectedPages.length < 2
          ? ''
          : pageNumbersText([
              for (final (i, page) in ws.pages.indexed)
                if (ws.selectedPages.contains(page.id)) i,
            ]),
      onExportText: () => showTextExportDialog(context),
    );
    if (choice == null || !mounted) return;
    // Not remembered: the window opens with the defaults next time.
    await ref
        .read(settingsProvider.notifier)
        .change((s) => s.export = choice.settings.remember ? choice.settings : s.export.copyWith(remember: false));
    final numbers = choice.numbers;
    final pages = choice.currentOnly
        ? [current!]
        : numbers != null
        ? [
            for (final (i, page) in ws.pages.indexed)
              if (numbers.contains(i)) page,
          ]
        : done;
    // Pages are joined or cut again only as a webtoon strip.
    final options = (ws.webtoon ? choice.settings : choice.settings.copyWith(strip: StripExport.pages)).options;
    final split = options.byChapter && chapterCount(pages) > 1;
    final chapter = chapterOf(pages.first);
    final book =
        ref.read(projectProvider).name ??
        (chapter.isNotEmpty ? chapter : (choice.currentOnly ? p.basenameWithoutExtension(pages.first.name) : 'comic'));
    String? target;
    // Android: the place is chosen through the system's picker, the files
    // are made in a folder of ours and copied there (a path in the shared
    // storage cannot be written: "Operation not permitted").
    UserPlace? place;
    Directory? staging;
    if (Platform.isAndroid) {
      final folder = options.container == ExportContainer.folder || split;
      final name = '${safeFileStem(book)}${options.container.extension}';
      try {
        place = folder ? await pickUserFolder() : await pickUserFile(name);
      } on PlatformException catch (e) {
        if (mounted) _snack(l.exportFailed(e.message ?? e.code));
        return;
      }
      if (place == null || !mounted) return;
      staging = Directory(
        p.join(ref.read(servicesProvider).paths.cache.path, 'export-${DateTime.now().millisecondsSinceEpoch}'),
      )..createSync(recursive: true);
      target = folder ? staging.path : p.join(staging.path, name);
    } else if (options.container == ExportContainer.folder || split) {
      target = await getDirectoryPath(confirmButtonText: l.export);
    } else {
      final ext = options.container.extension;
      final location = await getSaveLocation(
        acceptedTypeGroups: [
          XTypeGroup(label: ext.substring(1).toUpperCase(), extensions: [ext.substring(1)]),
        ],
        suggestedName: '${safeFileStem(book)}$ext',
        confirmButtonText: l.export,
      );
      target = location == null
          ? null
          : location.path.toLowerCase().endsWith(ext)
          ? location.path
          : '${location.path}$ext';
    }
    if (target == null || !mounted) return;
    final ids = [for (final page in pages) page.id];
    ExportResult result;
    try {
      result = await _withProgress(
        options.translated ? l.drawingPages : l.exportingPages,
        (progress) => exportOpenPages(ref.read, ids, options, target!, bookName: book, onProgress: progress),
      );
      if (place != null) {
        await copyIntoUserPlace(place, place.folder ? staging!.path : target);
        // Told by the chosen place's name: the files of ours go.
        result = ExportResult([place.name], result.pages, complete: result.complete);
      }
    } catch (e, st) {
      ref.read(servicesProvider).appLog.error('export_failed', e, st, {'container': options.container.name});
      if (place != null) await dropUserFile(place);
      if (mounted) {
        _snack(switch (e) {
          ArchiveToolMissingException() => l.exportNeeds7zip,
          FileSystemException(:final osError, :final message) => l.exportFailed(osError?.message ?? message),
          PlatformException(:final message, :final code) => l.exportFailed(message ?? code),
          _ => l.exportFailed('$e'),
        });
      }
      return;
    } finally {
      if (staging != null) {
        try {
          staging.deleteSync(recursive: true);
        } on FileSystemException {
          // The cache is cleared later.
        }
      }
    }
    ref.read(servicesProvider).appLog.info('exported', {
      'container': options.container.name,
      'pages': result.pages,
      'files': result.outputs.length,
    });
    // A page without the picture asked for (not cleaned, say) is not in the
    // files: it is neither told saved nor taken out of the project.
    final saved = [
      for (final id in ids)
        if (result.complete.contains(id)) id,
    ];
    final left = ids.length - saved.length;
    if (saved.isEmpty) {
      if (mounted) _snack(l.exportNothingWritten);
      return;
    }
    if (options.translated) ref.read(workspaceProvider.notifier).markExported(saved);
    if (choice.removeFromProject) ref.read(workspaceProvider.notifier).removePages(saved.toSet());
    if (mounted) {
      final shown = result.outputs.length == 1 ? result.outputs.single : target;
      _snack(switch ((choice.removeFromProject, left > 0)) {
        (true, true) => l.exportSavedRemovedLeft(shown, '${saved.length}', '$left'),
        (true, false) => l.exportSavedRemoved(shown, '${saved.length}'),
        (false, true) => l.exportSavedLeftOut(shown, '$left'),
        (false, false) => l.exportSaved(shown),
      }, action: place != null ? null : SnackBarAction(label: l.showInFolder, onPressed: () => showInExplorer(shown)));
    }
  }

  /// Runs [work] behind a dialog with its progress (done of total).
  Future<T> _withProgress<T>(String label, Future<T> Function(void Function(int done, int total) progress) work) async {
    final value = ValueNotifier<double?>(null);
    final dialog = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label),
              const SizedBox(height: 12),
              ValueListenableBuilder(
                valueListenable: value,
                builder: (_, v, _) => LinearProgressIndicator(value: v),
              ),
            ],
          ),
        ),
      ),
    );
    try {
      return await work((done, total) => value.value = total == 0 ? null : done / total);
    } finally {
      if (mounted) Navigator.of(context).pop();
      await dialog;
      value.dispose();
    }
  }

  /// Closes the pages (and the project), after saving or asking.
  Future<void> _closeAll() async {
    if (await _settleUnsaved()) ref.read(workspaceProvider.notifier).clear();
  }

  /// [body] with the settings panel on the right while it is open.
  Widget _withSettingsPanel(Widget body) {
    final section = ref.watch(settingsPanelProvider);
    if (section == null) return body;
    // A phone: the settings take the place of the page.
    if (isPhoneLayout(context)) return SettingsScreen(key: ValueKey(section), initial: section, panel: true);
    return LayoutBuilder(
      builder: (context, c) => Row(
        children: [
          Expanded(child: body),
          const VerticalDivider(width: 1),
          SizedBox(
            width: (c.maxWidth * 0.36).clamp(420.0, 600.0),
            child: SettingsScreen(key: ValueKey(section), initial: section, panel: true),
          ),
        ],
      ),
    );
  }

  void _openSettings([SettingsSection section = SettingsSection.general]) => openSettings(context, ref, section);

  /// When Back was last pressed with nothing to close (a second press soon
  /// after leaves the program).
  DateTime? _backAt;

  /// The system's Back (Android) on the main screen: first an open menu
  /// closes, then the tools opened over the page fold, then the program closes: asking about unsaved work,
  /// or, with nothing unsaved, on a second press.
  Future<void> _onBack() async {
    if (closeOpenMenus(context)) return;
    if (isPhoneLayout(context) && !panelHidden(ref, Panels.tools, context)) {
      togglePanel(ref, Panels.tools, context);
      return;
    }
    final unsaved = ref.read(workspaceProvider).pages.isNotEmpty && ref.read(projectProvider).dirty;
    if (!unsaved && !ref.read(incognitoProvider)) {
      final now = DateTime.now();
      if (_backAt == null || now.difference(_backAt!) > const Duration(seconds: 2)) {
        _backAt = now;
        _snack(context.l10n.backAgainToExit, replace: true);
        return;
      }
    }
    if (await _confirmExit() == AppExitResponse.exit) await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_onBack());
    },
    child: _body(context),
  );

  Widget _body(BuildContext context) {
    ref.listen(screenRequestProvider, (_, request) {
      if (request == null) return;
      switch (request.$1) {
        case ScreenRequest.start:
          Navigator.of(context).popUntil((r) => r.isFirst);
          unawaited(enterScreenMode(context, ref));
        case ScreenRequest.settings:
          Navigator.of(context).popUntil((r) => r.isFirst);
          _openSettings(SettingsSection.screen);
        case ScreenRequest.recognition:
          Navigator.of(context).popUntil((r) => r.isFirst);
          _openSettings(SettingsSection.screenRead);
        case ScreenRequest.history:
          Navigator.of(context).popUntil((r) => r.isFirst);
          _openSettings(SettingsSection.screenHistory);
      }
    });
    final l = context.l10n;
    final ws = ref.watch(workspaceProvider);
    final running = ref.watch(batchProvider) is BatchRunning;
    final project = ref.watch(projectProvider);
    final title = ws.pages.isEmpty
        ? AppInfo.name
        : '${project.name ?? context.l10n.untitledProject}${project.dirty ? ' *' : ''} — ${AppInfo.name}';
    if (title != _title) {
      _title = title;
      setWindowTitle(title);
    }
    return Focus(
      autofocus: true,
      child: DropTarget(
        onDragEntered: (_) => setState(() => _dragging = true),
        onDragExited: (_) => setState(() => _dragging = false),
        onDragDone: (d) {
          setState(() => _dragging = false);
          _open([for (final f in d.files) f.path]);
        },
        child: Scaffold(
          body: Stack(
            children: [
              Column(
                children: [
                  _TopBar(
                    onOpenFiles: _pickFiles,
                    onOpenFolder: _pickFolder,
                    onOpenProject: _openProject,
                    onSaveProject: () => _saveProject(),
                    onSaveProjectAs: () => _saveProject(asNew: true),
                    onTranslate: _translate,
                    onChat: _chat,
                    onChatFolder: _chatFolder,
                    onExport: _export,
                    onCloseAll: _closeAll,
                    onSettings: _openSettings,
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: _withSettingsPanel(
                      ws.pages.isEmpty
                          ? HomeView(
                              onOpenFiles: _pickFiles,
                              onOpenFolder: _pickFolder,
                              onOpenProject: _openProject,
                              busy: ws.importing,
                            )
                          : ref.watch(pageGridOpenProvider)
                          ? PageGrid(
                              onAddAt: running ? null : (i) => _pickFiles(at: i),
                              onPasteAt: running ? null : (i) => _paste(at: i),
                            )
                          : isPhoneLayout(context)
                          ? _PhonePanes(
                              pages: PageList(
                                onAdd: running ? null : _pickFiles,
                                onAddAt: running ? null : (i) => _pickFiles(at: i),
                                onPasteAt: running ? null : (i) => _paste(at: i),
                              ),
                              text: ref.watch(translationReviewProvider)
                                  ? const Column(
                                      children: [
                                        Expanded(child: TranslationReviewPanel()),
                                        Expanded(flex: 2, child: TextPanel()),
                                      ],
                                    )
                                  : const TextPanel(),
                            )
                          : LayoutBuilder(
                              builder: (context, c) => Row(
                                children: [
                                  if (panelHidden(ref, Panels.pages))
                                    FoldedSidePanel(Panels.pages, label: l.panelPages)
                                  else
                                    SizedBox(
                                      width: c.maxWidth < 1200 ? 200 : 230,
                                      child: PageList(
                                        onAdd: running ? null : _pickFiles,
                                        onAddAt: running ? null : (i) => _pickFiles(at: i),
                                        onPasteAt: running ? null : (i) => _paste(at: i),
                                      ),
                                    ),
                                  const VerticalDivider(width: 1),
                                  const Expanded(child: PageViewer()),
                                  // The settings panel takes the place of the text.
                                  if (ref.watch(settingsPanelProvider) == null) ...[
                                    if (ref.watch(translationReviewProvider))
                                      _ResizableTextPanel(
                                        room: c.maxWidth,
                                        child: const Column(
                                          children: [
                                            Expanded(child: TranslationReviewPanel()),
                                            Expanded(flex: 2, child: TextPanel()),
                                          ],
                                        ),
                                      )
                                    else if (panelHidden(ref, Panels.text)) ...[
                                      const VerticalDivider(width: 1),
                                      FoldedSidePanel(Panels.text, label: l.textPanel),
                                    ] else
                                      _ResizableTextPanel(room: c.maxWidth, child: const TextPanel()),
                                  ],
                                ],
                              ),
                            ),
                    ),
                  ),
                  const Divider(height: 1),
                  const _StatusBar(),
                ],
              ),
              if (_dragging)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                      alignment: Alignment.center,
                      child: Icon(Icons.file_download_outlined, size: 96, color: Theme.of(context).colorScheme.primary),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static final _arrows = {
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
  };

  /// Shortcuts work wherever the focus is, but only on this screen (not in
  /// the settings or under a dialog).
  bool _onHardwareKey(KeyEvent e) => mounted && (ModalRoute.of(context)?.isCurrent ?? true) && _onKey(e);

  /// Keyboard shortcuts of the window (original `app/shortcuts.py` plus the
  /// tools), with the keys chosen in the settings. Keys without Ctrl or Alt
  /// do nothing while a text field has the focus, so typing is never taken
  /// over.
  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return false;
    final focus = FocusManager.instance.primaryFocus?.context;
    final typing = focus?.findAncestorWidgetOfExactType<EditableText>() != null;
    final action = KeyBindings.of(ref.read(settingsProvider)).actionFor(e, typing: typing);
    if (action == null) return false;
    // A focused slider moves with the arrows.
    if (_arrows.contains(e.logicalKey) && focus?.findAncestorWidgetOfExactType<Slider>() != null) return false;
    final ws = ref.read(workspaceProvider.notifier);
    final state = ref.read(workspaceProvider);
    final running = ref.read(batchProvider) is BatchRunning;
    final busy = running || ref.read(stepsProvider).running;
    final editor = ref.read(editorProvider.notifier);
    void tool(EditorTool t) {
      if (state.pages.isNotEmpty) editor.setTool(t);
    }

    void brushBy(double sign) {
      if (state.pages.isEmpty) return;
      final size = ref.read(editorProvider).currentBrushSize;
      editor.setCurrentBrushSize(size + sign * math.max(1.0, size * 0.15));
    }

    switch (action) {
      case ShortcutAction.open:
        if (!running) _pickFiles();
      case ShortcutAction.paste:
        if (running || state.importing) return false;
        // The pictures tool: a picture onto the page, not a new page.
        if (ref.read(editorProvider).tool == EditorTool.pictures && state.pages.isNotEmpty) {
          _pastePicture();
        } else {
          _paste();
        }
      case ShortcutAction.save || ShortcutAction.saveAs:
        if (state.pages.isNotEmpty) _saveProject(asNew: action == ShortcutAction.saveAs);
      case ShortcutAction.translateAll:
        if (!busy && state.pages.isNotEmpty) _translate();
      case ShortcutAction.find:
        // With the settings panel open: a setting is looked for.
        if (ref.read(settingsPanelProvider) != null) {
          ref.read(settingsSearchRequestProvider.notifier).request();
        } else if (state.pages.isNotEmpty) {
          ref.read(findOpenProvider.notifier).set(true);
        }
      case ShortcutAction.undo || ShortcutAction.redo:
        if (busy) return false;
        action == ShortcutAction.undo ? ws.undo() : ws.redo();
      case ShortcutAction.help:
        showShortcuts(context);
      case ShortcutAction.previousPage:
        ws.select(state.current - 1);
      case ShortcutAction.nextPage:
        ws.select(state.current + 1);
      case ShortcutAction.deselect:
        // Esc drops the selection of the drawing tool first.
        if (ref.read(selectionProvider) != null) {
          ref.read(selectionProvider.notifier).clear();
          return true;
        }
        // Then it leaves "As it will be".
        if (ref.read(editorProvider).preview) {
          editor.togglePreview();
          return true;
        }
        // Then it drops the pieces picked for "Fit to letters".
        if (ref.read(editorProvider).fitPicks.isNotEmpty) {
          editor.clearFitPicks();
          return true;
        }
        if (state.selectedBlock == null) return false;
        ws.selectBlock(null);
      case ShortcutAction.pan:
        tool(EditorTool.pan);
      case ShortcutAction.boxes:
        tool(EditorTool.boxes);
      case ShortcutAction.text:
        tool(EditorTool.text);
      case ShortcutAction.brush:
        tool(EditorTool.brush);
      case ShortcutAction.eraser:
        tool(EditorTool.eraser);
      case ShortcutAction.fitMask:
        tool(EditorTool.fit);
      case ShortcutAction.pipette:
        tool(EditorTool.pick);
      case ShortcutAction.draw:
        tool(EditorTool.draw);
      case ShortcutAction.pictures:
        tool(EditorTool.pictures);
      case ShortcutAction.peekOriginal:
        // Shown by the page while the key is held (see PageCanvas).
        return state.pages.isNotEmpty;
      case ShortcutAction.preview:
        if (state.pages.isEmpty) return false;
        editor.togglePreview();
      case ShortcutAction.brushSmaller:
        brushBy(-1);
      case ShortcutAction.brushLarger:
        brushBy(1);
      case ShortcutAction.copyLook:
        // The look of the selected bubble, for Ctrl+Shift+V on others.
        final b = state.selected;
        if (b == null) return false;
        ref.read(copiedLookProvider.notifier).set(b.style ?? const BlockStyle());
        _snack(context.l10n.lookCopied('${state.selectedBlock! + 1}'), replace: true);
      case ShortcutAction.pasteLook:
        final look = ref.read(copiedLookProvider);
        final which = state.blockSelection;
        if (busy || which.isEmpty) return false;
        if (look == null) {
          _snack(context.l10n.lookNothingCopied, replace: true);
          return true;
        }
        final names = ref.read(settingsProvider).lookParts;
        final parts = names == null ? LookPart.usual : LookPart.parseAll(names);
        ws.styleBlocks(which, (s, _) => s.withPartsOf(look, parts));
        _snack(context.l10n.lookPasted('${which.length}'), replace: true);
      case ShortcutAction.deleteBox:
        // The pictures tool: the selected picture.
        final picture = ref.read(pictureSelectionProvider.notifier).of(state.currentPage?.id);
        if (ref.read(editorProvider).tool == EditorTool.pictures && picture != null && !busy) {
          ws.removePicture(state.currentPage!.id, picture);
          ref.read(pictureSelectionProvider.notifier).clear();
          return true;
        }
        // The picked bubbles all go; else the selected one.
        final which = state.blockSelection;
        if (busy || which.isEmpty) return false;
        ws.deleteBlocks(which);
      case ShortcutAction.navigator:
        if (state.pages.isEmpty) return false;
        ref.read(settingsProvider.notifier).change((s) => s.showNavigator = !s.showNavigator);
      // On every screen: see ComicTranslateApp.
      case ShortcutAction.fullScreen:
        return false;
    }
    return true;
  }
}

/// "Translate all | ▾": the arrow chooses between all pages and only the
/// picked ones (the owner's idea); the choice stays on the button.
class _TranslateButton extends ConsumerWidget {
  const _TranslateButton({required this.enabled, required this.compact, required this.onTranslate});

  final bool enabled;

  /// A narrow window: a short label, the whole one in the tooltip.
  final bool compact;
  final void Function({bool? selectedOnly}) onTranslate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final ws = ref.watch(workspaceProvider);
    final picked = ws.selectedPages.length > 1 ? ws.selectedPages.length : 0;
    final selectedOnly = ref.watch(settingsProvider.select((s) => s.translateSelected)) && picked > 0;
    final pages = selectedOnly ? ws.stepPages : ws.pages;
    final label = selectedOnly
        ? l.translateSelected('$picked')
        : pages.isNotEmpty && pages.every((p) => p.isComplete)
        ? l.translateAgain
        : l.translateAll;
    const round = Radius.circular(20);
    void choose(bool only) {
      ref.read(settingsProvider.notifier).change((s) => s.translateSelected = only);
      onTranslate(selectedOnly: only);
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(left: round)),
          ),
          onPressed: enabled ? () => onTranslate(selectedOnly: selectedOnly) : null,
          icon: const Icon(Icons.translate),
          label: Tooltip(
            message: [
              label,
              l.modelForOcr(selectedEngineLabel(context, ref, reader: true)),
              l.modelForTranslation(selectedEngineLabel(context, ref, reader: false)),
            ].join('\n'),
            child: Text(compact ? (selectedOnly ? l.translateShortCount('$picked') : l.translateShort) : label),
          ),
        ),
        const SizedBox(width: 2),
        MenuAnchor(
          alignmentOffset: const Offset(-200, 4),
          menuChildren: [
            MenuItemButton(
              leadingIcon: const Icon(Icons.translate),
              onPressed: () => choose(false),
              child: Text(l.translateAllPages),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.checklist),
              onPressed: picked > 0 ? () => choose(true) : null,
              child: Text(l.translateSelected('$picked')),
            ),
            if (picked == 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: Text(l.translateSelectedHint, style: Theme.of(context).textTheme.bodySmall),
                ),
              ),
          ],
          builder: (context, menu, _) => Tooltip(
            message: l.translateWhich,
            child: FilledButton(
              style: FilledButton.styleFrom(
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: round)),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(36, 40),
              ),
              onPressed: enabled ? () => menu.isOpen ? menu.close() : menu.open() : null,
              child: const Icon(Icons.arrow_drop_down),
            ),
          ),
        ),
      ],
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({
    required this.onOpenFiles,
    required this.onOpenFolder,
    required this.onOpenProject,
    required this.onSaveProject,
    required this.onSaveProjectAs,
    required this.onTranslate,
    required this.onChat,
    required this.onChatFolder,
    required this.onExport,
    required this.onCloseAll,
    required this.onSettings,
  });

  final VoidCallback onOpenFiles;
  final VoidCallback onOpenFolder;
  final void Function([String? path]) onOpenProject;
  final VoidCallback onSaveProject;
  final VoidCallback onSaveProjectAs;
  final void Function({bool? selectedOnly}) onTranslate;
  final void Function(ExchangeMode mode) onChat;
  final VoidCallback onChatFolder;
  final VoidCallback onExport;
  final VoidCallback onCloseAll;
  final void Function([SettingsSection section]) onSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final ws = ref.watch(workspaceProvider);
    final batch = ref.watch(batchProvider);
    final running = batch is BatchRunning;
    final hasPages = ws.pages.isNotEmpty;
    final last = batch is BatchIdle ? batch.last : null;
    final recent = ref.watch(settingsProvider.select((s) => s.recentProjects));
    return LayoutBuilder(
      builder: (context, c) {
        final compact = c.maxWidth < 1400;
        // Too narrow for the chat button: its items go into the first menu.
        final tiny = c.maxWidth < 900;
        final chatEnabled = hasPages && !running && !ref.watch(stepsProvider).running;
        final chatItems = [
          MenuItemButton(
            leadingIcon: const Icon(Icons.translate),
            onPressed: chatEnabled ? () => onChat(ExchangeMode.both) : null,
            child: Text(l.chatMenuBoth),
          ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.text_fields),
            onPressed: chatEnabled ? () => onChat(ExchangeMode.recognize) : null,
            child: Text(l.chatMenuRecognize),
          ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.g_translate_outlined),
            onPressed: chatEnabled ? () => onChat(ExchangeMode.translate) : null,
            child: Text(l.chatMenuTranslate),
          ),
          // The owner's idea of 2026-12-09: a second chat checks the translation.
          MenuItemButton(
            key: const ValueKey('menu-proofread'),
            leadingIcon: const Icon(Icons.spellcheck),
            onPressed: chatEnabled ? () => showProofreadDialog(context) : null,
            child: Text(l.proofreadMenu),
          ),
          const Divider(),
          MenuItemButton(
            leadingIcon: const Icon(Icons.folder_open_outlined),
            onPressed: chatEnabled ? onChatFolder : null,
            child: Text(l.chatMenuFolder),
          ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.menu_book_outlined),
            onPressed: hasPages ? () => showGlossaryDialog(context) : null,
            child: Text(l.glossaryMenu),
          ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.local_library_outlined),
            onPressed: () => showDictionary(context),
            child: Text(l.dictMenu),
          ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.notes),
            onPressed: hasPages ? () => showTextExportDialog(context) : null,
            child: Text(l.textExportMenu),
          ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.input),
            onPressed: chatEnabled ? () => showTextImportDialog(context) : null,
            child: Text(l.textImportMenu),
          ),
          const Divider(),
          MenuItemButton(
            leadingIcon: const Icon(Icons.help_outline),
            onPressed: () => showHelp(context, HelpTopic.exchange),
            child: Text(l.chatHelpMenu),
          ),
        ];
        final phone = c.maxWidth < phoneLayoutWidth;
        final openMenu = MenuAnchor(
          menuChildren: [
            MenuItemButton(
              leadingIcon: const Icon(Icons.insert_drive_file_outlined),
              onPressed: onOpenFiles,
              child: Text(l.openFiles),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.folder_open_outlined),
              onPressed: onOpenFolder,
              child: Text(l.openFolder),
            ),
            const Divider(),
            MenuItemButton(
              leadingIcon: const Icon(Icons.auto_stories_outlined),
              onPressed: () => onOpenProject(),
              child: Text(l.openProject),
            ),
            if (recent.isNotEmpty)
              // A window of cards with the first page of each (2026-12-09): a submenu of
              // names is no good when there are many.
              MenuItemButton(
                key: const ValueKey('menu-recent-projects'),
                leadingIcon: const Icon(Icons.history),
                onPressed: () => openRecentProjects(context, onOpenProject),
                child: Text(l.recentProjectsMenu),
              ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.save_outlined),
              onPressed: hasPages ? onSaveProject : null,
              child: Text(keyless(l.saveProject)),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.save_as_outlined),
              onPressed: hasPages ? onSaveProjectAs : null,
              child: Text(keyless(l.saveProjectAs)),
            ),
            if (hasPages) ...[
              const Divider(),
              MenuItemButton(
                leadingIcon: const Icon(Icons.close),
                onPressed: running ? null : onCloseAll,
                child: Text(l.closeAll),
              ),
            ],
            // Android: the screen turned and locked at hand, upright or on its
            // side (the owner's wish of 2026-12-06), as in Settings → General.
            if (Platform.isAndroid) ...[
              const Divider(),
              SubmenuButton(
                leadingIcon: const Icon(Icons.screen_rotation_outlined),
                menuChildren: [
                  for (final (value, label, icon) in [
                    ('auto', l.orientationAuto, Icons.screen_rotation_outlined),
                    // Short: the menu stays on a phone's screen.
                    ('portrait', l.orientationPortraitShort, Icons.stay_current_portrait_outlined),
                    ('landscape', l.orientationLandscapeShort, Icons.stay_current_landscape_outlined),
                  ])
                    MenuItemButton(
                      leadingIcon: Icon(icon),
                      trailingIcon: ref.watch(settingsProvider.select((s) => s.orientation)) == value
                          ? const Icon(Icons.check)
                          : null,
                      onPressed: () => ref.read(settingsProvider.notifier).change((s) => s.orientation = value),
                      child: Text(label),
                    ),
                ],
                child: Text(l.orientation),
              ),
            ],
            // A settings template at hand ("for manga", "for a game"…).
            if (ref.watch(settingsTemplatesProvider).value case final templates? when templates.isNotEmpty) ...[
              const Divider(),
              SubmenuButton(
                key: const ValueKey('menu-templates'),
                leadingIcon: const Icon(Icons.bookmarks_outlined),
                menuChildren: [
                  for (final t in templates)
                    MenuItemButton(
                      leadingIcon: const Icon(Icons.bookmark_outline),
                      onPressed: running
                          ? null
                          : () async {
                              if (await applySettingsTemplate(context, ref, t) && context.mounted) {
                                ScaffoldMessenger.maybeOf(context)
                                    ?.showSnackBar(SnackBar(content: Text(l.templateApplied(t.name))));
                              }
                            },
                      child: Text(t.name),
                    ),
                ],
                child: Text(l.templatesTitle),
              ),
            ],
            const Divider(),
            // Incognito (the owner's wish of 2026-12-05).
            MenuItemButton(
              leadingIcon: Icon(
                ref.watch(incognitoProvider) ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              ),
              onPressed: running ? null : () => toggleIncognito(context, ref),
              child: Text(ref.watch(incognitoProvider) ? l.incognitoOff : l.incognitoOn),
            ),
            if (tiny && hasPages) ...[const Divider(), ...chatItems],
          ],
          builder: (context, controller, _) {
            void toggle() => controller.isOpen ? controller.close() : controller.open();
            return compact
                ? IconButton.filledTonal(
                    tooltip: l.openFiles,
                    onPressed: running ? null : toggle,
                    icon: const Icon(Icons.folder_open),
                  )
                : FilledButton.tonalIcon(
                    onPressed: running ? null : toggle,
                    icon: const Icon(Icons.folder_open),
                    label: Text(l.openFiles.replaceAll('…', '')),
                  );
          },
        );
        final translate = running
            ? OutlinedButton.icon(
                onPressed: (batch).stopping ? null : () => ref.read(batchProvider.notifier).stop(),
                icon: const Icon(Icons.stop),
                label: Text(batch.stopping ? l.stopping : l.stop),
              )
            : _TranslateButton(
                enabled: hasPages && !ref.watch(stepsProvider).running,
                // The smallest windows: the label is cut short.
                compact: c.maxWidth < 1150,
                onTranslate: onTranslate,
              );
        // The Screen Translator on and off (it works beside the program).
        final screenToggle = ref.watch(screenModeProvider)
            ? IconButton(
                tooltip: '${l.screenTurnOff}\n${l.screenTurnOffHelp}',
                isSelected: true,
                onPressed: () => ref.read(screenModeProvider.notifier).set(false),
                icon: const Icon(Icons.translate),
              )
            : IconButton(
                tooltip: '${l.screenTool}\n${l.screenToolHelp}',
                onPressed: running ? null : () => unawaited(enterScreenMode(context, ref)),
                icon: const Icon(Icons.translate),
              );
        if (phone) {
          // A phone held upright: the actions, then the languages.
          return Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    openMenu,
                    const IncognitoBadge(),
                    // "Translate" in the room left, made a little smaller only
                    // when there is not enough (a narrow phone, large text).
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(fit: BoxFit.scaleDown, child: translate),
                      ),
                    ),
                    // The Screen Translator at hand upright too (the owner's
                    // wish), as on its side.
                    screenToggle,
                    const MemoryButton(),
                    MenuAnchor(
                      menuChildren: [
                        if (last != null)
                          MenuItemButton(
                            leadingIcon: const Icon(Icons.fact_check_outlined),
                            onPressed: () => showBatchReport(context, last),
                            child: Text(l.report),
                          ),
                        MenuItemButton(
                          leadingIcon: const Icon(Icons.rule),
                          onPressed: hasPages ? () => ref.read(translationReviewProvider.notifier).open() : null,
                          child: Text(l.translationReview),
                        ),
                        MenuItemButton(
                          leadingIcon: const Icon(Icons.chat_bubble_outline),
                          onPressed: () => showChats(context),
                          child: Text(l.chatsWorkspace),
                        ),
                        MenuItemButton(
                          leadingIcon: const Icon(Icons.receipt_long_outlined),
                          onPressed: () => showWorkLog(context),
                          child: Text(l.workTitle),
                        ),
                        MenuItemButton(
                          leadingIcon: const Icon(Icons.save_alt),
                          onPressed: ws.doneCount > 0 && !running ? onExport : null,
                          child: Text(l.export),
                        ),
                      ],
                      builder: (context, controller, _) => IconButton(
                        tooltip: l.phoneMore,
                        onPressed: () => controller.isOpen ? controller.close() : controller.open(),
                        icon: const Icon(Icons.more_vert),
                      ),
                    ),
                    IconButton(
                      tooltip: l.settings,
                      onPressed: running ? null : () => onSettings(),
                      icon: const Icon(Icons.settings_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Flexible(child: _LanguagePickers()),
                    const SizedBox(width: 8),
                    _TranslatorChip(onTap: () => onSettings(SettingsSection.translator), compact: true),
                    _ProfileMenu(enabled: !running, onManage: () => onSettings(SettingsSection.profiles)),
                  ],
                ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              openMenu,
              const IncognitoBadge(),
              const SizedBox(width: 16),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, space) => Row(
                    children: [
                      // Leave room for the privacy icon. On a narrow window the
                      // language fields shrink before the action buttons do.
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: (space.maxWidth - 48).clamp(0.0, space.maxWidth)),
                        child: const _LanguagePickers(),
                      ),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: _TranslatorChip(
                                  onTap: () => onSettings(SettingsSection.translator),
                                  compact: compact,
                                ),
                              ),
                              _ProfileMenu(enabled: !running, onManage: () => onSettings(SettingsSection.profiles)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              if (!tiny) ...[
                MenuAnchor(
                  menuChildren: chatItems,
                  builder: (context, controller, _) {
                    void toggle() => controller.isOpen ? controller.close() : controller.open();
                    return Tooltip(
                      message: l.chatButtonHelp,
                      child: compact
                          ? IconButton.outlined(
                              onPressed: chatEnabled ? toggle : null,
                              icon: const Icon(Icons.forum_outlined),
                            )
                          : OutlinedButton.icon(
                              onPressed: chatEnabled ? toggle : null,
                              icon: const Icon(Icons.forum_outlined),
                              label: Text(l.chatButton),
                            ),
                    );
                  },
                ),
                const SizedBox(width: 8),
              ],
              translate,
              if (last != null) ...[
                const SizedBox(width: 8),
                _ToolButton(
                  compact: compact,
                  icon: last.skipped.isEmpty && last.untranslated.isEmpty && last.unread.isEmpty
                      ? Icons.fact_check_outlined
                      : Icons.warning_amber,
                  label: l.report,
                  onPressed: () => showBatchReport(context, last),
                ),
              ],
              IconButton(
                tooltip: l.translationReview,
                isSelected: ref.watch(translationReviewProvider),
                onPressed: hasPages ? () => ref.read(translationReviewProvider.notifier).open() : null,
                icon: const Icon(Icons.rule),
              ),
              IconButton(
                tooltip: l.chatsWorkspace,
                onPressed: () => showChats(context),
                icon: const Icon(Icons.chat_bubble_outline),
              ),
              screenToggle,
              const MemoryButton(),
              const SizedBox(width: 8),
              _ToolButton(
                compact: compact,
                icon: Icons.save_alt,
                label: l.export,
                onPressed: ws.doneCount > 0 && !running ? onExport : null,
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: l.settings,
                onPressed: running ? null : () => onSettings(),
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A text button that becomes an icon with a tooltip in narrow windows.
class _ToolButton extends StatelessWidget {
  const _ToolButton({required this.compact, required this.icon, required this.label, required this.onPressed});

  final bool compact;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => compact
      ? IconButton(tooltip: label, onPressed: onPressed, icon: Icon(icon))
      : TextButton.icon(onPressed: onPressed, icon: Icon(icon), label: Text(label));
}

class _LanguagePickers extends ConsumerWidget {
  const _LanguagePickers();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final settings = ref.watch(settingsProvider);
    final running = ref.watch(batchProvider) is BatchRunning;
    final ws = ref.watch(workspaceProvider);
    final page = ws.currentPage;
    final source = page?.sourceOf(settings) ?? settings.sourceLanguage;
    final target = page?.targetOf(settings) ?? settings.targetLanguage;
    final differ = ws.pages.any((p) => p.sourceOf(settings) != source || p.targetOf(settings) != target);
    // The pickers show the current page's languages (original); new pages
    // take them too.
    void choose({String? source, String? target}) {
      ref.read(settingsProvider.notifier).change((s) {
        if (source != null) s.sourceLanguage = source;
        if (target != null) s.targetLanguage = target;
        s.rememberLanguages(source: source, target: target);
      });
      ref.read(workspaceProvider.notifier).setLanguages(source: source, target: target);
    }

    // The OCR chosen: the source languages it cannot read are marked.
    final registry = ref.watch(servicesProvider).registry;
    final ocr = registry.contains(settings.ocr) ? registry.info(settings.ocr) : null;
    Widget picker(String tooltip, LanguageMenu menu, void Function(String v) apply) => Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 136,
        child: DropdownButton<String>(
          value: menu.value,
          isExpanded: true,
          underline: const SizedBox.shrink(),
          borderRadius: BorderRadius.circular(8),
          // The open menu is wider than the field: the two names of most
          // languages fit on one line. A longer one takes two lines: each
          // item is as tall as it needs (at least the usual 48).
          menuWidth: 260,
          itemHeight: null,
          items: menu.items(context),
          selectedItemBuilder: menu.selectedItems,
          onChanged: running
              ? null
              : (v) async {
                  if (v == null) return;
                  if (v != languageMenuAll) return apply(v);
                  final chosen = await menu.showAll(context);
                  if (chosen != null) apply(chosen);
                },
        ),
      ),
    );
    final sources = LanguageMenu(
      value: source,
      languages: Languages.sources.toList(),
      recent: settings.recentSources,
      popular: Languages.popularSources,
      autoLabel: l.languageAuto,
      reads: ocr?.reads,
      readers: ocrReaders(context, registry, settings.ocr),
    );
    final targets = LanguageMenu(
      value: target,
      languages: Languages.targets.toList(),
      recent: settings.recentTargets,
      popular: Languages.popularTargets,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: picker(
            source == Languages.auto ? l.languageAutoHint : l.sourceLanguage,
            sources,
            (v) => choose(source: v),
          ),
        ),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.arrow_forward, size: 18)),
        Flexible(child: picker(l.targetLanguage, targets, (v) => choose(target: v))),
        // Only while the pages have different languages.
        if (differ)
          IconButton(
            tooltip: l.languagesForAll,
            visualDensity: VisualDensity.compact,
            onPressed: running
                ? null
                : () => ref.read(workspaceProvider.notifier).setLanguages(source: source, target: target, all: true),
            icon: const Icon(Icons.playlist_add_check, size: 20),
          ),
      ],
    );
  }
}

/// The chosen translator and where it sends text.
/// The translation profiles at hand beside the translator (the owner's
/// idea: a key stopped working, DeepSeek then): one tap puts one in place
/// for the editor (and the screen "as in the editor"). Not there while no
/// profile is saved.
class _ProfileMenu extends ConsumerWidget {
  const _ProfileMenu({required this.enabled, required this.onManage});

  final bool enabled;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final s = ref.watch(settingsProvider);
    if (s.translationProfiles.isEmpty) return const SizedBox.shrink();
    final active = activeProfile(s, screen: false);
    return MenuAnchor(
      menuChildren: [
        for (final p in s.translationProfiles)
          MenuItemButton(
            leadingIcon: Icon(active?.name == p.name ? Icons.radio_button_checked : Icons.radio_button_unchecked),
            onPressed: () => ref.read(settingsProvider.notifier).change((s) => applyProfile(s, p, screen: false)),
            child: Text(p.name),
          ),
        const Divider(),
        MenuItemButton(leadingIcon: const Icon(Icons.tune), onPressed: onManage, child: Text(l.profilesManage)),
      ],
      builder: (context, controller, _) => IconButton(
        tooltip: active == null ? l.profilesSwitch : l.profilesSwitchNow(active.name),
        onPressed: enabled ? () => controller.isOpen ? controller.close() : controller.open() : null,
        icon: const Icon(Icons.bookmarks_outlined),
      ),
    );
  }
}

class _TranslatorChip extends ConsumerWidget {
  const _TranslatorChip({required this.onTap, this.compact = false});

  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final services = ref.watch(servicesProvider);
    if (!services.registry.contains(settings.translator)) return const SizedBox.shrink();
    final info = services.registry.info(settings.translator);
    final endpoint = info.endpointFor(PluginConfig.resolve(info.settings, settings.pluginValues(info.id)));
    return Tooltip(
      message: endpoint == null
          ? context.l10n.privacyLocal
          : endpoint.host.isEmpty
          ? context.l10n.sendsDataNoAddress
          : context.l10n.sendsDataWarning(endpoint.host),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          // The badge matters more than the name: the name goes first when
          // space is short, then the badge's words.
          child: LayoutBuilder(
            builder: (context, box) => box.maxWidth < 36
                ? const SizedBox.shrink()
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!compact && box.maxWidth > 240) ...[
                        Flexible(child: Text(pluginName(context, info), overflow: TextOverflow.ellipsis)),
                        const SizedBox(width: 6),
                      ],
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: box.maxWidth),
                        child: PrivacyBadge(endpoint?.privacy ?? Privacy.local, iconOnly: box.maxWidth < 80),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _StatusBar extends ConsumerWidget {
  const _StatusBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final batch = ref.watch(batchProvider);
    final ws = ref.watch(workspaceProvider);
    final project = ref.watch(projectProvider);
    final work = ref.watch(workLogProvider);
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall;
    // "Progress": the last run step by step.
    final progress = work.lines.isEmpty
        ? const SizedBox.shrink()
        : Tooltip(
            message: l.workTitle,
            child: InkWell(
              key: const ValueKey('work/open'),
              borderRadius: BorderRadius.circular(6),
              onTap: () => showWorkLog(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Icon(Icons.receipt_long_outlined, size: 16, color: theme.colorScheme.primary),
              ),
            ),
          );
    final Widget saved;
    if (ws.pages.isEmpty) {
      saved = const SizedBox.shrink();
    } else {
      final status = project.saving
          ? l.projectSaving
          : project.error != null
          ? l.projectSaveFailed(project.error!)
          : project.path == null
          ? keyless(l.projectNoFile)
          : project.dirty || project.savedAt == null
          ? l.projectUnsaved
          : l.projectSavedAt(DateFormat.Hm(Localizations.localeOf(context).toString()).format(project.savedAt!));
      saved = Padding(
        padding: const EdgeInsets.only(left: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              project.error != null ? Icons.error_outline : Icons.save_outlined,
              size: 14,
              color: project.error != null ? theme.colorScheme.error : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Text(
                  [if (project.name != null) project.name!, status].join(' · '),
                  style: project.error != null ? style?.copyWith(color: theme.colorScheme.error) : style,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final Widget content;
    if (batch is BatchRunning) {
      final stage = batch.stage == 'download'
          ? l.stageDownloading('${((batch.download ?? 0) * 100).round()}')
          : stageLabel(l, batch.stage);
      final page = batch.pageName == null ? '' : '${l.progressPage('${batch.done + 1}', '${batch.total}')} · ';
      final left = batch.remaining;
      final now = workNow(l, work);
      final value = batch.stage == 'download'
          ? batch.download
          : batch.pageName == null
          ? null
          : (batch.done + stageFraction(batch.stage)) / batch.total;
      content = Row(
        children: [
          Expanded(
            child: Text(
              '$page$stage${now == null ? '' : ' · $now'}${left == null ? '' : ' · ${l.remaining(formatDuration(left))}'}',
              style: style,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(
            width: isPhoneLayout(context) ? 80 : 240,
            child: LinearProgressIndicator(value: value),
          ),
          progress,
          Flexible(child: saved),
        ],
      );
    } else {
      content = Row(
        children: [
          Expanded(
            child: Text(ws.pages.isEmpty ? '' : l.pagesSummary('${ws.pages.length}', '${ws.doneCount}'), style: style),
          ),
          progress,
          Flexible(child: saved),
        ],
      );
    }
    return SizedBox(
      height: 30,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Align(alignment: Alignment.centerLeft, child: content),
      ),
    );
  }
}

/// [pictureToPng] off the UI thread (a top-level function: the closure must
/// not hold the screen).
Future<Uint8List> _pngInBackground(ClipboardPicture picture) => Isolate.run(() => pictureToPng(picture));

/// The "Text" panel at the right; its left edge is dragged to make it wider
/// or narrower (remembered in the settings), a double click there gives it
/// back the width that follows the window.
class _ResizableTextPanel extends ConsumerStatefulWidget {
  const _ResizableTextPanel({required this.room, required this.child});

  /// Width of the window part the panel is in.
  final double room;
  final Widget child;

  @override
  ConsumerState<_ResizableTextPanel> createState() => _ResizableTextPanelState();
}

class _ResizableTextPanelState extends ConsumerState<_ResizableTextPanel> {
  /// The width while the edge is dragged.
  double? _dragged;

  /// The width that follows the window.
  double get _auto => (widget.room * 0.22).clamp(240.0, 340.0);

  /// The page keeps at least half the room.
  double _clamp(double w) => w.clamp(220.0, math.max(220.0, math.min(900.0, widget.room * 0.5)));

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(settingsProvider.select((s) => s.textPanelWidth));
    final width = _clamp(_dragged ?? saved ?? _auto);
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.resizeColumn,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (d) => setState(() => _dragged = _clamp((_dragged ?? width) - d.delta.dx)),
            onHorizontalDragEnd: (_) {
              final w = _dragged;
              setState(() => _dragged = null);
              if (w != null) ref.read(settingsProvider.notifier).change((s) => s.textPanelWidth = w.roundToDouble());
            },
            onDoubleTap: () => ref.read(settingsProvider.notifier).change((s) => s.textPanelWidth = null),
            child: SizedBox(
              width: 7,
              child: Center(
                child: Container(
                  width: _dragged == null ? 1 : 3,
                  color: _dragged == null ? colors.outlineVariant : colors.primary,
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: width, child: widget.child),
      ],
    );
  }
}

/// A phone held upright: one of the pages, the page or the text, switched
/// at the bottom. Choosing a page in the list shows it.
class _PhonePanes extends ConsumerStatefulWidget {
  const _PhonePanes({required this.pages, required this.text});

  final Widget pages;
  final Widget text;

  @override
  ConsumerState<_PhonePanes> createState() => _PhonePanesState();
}

class _PhonePanesState extends ConsumerState<_PhonePanes> {
  var _pane = 1;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    ref.listen(workspaceProvider.select((w) => w.current), (before, now) {
      if (before != now && _pane == 0) setState(() => _pane = 1);
    });
    return Column(
      children: [
        Expanded(
          child: switch (_pane) {
            0 => widget.pages,
            1 => const PageViewer(),
            _ => widget.text,
          },
        ),
        NavigationBar(
          height: 60,
          selectedIndex: _pane,
          onDestinationSelected: (i) => setState(() => _pane = i),
          destinations: [
            NavigationDestination(icon: const Icon(Icons.view_list_outlined), label: l.panelPages),
            NavigationDestination(icon: const Icon(Icons.image_outlined), label: l.phonePage),
            NavigationDestination(icon: const Icon(Icons.notes), label: l.textPanel),
          ],
        ),
      ],
    );
  }
}

/// Tells [onPressure] when the system is short of memory: Android says so
/// itself; Windows does not tell the program, so its free memory is looked
/// at every 15 s (the owner, 2026-12-09: "the same for Windows").
class _MemoryPressure with WidgetsBindingObserver {
  _MemoryPressure(this.onPressure);

  final Future<void> Function() onPressure;
  Timer? _watch;

  /// Told once until the memory is free again (no unloading over and over).
  var _armed = true;

  @override
  void didHaveMemoryPressure() => unawaited(onPressure());

  void start() {
    if (!Platform.isWindows) return;
    _watch = Timer.periodic(const Duration(seconds: 15), (_) {
      final m = SystemMemory.read();
      if (m == null) return;
      if (memoryShortNow(m)) {
        if (_armed) unawaited(onPressure());
        _armed = false;
      } else if (m.freeMb > memoryShortBelowMb(m) * 3 ~/ 2) {
        _armed = true;
      }
    });
  }

  void stop() => _watch?.cancel();
}

/// Below this much free memory (10 % of all, at most 1 GB) the device is
/// short: unused models are released at once.
int memoryShortBelowMb(SystemMemory m) => math.min(m.totalMb ~/ 10, 1024);

bool memoryShortNow(SystemMemory m) => m.freeMb < memoryShortBelowMb(m);
