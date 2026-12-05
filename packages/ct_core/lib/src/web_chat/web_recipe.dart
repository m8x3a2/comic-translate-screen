/// A recipe of a chat site: how the page agent asks the site's chat AI and
/// reads its answer, step by step, without an API key (see
/// `docs/WEB_CHAT.ru.md`). Recipes are files the user can change, share and
/// fix with any chat AI when the site changes. New in this project.
///
/// ```json
/// {
///   "format": "cts-web-recipe", "version": 1,
///   "id": "google_ai_mode", "name": "Google: AI Mode",
///   "start": "https://www.google.com/search?udm=50",
///   "domains": ["google.com"],
///   "images": true,
///   "steps": [
///     {"do": "attach", "into": ["css:input[type=file]"], "via": ["input", "paste", "drop"]},
///     {"do": "type", "into": ["placeholder:Ask", "auto:input"]},
///     {"do": "send", "click": ["aria:Send"], "press": "Enter"},
///     {"do": "wait", "busy": ["aria:Stop"], "stableMs": 2500, "timeoutS": 180},
///     {"do": "read", "from": ["auto:answer"]}
///   ],
///   "problems": {"check": ["url:/sorry/", "text:unusual traffic"]}
/// }
/// ```
///
/// A locator is `kind:value`: `css:` (also with no kind), `aria:` (the
/// accessible name contains), `placeholder:`, `text:` (the visible text
/// contains), `role:`, `url:` (a regular expression over the address, for
/// problems only) and `auto:input`, `auto:send`, `auto:answer` (the agent
/// guesses). A list of locators is tried in order: the first that finds a
/// visible element wins, so a recipe can keep a fallback for the day the
/// site renames something.
library;

import 'dart:convert';

/// How recipes are written, for a chat AI that fixes one (the settings'
/// "copy the package for an AI").
const webRecipeGuide = '''How a recipe is written:
- "format": "cts-web-recipe", "version": 1, "id" (a-z 0-9 _ - .), "name", "start" (https:// page of the chat),
  "domains" (sites the agent may act on; a domain covers its subdomains), "images": true when it sends pictures,
  "recipients" (optional: more exact addresses like https://chat.example.com the message may be typed and sent on;
  the start page's address always is one; the user is asked about each).
- "setup" (optional): steps done once on a page the program opened anew, before "steps" (open, waitFor, click,
  pause only): what readies the chat, such as a click on its mode. Skipped in a chat kept open.
- "steps", done in order for each question; each is an object with "do":
  waitFor {for}; click {click}; attach {into, via: ["input","paste","drop"], target, button, ready, ms};
  type {into}; send {click | press: "Enter" | submit: true}; wait {busy, stableMs, minMs, timeoutS};
  read {from}; pause {ms}; open {url}. Any step may have "timeoutS". A send step clicks only a control that
  belongs with the chat's field (its form or its block; never a link, nothing in navigation, menus, header,
  footer, a side panel or another section of the page); when none does, its "press" or "submit" is used.
- A locator is "kind:value": css:SELECTOR (also bare), aria:NAME (accessible name contains), placeholder:TEXT,
  text:TEXT, role:ROLE, auto:input | auto:send | auto:answer | auto:file (guessed by the agent), url:REGEX
  (problems only). A list of locators is tried in order; the first that finds a visible element wins.
- "problems": {"check": [...], "consent": [...], "login": [...], "limit": [...], "error": [...]}: locators that
  show the site wants something of the user (a robot check, cookies, a sign-in, a used-up limit).
- The answer is read from the newest element after the user's message; auto:answer finds the one with the
  labelled lines ([01-003] ...) the program asked for.
- "session" (optional): where the site keeps its sign-in, for "Transfer the sign-in" (a user signed in in
  their own browser pastes it): {"localStorage": ["key", ...], "cookies": ["name", ...], "help": "where to
  find it, for the user", "signedIn": [locators found only for a signed-in user, e.g. the chat's field]}.''';

/// The `format` of a recipe file.
const webRecipeFormat = 'cts-web-recipe';

/// The extension of a recipe file.
const webRecipeExtension = '.ctsrecipe.json';

