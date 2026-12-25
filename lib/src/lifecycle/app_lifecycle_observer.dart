import 'package:syzygy_foundation_flutter/syzygy_foundation_flutter.dart';

/// Application lifecycle state.
enum SyzygyAppLifecycleState {
  /// The app is visible and responding to user input.
  active,

  /// The app is visible but not receiving input (e.g. phone call overlay).
  inactive,

  /// The app is not visible (running in the background).
  background,

  /// The app is being terminated.
  terminated,
}

/// An observer that receives lifecycle change notifications.
abstract class AppLifecycleObserver {
  /// Called when the lifecycle transitions to [state].
  void onLifecycleChange(SyzygyAppLifecycleState state);
}

/// Tracks the application lifecycle state and notifies registered observers.
///
/// ```dart
/// final tracker = AppLifecycleTracker();
/// tracker.addObserver(myObserver);
/// tracker.transition(SyzygyAppLifecycleState.background);
/// ```
class AppLifecycleTracker {
  SyzygyAppLifecycleState _currentState;
  SyzygyTimestamp? _lastTransitionAt;
  final List<AppLifecycleObserver> _observers = [];

  /// Creates a tracker. Pass the app's real state as [initialState] when it
  /// can be read; otherwise the tracker starts as active.
  AppLifecycleTracker({
    SyzygyAppLifecycleState initialState = SyzygyAppLifecycleState.active,
  }) : _currentState = initialState;

  /// The current lifecycle state.
  SyzygyAppLifecycleState get currentState => _currentState;

  /// The [SyzygyTimestamp] recorded at the most recent successful [transition].
  ///
  /// Returns null if no transition has occurred yet (i.e. the tracker is still
  /// in its initial state).
  SyzygyTimestamp? get lastTransitionAt => _lastTransitionAt;

  /// Adds an [observer] to receive lifecycle notifications.
  void addObserver(AppLifecycleObserver observer) {
    _observers.add(observer);
  }

  /// Removes a previously added [observer].
  void removeObserver(AppLifecycleObserver observer) {
    _observers.remove(observer);
  }

  /// Transitions to [state] and notifies all observers.
  ///
  /// If the state is the same as the current state, observers are not notified
  /// and [lastTransitionAt] is not updated.
  void transition(SyzygyAppLifecycleState state) {
    if (_currentState == state) return;
    _currentState = state;
    _lastTransitionAt = SyzygyTimestamp.now();
    for (final observer in List.of(_observers)) {
      observer.onLifecycleChange(state);
    }
  }
}
