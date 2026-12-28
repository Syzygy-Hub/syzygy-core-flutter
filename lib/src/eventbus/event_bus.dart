import 'dart:async';

import 'package:syzygy_foundation_flutter/syzygy_foundation_flutter.dart';

import '../errors/core_state_error.dart';
import '../logging/logger.dart';

/// A cancellable handle for an event bus subscription.
///
/// Call [cancel] to stop receiving events.
class SubscriptionToken {
  final void Function() _onCancel;
  bool _cancelled = false;

  SubscriptionToken._(this._onCancel);

  /// Cancels the subscription. Subsequent events will not be delivered.
  void cancel() {
    if (!_cancelled) {
      _cancelled = true;
      _onCancel();
    }
  }

  /// Whether this subscription has been cancelled.
  bool get isCancelled => _cancelled;
}

/// A typed publish/subscribe event bus for decoupled communication.
///
/// Events are dispatched asynchronously in a microtask to all subscribers of
/// the matching type. Each subscriber is called in publish order, and nothing
/// is delivered to a subscription once it is cancelled. Asynchronous handlers
/// are not awaited before the next delivery.
///
/// ```dart
/// final bus = EventBus();
/// bus.subscribe<String>((e) => logger.info(e));
/// bus.publish('hello');
/// ```
class EventBus {
  final Map<Type, List<_Subscription>> _subscriptions = {};
  bool _disposed = false;

  /// Optional callback invoked when a handler throws or its future fails.
  ///
  /// Receives the [error] and the [event] that caused it.
  /// When null, errors are written to a [ConsoleLogDestination].
  final void Function(Object error, dynamic event)? onHandlerError;

  /// Creates an [EventBus].
  ///
  /// If [onHandlerError] is provided, it is called whenever a subscriber
  /// handler throws. When null, errors are written to a
  /// [ConsoleLogDestination].
  EventBus({this.onHandlerError});

  /// Publishes an [event] to all subscribers of type [E].
  ///
  /// Each handler is invoked in its own microtask, so a failing handler does
  /// not block the others. Errors are reported through [onHandlerError]; they
  /// do not propagate to the caller.
  ///
  /// Throws [StateError] synchronously if the bus has been disposed.
  void publish<E>(E event) {
    if (_disposed) {
      throw CoreStateError.disposed('Cannot publish on a disposed EventBus.');
    }
    final subs = _subscriptions[E];
    if (subs == null) return;
    // Iterate over a copy so handlers can cancel during iteration.
    for (final sub in List.of(subs)) {
      final handler = sub.handler as FutureOr<void> Function(E);
      scheduleMicrotask(() async {
        // Checked at delivery time: cancel() may follow publish().
        if (sub.token.isCancelled) return;
        try {
          await handler(event);
        } catch (e) {
          _report(e, event);
        }
      });
    }
  }

  void _report(Object error, Object? event) {
    final hook = onHandlerError;
    if (hook != null) {
      hook(error, event);
      return;
    }
    ConsoleLogDestination().write(
      'EventBus handler error',
      LogLevel.error,
      const {},
      timestamp: SyzygyTimestamp.now(),
      error: error,
    );
  }

  /// Subscribes [handler] to events of type [E].
  ///
  /// Returns a [SubscriptionToken] to cancel the subscription.
  SubscriptionToken subscribe<E>(FutureOr<void> Function(E) handler) {
    if (_disposed) {
      throw CoreStateError.disposed('Cannot subscribe on a disposed EventBus.');
    }
    final subs = _subscriptions.putIfAbsent(E, () => []);
    late final _Subscription sub;
    final token = SubscriptionToken._(() {
      subs.remove(sub);
    });
    sub = _Subscription(handler, token);
    subs.add(sub);
    return token;
  }

  /// Disposes the bus, cancelling all subscriptions.
  void dispose() {
    _disposed = true;
    for (final subs in _subscriptions.values) {
      for (final sub in List.of(subs)) {
        sub.token.cancel();
      }
    }
    _subscriptions.clear();
  }
}

class _Subscription {
  final Function handler;
  final SubscriptionToken token;
  _Subscription(this.handler, this.token);
}
