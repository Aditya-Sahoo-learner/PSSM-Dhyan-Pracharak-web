// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - DHYANA KENDRAS & CENTERS DIRECTORY
// ==============================================================================
//
// What this file does:
// Displays the directory of meditation pyramids, halls, and Kendras across Odisha.
// Features:
// 1. Live database queries via `centersListProvider` with real-time district,
//    block, center type, status, and text search filtering.
// 2. Summary stats header (Total Centers, Active, Under Construction).
// 3. Clear mobile-first card design displaying center code, in-charge, address,
//    capacity, meditation schedules, and Google Maps location button.
// 4. Role-based permissions:
//    - State Admin & District Coordinator see the (+) Floating Action Button to add centers.
//    - Edit button appears only for authorized users (State Admin, District Coordinator
//      in their district, or Center In-Charge for their assigned center).
// 5. Interactive Demo Mode banner: "Demo data — not saved".
// 6. Empty states, loading spinners, and error retry handling.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/center_model.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/centers_service.dart';
import '../../../services/districts_service.dart';
import '../../../services/storage_service.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';

class CentersScreen extends ConsumerStatefulWidget {
  const CentersScreen({super.key});

  @override
  ConsumerState<CentersScreen> createState() => _CentersScreenState();
}

class _CentersScreenState extends ConsumerState<CentersScreen> {
  String _selectedDistrict = 'All Districts';
  final String _selectedBlock = 'All Blocks';
  String _selectedCenterType = 'All Types';
  String _selectedStatus = 'all'; // 'all', 'active', 'under_construction', 'inactive'
  bool _sortAlphabetical = false;

