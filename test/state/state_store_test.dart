import 'package:test/test.dart';
import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';

void main() {
  group('StateStore', () {
    test('holds initial state', () {
      final store = StateStore<int, String>(0, reducer: (s, a) => s);
      expect(store.state, 0);
      store.dispose();
    });

    test('dispatches actions through reducer', () {
      final store = StateStore<int, String>(
        0,
        reducer: (s, a) => a == 'inc' ? s + 1 : s,
      );
      store.dispatch('inc');
      expect(store.state, 1);
      store.dispatch('noop');
      expect(store.state, 1);
      store.dispose();
    });

    test('stream emits state changes', () async {
      final store = StateStore<int, String>(0, reducer: (s, a) => s + 1);
      final future = store.stream.take(2).toList();
      store.dispatch('a');
      store.dispatch('b');
      expect(await future, [1, 2]);
      store.dispose();
    });

    test('select emits distinct projected values', () async {
      final store = StateStore<int, String>(0, reducer: (s, a) => s + 1);
      final future = store.select<bool>((s) => s > 0).take(1).toList();
      store.dispatch('a');
      store.dispatch('b');
      expect(await future, [true]);
      store.dispose();
    });

    test('throws on dispatch after dispose', () {
      final store = StateStore<int, String>(0, reducer: (s, a) => s);
      store.dispose();
      expect(() => store.dispatch('x'), throwsStateError);
    });

    test('concurrentDispatchesDoNotLoseUpdates', () async {
      final store = StateStore<int, int>(0, reducer: (s, a) => s + a);
      await Future.wait(
        List.generate(100, (_) => Future(() => store.dispatch(1))),
      );
      expect(store.state, 100);
      store.dispose();
    });

    test('select does not emit an unchanged value', () async {
      final store = StateStore<int, int>(0, reducer: (s, a) => s + a);
      final seen = <bool>[];
      store.select<bool>((s) => s > 10).listen(seen.add);
      store.dispatch(1);
      await Future<void>.delayed(Duration.zero);
      expect(seen, isEmpty);
      store
        ..dispatch(10)
        ..dispatch(1)
        ..dispatch(-12);
      await Future<void>.delayed(Duration.zero);
      expect(seen, [true, false]);
      store.dispose();
    });

    test('observers end on the latest value after a nested dispatch', () async {
      final store = StateStore<int, int>(0, reducer: (s, a) => s + a);
      final first = <int>[];
      final second = <int>[];
      store.stream.listen((s) {
        first.add(s);
        if (s == 1) store.dispatch(1);
      });
      store.stream.listen(second.add);
      store.dispatch(1);
      await Future<void>.delayed(Duration.zero);
      expect(first, [1, 2]);
      expect(second, [1, 2]);
      store.dispose();
    });

    test('dispose closes stream and select listeners', () async {
      final store = StateStore<int, int>(0, reducer: (s, a) => s + a);
      final all = store.stream.toList();
      final selected = store.select((s) => s.isEven).toList();
      store
        ..dispose()
        ..dispose();
      expect(await all, isEmpty);
      expect(await selected, isEmpty);
    });
  });
}
