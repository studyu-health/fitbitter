import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import 'package:fitbitter/src/urls/fitbitAPIURL.dart';

import 'package:fitbitter/src/errors/fitbitAccountNotLinkedException.dart';
import 'package:fitbitter/src/errors/fitbitRateLimitExceededException.dart';
import 'package:fitbitter/src/errors/fitbitUnauthorizedException.dart';
import 'package:fitbitter/src/errors/fitbitNotFoundException.dart';
import 'package:fitbitter/src/errors/fitbitBadRequestException.dart';
import 'package:fitbitter/src/errors/fitbitForbiddenException.dart';

import 'package:fitbitter/src/data/fitbitData.dart';

import 'package:fitbitter/src/fitbitConnector.dart';

/// [FitbitDataManager] is an abstract class the manages the requests related to
/// [FitbitData].
abstract class FitbitDataManager {
  /// The client id.
  String clientID;

  /// The client secret id.
  String clientSecret;

  /// Default constructor
  FitbitDataManager({required this.clientID, required this.clientSecret});

  /// Method that fetches data from the Google Health API.
  Future<List<FitbitData>> fetch(FitbitAPIURL url);

  /// Gets the JSON response of [fitbitUrl]. If Google answers 401, the access
  /// token is refreshed in place and the request is sent once more.
  Future<dynamic> getResponse(FitbitAPIURL fitbitUrl,
      {bool retryOnUnauthorized = true}) async {
    final credentials = fitbitUrl.fitbitCredentials!;
    late Response response;

    try {
      response = await FitbitConnector.dio.get(
        fitbitUrl.url,
        options: Options(
          contentType: Headers.jsonContentType,
          headers: {'Authorization': 'Bearer ${credentials.fitbitAccessToken}'},
        ),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 && retryOnUnauthorized) {
        final refreshed = await FitbitConnector.refreshToken(
            fitbitCredentials: credentials,
            clientID: clientID,
            clientSecret: clientSecret);
        credentials.fitbitAccessToken = refreshed.fitbitAccessToken;
        credentials.fitbitRefreshToken = refreshed.fitbitRefreshToken;
        return getResponse(fitbitUrl, retryOnUnauthorized: false);
      }
      FitbitDataManager.manageError(e);
      rethrow;
    } // try - catch

    return response.data is String ? jsonDecode(response.data) : response.data;
  } //getResponse

  /// Gets every page of a Google Health `list` request and returns the
  /// items stored under [listKey] (for example `dataPoints`).
  Future<List<dynamic>> getAllPages(
      FitbitAPIURL fitbitUrl, String listKey) async {
    final items = <dynamic>[];
    String? pageToken;
    do {
      final pageUrl = pageToken == null
          ? fitbitUrl.url
          : '${fitbitUrl.url}&page_token=${Uri.encodeQueryComponent(pageToken)}';
      final response = await getResponse(
          FitbitDataPageUrl(url: pageUrl, source: fitbitUrl));
      items.addAll((response[listKey] as List?) ?? const []);
      final next = response['nextPageToken'] as String?;
      pageToken = (next == null || next.isEmpty) ? null : next;
    } while (pageToken != null);
    return items;
  } // getAllPages

  /// Method that manages errors that could return from the Google Health API.
  /// Errors it does not map are left to the caller.
  static void manageError(DioException e) {
    final data = e.response?.data;
    final error = data is Map ? data['error'] : null;
    final message = error is Map ? error['message'] as String? : null;

    switch (e.response?.statusCode) {
      case 400:
        for (final detail in (error is Map ? error['details'] as List? : null) ??
            const []) {
          if (detail is Map && detail['reason'] == 'ACCOUNT_NOT_LINKED') {
            final redirect = detail['metadata']?['redirect_uri'] as String?;
            throw FitbitAccountNotLinkedException(
              message: message,
              redirectUri: redirect ?? 'https://fitbit.google.com/auth/signup',
            );
          }
        }
        throw FitbitBadRequestException(message: message);
      case 401:
        throw FitbitUnauthorizedException(message: message);
      case 403:
        throw FitbitForbiddenException(message: message);
      case 404:
        throw FitbitNotFoundException(message: message);
      case 429:
        throw FitbitRateLimitExceededException(message: message);
    } // switch
  } // manageError
} // FitbitDataManager

/// A page of a paginated request; shares the credentials of [source].
class FitbitDataPageUrl extends FitbitAPIURL {
  FitbitDataPageUrl({required super.url, required FitbitAPIURL source})
      : super(fitbitCredentials: source.fitbitCredentials);
}
