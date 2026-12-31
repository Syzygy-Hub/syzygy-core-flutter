# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [3.5.7] - 2026-12-31

### Added
- Errors thrown by Core are also a Foundation `SyzygyError`, with code `type_mismatch`, `not_registered`, `circular_dependency` or `disposed`. They are still `StateError`s with the same messages, and now also match `on Exception`
- `Logger(timeProvider:)`, `DefaultScheduler(timeProvider:)`, `Debouncer(timeProvider:)` and `Throttler(timeProvider:)`

### Changed
- Requires Foundation 3.5.7.
- Minimum Dart raised from 3.0 to 3.9.

### Fixed
- With an app-supplied `TimeProvider`, `DefaultScheduler`, `Debouncer` and `Throttler` follow that clock: moving it forward runs what is due within about 10 ms of real time, and `Throttler` also runs when the clock has moved back

### Tests
- Deep link parsing of very long input finishes in linear time

## [3.5.0] - 2026-12-25

### Added
- `SyzygyCore.version`
- `DeepLinkParser(ignoredHosts:)`
- `SyzygyContainer.resetRegistrations()`
- `AppLifecycleTracker(initialState:)`
- `RegexValidator.fromSource(String)`
- Foundation's `ValidationResultX` (`isValid`, `messages`) is re-exported
- `EventBus` handlers may be asynchronous; their errors reach `onHandlerError`

### Changed
- **Breaking:** requires `syzygy_foundation_flutter` ^3.5.0
- **Breaking:** `Container`, `Router`, `Route` and `AppLifecycleState` are renamed with a `Syzygy` prefix
- **Breaking:** custom-scheme deep link hosts are now the first path segment
- **Breaking:** registering a type again replaces it instead of throwing
- **Breaking:** a singleton is built with the container that registered it, not the root
- **Breaking:** `LogDestination.write` takes a required, non-null `timestamp`; every log entry now has one
- **Breaking:** `RegexValidator` must match the whole value and `RegexValidator.pattern` is nullable
- **Breaking:** `RequiredValidator` rejects blank strings
- **Breaking:** length validators count Unicode code points
- **Breaking:** `EmailValidator` rejects addresses over 254 characters, strict or not
- Without `onHandlerError`, `EventBus` errors are written to a `ConsoleLogDestination`

### Fixed
- Deep links: percent-decoding, and query and fragment on URLs without a scheme
- A failed asynchronous singleton or scoped factory is no longer cached
- A factory may resolve a parent's registration of the same type without a false circular-dependency error
- A scoped instance is no longer reused after its type is registered again
- `Throttler` no longer runs a call made from inside its own action
- `EventBus` no longer delivers an event after the subscription is cancelled
- `StateStore.select` no longer emits an unchanged value on the first dispatch
- README module descriptions and usage snippets

### Migration from 3.0.0

1. Renamed types.
   - Before: `Container`, `Router`, `Route`, `AppLifecycleState`
   - After: `SyzygyContainer`, `SyzygyRouter`, `SyzygyRoute`, `SyzygyAppLifecycleState`
2. Custom-scheme hosts are matched. To keep the old result, ignore the host.
   - Before: `DeepLinkParser()` matched `myapp://host/user/42` with `/user/:id`
   - After: `DeepLinkParser(ignoredHosts: ['host'])`, or register `/host/user/:id`
3. Registering twice no longer throws.
   - Before: a second `register<T>` threw `StateError`
   - After: it replaces the registration and drops the cached instance
4. A singleton factory receives the registering container.
   - Before: a singleton registered in a child could only resolve the root's registrations
   - After: it resolves the child's and its parents' registrations
5. `LogDestination` implementations receive a non-null timestamp.
   - Before: `SyzygyTimestamp? timestamp,`
   - After: `required SyzygyTimestamp timestamp,`
6. Regex rules are full matches.
   - Before: `RegexValidator(RegExp(r'\d+'))` accepted `a1`
   - After: it rejects `a1`; use `RegExp(r'.*\d+.*')` to search inside a value
7. Blank input no longer satisfies `RequiredValidator`.
   - Before: `RequiredValidator().validate('  ')` was `Valid`
   - After: it is `Invalid`

