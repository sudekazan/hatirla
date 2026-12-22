import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/audio/cues.dart';

void main() {
  test('every cue has a text line and an asset file', () {
    final lines = File('assets/audio/metinler.tr.txt')
        .readAsLinesSync()
        .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
        .map((l) => l.split('\t').first)
        .toSet();
    for (final c in Cue.values) {
      expect(lines, contains(c.id));
      expect(File('assets/${c.assetPath}').existsSync(), isTrue, reason: c.id);
    }
    expect(lines, hasLength(Cue.values.length));
  });

  test('ids are snake case', () {
    expect(Cue.homeStart.id, 'home_start');
    expect(Cue.contactResearcher.id, 'contact_researcher');
    expect(Cue.qSleep.assetPath, 'audio/q_sleep.wav');
  });

  test('recording player keeps order', () async {
    final p = RecordingCuePlayer();
    await p.play(Cue.qSleep);
    await p.play(Cue.qFatigue);
    await p.stop();
    expect(p.played, [Cue.qSleep, Cue.qFatigue]);
    expect(p.stops, 1);
  });
}