  final _searchController = TextEditingController();
  final _blockController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    _blockController.dispose();
    super.dispose();
  }

  /// Checks whether the authenticated user has permission to add new centers:
  bool _canAddCenter(UserRole role, [dynamic currentUser]) {
    if (role == UserRole.stateAdmin) return true;
    if (role == UserRole.districtCoordinator) {
      if (currentUser == null) return false;
      return currentUser.isApproved == true;
    }
    return false;
  }

  /// Checks whether the authenticated user has permission to edit a specific center:
  bool _canEditCenter(CenterModel center, dynamic currentUser) {
    if (currentUser == null) return false;
    final role = currentUser.role as UserRole? ?? UserRole.volunteerMaster;

    // State Admin can edit all centers across Odisha
    if (role == UserRole.stateAdmin) return true;

    // District Coordinator can edit centers only in their assigned district (if approved)
    if (role == UserRole.districtCoordinator) {
      if (currentUser.isApproved != true) return false;
      final myDistrict = currentUser.assignedDistrict as String?;
      return myDistrict != null && myDistrict.toLowerCase() == center.district.toLowerCase();
    }

    // Center In-Charge can edit ONLY their own assigned center
    if (role == UserRole.centerInCharge) {
      final myCenterId = currentUser.assignedCenterId as String?;
      return myCenterId != null && (myCenterId == center.id);
    }

    // Volunteers cannot edit centers
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final userRole = currentUser?.role ?? UserRole.volunteerMaster;
    final isDemo = ref.watch(isDemoModeProvider);

    // Build the filter parameter object
    final currentFilter = CentersFilter(
      searchQuery: _searchQuery,
      district: _selectedDistrict,
      block: _selectedBlock,
      centerType: _selectedCenterType,
      status: _selectedStatus,
      sortAlphabetical: _sortAlphabetical,
    );

    final centersAsync = ref.watch(centersListProvider(currentFilter));
    final statsAsync = ref.watch(stateCenterStatsProvider);

    return AppScaffold(
      title: 'Dhyana Kendras (କେନ୍ଦ୍ର)',
      floatingActionButton: _canAddCenter(userRole, currentUser)
          ? FloatingActionButton.extended(
              onPressed: () => context.go(RoutePaths.addCenter),
              icon: const Icon(Icons.add),
              label: const Text('Add Center'),
              tooltip: 'Register a new Dhyana Kendra',
            )
          : null,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(centersListProvider(currentFilter));
          ref.invalidate(stateCenterStatsProvider);
        },
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            // Demo Mode Warning Banner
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
                        'Demo data — not saved. Connect Supabase credentials in .env for real cloud synchronization.',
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

            // Summary Statistics Chips
            statsAsync.when(
              data: (stats) {
                return Card(
                  elevation: 0.5,
                  margin: const EdgeInsets.only(bottom: 12),
                  color: AppColors.surfaceLight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatChip('Total Centers', '${stats.totalCenters}', AppColors.saffronPrimary),
                        const VerticalDivider(width: 1),
                        _buildStatChip('Active', '${stats.activeCenters}', AppColors.meditationGreen),
                        const VerticalDivider(width: 1),
                        _buildStatChip('Building', '${stats.underConstruction}', Colors.orange),
                        const VerticalDivider(width: 1),
                        _buildStatChip('Districts', '${stats.activeDistricts}/30', Colors.blueGrey),
                      ],
                    ),
                  ),
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),

            // Search Bar
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search kendra by name, code (KHO-001), district, block...',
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
            const SizedBox(height: 12),

            // Filter Expandable Card
            Card(
              elevation: 0.5,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Filters & Sorting',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                        ),
                        // Sort toggle button
                        InkWell(
                          onTap: () {
                            setState(() => _sortAlphabetical = !_sortAlphabetical);
                          },
                          borderRadius: BorderRadius.circular(4),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            child: Row(
                              children: [
                                Icon(
                                  _sortAlphabetical ? Icons.sort_by_alpha : Icons.access_time,
                                  size: 16,
                                  color: AppColors.saffronPrimary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _sortAlphabetical ? 'A - Z' : 'Recent',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.saffronPrimary),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Row 1: District & Status
                    Row(
                      children: [
                        // District Filter Dropdown
                        Expanded(
                          flex: 3,
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _selectedDistrict,
                              icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.saffronPrimary),
                              items: ['All Districts', ...AppConstants.odishaDistricts].map((d) {
                                return DropdownMenuItem<String>(
                                  value: d,
                                  child: Text(
                                    d,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedDistrict = val);
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const VerticalDivider(width: 1),
                        const SizedBox(width: 8),

                        // Status Filter Dropdown
                        Expanded(
                          flex: 2,
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _selectedStatus,
                              icon: const Icon(Icons.tune, size: 18, color: AppColors.saffronPrimary),
                              items: const [
                                DropdownMenuItem(value: 'all', child: Text('All Status', style: TextStyle(fontSize: 13))),
                                DropdownMenuItem(value: 'active', child: Text('Active', style: TextStyle(fontSize: 13))),
                                DropdownMenuItem(
                                    value: 'under_construction',
                                    child: Text('Building', style: TextStyle(fontSize: 13))),
                                DropdownMenuItem(value: 'inactive', child: Text('Inactive', style: TextStyle(fontSize: 13))),
                              ],
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedStatus = val);
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16),

                    // Row 2: Center Type Filter
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedCenterType,
                        icon: const Icon(Icons.category_outlined, size: 18, color: AppColors.saffronPrimary),
                        items: ['All Types', ...AppConstants.centerTypes].map((t) {
                          return DropdownMenuItem<String>(
                            value: t,
                            child: Text(t, style: const TextStyle(fontSize: 13)),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedCenterType = val);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Centers List
            centersAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 48.0),
                child: Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: AppColors.saffronPrimary),
                      SizedBox(height: 16),
                      Text('Loading Dhyana Kendras...', style: TextStyle(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ),
              error: (err, stack) => Card(
                color: AppColors.alertError.withValues(alpha: 0.05),
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_off, size: 48, color: AppColors.alertError),
                      const SizedBox(height: 12),
                      const Text(
                        'Failed to load centers',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        err.toString().replaceAll('Exception: ', '').replaceAll('DatabaseFailure: ', ''),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                        onPressed: () => ref.invalidate(centersListProvider(currentFilter)),
                      ),
                    ],
                  ),
                ),
              ),
              data: (centers) {
                if (centers.isEmpty) {
                  return EmptyStateCard(
                    icon: Icons.temple_buddhist_outlined,
                    title: _searchQuery.isNotEmpty ||
                            _selectedDistrict != 'All Districts' ||
                            _selectedStatus != 'all' ||
                            _selectedCenterType != 'All Types'
                        ? 'No Kendras match your search'
                        : 'No Dhyana Kendras registered yet',
                    message: _searchQuery.isNotEmpty
                        ? 'Try adjusting your filters or search query.'
                        : 'Be the first to register a meditation center.',
                    actionLabel: _canAddCenter(userRole, currentUser) ? 'Add First Center' : null,
                    onAction: _canAddCenter(userRole, currentUser) ? () => context.go(RoutePaths.addCenter) : null,
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
                      child: Text(
                        'Showing ${centers.length} Kendra${centers.length > 1 ? 's' : ''}'
                        '${_sortAlphabetical ? ' (Alphabetical A-Z)' : ''}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...centers.map((center) => _buildCenterCard(center, currentUser)),
                  ],
                );
              },
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }

  Widget _buildStatChip(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: color),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  /// Builds a single Kendra card with full operational details
  Widget _buildCenterCard(CenterModel center, dynamic currentUser) {
    final canEdit = _canEditCenter(center, currentUser);

    Color statusColor;
    Color statusBg;
    String statusTitle;

    switch (center.status) {
      case 'active':
        statusColor = AppColors.alertSuccess;
        statusBg = AppColors.alertSuccess.withValues(alpha: 0.12);
        statusTitle = 'Active';
        break;
      case 'under_construction':
        statusColor = AppColors.saffronPrimary;
        statusBg = AppColors.saffronContainer;
        statusTitle = 'Building';
        break;
      case 'inactive':
      default:
        statusColor = AppColors.textTertiary;
        statusBg = Colors.grey.withValues(alpha: 0.15);
        statusTitle = 'Inactive';
        break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0.8,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          context.push(RoutePaths.centerDetail, extra: center);
        },
        child: Padding(
          padding: AppDimensions.cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Header: Thumbnail, Name, Code, Type & Status
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildCenterThumbnail(center),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                center.name,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                              ),
                            ),
                            if (center.code != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.saffronPrimary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                center.centerType,
                                style: const TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.saffronPrimary),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: statusBg,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                statusTitle,
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: statusColor),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (canEdit)
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, color: AppColors.saffronPrimary, size: 20),
                      tooltip: 'Edit Kendra Details',
                      onPressed: () {
                        context.push(RoutePaths.editCenter, extra: center);
                      },
                    ),
                ],
              ),
              const Divider(height: 20),

              // District & Location Information
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 16, color: AppColors.saffronPrimary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${center.villageOrCity != null ? '${center.villageOrCity}, ' : ''}${center.block != null ? '${center.block}, ' : ''}${center.district}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
              if (center.address != null && center.address!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(left: 22.0),
                  child: Text(
                    center.address!,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
              ],
              const SizedBox(height: 10),

              // Meditation Timings & Capacity Row
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.schedule, size: 16, color: AppColors.textSecondary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            center.openingTime != null && center.closingTime != null
                                ? '${center.openingTime} - ${center.closingTime}'
                                : center.meditationTimings,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(Icons.people_outline, size: 16, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        '${center.seatingCapacity} seats',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ],
              ),

              // In-charge display
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.person_pin_circle_outlined, size: 16, color: AppColors.saffronDark),
                  const SizedBox(width: 6),
                  Text(
                    center.inchargeName != null
                        ? 'In-charge: ${center.inchargeName}'
                        : (center.inchargeId != null ? 'In-charge Assigned' : 'No In-charge Assigned'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: center.inchargeId != null ? FontWeight.w600 : FontWeight.normal,
                      color: center.inchargeId != null ? AppColors.textPrimary : AppColors.textTertiary,
                    ),
                  ),
                ],
              ),

              // Notes / Pyramid Details
              if (center.notes != null && center.notes!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    center.notes!,
                    style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.textSecondary),
                  ),
                ),
              ],

              // Action Buttons: Google Maps Link
              if (center.mapUrl != null && center.mapUrl!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    icon: const Icon(Icons.map_outlined, size: 16),
                    label: const Text('Open Location Map', style: TextStyle(fontSize: 12)),
                    onPressed: () {
                      _showMapDialog(context, center);
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCenterThumbnail(CenterModel center) {
    final photos = ref.watch(centerPhotosProvider(center.id)).valueOrNull;
    final primaryPhoto = photos?.where((p) => p.isPrimary).firstOrNull ?? photos?.firstOrNull;
    final storagePath = primaryPhoto?.storagePath ?? center.photoUrl;

    if (storagePath != null && storagePath.isNotEmpty) {
      final demoBytes = StorageService.getCachedDemoBytes(storagePath);
      if (demoBytes != null) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.memory(demoBytes, width: 48, height: 48, fit: BoxFit.cover),
        );
      }
      final signedUrlAsync = ref.watch(signedCenterPhotoUrlProvider(storagePath));
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 48,
          height: 48,
          child: signedUrlAsync.when(
            data: (url) {
              if (url != null && url.isNotEmpty) {
                return Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _buildPlaceholderIcon(),
                );
              }
              return _buildPlaceholderIcon();
            },
            loading: () => Container(
              color: AppColors.saffronContainer,
              child: const Center(child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))),
            ),
            error: (_, __) => _buildPlaceholderIcon(),
          ),
        ),
      );
    }
    return _buildPlaceholderIcon();
  }

  Widget _buildPlaceholderIcon() {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.saffronContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Center(
        child: Icon(Icons.temple_buddhist, color: AppColors.saffronPrimary, size: 24),
      ),
    );
  }

  void _showMapDialog(BuildContext context, CenterModel center) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(center.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Google Maps Location URL:'),
            const SizedBox(height: 8),
            SelectableText(
              center.mapUrl ?? '',
              style: const TextStyle(fontSize: 12, color: Colors.blue),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: center.mapUrl ?? ''));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Map URL copied to clipboard!')),
              );
            },
            child: const Text('Copy Link'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
