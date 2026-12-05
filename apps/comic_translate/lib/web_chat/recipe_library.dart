/// The library of chat sites (Settings → Chat sites): the user's own
/// recipes, kept as copies in the data folder (`web_chat/library`), one file
/// each, its name the recipe's own "name". Imported once (pasted from an AI,
/// chosen as a file, saved from a recording), a recipe is there for the
/// editor and the screen alike, by the same entry.
///
/// The settings of a chat site name the entry ([libraryRecipeKey], the file's
/// stem, stable) and its path ([webRecipeFileSetting], what the plugins read):
/// a renamed entry keeps both, a data folder moved finds the file again by
/// the entry ([adoptRecipeFiles]). A recipe file chosen before the library,
/// or brought by an import, is copied in at start; one that is gone is told
/// beside the choice, never replaced silently. New in this project.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart'
    show builtInWebRecipes, webChatOcrId, webChatTranslatorId, webRecipeFileSetting, webRecipeSetting;
import 'package:path/path.dart' as p;

/// The setting that names the chosen library entry (beside the file's path).
const libraryRecipeKey = 'library_recipe';

/// One recipe of the library.
class LibraryRecipe {
  const LibraryRecipe({required this.id, required this.file, required this.recipe});

  /// The file's stem: stable over renames.
  final String id;
  final File file;
  final WebRecipe recipe;

  String get name => recipe.name;

  /// The site as the user knows it (`chat.deepseek.com`).
  String get host => recipe.host;
  bool get images => recipe.images;
}

/// A chat site of the library: its name and the address of its chat's page.
/// Its recipes are those whose start page is of its exact origin.
class ChatSite {
  const ChatSite({required this.id, required this.name, required this.address});

  final String id;
  final String name;
  final Uri address;

  String get origin => address.origin;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'address': address.toString()};

  static ChatSite? fromJson(Object? json) {
    if (json is! Map) return null;
    final address = Uri.tryParse('${json['address'] ?? ''}');
    final id = '${json['id'] ?? ''}';
    final name = '${json['name'] ?? ''}'.trim();
    if (address == null || !webRecipeAddressOk(address) || id.isEmpty || name.isEmpty) return null;
    return ChatSite(id: id, name: name, address: address);
  }
}

/// Why a site cannot move to an address ([RecipeLibrary.moveProblem]).
class SiteMoveProblem {
  /// Not an address a recipe can start at ([webRecipeAddressOk]).
  const SiteMoveProblem.address() : holder = null, error = null;

  /// Another site ([holder]: its name), or recipes of no site (their host),
  /// hold that origin: their recipes would mix.
  const SiteMoveProblem.taken(String this.holder) : error = null;

  /// A recipe of the site would no longer be one there ([error]: why).
  const SiteMoveProblem.recipe(String this.error) : holder = null;

  final String? holder;
  final String? error;
}

/// The name of the library's file of sites, in the library's folder and in
/// a settings file (with the recipes).
const librarySitesName = 'my_sites.json';

/// A recipe checked before it is saved: what it is, or why not.
class RecipeCheck {
  const RecipeCheck.ok(WebRecipe this.recipe) : error = null;
  const RecipeCheck.bad(String this.error) : recipe = null;

  final WebRecipe? recipe;
  final String? error;
  bool get ok => recipe != null;

  /// [text] (a recipe file, or an AI's answer with the recipe in a ```json
  /// block) as a recipe.
  static RecipeCheck of(String text) {
    final json = recipeJsonIn(text);
    if (json == null) return const RecipeCheck.bad('no JSON recipe in the text');
    try {
      return RecipeCheck.ok(WebRecipe.parse(json));
    } on FormatException catch (e) {
      return RecipeCheck.bad(e.message);
    }
  }
}

