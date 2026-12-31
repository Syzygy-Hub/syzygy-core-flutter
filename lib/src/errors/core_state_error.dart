import 'package:syzygy_foundation_flutter/syzygy_foundation_flutter.dart';

/// The [StateError] Core throws, which is also a [SyzygyError].
///
/// Not exported: catch it as [StateError] or [SyzygyError].
class CoreStateError extends StateError implements SyzygyError {
  /// A value has a different type from the one asked for.
  CoreStateError.typeMismatch(String message)
      : this._(const SyzygyErrorCode('type_mismatch'), message);

  /// Nothing is registered in the container.
  CoreStateError.notRegistered(String message)
      : this._(const SyzygyErrorCode('not_registered'), message);

  /// Dependencies form a cycle.
  CoreStateError.circularDependency(String message)
      : this._(const SyzygyErrorCode('circular_dependency'), message);

  /// Used after `dispose`.
  CoreStateError.disposed(String message)
      : this._(const SyzygyErrorCode('disposed'), message);

  CoreStateError._(this.code, super.message);

  @override
  final SyzygyErrorCode code;

  @override
  SyzygyErrorSeverity get severity => SyzygyErrorSeverity.error;

  @override
  Object? get underlyingError => null;
}
