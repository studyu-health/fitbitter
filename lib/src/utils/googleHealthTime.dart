import 'package:intl/intl.dart';

final _civilTimestamp = DateFormat("yyyy-MM-dd'T'HH:mm:ss");
final _civilDate = DateFormat('yyyy-MM-dd');

/// 'yyyy-MM-ddTHH:mm:ss', the civil (local wall-clock) format of Google Health filters.
String civilTimestamp(DateTime date) => _civilTimestamp.format(date);

/// 'yyyy-MM-dd'.
String civilDate(DateTime date) => _civilDate.format(date);

/// The local wall-clock time of a Google Health UTC timestamp, as a plain
/// [DateTime] without time zone. [utcOffset] is a duration such as '-14400s'.
DateTime localWallClock(String utcTime, String? utcOffset) {
  final seconds =
      (double.tryParse((utcOffset ?? '0s').replaceAll('s', '')) ?? 0).round();
  final t = DateTime.parse(utcTime).toUtc().add(Duration(seconds: seconds));
  return DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second);
}

/// The next calendar day at 00:00. Unlike adding 24 hours it ignores DST.
DateTime nextDay(DateTime date) => DateTime(date.year, date.month, date.day + 1);
