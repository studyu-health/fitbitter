import 'package:dio/dio.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:logger/logger.dart';

import 'package:fitbitter/src/errors/fitbitAccountNotLinkedException.dart';
import 'package:fitbitter/src/errors/fitbitException.dart';
import 'package:fitbitter/src/errors/fitbitMissingPermissionsException.dart';
import 'package:fitbitter/src/urls/fitbitAuthAPIURL.dart';

/// [FitbitCredentials] is a class that is in charge of managing the credentials to be used
/// to make requests to the Google Health API: [userID] (the Google Health user id), [fitbitAccessToken], and [fitbitRefreshToken].
class FitbitCredentials {
  /// The user id associated to the credentials.
  String userID;

  /// The Fitbit access token associated to the credentials.
  String fitbitAccessToken;

  /// The Fitbit refresh token associated to the credentials.
  String fitbitRefreshToken;

  /// Default constructor of [FitbitCredentials].
  FitbitCredentials({
    required this.userID,
    required this.fitbitAccessToken,
    required this.fitbitRefreshToken,
  });

  /// Method to be used to create new [FitbitCredentials] fobjet from the current one
  /// as its copy with (possibly) new [userID], [fitbitAccessToken], and/or [fitbitRefreshToken].
  FitbitCredentials copyWith(
      {String? userID, String? fitbitAccessToken, String? fitbitRefreshToken}) {
    String u = userID == null ? this.userID : userID;
    String fa =
        fitbitAccessToken == null ? this.fitbitAccessToken : fitbitAccessToken;
    String fr = fitbitRefreshToken == null
        ? this.fitbitRefreshToken
        : fitbitRefreshToken;
    return FitbitCredentials(
        userID: u, fitbitAccessToken: fa, fitbitRefreshToken: fr);
  } //copyWith

  @override
  String toString() {
    return (StringBuffer('FitbitCredentials(')
          ..write('userID: $userID, ')
          ..write('fitbitAccessToken: $fitbitAccessToken, ')
          ..write('fitbitRefreshToken: $fitbitRefreshToken')
          ..write(')'))
        .toString();
  } // toString
} // FitbitCredentials

/// [FitbitConnector] manages the OAuth 2.0 connection between the app and the
/// Google Health API: [authorize], [refreshToken], [unauthorize] and
/// [isTokenValid].
class FitbitConnector {
  /// The [Dio] client used for every request. Replace it in tests.
  static Dio dio = Dio();

  /// Google Health endpoint that returns the user id.
  static const String identityUrl =
      'https://health.googleapis.com/v4/users/me/identity';

  /// [FitbitConnector] Singleton instance.
  static final FitbitConnector _instance = FitbitConnector._internal();

  /// Public factory constructor of [FitbitConnector].
  factory FitbitConnector() => _instance;

  /// [FitbitConnector] internal constructor used to implement the Singleton pattern.
  FitbitConnector._internal();

  static Options get _formOptions =>
      Options(contentType: Headers.formUrlEncodedContentType);

  /// Refreshes the access token and returns the new [FitbitCredentials].
  /// Google does not return a new refresh token here, so the old one is kept.
  static Future<FitbitCredentials> refreshToken(
      {required String clientID,
      required String clientSecret,
      required FitbitCredentials fitbitCredentials}) async {
    final url = FitbitAuthAPIURL.refreshToken(
        clientID: clientID,
        clientSecret: clientSecret,
        fitbitCredentials: fitbitCredentials);

    final response =
        await dio.post(url.url, data: url.data, options: _formOptions);

    return fitbitCredentials.copyWith(
      fitbitAccessToken: response.data['access_token'] as String,
      fitbitRefreshToken: response.data['refresh_token'] as String?,
    );
  } // refreshToken

