// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - DISTRICT DETAIL SCREEN
// ==============================================================================
//
// What this file does:
// Displays comprehensive details of a selected district:
// 1. District info header (Code, Headquarters, Contact, Email, Notes, Status).
// 2. Active District Lead card with contact information.
// 3. Operational statistics (Total Centers, Active, Under Construction, Members).
// 4. List of all Meditation Centers belonging to this district.
// 5. Action to "Add Center in this District" (State Admin & District Lead).
// 6. Action to Edit District (State Admin & District Lead).
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/center_model.dart';
import '../../../models/district_model.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/centers_service.dart';
import '../../../services/districts_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';

class DistrictDetailScreen extends ConsumerWidget {
  final DistrictModel? district;
  final String? districtId;

  const DistrictDetailScreen({
    super.key,
    this.district,
    this.districtId,
  });

  bool _canEditDistrict(DistrictModel d, dynamic currentUser) {
    if (currentUser == null) return false;
    if (currentUser.isStateAdmin == true) return true;
    if (currentUser.isDistrictCoordinator == true) {
      final myDistrict = currentUser.assignedDistrict as String?;
      return myDistrict != null && myDistrict.toLowerCase() == d.name.toLowerCase();
    }
    return false;
  }

  bool _canAddCenterInDistrict(DistrictModel d, dynamic currentUser) {
    if (currentUser == null) return false;
    if (currentUser.isStateAdmin == true) return true;
    if (currentUser.isDistrictCoordinator == true) {
      final myDistrict = currentUser.assignedDistrict as String?;
      return myDistrict != null && myDistrict.toLowerCase() == d.name.toLowerCase();
    }
    return false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effectiveDistrictId = district?.id ?? districtId;

    if (effectiveDistrictId == null && district == null) {
      return AppScaffold(
        title: 'District Details',
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.map_outlined, size: 48, color: AppColors.textTertiary),
              const SizedBox(height: 12),
              const Text('District not found', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => context.go(RoutePaths.districts),
                child: const Text('Return to Districts List'),
              ),
            ],
          ),
        ),
      );
    }

    final districtAsync = ref.watch(districtDetailProvider(effectiveDistrictId!));
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;

    return districtAsync.when(
      loading: () => AppScaffold(
        title: district?.name ?? 'District Details',
        child: const Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => AppScaffold(
        title: district?.name ?? 'District Details',
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 40, color: AppColors.alertError),
              const SizedBox(height: 8),
              Text('Error: ${err.toString().replaceAll('Exception: ', '')}'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => ref.invalidate(districtDetailProvider(effectiveDistrictId)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (d) {
        final currentDistrict = d ?? district;
        if (currentDistrict == null) {
          return const AppScaffold(
            title: 'District Details',
            child: Center(child: Text('District not found.')),
          );
        }

        final canEdit = _canEditDistrict(currentDistrict, currentUser);
        final canAddCenter = _canAddCenterInDistrict(currentDistrict, currentUser);
        final isStateAdmin = currentUser?.isStateAdmin ?? false;

        final statsAsync = ref.watch(districtStatsProvider(currentDistrict.id));
        final centersFilter = CentersFilter(district: currentDistrict.name);
        final centersAsync = ref.watch(centersListProvider(centersFilter));

        final isActive = currentDistrict.status == 'active';

        return AppScaffold(
          title: '${currentDistrict.name} (${currentDistrict.code})',
          actions: [
            if (canEdit)
              IconButton(
                icon: const Icon(Icons.edit_outlined, color: AppColors.saffronPrimary),
                tooltip: 'Edit District Information',
                onPressed: () {
                  context.push(RoutePaths.editDistrict, extra: currentDistrict);
                },
              ),
          ],
          child: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(districtDetailProvider(currentDistrict.id));
              ref.invalidate(districtStatsProvider(currentDistrict.id));
              ref.invalidate(centersListProvider(centersFilter));
            },
            child: ListView(
              padding: AppDimensions.screenPadding,
              children: [
                // 1. District Header Card
                Card(
                  elevation: 0.8,
                  child: Padding(
                    padding: AppDimensions.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.saffronContainer,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.map_rounded, color: AppColors.saffronPrimary, size: 28),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          currentDistrict.name,
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: isActive
                                              ? AppColors.alertSuccess.withValues(alpha: 0.12)
                                              : Colors.grey.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          isActive ? 'Active District' : 'Inactive',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: isActive ? AppColors.alertSuccess : AppColors.textTertiary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Code: ${currentDistrict.code}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.saffronDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),

                        // Headquarters
                        Row(
                          children: [
                            const Icon(Icons.location_city, size: 16, color: AppColors.saffronPrimary),
                            const SizedBox(width: 8),
                            const Text('Headquarters: ', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            Expanded(
                              child: Text(
                                currentDistrict.headquarters ?? 'Not specified',
                                style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // Contact Number
                        if (currentDistrict.contactNumber != null && currentDistrict.contactNumber!.isNotEmpty) ...[
                          Row(
                            children: [
                              const Icon(Icons.phone, size: 16, color: AppColors.meditationGreen),
                              const SizedBox(width: 8),
                              const Text('Contact: ', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                              Expanded(
                                child: Text(
                                  currentDistrict.contactNumber!,
                                  style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.copy, size: 14),
                                tooltip: 'Copy Phone',
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: currentDistrict.contactNumber!));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Contact number copied!')),
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                        ],

                        // Email
                        if (currentDistrict.email != null && currentDistrict.email!.isNotEmpty) ...[
                          Row(
                            children: [
                              const Icon(Icons.email_outlined, size: 16, color: Colors.blue),
                              const SizedBox(width: 8),
                              const Text('Email: ', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                              Expanded(
                                child: Text(
                                  currentDistrict.email!,
                                  style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                                ),
                              ),
                            ],
                          ),
                        ],

                        if (currentDistrict.notes != null && currentDistrict.notes!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceLight,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              currentDistrict.notes!,
                              style: const TextStyle(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 2. District Lead Card
                Card(
                  elevation: 0.8,
                  child: Padding(
                    padding: AppDimensions.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.verified_user, size: 20, color: AppColors.saffronPrimary),
                                SizedBox(width: 8),
                                Text(
                                  'District Lead (ଜିଲ୍ଲା ସଂଯୋଜକ)',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            if (isStateAdmin)
                              TextButton.icon(
                                icon: const Icon(Icons.manage_accounts, size: 16),
                                label: Text(currentDistrict.districtLeadId != null ? 'Reassign' : 'Assign Lead'),
                                onPressed: () {
                                  context.push(RoutePaths.adminDistrictLeads);
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (currentDistrict.districtLeadName != null) ...[
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: AppColors.saffronPrimary,
                                foregroundColor: Colors.white,
                                child: Text(currentDistrict.districtLeadName![0].toUpperCase()),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      currentDistrict.districtLeadName!,
                                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                    ),
                                    if (currentDistrict.districtLeadPhone != null)
                                      Text(
                                        'Phone: ${currentDistrict.districtLeadPhone}',
                                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                      ),
                                    if (currentDistrict.districtLeadEmail != null)
                                      Text(
                                        'Email: ${currentDistrict.districtLeadEmail}',
                                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.amber.shade300),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.info_outline, size: 20, color: Colors.amber.shade900),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'No active District Lead is currently assigned to this district.',
                                    style: TextStyle(fontSize: 12, color: Colors.brown),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Operational Statistics Row
                statsAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (stats) {
                    final effectiveStats = stats;

                    return Card(
                      elevation: 0.5,
                      color: AppColors.surfaceLight,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildStatItem('Total Centers', '${effectiveStats.totalCenters}', AppColors.saffronPrimary),
                            const VerticalDivider(width: 1),
                            _buildStatItem('Active Centers', '${effectiveStats.activeCenters}', AppColors.meditationGreen),
                            const VerticalDivider(width: 1),
                            _buildStatItem('Building', '${effectiveStats.underConstructionCenters}', Colors.orange),
                            const VerticalDivider(width: 1),
                            _buildStatItem('Members', '${effectiveStats.totalActiveMembers}', Colors.blue),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),

                // 4. Centers in this District Section Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.temple_buddhist, size: 20, color: AppColors.saffronPrimary),
                        const SizedBox(width: 8),
                        Text(
                          'Kendras in ${currentDistrict.name}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    if (canAddCenter)
                      TextButton.icon(
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Center'),
                        onPressed: () {
                          context.push(RoutePaths.addCenter);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),

                // 5. Centers List
                centersAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(24.0),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (err, _) => Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text('Error loading centers: ${err.toString().replaceAll('Exception: ', '')}'),
                  ),
                  data: (centers) {
                    if (centers.isEmpty) {
                      return EmptyStateCard(
                        icon: Icons.temple_buddhist_outlined,
                        title: 'No Kendras in this District',
                        message: canAddCenter
                            ? 'Tap "Add Center" above to register the first meditation center in ${currentDistrict.name}.'
                            : 'No meditation centers registered in this district yet.',
                      );
                    }

                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: centers.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final center = centers[idx];
                        return _buildCenterRowCard(context, center);
                      },
                    );
                  },
                ),
                const SizedBox(height: 48),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _buildCenterRowCard(BuildContext context, CenterModel center) {
    final isActive = center.status == 'active';
    final isBuilding = center.status == 'under_construction';

    final Color statusColor = isActive
        ? AppColors.alertSuccess
        : (isBuilding ? Colors.orange : AppColors.textTertiary);

    return Card(
      elevation: 0.5,
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.saffronContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Center(
            child: Icon(Icons.temple_buddhist, color: AppColors.saffronPrimary, size: 22),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                center.name,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ),
            if (center.code != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.saffronContainer,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  center.code!,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.saffronDark),
                ),
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 3),
            Row(
              children: [
                Text(
                  '${center.villageOrCity ?? center.block ?? 'Odisha'} • ${center.seatingCapacity} seats',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const Spacer(),
                Text(
                  isActive ? 'Active' : (isBuilding ? 'Building' : 'Inactive'),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: statusColor),
                ),
              ],
            ),
            if (center.inchargeName != null) ...[
              const SizedBox(height: 2),
              Text(
                'In-charge: ${center.inchargeName}',
                style: const TextStyle(fontSize: 11, color: AppColors.saffronDark, fontWeight: FontWeight.w500),
              ),
            ],
          ],
        ),
        trailing: const Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
        onTap: () {
          context.push(RoutePaths.centerDetail, extra: center);
        },
      ),
    );
  }
}

