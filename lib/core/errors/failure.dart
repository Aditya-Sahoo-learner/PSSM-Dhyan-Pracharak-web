// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - DOMAIN FAILURES
// ==============================================================================
//
// What this file does:
// Defines standardized, friendly error messages when something goes wrong
// (e.g., no internet, wrong password, or missing permission).
//
// Why it is needed:
// Instead of showing confusing technical error codes (like "SocketException 10054"),
// the app translates them into clear, reassuring messages for field coordinators.
//
// Effect of changing this file:
// Modifying these classes can cause error dialogs and offline messages to stop displaying
// or show inaccurate feedback to coordinators.

abstract class Failure implements Exception {
  final String message;
  final String? code;

  const Failure(this.message, {this.code});

  @override
  String toString() => code != null ? 'Failure [$code]: $message' : 'Failure: $message';
}

/// Occurs when the user has no network connection or the mobile tower signal drops.
class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'Unable to reach the server. Please check your connection.'])
      : super(code: 'NETWORK_ERROR');
}

/// Occurs when login fails, the phone OTP is invalid, or the coordinator session expired.
class AuthFailure extends Failure {
  const AuthFailure(super.message, {super.code = 'AUTH_ERROR'});
}

/// Occurs when a coordinator attempts to view records from another district without permission.
class PermissionFailure extends Failure {
  const PermissionFailure([super.message = 'You do not have permission to access this resource.'])
      : super(code: 'PERMISSION_DENIED');
}

/// Occurs when the backend server or Supabase encounters a temporary glitch.
class ServerFailure extends Failure {
  const ServerFailure([super.message = 'An unexpected server error occurred. Please try again.'])
      : super(code: 'SERVER_ERROR');
}

/// Occurs when database queries fail, foreign keys violate constraints, or RLS denies access.
class DatabaseFailure extends Failure {
  const DatabaseFailure(super.message, {super.code = 'DATABASE_ERROR'});
}

/// Occurs when an administrative form or user input violates validation rules.
class ValidationFailure extends Failure {
  const ValidationFailure(super.message, {super.code = 'VALIDATION_ERROR'});
}

