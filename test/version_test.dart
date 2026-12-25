import 'dart:io';

import 'package:syzygy_core_flutter/syzygy_core_flutter.dart';
import 'package:test/test.dart';

void main() {
  test('version constant matches syzygy.yml and pubspec.yaml', () {
    for (final file in ['syzygy.yml', 'pubspec.yaml']) {
      final version = RegExp(
        r'^version:\s*(\S+)',
        multiLine: true,
      ).firstMatch(File(file).readAsStringSync())?.group(1);
      expect(SyzygyCore.version, version, reason: file);
    }
  });
}
