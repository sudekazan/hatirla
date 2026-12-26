import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/stimuli/stimuli.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('library loads all sixteen sessions', () async {
    final lib = await StimulusLibrary.load(rootBundle);
    for (var i = 0; i <= 15; i++) {
      expect(lib.session(i).session, i);
    }
    final s3 = lib.session(3);
    expect(s3.choiceRt!.setId, 'v1-s03-choice_rt');
    expect(s3.choiceRt!.warmup, hasLength(2));
    expect(s3.choiceRt!.trials, hasLength(24));
    expect(s3.flanker!.setId, 'v1-s03-flanker');
    expect(s3.flanker!.warmup, hasLength(2));
    expect(s3.flanker!.trials, hasLength(32));
    expect(s3.raw['tasks'], contains('spatial_span'));
    final s15 = lib.session(15);
    expect(s15.choiceRt, isNull);
    expect(s15.flanker, isNull);
    expect(lib.session(0).choiceRt!.warmup, isEmpty);
    expect(() => lib.session(16), throwsArgumentError);
  });

  test('trial toJson matches stimulus format', () {
    const c = ChoiceRtTrial(side: Side.left, waitMs: 1300);
    expect(c.toJson(), {'side': 'left', 'wait_ms': 1300});
    expect(ChoiceRtTrial.fromJson(c.toJson()).side, Side.left);
    const f = FlankerTrial(target: Side.left, congruent: false, itiMs: 800);
    expect(f.toJson(), {'target': 'left', 'congruent': false, 'iti_ms': 800});
    final back = FlankerTrial.fromJson(f.toJson());
    expect((back.target, back.congruent, back.itiMs), (Side.left, false, 800));
    expect(Side.fromJson('right'), Side.right);
    expect(() => Side.fromJson('up'), throwsArgumentError);
  });

  test('library from maps keeps raw document', () {
    final lib = StimulusLibrary.fromMaps({
      2: {
        'version': 'v1',
        'session': 2,
        'tasks': {
          'choice_rt': {
            'set_id': 'v1-s02-choice_rt',
            'warmup': <Object?>[],
            'trials': [
              {'side': 'right', 'wait_ms': 900},
            ],
          },
        },
      },
    });
    final s = lib.session(2);
    expect(s.choiceRt!.trials.single.side, Side.right);
    expect(s.flanker, isNull);
    expect((s.raw['tasks']! as Map)['choice_rt'], isNotNull);
  });

  group('3b sets', () {
    late StimulusLibrary lib;
    setUpAll(() async => lib = await StimulusLibrary.load(rootBundle));

    test('parses object location of session 2', () {
      final o = lib.session(2).objectLocation!;
      expect(o.setId, 'v1-s02-object_location');
      expect(o.pairs, hasLength(8));
      expect((o.rows, o.cols), (4, 4));
      expect(o.studyOrder, hasLength(8));
      expect(o.immediateOrder, hasLength(8));
      expect(o.delayedOrder, hasLength(8));
      expect(o.cellOf('teapot'), 1);
      expect(() => o.cellOf('apple'), throwsArgumentError);
    });

    test('session 1 has no delayed order', () {
      expect(lib.session(1).objectLocation!.delayedOrder, isNull);
      expect(lib.session(1).objectLocation!.studyOrder, hasLength(8));
    });

    test('session 15 has only delayed order', () {
      final o = lib.session(15).objectLocation!;
      expect(o.studyOrder, isNull);
      expect(o.immediateOrder, isNull);
      expect(o.delayedOrder, hasLength(8));
    });

    test('parses spatial span of session 0', () {
      final s = lib.session(0).spatialSpan!;
      expect(s.setId, 'v1-s00-spatial_span');
      expect(s.layout, hasLength(9));
      expect(s.layout.first, const Offset(0.15, 0.10));
      expect(s.sequences, [
        [8, 7],
        [6, 8],
        [1, 7, 3],
      ]);
      expect(lib.session(2).spatialSpan!.sequences, hasLength(16));
    });

    test('session 15 has no other tasks', () {
      final s = lib.session(15);
      expect(s.flanker, isNull);
      expect(s.choiceRt, isNull);
      expect(s.spatialSpan, isNull);
    });
  });
}
