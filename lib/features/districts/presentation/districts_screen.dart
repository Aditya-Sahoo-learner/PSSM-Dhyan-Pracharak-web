// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - DISTRICT DIRECTORY & MANAGEMENT SCREEN
// ==============================================================================
//
// What this file does:
// Displays the directory of all 30 districts in Odisha with:
// 1. Live database queries via `districtsListProvider`.
// 2. Real-time text search and status filtering (All, Active, Inactive).
// 3. State-wide summary banner (Total Districts, Active Centers, Active Members).
// 4. Role-based experience:
//    - State Admin: Full management, FAB to register new district, view all 30.
//    - District Lead: Prominent "My District" card with quick management links.
//    - Centre In-charge & Master/Volunteer: Directory access and center lookup.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/district_model.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/districts_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';

class DistrictsScreen extends ConsumerStatefulWidget {
  const DistrictsScreen({super.key});

  @override
  ConsumerState<DistrictsScreen> createState() => _DistrictsScreenState();
}

class _DistrictsScreenState extends ConsumerState<DistrictsScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedStatus = 'all'; // 'all', 'active', 'inactive'

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final isStateAdmin = currentUser?.isStateAdmin ?? false;
    final isDistrictLead = currentUser?.isDistrictCoordinator ?? false;
    final myDistrictName = currentUser?.assignedDistrict;
    final isDemo = ref.watch(isDemoModeProvider);

    final currentFilter = DistrictsFilter(
      searchQuery: _searchQuery,
      status: _selectedStatus,
    );

    final districtsAsync = ref.watch(districtsListProvider(currentFilter));
    final myDistrictAsync = isDistrictLead ? ref.watch(myDistrictProvider) : null;

    return AppScaffold(
      title: 'Districts (ଜିଲ୍ଲା ସଂଯୋଜନା)',
      floatingActionButton: isStateAdmin
          ? FloatingActionButton.extended(
              onPressed: () => context.go(RoutePaths.addDistrict),
              icon: const Icon(Icons.add_location_alt_rounded),
              label: const Text('Add District'),
              tooltip: 'Register a new district',
            )
          : null,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(districtsListProvider(currentFilter));
          if (isDistrictLead) {
            ref.invalidate(myDistrictProvider);
          }
        },
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            // Demo mode notice banner
            if (isDemo)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.saffronContainer,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.saffronPrimary.withValues(alpha: 0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, size: 20, color: AppColors.onSaffronContainer),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Demo mode — Showing all 30 Odisha administrative districts preview.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.onSaffronContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // District Lead: Dedicated "My Assigned District" Card
            if (isDistrictLead && myDistrictAsync != null)
              myDistrictAsync.when(
                data: (district) {
                  if (district == null) return const SizedBox.shrink();
                  return _buildMyDistrictBanner(context, district);
                },
                loading: () => const LinearProgressIndicator(),
                error: (_, __) => const SizedBox.shrink(),
              ),

            // State Summary Row
            _buildStateSummaryBar(ref),
            const SizedBox(height: 12),

            // Search Bar
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search district by name, code (OD-KHO), HQ, or lead...',
                prefixIcon: const Icon(Icons.search, color: AppColors.saffronPrimary),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
              ),
              onChanged: (val) {
                setState(() => _searchQuery = val);
              },
            ),
            const SizedBox(height: 10),

            // Status Filter Chips
            Row(
              children: [
                const Text(
                  'Status:',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('All 30'),
                  selected: _selectedStatus == 'all',
                  onSelected: (sel) {
                    if (sel) setState(() => _selectedStatus = 'all');
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Active'),
                  selected: _selectedStatus == 'active',
                  onSelected: (sel) {
                    if (sel) setState(() => _selectedStatus = 'active');
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Inactive'),
                  selected: _selectedStatus == 'inactive',
                  onSelected: (sel) {
                    if (sel) setState(() => _selectedStatus = 'inactive');
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),

            // District List Content
            districtsAsync.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(32.0),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      const Icon(Icons.error_outline, size: 40, color: AppColors.alertError),
                      const SizedBox(height: 8),
                      Text('Error loading districts: ${err.toString().replaceAll('Exception: ', '')}'),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => ref.invalidate(districtsListProvider(currentFilter)),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (districts) {
                if (districts.isEmpty) {
                  return EmptyStateCard(
                    icon: Icons.map_outlined,
                    title: 'No Districts Found',
                    message: _searchQuery.isNotEmpty
                        ? 'No district matched your search criteria "$_searchQuery".'
                        : 'No districts registered in this category.',
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: districts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final d = districts[index];
                    final isMyDistrict = myDistrictName != null &&
                        d.name.toLowerCase() == myDistrictName.toLowerCase();

                    return _buildDistrictCard(context, d, isMyDistrict: isMyDistrict, isStateAdmin: isStateAdmin);
                  },
                );
              },
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildStateSummaryBar(WidgetRef ref) {
    final statsAsync = ref.watch(stateCenterStatsProvider);
    final stats = statsAsync.valueOrNull ??
        const StateCenterStats(
          totalCenters: 0,
          activeCenters: 0,
          underConstruction: 0,
          totalDistricts: 30,
          activeDistricts: 30,
        );

    return Card(
      elevation: 0.5,
      color: AppColors.surfaceLight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildStatCol('Districts', '${stats.activeDistricts}/${stats.totalDistricts}', Icons.map_rounded, AppColors.saffronPrimary),
            const VerticalDivider(width: 1),
            _buildStatCol('Centers', '${stats.activeCenters}', Icons.temple_buddhist, AppColors.meditationGreen),
            const VerticalDivider(width: 1),
            _buildStatCol('Building', '${stats.underConstruction}', Icons.construction, Colors.orange),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCol(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Text(
              value,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _buildMyDistrictBanner(BuildContext context, DistrictModel d) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F8E9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.meditationGreen, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: AppColors.meditationGreen,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.star_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'My District: ${d.name} (${d.code})',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.meditationGreenDark,
                        ),
                      ),
                      Text(
                        'Headquarters: ${d.headquarters ?? 'Main Center'}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    context.push(RoutePaths.districtDetail, extra: d);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.meditationGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  child: const Text('Manage District'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '${d.totalCenters} Centers registered',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                const Text(' • '),
                Text(
                  '${d.totalActiveMembers} Active Members',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDistrictCard(
    BuildContext context,
    DistrictModel d, {
    required bool isMyDistrict,
    required bool isStateAdmin,
  }) {
    final isActive = d.status == 'active';

    return Card(
      elevation: 0.8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: isMyDistrict
            ? const BorderSide(color: AppColors.meditationGreen, width: 1.5)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          context.push(RoutePaths.districtDetail, extra: d);
        },
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isMyDistrict
                          ? AppColors.meditationGreen.withValues(alpha: 0.15)
                          : AppColors.saffronContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        d.code.replaceFirst('OD-', ''),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isMyDistrict ? AppColors.meditationGreenDark : AppColors.saffronPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                d.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isActive
                                    ? AppColors.alertSuccess.withValues(alpha: 0.12)
                                    : Colors.grey.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                isActive ? 'Active' : 'Inactive',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: isActive ? AppColors.alertSuccess : AppColors.textTertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(Icons.location_city, size: 13, color: AppColors.textSecondary),
                            const SizedBox(width: 4),
                            Text(
                              'HQ: ${d.headquarters ?? 'Not set'}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                            const SizedBox(width: 8),
                            const Text('•', style: TextStyle(color: AppColors.textTertiary)),
                            const SizedBox(width: 8),
                            Text(
                              d.code,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.saffronDark,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textTertiary),
                ],
              ),
              const Divider(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.person, size: 14, color: AppColors.saffronPrimary),
                      const SizedBox(width: 4),
                      Text(
                        d.districtLeadName != null
                            ? 'Lead: ${d.districtLeadName}'
                            : (d.districtLeadId != null ? 'Lead Assigned' : 'No Lead Assigned'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: d.districtLeadId != null ? FontWeight.w600 : FontWeight.normal,
                          color: d.districtLeadId != null ? AppColors.textPrimary : AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.saffronContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${d.totalCenters} Centers',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.saffronDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${d.totalActiveMembers} Members',
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

