import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:fitbitter/fitbitter.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  FakeAdapter(this.handler);

  static ResponseBody json(Object body, [int status = 200]) =>
      ResponseBody.fromString(jsonEncode(body), status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<List<int>>? requestStream, Future<void>? cancelFuture) {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

FitbitCredentials creds() => FitbitCredentials(
    userID: 'u1', fitbitAccessToken: 'old-access', fitbitRefreshToken: 'r1');

void useAdapter(FakeAdapter adapter) {
  FitbitConnector.dio = Dio()..httpClientAdapter = adapter;
}

void main() {
  group('urls', () {
    test('no url points to the legacy Fitbit hosts', () {
      final c = creds();
      final day = DateTime(2026, 3, 4);
      final urls = [
        FitbitAuthAPIURL.authorizeForm(
            redirectUri: 'https://app.studyu.health/fitbit/auth',
            clientID: 'id',
            scopeList: FitbitAuthScope.values),
        FitbitAuthAPIURL.authorize(redirectUri: 'x', code: 'c'),
        FitbitAuthAPIURL.refreshToken(
            fitbitCredentials: c, clientID: 'id', clientSecret: 's'),
        FitbitAuthAPIURL.unauthorize(fitbitAccessToken: 't'),
        FitbitAuthAPIURL.isTokenValid(fitbitAccessToken: 't'),
        FitbitHeartRateIntradayAPIURL.dayAndDetailLevel(
            fitbitCredentials: c,
            date: day,
            intradayDetailLevel: IntradayDetailLevel.ONE_MINUTE),
        FitbitSleepAPIURL.dateRange(
            fitbitCredentials: c, startDate: day, endDate: day),
        FitbitActivityTimeseriesIntradayAPIURL.dayWithResource(
            fitbitCredentials: c, date: day, resource: Resource.steps),
      ];
      for (final u in urls) {
        expect(u.url, isNot(contains('fitbit.com')));
        expect(u.url, startsWith('https://'));
      }
    });

    test('consent url asks for offline access and the mapped scopes', () {
      final url = FitbitAuthAPIURL.authorizeForm(
        redirectUri: 'https://app.studyu.health/fitbit/auth',
        clientID: 'id',
        scopeList: [
          FitbitAuthScope.ACTIVITY,
          FitbitAuthScope.HEART_RATE,
          FitbitAuthScope.SLEEP,
          FitbitAuthScope.WEIGHT,
        ],
      );
      final uri = Uri.parse(url.url);
      expect(uri.host, 'accounts.google.com');
      expect(uri.queryParameters['access_type'], 'offline');
      expect(uri.queryParameters['prompt'], 'consent');
      expect(uri.queryParameters['redirect_uri'],
          'https://app.studyu.health/fitbit/auth');
      // WEIGHT and HEART_RATE share a scope, so it appears once.
      expect(uri.queryParameters['scope']!.split(' '), [
        'https://www.googleapis.com/auth/googlehealth.activity_and_fitness.readonly',
        'https://www.googleapis.com/auth/googlehealth.health_metrics_and_measurements.readonly',
        'https://www.googleapis.com/auth/googlehealth.sleep.readonly',
      ]);
    });

    test('steps url filters one local day', () {
      final url = FitbitActivityTimeseriesIntradayAPIURL.dayWithResource(
          fitbitCredentials: creds(),
          date: DateTime(2026, 3, 4, 13),
          resource: Resource.steps);
      final filter = Uri.parse(url.url).queryParameters['filter'];
      expect(
          filter,
          'steps.interval.civil_start_time >= "2026-03-04T00:00:00" AND '
          'steps.interval.civil_start_time < "2026-03-05T00:00:00"');
    });

    test('other resources are not available', () {
      expect(
          () => FitbitActivityTimeseriesIntradayAPIURL.dayWithResource(
              fitbitCredentials: creds(),
              date: DateTime(2026, 3, 4),
              resource: Resource.calories),
          throwsUnsupportedError);
    });
  });

  group('extract', () {
    test('steps use local wall-clock time and treat a missing count as 0', () {
      final steps = FitbitActivityTimeseriesIntradayDataManager.extract([
        {
          'steps': {
            'interval': {
              'startTime': '2026-03-04T07:05:00Z',
              'startUtcOffset': '3600s'
            },
            'count': '40'
          }
        },
        {
          'steps': {
            'interval': {
              'startTime': '2026-03-04T07:06:00Z',
              'startUtcOffset': '3600s'
            }
          }
        },
      ], 'u1');
      expect(steps.map((s) => s.dateOfMonitoring), [
        DateTime(2026, 3, 4, 8, 5),
        DateTime(2026, 3, 4, 8, 6),
      ]);
      expect(steps.map((s) => s.value), [40, 0]);
      expect(steps.first.type, 'steps');
    });

    test('heart rate samples are averaged per minute and sorted', () {
      Map<String, dynamic> sample(String time, String bpm) => {
            'heartRate': {
              'sampleTime': {'physicalTime': time, 'utcOffset': '0s'},
              'beatsPerMinute': bpm
            }
          };
      final heart = FitbitHeartRateIntradayDataManager.extract([
        sample('2026-04-20T08:01:30Z', '80'),
        sample('2026-04-20T08:00:10Z', '70'),
        sample('2026-04-20T08:00:50Z', '75'),
      ], 'u1', IntradayDetailLevel.ONE_MINUTE);
      expect(heart.map((h) => h.dateOfMonitoring),
          [DateTime(2026, 4, 20, 8, 0), DateTime(2026, 4, 20, 8, 1)]);
      expect(heart.map((h) => h.value), [73, 80]); // 72.5 rounds to 73
    });

    test('heart rate five-minute level groups minutes', () {
      Map<String, dynamic> sample(String time, String bpm) => {
            'heartRate': {
              'sampleTime': {'physicalTime': time, 'utcOffset': '0s'},
              'beatsPerMinute': bpm
            }
          };
      final heart = FitbitHeartRateIntradayDataManager.extract([
        sample('2026-04-20T08:01:00Z', '60'),
        sample('2026-04-20T08:04:00Z', '80'),
        sample('2026-04-20T08:05:00Z', '90'),
      ], 'u1', IntradayDetailLevel.FIVE_MINUTES);
      expect(heart.map((h) => h.dateOfMonitoring),
          [DateTime(2026, 4, 20, 8, 0), DateTime(2026, 4, 20, 8, 5)]);
      expect(heart.map((h) => h.value), [70, 90]);
    });

    test('sleep stages become 30 second entries with the old level names', () {
      final sleep = FitbitSleepDataManager.extract([
        {
          'sleep': {
            'interval': {
              'startTime': '2026-03-03T20:57:30Z',
              'endTime': '2026-03-04T04:41:30Z',
              'endUtcOffset': '0s'
            },
            'type': 'STAGES',
            'stages': [
              {
                'startTime': '2026-03-03T20:57:30Z',
                'startUtcOffset': '0s',
                'endTime': '2026-03-03T20:59:30Z',
                'endUtcOffset': '0s',
                'type': 'AWAKE'
              },
              {
                'startTime': '2026-03-03T20:59:30Z',
                'startUtcOffset': '0s',
                'endTime': '2026-03-03T21:00:30Z',
                'endUtcOffset': '0s',
                'type': 'REM'
              },
            ],
          }
        }
      ], 'u1');
      expect(sleep, hasLength(6));
      expect(sleep.map((s) => s.level),
          ['wake', 'wake', 'wake', 'wake', 'rem', 'rem']);
      expect(sleep.first.entryDateTime, DateTime(2026, 3, 3, 20, 57, 30));
      expect(sleep.last.entryDateTime, DateTime(2026, 3, 3, 21, 0));
      expect(sleep.every((s) => s.dateOfSleep == DateTime(2026, 3, 4)), isTrue);
    });

    test('sleep without stages gives no entries', () {
      expect(
          FitbitSleepDataManager.extract([
            {
              'sleep': {
                'interval': {
                  'endTime': '2026-03-04T04:41:30Z',
                  'endUtcOffset': '0s'
                },
                'type': 'CLASSIC'
              }
            }
          ], 'u1'),
          isEmpty);
    });
  });

  group('connector', () {
    test('refreshToken keeps the old refresh token', () async {
      final adapter = FakeAdapter((o) async => FakeAdapter.json(
          {'access_token': 'new-access', 'expires_in': 3599}));
      useAdapter(adapter);

      final result = await FitbitConnector.refreshToken(
          clientID: 'id', clientSecret: 's', fitbitCredentials: creds());

      expect(result.fitbitAccessToken, 'new-access');
      expect(result.fitbitRefreshToken, 'r1');
      expect(adapter.requests.single.uri.toString(),
          'https://oauth2.googleapis.com/token');
      expect(adapter.requests.single.data, contains('grant_type=refresh_token'));
    });

    test('isTokenValid is false for an invalid token and true otherwise',
        () async {
      useAdapter(FakeAdapter((o) async => FakeAdapter.json(
          {'error': 'invalid_token'}, 400)));
      expect(await FitbitConnector.isTokenValid(fitbitCredentials: creds()),
          isFalse);

      useAdapter(FakeAdapter((o) async => FakeAdapter.json({'expires_in': '3000'})));
      expect(await FitbitConnector.isTokenValid(fitbitCredentials: creds()),
          isTrue);
    });
  });

  group('data manager', () {
    test('follows nextPageToken until the last page', () async {
      final adapter = FakeAdapter((o) async {
        final token = o.uri.queryParameters['page_token'];
        return FakeAdapter.json(token == null
            ? {'dataPoints': [1, 2], 'nextPageToken': 'p2'}
            : {'dataPoints': [3], 'nextPageToken': ''});
      });
      useAdapter(adapter);
      final url = FitbitSleepAPIURL.day(
          fitbitCredentials: creds(), date: DateTime(2026, 3, 4));

      final items = await FitbitSleepDataManager(clientID: 'id', clientSecret: 's')
          .getAllPages(url, 'dataPoints');

      expect(items, [1, 2, 3]);
      expect(adapter.requests, hasLength(2));
      expect(adapter.requests.last.uri.queryParameters['filter'],
          isNotNull); // the filter is kept on every page
    });

    test('refreshes the token once on 401 and retries with the new one',
        () async {
      final c = creds();
      final adapter = FakeAdapter((o) async {
        if (o.uri.host == 'oauth2.googleapis.com') {
          return FakeAdapter.json({'access_token': 'new-access'});
        }
        return o.headers['Authorization'] == 'Bearer new-access'
            ? FakeAdapter.json({'dataPoints': []})
            : FakeAdapter.json({'error': {'message': 'expired'}}, 401);
      });
      useAdapter(adapter);
      final url = FitbitSleepAPIURL.day(
          fitbitCredentials: c, date: DateTime(2026, 3, 4));

      final items = await FitbitSleepDataManager(clientID: 'id', clientSecret: 's')
          .getAllPages(url, 'dataPoints');

      expect(items, isEmpty);
      expect(c.fitbitAccessToken, 'new-access');
      expect(c.fitbitRefreshToken, 'r1');
      expect(adapter.requests, hasLength(3));
    });

    test('a second 401 is reported, not retried forever', () async {
      final adapter = FakeAdapter((o) async => o.uri.host == 'oauth2.googleapis.com'
          ? FakeAdapter.json({'access_token': 'new-access'})
          : FakeAdapter.json({'error': {'message': 'nope'}}, 401));
      useAdapter(adapter);
      final url = FitbitSleepAPIURL.day(
          fitbitCredentials: creds(), date: DateTime(2026, 3, 4));

      await expectLater(
          FitbitSleepDataManager(clientID: 'id', clientSecret: 's')
              .getAllPages(url, 'dataPoints'),
          throwsA(isA<FitbitUnauthorizedException>()));
      expect(adapter.requests, hasLength(3));
    });

    test('ACCOUNT_NOT_LINKED becomes FitbitAccountNotLinkedException', () async {
      useAdapter(FakeAdapter((o) async => FakeAdapter.json({
            'error': {
              'code': 400,
              'message': 'The account is not linked to Google Health.',
              'status': 'FAILED_PRECONDITION',
              'details': [
                {
                  'reason': 'ACCOUNT_NOT_LINKED',
                  'metadata': {'redirect_uri': 'https://fitbit.google.com/auth/signup'}
                }
              ]
            }
          }, 400)));
      final url = FitbitSleepAPIURL.day(
          fitbitCredentials: creds(), date: DateTime(2026, 3, 4));

      await expectLater(
          FitbitSleepDataManager(clientID: 'id', clientSecret: 's')
              .getAllPages(url, 'dataPoints'),
          throwsA(isA<FitbitAccountNotLinkedException>().having(
              (e) => e.redirectUri, 'redirectUri',
              'https://fitbit.google.com/auth/signup')));
    });

    test('server errors are not swallowed', () async {
      useAdapter(FakeAdapter((o) async => FakeAdapter.json({'error': {}}, 500)));
      final url = FitbitSleepAPIURL.day(
          fitbitCredentials: creds(), date: DateTime(2026, 3, 4));

      await expectLater(
          FitbitSleepDataManager(clientID: 'id', clientSecret: 's')
              .getAllPages(url, 'dataPoints'),
          throwsA(isA<DioException>()));
    });
  });
}
