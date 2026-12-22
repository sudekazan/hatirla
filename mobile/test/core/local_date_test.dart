import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/core/time.dart';

void main() {
  test('daysUntil ignores DST and month ends', () {
    expect(LocalDate(2027, 3, 27).daysUntil(LocalDate(2027, 4, 2)), 6);
    expect(LocalDate(2026, 12, 31).daysUntil(LocalDate(2027, 1, 1)), 1);
  });

  test(
    'iso round trip',
    () => expect(LocalDate.parse('2027-01-05').toIso(), '2027-01-05'),
  );

  test(
    'isoUtc ends with Z',
    () => expect(
      isoUtc(DateTime.utc(2027, 1, 5, 10)),
      '2027-01-05T10:00:00.000Z',
    ),
  );

  test('isoUtc converts local time to UTC', () {
    final local = DateTime(2027, 1, 5, 10);
    expect(isoUtc(local), local.toUtc().toIso8601String());
    expect(isoUtc(local), endsWith('Z'));
  });

  test('addDays and comparisons', () {
    final a = LocalDate(2027, 1, 31);
    expect(a.addDays(1), LocalDate(2027, 2, 1));
    expect(a < a.addDays(1), isTrue);
    expect(a.addDays(-1) > a, isFalse);
    expect(LocalDate.fromDateTime(DateTime(2027, 1, 31, 23, 59)), a);
  });

  test('tzOffsetMinutes matches DateTime.timeZoneOffset', () {
    final t = DateTime(2027, 1, 5, 10);
    expect(tzOffsetMinutes(t), t.timeZoneOffset.inMinutes);
  });
}
