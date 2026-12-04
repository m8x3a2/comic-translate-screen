/// "Record what I do": a draft recipe from what the user did in the browser
/// window (the page agent's `record`, `assets/web_chat/agent.js`). New in
/// this project.
library;

import 'dart:convert';

import 'package:ct_core/ct_core.dart';

/// What the agent recorded: the start address and the actions, each in the
/// part "setup" (readying the chat, once) or "steps" (a question).
class WebRecording {
  const WebRecording({required this.start, required this.actions});

  factory WebRecording.fromJson(Map<String, Object?> json) => WebRecording(
    start: '${json['start'] ?? ''}',
    actions: [
      for (final a in (json['actions'] as List?) ?? const [])
        if (a is Map) a.cast<String, Object?>(),
    ],
  );

  final String start;
  final List<Map<String, Object?>> actions;

  bool get isEmpty => actions.isEmpty;

  /// Whether the user marked where the question starts.
  bool get marked => actions.any((a) => a['part'] == 'steps');

  Map<String, Object?> toJson() => {'start': start, 'actions': actions};
}

/// A draft recipe made from [rec], and what to look at in it.
({Map<String, Object?> recipe, List<String> notes}) draftRecipe(WebRecording rec) {
  final notes = <String>[];
  final start = Uri.tryParse(rec.start);
  final host = start?.host ?? '';
  final site = host.startsWith('www.') ? host.substring(4) : host;
  final id = site.isEmpty ? 'my_site' : site.replaceAll(RegExp('[^a-z0-9]+'), '_');
  // Unmarked: what came before the first typing readies the chat.
  final firstType = rec.actions.indexWhere((a) => a['do'] == 'type');
  bool inSetup(int i) => rec.marked ? rec.actions[i]['part'] != 'steps' : firstType >= 0 && i < firstType;
  final setup = <Map<String, Object?>>[];
  final steps = <Map<String, Object?>>[];
  for (final (i, a) in rec.actions.indexed) {
    final step = _stepOf(a);
    if (step == null) continue;
    if (inSetup(i)) {
      if (step['do'] != 'click') {
        notes.add(
          '"${step['do']}" in the setup was left out: the setup only clicks (the question is typed in "steps")',
        );
        continue;
      }
      setup.add(step);
    } else {
      steps.add(step);
    }
  }
  // The same click twice in a row (a double click, a slow page) once.
  void dedupe(List<Map<String, Object?>> l) {
    for (var i = l.length - 1; i > 0; i--) {
      if (jsonEncode(l[i]) == jsonEncode(l[i - 1])) l.removeAt(i);
    }
  }

  dedupe(setup);
  dedupe(steps);
  if (!steps.any((s) => s['do'] == 'type')) {
    notes.add('no typing was recorded: "type" into auto:input added');
    steps.insert(0, {
      'do': 'type',
      'into': ['auto:input'],
    });
  }
  if (!steps.any((s) => s['do'] == 'send')) {
    notes.add('no sending was recorded: "send" with auto:send added');
    steps.add({
      'do': 'send',
      'click': ['auto:send'],
    });
  }
  // The field first (a page that loads late), the answer last.
  final into = (steps.firstWhere((s) => s['do'] == 'type')['into']! as List).cast<String>();
  steps.insert(0, {'do': 'waitFor', 'for': into});
  steps.addAll([
    {
      'do': 'wait',
      'busy': ['aria:Stop', 'aria:Остановить'],
      'stableMs': 1500,
    },
    {
      'do': 'read',
      'from': ['auto:answer'],
    },
  ]);
  notes.add('the answer is found by auto:answer (the labelled lines); "wait" guesses the stop button by name');
  return (
    recipe: {
      'format': webRecipeFormat,
      'version': 1,
      'id': id,
      'name': site.isEmpty ? 'My site' : site,
      'start': rec.start,
      'domains': [if (site.isNotEmpty) site],
      if (setup.isNotEmpty) 'setup': setup,
      'steps': steps,
    },
    notes: notes,
  );
}

Map<String, Object?>? _stepOf(Map<String, Object?> a) {
  List<String> list(Object? v) => [for (final x in (v as List?) ?? const []) '$x'];
  return switch (a['do']) {
    'click' when list(a['click']).isNotEmpty => {'do': 'click', 'click': list(a['click'])},
    'type' => {
      'do': 'type',
      'into': list(a['into']).isEmpty ? ['auto:input'] : list(a['into']),
    },
    'send' when a['press'] != null => {'do': 'send', 'press': '${a['press']}'},
    'send' => {
      'do': 'send',
      'click': [...list(a['click']), 'auto:send'],
    },
    _ => null,
  };
}
