import 'package:fitbitter/src/fitbitConnector.dart';
import 'package:fitbitter/src/urls/fitbitAPIURL.dart';
import 'package:fitbitter/src/urls/fitbitActivityTimeseriesAPIURL.dart';
import 'package:fitbitter/src/utils/googleHealthTime.dart';

/// [FitbitActivityTimeseriesIntradayAPIURL] generates Google Health `steps`
/// list urls for [FitbitActivityTimeseriesIntradayDataManager]. Steps are
/// stored per minute, so the detail level is ignored.
class FitbitActivityTimeseriesIntradayAPIURL extends FitbitAPIURL {
  FitbitActivityTimeseriesIntradayAPIURL(
      {required FitbitCredentials? fitbitCredentials, required String url})
      : super(url: url, fitbitCredentials: fitbitCredentials);

  /// Steps of one local calendar day. Only [Resource.steps] is supported.
  factory FitbitActivityTimeseriesIntradayAPIURL.dayWithResource({
    required FitbitCredentials fitbitCredentials,
    required DateTime date,
    required Resource resource,
    IntradayDetailLevel? detailLevel,
  }) {
    if (resource != Resource.steps) {
      throw UnsupportedError(
          'Only Resource.steps is available through the Google Health API.');
    }
    final from = DateTime(date.year, date.month, date.day);
    final filter =
        'steps.interval.civil_start_time >= "${civilTimestamp(from)}" AND '
        'steps.interval.civil_start_time < "${civilTimestamp(nextDay(date))}"';
    return FitbitActivityTimeseriesIntradayAPIURL(
      url: 'https://health.googleapis.com/v4/users/me/dataTypes/steps/dataPoints'
          '?page_size=10000&filter=${Uri.encodeComponent(filter)}',
      fitbitCredentials: fitbitCredentials,
    );
  } // FitbitActivityTimeseriesIntradayAPIURL.dayWithResource
} // FitbitActivityTimeseriesIntradayAPIURL
