part of '../screen_controller.dart';

/// What the ball's menu holds: its rows and buttons as the state and the settings make them, and the words on them.
extension ScreenMenuLayout on ScreenController {
  PanelLayout _buildMenu() {
    final l = _l;
    final s = _state;
    final tool = host.settings;
    final b = PanelBuilder(menuWidth)
      ..title(
        l.screenTool,
        buttons: [('report', Icons.bug_report_outlined, l.screenReport), ('close', Icons.remove, l.screenCollapse)],
      );
    // What reads, and how: from the picture (one request) or OCR, then the
    // translator (looked up once for the whole menu).
    final ocr = host.ocrLabel;
    final status = _status(ocr);
    if (status != null) b.text(status.$1, error: status.$2, lines: 3);
    if (s.areas.any((a) => a.status == AreaStatus.empty || a.status == AreaStatus.failed)) {
      b.chips([
        PanelSpec('details', l.screenDetails, icon: Icons.manage_search, help: l.screenDetailsHelp),
        // A request of several frames together failed: one by one.
        if (s.areas.any((a) => a.status == AreaStatus.failed && a.apart))
          PanelSpec('apart', l.screenReadApart, icon: Icons.call_split, help: l.screenReadApartHelp),
      ]);
    }
    b.tiles([
      PanelSpec('whole', l.screenWhole, icon: Icons.fullscreen, help: l.screenWholeHelp),
      PanelSpec('once', l.screenArea, icon: Icons.crop_free, help: l.screenOnceHelp),
      PanelSpec('multi', l.screenMulti, icon: Icons.dashboard_customize_outlined, help: l.screenMultiHelp),
      PanelSpec('watch', l.screenWatch, icon: Icons.visibility_outlined, help: l.screenWatchHelp),
      PanelSpec(
        'again',
        l.screenAgain,
        icon: Icons.replay,
        help: l.screenAgainHelp,
        enabled: _session?.canRepeat ?? false,
      ),
      PanelSpec('clear', l.screenClear, icon: Icons.clear_all, help: l.screenClearHelp, enabled: s.areas.isNotEmpty),
    ]);
    // What "the whole screen" stands for here, in the corner of its tile:
    // ✎ draws an area of the user's, × (when there is one) gives it up.
    final screen = _monitor?.bounds;
    final ownArea = screen == null ? tool.wholeAreas.isNotEmpty : tool.wholeAreaFor(screen.w, screen.h) != null;
    b.cornerIcons('whole', [
      PanelSpec('wholeArea', '', icon: Icons.edit_outlined, help: l.screenWholeAreaSet, selected: ownArea),
      if (ownArea) PanelSpec('wholeAreaReset', '', icon: Icons.close, help: l.screenWholeAreaReset),
    ]);
    b.link(
      PanelSpec(
        'ocr',
        ocrLine(l, ocr),
        icon: ocr.together ? Icons.image_search : Icons.document_scanner_outlined,
        help: ocrLine(l, ocr, full: true),
      ),
      error: ocr.problem != null,
    );
    // The owner, 2026-12-08: what the session spent, near the menu.
    if (host.spendLine case final spend?) b.text(spend, dim: true, lines: 3);
    // The owner, 2026-12-09: the key's balance from the menu (hidden in the
    // settings); the answer stays in the row, a press asks again.
    if (host.hasKeyStatus) {
      final line = _keyChecking ? (text: l.keyStatusChecking, error: false) : _keyLine;
      b.link(
        PanelSpec(
          'key',
          line?.text ?? l.screenKeyStatus,
          icon: Icons.account_balance_wallet_outlined,
          help: l.screenKeyStatusHelp,
          enabled: !_keyChecking,
        ),
        error: line?.error ?? false,
      );
    }
    // Chips: they wrap rather than cut a long label (another language, a
    // larger font). "As in the editor" the way is the editor's: the row
    // tells the profile instead and leads to the screen's own settings
    // (one row either way: the menu fits a 1080p monitor at 150 %).
    final editor = tool.profile == ScreenProfile.editor;
    b.chips([
      PanelSpec(
        'profile:editor',
        l.screenProfileEditor,
        icon: Icons.sync_alt,
        help: editor ? '${l.screenProfileEditorHelp} ${l.screenModeByEditor}' : l.screenProfileEditorHelp,
        selected: editor,
      ),
      PanelSpec(
        'profile:own',
        l.screenProfileOwnShort,
        icon: Icons.tune,
        help: l.screenProfileOwnHelp,
        selected: !editor,
      ),
    ]);
    if (!editor) {
      b.chips([
        PanelSpec(
          'mode:image',
          l.screenModeImage,
          icon: Icons.image_outlined,
          help: ocr.byModel ? l.screenModeImageHelp : l.screenModeNeedsModel,
          selected: ocr.together,
        ),
        PanelSpec(
          'mode:ocr',
          l.screenModeOcr,
          icon: Icons.text_fields,
          help: l.screenModeOcrHelp,
          selected: !ocr.together,
        ),
      ]);
    }
    // Where the translation goes: over the text, or a window of its own.
    b.chips([
      PanelSpec(
        'display:over',
        l.screenDisplayOver,
        icon: Icons.layers_outlined,
        help: l.screenDisplayOverHelp,
        selected: tool.display == ScreenDisplay.over,
      ),
      PanelSpec(
        'display:window',
        l.screenDisplayWindow,
        icon: Icons.picture_in_picture_alt_outlined,
        help: l.screenDisplayWindowHelp,
        selected: tool.display == ScreenDisplay.window,
      ),
    ]);
    b.chips([
      PanelSpec(
        'frames:simple',
        l.screenViewSimple,
        icon: Icons.tune,
        help: l.screenViewSimpleTip,
        selected: tool.frameControls == false,
      ),
      PanelSpec(
        'frames:advanced',
        l.screenViewFull,
        icon: Icons.settings_suggest_outlined,
        help: l.screenViewFullTip,
        selected: tool.frameControls == true,
      ),
    ]);
    final colours = (tool.plateColour, tool.textColour);
    final plate = tool.look == ScreenLook.plate;
    // The user's quick plates (idea 14).
    final quick1 = (tool.quickPlate1, tool.quickText1), quick2 = (tool.quickPlate2, tool.quickText2);
    // The plate and the size of its text on one line (the menu fits a 1080p
    // monitor at 150 % with the profile row in both profiles).
    b.row('${l.screenPlateRow} · ${l.screenTextSizeRow(_sizeLabel(tool))}', [
      PanelSpec(
        'plate:dark',
        '',
        colour: Color(quick1.$1),
        help: l.screenLookPlate,
        selected: plate && colours == quick1,
      ),
      PanelSpec(
        'plate:light',
        '',
        colour: Color(quick2.$1),
        help: l.screenLookLight,
        selected: plate && colours == quick2,
      ),
      PanelSpec('plate:inPlace', '', icon: Icons.format_color_fill, help: l.screenLookHelpInPlace, selected: !plate),
      if (colours != quick1 && colours != quick2)
        PanelSpec(
          'plate:mine',
          '',
          colour: Color(tool.plateColour),
          icon: Icons.text_fields,
          help: l.screenLookMine,
          selected: plate,
        ),
      PanelSpec('size:-', '', icon: Icons.text_decrease, help: l.screenTextSmaller),
      PanelSpec('size:+', '', icon: Icons.text_increase, help: l.screenTextLarger),
    ]);
    b.chips([
      PanelSpec(
        'wholeFrame',
        l.screenWholeFrame,
        icon: Icons.crop_square,
        help: l.screenWholeFrameHelp,
        selected: tool.whole,
      ),
      PanelSpec(
        'oneRequest',
        l.screenOneRequest,
        icon: Icons.merge_type,
        help: _mergeHelp(ocr),
        selected: tool.oneRequest,
      ),
      // On a phone always there, dim with no frame ([steadyScreenMenu]).
      if (s.areas.isNotEmpty || steadyScreenMenu)
        PanelSpec(
          'original',
          l.screenOriginal,
          icon: Icons.image_outlined,
          help: l.screenOriginalHelp,
          selected: s.originalShown,
          enabled: s.areas.isNotEmpty,
        ),
      if (s.watching)
        PanelSpec(
          'pause',
          s.paused ? l.screenResume : l.screenPause,
          icon: s.paused ? Icons.play_arrow : Icons.pause,
          selected: s.paused,
        ),
      // From the picture the model translates: no translator to switch.
      // "As in the editor" it is the editor's: the button opens the settings.
      if (!ocr.together)
        PanelSpec(
          'translator',
          l.screenTranslator(_translatorLabel(tool, ocr)),
          icon: Icons.translate,
          help: tool.profile == ScreenProfile.editor ? l.screenTranslatorByEditor : l.screenTranslatorSwitch,
        ),
    ]);
    // The translation profiles saved: one tap switches the translator and
    // the reader (the owner's idea: a key stopped working, DeepSeek then).
    final profiles = host.profiles;
    if (profiles.isNotEmpty) {
      final active = host.activeProfile;
      b.chips([
        for (final (i, p) in profiles.indexed)
          PanelSpec(
            'tprofile:$i',
            p.name,
            icon: Icons.bookmark_outline,
            help: l.screenProfileUse,
            selected: active?.name == p.name,
          ),
      ]);
    }
    if (s.areas.isNotEmpty || tool.sets.isNotEmpty || steadyScreenMenu) b.divider();
    if (s.areas.isNotEmpty || steadyScreenMenu) {
      b.chips([
        PanelSpec(
          'remember',
          l.screenRememberFrames,
          icon: Icons.bookmark_add_outlined,
          help: l.screenRememberFramesHelp,
          enabled: s.areas.isNotEmpty,
        ),
      ]);
    }
    if (tool.sets.isNotEmpty) {
      b.text(l.screenSets, dim: true, lines: 1);
      for (final (i, set) in tool.sets.take(8).indexed) {
        b.row('${set.name} (${set.frames.length})', [
          PanelSpec('set:$i:go', '', icon: Icons.play_arrow, help: l.screenSetTranslate),
          PanelSpec('set:$i:show', '', icon: Icons.highlight_alt, help: l.screenSetShow, selected: _outlined == i),
          PanelSpec('set:$i:delete', '', icon: Icons.delete_outline, help: l.screenSetDelete),
        ]);
      }
    }
    b.divider();
    // Icons above their names: three Russian names do not fit side by side.
    b.tiles(perRow: 3, height: 46, [
      PanelSpec('program', l.screenProgram, icon: Icons.open_in_new, help: l.screenProgramOpenHelp),
      PanelSpec('settings', l.screenSettings, icon: Icons.settings_outlined, help: l.screenSettings),
      PanelSpec('off', l.screenBack, icon: Icons.power_settings_new, help: l.screenTurnOffHelp),
    ]);
    b.help(lines: 4);
    return b.build();
  }

