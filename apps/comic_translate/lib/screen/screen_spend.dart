/// What the Screen Translator spent since it was turned on (the owner,
/// 2026-12-08: the spend of the session near the ball's menu and in its
/// settings, and a warning when a model spends tokens on thinking): added up
/// from the `service_usage` events its worker tells (pipeline_worker.dart).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/app_state.dart';
import 'screen_mode.dart';

/// Requests, tokens and cost of the screen's readings since [since].
class ScreenSpend {
  const ScreenSpend({
    this.since,
    this.requests = 0,
    this.tokens = 0,
    this.thinking = 0,
    this.cost,
    this.estimated = false,
  });

  /// When the Screen Translator was turned on; null: not since this start.
  final DateTime? since;
  final int requests;

  /// Sent and received together.
  final int tokens;

  /// Of the tokens received, those the model spent thinking.
  final int thinking;

  /// What the services charged (US dollars on OpenRouter), when they say.
  final double? cost;

  /// Some counts are guessed from the text's length.
  final bool estimated;

  bool get isEmpty => requests == 0;

  /// [data] of a `service_usage` event added.
  ScreenSpend add(Map<String, Object?> data) {
    int count(String key) => (data[key] as num?)?.toInt() ?? 0;
    final more = (data['cost'] as num?)?.toDouble();
    return ScreenSpend(
      since: since,
      requests: requests + (count('requests') == 0 ? 1 : count('requests')),
      tokens: tokens + count('in') + count('out'),
      thinking: thinking + count('thinking'),
      cost: more == null ? cost : (cost ?? 0) + more,
      estimated: estimated || data['estimated'] == true,
    );
  }
}

/// The screen's spend of this session: started anew each time the Screen
/// Translator is turned on.
class ScreenSpendNotifier extends Notifier<ScreenSpend> {
  @override
  ScreenSpend build() {
    final live = ref.read(servicesProvider).live;
    var seen = live.events.lastOrNull;
    final sub = live.changes.listen((_) {
      final events = live.events;
      final from = seen == null ? 0 : events.lastIndexWhere((e) => identical(e, seen)) + 1;
      seen = events.lastOrNull;
      var next = state;
      for (final e in events.skip(from)) {
        if (e.event == 'service_usage' && e.data['worker'] == 'screen') next = next.add(e.data);
      }
      if (!identical(next, state)) state = next;
    });
    ref.onDispose(sub.cancel);
    ref.listen<bool>(screenModeProvider, (before, on) {
      if (on && before != true) state = ScreenSpend(since: DateTime.now());
    });
    return ScreenSpend(since: ref.read(screenModeProvider) ? DateTime.now() : null);
  }
}

final screenSpendProvider = NotifierProvider<ScreenSpendNotifier, ScreenSpend>(ScreenSpendNotifier.new);
