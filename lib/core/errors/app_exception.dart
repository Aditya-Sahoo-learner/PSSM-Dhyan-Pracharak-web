// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - APPLICATION EXCEPTIONS
// ==============================================================================
//
// What this file does:
// Defines technical exceptions thrown when app configuration or Supabase startup fails.
//
// Why it is needed:
// Helps developers debug issues quickly without crashing the app abruptly.
//
// Effect of changing this file:
// Breaking exception classes can prevent proper error logging and fail-safe handling.

class AppException implements Exception {
  final String message;
  final String? prefix;

  const AppException(this.message, [this.prefix]);

  @override
  String toString() => prefix != null ? '$prefix: $message' : message;
}

/// Thrown when required environment variables (like .env file) cannot be found or read.
class ConfigurationException extends AppException {
  const ConfigurationException(String message)
      : super(message, 'Configuration Error');
}

/// Thrown when connection to the Supabase database client cannot be initialized.
class SupabaseInitException extends AppException {
  const SupabaseInitException(String message)
      : super(message, 'Supabase Initialization Error');
}
