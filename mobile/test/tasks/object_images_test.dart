import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/stimuli/stimuli.dart';
import 'package:hatirla/tasks/object_images.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every object in every session has an image', () async {
    final lib = await StimulusLibrary.load(rootBundle);
    final names = <String>{};
    for (var i = 0; i <= 15; i++) {
      for (final p in lib.session(i).objectLocation!.pairs) {
        names.add(p.object);
      }
    }
    expect(names, hasLength(12));
    expect(knownObjects.toSet(), names);
    for (final n in names) {
      expect(objectImage(n), 'assets/objects/$n.png');
      expect(File(objectImage(n)).existsSync(), isTrue, reason: n);
      final data = await rootBundle.load(objectImage(n));
      expect(data.lengthInBytes, greaterThan(100), reason: n);
    }
  });

  test('license file is present', () {
    expect(
      File('assets/objects/LICENSE').readAsStringSync(),
      contains('Apache License'),
    );
    expect(File('assets/objects/SOURCES.md').existsSync(), isTrue);
  });
}
