import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';
import 'package:syzygy_foundation_flutter/syzygy_foundation_flutter_testing.dart';
import 'package:test/test.dart';

class _Destination implements LogDestination {
  final times = <SyzygyTimestamp>[];

  @override
  void write(
    String message,
    LogLevel level,
    Map<String, String> metadata, {
    required SyzygyTimestamp timestamp,
    Object? error,
  }) =>
      times.add(timestamp);
}

Future<void> _wait() => Future<void>.delayed(const Duration(milliseconds: 60));

const _delay = Duration(milliseconds: 10);

void main() {
  late FixedTimeProvider clock;

  setUp(() => clock = FixedTimeProvider(const SyzygyTimestamp(1000)));

  void advance() => clock.fixedTime = const SyzygyTimestamp(1010);

  test('logger entry timestamps come from the time provider', () {
    final destination = _Destination();
    Logger(timeProvider: clock)
      ..addDestination(destination)
      ..info('a')
      ..verbose('b');
    expect(destination.times, List.filled(2, const SyzygyTimestamp(1000)));
  });

  test('scheduler runs only once its clock has advanced', () async {
    var runs = 0;
    DefaultScheduler(timeProvider: clock).schedule(_delay, () => runs++);
    await _wait();
    expect(runs, 0);
    advance();
    await _wait();
    expect(runs, 1);
  });

  test('cancel stops a task waiting for its clock', () async {
    var runs = 0;
    final task =
        DefaultScheduler(timeProvider: clock).schedule(_delay, () => runs++);
    await _wait();
    task.cancel();
    advance();
    await _wait();
    expect(runs, 0);
  });

  test('a long delay follows a moved clock within a poll', () async {
    var runs = 0;
    var debounced = 0;
    var throttled = 0;
    const hour = Duration(hours: 1);
    DefaultScheduler(timeProvider: clock).schedule(hour, () => runs++);
    Debouncer(hour, timeProvider: clock).call(() => debounced++);
    final throttler = Throttler(hour, timeProvider: clock)
      ..call(() => throttled++)
      ..call(() => throttled++);
    expect(throttled, 1);
    clock.fixedTime = const SyzygyTimestamp(1000 + 3600 * 1000);
    throttler.call(() => throttled++);
    expect(throttled, 2);
    await _wait();
    expect((runs, debounced), (1, 1));
  });

  test('throttler runs when the clock has moved back', () {
    var runs = 0;
    final throttler = Throttler(_delay, timeProvider: clock)
      ..call(() => runs++);
    clock.fixedTime = const SyzygyTimestamp(500);
    throttler.call(() => runs++);
    throttler.call(() => runs++);
    expect(runs, 2);
    throttler
      ..cancel()
      ..call(() => runs++);
    expect(runs, 3);
  });

  test('throttler drops a call made by its own action', () {
    var runs = 0;
    final throttler = Throttler(Duration.zero, timeProvider: clock);
    throttler.call(() {
      runs++;
      throttler.call(() => runs++);
    });
    expect(runs, 1);
  });

  test('the system time provider behaves as no time provider', () async {
    var throttled = 0;
    final throttler =
        Throttler(_delay, timeProvider: const SystemTimeProvider())
          ..call(() => throttled++)
          ..call(() => throttled++);
    expect(throttled, 1);
    await _wait();
    throttler.call(() => throttled++);
    expect(throttled, 2);
    throttler.cancel();
  });

  test('debouncer and throttler read the time provider', () async {
    var debounced = 0;
    var throttled = 0;
    Debouncer(_delay, timeProvider: clock).call(() => debounced++);
    final throttler = Throttler(_delay, timeProvider: clock)
      ..call(() => throttled++);
    expect(throttler.clock(), clock.fixedTime.toDateTime());
    await _wait();
    throttler.call(() => throttled++);
    expect((debounced, throttled), (0, 1));
    advance();
    await _wait();
    throttler.call(() => throttled++);
    expect((debounced, throttled), (1, 2));
    throttler.cancel();
  });
}
