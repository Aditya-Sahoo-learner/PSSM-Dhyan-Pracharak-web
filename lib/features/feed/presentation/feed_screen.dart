import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../services/feed_service.dart';
import '../../../../shared/widgets/app_scaffold.dart';
import 'widgets/feed_stream_section.dart';

class FeedScreen extends ConsumerWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);

    return AppScaffold(
      title: s.communityFeed,
      child: RefreshIndicator(
        onRefresh: () => ref.read(feedControllerProvider.notifier).refresh(),
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: const [
            FeedStreamSection(),
          ],
        ),
      ),
    );
  }
}
