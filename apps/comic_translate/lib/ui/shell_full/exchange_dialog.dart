/// The exchange window: pictures and instructions for a chat AI (ChatGPT,
/// Gemini, Claude…), then the chat's answer pasted back and written into
/// the pages.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:ct_core/ct_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../l10n/app_localizations.dart';
import '../../services/file_clipboard.dart';
import '../../services/share_files.dart';
import '../../state/app_state.dart';
import '../../state/batch.dart' show skipReasonFor;
import '../../state/exchange.dart';
import '../../state/workspace.dart';
import '../common/help_dialog.dart';
import '../common/info_hint.dart';
import '../common/labels.dart';
import '../settings/settings_screen.dart';
import 'chat_continue_dialog.dart';
import 'exchange_gallery.dart';
import 'chat_profiles_dialog.dart';
import 'glossary_dialog.dart';
import 'main_screen.dart' show showInExplorer;
import 'ordered_translation_dialog.dart';
import 'prompt_presets.dart';

/// Narrower than this, the exchange window takes the whole screen (a phone).
const exchangeNarrowWidth = 700.0;

/// More pieces than this in one request: chats tend to skip some in a long
/// answer, so the window advises sending the pages in parts.
const bigRequestPieces = 40;

/// Opens the exchange window for [request]; with [existing], the folder of
/// an earlier exchange is opened instead of writing a new one; with [draft],
/// an exchange in parts goes on in its folder [root] (or [existing] gets
/// back the answers taken). True when the answer was applied.
Future<bool> showExchangeDialog(
  BuildContext context,
  ExchangeRequest request, {
  ExchangeManifest? existing,
  ExchangeDraft? draft,
  Directory? root,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ExchangeDialog(request: request, existing: existing, draft: draft, root: root),
    ) ??
    false;

class ExchangeDialog extends ConsumerStatefulWidget {
  const ExchangeDialog({super.key, required this.request, this.existing, this.draft, this.root});

  final ExchangeRequest request;
  final ExchangeManifest? existing;

  /// Where an earlier exchange stood ([ExchangeDraft]); in parts, with the
  /// folder [root] of the whole exchange.
  final ExchangeDraft? draft;
  final Directory? root;

  @override
  ConsumerState<ExchangeDialog> createState() => _ExchangeDialogState();
}

class _ExchangeDialogState extends ConsumerState<ExchangeDialog> with WidgetsBindingObserver {
  late ExchangeMode _mode = widget.existing?.mode ?? widget.request.mode;

  /// The folder as written; the large view follows it.
  final _shown = ValueNotifier<ExchangeExport?>(null);
  ExchangeExport? get _export => _shown.value;
  set _export(ExchangeExport? export) => _shown.value = export;
  Object? _exportError;
  var _exporting = false;
  var _again = false;

  /// The answer is being written into the pages.
  var _applying = false;
  Object? _applyError;
  Timer? _debounce;

  /// One folder for this window: the pictures are made again in it when
  /// the options change, so what was copied never disappears.
  Directory? _dir;

  /// What the text files were written for: they are written again only
  /// when it changes (the user may have written into them).
  String? _textsKey;

  final _groups = TextEditingController();
  String? _groupsError;

  /// The instructions, changed by the user for this time or not.
  final _prompt = TextEditingController();
  var _promptChanged = false;

  /// Pictures picked for copying (file names); none: all of them.
  final _selected = <String>{};
  final _strip = ScrollController();

  /// The answer; with two fields, [_answer] holds the originals and
  /// [_answer2] the translations.
  final _answer = TextEditingController();
  final _answer2 = TextEditingController();
  ExchangeMatch? _match;

  /// The answer came from the text files of the folder.
  List<String>? _fromFiles;

  /// What the last copy did.
  String? _note;

  /// [_note] stays when the pictures are made again (it tells why).
  var _keepNote = false;

  /// Words the chat suggests for the glossary, and the ones unticked.
  var _suggested = <GlossaryEntry>[];
  final _skipped = <GlossaryEntry>{};

  /// Forms of address the chat noted (`NOTE:` lines), and the ones unticked.
  var _suggestedNotes = <String>[];
  final _skippedNotes = <String>{};
  String? _glossaryNote;

  /// The pictures of one page only (its number in the labels); null: all.
  /// The same in the large view.
  final _page = ValueNotifier<int?>(null);

  /// What this window put into the clipboard (not an answer to offer).
  String? _copied;

  /// An answer of the chat found in the clipboard and how many pieces it
  /// has; [_seen]: offered already (pasted or closed).
  String? _offer;
  var _offerFound = 0;
  String? _seen;

  /// All the pieces of this exchange: the answers count against them in
  /// every round.
  List<ExchangeItem>? _allItems;
  List<ExchangeItem> get _items => _allItems ?? _export?.items ?? const [];

  /// The folder of the whole exchange, while another round is shown.
  ExchangeExport? _first;

  /// Another round for some pieces (their own folder `again_N` with only
  /// their pictures): the pieces, the ones the answer had nothing for and
  /// the ones the user asks again. Null: the whole exchange.
  List<ExchangeItem>? _round;
  var _roundMissing = <ExchangeLabel>[];
  var _roundAgain = <ExchangeLabel>[];
  var _roundShorter = <ShorterAsk>[];

  /// Translations of the answer too long for their bubbles (tried a moment
  /// after the answer changes; [_fitRun] tells the latest try).
  var _tooLong = <ShorterAsk>[];
  Timer? _fitTimer;
  var _fitRun = 0;
  Directory? _roundDir;
  var _rounds = 0;

  /// A few pages at a time ([ExchangeSettings.partPages]): the page ids of
  /// each part and the part shown. Empty: all pages at once.
  var _parts = <List<String>>[];
  var _part = 0;

  /// Answers taken in earlier rounds; a new answer for a piece replaces its
  /// earlier one.
  final _accepted = <ExchangeLabel, ExchangeReply>{};
  final _acceptedUnchanged = <ExchangeLabel>{};

  /// Labels the user asks again (the chat answered them badly).
  final _askAgain = TextEditingController();

  /// The answers of all rounds together.
  ExchangeMatch? get _shownMatch => _accepted.isEmpty && _acceptedUnchanged.isEmpty
      ? _match
      : combineExchangeMatches(_items, _accepted, _acceptedUnchanged, _match);

  ExchangeSettings get _options => ref.read(settingsProvider).exchange;

  /// Two answer fields: reading and translating in one message, as two lists.
  bool get _twoFields => _options.twoLists(_mode);

  String get _separator => widget.existing?.separator ?? _options.separator;

  /// An exchange in parts goes on in its folder (opened again with its draft).
  bool get _resumed => widget.existing == null && (widget.draft?.parts.isNotEmpty ?? false);

  /// The folder as it went to the chat: nothing in it is made anew, and the
  /// options that would make it anew are not shown.
  bool get _fixed => widget.existing != null || _resumed;

  /// Saves the draft shortly after a change.
  Timer? _draftTimer;

  /// Taken when the window opens: the draft may be saved while it closes.
  late final EventLog _appLog;

  @override
  void initState() {
    super.initState();
    _appLog = ref.read(servicesProvider).appLog;
    final existing = widget.existing, draft = widget.draft;
    // Where it stood: the answers taken and what the fields held.
    if (draft != null) {
      _accepted.addAll(draft.accepted);
      _acceptedUnchanged.addAll(draft.unchanged);
      _answer.text = draft.answer;
      _answer2.text = draft.answer2;
    }
    if (existing != null) {
      _export = existing.export;
      _allItems = existing.items;
      _prompt.text = existing.export?.prompt ?? '';
      _dir = widget.root ?? Directory(existing.export?.dir ?? '');
      if (draft != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _parse() : null);
    } else {
      if (_resumed) {
        _dir = widget.root;
        _part = draft!.part;
      }
      unawaited(_rebuild());
    }
    _answer.addListener(_parse);
    _answer2.addListener(_parse);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // A change not saved yet (the window closed at once).
    if (_draftTimer?.isActive ?? false) {
      _draftTimer!.cancel();
      unawaited(_saveDraft());
    }
    _debounce?.cancel();
    _fitTimer?.cancel();
    _shown.dispose();
    _page.dispose();
    _groups.dispose();
    _prompt.dispose();
    _strip.dispose();
    _answer.dispose();
    _answer2.dispose();
    _askAgain.dispose();
    super.dispose();
  }

  /// The pages of the exchange (of the part shown); in another round, only
  /// with its pieces.
  List<ExchangePage> get _pages {
    var pages = exchangePages(ref.read(workspaceProvider), widget.request);
    if (_parts.isNotEmpty) {
      final part = _parts[_part].toSet();
      pages = [
        for (final page in pages)
          if (part.contains(page.id)) page,
      ];
    }
    final round = _round;
    return round == null ? pages : exchangePagesOf(pages, round);
  }

  /// All the pieces of the exchange, in every part.
  List<ExchangeItem> get _wholeItems =>
      exchangeItems(exchangePages(ref.read(workspaceProvider), widget.request), _mode);

  /// The parts: the pages with pieces in this mode, so many at a time; none
  /// when they all fit in one.
  List<List<String>> _partsNow() {
    if (_resumed) return widget.draft!.parts;
    final size = _options.partPages;
    if (size <= 0 || widget.existing != null) return const [];
    final ids = <String>[];
    for (final it in _wholeItems) {
      if (ids.isEmpty || ids.last != it.pageId) ids.add(it.pageId);
    }
    if (ids.length <= size) return const [];
    return [for (var i = 0; i < ids.length; i += size) ids.sublist(i, math.min(i + size, ids.length))];
  }

  /// The page numbers (as in the labels) of the part shown; null: no parts.
  Set<int>? get _partNumbers {
    if (_parts.isEmpty) return null;
    final ids = _parts[_part].toSet();
    return {
      for (final it in _items)
        if (ids.contains(it.pageId)) it.label.page,
    };
  }

  /// The page numbers of part [n], as in the labels.
  Set<int> _partPageNumbers(int n) {
    final ws = ref.read(workspaceProvider);
    return {for (final id in _parts[n]) ws.pages.indexWhere((p) => p.id == id) + 1};
  }

  Directory _partDir(int n) => Directory(p.join(_dir!.path, 'part_${'${n + 1}'.padLeft(2, '0')}'));

  /// Folders written by [_prepareParts]: their pictures load anew.
  var _prepared = 0;

  /// The pictures of every part for the large view; parts not written yet
  /// have none.
  Future<List<PartPictures>> _readPartPictures() async {
    final l = context.l10n;
    final shown = _round == null ? _export : _first;
    return [
      for (var n = 0; n < _parts.length; n++)
        await () async {
          final title = l.chatPartOf(n + 1, _parts.length, pagesText(_partPageNumbers(n)));
          final export = n == _part && shown != null ? shown : await _writtenBefore(_partDir(n));
          return export == null
              ? PartPictures(title: title, dir: _partDir(n).path, pictures: const [], prepared: false)
              : PartPictures(
                  title: title,
                  dir: export.dir,
                  pictures: export.pictures,
                  current: n == _part,
                  version: _prepared,
                );
        }(),
    ];
  }

  /// Writes the folders of the parts not written yet (to look at them all);
  /// the part shown stays.
  Future<void> _prepareParts() async {
    final settings = ref.read(settingsProvider);
    final ws = ref.read(workspaceProvider);
    final all = exchangePages(ws, widget.request);
    for (var n = 0; n < _parts.length; n++) {
      final dir = _partDir(n);
      if (File(p.join(dir.path, exchangeManifestName)).existsSync()) continue;
      final ids = _parts[n].toSet();
      try {
        await exportExchange(
          dir,
          ws,
          [
            for (final page in all)
              if (ids.contains(page.id)) page,
          ],
          _mode,
          settings,
        );
      } catch (e, st) {
        _appLog.error('exchange_part_prepare_failed', e, st);
      }
    }
    _prepared++;
  }

  /// The pieces of part [n].
  List<ExchangeItem> _partItems(int n) {
    final ids = _parts[n].toSet();
    return [
      for (final it in _items)
        if (ids.contains(it.pageId)) it,
    ];
  }

  int _itemsIn(int n) => _partItems(n).length;

  /// Pieces of part [n] with an answer (taken or in the fields now).
  int _answeredIn(int n) {
    final replies = _shownMatch?.replies ?? const {};
    return _partItems(n).where((it) => replies.containsKey(it.label)).length;
  }

  /// What the answer has so far is taken (it stays when the fields change).
  void _acceptShown() {
    final shown = _shownMatch;
    if (shown == null) return;
    _accepted
      ..clear()
      ..addAll(shown.replies);
    _acceptedUnchanged
      ..clear()
      ..addAll(shown.unchanged);
  }

  /// "Next" / "Back": the answers of this part are kept, part [n] is shown.
  Future<void> _goToPart(int n) async {
    // Parts with memory: the names and forms of address of this part's answer
    // go into the glossary, so the instructions of the next part have them.
    final remembered = _options.autoTerms && n > _part ? _takeSuggested() : 0;
    if (remembered > 0) _glossaryNote = context.l10n.chatNewTermsAdded(remembered);
    _clearAnswer();
    setState(() {
      _acceptShown();
      _part = n;
      _round = null;
      _roundDir = null;
      _first = null;
      _roundMissing = [];
      _roundAgain = [];
      _roundShorter = [];
      _tooLong = [];
      _resetPrompt();
      _match = null;
      _fromFiles = null;
      _note = null;
      _offer = null;
      _selected.clear();
      _page.value = null;
      _askAgain.clear();
    });
    _saveDraftSoon();
    await _rebuild();
  }

  /// The answers of [match] the chat seems to have left untranslated (the
  /// modes that translate).
  List<ExchangeLabel> _untranslated(ExchangeMatch match) {
    if (_mode == ExchangeMode.recognize || _items.isEmpty) return const [];
    final settings = ref.read(settingsProvider);
    final page = ref.read(workspaceProvider).byId(_items.first.pageId);
    return untranslatedReplies(
      _items,
      match.replies,
      targetLanguage: page?.targetOf(settings) ?? settings.targetLanguage,
    );
  }

  /// For a request of many pieces on several pages sent at once: how many
  /// pages at a time keep each part within [bigRequestPieces] (one page at
  /// least); null when the request is not big.
  int? _partsAdvice() {
    if (_parts.isNotEmpty || _round != null || _fixed) return null;
    final perPage = <String, int>{};
    for (final it in _items) {
      perPage[it.pageId] = (perPage[it.pageId] ?? 0) + 1;
    }
    if (_items.length <= bigRequestPieces || perPage.length < 2) return null;
    final counts = perPage.values.toList();
    bool fits(int size) =>
        [for (var i = 0; i < counts.length; i += size) counts.skip(i).take(size).fold(0, (a, b) => a + b)]
            .every((n) => n <= bigRequestPieces);
    return [10, 5, 3, 2].firstWhere(fits, orElse: () => 1);
  }

  /// "Chats": the user adds, changes and deletes them.
  Future<void> _editChatProfiles() async {
    final changed = await showChatProfilesDialog(context, _options.chatProfiles);
    if (changed == null || !mounted) return;
    await _changeOptions((e) => e.copyWith(chatProfiles: changed));
  }

  /// Shows [size] pages at a time (0: all at once), from the first part.
  void _setPartPages(int size) {
    setState(() => _part = 0);
    unawaited(_changeOptions((e) => e.copyWith(partPages: size)));
  }

  /// Writes the exchange folder again (options changed).
  Future<void> _rebuild() async {
    // An exchange opened again stays as it went to the chat: made anew from
    // the pages as they are now, its labels could differ from the answer's.
    // Another round gets a folder of its own.
    if (widget.existing != null && _round == null) return;
    if (_exporting) {
      _again = true;
      return;
    }
    final settings = ref.read(settingsProvider);
    if (_round == null) {
      _parts = _partsNow();
      _part = _parts.isEmpty ? 0 : math.min(_part, _parts.length - 1);
    }
    final pages = _pages;
    final round = _round != null;
    final count = exchangeItems(pages, _mode).length;
    List<List<int>> groups = const [];
    // Own groups are numbered among all the pieces: not for another round.
    if (!round) {
      try {
        groups = parseSheetGroups(_groups.text, count);
        _groupsError = null;
      } on FormatException catch (e) {
        setState(() => _groupsError = context.l10n.chatGroupsError(e.message, count));
      }
    }
    setState(() {
      _exporting = true;
      _exportError = null;
    });
    try {
      final root = _dir ??= newExchangeDir(ref.read(servicesProvider).paths);
      // A folder of its own for each part.
      final dir =
          _roundDir ?? (_parts.isEmpty ? root : Directory(p.join(root.path, 'part_${'${_part + 1}'.padLeft(2, '0')}')));
      final e = settings.exchange;
      final textsKey = '${dir.path}|${_mode.name}|${e.splitFiles}|${e.textFiles.name}';
      // Going on with an exchange: a part written before stays as it went to
      // the chat; the parts not written yet are made now.
      final before = _resumed && !round ? await _writtenBefore(dir) : null;
      final out =
          before ??
          await exportExchange(
            dir,
            ref.read(workspaceProvider),
            pages,
            _mode,
            settings,
            groups: groups,
            keepTexts: textsKey == _textsKey,
            promptText: _promptChanged ? _prompt.text : null,
            lead: round ? exchangeResendLead(missing: _roundMissing, again: _roundAgain, shorter: _roundShorter) : '',
          );
      _textsKey = textsKey;
      if (!mounted) return;
      // The answers count against the pieces of every part.
      if (!round) _allItems = _parts.isEmpty ? out.items : _wholeItems;
      // The folder of the whole exchange tells its parts from now on.
      if (_parts.isNotEmpty) _saveDraftSoon();
      // The same image files are written again: every size of them shown
      // before is forgotten (the pictures are keyed by [out], so they load
      // again).
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
      setState(() {
        _export = out;
        // What was copied is gone; why the sheets changed stays once.
        _note = _keepNote ? _note : null;
        _keepNote = false;
        _selected.removeWhere((f) => !out.pictures.contains(f));
        if (!_promptChanged) _prompt.text = _promptOf(out);
      });
      _parse();
    } catch (e, st) {
      ref.read(servicesProvider).appLog.error('exchange_export_failed', e, st);
      if (mounted) setState(() => _exportError = e);
    } finally {
      if (mounted) setState(() => _exporting = false);
      if (_again && mounted) {
        _again = false;
        unawaited(_rebuild());
      }
    }
  }

  /// The folder [dir] as written before (a part of an exchange gone on
  /// with); null when it was not written yet.
  Future<ExchangeExport?> _writtenBefore(Directory dir) async {
    if (!File(p.join(dir.path, exchangeManifestName)).existsSync()) return null;
    try {
      return (await ExchangeManifest.read(dir)).export;
    } on Object catch (e, st) {
      ref.read(servicesProvider).appLog.error('exchange_part_unreadable', e, st);
      return null;
    }
  }

  void _saveDraftSoon() {
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 800), () => unawaited(_saveDraft()));
  }

  /// Writes where the exchange stands into its folder ([ExchangeDraft]); with
  /// nothing to keep, no draft.
  Future<void> _saveDraft() async {
    final dir = _dir;
    if (dir == null || dir.path.isEmpty) return;
    // Taken now: the window may be closing.
    final draft = ExchangeDraft(
      mode: _mode,
      parts: _parts,
      part: _part,
      accepted: Map.of(_accepted),
      unchanged: [..._acceptedUnchanged],
      answer: _answer.text,
      answer2: _answer2.text,
    );
    final log = _appLog;
    try {
      if (draft.isEmpty) {
        await ExchangeDraft.delete(dir);
      } else {
        await draft.write(dir);
      }
    } on Object catch (e, st) {
      log.error('exchange_draft_failed', e, st);
    }
  }

  void _rebuildSoon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => unawaited(_rebuild()));
  }

  Future<void> _changeOptions(ExchangeSettings Function(ExchangeSettings s) change) async {
    await ref.read(settingsProvider.notifier).change((s) => s.exchange = change(s.exchange));
    _rebuildSoon();
  }

  /// Other instructions apply (mode or two fields changed): own changes of
  /// this time go.
  void _resetPrompt() => _promptChanged = false;

  void _parse() {
    final export = _export;
    if (export == null) return;
    final sep = _separator, marks = _options.answerMarks;
    final ExchangeAnswer? answer;
    if (_twoFields) {
      answer = _answer.text.trim().isEmpty && _answer2.text.trim().isEmpty
          ? null
          : mergeExchangeAnswers(
              parseExchangeAnswer(_answer.text, ExchangeMode.recognize, separator: sep, marks: marks),
              parseExchangeAnswer(_answer2.text, ExchangeMode.translate, separator: sep, marks: marks),
            );
    } else {
      answer = _answer.text.trim().isEmpty
          ? null
          : parseExchangeAnswer(_answer.text, _options.answerMode(export.mode), separator: sep, marks: marks);
    }
    setState(() {
      _fromFiles = null;
      _match = answer == null ? null : matchExchangeAnswer(_items, answer, _options.answerMode(export.mode));
      _suggest('${_answer.text}\n${_answer2.text}');
    });
    _checkFitSoon();
    _saveDraftSoon();
  }

  /// Tries the translations of the answer in their bubbles shortly after it
  /// changes ([ExchangeSettings.checkFit]).
  void _checkFitSoon() {
    _fitTimer?.cancel();
    _fitRun++;
    final match = _shownMatch;
    if (!_options.checkFit || _mode == ExchangeMode.recognize || match == null || match.replies.isEmpty) {
      if (_tooLong.isNotEmpty) setState(() => _tooLong = []);
      return;
    }
    _fitTimer = Timer(const Duration(milliseconds: 400), () => unawaited(_checkFit()));
  }

  Future<void> _checkFit() async {
    final run = ++_fitRun;
    final match = _shownMatch;
    if (match == null) return;
    try {
      final found = await tooLongReplies(ref.read(workspaceProvider), ref.read(settingsProvider), _items, match, _mode);
      if (!mounted || run != _fitRun) return;
      setState(() => _tooLong = found);
    } catch (e, st) {
      ref.read(servicesProvider).appLog.error('exchange_fit_check_failed', e, st);
    }
  }

  /// Words the chat suggests in [answer] (`NEW: Kai --> Кай`) that the
  /// glossary does not have yet.
  void _suggest(String answer) {
    final glossary = Glossary.parse(ref.read(workspaceProvider).glossary);
    final seen = <String>{};
    _suggested = [
      for (final e in exchangeNewTerms(answer))
        if (!glossary.has(e.term) && seen.add(e.term.toLowerCase())) e,
    ];
    _skipped.removeWhere((e) => !_suggested.contains(e));
    final have = {for (final n in glossary.notes) n.toLowerCase()};
    _suggestedNotes = [
      for (final n in exchangeNewNotes(answer))
        if (!have.contains(n.toLowerCase()) && seen.add('note:${n.toLowerCase()}')) n,
    ];
    _skippedNotes.removeWhere((n) => !_suggestedNotes.contains(n));
  }

  /// Puts the ticked words and notes into the project's glossary; how many.
  int _takeSuggested() {
    final picked = [
      for (final e in _suggested)
        if (!_skipped.contains(e)) e,
    ];
    final notes = [
      for (final n in _suggestedNotes)
        if (!_skippedNotes.contains(n)) n,
    ];
    if (picked.isEmpty && notes.isEmpty) return 0;
    final ws = ref.read(workspaceProvider.notifier);
    ws.setGlossary(Glossary.addNotes(Glossary.add(ref.read(workspaceProvider).glossary, picked), notes));
    _suggested = [];
    _skipped.clear();
    _suggestedNotes = [];
    _skippedNotes.clear();
    return picked.length + notes.length;
  }

  void _addSuggested() {
    final added = _takeSuggested();
    setState(() => _glossaryNote = context.l10n.chatNewTermsAdded(added));
    // The instructions of the next round have the words.
    unawaited(_rebuild());
  }

  Future<void> _editGlossary() async {
    if (await showGlossaryDialog(context) && mounted) unawaited(_rebuild());
  }

  void _setAnswer(String text) {
    if (_twoFields) {
      if (splitExchangeLists(text) case (final originals, final translations)) {
        _answer.text = originals;
        _answer2.text = translations;
      } else if (_answer.text.trim().isEmpty) {
        _answer.text = text;
      } else {
        _answer2.text = text;
      }
    } else {
      _answer.text = text;
    }
  }

  Future<void> _fromTextFiles() async {
    final export = _export;
    if (export == null) return;
    final dir = Directory(export.dir);
    final match = await readExchangeFolder(dir, await ExchangeManifest.read(dir), marks: _options.answerMarks);
    if (!mounted) return;
    _clearAnswer();
    // The chat's answer pasted into ALL.txt may suggest words too.
    final all = File(p.join(dir.path, exchangeAllName));
    final allText = await all.exists() ? await all.readAsString() : '';
    if (!mounted) return;
    setState(() {
      _match = match;
      _fromFiles = {...match.sources.values}.toList()..sort();
      _suggest(allText);
    });
    _checkFitSoon();
  }

  Future<void> _openTxt() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'txt', extensions: ['txt', 'md']),
      ],
    );
    if (file == null) return;
    _setAnswer(await File(file.path).readAsString());
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text case final text?) _setAnswer(text);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_checkClipboard());
  }

  /// Back in the window (from the chat): an answer with labels in the
  /// clipboard is offered for pasting, when the user asked for it.
  Future<void> _checkClipboard() async {
    final export = _export;
    if (export == null || !_options.answerFromClipboard) return;
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!mounted || text.trim().isEmpty || text == _seen || text == _copied || text == _answer.text) return;
    final sep = _separator, marks = _options.answerMarks;
    final lists = splitExchangeLists(text);
    final answer = lists == null
        ? parseExchangeAnswer(text, _options.answerMode(export.mode), separator: sep, marks: marks)
        : mergeExchangeAnswers(
            parseExchangeAnswer(lists.$1, ExchangeMode.recognize, separator: sep, marks: marks),
            parseExchangeAnswer(lists.$2, ExchangeMode.translate, separator: sep, marks: marks),
          );
    // Lines still as they were sent (the text to translate) are no answer.
    final found = matchExchangeAnswer(
      _items,
      answer,
      _options.answerMode(export.mode),
      ignoreUnchanged: true,
    ).replies.length;
    setState(() {
      _offer = found == 0 ? null : text;
      _offerFound = found;
    });
  }

  void _takeOffer({required bool paste}) {
    final text = _offer;
    if (text == null) return;
    setState(() {
      _seen = text;
      _offer = null;
    });
    if (paste) _setAnswer(text);
  }

  /// The page picked, when the exchange has pieces on it (null: all pages).
  int? get _pickedPage {
    final page = _page.value;
    return page != null && _items.any((it) => it.label.page == page) ? page : null;
  }

  /// The instructions of [export] for the page picked (all pages when it has
  /// none of its own).
  String _promptOf(ExchangeExport export) => export.pagePrompts[_pickedPage] ?? export.prompt;

  /// Shows the pictures of [page] (null: all). A sheet with pieces of
  /// several pages would bring other pages along, so each page then starts
  /// a sheet of its own; true when that was switched on.
  bool _pickPage(int? page) {
    final export = _export;
    final mixed = export != null && export.pictures.any((f) => picturePages(export, f).length > 1);
    // Not in an exchange opened again: its folder went to the chat as it is
    // (made anew, the labels could differ from what the chat answers).
    final perPage = page != null && mixed && !_options.sheetPerPage && !_fixed;
    setState(() {
      _page.value = page;
      // The instructions and the answer of the page too.
      if (export != null && !_promptChanged) _prompt.text = _promptOf(export);
      final picked = _pickedPage;
      final notes = [
        if (perPage) context.l10n.chatSheetPerPageOn,
        if (picked != null && (_promptChanged || !(export?.pagePrompts.containsKey(picked) ?? false)))
          context.l10n.chatPromptAllPages,
      ];
      if (notes.isNotEmpty) {
        _note = notes.join('\n');
        _keepNote = perPage;
      }
    });
    if (perPage) unawaited(_changeOptions((e) => e.copyWith(sheetPerPage: true)));
    return perPage;
  }

  List<ExchangeItem> get _textItems {
    final export = _export;
    final page = _pickedPage;
    return [
      for (final it in export?.items ?? const <ExchangeItem>[])
        if (page == null || it.label.page == page) it,
    ];
  }

  Future<void> _copyText({bool plain = false}) async {
    final items = _textItems;
    if (items.isEmpty) return;
    final text = plain ? exchangePlainTextLines(items) : exchangeTextLines(items);
    await Clipboard.setData(ClipboardData(text: text));
    _copied = text;
    if (mounted) setState(() => _note = plain ? context.l10n.chatCopiedPlain : context.l10n.chatCopiedText);
  }

  Future<void> _pasteOrdered() async {
    final export = _export;
    final page = _pickedPage;
    final items = _textItems;
    if (export == null || items.isEmpty) return;
    final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!mounted || !identical(export, _export) || page != _pickedPage) return;
    final translations = await showDialog<Map<ExchangeLabel, String>>(
      context: context,
      builder: (_) => OrderedTranslationDialog(items: items, initialText: clip),
    );
    if (translations == null || !mounted || !identical(export, _export) || page != _pickedPage) return;
    _setAnswer(
      insertOrderedTranslations(
        _answer.text,
        translations,
        separator: _separator,
        marks: _options.answerMarks,
        fromFiles: _fromFiles == null ? null : ExchangeAnswer(_match?.replies ?? {}),
      ),
    );
  }

  /// Copies [files] (names in the folder); returns what happened.
  Future<String> _copy(List<String> files) async {
    final export = _export;
    final l = context.l10n;
    if (export == null) return '';
    final paths = [for (final f in files) p.join(export.dir, f)];
    if (Platform.isAndroid) {
      return await copyAndroidPictures(paths) ? l.chatPicturesInClipboard(files.length) : l.chatPictureCopyFailed;
    }
    final ok = copyFilesToClipboard(paths);
    return ok
        ? (files.length == 1 ? l.chatCopiedOne(p.basename(files.single)) : l.chatCopiedPictures(files.length))
        : l.chatCopyFailed;
  }

  Future<void> _copyPictures(List<String> files) async {
    final note = await _copy(files);
    if (mounted) setState(() => _note = note);
  }

  /// The instructions as shown, into the folder's prompt.txt (what is sent
  /// as a file).
  Future<String> _writePrompt(ExchangeExport export) async {
    final file = File(p.join(export.dir, exchangePromptName));
    await file.writeAsString(_prompt.text, flush: true);
    return file.path;
  }

  /// "Send to the chat" / "Copy for the chat": the instructions and [files]
  /// (pictures in the folder) in one go.
  Future<void> _sendAll(List<String> files) async {
    final export = _export;
    if (export == null) return;
    final l = context.l10n;
    final paths = [for (final f in files) p.join(export.dir, f)];
    String note;
    if (Platform.isAndroid) {
      // The instructions as the message: the chat app puts them into its field.
      final ok = await shareFiles(paths, text: _prompt.text, title: l.chatSendToChat);
      note = ok ? l.chatSent : l.chatShareFailed;
    } else {
      final prompt = await _writePrompt(export);
      final ok = copyFilesToClipboard([prompt, ...paths]);
      note = ok ? l.chatCopiedForChat(paths.length) : l.chatCopyFailed;
    }
    if (mounted) setState(() => _note = note);
  }

  /// "ZIP…": what goes into it, then one file to upload, or the same files
  /// without the archive for a chat that does not open ZIP (the owner's
  /// idea, 2026-12-09).
  Future<void> _makeZip() async {
    final export = _export;
    if (export == null) return;
    final l = context.l10n;
    final picked = await showDialog<(Set<ExchangeZipPart>, bool)>(
      context: context,
      builder: (_) => _ZipDialog(
        initial: ref.read(settingsProvider).exchange.zipParts,
        hasPages: export.contexts.isNotEmpty,
        hasPictures: export.sheets.isNotEmpty || export.crops.isNotEmpty,
      ),
    );
    if (picked == null || !mounted) return;
    final (parts, zip) = picked;
    unawaited(_changeOptions((e) => e.copyWith(zipParts: parts)));
    final List<String> paths;
    if (zip) {
      final file = await writeExchangeZip(export, parts, prompt: _prompt.text);
      if (file == null) return;
      paths = [file.path];
    } else {
      final names = exchangeZipFiles(export, parts);
      if (names.isEmpty) return;
      if (parts.contains(ExchangeZipPart.prompt)) await _writePrompt(export);
      paths = [for (final f in names) p.join(export.dir, f)];
    }
    if (!mounted) return;
    String note;
    if (Platform.isAndroid) {
      note = await shareFiles(paths, title: l.chatZipTitle) ? l.chatSent : l.chatShareFailed;
    } else if (zip) {
      note = copyFilesToClipboard(paths) ? l.chatZipCopied : l.chatZipMade;
    } else {
      note = copyFilesToClipboard(paths) ? l.chatFilesCopied(paths.length) : l.chatCopyFailed;
    }
    if (mounted) setState(() => _note = note);
  }

  Future<void> _copyPrompt() async {
    await Clipboard.setData(ClipboardData(text: _prompt.text));
    _copied = _prompt.text;
    if (mounted) setState(() => _note = context.l10n.chatCopiedPrompt);
  }

  Future<void> _openGallery({bool pieces = false}) async {
    final export = _export;
    if (export == null) return;
    final result = await showExchangeGallery(
      context,
      _shown,
      page: _page,
      onPage: _pickPage,
      onPerPage: (v) => unawaited(_changeOptions((e) => e.copyWith(sheetPerPage: v))),
      selected: _selected,
      groups: _groups.text,
      onCopy: _copy,
      pieces: pieces,
      parts: _parts.isEmpty ? null : GalleryParts(read: _readPartPictures, prepare: _prepareParts),
    );
    if (result == null || !mounted) return;
    setState(() {
      _selected
        ..clear()
        ..addAll(result.selected);
    });
    if (result.groups case final groups?) {
      _groups.text = groups;
      unawaited(_rebuild());
    }
  }

  Future<void> _editTemplate() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen(initial: SettingsSection.exchange)));
    if (!mounted) return;
    setState(_resetPrompt);
    unawaited(_rebuild());
  }

  /// Clears the answer fields without counting the empty answer.
  void _clearAnswer() {
    for (final c in [_answer, _answer2]) {
      c.removeListener(_parse);
      c.clear();
      c.addListener(_parse);
    }
  }

  /// Another round for the pieces the answer had nothing for ([missing]),
  /// the ones asked again ([again]) and the translations too long for their
  /// bubbles ([shorter]): what was answered so far is kept, the answer fields
  /// are for the new answer.
  Future<void> _startRound(
    List<ExchangeLabel> missing,
    List<ExchangeLabel> again, {
    List<ShorterAsk> shorter = const [],
  }) async {
    final labels = {...missing, ...again, for (final s in shorter) s.label};
    _clearAnswer();
    setState(() {
      _acceptShown();
      _first ??= _export;
      _rounds++;
      _round = [
        for (final it in _items)
          if (labels.contains(it.label)) it,
      ];
      _roundMissing = missing;
      _roundAgain = again;
      _roundShorter = shorter;
      _tooLong = [];
      _roundDir = Directory(p.join(_first!.dir, 'again_$_rounds'));
      _resetPrompt();
      _match = null;
      _fromFiles = null;
      _note = null;
      _selected.clear();
      _page.value = null;
      _askAgain.clear();
    });
    _saveDraftSoon();
    await _rebuild();
  }

  /// Back to the pictures and instructions of the whole exchange; the
  /// answers taken stay.
  void _backToAll() {
    final first = _first;
    if (first == null) return;
    setState(() {
      _round = null;
      _roundDir = null;
      _export = first;
      _resetPrompt();
      _prompt.text = first.prompt;
      _note = null;
      _selected.clear();
      _page.value = null;
    });
  }

  Future<void> _apply() async {
    final export = _export, match = _shownMatch;
    if (export == null || match == null || _applying) return;
    final settings = ref.read(settingsProvider);
    setState(() {
      _applying = true;
      _applyError = null;
    });
    final ({int changed, List<ExchangeLabel> lost}) result;
    try {
      result = await applyExchange(
        ref.read(workspaceProvider.notifier),
        ref.read(workspaceProvider),
        _items,
        match,
        export.mode,
        placeholder: settings.exchange.placeholder,
        retryOmissions: widget.request.retryOmissions,
        commitOmissions: widget.request.commitOmissions,
      );
    } on CancelledException {
      if (mounted) setState(() => _applying = false);
      return;
    } catch (e, st) {
      _appLog.error('exchange_apply_failed', e, st);
      if (mounted) {
        setState(() {
          _applying = false;
          _applyError = e;
        });
      }
      return;
    }
    // The answers are in the pages now: the draft goes.
    _draftTimer?.cancel();
    _draftTimer = null;
    if (_dir case final dir? when dir.path.isNotEmpty) {
      final log = _appLog;
      unawaited(
        ExchangeDraft.delete(dir).catchError((Object e, StackTrace st) => log.error('exchange_draft_failed', e, st)),
      );
    }
    if (!mounted) return;
    // Parts with memory: what the chat noted goes on to the next parts.
    final remembered = settings.exchange.autoTerms ? _takeSuggested() : 0;
    ref.read(servicesProvider).appLog.child(stage: 'exchange').info('exchange_applied', {
      'remembered': remembered,
      'mode': export.mode.name,
      'found': match.replies.length,
      'missing': match.missing.length,
      'changed': result.changed,
      'lost': result.lost.length,
    });
    final l = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.pop(context, true);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          [
            l.chatApplied(result.changed),
            if (result.lost.isNotEmpty) l.chatLost(_codes(result.lost)),
            if (remembered > 0) l.chatNewTermsAdded(remembered),
          ].join('\n'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final export = _export;
    final existing = widget.existing != null;
    final pages = existing ? widget.existing!.pages.length : widget.request.pageIds.length;
    // In parts: all of them (also while the first part is being prepared).
    final count = _parts.isNotEmpty
        ? _wholeItems.length
        : export?.items.length ?? (existing ? 0 : exchangeItems(_pages, _mode).length);
    final canApply = export != null && (_shownMatch?.replies.isNotEmpty ?? false);
    // While the answer is written into the pages, the window stays (closed,
    // the writing would go on unseen).
    // A phone: the whole screen, the mode switch on a line of its own, the
    // buttons below wrapping (the owner, 2026-12-07). A computer: "Full
    // window" on a button, remembered.
    final narrow = MediaQuery.sizeOf(context).width < exchangeNarrowWidth;
    final wideHeader = MediaQuery.sizeOf(context).width >= 1200;
    final maximized = ref.watch(settingsProvider.select((s) => s.exchange.maximized));
    final Widget modeSwitch = !widget.request.modeFixed && !_fixed
        ? SegmentedButton<ExchangeMode>(
            showSelectedIcon: !narrow,
            segments: [
              ButtonSegment(value: ExchangeMode.both, label: Text(l.chatModeBoth)),
              ButtonSegment(value: ExchangeMode.recognize, label: Text(l.chatModeRecognize)),
              ButtonSegment(value: ExchangeMode.translate, label: Text(l.chatModeTranslate)),
            ],
            selected: {_mode},
            // The answers taken belong to this mode.
            onSelectionChanged: _rounds > 0 || _accepted.isNotEmpty
                ? null
                : (s) {
                    setState(() {
                      _mode = s.first;
                      _match = null;
                      _resetPrompt();
                    });
                    unawaited(_rebuild());
                  },
          )
        : Chip(label: Text(_modeLabel(l, _mode)));
    final pictureCount = export?.pictures.length ?? 0;
    final body = Padding(
      padding: narrow ? const EdgeInsets.fromLTRB(12, 8, 12, 8) : const EdgeInsets.fromLTRB(24, 20, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.forum_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l.chatTitle,
                  style: theme.textTheme.titleLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: l.chatHelpTooltip,
                // As high as the switch of the modes: the window keeps its room.
                visualDensity: VisualDensity.compact,
                onPressed: () => showHelp(context, HelpTopic.exchange),
                icon: const Icon(Icons.help_outline),
              ),
              if (!narrow)
                IconButton(
                  key: const ValueKey('exchange-maximize'),
                  tooltip: maximized ? l.chatRestore : l.chatMaximize,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _changeOptions((e) => e.copyWith(maximized: !maximized)),
                  icon: Icon(maximized ? Icons.fullscreen_exit : Icons.fullscreen),
                ),
              if (narrow)
                IconButton(
                  tooltip: l.cancel,
                  visualDensity: VisualDensity.compact,
                  onPressed: _applying ? null : () => Navigator.pop(context, false),
                  icon: const Icon(Icons.close),
                )
              else if (wideHeader) ...[
                const SizedBox(width: 8),
                modeSwitch,
              ],
            ],
          ),
          // The modes below the title unless there is room for both: a phone
          // on its side squeezed the title into one letter a line (the owner,
          // 2026-12-09). Which chats suit is told by the help, not here.
          if (!wideHeader) ...[const SizedBox(height: 6), Align(alignment: Alignment.centerLeft, child: modeSwitch)],
          const SizedBox(height: 4),
          // Before copying, what is prepared ("2 pages · 34 lines · 2 pictures").
          Text(
            l.chatSummary(pages, count) + (pictureCount > 0 ? l.chatSummaryPictures(pictureCount) : ''),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Expanded(
            child: SingleChildScrollView(
              child: LayoutBuilder(
                // Wide: what to send and the answer side by side, both in sight.
                builder: (context, c) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Room for the floating labels of the fields.
                    if (!_fixed) Padding(padding: const EdgeInsets.only(top: 8), child: _optionsRow(l, theme)),
                    if (!_fixed && _mode != ExchangeMode.recognize) ...[
                      const SizedBox(height: 10),
                      _translationRow(l, theme),
                    ],
                    const SizedBox(height: 12),
                    if (_parts.isNotEmpty) ...[_partBar(l, theme), const SizedBox(height: 12)],
                    if (c.maxWidth >= 1000)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _sendCard(l, theme)),
                          const SizedBox(width: 12),
                          Expanded(child: _answerCard(l, theme)),
                        ],
                      )
                    else ...[
                      _sendCard(l, theme),
                      const SizedBox(height: 12),
                      _answerCard(l, theme),
                    ],
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: narrow ? 8 : 12),
          if (narrow)
            // "Cancel" is the cross at the top; the folder is the
            // computer's.
            FilledButton.icon(
              onPressed: canApply && !_applying ? _apply : null,
              icon: const Icon(Icons.check),
              label: Text(widget.request.fromRun ? l.chatApplyContinue : l.chatApply),
            )
          else
            Row(
              children: [
                if (export != null)
                  TextButton.icon(
                    onPressed: () => showInExplorer(export.dir),
                    icon: const Icon(Icons.folder_open_outlined),
                    label: Text(l.chatOpenFolder),
                  ),
                const Spacer(),
                TextButton(onPressed: _applying ? null : () => Navigator.pop(context, false), child: Text(l.cancel)),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: canApply && !_applying ? _apply : null,
                  icon: const Icon(Icons.check),
                  label: Text(widget.request.fromRun ? l.chatApplyContinue : l.chatApply),
                ),
              ],
            ),
        ],
      ),
    );
    return PopScope(
      canPop: !_applying,
      child: narrow || maximized
          ? Dialog.fullscreen(child: SafeArea(child: body))
          : Dialog(
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1280, maxHeight: 860), child: body),
            ),
    );
  }

  /// Which part is shown, "Back" and "Next".
  Widget _partBar(AppLocalizations l, ThemeData theme) {
    final numbersOf = _partPageNumbers;
    final numbers = numbersOf(_part);
    final busy = _exporting || _applying;
    final title = Text(
      l.chatPartOf(_part + 1, _parts.length, pagesText(numbers)),
      style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onSecondaryContainer),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: BoxDecoration(color: theme.colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(8)),
      child: Row(
        children: [
          OutlinedButton.icon(
            onPressed: _part > 0 && !busy ? () => _goToPart(_part - 1) : null,
            icon: const Icon(Icons.chevron_left),
            label: Text(l.chatPartBack),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Any part at once, not only the next one (the owner's idea).
                PopupMenuButton<int>(
                  key: const ValueKey('exchange-part-menu'),
                  tooltip: l.chatPartPick,
                  enabled: !busy,
                  initialValue: _part,
                  onSelected: (n) {
                    if (n != _part) unawaited(_goToPart(n));
                  },
                  itemBuilder: (_) => [
                    for (var n = 0; n < _parts.length; n++)
                      PopupMenuItem(
                        value: n,
                        child: Text(l.chatPartItem(n + 1, pagesText(numbersOf(n)), _answeredIn(n), _itemsIn(n))),
                      ),
                  ],
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: title),
                      Icon(Icons.arrow_drop_down, color: theme.colorScheme.onSecondaryContainer),
                    ],
                  ),
                ),
                Text(
                  l.chatPartHelp,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSecondaryContainer),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: _part < _parts.length - 1 && !busy ? () => _goToPart(_part + 1) : null,
            icon: const Icon(Icons.chevron_right),
            label: Text(l.chatPartNext),
          ),
        ],
      ),
    );
  }

  Widget _optionsRow(AppLocalizations l, ThemeData theme) {
    final s = ref.watch(settingsProvider.select((s) => s.exchange));
    final sheets = _mode.sendsImages;
    final items = _export?.items ?? const <ExchangeItem>[];
    Widget dropdown<T>(
      String label,
      T value,
      Map<T, String> options,
      void Function(T v) onChanged, {
      double width = 200,
    }) => SizedBox(
      width: width,
      child: DropdownButtonFormField<T>(
        // The value may change from elsewhere ("Send in parts").
        key: ValueKey('$label=$value'),
        initialValue: value,
        isDense: true,
        // Long names (other languages) end with "…" instead of spilling over.
        isExpanded: true,
        decoration: InputDecoration(labelText: label, isDense: true, border: const OutlineInputBorder()),
        items: [
          for (final e in options.entries)
            DropdownMenuItem(
              value: e.key,
              child: Text(e.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // The chat it goes to: how many pictures it takes at once (the
        // owner's "chat profiles": added, changed and deleted by the user).
        dropdown(l.chatSite, s.chat?.name ?? '', {
          '': l.chatSiteNone,
          for (final c in s.chatProfiles) c.name: c.pictures > 0 ? l.chatProfileLabel(c.name, c.pictures) : c.name,
        }, (v) => _changeOptions((e) => e.copyWith(chatProfile: v))),
        IconButton(
          key: const ValueKey('exchange-chat-profiles'),
          tooltip: l.chatProfilesTitle,
          icon: const Icon(Icons.edit_note),
          onPressed: _editChatProfiles,
        ),
        if (widget.request.pageIds.length > 1)
          dropdown(l.chatPartPages, s.partPages, {
            0: l.chatPartAll,
            for (final n in {1, 2, 3, 5, 10, if (s.partPages > 0) s.partPages}.toList()..sort()) n: '$n',
          }, _setPartPages),
        if (sheets) ...[
          if (s.images.hasSheets)
            dropdown(l.chatSheetLayout, s.sheetLayout, sheetLayoutLabels(l), (v) {
              _changeOptions((e) => e.copyWith(sheetLayout: v));
            }),
          dropdown(
            l.chatSheets,
            s.grouping,
            {SheetGrouping.size: l.chatGroupingSize, SheetGrouping.count: l.chatGroupingCount},
            (v) => _changeOptions((e) => e.copyWith(grouping: v)),
            width: 240,
          ),
          if (s.grouping == SheetGrouping.count)
            dropdown(l.chatPerSheet, s.perSheet, {
              for (final n in {1, 2, 3, 4, 6, 8, 10, 12, 16, 20, 30, s.perSheet}.toList()..sort()) n: '$n',
            }, (v) => _changeOptions((e) => e.copyWith(perSheet: v))),
          dropdown(l.chatSheetSize, s.sheetMaxPx, {
            for (final n in {1200, 1600, 2000, 2400, 3000, s.sheetMaxPx}.toList()..sort()) n: '$n px',
          }, (v) => _changeOptions((e) => e.copyWith(sheetMaxPx: v))),
        ],
        // "On a sheet" without sheets: the pages go as pictures of their own.
        dropdown(
          l.chatContextImage,
          !sheets && s.contextImage == ContextImage.onSheet ? ContextImage.separate : s.contextImage,
          {
            ContextImage.off: l.chatContextOff,
            ContextImage.separate: l.chatContextSeparate,
            if (sheets) ContextImage.onSheet: l.chatContextOnSheet,
          },
          (v) => _changeOptions((e) => e.copyWith(contextImage: v)),
        ),
        if (sheets) ...[
          SizedBox(
            width: 220,
            child: TextField(
              controller: _groups,
              // Numbered among all the pieces: for the whole exchange only.
              enabled: _round == null,
              decoration: InputDecoration(
                labelText: l.chatGroups,
                hintText: l.chatGroupsHint,
                // Which number is which piece.
                helperText: items.isEmpty
                    ? null
                    : l.chatGroupsNumbers(items.first.label.code, items.length, items.last.label.code),
                errorText: _groupsError,
                errorMaxLines: 3,
                isDense: true,
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: l.chatGalleryPieces,
                  onPressed: _export == null || _export!.previews.isEmpty ? null : () => _openGallery(pieces: true),
                  icon: const Icon(Icons.content_cut),
                ),
              ),
              onChanged: (_) => _rebuildSoon(),
            ),
          ),
          FilterChip(
            label: Text(l.chatSheetPerPage),
            selected: s.sheetPerPage,
            onSelected: (v) => _changeOptions((e) => e.copyWith(sheetPerPage: v)),
          ),
        ],
      ],
    );
  }

  /// The glossary and the styles of translation (for the modes that
  /// translate): they go into the instructions.
  Widget _translationRow(AppLocalizations l, ThemeData theme) {
    final s = ref.watch(settingsProvider.select((s) => s.exchange));
    final words = Glossary.parse(ref.watch(workspaceProvider.select((w) => w.glossary))).entries.length;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ActionChip(
          avatar: const Icon(Icons.menu_book_outlined, size: 18),
          label: Text(l.glossaryButton(words)),
          onPressed: _editGlossary,
        ),
        const SizedBox(width: 8),
        // Before the chips: a lone icon on a line of its own would look lost.
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.chatStyles, style: theme.textTheme.bodyMedium),
            IconButton(
              tooltip: l.chatStylesOwn,
              visualDensity: VisualDensity.compact,
              onPressed: _editTemplate,
              icon: const Icon(Icons.edit_note),
            ),
          ],
        ),
        // No style: the instructions as they are built in.
        FilterChip(
          label: Text(l.styleNone),
          selected: s.chosenStyles.isEmpty,
          onSelected: (_) => _changeOptions((e) => e.copyWith(activeStyles: const [])),
        ),
        for (final style in s.allStyles)
          FilterChip(
            label: Text(promptStyleName(l, style)),
            tooltip: style.text,
            selected: s.activeStyles.contains(style.id),
            onSelected: (on) => _changeOptions(
              (e) => e.copyWith(
                activeStyles: [
                  for (final id in e.activeStyles)
                    if (id != style.id) id,
                  if (on) style.id,
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _sendCard(AppLocalizations l, ThemeData theme) {
    final export = _export;
    final all = export?.pictures ?? const <String>[];
    // With many pages, the pictures of one.
    final pictures = export == null ? all : picturesOfPage(export, _page.value);
    // Picked on the page shown: those of other pages stay picked, but would
    // go with the instructions of another page.
    final picked = [
      for (final f in pictures)
        if (_selected.contains(f)) f,
    ];
    final elsewhere = [
      for (final f in all)
        if (_selected.contains(f) && !pictures.contains(f)) f,
    ].length;
    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.chatStep1, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(pictures.isEmpty ? l.chatStep1TextHelp : l.chatStep1Help, style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            if (_round case final round?) ...[
              Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.replay, color: theme.colorScheme.onSecondaryContainer),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.chatRoundBanner(round.length, _codes([for (final it in round) it.label])),
                        style: TextStyle(color: theme.colorScheme.onSecondaryContainer),
                      ),
                    ),
                    TextButton(onPressed: _backToAll, child: Text(l.chatRoundBack)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_exporting && export == null)
              Row(
                children: [
                  const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 12),
                  Text(l.chatPreparing),
                ],
              )
            else if (_exportError != null)
              Text(l.chatExportFailed('$_exportError'), style: TextStyle(color: theme.colorScheme.error))
            else if (export != null && export.items.isEmpty)
              Text(l.chatNoPieces, style: TextStyle(color: theme.colorScheme.error))
            else if (export != null) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // Everything in one go (the owner's idea): on a phone the
                  // share list, on a computer files for one Ctrl+V.
                  if (Platform.isAndroid || Platform.isWindows)
                    Tooltip(
                      message: Platform.isAndroid ? l.chatSendToChatHelp : l.chatCopyForChatHelp,
                      child: FilledButton.icon(
                        key: const ValueKey('exchange-send-all'),
                        onPressed: () => _sendAll(picked.isEmpty ? pictures : picked),
                        icon: Icon(Platform.isAndroid ? Icons.send : Icons.content_paste_go),
                        label: Text(Platform.isAndroid ? l.chatSendToChat : l.chatCopyForChat),
                      ),
                    ),
                  Tooltip(
                    message: l.chatZipTooltip,
                    child: OutlinedButton.icon(
                      key: const ValueKey('exchange-zip'),
                      onPressed: _makeZip,
                      icon: const Icon(Icons.folder_zip_outlined),
                      label: Text(l.chatZip),
                    ),
                  ),
                  // Files on the clipboard: a computer's only.
                  if (pictures.isNotEmpty && !Platform.isAndroid)
                    FilledButton.tonalIcon(
                      onPressed: () => _copyPictures(picked.isEmpty ? pictures : picked),
                      icon: const Icon(Icons.collections_outlined),
                      label: Text(
                        picked.isEmpty ? l.chatCopyPictures(pictures.length) : l.chatCopySelected(picked.length),
                      ),
                    ),
                  FilledButton.tonalIcon(
                    onPressed: _copyPrompt,
                    icon: const Icon(Icons.content_copy),
                    label: Text(l.chatCopyPrompt),
                  ),
                  // The text alone, for instructions of the user's own.
                  if (_mode == ExchangeMode.translate) ...[
                    FilledButton.tonalIcon(
                      onPressed: _copyText,
                      icon: const Icon(Icons.notes),
                      label: Text(l.chatCopyText),
                    ),
                    OutlinedButton(
                      key: const ValueKey('exchange-copy-plain'),
                      onPressed: _textItems.isEmpty ? null : () => _copyText(plain: true),
                      child: Text(l.chatCopyPlain),
                    ),
                  ],
                  ExchangePagePicker(export: export, page: _page.value, onChanged: _pickPage),
                  if (all.isNotEmpty)
                    IconButton(
                      tooltip: l.chatGalleryOpen,
                      onPressed: _openGallery,
                      icon: const Icon(Icons.open_in_full),
                    ),
                  if (_exporting)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(l.chatRequestSize(export.items.length, _prompt.text.length), style: theme.textTheme.bodySmall),
              // More pictures than the chat takes in one message, or a ZIP it
              // does not take.
              if (_options.chat case final chat?
                  when _mode.sendsImages && chat.pictures > 0 && all.length > chat.pictures)
                Padding(
                  key: const ValueKey('exchange-too-many-pictures'),
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l.chatTooManyPictures(all.length, chat.pictures),
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.tertiary),
                  ),
                ),
              if (_options.chat case final chat? when !chat.zip)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(l.chatNoZip(chat.name), style: theme.textTheme.bodySmall),
                ),
              if (elsewhere > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l.chatSelectedElsewhere(elsewhere),
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.tertiary),
                  ),
                ),
              if (_partsAdvice() case final size?)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.call_split, color: theme.colorScheme.onTertiaryContainer),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l.chatRequestBig(size),
                            style: TextStyle(color: theme.colorScheme.onTertiaryContainer),
                          ),
                        ),
                        TextButton(onPressed: () => _setPartPages(size), child: Text(l.chatRequestSplit)),
                      ],
                    ),
                  ),
                ),
              if (_note != null) ...[
                const SizedBox(height: 8),
                Text(_note!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary)),
              ],
              if (pictures.isNotEmpty) ...[const SizedBox(height: 12), _pictureStrip(l, export, pictures)],
              // The user's presets of instructions, when there are.
              if (ref.watch(settingsProvider.select((s) => s.exchange)) case final s
                  when s.presetsFor(s.promptKind(_mode)).isNotEmpty) ...[
                const SizedBox(height: 12),
                PromptPresetPicker(
                  settings: s,
                  kind: s.promptKind(_mode),
                  onPick: (text) {
                    setState(_resetPrompt);
                    unawaited(_changeOptions((e) => e.withPrompt(e.promptKind(_mode), text)));
                  },
                ),
              ],
              const SizedBox(height: 4),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(_promptChanged ? l.chatPromptChanged : l.chatShowPrompt, style: theme.textTheme.bodyMedium),
                children: [
                  TextField(
                    controller: _prompt,
                    minLines: 6,
                    maxLines: 14,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(border: OutlineInputBorder()),
                    onChanged: (_) {
                      if (!_promptChanged) setState(() => _promptChanged = true);
                    },
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (_promptChanged)
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _resetPrompt();
                              _prompt.text = _promptOf(export);
                            });
                            unawaited(_rebuild());
                          },
                          child: Text(l.chatPromptUndo),
                        ),
                      TextButton.icon(
                        onPressed: _editTemplate,
                        icon: const Icon(Icons.tune),
                        label: Text(l.chatPromptTemplate),
                      ),
                      // The owner's idea: a long conversation goes on in a new chat.
                      Tooltip(
                        message: l.chatContinueTooltip,
                        child: TextButton.icon(
                          key: const ValueKey('exchange-continue'),
                          onPressed: () => showChatContinueDialog(context, widget.request.pageIds),
                          icon: const Icon(Icons.forward_to_inbox_outlined),
                          label: Text(l.chatContinue),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// The pictures in a row: the wheel scrolls it sideways, arrows at the
  /// ends, a tick on each to pick it for copying.
  Widget _pictureStrip(AppLocalizations l, ExchangeExport export, List<String> pictures) {
    void by(double dx) {
      if (!_strip.hasClients) return;
      final to = (_strip.offset + dx).clamp(0.0, _strip.position.maxScrollExtent);
      unawaited(_strip.animateTo(to, duration: const Duration(milliseconds: 200), curve: Curves.easeOut));
    }

    return Row(
      children: [
        IconButton(onPressed: () => by(-320), icon: const Icon(Icons.chevron_left)),
        Expanded(
          child: Listener(
            onPointerSignal: (e) {
              if (e is! PointerScrollEvent || !_strip.hasClients) return;
              // The strip takes the wheel: the window behind it stays.
              GestureBinding.instance.pointerSignalResolver.register(e, (e) {
                final s = e as PointerScrollEvent;
                final d = s.scrollDelta.dx != 0 ? s.scrollDelta.dx : s.scrollDelta.dy;
                _strip.jumpTo((_strip.offset + d).clamp(0.0, _strip.position.maxScrollExtent));
              });
            },
            child: Scrollbar(
              controller: _strip,
              thumbVisibility: true,
              child: SizedBox(
                height: 168,
                child: ListView.separated(
                  controller: _strip,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(bottom: 14),
                  itemCount: pictures.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final f = pictures[i];
                    return _Thumb(
                      // Made again with the folder: the picture loads anew.
                      key: ValueKey((export, f)),
                      file: p.join(export.dir, f),
                      name: f,
                      range: pictureCaption(l, export, f),
                      selected: _selected.contains(f),
                      onToggle: () => setState(() => _selected.contains(f) ? _selected.remove(f) : _selected.add(f)),
                      onCopy: () => _copyPictures([f]),
                      copyTooltip: l.chatCopyOne,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        IconButton(onPressed: () => by(320), icon: const Icon(Icons.chevron_right)),
      ],
    );
  }

  Widget _answerCard(AppLocalizations l, ThemeData theme) {
    // With a page picked or in parts, what the answer has for the pages shown.
    final page = _pickedPage;
    final pages = page != null ? {page} : _partNumbers;
    bool shownHere(ExchangeLabel x) => pages == null || pages.contains(x.page);
    final shown = _shownMatch;
    final match = shown == null || pages == null ? shown : _matchOn(shown, pages);
    final total = _items.where((it) => shownHere(it.label)).length;
    // In parts: what was taken in all of them.
    final accepted = _parts.isNotEmpty ? _accepted.length : _accepted.keys.where(shownHere).length;
    final acceptedOf = _parts.isNotEmpty ? _items.length : total;
    final warn = TextStyle(color: theme.colorScheme.error);
    final s = ref.watch(settingsProvider.select((s) => s.exchange));
    final two = s.twoLists(_mode);
    final sep = _separator;
    TextField field(TextEditingController c, String hint, {String? label}) => TextField(
      controller: c,
      minLines: 6,
      maxLines: 9,
      style: const TextStyle(fontFamily: 'Consolas', fontSize: 13),
      decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
    );
    return Card.outlined(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The form of the answer goes under the title when they do not fit
            // side by side (three choices since "Translation only").
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(l.chatStep2, style: theme.textTheme.titleMedium),
                // "Translation only" (fewer tokens), one field, or two lists.
                if (_mode == ExchangeMode.both && widget.existing == null)
                  SegmentedButton<int>(
                    key: const ValueKey('chat-answer-form'),
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: 0, label: Text(l.chatOnlyTranslation), tooltip: l.chatOnlyTranslationHelp),
                      ButtonSegment(value: 1, label: Text(l.chatOneField)),
                      ButtonSegment(value: 2, label: Text(l.chatTwoFields)),
                    ],
                    selected: {
                      s.onlyTranslation
                          ? 0
                          : s.apart
                          ? 2
                          : 1,
                    },
                    onSelectionChanged: (v) {
                      setState(_resetPrompt);
                      unawaited(
                        _changeOptions(
                          (e) => e.copyWith(
                            onlyTranslation: v.first == 0,
                            apart: switch (v.first) {
                              1 => false,
                              2 => true,
                              _ => e.apart,
                            },
                          ),
                        ).then((_) => _parse()),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_offer != null) ...[
              Container(
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.content_paste_go, color: theme.colorScheme.onPrimaryContainer),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.chatClipboardOffer(_offerFound, _items.length),
                        style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
                      ),
                    ),
                    TextButton(onPressed: () => _takeOffer(paste: true), child: Text(l.chatClipboardPaste)),
                    IconButton(
                      tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                      onPressed: () => _takeOffer(paste: false),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (_suggested.isNotEmpty || _suggestedNotes.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.chatNewTerms, style: TextStyle(color: theme.colorScheme.onTertiaryContainer)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final e in _suggested)
                          FilterChip(
                            label: Text(e.line),
                            selected: !_skipped.contains(e),
                            onSelected: (v) => setState(() => v ? _skipped.remove(e) : _skipped.add(e)),
                          ),
                        for (final n in _suggestedNotes)
                          FilterChip(
                            avatar: const Icon(Icons.record_voice_over_outlined, size: 16),
                            label: Text(n),
                            selected: !_skippedNotes.contains(n),
                            onSelected: (v) => setState(() => v ? _skippedNotes.remove(n) : _skippedNotes.add(n)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed:
                              _suggested.every(_skipped.contains) && _suggestedNotes.every(_skippedNotes.contains)
                              ? null
                              : _addSuggested,
                          icon: const Icon(Icons.menu_book_outlined),
                          label: Text(l.chatNewTermsAdd),
                        ),
                        // Remembered: the parts carry the names on by themselves.
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Checkbox(
                              key: const ValueKey('exchange-auto-terms'),
                              value: _options.autoTerms,
                              onChanged: (v) => _changeOptions((e) => e.copyWith(autoTerms: v ?? true)),
                            ),
                            Flexible(child: Text(l.chatAutoTerms, style: theme.textTheme.bodySmall)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (_glossaryNote != null) ...[
              Text(_glossaryNote!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary)),
              const SizedBox(height: 8),
            ],
            if (accepted > 0) Text(l.chatAccepted(accepted, acceptedOf)),
            if (_applyError case final error?) Text(l.runFailed(reasonLabel(l, skipReasonFor(error))), style: warn),
            if (match != null) ...[
              Text(
                page != null
                    ? l.chatFoundOnPage(page, match.replies.length, total)
                    : pages != null
                    ? l.chatFoundInPart(match.replies.length, total)
                    : l.chatFound(match.replies.length, total),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: match.replies.length == total ? Colors.green.shade600 : null,
                ),
              ),
              if (_fromFiles case final files? when files.isNotEmpty) Text(l.chatFromFilesNote(files.join(', '))),
              if (match.missing.isNotEmpty) Text(l.chatMissing(_codes(match.missing)), style: warn),
              if (match.unchanged.isNotEmpty) Text(l.chatUnchanged(match.unchanged.length)),
              if (match.unknown.isNotEmpty) Text(l.chatUnknown(_codes(match.unknown)), style: warn),
              if (match.missingArrow.isNotEmpty) Text(l.chatNoArrow(sep, _codes(match.missingArrow)), style: warn),
              if (_untranslated(match) case final left when left.isNotEmpty)
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(l.chatUntranslated(_codes(left)), style: warn),
                    TextButton(
                      onPressed: () => setState(() => _askAgain.text = [for (final x in left) x.code].join(', ')),
                      child: Text(l.chatUntranslatedAsk),
                    ),
                  ],
                ),
              if ([
                    for (final s in _tooLong)
                      if (shownHere(s.label)) s,
                  ]
                  case final tooLong when tooLong.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(l.chatTooLong(_codes([for (final s in tooLong) s.label])), style: warn),
                      FilledButton.tonalIcon(
                        onPressed: _exporting ? null : () => _startRound(const [], const [], shorter: tooLong),
                        icon: const Icon(Icons.compress),
                        label: Text(l.chatAskShorter(tooLong.length)),
                      ),
                    ],
                  ),
                ),
              if (match.repeated.isNotEmpty) Text(l.chatRepeated(_codes(match.repeated))),
              const SizedBox(height: 8),
              // In another round: once its answer is there.
              if (_round == null || _match != null) ...[_roundRow(l, theme, match), const SizedBox(height: 8)],
            ],
            if (two)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: field(_answer, l.chatAnswerHint, label: l.chatOriginalField)),
                  const SizedBox(width: 8),
                  Expanded(child: field(_answer2, l.chatAnswerHintTranslation, label: l.chatTranslationField)),
                ],
              )
            else
              field(
                _answer,
                _mode == ExchangeMode.both
                    ? (s.onlyTranslation ? '[01-003] Я ОПОЗДАЛ!' : "[01-003] I'M LATE! $sep Я ОПОЗДАЛ!")
                    : l.chatAnswerHint,
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(onPressed: _paste, icon: const Icon(Icons.content_paste), label: Text(l.chatPaste)),
                if (_mode == ExchangeMode.translate)
                  OutlinedButton(
                    key: const ValueKey('exchange-paste-ordered'),
                    onPressed: _textItems.isEmpty ? null : _pasteOrdered,
                    child: Text(l.chatPasteOrdered),
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: OutlinedButton.icon(
                        onPressed: _export == null ? null : _fromTextFiles,
                        icon: const Icon(Icons.description_outlined),
                        label: Text(l.chatFromFiles),
                      ),
                    ),
                    InfoHint(switch (_mode) {
                      ExchangeMode.translate => l.chatFromFilesInfoTranslate(sep),
                      ExchangeMode.recognize => l.chatFromFilesInfoRecognize(sep),
                      ExchangeMode.both => l.chatFromFilesInfoBoth(sep),
                    }),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: _openTxt,
                  icon: const Icon(Icons.file_open_outlined),
                  label: Text(l.chatOpenTxt),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// "Ask again" (labels of pieces answered badly) and the button for
  /// another round: the missing pieces and the ones asked again.
  Widget _roundRow(AppLocalizations l, ThemeData theme, ExchangeMatch match) {
    final missing = match.missing;
    List<ExchangeLabel> again = const [];
    String? error;
    try {
      final sent = {for (final it in _items) it.label};
      final written = ExchangeLabel.parseList(_askAgain.text);
      final unknown = [
        for (final label in written)
          if (!sent.contains(label)) label,
      ];
      if (unknown.isNotEmpty) error = l.chatAskAgainUnknown(_codes(unknown));
      again = [
        for (final label in written)
          if (sent.contains(label) && !missing.contains(label)) label,
      ];
    } on FormatException catch (e) {
      error = l.chatAskAgainWrong(e.message);
    }
    final count = missing.length + again.length;
    // Nothing missing: the button is for asking again.
    final label = missing.isEmpty
        ? l.chatResendAgain(count)
        : again.isEmpty
        ? l.chatResendMissing(count)
        : l.chatResendBoth(count);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 260,
          child: TextField(
            controller: _askAgain,
            decoration: InputDecoration(
              isDense: true,
              border: const OutlineInputBorder(),
              labelText: l.chatAskAgain,
              hintText: '01-002, 03-005',
              errorText: error,
              errorMaxLines: 2,
              suffixIcon: InfoHint(l.chatAskAgainInfo),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        FilledButton.tonalIcon(
          onPressed: count == 0 || error != null || _exporting ? null : () => _startRound(missing, again),
          icon: const Icon(Icons.replay),
          label: Text(label),
        ),
      ],
    );
  }
}

/// What [match] has for the pieces of [pages]; labels that were not sent
/// stay (they belong to no page of the exchange).
ExchangeMatch _matchOn(ExchangeMatch match, Set<int> pages) {
  List<ExchangeLabel> own(List<ExchangeLabel> labels) => [
    for (final x in labels)
      if (pages.contains(x.page)) x,
  ];
  return ExchangeMatch(
    replies: {
      for (final e in match.replies.entries)
        if (pages.contains(e.key.page)) e.key: e.value,
    },
    missing: own(match.missing),
    unknown: match.unknown,
    missingArrow: own(match.missingArrow),
    repeated: own(match.repeated),
    sources: match.sources,
    unchanged: own(match.unchanged),
  );
}

String _codes(List<ExchangeLabel> labels) {
  const most = 20;
  final shown = [for (final l in labels.take(most)) l.code].join(', ');
  return labels.length > most ? '$shown … (+${labels.length - most})' : shown;
}

String _modeLabel(AppLocalizations l, ExchangeMode mode) => switch (mode) {
  ExchangeMode.both => l.chatModeBoth,
  ExchangeMode.recognize => l.chatModeRecognize,
  ExchangeMode.translate => l.chatModeTranslate,
};

class _Thumb extends StatelessWidget {
  const _Thumb({
    super.key,
    required this.file,
    required this.name,
    required this.range,
    required this.selected,
    required this.onToggle,
    required this.onCopy,
    required this.copyTooltip,
  });

  final String file;
  final String name;

  /// Running numbers of the pieces on it (`1–4`).
  final String range;
  final bool selected;
  final VoidCallback onToggle;
  final VoidCallback onCopy;
  final String copyTooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            height: 108,
            constraints: const BoxConstraints(minWidth: 60, maxWidth: 220),
            decoration: BoxDecoration(
              border: Border.all(
                color: selected ? theme.colorScheme.primary : theme.dividerColor,
                width: selected ? 3 : 1,
              ),
            ),
            child: Image.file(File(file), fit: BoxFit.contain, cacheHeight: 216),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: Checkbox(value: selected, onChanged: (_) => onToggle()),
            ),
            Text(range.isEmpty ? name : range, style: theme.textTheme.labelSmall),
            IconButton(
              tooltip: copyTooltip,
              visualDensity: VisualDensity.compact,
              iconSize: 16,
              onPressed: onCopy,
              icon: const Icon(Icons.content_copy),
            ),
          ],
        ),
      ],
    );
  }
}

