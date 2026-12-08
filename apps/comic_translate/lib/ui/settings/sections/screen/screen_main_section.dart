/// The Screen Translator's "Main", "Plate", "Display and touches" and
/// "Frames" tabs.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../screen/screen_mode.dart';
import '../../../../screen/screen_pipeline.dart' show screenSettings;
import '../../../../render/bundled_fonts.dart' show systemFontSetting;
import '../../../common/font_sets.dart';
import '../../../common/font_picker.dart' show FontName;
import '../../../common/fonts.dart' show addedFontsProvider, availableFonts;
import '../../../common/phone_layout.dart';
import '../../../common/help_dialog.dart';
import '../../../common/labels.dart';
import '../../../common/language_menu.dart';
import '../../../common/plugin_form.dart';
import '../../../common/plugin_strings.dart';
import '../../screen_settings_parts.dart';
import '../../settings_controls.dart';
import 'screen_profile_panel.dart';
import 'screen_section.dart';

/// The screen translator's main settings and display presets.
class ScreenMainSection extends ConsumerWidget {
  const ScreenMainSection({
    super.key,
    required this.part,
    required this.s,
    required this.t,
    required this.registry,
    required this.tool,
  });

  /// Which tab: the main settings, the plate, the display and touches, or
  /// the frames.
  final ScreenSettingsTab part;
  final AppSettings s;
  final ScreenToolSettings t;
  final PluginRegistry registry;
  final void Function(ScreenToolSettings Function(ScreenToolSettings t)) tool;

