/// Models: status, download, check, delete, folder and offline import. The
/// models are grouped: the main ones, one per source language, extras.
library;

import 'dart:async';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart' show retiredLlmModels, usableModels;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/batch.dart' show levelModels, missingModels;
import '../../state/memory_need.dart';
import '../common/info_hint.dart';
import '../common/labels.dart';
import '../shell_full/batch_dialogs.dart' show DialogBatchUi;
import '../shell_full/main_screen.dart' show showInExplorer;
import '../../services/models_move.dart';
import 'download_rate.dart';
import 'gpu_section.dart';
import 'memory_panel.dart';
import 'models_export_dialog.dart';
import 'own_models.dart';
import 'settings_controls.dart' show SettingsGroup;

/// Whether [spec] fits the search [query]: every word of it in the model's
/// [title], [info], file name, id, purpose, sites or licence (case aside).
bool modelFitsSearch(ModelSpec spec, String query, {required String title, required String info}) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final text = [
    title,
    info,
    spec.displayName,
    spec.id,
    spec.purpose,
    spec.license,
    for (final f in spec.files) ...[f.name, f.host],
  ].join(' ').toLowerCase();
  return words.every(text.contains);
}

class ModelsSection extends ConsumerStatefulWidget {
  const ModelsSection({super.key});

  @override
  ConsumerState<ModelsSection> createState() => _ModelsSectionState();
}

class _ModelsSectionState extends ConsumerState<ModelsSection> {
  Map<String, ModelStatus> _status = {};

  /// Model id → download progress (0…1) while downloading.
  final Map<String, double> _progress = {};

  /// Speed and time left of each download.
  final Map<String, DownloadRate> _rates = {};
  final _clock = Stopwatch()..start();
  final Map<String, CancelToken> _cancels = {};

  /// Read the own models again (after an import).
  var _ownRevision = 0;

  /// Several models are being downloaded or checked one after another.
  var _bulk = false;

  /// The models this device can run (no llama.cpp ones on the phone); one no
  /// longer offered only while it is on the device (to delete it).
  List<ModelSpec> get _shown => [
    for (final m in usableModels)
      if ((!retiredLlmModels.contains(m) && m != ModelCatalog.paddleOcrVl16) ||
          (_status[m.id] ?? ModelStatus.missing) != ModelStatus.missing)
        m,
  ];

  /// "Search models": the words typed (each must be found), and "downloaded
  /// only".
  final _search = TextEditingController();
  var _query = '';
  var _installedOnly = false;