  /// The help of "Merge frames": what it groups, and the model's limit of
  /// pictures in one request.
  String _mergeHelp(ScreenOcrLabel ocr) {
    final limit = ocr.byModel && ocr.maxPictures != null ? ' ${_l.screenMergeLimit(ocr.maxPictures!)}' : '';
    return '${_l.screenOneRequestHelp}$limit';
  }

  /// "100 %" (by itself, its scale) or "18" (a size of its own).
  String _sizeLabel(ScreenToolSettings tool) =>
      tool.fontSize > 0 ? '${tool.fontSize}' : '${(tool.fontScale * 100).round()} %';

  /// The line under the menu's title: an error, what is being read, why
  /// nothing is shown, or how many frames there are.
  (String, bool)? _status(ScreenOcrLabel ocr) {
    final l = _l;
    if (_error != null) return (l.screenFailed(_error!), true);
    final s = _state;
    final reading = s.areas.where((a) => a.status == AreaStatus.reading).toList();
    // Waiting for the worker before reading (the editor works with it).
    if (reading.isNotEmpty && s.wait != null) return (_waitText(s.wait!), false);
    if (reading.isNotEmpty) {
      final since = reading
          .map((a) => a.since)
          .whereType<DateTime>()
          .fold<DateTime?>(null, (m, t) => m == null || t.isBefore(m) ? t : m);
      if (since == null) return (l.screenReading, false);
      final sec = DateTime.now().difference(since).inSeconds;
      return (sec < 15 ? l.screenReadingFor(sec) : l.screenReadingLong(sec), false);
    }
    final failed = s.areas.where((a) => a.status == AreaStatus.failed).firstOrNull;
    if (failed != null) return (l.screenFailed(shortError(failed.error ?? '')), true);
    if (ocr.problem case final problem?) return (l.screenOcrProblem(problem), true);
    final frames = l.screenFramesCount(s.areas.length);
    // On a phone "Frames: 0" too: the line stays, the menu keeps its height.
    if (s.areas.isEmpty) return steadyScreenMenu ? (frames, false) : null;
    final outdated = _session?.outdated == true ? ' · ${l.screenSettingsNew}' : '';
    final empty = s.areas.where((a) => a.status == AreaStatus.empty && a.reason != null).toList();
    if (empty.isNotEmpty) {
      final n = s.areas.indexOf(empty.first) + 1;
      return ('$frames · ${l.screenEmptyFrame(n, emptyReasonShort(l, empty.first.reason!))}$outdated', false);
    }
    // Shown, but the answer was not whole: some blocks have no translation.
    final partial = s.areas.where((a) => a.status == AreaStatus.shown && a.missing > 0).firstOrNull;
    if (partial != null) {
      return ('$frames · ${l.screenPartial(s.areas.indexOf(partial) + 1, partial.missing)}$outdated', false);
    }
    return ('${s.watching ? '$frames · ${l.screenWatching}' : frames}$outdated', false);
  }

  /// The translator as the menu tells it, with its level or model ("as in
  /// the editor" / "as in the program": which one).
  String _waitText(ScreenWait wait) => wait == ScreenWait.editor ? _l.screenWaitingEditor : _l.screenWaitingWorker;

  String _translatorLabel(ScreenToolSettings tool, ScreenOcrLabel ocr) {
    final same = tool.profile == ScreenProfile.editor || tool.translator == ScreenToolSettings.sameTranslator;
    final now = ocr.translator.isNotEmpty
        ? ocr.translator
        : host.translatorName(same ? host.programTranslator : tool.translator);
    if (tool.profile == ScreenProfile.editor) return _l.screenTranslatorEditor(now);
    return tool.translator == ScreenToolSettings.sameTranslator ? _l.screenTranslatorSame(now) : now;
  }
}