  Widget _preset(BuildContext context, AppLocalizations l, ThemeData theme) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      SegmentedButton<bool>(
        showSelectedIcon: false,
        emptySelectionAllowed: true,
        segments: [
          ButtonSegment(
            value: false,
            label: Text(l.screenViewSimple),
            icon: isPhoneLayout(context) ? null : const Icon(Icons.tune),
            tooltip: l.screenViewSimpleTip,
          ),
          ButtonSegment(
            value: true,
            label: Text(l.screenViewFull),
            icon: isPhoneLayout(context) ? null : const Icon(Icons.settings_suggest_outlined),
            tooltip: l.screenViewFullTip,
          ),
        ],
        selected: {?t.frameControls},
        onSelectionChanged: (v) {
          if (v.isNotEmpty) tool((t) => t.withFrameControls(v.first));
        },
      ),
      const SizedBox(height: 4),
      Text(l.screenViewHelp, style: theme.textTheme.bodySmall),
      if (t.frameControls == null) Text(l.screenViewCustom, style: theme.textTheme.bodySmall),
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final translators = registry.available(
      PluginKind.translator,
      platform: PlatformId.fromOperatingSystem(Platform.operatingSystem),
    );
    String name(String id) => registry.contains(id) ? pluginName(context, registry.info(id)) : id;
    // "Own server": each of its connections by name (the owner's wish: which
    // server, and to choose one).
    String own(String profile) => '${name('openai_compatible')}: ${ownServerConnectionName(s, profile, l)}';
    final connections = ['', ...s.ownServerNames.keys];
    String programName() => s.translator == 'openai_compatible' ? own(s.ownServerProfile) : name(s.translator);
    final screen = screenSettings(s);
    final chosen = screen.translator;
    final info = registry.contains(chosen) ? registry.info(chosen) : null;
    final endpoint = info?.endpointFor(PluginConfig.resolve(info.settings, screen.pluginValues(chosen)));
    final together = s.screenOcr.together && registry.contains(s.screenOcr.engine);
    // The model's limit of pictures in one request, for "Merge frames".
    final reader = screenOcrLabel(s, registry, l, name);
    final mergeHelp = reader.byModel && reader.maxPictures != null
        ? '${l.screenOneRequestHelp} ${l.screenMergeLimit(reader.maxPictures!)}'
        : l.screenOneRequestHelp;
    bool isPlate(int plate, int text) => t.look == ScreenLook.plate && t.plateColour == plate && t.textColour == text;
    final look = t.look == ScreenLook.inPlace
        ? 'inPlace'
        : isPlate(t.quickPlate1, t.quickText1)
        ? 'dark'
        : isPlate(t.quickPlate2, t.quickText2)
        ? 'light'
        : 'mine';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (part == ScreenSettingsTab.main) ...[
          Text(l.screenSettingsIntro),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.start,
            children: [
              // Already working beside the program: off.
              ref.watch(screenModeProvider)
                  ? FilledButton.tonalIcon(
                      onPressed: () => ref.read(screenModeProvider.notifier).set(false),
                      icon: const Icon(Icons.power_settings_new),
                      label: Text(l.screenTurnOff),
                    )
                  : FilledButton.icon(
                      onPressed: () => ref.read(screenRequestProvider.notifier).ask(ScreenRequest.start),
                      icon: const Icon(Icons.translate),
                      label: Text(l.screenStart),
                    ),
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: _preset(context, l, theme)),
              OutlinedButton.icon(
                onPressed: () => showHelp(context, HelpTopic.screen),
                icon: const Icon(Icons.help_outline),
                label: Text(l.helpTitle),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
        if (part == ScreenSettingsTab.main)
          SettingsGroup(
            title: l.screenGroupTranslation,
            children: [
              const ScreenProfilePanel(),
              if (t.profile == ScreenProfile.own) ...[
                if (together)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(l.screenTranslatorByModel, style: theme.textTheme.bodySmall),
                  ),
                // Not called while the reading model translates (the owner, 2026-12-08:
                // "why choose it here"): shown again with "OCR + translation".
                if (!together)
                  SettingsDropdown<String>(
                    label: l.screenTranslatorLabel,
                    value: t.translator,
                    options: {
                      ScreenToolSettings.sameTranslator: l.screenTranslatorSame(programName()),
                      for (final p in translators)
                        if (p.id == 'openai_compatible')
                          for (final c in connections) '${ScreenToolSettings.ownServerPrefix}$c': own(c)
                        else
                          p.id: name(p.id),
                      if (t.translator != ScreenToolSettings.sameTranslator &&
                          t.ownServerProfile == null &&
                          !translators.any((p) => p.id == t.translator))
                        t.translator: name(t.translator),
                      if (t.ownServerProfile case final p? when !connections.contains(p)) t.translator: own(''),
                    },
                    onChanged: (v) => tool((t) => t.copyWith(translator: v)),
                    help: l.screenTranslatorHelp,
                  ),
                // The offline translator chosen for the screen: its own level
                // and "quicker" (the program's stay as they are).
                if (!together && t.translator == 'opus_mt' && registry.contains('opus_mt'))
                  PluginSettingsForm(
                    registry.info('opus_mt'),
                    key: const ValueKey('screen.opus_mt'),
                    settingsOf: screenSettings,
                    write: (s, key, value) => s.screenTool = s.screenTool.withTranslatorValue('opus_mt', key, value),
                  ),
                if (endpoint != null && !together)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      l.screenSendsTo(endpoint.host),
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                    ),
                  ),
                LanguageFormField(
                  label: l.screenSourceLabel,
                  help: l.screenSourceHelp,
                  menu: LanguageMenu(
                    value: t.sourceLanguage.isEmpty ? s.sourceLanguage : t.sourceLanguage,
                    languages: Languages.sources.toList(),
                    recent: s.recentSources,
                    popular: Languages.popularSources,
                    autoLabel: l.screenSourceAuto,
                    // The screen's own OCR: the languages it cannot read are marked.
                    reads: registry.contains(screen.ocr) ? registry.info(screen.ocr).reads : null,
                    readers: ocrReaders(context, registry, screen.ocr),
                  ),
                  onChanged: (v) {
                    tool((t) => t.copyWith(sourceLanguage: v));
                    changeSettings(ref, (s) => s.rememberLanguages(source: v));
                  },
                ),
                SettingsDropdown<ScreenContent>(
                  label: l.screenContentLabel,
                  value: t.content,
                  options: {ScreenContent.screens: l.screenContentScreens, ScreenContent.comics: l.screenContentComics},
                  onChanged: (v) => tool((t) => t.copyWith(content: v)),
                  help: l.screenContentHelp,
                ),
              ],
            ],
          ),
        if (part == ScreenSettingsTab.display)
          SettingsGroup(
            title: l.screenDisplay,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: SegmentedButton<ScreenDisplay>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: ScreenDisplay.over,
                      label: Text(l.screenDisplayOver),
                      icon: const Icon(Icons.layers_outlined),
                      tooltip: l.screenDisplayOverHelp,
                    ),
                    ButtonSegment(
                      value: ScreenDisplay.window,
                      label: Text(l.screenDisplayWindow),
                      icon: const Icon(Icons.picture_in_picture_alt_outlined),
                      tooltip: l.screenDisplayWindowHelp,
                    ),
                  ],
                  selected: {t.display},
                  onSelectionChanged: (v) => tool((t) => t.copyWith(display: v.first)),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                t.display == ScreenDisplay.window ? l.screenDisplayWindowSteps : l.screenDisplayOverSteps,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              settingsSwitch(
                l.screenFrameButtons,
                t.frameButtons,
                (v) => tool((t) => t.copyWith(frameButtons: v)),
                help: t.display == ScreenDisplay.window && !t.frameButtons
                    ? '${l.screenFrameButtonsHelp} ${l.screenFrameButtonsWindowHint}'
                    : l.screenFrameButtonsHelp,
              ),
              settingsSwitch(
                l.screenHighlight,
                t.highlight,
                (v) => tool((t) => t.copyWith(highlight: v)),
                help: l.screenHighlightHelp,
              ),
              if (t.display == ScreenDisplay.over)
                SettingsDropdown<String>(
                  label: l.screenPlateTouch,
                  value: t.wholeScreenTouch
                      ? 'screen'
                      : (!t.tapToClose ? 'through' : (t.swipeToClose ? 'swipe' : 'tap')),
                  options: {
                    'tap': l.screenPlateTap,
                    'swipe': l.screenPlateSwipe,
                    'screen': l.screenPlateWholeScreen,
                    'through': l.screenPlateThrough,
                  },
                  help: l.screenPlateTouchHelp2,
                  onChanged: (v) => tool(
                    (t) => t.copyWith(
                      tapToClose: v != 'through',
                      swipeToClose: v == 'swipe' || v == 'screen',
                      wholeScreenTouch: v == 'screen',
                    ),
                  ),
                ),
              SettingsDropdown<bool>(
                label: l.screenMenuFit,
                value: t.menuShrink,
                options: {false: l.screenMenuScroll, true: l.screenMenuShrink},
                help: l.screenMenuFitHelp,
                onChanged: (v) => tool((t) => t.copyWith(menuShrink: v)),
              ),
              settingsSwitch(
                l.screenWindowOriginal,
                t.windowOriginal,
                (v) => tool((t) => t.copyWith(windowOriginal: v)),
                help: l.screenWindowOriginalHelp,
              ),
              settingsSwitch(
                l.screenEscToClose,
                t.escToClose,
                (v) => tool((t) => t.copyWith(escToClose: v)),
                help: l.screenEscToCloseHelp,
              ),
            ],
          ),
        if (part == ScreenSettingsTab.plate)
          SettingsGroup(
            title: l.screenLook,
            children: [
              ScreenPlatePreview(
                settings: t,
                original: l.screenPreviewOriginal,
                translation: l.screenPreviewTranslation,
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: 'dark', label: Text(l.screenLookPlate)),
                    ButtonSegment(value: 'light', label: Text(l.screenLookLight)),
                    ButtonSegment(value: 'inPlace', label: Text(l.screenLookInPlace)),
                    ButtonSegment(value: 'mine', label: Text(l.screenLookMine)),
                  ],
                  selected: {look},
                  onSelectionChanged: (v) => tool(
                    (t) => switch (v.first) {
                      'dark' => t.copyWith(look: ScreenLook.plate, plateColour: t.quickPlate1, textColour: t.quickText1),
                      'light' => t.copyWith(look: ScreenLook.plate, plateColour: t.quickPlate2, textColour: t.quickText2),
                      'inPlace' => t.copyWith(look: ScreenLook.inPlace),
                      // My colours: the yellow of subtitles to start with.
                      _ => t.copyWith(look: ScreenLook.plate, textColour: look == 'mine' ? t.textColour : 0xFFFFEB3B),
                    },
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(l.screenLookHelp, style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              if (t.look == ScreenLook.plate) ...[
                ColourSwatches(
                  label: l.screenPlateColour,
                  colours: plateSwatches,
                  value: t.plateColour,
                  onChanged: (c) => tool((t) => t.copyWith(plateColour: c)),
                ),
                settingsSlider(
                  context,
                  l.screenOpacity('${(t.plateOpacity * 100).round()}'),
                  t.plateOpacity,
                  0.3,
                  1.0,
                  14,
                  (v) => tool((t) => t.copyWith(plateOpacity: v)),
                ),
                const SizedBox(height: 16),
                ColourSwatches(
                  label: l.screenTextColour,
                  colours: textSwatches,
                  value: t.textColour,
                  onChanged: (c) => tool((t) => t.copyWith(textColour: c)),
                ),
                // The quick plates (idea 14): these colours into one of them.
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(l.screenQuickColours, style: theme.textTheme.labelLarge),
                    OutlinedButton(
                      onPressed: () => tool((t) => t.copyWith(quickPlate1: t.plateColour, quickText1: t.textColour)),
                      child: Text(l.screenQuickSet('1')),
                    ),
                    OutlinedButton(
                      onPressed: () => tool((t) => t.copyWith(quickPlate2: t.plateColour, quickText2: t.textColour)),
                      child: Text(l.screenQuickSet('2')),
                    ),
                    TextButton(
                      onPressed: () => tool(
                        (t) => t.copyWith(
                          quickPlate1: ScreenToolSettings.darkPlate,
                          quickText1: ScreenToolSettings.lightText,
                          quickPlate2: ScreenToolSettings.lightPlate,
                          quickText2: ScreenToolSettings.darkText,
                        ),
                      ),
                      child: Text(l.screenQuickReset),
                    ),
                  ],
                ),
                Text(l.screenQuickHelp, style: theme.textTheme.bodySmall),
                const SizedBox(height: 12),
              ],
              SettingsDropdown<ScreenTextCase>(
                label: l.screenTextCase,
                value: t.textCase,
                options: {
                  ScreenTextCase.asIs: l.textCaseAsIs,
                  ScreenTextCase.source: l.textCaseSource,
                  ScreenTextCase.normal: l.textCaseNormal,
                  ScreenTextCase.upper: l.textCaseUpper,
                  ScreenTextCase.lower: l.textCaseLower,
                },
                onChanged: (v) => tool((t) => t.copyWith(textCase: v)),
                info: l.textCaseInfo,
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.hyphenate),
                subtitle: Text(l.screenHyphenateHelp),
                value: t.hyphenate,
                onChanged: (v) => tool((t) => t.copyWith(hyphenate: v)),
              ),
              if (t.hyphenate)
                HyphenMarkField(
                  label: l.hyphenMark,
                  help: l.hyphenMarkHelp,
                  value: t.hyphenMark,
                  onChanged: (v) => tool((t) => t.copyWith(hyphenMark: v)),
                ),
              Text(l.screenTextSize, style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: false, label: Text(l.screenSizeAuto)),
                    ButtonSegment(value: true, label: Text(l.screenSizeOwn)),
                  ],
                  selected: {t.fontSize > 0},
                  onSelectionChanged: (v) => tool((t) => t.copyWith(fontSize: v.first ? 18 : 0)),
                ),
              ),
              if (t.fontSize > 0)
                settingsSlider(
                  context,
                  l.screenSizeOwnValue(t.fontSize),
                  t.fontSize.toDouble(),
                  ScreenToolSettings.smallestFont.toDouble(),
                  72,
                  64,
                  (v) => tool((t) => t.copyWith(fontSize: v.round())),
                )
              else
                settingsSlider(
                  context,
                  l.screenSizeScale('${(t.fontScale * 100).round()}'),
                  t.fontScale,
                  ScreenToolSettings.minScale,
                  ScreenToolSettings.maxScale,
                  25,
                  (v) => tool((t) => t.copyWith(fontScale: (v * 10).round() / 10)),
                ),
              Text(l.screenSizeHelp, style: theme.textTheme.bodySmall),
              if (t.fontSize == 0)
                settingsSlider(
                  context,
                  l.screenMinFont(t.minFont),
                  t.minFont.toDouble(),
                  ScreenToolSettings.smallestFont.toDouble(),
                  32,
                  24,
                  (v) => tool((t) => t.copyWith(minFont: v.round())),
                ),
              // The translations' font (the owner's wish of 2026-12-06): the
              // system's by default, as before.
              Consumer(
                builder: (context, ref, _) {
                  final choices = [
                    for (final f in availableFonts())
                      if (f != systemFontSetting) f,
                    ...ref.watch(addedFontsProvider),
                    if (t.font.isNotEmpty &&
                        !availableFonts().contains(t.font) &&
                        !ref.watch(addedFontsProvider).contains(t.font))
                      t.font,
                  ];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('screen/font/${t.font}'),
                      initialValue: t.font,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: l.screenFont),
                      items: [
                        DropdownMenuItem(
                          value: '',
                          child: FontName(systemFontSetting, label: l.systemFont),
                        ),
                        for (final f in choices) DropdownMenuItem(value: f, child: FontName(f)),
                      ],
                      onChanged: t.autoFont ? null : (v) => tool((t) => t.copyWith(font: v ?? '')),
                    ),
                  );
                },
              ),
              settingsSwitch(
                l.screenAutoFont,
                t.autoFont,
                (v) => tool((t) => t.copyWith(autoFont: v)),
                help: l.screenAutoFontHelp,
              ),
              if (t.autoFont)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FontSetChoice(value: t.fontSet, onChanged: (v) => tool((t) => t.copyWith(fontSet: v))),
                ),
              settingsSwitch(
                l.screenSizeEach,
                t.sizeEach,
                (v) => tool((t) => t.copyWith(sizeEach: v)),
                help: l.screenSizeEachHelp,
              ),
              settingsSwitch(l.screenAlignLeft, t.alignLeft, (v) => tool((t) => t.copyWith(alignLeft: v))),
            ],
          ),
        if (part == ScreenSettingsTab.frames)
          SettingsGroup(
            title: l.screenGroupFrames,
            children: [
              settingsSwitch(
                l.screenWholeFrame,
                t.whole,
                (v) => tool((t) => t.copyWith(whole: v)),
                help: l.screenWholeFrameHelp,
              ),
              settingsSwitch(
                l.screenOneRequest,
                t.oneRequest,
                (v) => tool((t) => t.copyWith(oneRequest: v)),
                help: mergeHelp,
              ),
              const SizedBox(height: 8),
              Text(l.screenWatchMode, style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: SegmentedButton<ScreenWatchMode>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: ScreenWatchMode.auto, label: Text(l.screenWatchAuto)),
                    ButtonSegment(value: ScreenWatchMode.manual, label: Text(l.screenWatchManual)),
                  ],
                  selected: {t.watchMode},
                  onSelectionChanged: (v) => tool((t) => t.copyWith(watchMode: v.first)),
                ),
              ),
              const SizedBox(height: 4),
              Text(l.screenWatchHow, style: theme.textTheme.bodySmall),
              if (t.watchMode == ScreenWatchMode.auto) ...[
                const SizedBox(height: 12),
                settingsNumber(
                  'screen_watch_seconds',
                  l.screenWatchSeconds,
                  t.watchMs / 1000,
                  (v) => tool((t) => t.copyWith(watchMs: (v * 1000).round())),
                  info: l.screenWatchHelp2,
                ),
              ],
            ],
          ),
        if (part == ScreenSettingsTab.frames)
          SettingsGroup(
            title: l.screenWholeAreaTitle,
            children: [
              Text(l.screenWholeAreaHelp, style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              if (t.wholeAreas.isEmpty) Text(l.screenWholeAreaNone),
              for (final key in t.wholeAreas.keys)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(key == 'portrait' ? Icons.stay_current_portrait : Icons.crop_landscape),
                  title: Text(
                    !Platform.isAndroid
                        ? l.screenWholeAreaKept
                        : key == 'portrait'
                        ? l.screenWholeAreaPortrait
                        : l.screenWholeAreaLandscape,
                  ),
                  trailing: TextButton(
                    onPressed: () => tool((t) => t.copyWith(wholeAreas: {...t.wholeAreas}..remove(key))),
                    child: Text(l.screenWholeAreaResetShort),
                  ),
                ),
              if (Platform.isAndroid)
                settingsSwitch(
                  l.screenWholeNoBars,
                  t.wholeNoBars,
                  (v) => tool((t) => t.copyWith(wholeNoBars: v)),
                  help: l.screenWholeNoBarsHelp,
                ),
            ],
          ),
      ],
    );
  }
}