  /// Checks if the access token is still valid. Returns false when Google
  /// rejects it (HTTP 400 or 401).
  static Future<bool> isTokenValid(
      {required FitbitCredentials fitbitCredentials}) async {
    final url = FitbitAuthAPIURL.isTokenValid(
        fitbitAccessToken: fitbitCredentials.fitbitAccessToken);

    try {
      await dio.get(url.url);
      return true;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 400 || status == 401) return false;
      rethrow;
    }
  } // isTokenValid

  /// Runs the OAuth 2.0 authorization code flow and returns the credentials.
  ///
  /// [redirectUri] must be registered in the Google Cloud OAuth client. Use an
  /// `https` redirect (Android App Link / iOS Universal Link) with
  /// `callbackUrlScheme: 'https'`; Google rejects custom schemes for web
  /// clients.
  ///
  /// Throws [FitbitMissingPermissionsException] if the user granted no scope
  /// and [FitbitAccountNotLinkedException] if the Google Account is not linked
  /// to Google Health. Returns null if the user cancels or another error
  /// happens.
  static Future<FitbitCredentials?> authorize(
      {required String clientID,
      required String clientSecret,
      required String redirectUri,
      required String callbackUrlScheme,
      List<FitbitAuthScope> scopeList = const [
        FitbitAuthScope.ACTIVITY,
        FitbitAuthScope.HEART_RATE,
        FitbitAuthScope.SLEEP,
      ]}) async {
    final formUrl = FitbitAuthAPIURL.authorizeForm(
        redirectUri: redirectUri, clientID: clientID, scopeList: scopeList);
    final redirect = Uri.parse(redirectUri);

    try {
      final result = await FlutterWebAuth2.authenticate(
        url: formUrl.url,
        callbackUrlScheme: callbackUrlScheme,
        options: redirect.scheme == 'https'
            ? FlutterWebAuth2Options(
                httpsHost: redirect.host, httpsPath: redirect.path)
            : const FlutterWebAuth2Options(),
      );
      final code = Uri.parse(result).queryParameters['code'];
      if (code == null) return null;

      final tokenUrl = FitbitAuthAPIURL.authorize(
          redirectUri: redirectUri,
          code: code,
          clientID: clientID,
          clientSecret: clientSecret);
      final response = await dio.post(tokenUrl.url,
          data: tokenUrl.data, options: _formOptions);

      final granted = ((response.data['scope'] as String?) ?? '').split(' ');
      if (!granted.any((s) => s.startsWith(googleHealthScopePrefix))) {
        throw FitbitMissingPermissionsException(
            message: 'No Google Health permission was granted.');
      }

      final accessToken = response.data['access_token'] as String;
      return FitbitCredentials(
          userID: await _getHealthUserId(accessToken),
          fitbitAccessToken: accessToken,
          fitbitRefreshToken: response.data['refresh_token'] as String);
    } on FitbitException {
      rethrow;
    } catch (e) {
      Logger().e('Google Health authorization failed: $e');
      return null;
    }
  } // authorize

  /// Gets the Google Health user id and verifies the account is linked.
  static Future<String> _getHealthUserId(String accessToken) async {
    try {
      final response = await dio.get(identityUrl,
          options: Options(headers: {'Authorization': 'Bearer $accessToken'}));
      return response.data['healthUserId'] as String;
    } on DioException catch (e) {
      final error = e.response?.data is Map ? e.response!.data['error'] : null;
      if (e.response?.statusCode == 400 && error is Map) {
        for (final detail in (error['details'] as List? ?? const [])) {
          if (detail is Map && detail['reason'] == 'ACCOUNT_NOT_LINKED') {
            final redirect = detail['metadata']?['redirect_uri'] as String?;
            throw FitbitAccountNotLinkedException(
              message: error['message'] as String?,
              redirectUri: redirect ?? 'https://fitbit.google.com/auth/signup',
            );
          }
        }
      }
      rethrow;
    }
  } // _getHealthUserId

  /// Revokes the current access token.
  static Future<void> unauthorize(
      {required FitbitCredentials fitbitCredentials}) async {
    final url = FitbitAuthAPIURL.unauthorize(
        fitbitAccessToken: fitbitCredentials.fitbitAccessToken);
    try {
      await dio.post(url.url, data: url.data, options: _formOptions);
    } catch (e) {
      Logger().e('Google Health token revoke failed: $e');
    }
  } // unauthorize
} // FitbitConnector
