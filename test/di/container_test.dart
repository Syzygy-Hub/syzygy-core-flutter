import 'package:test/test.dart';
import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';

class _Holder {
  _Holder(this.container);
  final SyzygyContainer container;
}

void main() {
  group('SyzygyContainer', () {
    test('registers and resolves a transient dependency', () {
      final container = SyzygyContainer();
      var count = 0;
      container.register<String>(
        Lifetime.transient,
        (_) => 'instance_${++count}',
      );
      expect(container.resolve<String>(), 'instance_1');
      expect(container.resolve<String>(), 'instance_2');
    });

    test('singleton returns the same instance', () {
      final container = SyzygyContainer();
      container.register<List<int>>(Lifetime.singleton, (_) => <int>[]);
      final a = container.resolve<List<int>>();
      final b = container.resolve<List<int>>();
      expect(identical(a, b), isTrue);
    });

    test(
      'scoped returns same instance in child, different across children',
      () {
        final container = SyzygyContainer();
        container.register<List<int>>(Lifetime.scoped, (_) => <int>[]);
        final child1 = container.createChildContainer();
        final child2 = container.createChildContainer();
        expect(
          identical(child1.resolve<List<int>>(), child1.resolve<List<int>>()),
          isTrue,
        );
        expect(
          identical(child1.resolve<List<int>>(), child2.resolve<List<int>>()),
          isFalse,
        );
      },
    );

    test('throws on circular dependency', () {
      final container = SyzygyContainer();
      container.register<String>(Lifetime.transient, (c) {
        c.resolve<String>(); // circular
        return '';
      });
      expect(() => container.resolve<String>(), throwsStateError);
    });

    test('throws on unregistered type', () {
      final container = SyzygyContainer();
      expect(() => container.resolve<int>(), throwsStateError);
    });

    test('two child containers get independent scoped instances', () {
      final container = SyzygyContainer();
      container.register<List<String>>(Lifetime.scoped, (_) => <String>[]);
      final child1 = container.createChildContainer();
      final child2 = container.createChildContainer();
      final a = child1.resolve<List<String>>();
      final b = child2.resolve<List<String>>();
      expect(
        identical(a, b),
        isFalse,
        reason:
            'Sibling child containers must have independent scoped instances',
      );
    });

    test('scoped resolved through parent caches in parent scope', () {
      final container = SyzygyContainer();
      container.register<List<String>>(Lifetime.scoped, (_) => <String>[]);
      final a = container.resolve<List<String>>();
      final b = container.resolve<List<String>>();
      expect(
        identical(a, b),
        isTrue,
        reason:
            'Resolving scoped from the same container must return the cached instance',
      );
    });

    test('dispose prevents resolve and register', () {
      final container = SyzygyContainer();
      container.register<int>(Lifetime.transient, (_) => 42);
      container.dispose();
      expect(() => container.resolve<int>(), throwsStateError);
      expect(
        () => container.register<int>(Lifetime.transient, (_) => 1),
        throwsStateError,
      );
    });
  });

  group('SyzygyContainer lifetimes', () {
    test('singleton factory runs once for concurrent async resolves', () async {
      var calls = 0;
      final container = SyzygyContainer()
        ..register<Future<List<int>>>(Lifetime.singleton, (_) async {
          calls++;
          await Future<void>.delayed(Duration.zero);
          return <int>[];
        });
      final results = await Future.wait([
        container.resolve<Future<List<int>>>(),
        container.resolve<Future<List<int>>>(),
      ]);
      expect(calls, 1);
      expect(results[0], same(results[1]));
    });

    test('a failed async singleton is not cached', () async {
      var calls = 0;
      final container = SyzygyContainer()
        ..register<Future<int>>(Lifetime.singleton, (_) async {
          if (++calls == 1) throw StateError('first call fails');
          return calls;
        });
      await expectLater(container.resolve<Future<int>>(), throwsStateError);
      expect(await container.resolve<Future<int>>(), 2);
    });

    test('a factory Error leaves nothing behind', () {
      var calls = 0;
      final container = SyzygyContainer()
        ..register<int>(Lifetime.singleton, (_) {
          if (++calls == 1) throw AssertionError('boom');
          return calls;
        });
      expect(() => container.resolve<int>(), throwsA(isA<AssertionError>()));
      expect(container.resolve<int>(), 2);
    });

    test('detects a real cycle between two types', () {
      final container = SyzygyContainer()
        ..register<int>(Lifetime.singleton, (c) => c.resolve<String>().length)
        ..register<String>(Lifetime.scoped, (c) => c.resolve<int>().toString());
      expect(
        () => container.resolve<int>(),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Circular dependency'),
          ),
        ),
      );
    });

    test('a child override may resolve the parent registration', () {
      final parent = SyzygyContainer()
        ..register<String>(Lifetime.transient, (_) => 'base');
      final child = parent.createChildContainer()
        ..register<String>(
          Lifetime.transient,
          (_) => 'decorated ${parent.resolve<String>()}',
        );
      expect(child.resolve<String>(), 'decorated base');
    });

    test('singleton is built with the container that registered it', () {
      final root = SyzygyContainer();
      final middle = root.createChildContainer()
        ..register<_Holder>(Lifetime.singleton, _Holder.new);
      final leaf = middle.createChildContainer();
      expect(leaf.resolve<_Holder>().container, same(middle));
    });

    test('scoped and transient are built with the resolving container', () {
      final parent = SyzygyContainer()
        ..register<_Holder>(Lifetime.scoped, _Holder.new);
      final child = parent.createChildContainer();
      expect(child.resolve<_Holder>().container, same(child));
      expect(parent.resolve<_Holder>().container, same(parent));
    });

    test('re-registering replaces and drops the cached instance', () {
      final container = SyzygyContainer()
        ..register<int>(Lifetime.singleton, (_) => 1);
      expect(container.resolve<int>(), 1);
      container.register<int>(Lifetime.singleton, (_) => 2);
      expect(container.resolve<int>(), 2);
    });

    test('re-registering in a parent invalidates a child scoped instance', () {
      final parent = SyzygyContainer()
        ..register<int>(Lifetime.scoped, (_) => 1);
      final child = parent.createChildContainer();
      expect(child.resolve<int>(), 1);
      parent.register<int>(Lifetime.scoped, (_) => 2);
      expect(child.resolve<int>(), 2);
    });

    test('resetRegistrations clears and keeps the container usable', () {
      final container = SyzygyContainer()
        ..register<int>(Lifetime.singleton, (_) => 1);
      container.resolve<int>();
      container.resetRegistrations();
      expect(() => container.resolve<int>(), throwsStateError);
      container.register<int>(Lifetime.singleton, (_) => 3);
      expect(container.resolve<int>(), 3);
    });

    test('a nullable singleton that is null is created once', () {
      var calls = 0;
      final container = SyzygyContainer()
        ..register<int?>(Lifetime.singleton, (_) {
          calls++;
          return null;
        });
      container.resolve<int?>();
      container.resolve<int?>();
      expect(calls, 1);
    });
  });
}
