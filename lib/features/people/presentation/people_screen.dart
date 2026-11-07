// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MASTERS & VOLUNTEERS DIRECTORY
// ==============================================================================
//
// What this file does:
// Displays the directory of registered meditation masters, center in-charges,
// district coordinators, and active volunteers across Odisha.
//
// Privacy and Authorization Rules:
// 1. Masters & Volunteers: Access to the state directory is blocked. They see a
//    peaceful informational card explaining that the directory is restricted to coordinators.
// 2. District Coordinators: Can see members strictly from their assigned district.
// 3. State Admins: Can see all members statewide across all 30 districts.
// 4. Phone numbers are shown only to authorized coordinators/admins.
//
// Who can edit this:
// Safe to customize visible labels and filter chips marked with `[CUSTOMIZE HERE]`.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../models/app_user.dart';
import '../../../models/user_role.dart';
import '../../../routing/route_paths.dart';
import '../../../services/auth_service.dart';
import '../../../services/people_service.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/empty_state_card.dart';
import '../../../shared/widgets/role_badge.dart';
import '../../../shared/widgets/secure_image_widget.dart';

class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedDistrict = 'All Districts';
  UserRole? _selectedRoleFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userProfileAsync = ref.watch(currentUserProfileProvider);
    final currentUser = userProfileAsync.valueOrNull;
    final userRole = currentUser?.role ?? UserRole.volunteerMaster;
    final isDemo = ref.watch(isDemoModeProvider);

    // -------------------------------------------------------------------------
    // 1. Volunteer Privacy Guard:
    // Masters & Volunteers must NOT see the directory
    // -------------------------------------------------------------------------
    if (userRole == UserRole.volunteerMaster) {
      return AppScaffold(
        title: 'Directory Access',
        child: Center(
          child: Padding(
            padding: AppDimensions.screenPadding,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    color: AppColors.saffronContainer,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.shield_outlined, size: 56, color: AppColors.saffronPrimary),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Directory Access Restricted',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 10),
                const Text(
                  'To protect the privacy and mobile numbers of PSSM members, the full state directory is accessible to District Coordinators and State Admins only.\n\nYou can manage your own profile, submit field prachar reports, and participate in events.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 28),
                AppButton(
                  label: 'View My Profile',
                  icon: Icons.person_outline,
                  onPressed: () => context.go(RoutePaths.profile),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => context.go(RoutePaths.dashboard),
                  child: const Text('Return to Dashboard'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // -------------------------------------------------------------------------
    // 2. Filter & Query Setup for Authorized Coordinators / State Admins
    // -------------------------------------------------------------------------
    final filter = PeopleFilter(
      searchQuery: _searchQuery,
      district: userRole == UserRole.districtCoordinator ? currentUser?.assignedDistrict : _selectedDistrict,
      roleFilter: _selectedRoleFilter,
    );

    final peopleAsync = ref.watch(peopleListProvider(filter));

    return AppScaffold(
      // [CUSTOMIZE HERE] Screen Title
      title: 'Masters & Volunteers (ସଦସ୍ୟ)',
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(peopleListProvider(filter));
        },
        child: ListView(
          padding: AppDimensions.screenPadding,
          children: [
            // Demo notice banner when in demo mode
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
                        'Demo data — not saved. Demonstrates role-based visibility across Odisha districts.',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.onSaffronContainer),
                      ),
                    ),
                  ],
                ),
              ),

            // District Scoping Notice for District Coordinators
            if (userRole == UserRole.districtCoordinator)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.saffronPrimary.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on, size: 20, color: AppColors.saffronPrimary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Showing members in your assigned district: ${currentUser?.assignedDistrict ?? 'Assigned District'}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),

            // Search Bar
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by name, phone, or district...',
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

            // Filter Row (State Admin can filter by district; all coordinators can filter by role)
            if (userRole == UserRole.stateAdmin) ...[
              Card(
                elevation: 0.5,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 6.0),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: _selectedDistrict,
                      icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.saffronPrimary),
                      items: ['All Districts', ...AppConstants.odishaDistricts].map((d) {
                        return DropdownMenuItem<String>(
                          value: d,
                          child: Text(d, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedDistrict = val);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],

            // Role Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('All Roles'),
                    selected: _selectedRoleFilter == null,
                    onSelected: (selected) {
                      if (selected) setState(() => _selectedRoleFilter = null);
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Coordinators'),
                    selected: _selectedRoleFilter == UserRole.districtCoordinator,
                    onSelected: (selected) {
                      setState(() => _selectedRoleFilter = selected ? UserRole.districtCoordinator : null);
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Center In-Charges'),
                    selected: _selectedRoleFilter == UserRole.centerInCharge,
                    onSelected: (selected) {
                      setState(() => _selectedRoleFilter = selected ? UserRole.centerInCharge : null);
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Volunteers / Masters'),
                    selected: _selectedRoleFilter == UserRole.volunteerMaster,
                    onSelected: (selected) {
                      setState(() => _selectedRoleFilter = selected ? UserRole.volunteerMaster : null);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Members List
            peopleAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 48.0),
                child: Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: AppColors.saffronPrimary),
                      SizedBox(height: 16),
                      Text('Loading member directory...', style: TextStyle(color: AppColors.textSecondary)),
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
                      const Icon(Icons.error_outline, size: 48, color: AppColors.alertError),
                      const SizedBox(height: 12),
                      const Text('Failed to load directory',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 6),
                      Text(err.toString(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                        onPressed: () => ref.invalidate(peopleListProvider(filter)),
                      ),
                    ],
                  ),
                ),
              ),
              data: (people) {
                if (people.isEmpty) {
                  return EmptyStateCard(
                    icon: Icons.people_outline,
                    title: 'No members found',
                    message: _searchQuery.isNotEmpty
                        ? 'No coordinators or masters match "$_searchQuery".'
                        : 'No active members are currently registered under this filter.',
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
                      child: Text(
                        'Showing ${people.length} member${people.length > 1 ? 's' : ''}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...people.map((person) => _buildPersonCard(person, context)),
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

  /// Builds a single member profile card:
  Widget _buildPersonCard(AppUser person, BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0.7,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          context.push(RoutePaths.idCard, extra: person);
        },
        child: Padding(
          padding: AppDimensions.cardPadding,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar via Reusable SecureImageWidget
              SecureImageWidget(
                storagePath: person.photoPath,
                fallbackInitials: person.fullName.isNotEmpty ? person.fullName[0].toUpperCase() : 'P',
                canEdit: false,
                isCircle: true,
                radius: 22,
              ),
              const SizedBox(width: 14),

              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            person.fullName,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                          ),
                        ),
                        if (person.memberId != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.saffronContainer,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              person.memberId!,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: AppColors.saffronDark,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    RoleBadge(role: person.role),
                    const SizedBox(height: 6),

                    // District
                    if (person.assignedDistrict != null)
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 14, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              person.assignedDistrict!,
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),

                    // Phone Number (Displayed only when viewer is authorized)
                    if (person.phoneNumber != null && person.phoneNumber!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.phone_outlined, size: 14, color: AppColors.alertSuccess),
                          const SizedBox(width: 4),
                          SelectableText(
                            person.phoneNumber!,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                          ),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: const Icon(Icons.copy, size: 14, color: AppColors.textTertiary),
                            tooltip: 'Copy phone number',
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: person.phoneNumber!));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Phone number copied to clipboard!')),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              // Active / Inactive badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: person.isActive ? AppColors.alertSuccess.withValues(alpha: 0.1) : Colors.grey.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  person.isActive ? 'Active' : 'Inactive',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: person.isActive ? AppColors.alertSuccess : Colors.grey,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
