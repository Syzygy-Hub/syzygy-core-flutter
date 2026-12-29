[![Flutter](https://img.shields.io/badge/Flutter-Dart-7F77DD?style=flat)](https://flutter.dev/) [![Dart](https://img.shields.io/badge/Dart-3.0-0175C2?logo=dart&logoColor=white&style=flat)](https://dart.dev/) [![CI](https://img.shields.io/github/actions/workflow/status/Syzygy-Hub/syzygy-core-flutter/ci.yml?label=ci&style=flat)](https://github.com/Syzygy-Hub/syzygy-core-flutter/actions/workflows/ci.yml) [![Version](https://img.shields.io/badge/version-3.5.7-D85A30?style=flat)](https://github.com/Syzygy-Hub/syzygy-core-flutter/releases) [![License](https://img.shields.io/badge/License-MIT-green?style=flat)](LICENSE)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/Syzygy-Hub/.github/main/brand/assets/banners/syzygy-banner-dark-1200.png">
  <img src="https://raw.githubusercontent.com/Syzygy-Hub/.github/main/brand/assets/banners/syzygy-banner-light-1200.png" alt="Syzygy" width="600">
</picture>

# syzygy-core-flutter

Core infrastructure modules for the Syzygy Flutter ecosystem — dependency injection, state management, event bus, logging, feature flags, navigation, validation, configuration, app lifecycle, and scheduling.

## About

syzygy-core-flutter is the infrastructure layer for Syzygy Flutter apps: dependency injection, state, events, logging, feature flags, navigation, validation, configuration, lifecycle tracking and scheduling. It builds on Foundation's contracts and depends on no other Syzygy layer. Use the modules you need; each one is plain in-memory code that you can construct and test on its own.

### Ecosystem

Part of the Syzygy cross-platform mobile ecosystem. See the [ecosystem architecture](https://github.com/Syzygy-Hub/.github/blob/main/engineering/architecture/syzygy-ecosystem.md).

## Platforms

| Platform | Min Version | Package Manager | Status |
|---|---|---|---|
| Flutter | Any (pure Dart) | pub.dev | ✅ Supported |

## Requirements

| Requirement | Version |
|-------------|---------|
| Dart SDK | ≥ 3.0.0, < 4.0.0 |
| Flutter | ≥ 3.0 (not required; the package is pure Dart) |

### Dependencies

| Package | Version | Purpose |
|---------|---------|---------|
| `syzygy_foundation_flutter` | ^3.5.0 | Shared contracts and primitives (logging, validation, environment) |

## Installation

Add the dependency to your `pubspec.yaml`:

```yaml
dependencies:
  syzygy_core_flutter: ^3.5.7
```

Then run:

```bash
flutter pub get
```

## Architecture

**Module structure:**

- `syzygy_core_flutter.dart` — the single library; a folder per module

**Depends on:** syzygy-foundation-flutter

**Used by:** apps, such as syzygy-base-flutter

## Modules

| Module | Description |
|--------|-------------|
| **DI Container** | `SyzygyContainer`: singleton, scoped and transient registrations, child containers, cycle detection |
| **State Management** | `StateStore` with a reducer, a change stream and distinct `select` projections |
| **Event Bus** | Typed publish/subscribe with cancellable subscriptions and a handler error hook |
| **Logging** | `Logger` with level filtering, `LogDestination` and `ConsoleLogDestination` |
| **Feature Flags** | Typed flags with base values and overrides |
| **Navigation** | `SyzygyRouter` navigation stack with route guards, and `DeepLinkParser` |
| **Validation** | Required, length, email and regex validators, combined in a `ValidationPipeline` |
| **Configuration** | In-memory registry with typed keys and per-environment values |
| **App Lifecycle** | `AppLifecycleTracker` holding the lifecycle state and notifying observers |
| **Scheduling** | Debounce, throttle and cancellable delayed execution |

### Errors

Errors thrown by Core are a `StateError` and also a Foundation `SyzygyError`
(`type_mismatch`, `not_registered`, `circular_dependency` or `disposed`).

### Clock

`Logger`, `DefaultScheduler`, `Debouncer` and `Throttler` accept a Foundation
`timeProvider`; the system clock is the default. With your own time provider,
`DefaultScheduler`, `Debouncer` and `Throttler` follow it: moving a manual clock
forward runs what is due within about 10 ms of real time. A `Throttler` call
runs when the interval has passed on the clock since the last run, or the clock
has moved back. A custom `scheduler` keeps its own timing.

### After dispose

After `dispose`, `SyzygyContainer.register` and `resolve`, `StateStore.dispatch`
and `EventBus.publish` and `subscribe` throw the `disposed` error.

## Usage

### Dependency injection, events and state

```dart
import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';

class Greeter {
  Greeter(this.logger);
  final Logger logger;

  void greet(String name) => logger.info('Hello $name');
}

void main() {
  final container = SyzygyContainer()
    ..register<Logger>(
      Lifetime.singleton,
      (_) => Logger()..addDestination(ConsoleLogDestination()),
    )
    ..register<Greeter>(
      Lifetime.transient,
      (c) => Greeter(c.resolve<Logger>()),
    );

  final bus = EventBus();
  final token = bus.subscribe<String>(container.resolve<Greeter>().greet);
  bus.publish<String>('Syzygy');

  final store = StateStore<int, int>(0, reducer: (state, step) => state + step);
  store.select((count) => count.isEven).listen((even) {
    container.resolve<Logger>().info('even: $even');
  });
  store.dispatch(1);

  // Cancelling stops delivery, including events not yet delivered.
  Future<void>.delayed(Duration.zero, () {
    token.cancel();
    store.dispose();
  });
}
```

### Navigation and deep links

```dart
import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';

class UserRoute implements SyzygyRoute {
  UserRoute(this.parameters);

  @override
  final Map<String, String> parameters;

  @override
  String get path => '/user';
}

void main() {
  final router = SyzygyRouter();
  final links = DeepLinkParser(ignoredHosts: ['app'])
    ..register('/user/:id', UserRoute.new);

  // Also matches https://example.com/user/42 and /user/42.
  final route = links.parse('myapp://app/user/42?ref=mail');
  if (route != null) router.push(route);
}
```

For a custom scheme the host is the first path segment unless it is listed in
`ignoredHosts`. The `http`/`https` host, the query and the fragment are dropped.

### Validation, configuration and feature flags

```dart
import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';

void main() {
  final email = ValidationPipeline<String>(
    [MaxLengthValidator(64), const EmailValidator()],
    mode: ValidationMode.collectAll,
  );
  final logger = Logger()..addDestination(ConsoleLogDestination());
  logger.info('valid: ${email.validate('user@example.com').isValid}');

  const apiUrl = ConfigKey<String>('api_url', defaultValue: 'https://api.test');
  final config = ConfigRegistry(environment: SyzygyEnvironment.staging)
    ..setForEnvironment(
      apiUrl,
      'https://staging.test',
      SyzygyEnvironment.staging,
    );

  const newHome = FeatureFlag<bool>(key: 'new_home', defaultValue: false);
  final flags = InMemoryFeatureFlagProvider()..setOverride(newHome, true);

  logger.info('${config.get(apiUrl)} ${flags.value(newHome)}');
}
```

## Platform Notes

- The package is pure Dart. Its objects are meant to be used from the isolate that created them.
- `AppLifecycleTracker` does not listen to Flutter by itself

### App lifecycle in a Flutter app

Forward the changes to it:

```dart
import 'package:flutter/widgets.dart';
import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';

SyzygyAppLifecycleState toSyzygy(AppLifecycleState state) => switch (state) {
      AppLifecycleState.resumed => SyzygyAppLifecycleState.active,
      AppLifecycleState.inactive => SyzygyAppLifecycleState.inactive,
      AppLifecycleState.hidden ||
      AppLifecycleState.paused =>
        SyzygyAppLifecycleState.background,
      AppLifecycleState.detached => SyzygyAppLifecycleState.terminated,
    };

class LifecycleBridge with WidgetsBindingObserver {
  LifecycleBridge(WidgetsBinding binding)
      : tracker = AppLifecycleTracker(
          initialState: toSyzygy(
            binding.lifecycleState ?? AppLifecycleState.resumed,
          ),
        ) {
    binding.addObserver(this);
  }

  final AppLifecycleTracker tracker;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    tracker.transition(toSyzygy(state));
  }
}
```

## Contributing

Contributions are welcome. Please follow the [Syzygy engineering standards](https://github.com/Syzygy-Hub/.github/tree/main/engineering/standards) when submitting pull requests.

## Releases

Releases follow a tag-based flow:

1. Create a `release/X.X.X` branch
2. Bump the version in `syzygy.yml`, `pubspec.yaml`, `lib/src/version.dart` and the README badge and install line, and update `CHANGELOG.md`
3. Open a PR to `main` and wait for CI to pass
4. Merge the PR
5. Push the tag: `git tag X.X.X` and `git push origin X.X.X`
6. CI validates the tag, publishes to pub.dev and creates the GitHub Release.

See the [Syzygy Release Standard](https://github.com/Syzygy-Hub/.github/blob/main/engineering/standards/release-standard.md).

## License

MIT, [Ayush Kumar Sethi](https://github.com/aks5686). See [LICENSE](LICENSE).
