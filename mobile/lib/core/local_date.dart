/// Saat ve saat diliminden bağımsız takvim günü.
class LocalDate implements Comparable<LocalDate> {
  LocalDate(this.year, this.month, this.day);

  factory LocalDate.fromDateTime(DateTime local) =>
      LocalDate(local.year, local.month, local.day);

  /// `YYYY-MM-DD` biçimini okur.
  factory LocalDate.parse(String iso) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso);
    if (m == null) throw FormatException('Geçersiz tarih', iso);
    final date = LocalDate(
      int.parse(m[1]!),
      int.parse(m[2]!),
      int.parse(m[3]!),
    );
    if (date.toIso() != iso) throw FormatException('Geçersiz tarih', iso);
    return date;
  }

  final int year;
  final int month;
  final int day;

  DateTime get _utc => DateTime.utc(year, month, day);

  String toIso() {
    final n = _utc;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year.toString().padLeft(4, '0')}-${two(n.month)}-${two(n.day)}';
  }

  /// [other] bu günden kaç takvim günü sonra (önceyse eksi).
  int daysUntil(LocalDate other) => other._utc.difference(_utc).inDays;

  LocalDate addDays(int n) =>
      LocalDate.fromDateTime(_utc.add(Duration(days: n)));

  @override
  int compareTo(LocalDate other) => _utc.compareTo(other._utc);

  bool operator <(LocalDate other) => compareTo(other) < 0;
  bool operator >(LocalDate other) => compareTo(other) > 0;
  bool operator <=(LocalDate other) => compareTo(other) <= 0;
  bool operator >=(LocalDate other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) => other is LocalDate && compareTo(other) == 0;

  @override
  int get hashCode => _utc.hashCode;

  @override
  String toString() => toIso();
}
