/// The last events of the program's log, kept in memory for "Progress"
/// (`state/work_log.dart`): what goes on now, in plain words. The events of
/// the workers come here too (they are passed to the program's log).
library;

import 'dart:async';

import 'package:ct_core/ct_core.dart';

class LiveLog implements LogSink {
  LiveLog({this.keep = 600});

  /// How many events are kept.
  final int keep;

  final _events = <LogEvent>[];
  final _changes = StreamController<void>.broadcast();

  /// The kept events, oldest first.
  List<LogEvent> get events => List.unmodifiable(_events);

  /// Told after each event (later, never while the event is written).
  Stream<void> get changes => _changes.stream;

  @override
  void write(LogEvent event) {
    if (event.level.index < LogLevel.info.index) return;
    _events.add(event);
    if (_events.length > keep) _events.removeRange(0, _events.length - keep);
    if (!_changes.isClosed) _changes.add(null);
  }

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {
    // Not awaited: the done event reaches listeners when their zone runs.
    unawaited(_changes.close());
  }
}
