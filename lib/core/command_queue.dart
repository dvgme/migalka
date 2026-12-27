import 'dart:async';
import 'dart:collection';

typedef _Job = ({Future<void> Function() run, bool replaceable});

/// A strip receives one packet at a time, with its own limit on write frequency.
class CommandQueue {
  CommandQueue(this.onError);

  final void Function(Object) onError;
  final _pending = Queue<_Job>();
  final _clock = Stopwatch()..start();
  Completer<void>? _draining;
  Duration? _lastAttempt;
  int hz = 20;

  Future<void> get idle => _draining?.future ?? Future<void>.value();

  void add(Future<void> Function() run, {required bool replaceable}) {
    // Each render carries all the current settings. Only an unstarted frame
    // behind the last explicit action can be replaced by a newer snapshot.
    if (_pending.lastOrNull?.replaceable == true) _pending.removeLast();
    _pending.addLast((run: run, replaceable: replaceable));
    if (_draining == null) {
      final done = _draining = Completer<void>();
      unawaited(_drain(done));
    }
  }

  void clear() => _pending.clear();

  Future<void> _drain(Completer<void> done) async {
    try {
      while (_pending.isNotEmpty) {
        try {
          await _pending.removeFirst().run();
        } catch (error) {
          onError(error);
        }
      }
    } finally {
      _draining = null;
      done.complete();
    }
  }

  Future<bool> write(
    Future<void> Function() send, {
    required bool Function() valid,
    required bool Function(Object) retryOn,
  }) async {
    for (var attempt = 0; valid(); attempt++) {
      final last = _lastAttempt;
      if (last != null) {
        final interval = Duration(milliseconds: (1000 / hz).ceil());
        final wait = last + interval - _clock.elapsed;
        if (wait > Duration.zero) {
          await Future<void>.delayed(
            Duration(milliseconds: (wait.inMicroseconds / 1000).ceil()),
          );
        }
        if (!valid()) return false;
      }
      _lastAttempt = _clock.elapsed;
      try {
        await send();
        return valid();
      } catch (error) {
        if (!valid()) return false;
        if (attempt >= 2 || !retryOn(error)) rethrow;
      }
    }
    return false;
  }
}
