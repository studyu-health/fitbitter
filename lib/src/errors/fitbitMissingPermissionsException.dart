import 'package:fitbitter/src/errors/fitbitException.dart';

/// Thrown when the user granted none of the requested Google Health scopes.
class FitbitMissingPermissionsException extends FitbitException {
  FitbitMissingPermissionsException({String? message})
      : super(type: FitbitExceptionType.MISSING_PERMISSIONS, message: message);

  @override
  String toString() {
    return 'FitbitMissingPermissionsException [$type]: $message';
  } // toString
} // FitbitMissingPermissionsException
