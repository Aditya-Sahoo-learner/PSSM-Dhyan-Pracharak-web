import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../models/feed_item_model.dart';
import '../../../../routing/route_paths.dart';
import '../../../../services/auth_service.dart';
import '../../../../services/feed_service.dart';
import '../../../../services/storage_service.dart';

class FeedCard extends ConsumerWidget {
  final FeedItemModel item;

  const FeedCard({super.key, required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final isAuthenticated = ref.watch(currentUserProfileProvider).valueOrNull != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: item.isPinned ? 1.5 : 0.8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDimensions.radiusMedium),
        side: item.isPinned
            ? const BorderSide(color: AppColors.saffronPrimary, width: 1.2)
            : BorderSide(color: AppColors.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: AppDimensions.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(s),
            const SizedBox(height: 10),
            Text(
              item.title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${item.authorDisplay} • ${item.formattedDate}',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            if (item.body.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                item.body,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary, height: 1.4),
              ),
            ],
            if (item.isEvent) _buildEventDetails(context, s),
            if (item.isPrachar) _buildPracharImpact(),
            if (item.photoUrls.isNotEmpty) _buildLazyPrimaryPhoto(context, ref),
            if ((item.isAnnouncement || item.isEvent) &&
                item.actionUrl != null &&
                item.actionUrl!.isNotEmpty) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                icon: Icon(
                  item.isEvent ? Icons.app_registration_rounded : Icons.open_in_new,
                  size: 16,
                ),
                label: Text(
                  item.actionLabel?.isNotEmpty == true
                      ? item.actionLabel!
                      : (item.isEvent ? 'Register / Enrol' : 'Open Link'),
                ),
                onPressed: () => _launchExternal(item.actionUrl!),
              ),
            ],
            const Divider(height: 20),
            _buildActionBar(context, ref, s, isAuthenticated),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(AppStrings s) {
    Color badgeBg;
    Color badgeFg;
    String badgeText;
    IconData badgeIcon;

    if (item.isAnnouncement) {
      badgeBg = AppColors.saffronContainer;
      badgeFg = AppColors.saffronDark;
      badgeText = s.filterAnnouncements;
      badgeIcon = Icons.campaign_rounded;
    } else if (item.isEvent) {
      final isOnline = item.deliveryMode == 'online' || item.deliveryMode == 'hybrid';
      badgeBg = isOnline ? const Color(0xFFE3F2FD) : const Color(0xFFE8F5E9);
      badgeFg = isOnline ? const Color(0xFF1565C0) : AppColors.meditationGreen;
      badgeText = item.deliveryMode == 'online'
          ? 'Online'
          : (item.deliveryMode == 'hybrid' ? 'Hybrid' : 'Kendra Event');
      badgeIcon = isOnline ? Icons.videocam_rounded : Icons.event_rounded;
    } else {
      badgeBg = const Color(0xFFF3E5F5);
      badgeFg = const Color(0xFF6A1B9A);
      badgeText = s.filterPrachar;
      badgeIcon = Icons.self_improvement_rounded;
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(6)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(badgeIcon, size: 13, color: badgeFg),
              const SizedBox(width: 4),
              Text(
                badgeText,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: badgeFg),
              ),
            ],
          ),
        ),
        if (item.isPinned)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.saffronPrimary,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.push_pin, size: 12, color: Colors.white),
                const SizedBox(width: 3),
                Text(
                  s.pinnedLabel,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            item.district,
            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildEventDetails(BuildContext context, AppStrings s) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (item.venue != null && item.venue!.isNotEmpty)
            Row(
              children: [
                const Icon(Icons.place_outlined, size: 15, color: AppColors.meditationGreen),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${item.venue}${item.startTime != null ? ' • ${item.startTime}' : ''}',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (item.eventLanguage != null)
                Chip(
                  label: Text(item.eventLanguage!.toUpperCase(), style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                ),
              if (item.status == 'completed' && item.actualAttendees != null)
                Chip(
                  avatar: const Icon(Icons.groups, size: 14, color: AppColors.meditationGreen),
                  label: Text('${item.actualAttendees} Attended', style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          if (item.hasOnlineJoin) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.meditationGreen,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.video_call_rounded, size: 18),
                label: Text(s.joinOnline),
                onPressed: () => _launchExternal(item.meetingUrl!),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPracharImpact() {
    final attendees = item.attendeeCount ?? 0;
    final firstTimers = item.firstTimeMeditatorCount ?? 0;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          Chip(
            avatar: const Icon(Icons.groups_rounded, size: 15, color: AppColors.saffronDark),
            label: Text('$attendees Meditators', style: const TextStyle(fontSize: 11.5)),
            visualDensity: VisualDensity.compact,
          ),
          if (firstTimers > 0)
            Chip(
              avatar: const Icon(Icons.auto_awesome, size: 15, color: AppColors.meditationGreen),
              label: Text('$firstTimers First-Timers', style: const TextStyle(fontSize: 11.5)),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }

  Widget _buildLazyPrimaryPhoto(BuildContext context, WidgetRef ref) {
    final firstPath = item.photoUrls.first;
    final extraCount = item.photoUrls.length - 1;

    final AsyncValue<String?> urlAsync;
    if (item.isAnnouncement) {
      urlAsync = ref.watch(signedAnnouncementPhotoUrlProvider(firstPath));
    } else if (item.isEvent) {
      urlAsync = ref.watch(signedEventPhotoUrlProvider(firstPath));
    } else {
      urlAsync = ref.watch(signedPhotoUrlProvider(firstPath));
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: InkWell(
        onTap: () => _openPhotoGalleryDialog(context, ref),
        borderRadius: BorderRadius.circular(10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            alignment: Alignment.bottomRight,
            children: [
              Container(
                height: 190,
                width: double.infinity,
                color: Colors.grey.shade200,
                child: urlAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  error: (_, __) => const Center(child: Icon(Icons.broken_image_outlined, size: 36)),
                  data: (url) {
                    if (url == null || url.isEmpty) {
                      return const Center(child: Icon(Icons.image_outlined, size: 36, color: Colors.grey));
                    }
                    return Image.network(url, fit: BoxFit.cover, width: double.infinity);
                  },
                ),
              ),
              if (extraCount > 0)
                Container(
                  margin: const EdgeInsets.all(8),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '+$extraCount',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12.5),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionBar(
    BuildContext context,
    WidgetRef ref,
    AppStrings s,
    bool isAuthenticated,
  ) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // 1. Atmavandan 🙏 reaction toggle
        TextButton.icon(
          onPressed: () async {
            if (!isAuthenticated) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Please sign in to send Atmavandan 🙏'),
                  action: SnackBarAction(
                    label: s.signIn,
                    onPressed: () => context.go(RoutePaths.login),
                  ),
                ),
              );
              return;
            }
            try {
              await ref.read(feedControllerProvider.notifier).toggleAtmavandan(item);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
              }
            }
          },
          icon: Text(
            '🙏',
            style: TextStyle(fontSize: item.userHasReacted ? 17 : 15),
          ),
          label: Text(
            '${s.atmavandan} (${item.atmavandanCount})',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: item.userHasReacted ? FontWeight.bold : FontWeight.w500,
              color: item.userHasReacted ? AppColors.saffronDark : AppColors.textSecondary,
            ),
          ),
        ),

        // 2. I'm Attending toggle + safe attendee list modal (Events only)
        if (item.isEvent)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton.icon(
                onPressed: () async {
                  if (!isAuthenticated) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text("Please sign in to mark I'm Attending"),
                        action: SnackBarAction(
                          label: s.signIn,
                          onPressed: () => context.go(RoutePaths.login),
                        ),
                      ),
                    );
                    return;
                  }
                  try {
                    await ref.read(feedControllerProvider.notifier).toggleAttending(item);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
                    }
                  }
                },
                icon: Icon(
                  item.userIsAttending ? Icons.check_circle : Icons.event_available_outlined,
                  size: 16,
                  color: item.userIsAttending ? AppColors.meditationGreen : AppColors.textSecondary,
                ),
                label: Text(
                  item.userIsAttending ? s.attendingLabel : s.imAttending,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: item.userIsAttending ? FontWeight.bold : FontWeight.w500,
                    color: item.userIsAttending ? AppColors.meditationGreen : AppColors.textSecondary,
                  ),
                ),
              ),
              InkWell(
                onTap: () {
                  if (!isAuthenticated) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Sign in to view attending members.')),
                    );
                    return;
                  }
                  _openAttendeesModal(context, ref, s);
                },
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    '(${item.attendingCount})',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.saffronDark,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ],
          ),

        // 3. Share to WhatsApp
        TextButton.icon(
          onPressed: () => _shareToWhatsApp(item),
          icon: const Icon(Icons.share_outlined, size: 16, color: AppColors.meditationGreen),
          label: Text(
            s.shareWhatsApp,
            style: const TextStyle(fontSize: 12.5, color: AppColors.meditationGreen),
          ),
        ),
      ],
    );
  }

  void _openPhotoGalleryDialog(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: SizedBox(
          width: 480,
          height: 380,
          child: Column(
            children: [
              AppBar(
                title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                automaticallyImplyLeading: false,
                actions: [
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  itemCount: item.photoUrls.length,
                  itemBuilder: (_, index) {
                    final path = item.photoUrls[index];
                    return Consumer(
                      builder: (_, innerRef, __) {
                        final asyncUrl = item.isAnnouncement
                            ? innerRef.watch(signedAnnouncementPhotoUrlProvider(path))
                            : (item.isEvent
                                ? innerRef.watch(signedEventPhotoUrlProvider(path))
                                : innerRef.watch(signedPhotoUrlProvider(path)));
                        return asyncUrl.when(
                          loading: () => const Center(child: CircularProgressIndicator()),
                          error: (_, __) => const Center(child: Icon(Icons.broken_image_outlined)),
                          data: (url) => url == null
                              ? const Center(child: Icon(Icons.image_outlined))
                              : InteractiveViewer(
                                  child: Image.network(url, fit: BoxFit.contain),
                                ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAttendeesModal(BuildContext context, WidgetRef ref, AppStrings s) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${s.whosAttending} (${item.attendingCount})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: FutureBuilder<List<EventAttendeeModel>>(
                  future: ref.read(feedServiceProvider).fetchEventAttendees(item.itemId),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
                    }
                    final attendees = snapshot.data ?? const [];
                    if (attendees.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text('No attendees marked yet.'),
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: attendees.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, idx) {
                        final a = attendees[idx];
                        return ListTile(
                          dense: true,
                          leading: const CircleAvatar(
                            radius: 16,
                            backgroundColor: AppColors.saffronContainer,
                            child: Icon(Icons.person, size: 18, color: AppColors.saffronDark),
                          ),
                          title: Text(a.fullName),
                          subtitle: Text(
                            [if (a.role != null) a.role!, if (a.assignedDistrict != null) a.assignedDistrict!]
                                .join(' • '),
                            style: const TextStyle(fontSize: 12),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _shareToWhatsApp(FeedItemModel item) async {
    final text = StringBuffer()
      ..writeln('*${item.title}*')
      ..writeln('${item.district} • ${item.formattedDate}');
    if (item.venue != null && item.venue!.isNotEmpty) {
      text.writeln('Venue: ${item.venue}');
    }
    if (item.hasOnlineJoin) {
      text.writeln('Join: ${item.meetingUrl}');
    }
    text.writeln('https://pssmodishadhyanprachar.vercel.app/');

    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text.toString())}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _launchExternal(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
