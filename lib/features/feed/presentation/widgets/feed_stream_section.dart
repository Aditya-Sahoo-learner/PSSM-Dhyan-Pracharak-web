import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../models/feed_item_model.dart';
import '../../../../services/auth_service.dart';
import '../../../../services/feed_service.dart';
import '../../../../shared/widgets/empty_state_card.dart';
import 'feed_card.dart';

class FeedStreamSection extends ConsumerWidget {
  final int? maxPreviewItems;

  const FeedStreamSection({super.key, this.maxPreviewItems});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedState = ref.watch(feedControllerProvider);
    final controller = ref.read(feedControllerProvider.notifier);
    final s = ref.watch(appStringsProvider);
    final user = ref.watch(currentUserProfileProvider).valueOrNull;
    final canToggleDistrict = user != null && !user.isStateAdmin && user.assignedDistrict != null;

    final displayedItems = maxPreviewItems != null
        ? feedState.items.take(maxPreviewItems!).toList()
        : feedState.items;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (feedState.isFromCache)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.saffronContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.offline_pin_outlined, size: 16, color: AppColors.saffronDark),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.cachedFeedNotice,
                    style: const TextStyle(fontSize: 12, color: AppColors.saffronDark),
                  ),
                ),
              ],
            ),
          ),

        // Scope Toggle (My District vs All Odisha) for signed-in field roles
        if (canToggleDistrict) ...[
          Row(
            children: [
              ChoiceChip(
                label: Text('${s.myDistrict} (${user.assignedDistrict})'),
                selected: feedState.myDistrictOnly,
                onSelected: (_) => controller.toggleDistrictScope(true),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text(s.allOdisha),
                selected: !feedState.myDistrictOnly,
                onSelected: (_) => controller.toggleDistrictScope(false),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],

        // 5 Horizontal Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildFilterChip(s.filterAll, FeedFilterType.all, feedState.filter, controller),
              _buildFilterChip(
                  s.filterAnnouncements, FeedFilterType.announcements, feedState.filter, controller),
              _buildFilterChip(
                  s.filterOnlineEvents, FeedFilterType.onlineEvents, feedState.filter, controller),
              _buildFilterChip(
                  s.filterOfflineKendras, FeedFilterType.offlineEvents, feedState.filter, controller),
              _buildFilterChip(s.filterPrachar, FeedFilterType.prachar, feedState.filter, controller),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (feedState.isLoading && displayedItems.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator(color: AppColors.saffronPrimary)),
          )
        else if (feedState.error != null && displayedItems.isEmpty)
          EmptyStateCard(
            icon: Icons.cloud_off_outlined,
            title: 'Feed Unavailable',
            message: feedState.error!,
            actionLabel: 'Retry',
            onAction: controller.refresh,
          )
        else if (displayedItems.isEmpty)
          EmptyStateCard(
            icon: Icons.dynamic_feed_outlined,
            title: s.communityFeed,
            message: s.feedEmpty,
          )
        else ...[
          for (final item in displayedItems) FeedCard(item: item),
          if (maxPreviewItems == null && feedState.hasMore)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: OutlinedButton(
                  onPressed: feedState.isLoadingMore ? null : controller.loadMore,
                  child: feedState.isLoadingMore
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(s.loadMore),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildFilterChip(
    String label,
    FeedFilterType type,
    FeedFilterType current,
    FeedController controller,
  ) {
    final selected = type == current;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label, style: const TextStyle(fontSize: 12.5)),
        selected: selected,
        selectedColor: AppColors.saffronContainer,
        onSelected: (_) => controller.setFilter(type),
      ),
    );
  }
}