/// The recipe's JSON in [text]: the text itself, the first ```json block, or
/// the outermost {…}; null when there is none.
String? recipeJsonIn(String text) {
  final t = text.trim();
  if (t.startsWith('{')) return t;
  final block = RegExp(r'```(?:json)?\s*\n([\s\S]*?)```').firstMatch(t);
  if (block != null && block.group(1)!.trim().startsWith('{')) return block.group(1)!.trim();
  final start = t.indexOf('{');
  final end = t.lastIndexOf('}');
  return start >= 0 && end > start ? t.substring(start, end + 1) : null;
}

class RecipeLibrary {
  RecipeLibrary(this.dir);

  /// `web_chat/library` in the data folder.
  final Directory dir;

  /// Every readable recipe, by name (letter case aside).
  List<LibraryRecipe> list() {
    if (!dir.existsSync()) return const [];
    final out = <LibraryRecipe>[];
    for (final e in dir.listSync()) {
      if (e is! File || !e.path.endsWith(webRecipeExtension)) continue;
      try {
        out.add(LibraryRecipe(id: _stem(e.path), file: e, recipe: WebRecipe.parse(e.readAsStringSync())));
      } on Object {
        // A broken file stays out of the list (and in the folder).
      }
    }
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  static String _stem(String path) {
    final name = p.basename(path);
    return name.substring(0, name.length - webRecipeExtension.length);
  }

  LibraryRecipe? byId(String id) {
    if (id.isEmpty) return null;
    for (final r in list()) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// The entry whose file is [path] (null: not one of the library).
  LibraryRecipe? byPath(String path) {
    if (path.isEmpty || !p.isWithin(dir.path, path)) return null;
    return byId(_stem(path));
  }

  /// Saves [text] (checked: [RecipeCheck.of]) as a new entry named [name]
  /// (empty: the recipe's own name); returns it.
  LibraryRecipe add(String text, {String name = ''}) {
    final check = RecipeCheck.of(text);
    if (!check.ok) throw FormatException(check.error!);
    final json = (jsonDecode(recipeJsonIn(text)!) as Map).cast<String, Object?>();
    if (name.trim().isNotEmpty) json['name'] = name.trim();
    dir.createSync(recursive: true);
    final base = _slug('${json['name'] ?? check.recipe!.id}');
    var id = base;
    for (var n = 2; File(p.join(dir.path, '$id$webRecipeExtension')).existsSync(); n++) {
      id = '${base}_$n';
    }
    final file = File(p.join(dir.path, '$id$webRecipeExtension'));
    file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(json));
    return LibraryRecipe(id: id, file: file, recipe: WebRecipe.fromJson(json));
  }

  /// [id] named [name] (its file and id stay).
  void rename(String id, String name) {
    final entry = byId(id);
    if (entry == null || name.trim().isEmpty) return;
    final json = (jsonDecode(entry.file.readAsStringSync()) as Map).cast<String, Object?>();
    json['name'] = name.trim();
    entry.file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(json));
  }

