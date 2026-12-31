import 'dart:async';

import 'package:syzygy_foundation_flutter/syzygy_foundation_flutter.dart'
    show SystemTimeProvider, TimeProvider;

/// How often an app-supplied clock is read while something is waiting on it.
const _clockPoll = Duration(milliseconds: 10);

/// Null for the system clock, which Dart [Timer]s already follow.
TimeProvider? _appClock(TimeProvider? timeProvider) =>
    timeProvider?.runtimeType == SystemTimeProvider ? null : timeProvider;

/// A cancellable handle for a scheduled operation.
abstract class CancellableTask {
  /// Cancels the scheduled operation.
  void cancel();

  /// Whether the task has been cancelled.
  bool get isCancelled;
}

/// Contract for scheduling delayed operations.
abstract class SchedulerProtocol {
  /// Schedules [action] to run after [delay].
  ///
  /// Returns a [CancellableTask] to cancel the pending action.
  CancellableTask schedule(Duration delay, void Function() action);
}

/// A [CancellableTask] backed by a Dart [Timer].
class _TimerTask implements CancellableTask {
  final void Function() _action;
  final TimeProvider? _timeProvider;
  Timer? _timer;
  bool _cancelled = false;

  _TimerTask(Duration delay, this._action, this._timeProvider) {
    final time = _timeProvider;
    if (time == null) {
      _timer = Timer(delay, _run);
    } else {
      _waitUntil(time.now().millisecondsSinceEpoch, delay, delay, time);
    }
  }

  // A timer only says when to look: the action runs once [time] has moved on
  // by [delay] since [start]. The clock is read every [_clockPoll], or sooner
  // when less than that remains, so a clock moved forward is seen at once.
  void _waitUntil(int start, Duration delay, Duration left, TimeProvider time) {
    _timer = Timer(left < _clockPoll ? left : _clockPoll, () {
      final elapsed = Duration(
        milliseconds: time.now().millisecondsSinceEpoch - start,
      );
      if (elapsed >= delay) {
        _run();
      } else if (!_cancelled) {
        _waitUntil(start, delay, delay - elapsed, time);
      }
    });
  }

  void _run() {
    if (!_cancelled) {
      _action();
    }
  }

  @override
  void cancel() {
    _cancelled = true;
    _timer?.cancel();
  }

  @override
  bool get isCancelled => _cancelled;
}

/// Default scheduler implementation using Dart [Timer]s.
class DefaultScheduler implements SchedulerProtocol {
  final TimeProvider? _timeProvider;

  /// Creates a scheduler on the system clock. With a [timeProvider] of your
  /// own, an action runs once that clock has advanced by the delay, however
  /// little real time that took: it is read about every 10 ms.
  DefaultScheduler({TimeProvider? timeProvider})
      : _timeProvider = _appClock(timeProvider);

  @override
  CancellableTask schedule(Duration delay, void Function() action) {
    return _TimerTask(delay, action, _timeProvider);
  }
}

/// Debounces calls so only the last invocation within [delay] fires.
///
/// ```dart
/// final debouncer = Debouncer(Duration(milliseconds: 300));
/// debouncer.call(() => search(query));
/// ```
class Debouncer {
  final Duration _delay;
  final SchedulerProtocol _scheduler;
  CancellableTask? _pending;

  /// Creates a debouncer with the given [delay] and optional [scheduler].
  /// Without a [scheduler], timing is read from [timeProvider].
  Debouncer(
    Duration delay, {
    SchedulerProtocol? scheduler,
    TimeProvider? timeProvider,
  })  : _delay = delay,
        _scheduler = scheduler ?? DefaultScheduler(timeProvider: timeProvider);

  /// Schedules [action] to run after the delay, cancelling any pending call.
  void call(void Function() action) {
    _pending?.cancel();
    _pending = _scheduler.schedule(_delay, action);
  }

  /// Cancels any pending debounced action.
  void cancel() {
    _pending?.cancel();
    _pending = null;
  }
}

/// Throttles calls so at most one invocation fires per [interval].
///
/// The first call fires immediately; subsequent calls within the interval
/// are dropped, never queued, including calls made by the action itself. Once
/// the cooldown period elapses, the next call fires again.
///
/// With a `timeProvider` of your own and no `scheduler`, a call runs when the
/// interval has passed on that clock since the last run, or the clock has moved
/// back.
///
/// ```dart
/// final throttler = Throttler(Duration(milliseconds: 500));
/// throttler.call(() => saveScroll(position));
/// ```
class Throttler {
  final Duration _interval;
  final SchedulerProtocol _scheduler;

  /// Injectable clock function for deterministic testing. Defaults to
  /// [DateTime.now]. The scheduler governs actual delay timing; [clock] may
  /// be used by callers to inspect or record the current time in tests.
  final DateTime Function() clock;

  CancellableTask? _cooldown;
  bool _inCooldown = false;

  // Used instead of the scheduler when the app's own clock drives the cooldown.
  final bool _readsClock;
  DateTime? _lastRun;
  bool _running = false;

  /// Creates a throttler with the given [interval], optional [scheduler], and
  /// optional [clock] (defaults to [timeProvider], else [DateTime.now]).
  /// Without a [scheduler], timing is read from [timeProvider].
  Throttler(
    Duration interval, {
    SchedulerProtocol? scheduler,
    DateTime Function()? clock,
    TimeProvider? timeProvider,
  })  : _interval = interval,
        _scheduler = scheduler ?? DefaultScheduler(timeProvider: timeProvider),
        _readsClock = scheduler == null && _appClock(timeProvider) != null,
        clock = clock ??
            (timeProvider == null
                ? DateTime.now
                : () => timeProvider.now().toDateTime());

  /// Executes [action] if no cooldown is active, then starts the cooldown.
  void call(void Function() action) {
    if (_readsClock) return _callByClock(action);
    if (_inCooldown) return;
    _inCooldown = true;
    _cooldown = _scheduler.schedule(_interval, () {
      _inCooldown = false;
    });
    action();
  }

  void _callByClock(void Function() action) {
    if (_running) return;
    final now = clock();
    final last = _lastRun;
    if (last != null &&
        !now.isBefore(last) &&
        now.difference(last) < _interval) {
      return;
    }
    _lastRun = now;
    _running = true;
    try {
      action();
    } finally {
      _running = false;
    }
  }

  /// Cancels the cooldown, allowing the next call to fire immediately.
  void cancel() {
    _lastRun = null;
    _cooldown?.cancel();
    _cooldown = null;
    _inCooldown = false;
  }
}