/// What the agent does in a step.
enum WebStepKind {
  /// Opens a page (the recipe's start when no `url`).
  open,

  /// Waits until a locator finds an element (a page part that loads late).
  waitFor,

  /// Clicks an element.
  click,

  /// Puts the pictures into the chat (a file field, a paste or a drop).
  attach,

  /// Writes the prompt into the chat's field.
  type,

  /// Sends: clicks the send button, or presses a key in the field.
  send,

  /// Waits for the whole answer: nothing busy, the text no longer changing.
  wait,

  /// Takes the text of the answer.
  read,

  /// Waits a fixed time (a page that needs a moment).
  pause,
}

/// Kinds of trouble the agent watches for on every step.
enum WebProblemKind {
  /// The site wants the user to sign in.
  login,

  /// A check that the user is not a robot (a captcha, "unusual traffic").
  check,

  /// A consent page (cookies) the user answers once.
  consent,

  /// The free limit is used up for now.
  limit,

  /// The site reports an error of its own.
  error,
}

/// Sites on this computer may be plain http:// (a local chat, the tests).
const _loopback = {'127.0.0.1', 'localhost'};

/// Joins the addresses in the permission to send ([WebRecipe.recipientLabel]).
const webRecipientSeparator = ', ';

/// Whether [url] can be a recipe's start page, as [WebRecipe.fromJson]
/// takes it: https:// on a named site (its name has a dot), or http:// or
/// https:// on this computer.
bool webRecipeAddressOk(Uri url) {
  final host = url.host.toLowerCase();
  final local = _loopback.contains(host);
  if (url.scheme != 'https' && !(url.scheme == 'http' && local)) return false;
  return local || RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)+$').hasMatch(host);
}

/// The exact address of [url] as the permission names it: scheme, host and
/// port when not the usual one (`https://www.google.com`,
/// `http://127.0.0.1:8080`).
String webOrigin(Uri url) => url.origin.toLowerCase();

/// One of "recipients": an https:// address (http:// on this computer)
/// without a path, as [webOrigin] writes it.
String _recipient(String text) {
  final url = Uri.tryParse(text.trim());
  final local = url != null && url.scheme == 'http' && _loopback.contains(url.host);
  if (url == null ||
      (url.scheme != 'https' && !local) ||
      url.host.isEmpty ||
      (url.path.isNotEmpty && url.path != '/') ||
      url.hasQuery ||
      url.hasFragment ||
      url.userInfo.isNotEmpty) {
    throw FormatException('"recipients": "$text" is not an address like https://chat.example.com');
  }
  return webOrigin(url);
}

/// The usual second-level names under country domains (`co.uk`).
const _publicSecondLevel = {'co', 'com', 'org', 'net', 'gov', 'edu', 'ac', 'or', 'ne', 'go', 'gob', 'nic', 'mil'};

final _locatorKinds = {'css', 'aria', 'placeholder', 'text', 'role', 'url', 'auto'};
const _autoLocators = {'input', 'send', 'answer', 'file'};

/// Throws [FormatException] when [locator] is not `kind:value` of a known
/// kind (a bare selector counts as `css:`).
void checkWebLocator(String locator, {bool problem = false}) {
  final value = locator.trim();
  if (value.isEmpty) throw const FormatException('an empty locator');
  final m = RegExp(r'^([a-z]+):(.*)$', dotAll: true).firstMatch(value);
  if (m == null || !_locatorKinds.contains(m[1])) return; // A CSS selector.
  final kind = m[1]!, rest = m[2]!.trim();
  if (rest.isEmpty) throw FormatException('"$locator": nothing after "$kind:"');
  if (kind == 'auto' && !_autoLocators.contains(rest)) {
    throw FormatException('"$locator": auto: takes ${_autoLocators.join(', ')}');
  }
  if (kind == 'url') {
    if (!problem) throw FormatException('"$locator": url: is for problems only');
    try {
      RegExp(rest);
    } on FormatException catch (e) {
      throw FormatException('"$locator": ${e.message}');
    }
  }
}

/// One step of a recipe: [kind] and its options as in the file.
class WebStep {
  const WebStep(this.kind, this.options);