  /// [id]'s recipe replaced by [text] (checked), its name kept unless the
  /// new one is given.
  void replace(String id, String text, {String name = ''}) {
    final entry = byId(id);
    if (entry == null) throw StateError('no recipe $id');
    final check = RecipeCheck.of(text);
    if (!check.ok) throw FormatException(check.error!);
    final json = (jsonDecode(recipeJsonIn(text)!) as Map).cast<String, Object?>();
    json['name'] = name.trim().isNotEmpty ? name.trim() : entry.name;
    entry.file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(json));
  }

  void delete(String id) => byId(id)?.file.deleteSync();

  // ------------------------------------------------------------------ sites

  File get _sitesFile => File(p.join(dir.path, librarySitesName));

  /// The sites the user named, by name: one per origin and per id (the
  /// first of each, should the file hold more).
  List<ChatSite> sites() {
    try {
      final json = jsonDecode(_sitesFile.readAsStringSync());
      final out = <ChatSite>[];
      for (final e in json is List ? json : const []) {
        final s = ChatSite.fromJson(e);
        if (s != null && !out.any((x) => x.origin == s.origin || x.id == s.id)) out.add(s);
      }
      out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return out;
    } on Object {
      return const [];
    }
  }

  void _saveSites(List<ChatSite> sites) {
    dir.createSync(recursive: true);
    _sitesFile.writeAsStringSync(const JsonEncoder.withIndent('  ').convert([for (final s in sites) s.toJson()]));
  }

  /// The site of [recipe] (its start page's exact origin), or null.
  ChatSite? siteOf(WebRecipe recipe) {
    for (final s in sites()) {
      if (s.origin == recipe.start.origin) return s;
    }
    return null;
  }

  /// A site named [name] at [address] (https); the one of that origin when
  /// there is one already (renamed to [name]).
  ChatSite addSite(String name, Uri address) {
    final all = sites();
    final same = all.where((s) => s.origin == address.origin).firstOrNull;
    if (same != null) {
      final renamed = ChatSite(id: same.id, name: name.trim(), address: same.address);
      _saveSites([for (final s in all) s.id == same.id ? renamed : s]);
      return renamed;
    }
    final site = ChatSite(id: _freeId(name, all), name: name.trim(), address: address);
    _saveSites([...all, site]);
    return site;
  }

  /// An id for a site called [name] that none of [taken] has.
  static String _freeId(String name, List<ChatSite> taken) {
    var id = _slug(name);
    for (var n = 2; taken.any((s) => s.id == id); n++) {
      id = '${_slug(name)}_$n';
    }
    return id;
  }

  /// Who holds [address]'s origin besides the site at [origin]: the name of
  /// another site, or the host of recipes of no site there; null when free.
  /// A site moved there would mix its recipes with theirs.
  String? holderOf(Uri address, {required String origin}) {
    if (address.origin == origin) return null;
    final site = sites().where((s) => s.origin == address.origin).firstOrNull;
    if (site != null) return site.name;
    return list().any((r) => r.recipe.start.origin == address.origin) ? address.host : null;
  }

  void renameSite(String id, String name) {
    if (name.trim().isEmpty) return;
    _saveSites([for (final s in sites()) s.id == id ? ChatSite(id: s.id, name: name.trim(), address: s.address) : s]);
  }

  /// The recipes of the site at [origin] as they would be at [address]
  /// (their start page and sites follow it): file → text, or why not.
  (Map<File, String>?, SiteMoveProblem?) _moved(String origin, Uri address) {
    if (!webRecipeAddressOk(address)) return (null, const SiteMoveProblem.address());
    final holder = holderOf(address, origin: origin);
    if (holder != null) return (null, SiteMoveProblem.taken(holder));
    final out = <File, String>{};
    for (final r in list()) {
      if (r.recipe.start.origin != origin) continue;
      final json = (jsonDecode(r.file.readAsStringSync()) as Map).cast<String, Object?>();
      json['start'] = address.toString();
      json['domains'] = [siteDomainOf(address)];
      final text = const JsonEncoder.withIndent('  ').convert(json);
      try {
        WebRecipe.fromJson(json);
      } on FormatException catch (e) {
        return (null, SiteMoveProblem.recipe('${r.name}: ${e.message}'));
      }
      out[r.file] = text;
    }
    return (out, null);
  }

  /// Why the site at [origin] cannot move to [address], or null when it can:
  /// checked before anything is written.
  SiteMoveProblem? moveProblem(String origin, Uri address) => _moved(origin, address).$2;

  /// [id] at [address]: its recipes move with it (their start page and
  /// sites follow the new address). Every one is checked first: nothing
  /// changes, and false comes back, when one would not be a recipe there or
  /// the origin is held by others ([moveProblem]).
  bool moveSite(String id, Uri address) {
    final all = sites();
    final site = all.where((s) => s.id == id).firstOrNull;
    if (site == null) return false;
    final (files, problem) = _moved(site.origin, address);
    if (files == null || problem != null) return false;
    for (final MapEntry(key: file, value: text) in files.entries) {
      file.writeAsStringSync(text);
    }
    _saveSites([for (final s in all) s.id == id ? ChatSite(id: s.id, name: s.name, address: address) : s]);
    return true;
  }

  /// [id] gone, with its recipes when [recipes].
  void deleteSite(String id, {bool recipes = false}) {
    final all = sites();
    final site = all.where((s) => s.id == id).firstOrNull;
    if (site == null) return;
    if (recipes) {
      for (final r in list()) {
        if (r.recipe.start.origin == site.origin) r.file.deleteSync();
      }
    }
    _saveSites([
      for (final s in all)
        if (s.id != id) s,
    ]);
  }

  /// The sites of another library ([text]: its [librarySitesName]): those of
  /// an origin this one has none of come in, matched by origin only (an id
  /// is made from a name, and two devices may name two sites alike): one
  /// whose id is taken here, or earlier in [text], gets an id of its own.
  void mergeSites(String text) {
    try {
      final json = jsonDecode(text);
      final all = [...sites()];
      var added = false;
      for (final e in json is List ? json : const []) {
        final s = ChatSite.fromJson(e);
        if (s == null || all.any((x) => x.origin == s.origin)) continue;
        final id = all.any((x) => x.id == s.id) ? _freeId(s.name, all) : s.id;
        all.add(ChatSite(id: id, name: s.name, address: s.address));
        added = true;
      }
      if (added) _saveSites(all);
    } on FormatException {
      // Not a list of sites: nothing.
    }
  }

  /// The library's recipes of an import ([recipes]: file name → text; those
  /// of a library are `my_…`): each one this library does not hold yet, by
  /// its id and text, goes in (another recipe of a taken id under an id of
  /// its own). Returns each file name of the import → the entry that holds
  /// its recipe here (added, or the same one found): the editor's and the
  /// screen's choice of it are tied to that entry ([adoptRecipeFiles]'s
  /// `imported`), never added twice.
  Map<String, LibraryRecipe> addAllFrom(Map<String, String> recipes) {
    final out = <String, LibraryRecipe>{};
    for (final MapEntry(key: name, value: text) in recipes.entries) {
      if (!name.startsWith('my_') || !name.endsWith(webRecipeExtension)) continue;
      final id = name.substring(0, name.length - webRecipeExtension.length);
      final same = byId(id);
      if (same != null && sameRecipeText(same.file.readAsStringSync(), text)) {
        out[name] = same;
        continue;
      }
      final equal = list().where((r) => sameRecipeText(r.file.readAsStringSync(), text)).firstOrNull;
      if (equal != null) {
        out[name] = equal;
        continue;
      }
      if (!RecipeCheck.of(text).ok) continue;
      if (same == null && RegExp(r'^my_[a-z0-9_]{1,60}$').hasMatch(id)) {
        dir.createSync(recursive: true);
        final file = File(p.join(dir.path, name))..writeAsStringSync(text);
        out[name] = LibraryRecipe(id: id, file: file, recipe: WebRecipe.parse(text));
      } else {
        out[name] = add(text);
      }
    }
    return out;
  }

  static String _slug(String name) {
    final s = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9а-яё]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    final ascii = s.replaceAll(RegExp(r'[^a-z0-9_]'), '');
    // "my_": never the id of a recipe of the program (a copy of the file in
    // the recipes folder, after an import, would replace that one).
    return 'my_${ascii.isEmpty ? 'recipe' : (ascii.length > 40 ? ascii.substring(0, 40) : ascii)}';
  }
}

