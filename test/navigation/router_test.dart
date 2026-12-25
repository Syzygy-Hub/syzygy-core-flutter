import 'package:test/test.dart';
import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';

class _TestRoute implements SyzygyRoute {
  @override
  final String path;
  @override
  final Map<String, String> parameters;
  _TestRoute(this.path, [this.parameters = const {}]);
}

class _BlockGuard implements RouteGuard {
  final String blockedPath;
  _BlockGuard(this.blockedPath);
  @override
  bool canNavigate(SyzygyRoute to) => to.path != blockedPath;
}

class _ReadingGuard implements RouteGuard {
  final SyzygyRouter router;
  _ReadingGuard(this.router);
  @override
  bool canNavigate(SyzygyRoute to) {
    router.addGuard(_BlockGuard('/never'));
    return router.stackDepth > 0 && router.currentRoute != null;
  }
}

void main() {
  group('SyzygyRouter', () {
    test('push and pop routes', () {
      final router = SyzygyRouter();
      router.push(_TestRoute('/a'));
      router.push(_TestRoute('/b'));
      expect(router.stackDepth, 2);
      expect(router.currentRoute?.path, '/b');
      final popped = router.pop();
      expect(popped?.path, '/b');
      expect(router.currentRoute?.path, '/a');
    });

    test('guard blocks navigation', () {
      final router = SyzygyRouter();
      router.addGuard(_BlockGuard('/secret'));
      expect(router.push(_TestRoute('/secret')), isFalse);
      expect(router.stackDepth, 0);
      expect(router.push(_TestRoute('/public')), isTrue);
      expect(router.stackDepth, 1);
    });

    test('replace replaces top route', () {
      final router = SyzygyRouter();
      router.push(_TestRoute('/a'));
      router.replace(_TestRoute('/b'));
      expect(router.stackDepth, 1);
      expect(router.currentRoute?.path, '/b');
    });

    test('replace on empty stack pushes route with depth 1', () {
      final router = SyzygyRouter();
      expect(router.replace(_TestRoute('/a')), isTrue);
      expect(router.stackDepth, 1);
      expect(router.currentRoute?.path, '/a');
    });

    test('popToRoot keeps only root', () {
      final router = SyzygyRouter();
      router.push(_TestRoute('/root'));
      router.push(_TestRoute('/a'));
      router.push(_TestRoute('/b'));
      router.popToRoot();
      expect(router.stackDepth, 1);
      expect(router.currentRoute?.path, '/root');
    });

    test('a guard may read router state and add guards', () {
      final router = SyzygyRouter()..push(_TestRoute('/a'));
      router.addGuard(_ReadingGuard(router));
      expect(router.push(_TestRoute('/b')), isTrue);
      expect(router.replace(_TestRoute('/c')), isTrue);
      expect(router.stackDepth, 2);
      expect(router.currentRoute?.path, '/c');
    });
  });

  group('DeepLinkParser', () {
    DeepLinkParser parser(
      String pattern, {
      List<String> ignoredHosts = const [],
    }) =>
        DeepLinkParser(ignoredHosts: ignoredHosts)
          ..register(pattern, (params) => _TestRoute(pattern, params));

    String? id(DeepLinkParser p, String url) => p.parse(url)?.parameters['id'];

    test('matches the shared /user/:id cases', () {
      final p = parser('/user/:id');
      expect(id(p, 'https://ex.com/user/42?ref=x#a'), '42');
      expect(id(p, 'HTTP://ex.com:8080/user/42'), '42');
      expect(id(p, '/user/42?ref=x'), '42');
      expect(id(p, '/user/42/'), '42');
      expect(id(p, '/user/42#top'), '42');
      expect(id(p, '/user/a%20b'), 'a b');
      expect(p.parse('/other'), isNull);
    });

    test('the custom scheme authority is the first segment', () {
      expect(id(parser('/user/:id'), 'myapp://user/42'), '42');
      expect(parser('/user/:id').parse('myapp://host/user/42'), isNull);
      expect(parser('/user/:id').parse('https://user/42'), isNull);
      expect(id(parser('/host/user/:id'), 'myapp://host/user/42'), '42');
      expect(id(parser('/user/:id'), 'myapp:///user/42'), '42');
    });

    test('ignored hosts are dropped', () {
      final p = parser('/user/:id', ignoredHosts: ['host']);
      expect(id(p, 'myapp://host/user/42'), '42');
      expect(id(p, 'myapp:///user/7'), '7');
    });

    test('decodes each segment after splitting', () {
      expect(id(parser('/user/:id'), '/user/a%2Fb'), 'a/b');
    });

    test('a malformed escape is kept as written', () {
      final p = parser('/user/:id');
      expect(id(p, '/user/100%'), '100%');
      expect(id(p, '/user/%zz'), '%zz');
      expect(id(p, '/user/%ff'), '%ff');
    });

    test('braces are literal text, not parameters', () {
      expect(parser('/user/{id}').parse('/user/42'), isNull);
    });
  });
}
