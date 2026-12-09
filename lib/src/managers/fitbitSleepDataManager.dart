import 'package:fitbitter/src/data/fitbitData.dart';
import 'package:fitbitter/src/data/fitbitSleepData.dart';
import 'package:fitbitter/src/managers/fitbitDataManager.dart';
import 'package:fitbitter/src/urls/fitbitAPIURL.dart';
import 'package:fitbitter/src/utils/googleHealthTime.dart';

/// [FitbitSleepDataManager] fetches Google Health sleep sessions and returns
/// the sleep stage of every 30 seconds, like the old Fitbit manager did.
class FitbitSleepDataManager extends FitbitDataManager {
  FitbitSleepDataManager(
      {required String clientID, required String clientSecret})
      : super(clientID: clientID, clientSecret: clientSecret);

  @override
  Future<List<FitbitData>> fetch(FitbitAPIURL fitbitUrl) async {
    final points = await getAllPages(fitbitUrl, 'dataPoints');
    return extract(points, fitbitUrl.fitbitCredentials!.userID);
  } // fetch

  /// Stage name used before: Google `AWAKE` is `wake`, the rest is lower case.
  static String _level(String type) =>
      type == 'AWAKE' ? 'wake' : type.toLowerCase();

  /// Converts `sleep` data points to [FitbitSleepData]. Sessions without
  /// `stages` (CLASSIC logs) give no entries.
  static List<FitbitSleepData> extract(List<dynamic> dataPoints, String? userId) {
    final result = <FitbitSleepData>[];
    for (final point in dataPoints) {
      final sleep = point['sleep'];
      final interval = sleep['interval'];
      final end = localWallClock(
          interval['endTime'], interval['endUtcOffset'] as String?);
      final dateOfSleep = DateTime(end.year, end.month, end.day);

      for (final stage in (sleep['stages'] as List? ?? const [])) {
        final start = localWallClock(
            stage['startTime'], stage['startUtcOffset'] as String?);
        final stageEnd =
            localWallClock(stage['endTime'], stage['endUtcOffset'] as String?);
        for (var t = start;
            t.isBefore(stageEnd);
            t = t.add(const Duration(seconds: 30))) {
          result.add(FitbitSleepData(
            userID: userId,
            entryDateTime: t,
            level: _level(stage['type'] as String),
            dateOfSleep: dateOfSleep,
          ));
        }
      }
    }
    return result;
  } // extract
} // FitbitSleepDataManager