/// The domain a site's recipe works on (its host without "www.").
String siteDomainOf(Uri address) => address.host.startsWith('www.') ? address.host.substring(4) : address.host;

/// The step that attaches the pictures, as "Accepts pictures" adds it to a
/// recipe that has none: a file field, else paste, else drop on the field.
const defaultAttachStep = <String, Object?>{
  'do': 'attach',
  'into': ['auto:file'],
  'via': ['input', 'paste', 'drop'],
  'target': ['auto:input'],
  'ms': 4000,
  'timeoutS': 60,
};

/// [json] (a recipe) taking pictures ([on]) or not: `images`, and an attach
/// step put before the typing when it has none. Returns whether a step was
/// added.
bool setRecipeImages(Map<String, Object?> json, bool on) {
  json['images'] = on;
  if (!on) return false;
  // Steps that are not a list are left for the check to tell.
  final given = json['steps'];
  if (given is! List?) return false;
  final steps = [...?given];
  if (steps.any((s) => s is Map && s['do'] == 'attach')) return false;
  final type = steps.indexWhere((s) => s is Map && s['do'] == 'type');
  steps.insert(type < 0 ? 0 : type, {...defaultAttachStep});
  json['steps'] = steps;
  return true;
}

/// The recipe a chat site plugin's [values] choose, as far as it is known
/// at once: a library entry (by its id, else by its file), else one of the
/// program's; null for a file outside the library (read only when asked).
({String name, bool images})? chosenRecipe(RecipeLibrary library, Map<String, Object?> values) {
  final entry =
      library.byId('${values[libraryRecipeKey] ?? ''}'.trim()) ??
      library.byPath('${values[webRecipeFileSetting.key] ?? ''}'.trim());
  if (entry != null) return (name: entry.name, images: entry.images);
  if ('${values[webRecipeFileSetting.key] ?? ''}'.trim().isNotEmpty) return null;
  final builtIn = builtInWebRecipes['${values[webRecipeSetting.key] ?? webRecipeSetting.defaultValue}'];
  return builtIn == null ? null : (name: builtIn.name, images: builtIn.images);
}

