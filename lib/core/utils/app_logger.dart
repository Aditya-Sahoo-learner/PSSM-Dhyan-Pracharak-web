// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - SAFE APPLICATION LOGGER
// ==============================================================================
//
// What this file does:
// Prints debugging notes to the developer terminal while preventing sensitive
// data (passwords, phone numbers, secret keys) from ever leaking into production logs.
//
// Why it is needed:
// Normal `print()` statements can expose user data in production. This logger
// automatically turns off logging in release builds for maximum privacy.
//
// Effect of changing this file:
// Incorrect changes may expose private user information in public browser consoles.

import 'package:flutter/foundation.dart';

abstract class AppLogger {
  /// Logs an informational message (e.g., "Page loaded", "Kendra selected")
  static void info(String message, [String? tag]) {
    if (kDebugMode) {
      debugPrint('[INFO] ${tag != null ? '[$tag] ' : ''}$message');
    }
  }

  /// Logs a warning (e.g., "Network weak", ".env missing")
  static void warn(String message, [String? tag]) {
    if (kDebugMode) {
      debugPrint('[WARN] ${tag != null ? '[$tag] ' : ''}$message');
    }
  }

  /// Logs a technical error with stack trace for developer debugging
  static void error(String message, [dynamic error, StackTrace? stackTrace, String? tag]) {
    if (kDebugMode) {
      debugPrint('[ERROR] ${tag != null ? '[$tag] ' : ''}$message');
      if (error != null) {
        debugPrint('Details: $error');
      }
      if (stackTrace != null) {
        debugPrint('Stack: $stackTrace');
      }
    }
  }
}
