import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/stimuli/stimuli.dart';
import 'package:hatirla/tasks/daily_tasks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late StimulusLibrary lib;
  setUpAll(() async => lib = await StimulusLibrary.load(rootBundle));

  test('sessions 0 to 14 have four tasks in order', () {
    for (var i = 0; i <= 14; i++) {
      expect(dailyTasks(lib, i).map((t) => t.task), [
        'object_location',
        'flanker',
        'choice_rt',
        'spatial_span',
      ], reason: 'oturum $i');
    }
  });

  test('session 15 has only object location', () {
    expect(dailyTasks(lib, 15).map((t) => t.task), ['object_location']);
  });

  test('other indexes have no tasks', () {
    expect(dailyTasks(lib, -1), isEmpty);
    expect(dailyTasks(lib, 16), isEmpty);
  });
}
