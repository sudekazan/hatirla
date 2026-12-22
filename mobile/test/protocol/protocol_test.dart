import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/protocol/protocol.dart';

final d = LocalDate.parse;

SessionRecord r(
  int i,
  String date, {
  bool completed = true,
  bool finalized = true,
}) => SessionRecord(
  id: 's$i-$date',
  index: i,
  localDate: d(date),
  completed: completed,
  finalized: finalized,
);

ProtocolState state({
  required LocalDate today,
  required List<SessionRecord> local,
  Set<int> serverIndices = const {},
  LocalDate? session1Date,
  ParticipantStatus status = ParticipantStatus.active,
}) => computeProtocolState(
  today: today,
  local: local,
  serverIndices: serverIndices,
  session1Date: session1Date,
  status: status,
);

/// 0..[last] arası oturumlar, oturum 0 [start]'ta, her biri bir gün arayla.
List<SessionRecord> daily(LocalDate start, int last) => [
  for (var i = 0; i <= last; i++) r(i, start.addDays(i).toIso()),
];

void main() {
  test('no session 0 needs setup', () {
    expect(state(today: d('2027-01-05'), local: []), isA<NeedsSetup>());
  });

  test('session 0 today means done today', () {
    expect(
      state(today: d('2027-01-05'), local: [r(0, '2027-01-05')]),
      isA<DoneToday>(),
    );
  });

  test('day after session 0 starts session 1 with gap 1', () {
    final s = state(
      today: d('2027-01-06'),
      local: [r(0, '2027-01-05')],
    ) as StartSession;
    expect((s.index, s.gapDays), (1, 1));
  });

  test('missed day shifts index and records gap', () {
    final s = state(
      today: d('2027-01-09'),
      local: [r(0, '2027-01-05'), r(1, '2027-01-06')],
      session1Date: d('2027-01-06'),
    ) as StartSession;
    expect((s.index, s.gapDays), (2, 3));
  });

  test('unfinished session today resumes', () {
    final local = [
      r(0, '2027-01-05'),
      r(1, '2027-01-06', completed: false, finalized: false),
    ];
    final s = state(today: d('2027-01-06'), local: local);
    expect(s, isA<ResumeSession>());
    expect(((s as ResumeSession).id, s.index), (local[1].id, 1));
  });

  test(
    'unfinished session from yesterday is finalized and its index is used',
    () {
      final local = [
        r(0, '2027-01-05'),
        r(1, '2027-01-06', completed: false, finalized: false),
      ];
      expect(sessionsToFinalize(d('2027-01-07'), local), [local[1].id]);
      expect(
        (state(today: d('2027-01-07'), local: local) as StartSession).index,
        2,
      );
    },
  );

  test('unfinished session today is not finalized', () {
    final local = [
      r(0, '2027-01-05'),
      r(1, '2027-01-06', completed: false, finalized: false),
    ];
    expect(sessionsToFinalize(d('2027-01-06'), local), isEmpty);
  });

  test('day 21 still allowed, day 22 expired', () {
    final local = [r(0, '2027-01-05'), r(1, '2027-01-06'), r(2, '2027-01-07')];
    expect(
      state(
        today: d('2027-01-26'),
        local: local,
        session1Date: d('2027-01-06'),
      ),
      isA<StartSession>(),
    );
    expect(
      state(
        today: d('2027-01-27'),
        local: local,
        session1Date: d('2027-01-06'),
      ),
      isA<Expired>(),
    );
  });

  test('expiry uses local session 1 date when server date is missing', () {
    final local = [r(0, '2027-01-05'), r(1, '2027-01-06'), r(2, '2027-01-07')];
    expect(state(today: d('2027-01-27'), local: local), isA<Expired>());
  });

  test('session 15 offered after 14 even past day 21', () {
    final local = daily(d('2027-01-05'), 14);
    final s = state(
      today: d('2027-01-06').addDays(25),
      local: local,
      session1Date: d('2027-01-06'),
    );
    expect(s, isA<StartSession>().having((s) => s.index, 'index', 15));
  });

  test('after 15 finished', () {
    final local = daily(d('2027-01-05'), 15);
    expect(
      state(
        today: d('2027-01-25'),
        local: local,
        session1Date: d('2027-01-06'),
      ),
      isA<Finished>(),
    );
  });

  test('reenrolled phone continues from server indices', () {
    final s = state(
      today: d('2027-01-20'),
      local: [],
      serverIndices: {0, 1, 2, 3, 4, 5},
      session1Date: d('2027-01-10'),
    ) as StartSession;
    expect((s.index, s.gapDays), (6, null));
  });

  test('clock moved back blocks new session', () {
    expect(
      state(
        today: d('2027-01-09'),
        local: [r(0, '2027-01-05'), r(1, '2027-01-10')],
      ),
      isA<DoneToday>(),
    );
  });

  test('withdrawn wins', () {
    expect(
      state(
        today: d('2027-01-06'),
        local: [],
        status: ParticipantStatus.withdrawn,
      ),
      isA<Withdrawn>(),
    );
  });

  test('server completed and expired statuses', () {
    expect(
      state(
        today: d('2027-01-06'),
        local: [],
        status: ParticipantStatus.completed,
      ),
      isA<Finished>(),
    );
    expect(
      state(
        today: d('2027-01-06'),
        local: [],
        status: ParticipantStatus.expired,
      ),
      isA<Expired>(),
    );
  });

  test('dailyDoneCount ignores 0 and 15', () {
    expect(
      dailyDoneCount([r(0, '2027-01-05'), r(1, '2027-01-06')], {1, 2, 15}),
      2,
    );
  });

  test('effectiveSession1Date prefers server value', () {
    expect(
      effectiveSession1Date(
        server: d('2027-01-07'),
        local: [r(0, '2027-01-05'), r(1, '2027-01-06')],
      ),
      d('2027-01-07'),
    );
  });

  test('effectiveSession1Date falls back to local session 1', () {
    expect(
      effectiveSession1Date(
        server: null,
        local: [r(0, '2027-01-05'), r(1, '2027-01-06')],
      ),
      d('2027-01-06'),
    );
    expect(
      effectiveSession1Date(server: null, local: [r(0, '2027-01-05')]),
      isNull,
    );
  });

  test('parseStatus', () {
    expect(parseStatus('active'), ParticipantStatus.active);
    expect(() => parseStatus('nope'), throwsArgumentError);
  });
}
