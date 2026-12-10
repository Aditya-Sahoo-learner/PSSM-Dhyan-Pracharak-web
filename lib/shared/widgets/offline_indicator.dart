import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/localization/app_localizations.dart';
import '../../services/connectivity_service.dart';
import '../../services/offline_cache_service.dart';

class OfflineIndicatorBanner extends ConsumerWidget {
  const OfflineIndicatorBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final netState = ref.watch(networkStateProvider);
    final queuedReports = ref.watch(offlinePracharQueueProvider);
    final s = ref.watch(appStringsProvider);

    if (netState == NetworkState.online && queuedReports.isEmpty) {
      return const SizedBox.shrink();
    }

    if (netState == NetworkState.online && queuedReports.isNotEmpty) {
      return Container(
        width: double.infinity,
        color: AppColors.saffronDark,
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: SafeArea(
          bottom: false,
          child: Row(
            children: [
              const Icon(Icons.cloud_upload_outlined, color: Colors.white, size: 18.0),
              const SizedBox(width: 10.0),
              Expanded(
                child: Text(
                  s.queuedReportsBanner(queuedReports.length),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton(
                onPressed: () async {
                  final synced = await ref.read(offlinePracharQueueProvider.notifier).syncQueuedReports();
                  if (context.mounted && synced > 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Synced $synced queued report(s)!')),
                    );
                  }
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  minimumSize: const Size(40, 30),
                ),
                child: Text(
                  s.syncNow,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.0,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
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
            Expanded(
              child: Text(
                isOffline ? s.offlineBanner : s.weakBanner,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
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