  final WebStepKind kind;

  /// Everything of the step as written (`do` included), for the agent.
  final Map<String, Object?> options;

  /// The locators under [key] (one string or a list).
  List<String> locators(String key) => switch (options[key]) {
    final String s => [s],
    final List<Object?> l => [for (final s in l) '$s'],
    _ => const [],
  };

  static WebStep fromJson(Object? json, int index) {
    if (json is! Map) throw FormatException('step ${index + 1} is not an object');
    final map = json.cast<String, Object?>();
    final name = map['do'];
    final kind = WebStepKind.values.where((k) => k.name == name).firstOrNull;
    if (kind == null) {
      throw FormatException(
        'step ${index + 1}: "do" must be one of ${WebStepKind.values.map((k) => k.name).join(', ')}',
      );
    }
    final step = WebStep(kind, map);
    for (final key in const ['into', 'click', 'busy', 'from', 'for', 'ready', 'button']) {
      final value = map[key];
      if (value != null && value is! String && value is! List) {
        throw FormatException('step ${index + 1}: "$key" is a locator or a list of locators');
      }
      for (final l in step.locators(key)) {
        try {
          checkWebLocator(l);
        } on FormatException catch (e) {
          throw FormatException('step ${index + 1}: ${e.message}');
        }
      }
    }
    switch (kind) {
      case WebStepKind.click || WebStepKind.waitFor:
        final key = kind == WebStepKind.click ? 'click' : 'for';
        if (step.locators(key).isEmpty) throw FormatException('step ${index + 1}: "$key" is needed');
      case WebStepKind.send:
        if (step.locators('click').isEmpty && map['press'] == null && map['submit'] != true) {
          throw FormatException('step ${index + 1}: send needs "click", "press" or "submit"');
        }
      case WebStepKind.pause:
        if (map['ms'] is! num) throw FormatException('step ${index + 1}: pause needs "ms"');
      default:
        break;
    }
    for (final key in const ['timeoutS', 'stableMs', 'ms', 'minMs']) {
      final v = map[key];
      if (v != null && (v is! num || v < 0)) throw FormatException('step ${index + 1}: "$key" is a number ≥ 0');
    }
    return step;
  }
}

/// Where a site keeps its sign-in (a recipe's `session`): the keys of its
/// local storage and the names of its cookies, and a word for the user on
/// where to find them in their own browser.
class WebSessionKeys {
  const WebSessionKeys({
    this.localStorage = const [],
    this.cookies = const [],
    this.help = '',
    this.signedIn = const [],
  });

  factory WebSessionKeys.fromJson(Map<String, Object?> json) {
    List<String> names(String key) => switch (json[key]) {
      null => const [],
      final List<Object?> l when l.every((x) => x is String && x.trim().isNotEmpty) => [
        for (final x in l) (x as String).trim(),
      ],
      _ => throw FormatException('"session.$key" is a list of names'),
    };
    final help = json['help'];
    if (help != null && help is! String) throw const FormatException('"session.help" is a text');
    final keys = WebSessionKeys(
      localStorage: names('localStorage'),
      cookies: names('cookies'),
      help: help as String? ?? '',
      signedIn: names('signedIn'),
    );
    if (keys.localStorage.isEmpty && keys.cookies.isEmpty && keys.signedIn.isEmpty) {
      throw const FormatException('"session" names its "localStorage" keys or "cookies"');
    }
    return keys;
  }

  final List<String> localStorage;
  final List<String> cookies;
  final String help;

  /// Locators found only on the site's page of a signed-in user (the chat's
  /// field of a site that sends others to its sign-in page): a sign-in put
  /// back is told "restored" only when one of them is there.
  final List<String> signedIn;
}

/// A recipe file read and checked.
class WebRecipe {
  WebRecipe({
    required this.id,
    required this.name,
    required this.start,
    required this.domains,
    required this.steps,
    this.setup = const [],
    List<String>? recipients,
    this.description = '',
    this.images = false,
    this.problems = const {},
    this.maxPromptChars = 0,
    this.session,
    Map<String, Object?>? json,
  }) : json = json ?? const {},
       recipients = {webOrigin(start), ...?recipients}.toList();