/// The simple recipe of a site added by its address: the agent finds the
/// field, the button and the answer by itself.
Map<String, Object?> starterRecipe(String name, Uri start) {
  final host = start.host.startsWith('www.') ? start.host.substring(4) : start.host;
  return {
    'format': webRecipeFormat,
    'version': 1,
    'id': 'my_${host.replaceAll(RegExp(r'[^a-z0-9]+'), '_')}',
    'name': name,
    'description': 'Made by "Add a site": the agent finds the field, the button and the answer by itself.',
    'start': start.toString(),
    'domains': [host],
    'images': false,
    'steps': [
      {
        'do': 'waitFor',
        'for': ['auto:input'],
        'timeoutS': 40,
      },
      {
        'do': 'type',
        'into': ['auto:input'],
      },
      {
        'do': 'send',
        'click': ['auto:send'],
        'press': 'Enter',
        'timeoutS': 30,
      },
      {
        'do': 'wait',
        'busy': ['aria:Stop', 'aria:Остановить'],
        'stableMs': 2500,
        'minMs': 1500,
        'timeoutS': 180,
      },
      {
        'do': 'read',
        'from': ['auto:answer'],
      },
    ],
  };
}

/// Whether [a] and [b] are the same recipe (the same JSON, its layout
/// aside: a copy saved here is indented anew).
bool sameRecipeText(String a, String b) {
  if (a == b) return true;
  try {
    return jsonEncode(jsonDecode(a)) == jsonEncode(jsonDecode(b));
  } on FormatException {
    return false;
  }
}

/// What [adoptRecipeFiles] found of one chosen recipe.
class AdoptedRecipe {
  const AdoptedRecipe(this.where, this.path, {this.missing = false, this.adopted = false});

  /// "plugins.web_chat", "screen ocr", "screen translator".
  final String where;
  final String path;
  final bool missing;
  final bool adopted;
}

