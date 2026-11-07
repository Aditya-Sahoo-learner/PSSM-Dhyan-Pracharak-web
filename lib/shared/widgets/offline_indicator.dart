import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../services/connectivity_service.dart';

/// ==============================================================================
/// PSSM ODISHA COORDINATOR HUB - OFFLINE STATUS BANNER
/// ==============================================================================
///
/// What this file does:
/// Appears at the very top of the screen whenever the phone loses internet
/// or has a very weak mobile signal.
///
/// Why it is needed:
/// Reassures field workers in rural Odisha that their app has not crashed and
/// that they can continue drafting reports offline.
///
/// Who can edit this:
/// Safe to customize displayed banner text inside quotes.
/// ==============================================================================

class OfflineIndicatorBanner extends ConsumerWidget {
  const OfflineIndicatorBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final netState = ref.watch(networkStateProvider);

    // If phone has good internet, show nothing (keep screen clean):
    if (netState == NetworkState.online) {
      return const SizedBox.shrink();
    }

    final isOffline = netState == NetworkState.offline;

    return Container(
      width: double.infinity,
      color: isOffline ? AppColors.offlineBannerBg : AppColors.weakConnectionAmber,
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            Icon(
              isOffline ? Icons.wifi_off_rounded : Icons.signal_cellular_alt_1_bar_rounded,
              color: Colors.white,
              size: 18.0,
            ),
            const SizedBox(width: 10.0),
            // [CUSTOMIZE HERE] Text shown when internet is lost or weak
            Expanded(
              child: Text(
                isOffline
                    ? 'Working Offline. Changes will sync when network is restored.'
                    : 'Weak Connection. Syncing might take longer.',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            // Quick button to toggle simulator mode for testing
            TextButton(
              onPressed: () {
                ref.read(networkStateProvider.notifier).toggleOfflineSimulator();
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                minimumSize: const Size(40, 30),
              ),
              child: Text(
                isOffline ? 'Go Online' : 'Dismiss',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.0,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