  /// Stable id (`google_ai_mode`): the setting stores it.
  final String id;
  final String name;
  final String description;

  /// The page the chat lives on.
  final Uri start;

  /// The sites the recipe may act on (a domain covers its subdomains). The
  /// agent stops on any other page: the recipe's code never runs there.
  final List<String> domains;

  /// The chat takes pictures (the recipe has an `attach` step).
  final bool images;

  /// Longest prompt the site takes in one message (0: no limit known).
  final int maxPromptChars;
  final List<WebStep> steps;

  /// Done once before [steps] on a page the program opened anew (not in a
  /// chat kept open, "Continue in the open chat"): what readies the chat,
  /// such as a click on its mode. Only [setupKinds]: nothing of the user's
  /// goes out in them.
  final List<WebStep> setup;

  /// The steps [setup] may have.
  static const setupKinds = {WebStepKind.open, WebStepKind.waitFor, WebStepKind.click, WebStepKind.pause};

  /// The steps of a question: [setup] first on a fresh page.
  List<WebStep> stepsFor({required bool fresh}) => fresh && setup.isNotEmpty ? [...setup, ...steps] : steps;

  /// [json] with the steps of [stepsFor] (what the page agent follows).
  Map<String, Object?> jsonFor({required bool fresh}) => fresh && setup.isNotEmpty
      ? {
          ...json,
          'steps': [...?(json['setup'] as List?), ...?(json['steps'] as List?)],
        }
      : json;
  final Map<WebProblemKind, List<String>> problems;

  /// Where the site keeps its sign-in, when the recipe says so.
  final WebSessionKeys? session;

  /// The file as read, handed to the page agent as it is.
  final Map<String, Object?> json;

  /// The exact addresses (scheme, host and port: `https://www.google.com`)
  /// the message and the pictures may be typed and sent on: the start page's
  /// one and those the recipe names in "recipients". The user is asked about
  /// these ([recipientLabel]); the program checks the page the browser shows
  /// against them before each typing, attaching and sending.
  final List<String> recipients;

  /// [recipients] as the permission to send names them and the dialog shows
  /// them (`https://www.google.com`; several joined by ", ").
  String get recipientLabel => recipients.join(webRecipientSeparator);

  /// The site's name for messages (`www.google.com`).
  String get host => start.host;

  /// Null when the recipe sends only to addresses the user allowed
  /// ([approved], exact origins): each of its [recipients] is one, and every
  /// domain it may act on is the host of a recipient or a domain above it
  /// (`google.com` for `www.google.com`). Otherwise why not, for the error.
  /// A recipe in the recipes folder may fix a site's recipe but not send
  /// elsewhere.
  String? sendsOnlyTo(List<String> approved) {
    final allowed = {for (final a in approved) a.toLowerCase()};
    for (final r in recipients) {
      if (!allowed.contains(r)) return 'it would send on $r, which was not allowed';
    }
    final hosts = [for (final r in recipients) Uri.parse(r).host];
    for (final d in domains) {
      if (!hosts.any((h) => h == d || h.endsWith('.$d'))) return 'it may act on $d, beyond ${hosts.join(', ')}';
    }
    return null;
  }

  /// Whether [url] is a page of the recipe's [domains].
  bool covers(Uri url) {
    final host = url.host.toLowerCase();
    return domains.any((d) {
      final domain = d.toLowerCase();
      return host == domain || host.endsWith('.$domain');
    });
  }

  static WebRecipe parse(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException catch (e) {
      throw FormatException('not JSON: ${e.message}');
    }
    return fromJson(json);
  }

