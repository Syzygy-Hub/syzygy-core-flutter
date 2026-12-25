import 'package:syzygy_foundation_flutter/syzygy_foundation_flutter.dart';

// Re-export Foundation validation types so callers importing Core get them.
export 'package:syzygy_foundation_flutter/syzygy_foundation_flutter.dart'
    show ValidationResult, ValidationResultX, Valid, Invalid, ValidationRule;

/// Validates that a string value is non-null and non-empty after trimming.
class RequiredValidator extends ValidationRule<String?> {
  @override
  ValidationResult validate(String? value) {
    if (value == null || value.trim().isEmpty) {
      return const Invalid(['Value is required.']);
    }
    return const Valid();
  }
}

/// Validates that a string has at least [minLength] Unicode code points.
class MinLengthValidator extends ValidationRule<String> {
  /// The minimum allowed length.
  final int minLength;

  /// Creates a validator requiring at least [minLength] Unicode code points.
  MinLengthValidator(this.minLength);

  @override
  ValidationResult validate(String value) {
    if (value.runes.length < minLength) {
      return Invalid(['Must be at least $minLength characters.']);
    }
    return const Valid();
  }
}

/// Validates that a string has at most [maxLength] Unicode code points.
class MaxLengthValidator extends ValidationRule<String> {
  /// The maximum allowed length.
  final int maxLength;

  /// Creates a validator allowing at most [maxLength] Unicode code points.
  MaxLengthValidator(this.maxLength);

  @override
  ValidationResult validate(String value) {
    if (value.runes.length > maxLength) {
      return Invalid(['Must be at most $maxLength characters.']);
    }
    return const Valid();
  }
}

/// Validates that a string looks like an email address.
///
/// Uses a heuristic pattern and a limit of 254 code points; it is not a full
/// RFC 5321 parser. When [strict] is true, also requires:
/// - Local part (before @) must be at most 64 characters.
/// - No consecutive dots anywhere.
/// - Local part must not start or end with a dot.
class EmailValidator extends ValidationRule<String> {
  static final _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  /// When true, applies the additional rules listed above.
  final bool strict;

  /// Creates an [EmailValidator].
  const EmailValidator({this.strict = false});

  @override
  ValidationResult validate(String value) {
    // The length check comes first so the pattern only sees bounded input.
    if (value.runes.length > 254 || !_emailRegex.hasMatch(value)) {
      return const Invalid(['Invalid email address.']);
    }
    if (strict) {
      final local = value.substring(0, value.indexOf('@'));

      if (local.runes.length > 64) {
        return const Invalid(['Local part must be at most 64 characters.']);
      }
      if (value.contains('..')) {
        return const Invalid([
          'Email address must not contain consecutive dots.',
        ]);
      }
      if (local.startsWith('.') || local.endsWith('.')) {
        return const Invalid(['Local part must not start or end with a dot.']);
      }
    }
    return const Valid();
  }
}

/// Validates that a whole string matches a given pattern.
class RegexValidator extends ValidationRule<String> {
  /// The regular expression the whole value must match, or null when
  /// [RegexValidator.fromSource] was given an invalid expression.
  final RegExp? pattern;

  /// The message to return when the value does not match.
  final String message;

  final RegExp? _fullMatch;

  /// Creates a regex validator with [pattern] and failure [message].
  RegexValidator(RegExp pattern, {this.message = 'Invalid format.'})
      : pattern = pattern,
        _fullMatch = _anchor(pattern);

  /// Creates a validator from a pattern string. A string that is not a valid
  /// regular expression makes every value [Invalid] instead of throwing.
  RegexValidator.fromSource(String source, {String message = 'Invalid format.'})
      : this._(_compile(source), message);

  RegexValidator._(this.pattern, this.message)
      : _fullMatch = pattern == null ? null : _anchor(pattern);

  static RegExp? _compile(String source) {
    try {
      return RegExp(source);
    } on FormatException {
      return null;
    }
  }

  // Lookarounds anchor to the whole input even for multi-line patterns.
  static RegExp _anchor(RegExp p) => RegExp(
        '(?<![\\s\\S])(?:${p.pattern})(?![\\s\\S])',
        multiLine: p.isMultiLine,
        caseSensitive: p.isCaseSensitive,
        unicode: p.isUnicode,
        dotAll: p.isDotAll,
      );

  @override
  ValidationResult validate(String value) {
    final regExp = _fullMatch;
    if (regExp == null) {
      return const Invalid(['Invalid validation pattern.']);
    }
    if (!regExp.hasMatch(value)) {
      return Invalid([message]);
    }
    return const Valid();
  }
}

/// Controls how a [ValidationPipeline] processes validators.
enum ValidationMode {
  /// Stops at the first [Invalid] result.
  shortCircuit,

  /// Runs all validators and collects all failures.
  collectAll,
}

/// Chains multiple validators into a pipeline for a value of type [T].
///
/// In [ValidationMode.shortCircuit] mode, returns the first failure.
/// In [ValidationMode.collectAll] mode, merges all failure messages into one [Invalid].
class ValidationPipeline<T> extends ValidationRule<T> {
  /// The validators in this pipeline.
  final List<ValidationRule<T>> validators;

  /// The mode controlling short-circuit vs. collect-all behaviour.
  final ValidationMode mode;

  /// Creates a pipeline with the given [validators] and [mode].
  ValidationPipeline(
    this.validators, {
    this.mode = ValidationMode.shortCircuit,
  });

  @override
  ValidationResult validate(T value) {
    final errors = <String>[];
    for (final validator in validators) {
      final result = validator.validate(value);
      if (result is Invalid) {
        if (mode == ValidationMode.shortCircuit) {
          return result;
        }
        errors.addAll(result.messages);
      }
    }
    if (errors.isNotEmpty) {
      return Invalid(errors);
    }
    return const Valid();
  }
}
