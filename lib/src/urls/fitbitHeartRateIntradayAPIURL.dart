import 'package:fitbitter/src/fitbitConnector.dart';
import 'package:fitbitter/src/urls/fitbitAPIURL.dart';
import 'package:fitbitter/src/utils/googleHealthTime.dart';

/// [FitbitHeartRateIntradayAPIURL] generates Google Health `heart-rate` list
/// urls for [FitbitHeartRateIntradayDataManager]. Samples are stored per second;
/// the manager averages them to [detailLevel].
class FitbitHeartRateIntradayAPIURL extends FitbitAPIURL {
  /// The detail level the manager averages the samples to.
  final IntradayDetailLevel detailLevel;

  FitbitHeartRateIntradayAPIURL({
    required FitbitCredentials? fitbitCredentials,
    required String url,
    this.detailLevel = IntradayDetailLevel.ONE_MINUTE,
  }) : super(url: url, fitbitCredentials: fitbitCredentials);

  /// Samples of one local calendar day.
  factory FitbitHeartRateIntradayAPIURL.dayAndDetailLevel({
    required FitbitCredentials fitbitCredentials,
    required DateTime date,
    required IntradayDetailLevel intradayDetailLevel,
  }) {
    return FitbitHeartRateIntradayAPIURL.dateRangeAndDetailLevel(
      fitbitCredentials: fitbitCredentials,
      startDate: date,
      endDate: date,
      intradayDetailLevel: intradayDetailLevel,
    );
  } // FitbitHeartRateIntradayAPIURL.dayAndDetailLevel

  /// Samples from the start of [startDate] to the end of [endDate] (local days).
  factory FitbitHeartRateIntradayAPIURL.dateRangeAndDetailLevel({
    required FitbitCredentials fitbitCredentials,
    required DateTime startDate,
    required DateTime endDate,
    required IntradayDetailLevel intradayDetailLevel,
  }) {
    final from = DateTime(startDate.year, startDate.month, startDate.day);
    final filter =
        'heart_rate.sample_time.civil_time >= "${civilTimestamp(from)}" AND '
        'heart_rate.sample_time.civil_time < "${civilTimestamp(nextDay(endDate))}"';
    return FitbitHeartRateIntradayAPIURL(
      url: 'https://health.googleapis.com/v4/users/me/dataTypes/heart-rate/dataPoints'
          '?page_size=10000&filter=${Uri.encodeComponent(filter)}',
      fitbitCredentials: fitbitCredentials,
      detailLevel: intradayDetailLevel,
    );
  } // FitbitHeartRateIntradayAPIURL.dateRangeAndDetailLevel
} // FitbitHeartRateIntradayAPIURL
