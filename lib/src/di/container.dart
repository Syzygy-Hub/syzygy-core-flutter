import '../errors/core_state_error.dart';

/// Lifetime scope for a registered dependency.
enum Lifetime {
  /// One instance, created on first resolution with the container that
  /// registered it.
  singleton,

  /// A new instance is created on every resolution.
  transient,

  /// One instance per container that resolves it: a parent and each of its
  /// children get their own.
  scoped,
}

/// A registration entry in the container.
class _Registration<T> {
  final Lifetime lifetime;
  final T Function(SyzygyContainer) factory;
  T? instance;
  bool hasInstance = false;

  _Registration(this.lifetime, this.factory);
}

/// Synchronous dependency injection container with lifetime management
/// and circular dependency detection.
///
/// Supports parent-child relationships for scoped lifetimes.
///
/// A factory may return a [Future] (register the `Future<Service>` type): a
/// singleton then hands every caller the same future, and a future that fails
/// is dropped so the next resolution tries again. Cycle detection covers the
/// synchronous part of a factory only, not code that runs after an `await`.
///
/// ```dart
/// final container = SyzygyContainer();
/// container.register<MyService>(Lifetime.singleton, (c) => MyServiceImpl());
/// final service = container.resolve<MyService>();
/// ```
class SyzygyContainer {
  /// Registrations whose factory is currently running. Factories are
  /// synchronous, so this is the resolution chain of the running isolate.
  static final Set<_Registration<Object?>> _chain = {};

  final SyzygyContainer? _parent;
  final Map<Type, _Registration<Object?>> _registrations = {};
  final Map<Type, (_Registration<Object?>, Object?)> _scopedInstances = {};
  bool _disposed = false;

  /// Creates a new container, optionally as a child of [parent].
  SyzygyContainer({SyzygyContainer? parent}) : _parent = parent;

  /// Registers a factory for type [T] with the given [lifetime].
  ///
  /// Registering a type again in the same container replaces the earlier
  /// registration and drops its cached instance.
  ///
  /// Throws [StateError] if the container has been disposed.
  void register<T>(Lifetime lifetime, T Function(SyzygyContainer) factory) {
    if (_disposed) {
      throw CoreStateError.disposed(
          'Cannot register on a disposed SyzygyContainer.');
    }
    _registrations[T] = _Registration<T>(lifetime, factory);
    _scopedInstances.remove(T);
  }

  /// Resolves an instance of type [T].
  ///
  /// Throws [StateError] if [T] is not registered or if a circular
  /// dependency is detected. Errors thrown by the factory are rethrown and
  /// nothing is cached.
  T resolve<T>() {
    if (_disposed) {
      throw CoreStateError.disposed(
          'Cannot resolve on a disposed SyzygyContainer.');
    }
    SyzygyContainer? owner = this;
    while (owner != null && !owner._registrations.containsKey(T)) {
      owner = owner._parent;
    }
    if (owner == null) {
      throw CoreStateError.notRegistered('Type $T is not registered.');
    }
    final registration = owner._registrations[T]!;

    switch (registration.lifetime) {
      case Lifetime.singleton:
        if (registration.hasInstance) return registration.instance as T;
        final instance = owner._create<T>(registration);
        registration
          ..instance = instance
          ..hasInstance = true;
        _evictOnFailure(instance, () {
          if (identical(registration.instance, instance)) {
            registration
              ..instance = null
              ..hasInstance = false;
          }
        });
        return instance;

      case Lifetime.transient:
        return _create<T>(registration);

      case Lifetime.scoped:
        final cached = _scopedInstances[T];
        if (cached != null && identical(cached.$1, registration)) {
          return cached.$2 as T;
        }
        final instance = _create<T>(registration);
        _scopedInstances[T] = (registration, instance);
        _evictOnFailure(instance, () {
          if (identical(_scopedInstances[T]?.$2, instance)) {
            _scopedInstances.remove(T);
          }
        });
        return instance;
    }
  }

  /// Runs the factory of [registration] against this container.
  T _create<T>(_Registration<Object?> registration) {
    if (!_chain.add(registration)) {
      throw CoreStateError.circularDependency(
        'Circular dependency detected while resolving $T.',
      );
    }
    try {
      return registration.factory(this) as T;
    } finally {
      _chain.remove(registration);
    }
  }

  static void _evictOnFailure(Object? instance, void Function() evict) {
    if (instance is Future<Object?>) {
      instance.then<void>((_) {}, onError: (Object _) => evict());
    }
  }

  /// Creates a child container that inherits registrations from this container.
  ///
  /// Scoped registrations resolved in the child will have their own instances.
  SyzygyContainer createChildContainer() {
    return SyzygyContainer(parent: this);
  }

  /// Removes this container's registrations and cached instances. The
  /// container stays usable; parent registrations are not affected.
  void resetRegistrations() {
    _registrations.clear();
    _scopedInstances.clear();
  }

  /// Disposes the container, clearing all registrations and caches.
  ///
  /// After disposal, [register] and [resolve] throw [StateError].
  void dispose() {
    _disposed = true;
    resetRegistrations();
  }
}
