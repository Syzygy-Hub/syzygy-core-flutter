/// A navigable route with a path and parameters.
abstract class SyzygyRoute {
  /// The path component of this route (e.g. '/home').
  String get path;

  /// Parameters extracted from the route (e.g. path or query params).
  Map<String, String> get parameters;
}

/// A guard that can allow or deny navigation to a route.
abstract class RouteGuard {
  /// Returns true if navigation to [to] is allowed.
  bool canNavigate(SyzygyRoute to);
}

/// Manages a navigation stack with route guards.
///
/// Guards are evaluated in order; if any guard denies navigation,
/// the operation is rejected. A guard may read the router's state.
///
/// ```dart
/// final router = SyzygyRouter();
/// router.push(HomeRoute());
/// router.push(DetailRoute(id: '42'));
/// router.pop();
/// ```
class SyzygyRouter {
  final List<SyzygyRoute> _stack = [];
  final List<RouteGuard> _guards = [];

  /// The currently active route, or null if the stack is empty.
  SyzygyRoute? get currentRoute => _stack.isNotEmpty ? _stack.last : null;

  /// The number of routes currently on the stack.
  int get stackDepth => _stack.length;

  /// Pushes [route] onto the stack if all guards allow it.
  ///
  /// Returns true if the navigation succeeded.
  bool push(SyzygyRoute route) {
    if (!_checkGuards(route)) return false;
    _stack.add(route);
    return true;
  }

  /// Pops the top route from the stack.
  ///
  /// Returns the popped route, or null if the stack is empty.
  SyzygyRoute? pop() {
    if (_stack.isEmpty) return null;
    return _stack.removeLast();
  }

  /// Pops all routes except the first (root) route.
  void popToRoot() {
    if (_stack.length <= 1) return;
    final root = _stack.first;
    _stack.clear();
    _stack.add(root);
  }

  /// Replaces the top route with [route] if all guards allow it. On an empty
  /// stack the route is pushed.
  ///
  /// Returns true if the replacement succeeded.
  bool replace(SyzygyRoute route) {
    if (!_checkGuards(route)) return false;
    if (_stack.isNotEmpty) {
      _stack.removeLast();
    }
    _stack.add(route);
    return true;
  }

  /// Adds a [guard] that will be consulted on every navigation.
  void addGuard(RouteGuard guard) {
    _guards.add(guard);
  }

  bool _checkGuards(SyzygyRoute route) {
    for (final guard in List.of(_guards)) {
      if (!guard.canNavigate(route)) return false;
    }
    return true;
  }
}

/// Parses deep link URLs into [SyzygyRoute] instances using registered
/// patterns.
///
/// Patterns use `:param` syntax for path parameters. Matching rules:
/// - for custom schemes the authority is the first path segment, so
///   `myapp://host/user/42` matches `/host/user/:id`, unless the host is
///   listed in [ignoredHosts];
/// - for `http` and `https` the host is always dropped;
/// - query, fragment and trailing slashes are ignored;
/// - each segment is percent-decoded after splitting. A segment with a
///   malformed escape is kept as written.
///
/// ```dart
/// final parser = DeepLinkParser(ignoredHosts: ['host']);
/// parser.register('/user/:id', (params) => UserRoute(params['id']!));
/// final route = parser.parse('myapp://host/user/42');
/// ```
class DeepLinkParser {
  static final _absoluteUrl = RegExp(
    r'^([a-zA-Z][a-zA-Z0-9+.\-]*):(?://([^/]*))?(.*)$',
    dotAll: true,
  );

  final Set<String> _ignoredHosts;
  final List<_PatternEntry> _patterns = [];

  /// Creates a parser. [ignoredHosts] are custom-scheme hosts that are not
  /// treated as a path segment.
  DeepLinkParser({Iterable<String> ignoredHosts = const []})
      : _ignoredHosts = Set.of(ignoredHosts);

  /// Registers a URL [pattern] and a [routeFactory] to create a route
  /// from extracted parameters.
  void register(
    String pattern,
    SyzygyRoute Function(Map<String, String>) routeFactory,
  ) {
    _patterns.add(_PatternEntry(pattern, routeFactory));
  }

  /// Attempts to parse a [url] into a [SyzygyRoute].
  ///
  /// Returns null if no registered pattern matches.
  SyzygyRoute? parse(String url) {
    final segments = _segments(url);

    for (final entry in _patterns) {
      final params = entry.match(segments);
      if (params != null) {
        return entry.routeFactory(params);
      }
    }
    return null;
  }

  List<String> _segments(String url) {
    var path = url.split('#').first.split('?').first;
    var host = '';
    final match = _absoluteUrl.firstMatch(path);
    if (match != null) {
      final scheme = match.group(1)!.toLowerCase();
      if (scheme != 'http' && scheme != 'https') {
        host = _decode(match.group(2) ?? '');
      }
      path = match.group(3)!;
    }

    return [
      if (host.isNotEmpty && !_ignoredHosts.contains(host)) host,
      for (final s in path.split('/'))
        if (s.isNotEmpty) _decode(s),
    ];
  }

  static String _decode(String segment) {
    try {
      return Uri.decodeComponent(segment);
    } on ArgumentError {
      return segment; // Malformed percent escape.
    } on FormatException {
      return segment; // Escapes that are not valid UTF-8.
    }
  }
}

class _PatternEntry {
  final SyzygyRoute Function(Map<String, String>) routeFactory;
  final List<String> _segments;

  _PatternEntry(String pattern, this.routeFactory)
      : _segments = pattern.split('/').where((s) => s.isNotEmpty).toList();

  Map<String, String>? match(List<String> path) {
    if (path.length != _segments.length) return null;

    final params = <String, String>{};
    for (var i = 0; i < _segments.length; i++) {
      final segment = _segments[i];
      if (segment.startsWith(':')) {
        params[segment.substring(1)] = path[i];
      } else if (segment != path[i]) {
        return null;
      }
    }
    return params;
  }
}