  static WebRecipe fromJson(Object? json) {
    if (json is! Map) throw const FormatException('a recipe is a JSON object');
    final map = json.cast<String, Object?>();
    if (map['format'] != webRecipeFormat) throw const FormatException('"format" must be "$webRecipeFormat"');
    if (map['version'] != 1) throw const FormatException('"version" must be 1');
    String text(String key, {bool required = true}) {
      final v = map[key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
      if (required) throw FormatException('"$key" is needed');
      return '';
    }

    final id = text('id');
    if (!RegExp(r'^[a-z0-9_.-]{1,64}$').hasMatch(id)) {
      throw const FormatException('"id": small Latin letters, digits, "_", "-" and "." (up to 64)');
    }
    final start = Uri.tryParse(text('start'));
    final local = start != null && start.scheme == 'http' && _loopback.contains(start.host);
    if (start == null || (start.scheme != 'https' && !local) || start.host.isEmpty) {
      throw const FormatException('"start" must be an https:// address (or http:// on this computer)');
    }
    final domains = switch (map['domains']) {
      final List<Object?> l when l.isNotEmpty => [for (final d in l) '$d'.trim().toLowerCase()],
      null => [start.host.toLowerCase()],
      _ => throw const FormatException('"domains" is a list of site names'),
    };
    for (final d in domains) {
      if (!RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)+$').hasMatch(d) && !_loopback.contains(d)) {
        throw FormatException('"domains": "$d" is not a site name');
      }
      // "co.uk", "com.au": every site of a country, not one site.
      final labels = d.split('.');
      if (labels.length == 2 && _publicSecondLevel.contains(labels.first)) {
        throw FormatException('"domains": "$d" covers many sites; name the site itself');
      }
    }
    final steps = switch (map['steps']) {
      final List<Object?> l when l.isNotEmpty => [for (final (i, s) in l.indexed) WebStep.fromJson(s, i)],
      _ => throw const FormatException('"steps" is a list of steps'),
    };
    if (!steps.any((s) => s.kind == WebStepKind.read)) throw const FormatException('the steps need a "read"');
    if (!steps.any((s) => s.kind == WebStepKind.send)) throw const FormatException('the steps need a "send"');
    final setup = switch (map['setup']) {
      null => const <WebStep>[],
      final List<Object?> l => [for (final (i, s) in l.indexed) WebStep.fromJson(s, i)],
      _ => throw const FormatException('"setup" is a list of steps'),
    };
    for (final st in setup) {
      if (!setupKinds.contains(st.kind)) {
        throw FormatException(
          '"setup" readies the chat: ${setupKinds.map((k) => k.name).join(', ')} only, not "${st.kind.name}"',
        );
      }
    }
    final problems = <WebProblemKind, List<String>>{};
    switch (map['problems']) {
      case null:
        break;
      case final Map<Object?, Object?> m:
        for (final e in m.entries) {
          final kind = WebProblemKind.values.where((k) => k.name == e.key).firstOrNull;
          if (kind == null) {
            throw FormatException('"problems": "${e.key}" is not one of ${WebProblemKind.values.map((k) => k.name)}');
          }
          final list = switch (e.value) {
            final String s => [s],
            final List<Object?> l => [for (final s in l) '$s'],
            _ => throw FormatException('"problems.${e.key}" is a list of locators'),
          };
          for (final l in list) {
            try {
              checkWebLocator(l, problem: true);
            } on FormatException catch (x) {
              throw FormatException('"problems.${e.key}": ${x.message}');
            }
          }
          problems[kind] = list;
        }
      default:
        throw const FormatException('"problems" is an object');
    }
    final images = map['images'] == true;
    if (images && !steps.any((s) => s.kind == WebStepKind.attach)) {
      throw const FormatException('"images": true needs an "attach" step');
    }
    final maxChars = map['maxPromptChars'];
    if (maxChars != null && (maxChars is! int || maxChars < 0)) {
      throw const FormatException('"maxPromptChars" is a whole number ≥ 0');
    }
    return WebRecipe(
      id: id,
      name: text('name'),
      description: text('description', required: false),
      start: start,
      domains: domains,
      steps: steps,
      setup: setup,
      images: images,
      problems: problems,
      maxPromptChars: maxChars as int? ?? 0,
      recipients: switch (map['recipients']) {
        null => null,
        final List<Object?> l => [for (final r in l) _recipient('$r')],
        _ => throw const FormatException('"recipients" is a list of addresses'),
      },
      session: switch (map['session']) {
        null => null,
        final Map<Object?, Object?> m => WebSessionKeys.fromJson(m.cast<String, Object?>()),
        _ => throw const FormatException('"session" is an object'),
      },
      json: map,
    );
  }
}