  /// Whether [spec] fits the search: every word in its name, what it is
  /// for, its file name, id, sites or licence.
  bool _fits(ModelSpec spec) {
    if (_installedOnly && _status[spec.id] != ModelStatus.installed) return false;
    final (title, info) = modelText(context.l10n, spec);
    return modelFitsSearch(spec, _query, title: title, info: info);
  }

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    for (final c in _cancels.values) {
      c.cancel();
    }
    _search.dispose();
    super.dispose();
  }

  ModelManager? _lastModels;

  /// The models folder of the settings; after the screen is left (a download
  /// still finishing), the one it had.
  ModelManager get _models => mounted ? _lastModels = ref.read(servicesProvider).models : _lastModels!;

  Future<void> _refresh() async {
    // Left the screen while a download ran.
    if (!mounted) return;
    final status = {for (final m in ModelCatalog.all) m.id: await _models.status(m)};
    if (mounted) setState(() => _status = status);
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), showCloseIcon: true));

  /// Whether [spec] was downloaded (false: failed or cancelled).
  Future<bool> _download(ModelSpec spec) async {
    final cancel = _cancels[spec.id] = CancelToken();
    final total = spec.files.fold<int>(0, (a, f) => a + f.size);
    final rate = _rates[spec.id] = DownloadRate();
    setState(() => _progress[spec.id] = 0);
    try {
      await _models.download(
        spec,
        cancel: cancel,
        onProgress: (d) {
          rate.add(_clock.elapsed, d.received);
          if (mounted) setState(() => _progress[spec.id] = d.received / total);
        },
      );
      return true;
    } on CancelledException {
      // Stopped by the user.
      return false;
    } catch (e) {
      if (mounted) {
        _snack(
          e is ModelDownloadException && e.network
              ? context.l10n.downloadNetworkFailed
              : context.l10n.downloadFailed('$e'),
        );
      }
      return false;
    } finally {
      _cancels.remove(spec.id);
      _rates.remove(spec.id);
      if (mounted) setState(() => _progress.remove(spec.id));
      await _refresh();
    }
  }

  /// Downloads [specs] one after another (after showing what and from where),
  /// stopping at the first failure.
  Future<void> _downloadAll(List<ModelSpec> specs) async {
    if (specs.isEmpty) return _snack(context.l10n.modelsNothingNeeded);
    if (!await DialogBatchUi(context).confirmDownload(specs) || !mounted) return;
    setState(() => _bulk = true);
    try {
      for (final spec in specs) {
        if (!mounted || !await _download(spec)) break;
      }
    } finally {
      if (mounted) setState(() => _bulk = false);
    }
  }

  Future<void> _downloadNeeded() async {
    final services = ref.read(servicesProvider);
    final needed = await missingModels(services.registry, services.models, ref.read(settingsProvider));
    if (mounted) await _downloadAll(needed);
  }

  Future<void> _downloadLevel(ReadLevel level) async {
    final services = ref.read(servicesProvider);
    final needed = await levelModels(services.registry, services.models, ref.read(settingsProvider), level);
    if (mounted) await _downloadAll(needed);
  }

  Future<void> _verifyAll() async {
    final l = context.l10n;
    setState(() => _bulk = true);
    final bad = <String>[];
    try {
      for (final spec in _shown) {
        if (_status[spec.id] == ModelStatus.missing) continue;
        if ((await _models.verify(spec)).isNotEmpty) bad.add(modelText(l, spec).$1);
      }
    } finally {
      if (mounted) setState(() => _bulk = false);
    }
    await _refresh();
    if (mounted) _snack(bad.isEmpty ? l.modelsVerifyAllOk : l.modelsVerifyAllBad(bad.join(', ')));
  }

  Future<void> _verify(ModelSpec spec) async {
    final l = context.l10n;
    final bad = await _models.verify(spec);
    if (mounted) {
      _snack(
        bad.isEmpty
            ? '${modelText(l, spec).$1}: ${l.verifyOk}'
            : '${modelText(l, spec).$1}: ${l.verifyBad(bad.join(', '))}',
      );
    }
    await _refresh();
  }

  Future<void> _delete(ModelSpec spec) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(l.deleteModelConfirm(modelText(l, spec).$1)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await _models.delete(spec);
    await _refresh();
  }

  Future<void> _import() async {
    final files = await openFiles();
    if (files.isEmpty) return;
    final results = await _models.importFiles([for (final f in files) f.path]);
    await _refresh();
    // An own model (GGUF) shows up in its list.
    if (mounted) setState(() => _ownRevision++);
    if (!mounted) return;
    final l = context.l10n;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.importModelsDone('${results.where((r) => r.imported).length}')),
        content: SizedBox(
          width: 520,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final r in results)
                ListTile(
                  dense: true,
                  leading: Icon(r.imported ? Icons.check_circle_outline : Icons.block, size: 20),
                  title: Text(p.basename(r.path)),
                  subtitle: Text(r.imported ? l.importedAs(r.model!) : l.notAModelFile),
                ),
            ],
          ),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(l.close))],
      ),
    );
  }

  /// The files of [spec] with every address: to download them in a browser
  /// and bring them in with "Import from disk".
  Future<void> _links(ModelSpec spec) async {
    final l = context.l10n;
    final (title, _) = modelText(l, spec);
    final import = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.modelLinksTitle(title)),
        scrollable: true,
        content: SizedBox(
          width: 640,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.modelLinksHelp, style: Theme.of(c).textTheme.bodySmall),
              for (final f in spec.files) ...[
                const SizedBox(height: 12),
                Text('${f.name} · ${formatBytes(f.size)}', style: Theme.of(c).textTheme.titleSmall),
                for (final (i, url) in f.urls.indexed)
                  Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          i == 0 ? url : '$url  (${l.modelLinkMirror})',
                          style: Theme.of(c).textTheme.bodySmall,
                        ),
                      ),
                      IconButton(
                        tooltip: l.modelLinkCopy,
                        icon: const Icon(Icons.copy, size: 18),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: url));
                          if (c.mounted) {
                            ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(l.modelLinkCopied)));
                          }
                        },
                      ),
                      IconButton(
                        tooltip: l.modelLinkOpen,
                        icon: const Icon(Icons.open_in_new, size: 18),
                        onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.close)),
          FilledButton.icon(
            onPressed: () => Navigator.pop(c, true),
            icon: const Icon(Icons.upload_file),
            label: Text(l.importModels),
          ),
        ],
      ),
    );
    if (import == true && mounted) await _import();
  }

  /// The phone: the models into a folder of the shared storage ([shared]),
  /// or back into the program's own (the owner's wish of 2026-12-08: a model
  /// could not be found in the file manager to delete it by hand).
  Future<void> _moveModels({required bool shared}) async {
    final l = context.l10n;
    final services = ref.read(servicesProvider);
    final from = services.models.root;
    final to = shared ? await sharedModelsDir() : services.paths.models.path;
    if (!mounted) return;
    var bytes = 0;
    if (from.existsSync()) {
      for (final f in from.listSync(recursive: true).whereType<File>()) {
        bytes += f.lengthSync();
      }
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(shared ? l.modelsShare : l.modelsBackToApp),
        content: Text(shared ? l.modelsShareAsk(to, formatBytes(bytes)) : l.modelsBackAsk(formatBytes(bytes))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.modelsMove)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (shared && !await hasAllFilesAccess()) {
      await askAllFilesAccess();
      if (!mounted) return;
      // The system page is open; back from it, the user says so.
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(l.modelsShareAccess),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(l.ready))],
        ),
      );
      if (!await hasAllFilesAccess()) {
        if (mounted) _snack(l.modelsShareNoAccess);
        return;
      }
    }
    if (!mounted) return;
    // Nothing may hold a model open while it moves (a network maps its file).
    await services.registry.disposeInstances();
    if (!mounted) return;
    final progress = ValueNotifier<(int, int)>((0, 0));
    final log = services.appLog;
    log.info('models_move_start', {'shared': shared, 'bytes': bytes});
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (c) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: Text(shared ? l.modelsShare : l.modelsBackToApp),
            content: ValueListenableBuilder(
              valueListenable: progress,
              builder: (_, v, _) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(value: v.$2 == 0 ? null : v.$1 / v.$2),
                  const SizedBox(height: 8),
                  Text(l.modelsMoving('${v.$1}', '${v.$2}')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    try {
      await moveModels(from, Directory(to), onFile: (d, t) => progress.value = (d, t));
      await ref.read(settingsProvider.notifier).change((s) => s.modelsDir = shared ? to : '');
      log.info('models_move_end', {'shared': shared});
      if (mounted) _snack(shared ? l.modelsShareDone(to) : l.modelsBackDone);
    } catch (e, st) {
      log.error('models_move_failed', e, st);
      // What went already goes back: the settings still name the old folder.
      try {
        await moveModels(Directory(to), from);
      } catch (e2, st2) {
        log.error('models_move_back_failed', e2, st2);
      }
      if (mounted) _snack(l.modelsMoveFailed('$e'.split('\n').first));
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      progress.dispose();
      _ownRevision++;
      await _refresh();
    }
  }

  Future<void> _changeFolder() async {
    final dir = await getDirectoryPath();
    if (dir == null) return;
    await ref.read(settingsProvider.notifier).change((s) => s.modelsDir = dir);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final root = ref.watch(servicesProvider).models.root.path;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l.modelsFolder,
          children: [
            SelectableText(root),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // Android: no folder viewer to show it in, and a chosen
                // folder is no path the program may read models from.
                if (!Platform.isAndroid) ...[
                  OutlinedButton(onPressed: () => showInExplorer(root), child: Text(l.open)),
                  OutlinedButton(onPressed: _changeFolder, child: Text(l.changeFolder)),
                ],
                // The phone: a folder the file manager shows, or back.
                if (Platform.isAndroid)
                  settings.modelsDir.isEmpty
                      ? OutlinedButton.icon(
                          key: const ValueKey('models-share'),
                          onPressed: _progress.isEmpty ? () => _moveModels(shared: true) : null,
                          icon: const Icon(Icons.folder_shared_outlined, size: 18),
                          label: Text(l.modelsShare),
                        )
                      : OutlinedButton.icon(
                          key: const ValueKey('models-back'),
                          onPressed: _progress.isEmpty ? () => _moveModels(shared: false) : null,
                          icon: const Icon(Icons.folder_off_outlined, size: 18),
                          label: Text(l.modelsBackToApp),
                        ),
                if (settings.modelsDir.isNotEmpty && !Platform.isAndroid)
                  TextButton(
                    onPressed: () async {
                      await ref.read(settingsProvider.notifier).change((s) => s.modelsDir = '');
                      await _refresh();
                    },
                    child: Text(l.defaultFolder),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(Platform.isAndroid ? l.modelsShareHelp : l.modelsFolderHelp, style: theme.textTheme.bodySmall),
          ],
        ),
        SettingsGroup(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _import,
                    icon: const Icon(Icons.upload_file),
                    label: Text(l.importModels),
                  ),
                  // Downloaded models in one ZIP, for another device (the owner, 2026-12-07).
                  OutlinedButton.icon(
                    key: const ValueKey('models-export'),
                    onPressed: () => showModelsExport(context, [
                      for (final m in ModelCatalog.all)
                        if (_status[m.id] == ModelStatus.installed) m,
                    ]),
                    icon: const Icon(Icons.archive_outlined),
                    label: Text(l.modelsExport),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(l.importModelsHelp, style: theme.textTheme.bodySmall),
          ],
        ),
        // Any GGUF model of llama.cpp (the owner's wish, 2026-12-08).
        OwnModels(key: ValueKey(_ownRevision)),
        _overview(l, theme, settings),
        SettingsGroup(
          children: [
            TextField(
              controller: _search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: l.modelsSearchLocal,
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l.modelsSearchClear,
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          _search.clear();
                          _query = '';
                        }),
                      ),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                label: Text(l.modelsInstalledOnly),
                selected: _installedOnly,
                onSelected: (v) => setState(() => _installedOnly = v),
              ),
            ),
            if (!_shown.any(_fits)) ...[const SizedBox(height: 8), Text(l.modelsNothingFound)],
          ],
        ),
        for (final (group, title, help) in [
          (ModelGroup.core, l.modelsCore, null),
          (ModelGroup.language, l.modelsLanguages, l.modelsLanguagesHelp),
          (ModelGroup.textPrep, l.modelsTextPrep, l.modelsTextPrepHelp),
          (ModelGroup.extra, l.modelsExtra, null),
        ])
          // A group with nothing that fits the search is left out.
          if (_shown.any((spec) => modelGroupOf(spec.id) == group && _fits(spec)))
            SettingsGroup(
              title: title,
              children: [
                if (help != null) ...[Text(help, style: theme.textTheme.bodySmall), const SizedBox(height: 8)],
                for (final spec in _shown)
                  if (modelGroupOf(spec.id) == group && _fits(spec)) _tile(spec, theme),
              ],
            ),
      ],
    );
  }

  /// How many are downloaded, and the buttons for several models at once.
  Widget _overview(AppLocalizations l, ThemeData theme, AppSettings settings) {
    final installed = [
      for (final m in _shown)
        if (_status[m.id] == ModelStatus.installed) m,
    ];
    final size = installed.fold<int>(0, (a, m) => a + m.totalSize);
    final busy = _bulk || _progress.isNotEmpty;
    final language = settings.sourceLanguage == Languages.auto
        ? l.languageAuto
        : Languages.byName(settings.sourceLanguage)?.nativeLabel ?? settings.sourceLanguage;
    return SettingsGroup(
      children: [
        Text(
          l.modelsSummary('${installed.length}', '${_shown.length}', formatBytes(size)),
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 4),
        const MemoryPanel(),
        // How the models run: with the memory (in "General" before 2026-12-09).
        if (Platform.isWindows) const GpuSwitch(),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: busy ? null : _downloadNeeded,
              icon: const Icon(Icons.download),
              label: Text(l.modelsNeeded(language)),
            ),
            MenuAnchor(
              menuChildren: [
                for (final (level, label) in [
                  (ReadLevel.simple, l.modelsLevelSimple),
                  (ReadLevel.medium, l.modelsLevelMedium),
                  // High and Ultra read with PaddleOCR-VL: only where it runs.
                  if (slowReaderHere(ref.read(servicesProvider).registry)) ...[
                    (ReadLevel.high, l.modelsLevelHigh),
                    (ReadLevel.ultra, l.modelsLevelUltra),
                  ],
                ])
                  _levelItem(level, label, settings, theme),
              ],
              builder: (context, menu, _) => OutlinedButton.icon(
                onPressed: busy ? null : () => menu.isOpen ? menu.close() : menu.open(),
                icon: const Icon(Icons.arrow_drop_down),
                label: Text(l.modelsLevel),
              ),
            ),
            InfoHint(l.modelsLevelInfo),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () => _downloadAll([
                      for (final m in _shown)
                        if (_status[m.id] != ModelStatus.installed) m,
                    ]),
              child: Text(l.modelsAll),
            ),
            OutlinedButton(onPressed: busy || installed.isEmpty ? null : _verifyAll, child: Text(l.modelsVerifyAll)),
          ],
        ),
      ],
    );
  }

  /// A level of the "Download for a level" menu with what it needs, amber or
  /// red when the device's memory is short for it.
  Widget _levelItem(ReadLevel level, String label, AppSettings settings, ThemeData theme) {
    final registry = ref.read(servicesProvider).registry;
    final need = levelMemoryMb(registry, settings, level);
    final have = SystemMemory.read();
    final pageable = levelPageableMb(registry, settings, level);
    final color = have == null
        ? null
        : memoryFitColor(memoryFit(need, have.freeMb, have.totalMb, pageableMb: pageable), theme);
    return MenuItemButton(
      onPressed: () => _downloadLevel(level),
      child: Text(context.l10n.modelsLevelMemory(label, formatMb(need)), style: TextStyle(color: color)),
    );
  }

  /// [d] as "2 min" or "45 s".
  String _duration(Duration d) {
    final l = context.l10n;
    if (d.inMinutes >= 60) return l.durationHours('${d.inHours}', '${d.inMinutes % 60}');
    if (d.inSeconds >= 60) return l.durationMinutes('${(d.inSeconds / 60).ceil()}');
    return l.durationSeconds('${d.inSeconds}');
  }

  Widget _tile(ModelSpec spec, ThemeData theme) {
    final status = _status[spec.id];
    final progress = _progress[spec.id];
    final size = formatBytes(spec.totalSize);
    final (title, info) = modelText(context.l10n, spec);
    final hosts = {for (final f in spec.files) f.host}.join(', ');
    final (label, color) = switch (status) {
      ModelStatus.installed => (context.l10n.modelInstalled, theme.colorScheme.primary),
      ModelStatus.corrupt => (context.l10n.modelCorrupt, theme.colorScheme.error),
      _ => (context.l10n.modelMissing, theme.colorScheme.onSurfaceVariant),
    };
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: titleWithInfo(title, '$info\n\n${spec.displayName}', style: theme.textTheme.titleSmall),
                ),
                Text(label, style: theme.textTheme.labelMedium?.copyWith(color: color)),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              [
                size,
                if (spec.memoryMb case final mb?) context.l10n.modelMemory(formatMb(mb)),
                hosts,
                spec.license,
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
            if (progress != null) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 2),
              // In numbers too (the owner, 2026-12-07).
              Text(
                [
                  context.l10n.modelProgress(
                    (progress * 100).floor().toString(),
                    formatBytes((progress * spec.totalSize).round()),
                    size,
                  ),
                  // Speed and time left (the owner's wish of 2026-12-08).
                  if (_rates[spec.id]?.bytesPerSecond case final speed?) '${formatBytes(speed.round())}/s',
                  if (_rates[spec.id]?.left(spec.totalSize) case final left?)
                    context.l10n.modelTimeLeft(_duration(left)),
                ].join(' · '),
                key: ValueKey('model-progress-${spec.id}'),
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              children: [
                if (progress != null)
                  TextButton(onPressed: () => _cancels[spec.id]?.cancel(), child: Text(context.l10n.cancel))
                else if (status != ModelStatus.installed)
                  TextButton.icon(
                    onPressed: _bulk ? null : () => _download(spec),
                    icon: const Icon(Icons.download, size: 18),
                    label: Text(context.l10n.download),
                  ),
                // The files' addresses, to download by hand and import.
                if (status != ModelStatus.installed)
                  TextButton.icon(
                    key: ValueKey('model-links-${spec.id}'),
                    onPressed: () => _links(spec),
                    icon: const Icon(Icons.link, size: 18),
                    label: Tooltip(message: context.l10n.modelLinksTooltip, child: Text(context.l10n.modelLinks)),
                  ),
                if (status != null && status != ModelStatus.missing && progress == null) ...[
                  TextButton(onPressed: _bulk ? null : () => _verify(spec), child: Text(context.l10n.verify)),
                  TextButton(onPressed: _bulk ? null : () => _delete(spec), child: Text(context.l10n.delete)),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
