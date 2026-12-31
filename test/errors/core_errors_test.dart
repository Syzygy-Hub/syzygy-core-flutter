import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';
import 'package:syzygy_foundation_flutter/syzygy_foundation_flutter.dart';
import 'package:test/test.dart';

class _A {}

void _expectError(void Function() run, String code, String message) {
  expect(
    run,
    throwsA(
      isA<StateError>()
          .having((e) => e.message, 'message', message)
          .having((e) => e.toString(), 'toString', 'Bad state: $message')
          .having((e) => (e as SyzygyError).code.rawValue, 'code', code)
          .having(
            (e) => (e as SyzygyError).severity,
            'severity',
            SyzygyErrorSeverity.error,
          )
          .having(
            (e) => (e as SyzygyError).isRetryable,
            'isRetryable',
            isFalse,
          ),
    ),
  );
}

void main() {
  const key = ConfigKey<Object?>('k', defaultValue: null);
  const intKey = ConfigKey<int>('k', defaultValue: 0);
  const anyFlag = FeatureFlag<Object?>(key: 'f', defaultValue: null);
  const intFlag = FeatureFlag<int>(key: 'f', defaultValue: 0);

  test('configuration type mismatch', () {
    final global = ConfigRegistry()..set<Object?>(key, 'x');
    _expectError(
      () => global.get<int>(intKey),
      'type_mismatch',
      'Config key "k" global value has type String but expected int.',
    );
    final env = ConfigRegistry()
      ..setForEnvironment<Object?>(key, 'x', SyzygyEnvironment.production);
    _expectError(
      () => env.get<int>(intKey),
      'type_mismatch',
      'Config key "k" environment value has type String but expected int.',
    );
  });

  test('feature flag type mismatch', () {
    final flags = InMemoryFeatureFlagProvider()
      ..setValue<Object?>(anyFlag, 'x');
    _expectError(
      () => flags.value<int>(intFlag),
      'type_mismatch',
      'Feature flag "f" value has type String but expected int.',
    );
    flags.setOverride<Object?>(anyFlag, 'y');
    _expectError(
      () => flags.value<int>(intFlag),
      'type_mismatch',
      'Feature flag "f" override has type String but expected int.',
    );
  });

  test('not registered', () {
    _expectError(
      () => SyzygyContainer().resolve<_A>(),
      'not_registered',
      'Type _A is not registered.',
    );
  });

  test('circular dependency', () {
    final container = SyzygyContainer()
      ..register<_A>(Lifetime.singleton, (c) => c.resolve<_A>());
    _expectError(
      container.resolve<_A>,
      'circular_dependency',
      'Circular dependency detected while resolving _A.',
    );
  });

  test('used after dispose', () {
    final container = SyzygyContainer()..dispose();
    _expectError(
      () => container.register<_A>(Lifetime.transient, (_) => _A()),
      'disposed',
      'Cannot register on a disposed SyzygyContainer.',
    );
    _expectError(
      container.resolve<_A>,
      'disposed',
      'Cannot resolve on a disposed SyzygyContainer.',
    );
    final bus = EventBus()..dispose();
    _expectError(
      () => bus.publish('x'),
      'disposed',
      'Cannot publish on a disposed EventBus.',
    );
    _expectError(
      () => bus.subscribe<String>((_) {}),
      'disposed',
      'Cannot subscribe on a disposed EventBus.',
    );
    final store = StateStore<int, int>(0, reducer: (s, a) => s + a)..dispose();
    _expectError(
      () => store.dispatch(1),
      'disposed',
      'Cannot dispatch on a disposed StateStore.',
    );
  });
}
