import 'package:fitbitter/src/fitbitConnector.dart';
import 'package:fitbitter/src/urls/fitbitAPIURL.dart';

enum FitbitAuthScope {
  ACTIVITY,
  CARDIO_FITNESS,
  HEART_RATE,
  LOCATION,
  NUTRITION,
  PROFILE,
  SETTINGS,
  SLEEP,
  SOCIAL,
  WEIGHT,
  OXYGEN_SATURATION,
  RESPIRATORY_RATE,
  TEMPERATURE
}

/// Prefix of every Google Health API scope.
const String googleHealthScopePrefix =
    'https://www.googleapis.com/auth/googlehealth';

/// Google Health API scope for each [FitbitAuthScope]. Only ACTIVITY,
/// HEART_RATE and SLEEP have data managers in this package.
const Map<FitbitAuthScope, String> googleHealthScopes = {
  FitbitAuthScope.ACTIVITY: '$googleHealthScopePrefix.activity_and_fitness.readonly',
  FitbitAuthScope.HEART_RATE:
      '$googleHealthScopePrefix.health_metrics_and_measurements.readonly',
  FitbitAuthScope.SLEEP: '$googleHealthScopePrefix.sleep.readonly',
  FitbitAuthScope.PROFILE: '$googleHealthScopePrefix.profile.readonly',
  FitbitAuthScope.SETTINGS: '$googleHealthScopePrefix.settings.readonly',
  FitbitAuthScope.NUTRITION: '$googleHealthScopePrefix.nutrition.readonly',
  FitbitAuthScope.LOCATION: '$googleHealthScopePrefix.location.readonly',
  FitbitAuthScope.CARDIO_FITNESS:
      '$googleHealthScopePrefix.health_metrics_and_measurements.readonly',
  FitbitAuthScope.WEIGHT:
      '$googleHealthScopePrefix.health_metrics_and_measurements.readonly',
  FitbitAuthScope.OXYGEN_SATURATION:
      '$googleHealthScopePrefix.health_metrics_and_measurements.readonly',
  FitbitAuthScope.RESPIRATORY_RATE:
      '$googleHealthScopePrefix.health_metrics_and_measurements.readonly',
  FitbitAuthScope.TEMPERATURE:
      '$googleHealthScopePrefix.health_metrics_and_measurements.readonly',
};

/// [FitbitAuthAPIURL] generates the Google OAuth 2.0 urls used by
/// [FitbitConnector]. Request bodies are form-url-encoded.
class FitbitAuthAPIURL extends FitbitAPIURL {
  /// The form-url-encoded body to send with the url, if any.
  late String? data;

  /// Default [FitbitAuthAPIURL] constructor.
  FitbitAuthAPIURL({
    required String url,
    required FitbitCredentials? fitbitCredentials,
    required String? data,
  }) : super(fitbitCredentials: fitbitCredentials, url: url) {
    this.data = data;
  }

  static const String _authorizeUrl =
      'https://accounts.google.com/o/oauth2/v2/auth';
  static const String _tokenUrl = 'https://oauth2.googleapis.com/token';

  static String _form(Map<String, String> fields) => fields.entries
      .map((e) =>
          '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
      .join('&');

  /// Url and body to get a new access token from a refresh token.
  factory FitbitAuthAPIURL.refreshToken({
    required FitbitCredentials fitbitCredentials,
    required String clientID,
    required String clientSecret,
  }) {
    return FitbitAuthAPIURL(
      url: _tokenUrl,
      fitbitCredentials: fitbitCredentials,
      data: _form({
        'client_id': clientID,
        'client_secret': clientSecret,
        'grant_type': 'refresh_token',
        'refresh_token': fitbitCredentials.fitbitRefreshToken,
      }),
    );
  } // FitbitAuthAPIURL.refreshToken

  /// Url of the Google consent screen. `access_type=offline` and
  /// `prompt=consent` make Google return a refresh token.
  factory FitbitAuthAPIURL.authorizeForm({
    required String redirectUri,
    required List<FitbitAuthScope> scopeList,
    String? clientID,
  }) {
    return FitbitAuthAPIURL(
      url: '$_authorizeUrl?${_form({
            'response_type': 'code',
            'client_id': clientID ?? '',
            'redirect_uri': redirectUri,
            'scope': getScope(scopeList),
            'access_type': 'offline',
            'prompt': 'consent',
          })}',
      fitbitCredentials: null,
      data: null,
    );
  } // FitbitAuthAPIURL.authorizeForm

  /// Url and body to exchange the authorization code for tokens.
  factory FitbitAuthAPIURL.authorize({
    required String redirectUri,
    String? code,
    String? clientID,
    String? clientSecret,
  }) {
    return FitbitAuthAPIURL(
      fitbitCredentials: null,
      url: _tokenUrl,
      data: _form({
        'client_id': clientID ?? '',
        'client_secret': clientSecret ?? '',
        'grant_type': 'authorization_code',
        'code': code ?? '',
        'redirect_uri': redirectUri,
      }),
    );
  } // FitbitAuthAPIURL.authorize

  /// Url and body to revoke a token.
  factory FitbitAuthAPIURL.unauthorize({
    required String fitbitAccessToken,
  }) {
    return FitbitAuthAPIURL(
      fitbitCredentials: null,
      url: 'https://oauth2.googleapis.com/revoke',
      data: _form({'token': fitbitAccessToken}),
    );
  } // FitbitAuthAPIURL.unauthorize

  /// Url to check whether an access token is still valid.
  factory FitbitAuthAPIURL.isTokenValid({required String fitbitAccessToken}) {
    return FitbitAuthAPIURL(
      fitbitCredentials: null,
      url: 'https://oauth2.googleapis.com/tokeninfo?${_form({
            'access_token': fitbitAccessToken
          })}',
      data: null,
    );
  } // FitbitAuthAPIURL.isTokenValid

  /// Space-separated, de-duplicated Google Health scopes for [scopeList].
  /// [FitbitAuthScope.SOCIAL] has no Google Health equivalent and is skipped.
  static String getScope(List<FitbitAuthScope> scopeList) {
    return scopeList.map((s) => googleHealthScopes[s]).whereType<String>().toSet().join(' ');
  } // getScope
} // FitbitAuthAPIURL