/// What "ZIP…" puts into the file.
class _ZipDialog extends StatefulWidget {
  const _ZipDialog({required this.initial, required this.hasPages, required this.hasPictures});

  final Set<ExchangeZipPart> initial;
  final bool hasPages;
  final bool hasPictures;

  @override
  State<_ZipDialog> createState() => _ZipDialogState();
}

class _ZipDialogState extends State<_ZipDialog> {
  late final _parts = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget tick(ExchangeZipPart part, String label, {bool enabled = true}) => CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      value: enabled && _parts.contains(part),
      onChanged: enabled ? (v) => setState(() => v! ? _parts.add(part) : _parts.remove(part)) : null,
      title: Text(label),
    );
    return AlertDialog(
      title: Text(l.chatZipTitle),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.chatZipHelp, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          tick(ExchangeZipPart.prompt, l.chatZipPrompt),
          tick(ExchangeZipPart.text, l.chatZipText),
          tick(ExchangeZipPart.pictures, l.chatZipPictures, enabled: widget.hasPictures),
          tick(ExchangeZipPart.pages, l.chatZipPages, enabled: widget.hasPages),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        Tooltip(
          message: l.chatZipFilesHelp,
          child: OutlinedButton(
            key: const ValueKey('exchange-zip-files'),
            onPressed: _parts.isEmpty ? null : () => Navigator.pop(context, (_parts, false)),
            child: Text(l.chatZipFiles),
          ),
        ),
        FilledButton(
          key: const ValueKey('exchange-zip-make'),
          onPressed: _parts.isEmpty ? null : () => Navigator.pop(context, (_parts, true)),
          child: Text(l.chatZipMake),
        ),
      ],
    );
  }
}
