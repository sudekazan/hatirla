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

  test('every tone has an asset file', () {
    for (final t in Tone.values) {
      expect(File('assets/${t.assetPath}').existsSync(), isTrue, reason: t.id);
    }
    expect(Tone.correct.assetPath, 'audio/tone_correct.wav');
  });

  test('new 3b cues exist', () {
    expect(
      [
        Cue.objectIntro,
        Cue.objectFinal,
        Cue.objectStudy,
        Cue.objectRecall,
        Cue.spanIntro,
        Cue.spanYourTurn,
        Cue.objectLong,
        Cue.flankerLong,
        Cue.choiceLong,
        Cue.spanLong,
      ].map((c) => c.id),
      [
        'object_intro',
        'object_final',
        'object_study',
        'object_recall',
        'span_intro',
        'span_your_turn',
        'object_long',
        'flanker_long',
        'choice_long',
        'span_long',
      ],
    );
  });

  test('recording player keeps tones apart', () async {
    final p = RecordingCuePlayer();
    await p.playTone(Tone.correct);
    expect(p.tones, [Tone.correct]);
    expect(p.played, isEmpty);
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
