part of '../screen_controller.dart';

/// What the buttons of the ball's menu do.
extension ScreenMenuActions on ScreenController {
  /// What a button of the menu does; those that start something close it.
  Future<void> _menuAction(String id) async {
    final session = _session;
    switch (id) {
      case 'close':
        await closeMenu();
      case 'report':
        await closeMenu();
        await host.bugReport();
      case final String profile when profile.startsWith('tprofile:'):
        final i = int.tryParse(profile.substring('tprofile:'.length));
        final list = host.profiles;
        if (i == null || i < 0 || i >= list.length) return;
        await host.useProfile(list[i]);
        await _paintMenu();
      case 'whole':
        await closeMenu();
        await translateWholeScreen();
      case 'wholeArea':
        await choose(watch: false, wholeArea: true);
      case 'wholeAreaReset':
        final m = _monitor ?? await native.monitor(x: _ballRect().x, y: _ballRect().y);
        await host.change((t) => t.withWholeArea(m.bounds.w, m.bounds.h, null));
        await _paintMenu();
      case 'once':
        await choose(watch: false);
      case 'multi':
        await choose(watch: false, multi: true);
      case 'watch':
        await choose(watch: true);
      case 'again':
        await closeMenu();
        await session?.again();
      case 'apart':
        await closeMenu();
        await session?.readApart();
      case 'clear':
        await session?.clear();
      case 'plate:dark':
        await host.change(
          (s) => s.copyWith(look: ScreenLook.plate, plateColour: s.quickPlate1, textColour: s.quickText1),
        );
      case 'plate:light':
        await host.change(
          (s) => s.copyWith(look: ScreenLook.plate, plateColour: s.quickPlate2, textColour: s.quickText2),
        );
      case 'plate:inPlace':
        await host.change((s) => s.copyWith(look: ScreenLook.inPlace));
      case 'plate:mine':
        await host.change((s) => s.copyWith(look: ScreenLook.plate));
      case 'size:-' || 'size:+':
        final up = id == 'size:+';
        await host.change(
          (s) => s.fontSize > 0
              ? s.copyWith(
                  fontSize: (s.fontSize + (up ? 2 : -2)).clamp(
                    ScreenToolSettings.smallestFont,
                    ScreenToolSettings.largestFont,
                  ),
                )
              : s.copyWith(fontScale: ((s.fontScale * 10).round() + (up ? 1 : -1)) / 10),
        );
      case 'wholeFrame':
        await host.change((s) => s.copyWith(whole: !s.whole));
      case 'oneRequest':
        await host.change((s) => s.copyWith(oneRequest: !s.oneRequest));
      case 'display:over':
        await host.change((s) => s.copyWith(display: ScreenDisplay.over));
      case 'display:window':
        await host.change((s) => s.copyWith(display: ScreenDisplay.window));
      case 'frames:simple' || 'frames:advanced':
        await host.change((s) => s.withFrameControls(id == 'frames:advanced'));
        await _sync();
      case 'mode:image' || 'mode:ocr':
        if (host.settings.profile == ScreenProfile.editor) return;
        await _setFromImage(id == 'mode:image');
      case 'profile:editor' || 'profile:own':
        await host.change(
          (s) => s.copyWith(profile: id == 'profile:editor' ? ScreenProfile.editor : ScreenProfile.own),
        );
      case 'ocr':
        await closeMenu();
        host.openSettings(ScreenSettingsPage.recognition);
      case 'key':
        if (_keyChecking) return;
        _keyChecking = true;
        _repaintMenu();
        try {
          _keyLine = await host.keyStatusLine();
        } finally {
          _keyChecking = false;
          _repaintMenu();
        }
      case 'details':
        await closeMenu();
        host.openSettings(ScreenSettingsPage.history);
      case 'original':
        await session?.showOriginal(!_state.originalShown);
      case 'pause':
        session?.setPaused(!_state.paused);
      case 'translator':
        if (host.settings.profile == ScreenProfile.editor) {
          await closeMenu();
          host.openSettings(ScreenSettingsPage.main);
          return;
        }
        await _nextTranslator();
      case 'remember':
        await _remember(session?.frames ?? const []);
      case 'program':
        await closeMenu();
        host.openProgram(settings: false);
      case 'settings':
        await closeMenu();
        host.openSettings(ScreenSettingsPage.main);
      case 'off':
        await closeMenu();
        host.turnOff();
      default:
        final parts = id.split(':');
        if (parts.length == 3 && parts[0] == 'set') {
          final i = int.tryParse(parts[1]);
          if (i == null) return;
          switch (parts[2]) {
            case 'go':
              await closeMenu();
              await _translateSet(i);
            case 'show':
              await _toggleOutlines(i);
            case 'delete':
              await _deleteSet(i);
          }
        }
    }
    // The look changed from the menu: the session draws again (the program's
    // settings provider tells the host too, which is not there in tests).
    _session?.settings = host.settings;
    _repaintMenu();
  }

  /// "From the picture" chosen from the menu or the bar: with a model that
  /// sees pictures it is switched on; without one, the settings open where
  /// one is chosen.
  Future<void> _setFromImage(bool on) async {
    if (on && !host.ocrLabel.byModel) {
      await closeMenu();
      host.openSettings(ScreenSettingsPage.recognition);
      return;
    }
    if (host.ocr.fromImage == on) return;
    await host.change((s) => s.copyWith(ocr: (s.ocr ?? host.ocr).copyWith(fromImage: on)));
  }

  /// The screen's translator in turn: as in the program, offline, and the
  /// one chosen in the settings (if another).
  Future<void> _nextTranslator() async {
    final now = host.settings.translator;
    final order = [
      ScreenToolSettings.sameTranslator,
      'opus_mt',
      if (!const {ScreenToolSettings.sameTranslator, 'opus_mt'}.contains(now)) now,
    ];
    await setTranslator(order[(order.indexOf(now) + 1) % order.length]);
  }

  /// Another translator for the screen; one that sends text off the device
  /// must have been allowed "always" (the program asks when it starts).
  Future<void> setTranslator(String id) async {
    final before = host.settings.translator;
    _settingTranslator = true;
    try {
      await host.change((s) => s.copyWith(translator: id));
      if (!await host.translatorApproved()) {
        await host.change((s) => s.copyWith(translator: before));
        _error = _l.screenNeedsApproval;
      } else {
        host.resetPipeline();
        _error = null;
      }
    } finally {
      _settingTranslator = false;
    }
    await _paintBall();
  }
}
