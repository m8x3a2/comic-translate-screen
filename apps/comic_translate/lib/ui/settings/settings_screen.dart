/// Settings (original `app/ui/settings/*`, without the account and
/// credits pages). Every change is saved at once.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../../state/settings_reset.dart';
import '../common/labels.dart';
import '../common/phone_layout.dart';
import 'history_section.dart';
import 'keys_section.dart';
import 'models_section.dart';
import 'profiles_section.dart';
import 'screen_history_section.dart';
import 'sections/storage_section.dart';
import 'sections/about_section.dart';
import 'sections/cleaning_section.dart';
import 'sections/exchange_section.dart';
import 'sections/export_section.dart';
import 'sections/general_section.dart';
import 'sections/ocr_section.dart';
import 'sections/screen/screen_section.dart';
import 'sections/text_section.dart';
import 'sections/translator_section.dart';
import 'sections/upscale_section.dart';
import 'settings_controls.dart';
import 'settings_place.dart';
import 'settings_search.dart';
import 'settings_section.dart';
import 'settings_sets.dart';
import 'transfer_section.dart';

export 'settings_controls.dart';
export 'settings_section.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.initial = SettingsSection.general, this.panel = false});

  final SettingsSection initial;

  /// Shown as a panel beside the page (see `settings_place.dart`), not over
  /// the whole window.
  final bool panel;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late var _section = widget.initial;

  /// Changes after a reset, so every field shows the default again.
  var _resets = 0;

  // The search through the settings.
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  /// The settings found are shown instead of the section.
  var _results = false;

  /// The panel's search row is open.
  var _panelSearch = false;

  /// What can be found, per section (gathered from the sections built out
  /// of sight); null until gathered for this search.
  Map<SettingsSection, List<SettingUnit>>? _index;
  List<SettingHit> _hits = const [];
  final _hidden = {for (final s in SettingsSection.values) s: GlobalKey()};
  final _shown = GlobalKey();
  final _area = GlobalKey();

  /// The setting just gone to, lit for a moment (in [_area]).
  Rect? _flash;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    // Ctrl+F over the whole window: wherever the focus is (the panel's comes
    // from the window's keys).
    if (!widget.panel) HardwareKeyboard.instance.addHandler(_onKey);
    settingsGoTo.addListener(_onGoTo);
  }

  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.keyF) return false;
    final keys = HardwareKeyboard.instance;
    if (!keys.isControlPressed || keys.isShiftPressed || keys.isAltPressed) return false;
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return false;
    _openSearch();
    return true;
  }

  @override
  void dispose() {
    if (!widget.panel) HardwareKeyboard.instance.removeHandler(_onKey);
    settingsGoTo.removeListener(_onGoTo);
    _search.dispose();
    _searchFocus.dispose();
    _flashTimer?.cancel();
    super.dispose();
  }

  bool get _searching => _results && _search.text.trim().isNotEmpty;

  /// The Screen Translator's settings are shown (else the comics'). "Chat
  /// sites" is on both sides: it keeps the side it was opened from.
  bool get _screenSide => bothSides.contains(_section) ? _sideOfBoth : screenSections.contains(_section);
  var _sideOfBoth = false;

  void _onGoTo() {
    final to = settingsGoTo.value;
    if (to == null || !mounted) return;
    settingsGoTo.value = null;
    setState(() {
      if (bothSides.contains(to)) _sideOfBoth = _screenSide;
      _section = to;
      _results = false;
    });
  }

  /// "Comics / Screen" at the top of the sections: each has its own list.
  Widget _sideSwitch(BuildContext context, {bool compact = false}) {
    final l = context.l10n;
    void go(bool screen) => setState(() {
      _section = screen ? SettingsSection.screen : SettingsSection.general;
      _results = false;
    });
    if (compact) {
      return IconButton(
        tooltip: _screenSide ? l.settingsSideComics : l.settingsSideScreen,
        onPressed: () => go(!_screenSide),
        icon: Icon(_screenSide ? Icons.auto_stories_outlined : Icons.screenshot_monitor_outlined),
      );
    }
    return SegmentedButton<bool>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(value: false, icon: const Icon(Icons.auto_stories_outlined), label: Text(l.settingsSideComics)),
        ButtonSegment(
          value: true,
          icon: const Icon(Icons.screenshot_monitor_outlined),
          label: Text(l.settingsSideScreen),
        ),
      ],
      selected: {_screenSide},
      onSelectionChanged: (v) => go(v.first),
    );
  }

  Widget _sectionBody(SettingsSection s) => switch (s) {
    SettingsSection.general => const GeneralSection(),
    SettingsSection.translator => const TranslatorSection(),
    SettingsSection.exchange => const ExchangeSection(),
    SettingsSection.ocr => const OcrSection(),
    SettingsSection.screen => const ScreenSection(ScreenSettingsTab.main),
    SettingsSection.screenPlate => const ScreenSection(ScreenSettingsTab.plate),
    SettingsSection.screenDisplay => const ScreenSection(ScreenSettingsTab.display),
    SettingsSection.screenFrames => const ScreenSection(ScreenSettingsTab.frames),
    SettingsSection.screenRead => const ScreenSection(ScreenSettingsTab.read),
    SettingsSection.screenTranslator => const ScreenSection(ScreenSettingsTab.translator),
    SettingsSection.screenKeys => const ScreenSection(ScreenSettingsTab.keys),
    SettingsSection.screenSets => const ScreenSection(ScreenSettingsTab.sets),
    SettingsSection.screenHistory => const ScreenHistorySection(),
    SettingsSection.cleaning => const CleaningSection(),
    SettingsSection.text => const TextSection(),
    SettingsSection.upscale => const UpscaleSection(),
    SettingsSection.export => const ExportSection(),
    SettingsSection.keys => const KeysSection(),
    SettingsSection.models => const ModelsSection(),
    SettingsSection.profiles => ProfilesSection(screen: _screenSide),
    SettingsSection.history => const HistorySection(),
    SettingsSection.transfer => const TransferSection(),
    SettingsSection.storage => const StorageSection(),
    SettingsSection.about => const AboutSection(),
  };

  void _openSearch() {
    setState(() => _panelSearch = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _searchFocus.requestFocus();
      _search.selection = TextSelection(baseOffset: 0, extentOffset: _search.text.length);
      if (_search.text.trim().isNotEmpty) _showResults();
    });
  }

  void _showResults() {
    if (_results) return;
    setState(() {
      _results = true;
      _index = null;
    });
  }

  /// Esc: clears the words; with none, closes the panel's search row.
  void _clearSearch() {
    if (_search.text.isEmpty) {
      setState(() => _panelSearch = false);
      _searchFocus.unfocus();
      return;
    }
    _search.clear();
    setState(() => _results = false);
  }

  /// Gathers what can be found from the sections built out of sight.
  void _gather() {
    if (!mounted || !_searching || _index != null) return;
    final index = <SettingsSection, List<SettingUnit>>{};
    for (final e in _hidden.entries) {
      final context = e.value.currentContext;
      if (context is Element) index[e.key] = collectSettings(context);
    }
    setState(() => _index = index);
  }

  /// Opens the section of [hit] and scrolls to the setting, lit for a moment.
  void _go(SettingHit hit) {
    _searchFocus.unfocus();
    setState(() {
      _section = hit.section;
      _results = false;
      _flash = null;
    });
    if (hit.index >= 0) WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(hit));
  }

  Future<void> _reveal(SettingHit hit) async {
    final context = _shown.currentContext;
    if (!mounted || context is! Element) return;
    final units = collectSettings(context);
    final unit = hit.index < units.length && units[hit.index].label == hit.label
        ? units[hit.index]
        : units.where((u) => u.label == hit.label).firstOrNull;
    if (unit == null) return;
    await Scrollable.ensureVisible(
      unit.element,
      alignment: 0.2,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
    if (!mounted || !unit.element.mounted) return;
    final box = unit.element.renderObject, area = _area.currentContext?.findRenderObject();
    if (box is! RenderBox || area is! RenderBox || !box.attached || !box.hasSize) return;
    setState(() => _flash = box.localToGlobal(Offset.zero, ancestor: area) & box.size);
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _flash = null);
    });
  }

  Widget _searchField(BuildContext context) {
    final l = context.l10n;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _clearSearch},
      child: TextField(
        key: const ValueKey('settings-search'),
        controller: _search,
        focusNode: _searchFocus,
        decoration: InputDecoration(
          isDense: true,
          hintText: l.settingsSearchHint,
          hintStyle: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          prefixIcon: const Icon(Icons.search),
          border: const OutlineInputBorder(),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(tooltip: l.settingsSearchClear, icon: const Icon(Icons.close), onPressed: _clearSearch),
        ),
        onChanged: (text) {
          if (text.trim().isEmpty) {
            setState(() => _results = false);
          } else if (!_results) {
            _showResults();
          } else {
            setState(() {});
          }
        },
        onTap: () {
          if (_search.text.trim().isNotEmpty) _showResults();
        },
        // Enter goes to the first setting found; with none, the words stay to be changed.
        onEditingComplete: () {},
        onSubmitted: (_) {
          if (_searching && _hits.isNotEmpty) _go(_hits.first);
        },
      ),
    );
  }

  /// The settings found (and, out of sight, every section built to gather
  /// them).
  Widget _resultsView(BuildContext context, Map<SettingsSection, (IconData, String)> titles) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final index = _index;
    if (index == null) WidgetsBinding.instance.addPostFrameCallback((_) => _gather());
    final stems = queryStems(_search.text);
    _hits = index == null
        ? const []
        : searchSettings(index, {
            // The screen's sections share names with the comics' ("Recognition"):
            // found ones say whose they are (2026-12-07).
            for (final e in titles.entries)
              e.key: screenSections.contains(e.key) ? '${l.settingsSideScreen} → ${e.value.$2}' : e.value.$2,
          }, _search.text);
    final bold = TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.primary);
    final shown = _hits.take(100).toList();
    return Stack(
      children: [
        Positioned.fill(
          child: index == null
              ? const SizedBox.shrink()
              : ListView(
                  padding: widget.panel
                      ? const EdgeInsets.fromLTRB(8, 8, 8, 24)
                      : const EdgeInsets.fromLTRB(24, 16, 24, 32),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      child: Text(
                        _hits.isEmpty ? l.settingsSearchNone : l.settingsSearchCount(_hits.length),
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                    for (final hit in shown)
                      ListTile(
                        key: ValueKey('hit/${hit.section.name}/${hit.index}'),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        leading: Icon(titles[hit.section]!.$1),
                        title: Text.rich(TextSpan(children: highlightSpans(hit.label, stems, bold))),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              hit.wholeSection
                                  ? l.settingsSearchSection
                                  : [titles[hit.section]!.$2, ?hit.group].join(' › '),
                              style: theme.textTheme.bodySmall,
                            ),
                            if (hit.snippet case final snippet?)
                              Text.rich(
                                TextSpan(children: highlightSpans(snippetOf(snippet, stems), stems, bold)),
                                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                              ),
                          ],
                        ),
                        onTap: () => _go(hit),
                      ),
                  ],
                ),
        ),
        // Every section, built out of sight to gather what can be found.
        Offstage(
          child: TickerMode(
            enabled: false,
            child: SingleChildScrollView(
              child: SizedBox(
                width: 720,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final s in SettingsSection.values) KeyedSubtree(key: _hidden[s], child: _sectionBody(s)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static SettingsPart? _partOf(SettingsSection s) => switch (s) {
    SettingsSection.general => SettingsPart.general,
    SettingsSection.translator => SettingsPart.translator,
    SettingsSection.exchange => SettingsPart.exchange,
    SettingsSection.ocr => SettingsPart.ocr,
    SettingsSection.screen ||
    SettingsSection.screenPlate ||
    SettingsSection.screenDisplay ||
    SettingsSection.screenFrames ||
    SettingsSection.screenRead ||
    SettingsSection.screenTranslator ||
    SettingsSection.screenKeys ||
    SettingsSection.screenSets ||
    SettingsSection.screenHistory => null,
    SettingsSection.cleaning => SettingsPart.cleaning,
    SettingsSection.text => SettingsPart.text,
    SettingsSection.upscale => SettingsPart.upscale,
    SettingsSection.export => SettingsPart.export,
    SettingsSection.keys => SettingsPart.keys,
    SettingsSection.models => SettingsPart.models,
    SettingsSection.profiles => null,
    SettingsSection.history => null,
    SettingsSection.transfer => null,
    SettingsSection.storage => null,
    SettingsSection.about => null,
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final titles = {
      SettingsSection.general: (Icons.tune, l.settingsGeneral),
      SettingsSection.translator: (Icons.translate, l.settingsTranslator),
      SettingsSection.exchange: (Icons.forum_outlined, l.chatTitle),
      SettingsSection.ocr: (Icons.document_scanner_outlined, l.settingsOcr),
      SettingsSection.screen: (Icons.screenshot_monitor_outlined, l.screenPartMain),
      SettingsSection.screenPlate: (Icons.subtitles_outlined, l.screenPartPlate),
      SettingsSection.screenDisplay: (Icons.touch_app_outlined, l.screenPartDisplay),
      SettingsSection.screenFrames: (Icons.crop_free, l.screenPartFrames),
      SettingsSection.screenRead: (Icons.document_scanner_outlined, l.screenPartRead),
      SettingsSection.screenTranslator: (Icons.translate, l.screenPartTranslator),
      SettingsSection.screenKeys: (Icons.keyboard_outlined, l.screenPartKeys),
      SettingsSection.screenSets: (Icons.view_quilt_outlined, l.screenSets),
      SettingsSection.screenHistory: (Icons.history, l.screenHistory),
      SettingsSection.cleaning: (Icons.cleaning_services_outlined, l.settingsCleaning),
      SettingsSection.text: (Icons.text_fields, l.settingsText),
      SettingsSection.upscale: (Icons.zoom_out_map, l.settingsUpscale),
      SettingsSection.export: (Icons.save_alt, l.settingsExport),
      SettingsSection.keys: (Icons.keyboard_outlined, l.settingsKeys),
      SettingsSection.models: (Icons.memory, l.settingsModels),
      SettingsSection.profiles: (Icons.bookmarks_outlined, l.settingsProfiles),
      SettingsSection.history: (Icons.history, l.settingsHistory),
      SettingsSection.transfer: (Icons.import_export, l.settingsTransfer),
      SettingsSection.storage: (Icons.storage_outlined, l.settingsStorage),
      SettingsSection.about: (Icons.info_outline, l.settingsAbout),
    };
    final locked = ref.watch(settingsProvider.select((s) => s.lockedParts));
    // A phone: the sections as icons, as in the panel.
    final narrow = widget.panel || isPhoneLayout(context);
    final Widget page = SingleChildScrollView(
      key: ValueKey(_section),
      padding: narrow ? const EdgeInsets.fromLTRB(16, 16, 16, 24) : const EdgeInsets.fromLTRB(32, 24, 32, 32),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      titles[_section]!.$2,
                      style: widget.panel ? theme.textTheme.titleLarge : theme.textTheme.headlineSmall,
                    ),
                  ),
                  // Sets and templates leave a locked section alone.
                  if (_partOf(_section) case final part? when part != SettingsPart.models) SectionLockButton(part),
                ],
              ),
              const SizedBox(height: 16),
              KeyedSubtree(
                key: _shown,
                child: SettingsJump(
                  go: (section, label) => _go(SettingHit(section: section, index: 0, label: label)),
                  child: KeyedSubtree(key: ValueKey('$_section/$_resets'), child: _sectionBody(_section)),
                ),
              ),
              if (_partOf(_section) case final part?)
                _ResetButtons(
                  section: titles[_section]!.$2,
                  part: part,
                  all: _section == SettingsSection.general,
                  onReset: () => setState(() => _resets++),
                ),
            ],
          ),
        ),
      ),
    );
    // The settings found instead of the section while searching; the setting
    // gone to lit for a moment.
    final content = Stack(
      key: _area,
      children: [
        Positioned.fill(child: _searching ? _resultsView(context, titles) : page),
        if (_flash case final flash?)
          Positioned.fromRect(
            rect: flash.inflate(6),
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  border: Border.all(color: theme.colorScheme.primary, width: 2),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
      ],
    );
    // Ctrl+F: the search (the panel's comes from the window's keys).
    ref.listen(settingsSearchRequestProvider, (_, _) {
      if (widget.panel) _openSearch();
    });
    // Narrow: the sections as icons, the names in tooltips.
    Widget rail() => SizedBox(
      width: 52,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        children: [
          _sideSwitch(context, compact: true),
          for (final e in titles.entries)
            if (screenSections.contains(e.key) == _screenSide || bothSides.contains(e.key))
              IconButton(
                tooltip: e.value.$2,
                isSelected: e.key == _section && !_searching,
                style: IconButton.styleFrom(
                  backgroundColor: e.key == _section && !_searching ? theme.colorScheme.secondaryContainer : null,
                ),
                onPressed: () => setState(() {
                  if (bothSides.contains(e.key)) _sideOfBoth = _screenSide;
                  _section = e.key;
                  _results = false;
                }),
                icon: Icon(e.value.$1),
              ),
        ],
      ),
    );
    void toggleSearch() {
      if (_panelSearch) {
        _search.clear();
        setState(() {
          _panelSearch = false;
          _results = false;
        });
      } else {
        _openSearch();
      }
    }

    if (!widget.panel && narrow) {
      return Scaffold(
        appBar: AppBar(
          title: Text(l.settings),
          actions: [
            IconButton(
              tooltip: l.settingsSearchOpen,
              isSelected: _panelSearch,
              onPressed: toggleSearch,
              icon: const Icon(Icons.search),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Column(
          children: [
            if (_panelSearch) Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: _searchField(context)),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  rail(),
                  const VerticalDivider(width: 1),
                  Expanded(child: content),
                ],
              ),
            ),
          ],
        ),
      );
    }
    if (widget.panel) {
      return Material(
        color: theme.colorScheme.surface,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
              child: Row(
                children: [
                  const Icon(Icons.settings_outlined, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(l.settings, style: theme.textTheme.titleMedium)),
                  IconButton(
                    tooltip: l.settingsSearchOpen,
                    isSelected: _panelSearch,
                    onPressed: toggleSearch,
                    icon: const Icon(Icons.search),
                  ),
                  IconButton(
                    tooltip: l.settingsFullWindow,
                    onPressed: () => switchSettingsView(context, ref, toPanel: false, section: _section),
                    icon: const Icon(Icons.open_in_full),
                  ),
                  IconButton(
                    tooltip: l.close,
                    onPressed: () => ref.read(settingsPanelProvider.notifier).close(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            if (_panelSearch) Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: _searchField(context)),
            const Divider(height: 1),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  rail(),
                  const VerticalDivider(width: 1),
                  Expanded(child: content),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(l.settings),
        actions: [
          IconButton(
            tooltip: l.settingsAsPanel,
            onPressed: () => switchSettingsView(context, ref, toPanel: true, section: _section),
            icon: const Icon(Icons.vertical_split_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Row(
        children: [
          SizedBox(
            width: 270,
            child: Column(
              children: [
                Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 0), child: _sideSwitch(context)),
                Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 0), child: _searchField(context)),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(8),
                    children: [
                      for (final e in titles.entries)
                        if (screenSections.contains(e.key) == _screenSide || bothSides.contains(e.key))
                          ListTile(
                            leading: Icon(e.value.$1),
                            title: Text(e.value.$2),
                            trailing: locked.contains(_partOf(e.key)?.name)
                                ? Tooltip(message: l.sectionLocked, child: const Icon(Icons.lock, size: 16))
                                : null,
                            selected: e.key == _section && !_searching,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            onTap: () => setState(() {
                              if (bothSides.contains(e.key)) _sideOfBoth = _screenSide;
                              _section = e.key;
                              _results = false;
                            }),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: content),
        ],
      ),
    );
  }
}

// Small building blocks.

/// "Reset this section" (and, in General, "Reset all settings"), asking
/// first.
class _ResetButtons extends ConsumerWidget {
  const _ResetButtons({required this.section, required this.part, required this.all, required this.onReset});

  final String section;
  final SettingsPart part;
  final bool all;
  final VoidCallback onReset;

  Future<void> _reset(BuildContext context, WidgetRef ref, {required bool everything}) async {
    final l = context.l10n;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.restart_alt),
        title: Text(l.settingsResetTitle),
        content: Text(everything ? l.settingsResetAllBody : l.settingsResetBody(section)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.reset)),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    final registry = ref.read(servicesProvider).registry;
    // Saved in the background, as every other change here.
    ref.read(settingsProvider.notifier).change((s) => resetSettings(s, registry, part: everything ? null : part));
    ref.read(servicesProvider).appLog.info('settings_reset', {'part': everything ? 'all' : part.name});
    onReset();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.settingsResetDone)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: () => _reset(context, ref, everything: false),
            icon: const Icon(Icons.restart_alt),
            label: Text(l.settingsReset),
          ),
          if (all)
            OutlinedButton.icon(
              onPressed: () => _reset(context, ref, everything: true),
              icon: const Icon(Icons.settings_backup_restore),
              label: Text(l.settingsResetAll),
            ),
        ],
      ),
    );
  }
}
