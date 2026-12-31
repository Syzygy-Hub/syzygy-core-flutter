import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';
import 'package:test/test.dart';

class _Route implements SyzygyRoute {
  _Route(this.parameters);

  @override
  final Map<String, String> parameters;

  @override
  String get path => '/';
}

void main() {
  final parser = DeepLinkParser()..register('/:id', _Route.new);
  final long = 'a' * 100000;

  // Input, and the :id that 3.5.0 extracts (null when nothing matches).
  final cases = <String, (String, String?)>{
    'a long segment': ('myapp://$long\n', '$long\n'),
    'many /': ('myapp://${'/' * 100000}a\n', 'a\n'),
    'many ?': ('myapp://${'?' * 100000}a\n', null),
    'many #': ('myapp://${'#' * 100000}a\n', null),
    'many schemes': ('${'myapp://' * 12500}a\n', null),
  };

  cases.forEach((name, testCase) {
    test('parses $name in under a second', () {
      final (url, id) = testCase;
      final watch = Stopwatch()..start();
      final route = parser.parse(url);
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
      expect(route?.parameters['id'], id);
    });
  });
}
