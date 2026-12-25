import 'package:test/test.dart';
import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';
import 'package:syzygy_foundation_flutter/syzygy_foundation_flutter.dart';

class _TestObserver implements AppLifecycleObserver {
  final List<SyzygyAppLifecycleState> changes = [];
  @override
  void onLifecycleChange(SyzygyAppLifecycleState state) => changes.add(state);
}

void main() {
  group('AppLifecycleTracker', () {
    test('starts in active state', () {
      final tracker = AppLifecycleTracker();
      expect(tracker.currentState, SyzygyAppLifecycleState.active);
    });

    test('can be seeded with the real state', () {
      final tracker = AppLifecycleTracker(
        initialState: SyzygyAppLifecycleState.background,
      );
      final observer = _TestObserver();
      tracker
        ..addObserver(observer)
        ..transition(SyzygyAppLifecycleState.background);
      expect(tracker.currentState, SyzygyAppLifecycleState.background);
      expect(observer.changes, isEmpty);
      expect(tracker.lastTransitionAt, isNull);
    });

    test('notifies observers on transition', () {
      final tracker = AppLifecycleTracker();
      final observer = _TestObserver();
      tracker.addObserver(observer);
      tracker.transition(SyzygyAppLifecycleState.background);
      expect(observer.changes, [SyzygyAppLifecycleState.background]);
      expect(tracker.currentState, SyzygyAppLifecycleState.background);
    });

    test('does not notify on same-state transition', () {
      final tracker = AppLifecycleTracker();
      final observer = _TestObserver();
      tracker.addObserver(observer);
      tracker.transition(SyzygyAppLifecycleState.active); // same as initial
      expect(observer.changes, isEmpty);
    });

    test('removeObserver stops notifications', () {
      final tracker = AppLifecycleTracker();
      final observer = _TestObserver();
      tracker.addObserver(observer);
      tracker.removeObserver(observer);
      tracker.transition(SyzygyAppLifecycleState.inactive);
      expect(observer.changes, isEmpty);
    });

    test('supports terminated state', () {
      final tracker = AppLifecycleTracker();
      final observer = _TestObserver();
      tracker.addObserver(observer);
      tracker.transition(SyzygyAppLifecycleState.terminated);
      expect(tracker.currentState, SyzygyAppLifecycleState.terminated);
      expect(observer.changes, [SyzygyAppLifecycleState.terminated]);
    });

    test('lastTransitionAt is null before any transition', () {
      final tracker = AppLifecycleTracker();
      expect(tracker.lastTransitionAt, isNull);
    });

    test('lastTransitionAt is recorded on transition', () {
      final tracker = AppLifecycleTracker();
      final before = SyzygyTimestamp.now();
      tracker.transition(SyzygyAppLifecycleState.background);
      final after = SyzygyTimestamp.now();
      expect(tracker.lastTransitionAt, isNotNull);
      expect(
        tracker.lastTransitionAt!.millisecondsSinceEpoch,
        greaterThanOrEqualTo(before.millisecondsSinceEpoch),
      );
      expect(
        tracker.lastTransitionAt!.millisecondsSinceEpoch,
        lessThanOrEqualTo(after.millisecondsSinceEpoch),
      );
    });

    test('lastTransitionAt is not updated on same-state transition', () {
      final tracker = AppLifecycleTracker();
      tracker.transition(SyzygyAppLifecycleState.active); // same state — no-op
      expect(tracker.lastTransitionAt, isNull);
    });
  });
}