## [3.0.0] - 2026-10-05

### Changed
- CI migrated from inline workflow to Syzygy-Hub reusable workflow (`flutter-ci.yml`)
- Foundation dependency constraint updated to `>=3.0.0`

### Fixed
- Logger verbose TODO comments re-tagged to `TODO(Foundation-future)`

---

## [1.2.0] - 2026-09-18

### Changed
- `LogLevel` now re-exported from Foundation — local duplicate removed (`verbose()` dispatches as `debug` until Foundation adds `LogLevel.verbose`)
- Foundation dependency updated to ^1.2.0
- `dart format` applied across all source files
- Concurrency tests added for Logger
- `analysis_options.yaml` committed with strict mode enabled

### Known Limitations

- `Logger.verbose()` dispatches as `LogLevel.debug` until Foundation v1.2.0
  adds `LogLevel.verbose`. Verbose-only destinations receive debug-level entries.

## [1.1.0] - 2026-09-11

### Fixed

- FIX 7: Extended `LogDestination.write()` to carry `SyzygyTimestamp?` and `Object? error`; `ConsoleLogDestination` includes timestamp and error in output; `Logger.log(LogEntry)` forwards `entry.timestamp` and `entry.error`
- FIX 8: Added test coverage for `Logger.log(LogEntry)` Foundation path — all 5 `LogLevel` mappings, metadata, timestamp, and error forwarding
- FIX 9: Injected `DateTime Function() clock` into `Throttler`; fixed post-cooldown re-execution bug; added post-cooldown test
- FIX 10: `AppLifecycleTracker` now records a `SyzygyTimestamp` at each lifecycle transition via `lastTransitionAt`; added timestamp tests
- FIX 11: `EventBus` handler dispatch is now async via `Future.microtask`; a failing handler no longer blocks others; updated tests to flush the microtask queue
- FIX 16: Added scoped-container doc comment and tests for independent child scopes and parent-scope caching
- FIX 20: Added heuristic-pattern doc comment to `EmailValidator`
- FIX 22: Replaced unchecked `as T` casts in `InMemoryFeatureFlagProvider` and `ConfigRegistry` with type-checked casts that throw a descriptive `StateError`
- FIX 25: Corrected `syzygy.yml` Foundation dependency constraint from `>=1.1.0` to `^1.1.0`

## [1.0.0] - 2026-09-05

### Added

- DI Container — registration, resolution, scoping (singleton / transient / scoped), thread-safe container
- State Management — reactive state stores, observable properties, state reducers, state selectors
- Event Bus — typed pub/sub channels, scoped subscriptions, async event dispatch
- Logging — log levels, formatters, log pipeline routing, `LogDestination` + `ConsoleLogDestination`
- Feature Flags — evaluation rules, flag definitions, local overrides, A/B variant selection
- Navigation — route definitions, deep link URL parsing, navigation stack model, route guards
- Validation — composable field validators, rule chaining, form-level validation pipeline, built-in rules
- Configuration — in-memory config registry, environment-based switching, typed config access
- App Lifecycle — foreground/background state tracking, lifecycle observers, lifecycle-aware scoping
- Scheduling — debounce, throttle, delayed execution, cancellable timers

[Unreleased]: https://github.com/Syzygy-Hub/syzygy-core-flutter/compare/3.5.7...HEAD
[3.5.7]: https://github.com/Syzygy-Hub/syzygy-core-flutter/compare/3.5.0...3.5.7
[3.5.0]: https://github.com/Syzygy-Hub/syzygy-core-flutter/compare/3.0.0...3.5.0
[3.0.0]: https://github.com/Syzygy-Hub/syzygy-core-flutter/compare/1.2.0...3.0.0
[1.2.0]: https://github.com/Syzygy-Hub/syzygy-core-flutter/compare/1.1.0...1.2.0
[1.1.0]: https://github.com/Syzygy-Hub/syzygy-core-flutter/compare/1.0.0...1.1.0
[1.0.0]: https://github.com/Syzygy-Hub/syzygy-core-flutter/releases/tag/1.0.0