/// The values of a chat site's settings with its recipe in the library: a
/// file outside it copied in (once per path), a path gone found again by its
/// entry; null when nothing changes. [copied]: path → entry, shared by the
/// calls of one pass.
Map<String, Object?>? adoptRecipeValues(
  Map<String, Object?> values,
  RecipeLibrary library, {
  Map<String, LibraryRecipe>? copied,
  void Function(String path)? missing,
}) {
  final path = '${values[webRecipeFileSetting.key] ?? ''}'.trim();
  final id = '${values[libraryRecipeKey] ?? ''}'.trim();
  if (path.isEmpty && id.isEmpty) return null;
  final inside = library.byPath(path);
  if (inside != null) {
    return id == inside.id ? null : {...values, libraryRecipeKey: inside.id};
  }
  final byId = library.byId(id);
  final file = File(path);
  if (path.isEmpty) return null;
  if (!file.existsSync()) {
    // The data folder moved (an update, a copy): the entry by its id, when
    // the path was this library's own file of that entry (never a recipe of
    // another library that happens to have that id).
    final wasLibrary =
        p.basename(p.dirname(path)) == 'library' && p.basename(path) == '$id$webRecipeExtension' && id.isNotEmpty;
    if (byId != null && wasLibrary) return {...values, webRecipeFileSetting.key: byId.file.path};
    missing?.call(path);
    return null;
  }
  // A file outside (chosen before the library, or brought by an import):
  // the entry of the same id when it is this very recipe, else a copy.
  final String text;
  try {
    text = file.readAsStringSync();
  } on FileSystemException {
    return null;
  }
  final LibraryRecipe entry;
  if (copied?[path] case final known?) {
    entry = known;
  } else if (byId != null && sameRecipeText(byId.file.readAsStringSync(), text)) {
    entry = byId;
  } else {
    try {
      entry = library.add(text);
    } on Object {
      return null;
    }
    copied?[path] = entry;
  }
  return {...values, webRecipeFileSetting.key: entry.file.path, libraryRecipeKey: entry.id};
}

/// Every chat site's recipe of [s] (the editor's plugins, the screen's
/// reading and translator) in the library: see [adoptRecipeValues]. Whether
/// anything changed; [missing] gets the files that are gone.
///
/// [imported]: the recipe files an import wrote (their paths) → the library
/// entries [RecipeLibrary.addAllFrom] put them in: a choice of one of them
/// goes to that entry.
bool adoptRecipeFiles(
  AppSettings s,
  RecipeLibrary library, {
  void Function(String path)? missing,
  Map<String, LibraryRecipe> imported = const {},
}) {
  final copied = <String, LibraryRecipe>{...imported};
  var changed = false;
  for (final id in [webChatTranslatorId, webChatOcrId]) {
    final values = s.plugins[id];
    if (values == null) continue;
    final next = adoptRecipeValues(values, library, copied: copied, missing: missing);
    if (next != null) {
      s.plugins[id] = next;
      changed = true;
    }
  }
  final tool = s.screenTool;
  final ocr = tool.ocr;
  if (ocr != null) {
    final values = ocr.values[webChatOcrId];
    final next = values == null ? null : adoptRecipeValues(values, library, copied: copied, missing: missing);
    if (next != null) {
      s.screenTool = tool.copyWith(ocr: ocr.copyWith(values: {...ocr.values, webChatOcrId: next}));
      changed = true;
    }
  }
  final translator = s.screenTool.translatorValues[webChatTranslatorId];
  if (translator != null) {
    final next = adoptRecipeValues(translator, library, copied: copied, missing: missing);
    if (next != null) {
      s.screenTool = s.screenTool.copyWith(
        translatorValues: {...s.screenTool.translatorValues, webChatTranslatorId: next},
      );
      changed = true;
    }
  }
  // The translation profiles' chat sites as well (a file gone is told by
  // the choice in use, not again for a profile).
  var profiles = false;
  final adopted = [
    for (final p in s.translationProfiles)
      () {
        final t = p.translator == webChatTranslatorId
            ? adoptRecipeValues(p.translatorValues, library, copied: copied)
            : null;
        final o = p.ocr == webChatOcrId ? adoptRecipeValues(p.ocrValues, library, copied: copied) : null;
        if (t == null && o == null) return p;
        profiles = true;
        return p.withValues(translator: t, ocr: o);
      }(),
  ];
  if (profiles) {
    s.translationProfiles = adopted;
    changed = true;
  }
  return changed;
}
