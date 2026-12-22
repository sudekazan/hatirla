/// Sunucuya giden zaman: UTC, `Z` ekli ISO 8601.
String isoUtc(DateTime t) => t.toUtc().toIso8601String();

/// [local] anındaki yerel saat farkı (dakika).
int tzOffsetMinutes(DateTime local) => local.timeZoneOffset.inMinutes;
