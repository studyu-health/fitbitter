import 'package:fitbitter/src/errors/fitbitException.dart';

/// Thrown when the Google Account is not linked to Google Health
/// (HTTP 400, `ACCOUNT_NOT_LINKED`). The user must open the Google Health
/// app first, or open [redirectUri] to create a profile or migrate Fitbit.
class FitbitAccountNotLinkedException extends FitbitException {
  /// Where the user can link the account.
  final String redirectUri;

  FitbitAccountNotLinkedException({
    String? message,
    this.redirectUri = 'https://fitbit.google.com/auth/signup',
  }) : super(type: FitbitExceptionType.ACCOUNT_NOT_LINKED, message: message);

  @override
  String toString() {
    return 'FitbitAccountNotLinkedException [$type]: $message';
  } // toString
} // FitbitAccountNotLinkedException
