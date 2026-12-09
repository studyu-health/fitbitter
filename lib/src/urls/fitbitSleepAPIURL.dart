import 'package:fitbitter/src/fitbitConnector.dart';
import 'package:fitbitter/src/urls/fitbitAPIURL.dart';
import 'package:fitbitter/src/utils/googleHealthTime.dart';

/// [FitbitSleepAPIURL] generates Google Health `sleep` list urls for
/// [FitbitSleepDataManager]. Sleep sessions are selected by the local date
/// they end on.
class FitbitSleepAPIURL extends FitbitAPIURL {
  FitbitSleepAPIURL(
      {required FitbitCredentials? fitbitCredentials, required String url})
      : super(url: url, fitbitCredentials: fitbitCredentials);

  /// Sleep sessions that end on [date].
  factory FitbitSleepAPIURL.day(
      {required FitbitCredentials fitbitCredentials, required DateTime date}) {
    return FitbitSleepAPIURL.dateRange(
        fitbitCredentials: fitbitCredentials, startDate: date, endDate: date);
  } // FitbitSleepAPIURL.day

  /// Sleep sessions that end from [startDate] to [endDate], both included.
  factory FitbitSleepAPIURL.dateRange(
      {required FitbitCredentials fitbitCredentials,
      required DateTime startDate,
      required DateTime endDate}) {
    final filter = 'sleep.interval.civil_end_time >= "${civilDate(startDate)}" AND '
        'sleep.interval.civil_end_time < "${civilDate(nextDay(endDate))}"';
    return FitbitSleepAPIURL(
      url: 'https://health.googleapis.com/v4/users/me/dataTypes/sleep/dataPoints'
          '?page_size=25&filter=${Uri.encodeComponent(filter)}',
      fitbitCredentials: fitbitCredentials,
    );
  } // FitbitSleepAPIURL.dateRange
} // FitbitSleepAPIURL
