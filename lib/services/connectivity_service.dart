// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - CONNECTIVITY & OFFLINE SERVICE
// ==============================================================================
//
// What this file does:
// Tracks whether the phone currently has internet access (Online, Weak signal,
// or completely Offline).
//
// Why it is needed:
// In rural parts of Odisha, mobile internet can be intermittent. When offline,
// the app displays a clear banner letting volunteers know they can still write
// prachar reports, which will sync automatically once signal returns.
//
// Who can edit this:
// Safe to inspect. Used by the top App Bar's network simulation button during testing.
// ==============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The 3 possible network states:
enum NetworkState {
  online, // Strong 4G/5G/WiFi connection
  weak, // Slow or patchy 2G/3G connection
  offline, // No mobile tower signal or airplane mode
}

/// Riverpod provider allowing any screen to listen to network changes:
final networkStateProvider = StateNotifierProvider<NetworkNotifier, NetworkState>((ref) {
  return NetworkNotifier();
});

class NetworkNotifier extends StateNotifier<NetworkState> {
  NetworkNotifier() : super(NetworkState.online);

  void setOnline() => state = NetworkState.online;
  void setWeak() => state = NetworkState.weak;
  void setOffline() => state = NetworkState.offline;

  /// Helper used in Phase 1 testing to toggle between online and offline
  /// by tapping the WiFi icon in the top app bar:
  void toggleOfflineSimulator() {
    if (state == NetworkState.offline) {
      state = NetworkState.online;
    } else {
      state = NetworkState.offline;
    }
  }
}
