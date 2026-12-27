import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app.dart';
import 'package:hatirla/app_controller.dart';
import 'package:hatirla/audio/cue_player.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/researcher/record_counts_screen.dart';
import 'package:hatirla/researcher/researcher_menu.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_env.dart';
import '../support/fake_rt.dart';
import '../support/fake_server.dart';

void phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Future<T> real<T>(WidgetTester t, Future<T> Function() f) async =>
    (await t.runAsync(f)) as T;

final now = DateTime(2027, 1, 10, 9);

Future<AppEnv> enrolled(WidgetTester t, [FakeServer? server]) =>
    real(t, () async {
      final e = await AppEnv.create(server);
      e.fake.now = () => now.toUtc();
      await withClock(Clock.fixed(now), () => e.enroller.enroll('K7M4QX'));
      await withClock(Clock.fixed(now), e.app.start);
      return e;
    });

Future<void> showMenu(WidgetTester t, AppEnv e, {TimeOfDay? picked}) async {
  await t.pumpWidget(
    HatirlaApp(
      home: ResearcherMenu(
        app: e.app,
        deviceModel: 'Pixel 7',
        rt: ManualRtClock(),
        cues: RecordingCuePlayer(),
        pickTime: (_, _) async => picked,
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 100));
  await t.pump();
}

Future<void> tapAction(WidgetTester t, String key) async {
  await t.scrollUntilVisible(
    find.byKey(Key(key)),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pump();
  await t.tap(find.byKey(Key(key)));
  await t.pump(const Duration(milliseconds: 100));
  await t.pump();
}

void main() {
  testWidgets('changing daily time sets pending value and reschedules', (
    t,
  ) async {
    phone(t);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t);
      final before = e.reminders.calls;
      await showMenu(t, e, picked: const TimeOfDay(hour: 10, minute: 45));
      expect(find.text('09:30'), findsOneWidget);
      await tapAction(t, 'change-time');
      expect(await real(t, e.settings.getDailyTime), '10:45');
      expect(await real(t, e.settings.getPendingDailyTime), '10:45');
      expect(e.reminders.calls, before + 1);
      await t.scrollUntilVisible(
        find.text('10:45'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('10:45'), findsOneWidget);
    });
  });

  testWidgets('send now skips the retry wait and shows the last error', (
    t,
  ) async {
    phone(t);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t);
      await real(t, () async {
        final id = await e.sessions.startSession(
          index: 0,
          localDate: LocalDate(2027, 1, 10),
          startedAt: now.toUtc(),
          tzOffsetMinutes: 180,
          gapDays: null,
          appVersion: '0.1.0+1',
        );
        await e.sessions.finishSession(
          id,
          endedAt: now.toUtc(),
          completed: true,
        );
        e.fake.online = false;
        await e.uploader.runOnce(); // bekleme süresi kurulur
        e.fake.online = true;
      });
      await showMenu(t, e);
      expect(find.textContaining('network'), findsOneWidget);
      await tapAction(t, 'send-now');
      expect(e.fake.sessions, hasLength(1));
      expect((await real(t, e.sessions.syncSummary)).pending, 0);
      expect(find.textContaining('network'), findsNothing);
    });
  });

  testWidgets('failed sessions are listed with their code', (t) async {
    phone(t);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t);
      await real(t, () async {
        final id = await e.sessions.startSession(
          index: 4,
          localDate: LocalDate(2027, 1, 9),
          startedAt: DateTime.utc(2027, 1, 9, 7),
          tzOffsetMinutes: 180,
          gapDays: 1,
          appVersion: '0.1.0+1',
        );
        await e.sessions.finishSession(
          id,
          endedAt: DateTime.utc(2027, 1, 9, 7, 10),
          completed: true,
        );
        await e.sessions.markFailed(id, 'session_index_conflict');
      });
      await showMenu(t, e);
      expect(find.textContaining('session_index_conflict'), findsOneWidget);
      expect(find.textContaining('Oturum 4'), findsOneWidget);
      expect(find.text('Pixel 7'), findsOneWidget);
      expect(find.text('0.1.0+1'), findsOneWidget);
    });
  });

  testWidgets('retry failed sends them again', (t) async {
    phone(t);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t);
      await real(t, () async {
        final id = await e.sessions.startSession(
          index: 0,
          localDate: LocalDate(2027, 1, 9),
          startedAt: DateTime.utc(2027, 1, 9, 7),
          tzOffsetMinutes: 180,
          gapDays: null,
          appVersion: '0.1.0+1',
        );
        await e.sessions.finishSession(
          id,
          endedAt: DateTime.utc(2027, 1, 9, 7, 10),
          completed: true,
        );
        await e.sessions.markFailed(id, 'validation_error');
      });
      await showMenu(t, e);
      await tapAction(t, 'retry-failed');
      expect(e.fake.sessions, hasLength(1));
      expect(find.textContaining('validation_error'), findsNothing);
    });
  });

  testWidgets('session 0 button only when setup is needed', (t) async {
    phone(t);
    await withClock(Clock.fixed(now), () async {
      final fresh = await enrolled(t);
      await showMenu(t, fresh);
      expect(find.byKey(const Key('start-setup')), findsOneWidget);
      final moved = await enrolled(
        t,
        FakeServer(history: {0, 1, 2}, session1Date: '2027-01-08')
          ..status = 'active',
      );
      await showMenu(t, moved);
      expect(find.byKey(const Key('start-setup')), findsNothing);
    });
  });

  testWidgets('warnings for revoked device and required update', (t) async {
    phone(t);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t);
      await real(t, () async {
        await e.settings.setDeviceRevoked(true);
        await e.settings.setUpdateRequired(true);
      });
      await showMenu(t, e);
      expect(find.byKey(const Key('warn-revoked')), findsOneWidget);
      expect(find.byKey(const Key('warn-update')), findsOneWidget);
    });
  });

  testWidgets('notification permission can be requested from the menu', (
    t,
  ) async {
    phone(t);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t);
      final before = e.reminders.calls;
      await showMenu(t, e);
      await tapAction(t, 'notify-permission');
      expect(e.reminders.permissionRequests, 1);
      expect(e.reminders.calls, before + 1);
    });
  });

  testWidgets('reset enrollment asks first, then clears this phone', (t) async {
    phone(t);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t);
      await showMenu(t, e);
      await tapAction(t, 'reset-enrollment');
      expect(find.byKey(const Key('reset-confirm')), findsOneWidget);
      expect(await real(t, e.tokens.read), isNotNull);
      await t.tap(find.byKey(const Key('reset-confirm')));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump();
      expect(e.app.screen, AppScreen.enroll);
      expect(await real(t, e.tokens.read), isNull);
    });
  });

  testWidgets('reset enrollment is refused while sessions are unsent', (
    t,
  ) async {
    phone(t);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t);
      await real(t, () async {
        final id = await e.sessions.startSession(
          index: 0,
          localDate: LocalDate(2027, 1, 10),
          startedAt: now.toUtc(),
          tzOffsetMinutes: 180,
          gapDays: null,
          appVersion: '0.1.0+1',
        );
        await e.sessions.finishSession(
          id,
          endedAt: now.toUtc(),
          completed: true,
        );
      });
      e.fake.online = false;
      await showMenu(t, e);
      await tapAction(t, 'reset-enrollment');
      await t.tap(find.byKey(const Key('reset-confirm')));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump();
      expect(find.textContaining('gönderilmemiş'), findsOneWidget);
      expect(await real(t, e.tokens.read), isNotNull);
    });
  });

  testWidgets('timing check opens from the menu', (t) async {
    phone(t);
    final e = await enrolled(t);
    await showMenu(t, e);
    await tapAction(t, 'rt-validation');
    await t.pump();
    expect(find.byKey(const Key('task-start')), findsOneWidget);
  });

  testWidgets('last timing result opens from the menu', (t) async {
    phone(t);
    final e = await enrolled(t);
    await showMenu(t, e);
    await tapAction(t, 'rt-last-result');
    await t.pump();
    expect(find.byKey(const Key('rt-none')), findsOneWidget);
  });

  testWidgets('record counts open from the menu', (t) async {
    phone(t);
    await withClock(Clock.fixed(now), () async {
      final e = await enrolled(t);
      await showMenu(t, e);
      await tapAction(t, 'record-counts');
      await t.pumpAndSettle();
      expect(find.byType(RecordCountsScreen), findsOneWidget);
      expect(find.text('Henüz kayıt yok.'), findsOneWidget);
    });
  });
}
