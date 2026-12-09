import 'package:fitbitter/src/data/fitbitActivityTimeseriesData.dart';
import 'package:fitbitter/src/data/fitbitData.dart';
import 'package:fitbitter/src/managers/fitbitDataManager.dart';
import 'package:fitbitter/src/urls/fitbitAPIURL.dart';
import 'package:fitbitter/src/utils/googleHealthTime.dart';

/// [FitbitActivityTimeseriesIntradayDataManager] fetches Google Health steps,
/// one value per minute.
class FitbitActivityTimeseriesIntradayDataManager extends FitbitDataManager {
  FitbitActivityTimeseriesIntradayDataManager(
      {required String clientID, required String clientSecret})
      : super(clientID: clientID, clientSecret: clientSecret);

  @override
  Future<List<FitbitData>> fetch(FitbitAPIURL fitbitUrl) async {
    final points = await getAllPages(fitbitUrl, 'dataPoints');
    return extract(points, fitbitUrl.fitbitCredentials!.userID);
  } // fetch

  /// Converts `steps` data points to [FitbitActivityTimeseriesData]. Google
  /// omits `count` for minutes with zero steps.
  static List<FitbitActivityTimeseriesData> extract(
      List<dynamic> dataPoints, String? userId) {
    return [
      for (final point in dataPoints)
        FitbitActivityTimeseriesData(
          userID: userId,
          dateOfMonitoring: localWallClock(
              point['steps']['interval']['startTime'],
              point['steps']['interval']['startUtcOffset'] as String?),
          type: 'steps',
          value: double.parse((point['steps']['count'] ?? '0').toString()),
        )
    ];
  } // extract
} // FitbitActivityTimeseriesIntradayDataManager
