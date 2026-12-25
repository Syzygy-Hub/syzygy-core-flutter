import 'package:test/test.dart';
import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';

void main() {
  group('Validation', () {
    test('RequiredValidator rejects null and empty', () {
      final v = RequiredValidator();
      expect(v.validate(null), isA<Invalid>());
      expect(v.validate(''), isA<Invalid>());
      expect(v.validate('ok'), isA<Valid>());
    });

    test('MinLengthValidator and MaxLengthValidator', () {
      expect(MinLengthValidator(3).validate('ab'), isA<Invalid>());
      expect(MinLengthValidator(3).validate('abc'), isA<Valid>());
      expect(MaxLengthValidator(3).validate('abcd'), isA<Invalid>());
      expect(MaxLengthValidator(3).validate('abc'), isA<Valid>());
    });

    test('EmailValidator accepts and rejects', () {
      const v = EmailValidator();
      expect(v.validate('a@b.c'), isA<Valid>());
      expect(v.validate('not-email'), isA<Invalid>());
    });

    test('RegexValidator matches pattern', () {
      final v = RegexValidator(RegExp(r'^\d+$'), message: 'digits only');
      expect(v.validate('123'), isA<Valid>());
      final result = v.validate('abc');
      expect(result, isA<Invalid>());
      expect((result as Invalid).messages, ['digits only']);
    });

    test('ValidationPipeline shortCircuit stops at first error', () {
      final pipeline = ValidationPipeline<String>([
        MinLengthValidator(5),
        MaxLengthValidator(3),
      ], mode: ValidationMode.shortCircuit);
      final result = pipeline.validate('ab');
      expect(result, isA<Invalid>());
      expect((result as Invalid).messages.first, contains('at least 5'));
    });

    test('ValidationPipeline collectAll joins all errors', () {
      final pipeline = ValidationPipeline<String>([
        MinLengthValidator(5),
        RegexValidator(RegExp(r'^\d+$'), message: 'digits'),
      ], mode: ValidationMode.collectAll);
      final result = pipeline.validate('ab');
      expect(result, isA<Invalid>());
      final msgs = (result as Invalid).messages;
      expect(msgs.any((m) => m.contains('at least 5')), isTrue);
      expect(msgs.any((m) => m.contains('digits')), isTrue);
    });

    test('strict mode accepts valid email', () {
      const v = EmailValidator(strict: true);
      expect(v.validate('user@example.com'), isA<Valid>());
    });

    test('strict mode rejects local part over 64 chars', () {
      const v = EmailValidator(strict: true);
      final longLocal = 'a' * 65;
      expect(v.validate('$longLocal@example.com'), isA<Invalid>());
    });

    test('strict mode rejects total length over 255', () {
      const v = EmailValidator(strict: true);
      final longDomain = 'a' * 250;
      expect(v.validate('user@$longDomain.com'), isA<Invalid>());
    });

    test('strict mode rejects consecutive dots', () {
      const v = EmailValidator(strict: true);
      expect(v.validate('user..name@example.com'), isA<Invalid>());
    });
  });

  group('Shared validator rules', () {
    test(
      'results expose isValid and messages without importing Foundation',
      () {
        final ValidationResult result = RequiredValidator().validate('');
        expect(result.isValid, isFalse);
        expect(result.messages, ['Value is required.']);
      },
    );

    test('required rejects blank strings', () {
      expect(RequiredValidator().validate(' \t\n '), isA<Invalid>());
    });

    test('email is at most 254 characters and has no spaces', () {
      const v = EmailValidator();
      expect(v.validate('${'a' * 250}@b.c'), isA<Valid>());
      expect(v.validate('${'a' * 251}@b.c'), isA<Invalid>());
      expect(v.validate('a b@c.d'), isA<Invalid>());
      expect(v.validate('a@b.c\n'), isA<Invalid>());
    });

    test('regex must match the whole value', () {
      final v = RegexValidator(RegExp(r'\d+'));
      expect(v.validate('123'), isA<Valid>());
      expect(v.validate('a123'), isA<Invalid>());
      expect(v.validate('123\n'), isA<Invalid>());
      expect(RegexValidator(RegExp('a|ab')).validate('ab'), isA<Valid>());
      final multiLine = RegexValidator(RegExp(r'^\d+$', multiLine: true));
      expect(multiLine.validate('1\nx'), isA<Invalid>());
    });

    test('regex keeps flags and gives the same result every time', () {
      final v = RegexValidator(RegExp('abc', caseSensitive: false));
      expect(v.validate('ABC'), isA<Valid>());
      expect(v.validate('ABC'), isA<Valid>());
    });

    test('an invalid pattern string gives Invalid, not a crash', () {
      for (final source in ['(', 'a)(b', '[']) {
        final v = RegexValidator.fromSource(source);
        expect(v.pattern, isNull);
        expect(v.validate('ab'), isA<Invalid>());
      }
      expect(RegexValidator.fromSource('a+').validate('aa'), isA<Valid>());
    });

    test('lengths count Unicode code points', () {
      expect(MaxLengthValidator(1).validate('\u{1F600}'), isA<Valid>());
      expect(MinLengthValidator(2).validate('\u{1F600}'), isA<Invalid>());
    });
  });
}
