import 'package:fitbitter/src/data/fitbitData.dart';
import 'package:fitbitter/src/data/fitbitHeartRateIntradayData.dart';
import 'package:fitbitter/src/managers/fitbitDataManager.dart';
import 'package:fitbitter/src/urls/fitbitAPIURL.dart';
import 'package:fitbitter/src/urls/fitbitHeartRateIntradayAPIURL.dart';
import 'package:fitbitter/src/utils/googleHealthTime.dart';

/// [FitbitHeartRateIntradayDataManager] fetches Google Health heart rate
/// samples and averages them to the detail level of the url.
class FitbitHeartRateIntradayDataManager extends FitbitDataManager {
  FitbitHeartRateIntradayDataManager(
      {required String clientID, required String clientSecret})
      : super(clientID: clientID, clientSecret: clientSecret);

  @override
  Future<List<FitbitData>> fetch(FitbitAPIURL fitbitUrl) async {
    final points = await getAllPages(fitbitUrl, 'dataPoints');
    final level = fitbitUrl is FitbitHeartRateIntradayAPIURL
        ? fitbitUrl.detailLevel
        : IntradayDetailLevel.ONE_MINUTE;
    return extract(points, fitbitUrl.fitbitCredentials!.userID, level);
  } // fetch

  /// Converts `heart-rate` data points to [FitbitHeartRateIntradayData].
  static List<FitbitHeartRateIntradayData> extract(
      List<dynamic> dataPoints, String? userId, IntradayDetailLevel level) {
    final minutes = switch (level) {
      IntradayDetailLevel.ONE_SECOND => 0,
      IntradayDetailLevel.ONE_MINUTE => 1,
      IntradayDetailLevel.FIVE_MINUTES => 5,
      IntradayDetailLevel.FIFTEEN_MINUTES => 15,
    };
    final buckets = <DateTime, List<double>>{};
    for (final point in dataPoints) {
      final heartRate = point['heartRate'];
      final sample = heartRate['sampleTime'];
      final time =
          localWallClock(sample['physicalTime'], sample['utcOffset'] as String?);
      final key = minutes == 0
          ? time
          : DateTime(time.year, time.month, time.day, time.hour,
              time.minute - time.minute % minutes);
      buckets
          .putIfAbsent(key, () => [])
          .add(double.parse(heartRate['beatsPerMinute'].toString()));
    }
    final keys = buckets.keys.toList()..sort();
    return [
      for (final key in keys)
        FitbitHeartRateIntradayData(
          userID: userId,
          dateOfMonitoring: key,
          value: (buckets[key]!.reduce((a, b) => a + b) / buckets[key]!.length)
              .roundToDouble(),
        )
    ];
  } // extract
} // FitbitHeartRateIntradayDataManager
