import 'dart:async';
import 'package:test/test.dart';
import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';

/// Flushes all pending microtasks.
Future<void> pumpEventQueue() => Future<void>.delayed(Duration.zero);

void main() {
  group('EventBus', () {
    test('delivers events to subscribers', () async {
      final bus = EventBus();
      final received = <String>[];
      bus.subscribe<String>((e) => received.add(e));
      bus.publish<String>('hello');
      await pumpEventQueue();
      expect(received, ['hello']);
      bus.dispose();
    });

    test('does not deliver after cancel', () async {
      final bus = EventBus();
      final received = <String>[];
      final token = bus.subscribe<String>((e) => received.add(e));
      token.cancel();
      bus.publish<String>('hello');
      await pumpEventQueue();
      expect(received, isEmpty);
      expect(token.isCancelled, isTrue);
      bus.dispose();
    });

    test('delivers only to matching type subscribers', () async {
      final bus = EventBus();
      final strings = <String>[];
      final ints = <int>[];
      bus.subscribe<String>((e) => strings.add(e));
      bus.subscribe<int>((e) => ints.add(e));
      bus.publish<String>('a');
      bus.publish<int>(1);
      await pumpEventQueue();
      expect(strings, ['a']);
      expect(ints, [1]);
      bus.dispose();
    });

    test('throws on publish after dispose', () {
      final bus = EventBus();
      bus.dispose();
      expect(() => bus.publish<String>('x'), throwsStateError);
    });

    test('cancels all subscriptions on dispose', () {
      final bus = EventBus();
      final token = bus.subscribe<String>((_) {});
      bus.dispose();
      expect(token.isCancelled, isTrue);
    });

    test('failing handler does not block other handlers', () async {
      final bus = EventBus();
      final received = <String>[];
      bus.subscribe<String>((_) => throw Exception('bad handler'));
      bus.subscribe<String>((e) => received.add(e));
      bus.publish<String>('ok');
      await pumpEventQueue();
      expect(received, ['ok']);
      bus.dispose();
    });

    test('calls onHandlerError when handler throws', () async {
      Object? capturedError;
      dynamic capturedEvent;
      final bus = EventBus(
        onHandlerError: (error, event) {
          capturedError = error;
          capturedEvent = event;
        },
      );
      final thrownError = Exception('handler error');
      bus.subscribe<String>((_) => throw thrownError);
      bus.publish<String>('test-event');
      await pumpEventQueue();
      expect(capturedError, thrownError);
      expect(capturedEvent, 'test-event');
      bus.dispose();
    });

    test('async stress test: publish 10 events, all received', () async {
      final bus = EventBus();
      final received = <int>[];
      bus.subscribe<int>((e) => received.add(e));
      for (var i = 0; i < 10; i++) {
        bus.publish<int>(i);
      }
      // Pump microtasks to allow all handlers to execute.
      await pumpEventQueue();
      expect(received.length, 10);
      expect(received, List.generate(10, (i) => i));
      bus.dispose();
    });

    test('does not deliver when cancelled after publish', () async {
      final bus = EventBus();
      final received = <String>[];
      final token = bus.subscribe<String>(received.add);
      bus.publish<String>('pending');
      token.cancel();
      await pumpEventQueue();
      expect(received, isEmpty);
    });

    test('cancel is idempotent and keeps other subscribers', () async {
      final bus = EventBus();
      final received = <int>[];
      void handler(int e) => received.add(e);
      final first = bus.subscribe<int>(handler);
      bus.subscribe<int>(handler);
      first
        ..cancel()
        ..cancel();
      bus.publish<int>(1);
      await pumpEventQueue();
      expect(received, [1]);
    });

    test('keeps publish order when a handler publishes', () async {
      final bus = EventBus();
      final first = <int>[];
      final second = <int>[];
      bus.subscribe<int>((e) {
        first.add(e);
        if (e == 1) bus.publish<int>(3);
      });
      bus.subscribe<int>(second.add);
      bus
        ..publish<int>(1)
        ..publish<int>(2);
      await pumpEventQueue();
      expect(first, [1, 2, 3]);
      expect(second, [1, 2, 3]);
    });

    test('a slow async subscriber does not cost others events', () async {
      final bus = EventBus();
      final gate = Completer<void>();
      final slow = <int>[];
      final fast = <int>[];
      bus.subscribe<int>((e) async {
        slow.add(e);
        await gate.future;
      });
      bus.subscribe<int>(fast.add);
      for (var i = 0; i < 100; i++) {
        bus.publish<int>(i);
      }
      await pumpEventQueue();
      expect(fast, List.generate(100, (i) => i));
      expect(slow, fast);
      gate.complete();
    });

    test('reports async handler errors', () async {
      final errors = <Object>[];
      final bus = EventBus(onHandlerError: (error, _) => errors.add(error));
      bus.subscribe<int>((_) async => throw StateError('later'));
      bus.publish<int>(1);
      await pumpEventQueue();
      expect(errors, [isA<StateError>()]);
    });

    test('without a hook, errors go to the console destination', () async {
      final lines = <String>[];
      await runZoned(
        () async {
          final bus = EventBus();
          bus.subscribe<int>((_) => throw StateError('unhandled'));
          bus.publish<int>(1);
          await pumpEventQueue();
        },
        zoneSpecification: ZoneSpecification(
          print: (_, __, ___, line) => lines.add(line),
        ),
      );
      expect(lines.first, startsWith('[ERROR] ['));
      expect(lines.first, endsWith('EventBus handler error'));
      expect(lines.last, contains('unhandled'));
    });
  });
}
