// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - REUSABLE PHOTO GALLERY & FULL-SCREEN VIEWER
// ==============================================================================
//
// What this file does:
// 1. Renders a responsive photo gallery for Center and Event detail views.
// 2. Uses time-limited signed URLs to load private bucket photos securely.
// 3. Handles loading, empty, error, and offline states gracefully.
// 4. Opens a full-screen interactive image viewer with pinch-to-zoom on tap.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../services/connectivity_service.dart';
import '../../services/storage_service.dart';

class PhotoGalleryItem {
  final String id;
  final String storagePath;
  final bool isPrimary;
  final String? caption;

  const PhotoGalleryItem({
    required this.id,
    required this.storagePath,
    this.isPrimary = false,
    this.caption,
  });
}

class PhotoGalleryWidget extends ConsumerWidget {
  final List<PhotoGalleryItem> items;
  final String bucket;
  final String emptyTitle;
  final String emptyMessage;
  final VoidCallback? onRetry;
  final bool isLoading;
  final String? errorMessage;

  const PhotoGalleryWidget({
    super.key,
    required this.items,
    required this.bucket,
    this.emptyTitle = 'No photos available',
    this.emptyMessage = 'Photos will appear here once uploaded.',
    this.onRetry,
    this.isLoading = false,
    this.errorMessage,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final netState = ref.watch(networkStateProvider);
    final isOffline = netState == NetworkState.offline;

    // 1. Loading State
    if (isLoading) {
      return Container(
        height: 140,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.saffronPrimary),
            ),
            SizedBox(height: 10),
            Text('Loading photos...', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
      );
    }

    // 2. Error State
    if (errorMessage != null && errorMessage!.isNotEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.alertError.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.alertError.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            const Icon(Icons.cloud_off, size: 36, color: AppColors.alertError),
            const SizedBox(height: 8),
            Text(
              errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppColors.alertError),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Retry'),
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      );
    }

    // 3. Offline Notice when photos are present or empty
    Widget? offlineBanner;
    if (isOffline) {
      offlineBanner = Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.alertWarning.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Row(
          children: [
            Icon(Icons.wifi_off, size: 14, color: AppColors.alertWarning),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Offline mode: Viewing cached photos only.',
                style: TextStyle(fontSize: 11, color: AppColors.alertWarning),
              ),
            ),
          ],
        ),
      );
    }

    // 4. Empty State
    if (items.isEmpty) {
      return Column(
        children: [
          if (offlineBanner != null) offlineBanner,
          Container(
            padding: const EdgeInsets.all(24),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                const Icon(Icons.photo_library_outlined, size: 40, color: AppColors.textTertiary),
                const SizedBox(height: 8),
                Text(
                  emptyTitle,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  emptyMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      );
    }

    // 5. Photos Gallery Grid
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (offlineBanner != null) offlineBanner,
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: items.asMap().entries.map((entry) {
            final idx = entry.key;
            final item = entry.value;
            return _buildThumbnailCard(context, ref, item, idx);
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildThumbnailCard(BuildContext context, WidgetRef ref, PhotoGalleryItem item, int index) {
    final signedUrlAsync = bucket == AppConstants.centerPhotosBucket
        ? ref.watch(signedCenterPhotoUrlProvider(item.storagePath))
        : ref.watch(signedEventPhotoUrlProvider(item.storagePath));

    final demoBytes = StorageService.getCachedDemoBytes(item.storagePath);

    return InkWell(
      onTap: () {
        _openFullScreenViewer(context, ref, initialIndex: index);
      },
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        children: [
          Container(
            width: 105,
            height: 105,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: item.isPrimary ? AppColors.saffronPrimary : Colors.grey.shade300,
                width: item.isPrimary ? 2.5 : 1.0,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: demoBytes != null
                  ? Image.memory(demoBytes, fit: BoxFit.cover)
                  : signedUrlAsync.when(
                      data: (url) {
                        if (url != null && url.isNotEmpty) {
                          return Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _buildFallback(),
                          );
                        }
                        return _buildFallback();
                      },
                      loading: () => Container(
                        color: Colors.grey.shade100,
                        child: const Center(
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.saffronPrimary),
                          ),
                        ),
                      ),
                      error: (_, __) => _buildFallback(),
                    ),
            ),
          ),
          if (item.isPrimary)
            Positioned(
              bottom: 4,
              left: 4,
              right: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.saffronPrimary,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'Primary',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFallback() {
    return Container(
      color: AppColors.saffronContainer,
      child: const Center(
        child: Icon(Icons.image, size: 28, color: AppColors.saffronPrimary),
      ),
    );
  }

  void _openFullScreenViewer(BuildContext context, WidgetRef ref, {required int initialIndex}) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (ctx) => _FullScreenGalleryDialog(
        items: items,
        bucket: bucket,
        initialIndex: initialIndex,
      ),
    );
  }
}

class _FullScreenGalleryDialog extends ConsumerStatefulWidget {
  final List<PhotoGalleryItem> items;
  final String bucket;
  final int initialIndex;

  const _FullScreenGalleryDialog({
    required this.items,
    required this.bucket,
    required this.initialIndex,
  });

  @override
  ConsumerState<_FullScreenGalleryDialog> createState() => _FullScreenGalleryDialogState();
}

class _FullScreenGalleryDialogState extends ConsumerState<_FullScreenGalleryDialog> {
  late int _currentIndex;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentItem = widget.items[_currentIndex];

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Photo ${_currentIndex + 1} of ${widget.items.length}',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: widget.items.length,
        onPageChanged: (idx) {
          setState(() => _currentIndex = idx);
        },
        itemBuilder: (ctx, idx) {
          final item = widget.items[idx];
          final signedUrlAsync = widget.bucket == AppConstants.centerPhotosBucket
              ? ref.watch(signedCenterPhotoUrlProvider(item.storagePath))
              : ref.watch(signedEventPhotoUrlProvider(item.storagePath));

          final demoBytes = StorageService.getCachedDemoBytes(item.storagePath);

          return Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: demoBytes != null
                  ? Image.memory(demoBytes, fit: BoxFit.contain)
                  : signedUrlAsync.when(
                      data: (url) {
                        if (url != null && url.isNotEmpty) {
                          return Image.network(
                            url,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const Center(
                              child: Text('Unable to load photo', style: TextStyle(color: Colors.white70)),
                            ),
                          );
                        }
                        return const Center(
                          child: Text('No photo data available', style: TextStyle(color: Colors.white70)),
                        );
                      },
                      loading: () => const Center(
                        child: CircularProgressIndicator(color: AppColors.saffronPrimary),
                      ),
                      error: (_, __) => const Center(
                        child: Text('Failed to load image', style: TextStyle(color: Colors.white70)),
                      ),
                    ),
            ),
          );
        },
      ),
      bottomNavigationBar: currentItem.isPrimary
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                color: Colors.black.withValues(alpha: 0.5),
                child: const Text(
                  '★ Primary / Banner Photo',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.saffronPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            )
          : null,
    );
  }
}

