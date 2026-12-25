import 'package:test/test.dart';
import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';

void main() {
  group('ConfigRegistry', () {
    const apiUrl = ConfigKey<String>(
      'api_url',
      defaultValue: 'https://prod.api',
    );

    test('returns default when no value set', () {
      final config = ConfigRegistry();
      expect(config.get(apiUrl), 'https://prod.api');
    });

    test('returns global value', () {
      final config = ConfigRegistry();
      config.set(apiUrl, 'https://custom.api');
      expect(config.get(apiUrl), 'https://custom.api');
    });

    test('environment value overrides global', () {
      final config = ConfigRegistry(environment: SyzygyEnvironment.debug);
      config.set(apiUrl, 'https://global.api');
      config.setForEnvironment(
        apiUrl,
        'https://dev.api',
        SyzygyEnvironment.debug,
      );
      expect(config.get(apiUrl), 'https://dev.api');
    });

    test('switchEnvironment changes active overrides', () {
      final config = ConfigRegistry(environment: SyzygyEnvironment.debug);
      config.setForEnvironment(
        apiUrl,
        'https://dev.api',
        SyzygyEnvironment.debug,
      );
      config.setForEnvironment(
        apiUrl,
        'https://staging.api',
        SyzygyEnvironment.staging,
      );
      expect(config.get(apiUrl), 'https://dev.api');
      config.switchEnvironment(SyzygyEnvironment.staging);
      expect(config.get(apiUrl), 'https://staging.api');
      expect(config.environment, SyzygyEnvironment.staging);
    });

    test('falls through env -> global -> default', () {
      final config = ConfigRegistry(environment: SyzygyEnvironment.staging);
      // No staging override, no global -> default
      expect(config.get(apiUrl), 'https://prod.api');
      config.set(apiUrl, 'https://global.api');
      expect(config.get(apiUrl), 'https://global.api');
    });
  });

  group('ConfigRegistry types', () {
    test('a nullable Object key accepts values of any type', () {
      const key = ConfigKey<Object?>('anything', defaultValue: null);
      final config = ConfigRegistry();
      expect(config.get(key), isNull);
      config.set(key, 'text');
      expect(config.get(key), 'text');
      config.set(key, 5);
      expect(config.get(key), 5);
    });

    test('a type mismatch is a StateError naming the key', () {
      final config = ConfigRegistry()
        ..set(const ConfigKey<String>('port', defaultValue: ''), '80');
      expect(
        () => config.get(const ConfigKey<int>('port', defaultValue: 0)),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('"port"'),
          ),
        ),
      );
    });
  });
}
