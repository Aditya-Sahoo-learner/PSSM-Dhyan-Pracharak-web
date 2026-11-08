// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - STATE ADMIN USER MANAGEMENT SERVICE
// ==============================================================================
//
// What this file does:
// Provides secure administrative user management operations for State Admins:
// 1. Fetching all users across Odisha with search and role/district/status filters.
// 2. Invoking the PostgreSQL RPC `admin_update_user_profile` to update roles,
//    districts, center assignments, and active/inactive status.
// 3. Pre-approving and inviting coordinators via RPC `admin_invite_coordinator`.
// 4. Revoking pending invitations via RPC `admin_revoke_invitation`.
// 5. Querying the immutable security audit trail from `admin_audit_log`.
// 6. Querying pending coordinator onboarding records from `coordinator_invitations`.
// 7. Interactive in-memory state for Demo Mode preview testing.
//
// Why it is needed:
// Guarantees that only active State Admins can change user permissions, prevents
// accidental admin lockouts, validates role-district-center relationships, and
// ensures every administrative action is permanently recorded in the audit trail.
//
// Security rules:
// - Uses public `anon` key only; never uses or exposes the `service_role` key.
// - All mutations go through SECURITY DEFINER RPCs protected by Row Level Security.
// - Prevents an admin from deactivating themselves or leaving 0 active admins.
// ==============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/admin_audit_log_model.dart';
import '../models/app_user.dart';
import '../models/coordinator_invitation_model.dart';
import '../models/role_change_audit_model.dart';
import '../models/user_role.dart';
import 'auth_service.dart';
import 'centers_service.dart';
import 'district_lead_service.dart';
import 'districts_service.dart';
import 'supabase_service.dart';

// -----------------------------------------------------------------------------
// IN-MEMORY DEMO NOTIFIERS (For Offline & Prototype Testing)
// -----------------------------------------------------------------------------

/// In-memory user profiles notifier for State Admin management in Demo Mode
class DemoAdminUsersNotifier extends StateNotifier<List<AppUser>> {
  DemoAdminUsersNotifier() : super(AppUser.demoPeople());

  void updateUser(AppUser updatedUser) {
    state = state.map((u) => u.id == updatedUser.id ? updatedUser : u).toList();
  }

  void addUser(AppUser newUser) {
    state = [newUser, ...state];
  }

  void reset() {
    state = AppUser.demoPeople();
  }
}

final demoAdminUsersProvider = StateNotifierProvider<DemoAdminUsersNotifier, List<AppUser>>((ref) {
  return DemoAdminUsersNotifier();
});

/// In-memory coordinator invitations notifier for Demo Mode
class DemoInvitationsNotifier extends StateNotifier<List<CoordinatorInvitationModel>> {
  DemoInvitationsNotifier() : super(CoordinatorInvitationModel.demoInvitations());

  void addInvitation(CoordinatorInvitationModel invitation) {
    // Replace if exists for same email, else prepend
    final cleanEmail = invitation.email.toLowerCase().trim();
    final existingIndex = state.indexWhere((i) => i.email.toLowerCase().trim() == cleanEmail && i.isPending);
    if (existingIndex >= 0) {
      state = [
        for (int i = 0; i < state.length; i++)
          if (i == existingIndex) invitation else state[i]
      ];
    } else {
      state = [invitation, ...state];
    }
  }

  void revokeInvitation(String invitationId) {
    state = state.map((inv) {
      if (inv.id == invitationId) {
        return inv.copyWith(status: 'revoked', updatedAt: DateTime.now());
      }
      return inv;
    }).toList();
  }

  void reset() {
    state = CoordinatorInvitationModel.demoInvitations();
  }
}

final demoInvitationsProvider = StateNotifierProvider<DemoInvitationsNotifier, List<CoordinatorInvitationModel>>((ref) {
  return DemoInvitationsNotifier();
});

/// In-memory audit log records notifier for Demo Mode
class DemoAuditLogsNotifier extends StateNotifier<List<AdminAuditLogModel>> {
  DemoAuditLogsNotifier() : super(AdminAuditLogModel.demoLogs());

  void addLog(AdminAuditLogModel log) {
    state = [log, ...state];
  }

  void reset() {
    state = AdminAuditLogModel.demoLogs();
  }
}

final demoAuditLogsProvider = StateNotifierProvider<DemoAuditLogsNotifier, List<AdminAuditLogModel>>((ref) {
  return DemoAuditLogsNotifier();
});

/// In-memory role change audit records notifier for Demo Mode
class DemoRoleChangeAuditsNotifier extends StateNotifier<List<RoleChangeAuditModel>> {
  DemoRoleChangeAuditsNotifier() : super(RoleChangeAuditModel.demoRoleChanges());

  void addAudit(RoleChangeAuditModel audit) {
    state = [audit, ...state];
  }

  void reset() {
    state = RoleChangeAuditModel.demoRoleChanges();
  }
}

final demoRoleChangeAuditsProvider = StateNotifierProvider<DemoRoleChangeAuditsNotifier, List<RoleChangeAuditModel>>((ref) {
  return DemoRoleChangeAuditsNotifier();
});

// -----------------------------------------------------------------------------
// FILTER DEFINITIONS & RIVERPOD PROVIDERS
// -----------------------------------------------------------------------------

enum AdminUsersSortBy {
  newest,
  oldest,
  name;

  String get label {
    switch (this) {
      case AdminUsersSortBy.newest:
        return 'Newest First (ନୂତନ ପ୍ରଥମେ)';
      case AdminUsersSortBy.oldest:
        return 'Oldest First (ପୁରୁଣା ପ୍ରଥମେ)';
      case AdminUsersSortBy.name:
        return 'Name A-Z (ନାମ ଅନୁସାରେ)';
    }
  }
}

/// Filter parameters for State Admin user directory search
class AdminUsersFilter {
  final String? searchQuery;
  final String? district;
  final UserRole? role;
  final bool? isActive;
  final AccountStatus? accountStatus;
  final AdminUsersSortBy sortBy;

  const AdminUsersFilter({
    this.searchQuery,
    this.district,
    this.role,
    this.isActive,
    this.accountStatus,
    this.sortBy = AdminUsersSortBy.newest,
  });

  AdminUsersFilter copyWith({
    String? searchQuery,
    String? district,
    UserRole? role,
    bool? isActive,
    AccountStatus? accountStatus,
    AdminUsersSortBy? sortBy,
    bool clearSearch = false,
    bool clearDistrict = false,
    bool clearRole = false,
    bool clearActive = false,
    bool clearAccountStatus = false,
  }) {
    return AdminUsersFilter(
      searchQuery: clearSearch ? null : (searchQuery ?? this.searchQuery),
      district: clearDistrict ? null : (district ?? this.district),
      role: clearRole ? null : (role ?? this.role),
      isActive: clearActive ? null : (isActive ?? this.isActive),
      accountStatus: clearAccountStatus ? null : (accountStatus ?? this.accountStatus),
      sortBy: sortBy ?? this.sortBy,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdminUsersFilter &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          district == other.district &&
          role == other.role &&
          isActive == other.isActive &&
          accountStatus == other.accountStatus &&
          sortBy == other.sortBy;

  @override
  int get hashCode =>
      searchQuery.hashCode ^
      district.hashCode ^
      role.hashCode ^
      isActive.hashCode ^
      accountStatus.hashCode ^
      sortBy.hashCode;
}

final adminUsersFilterProvider = StateProvider<AdminUsersFilter>((ref) {
  return const AdminUsersFilter();
});

final adminUsersListProvider = FutureProvider.family<List<AppUser>, AdminUsersFilter>((ref, filter) async {
  ref.watch(demoAdminUsersProvider);
  final service = ref.read(adminUserServiceProvider);
  return service.fetchUsers(filter: filter);
});

final adminRoleChangeAuditsProvider = FutureProvider<List<RoleChangeAuditModel>>((ref) async {
  ref.watch(demoRoleChangeAuditsProvider);
  final service = ref.read(adminUserServiceProvider);
  return service.fetchRoleChangeAudits();
});

final adminInvitationsProvider = FutureProvider<List<CoordinatorInvitationModel>>((ref) async {
  ref.watch(demoInvitationsProvider);
  final service = ref.read(adminUserServiceProvider);
  return service.fetchInvitations();
});

final adminAuditLogsProvider = FutureProvider<List<AdminAuditLogModel>>((ref) async {
  ref.watch(demoAuditLogsProvider);
  final service = ref.read(adminUserServiceProvider);
  return service.fetchAuditLogs();
});

final adminUserServiceProvider = Provider<AdminUserService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return AdminUserService(client, ref);
});

// -----------------------------------------------------------------------------
// SERVICE IMPLEMENTATION
// -----------------------------------------------------------------------------

class AdminUserService {
  final SupabaseClient? _client;
  final Ref _ref;

  AdminUserService(this._client, this._ref);

  bool get _isDemoMode => _ref.read(isDemoModeProvider);

  /// Verifies that the current user has State Admin authority before proceeding
  Future<AppUser> _ensureActiveStateAdmin() async {
    final currentUser = await _ref.read(currentUserProfileProvider.future);
    if (currentUser == null) {
      throw const AuthFailure('Session expired. Please sign in again.');
    }
    if (!currentUser.isStateAdmin || !currentUser.isActive) {
      throw const PermissionFailure('Access denied: Only active State Administrators can perform this action.');
    }
    return currentUser;
  }

  /// Fetches users with search and filter conditions
  Future<List<AppUser>> fetchUsers({AdminUsersFilter? filter}) async {
    // 1. Verify caller is authorized
    await _ensureActiveStateAdmin();

    // 2. Demo Mode handling
    if (_isDemoMode) {
      final demoList = _ref.read(demoAdminUsersProvider);
      final result = demoList.where((u) {
        final queryText = filter?.searchQuery?.trim().toLowerCase();
        if (queryText != null && queryText.isNotEmpty) {
          final matchesName = u.fullName.toLowerCase().contains(queryText);
          final matchesEmail = u.email.toLowerCase().contains(queryText);
          final matchesPhone = (u.phoneNumber ?? '').toLowerCase().contains(queryText);
          if (!matchesName && !matchesEmail && !matchesPhone) return false;
        }
        final districtFilter = filter?.district;
        if (districtFilter != null && districtFilter.isNotEmpty) {
          if (u.assignedDistrict != districtFilter) return false;
        }
        final roleFilter = filter?.role;
        if (roleFilter != null) {
          if (u.role != roleFilter) return false;
        }
        final activeFilter = filter?.isActive;
        if (activeFilter != null) {
          if (u.isActive != activeFilter) return false;
        }
        final statusFilter = filter?.accountStatus;
        if (statusFilter != null) {
          if (u.accountStatus != statusFilter) return false;
        }
        return true;
      }).toList();

      final sortBy = filter?.sortBy ?? AdminUsersSortBy.newest;
      switch (sortBy) {
        case AdminUsersSortBy.newest:
          result.sort((a, b) => (b.createdAt ?? DateTime(2020)).compareTo(a.createdAt ?? DateTime(2020)));
          break;
        case AdminUsersSortBy.oldest:
          result.sort((a, b) => (a.createdAt ?? DateTime(2020)).compareTo(b.createdAt ?? DateTime(2020)));
          break;
        case AdminUsersSortBy.name:
          result.sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));
          break;
      }

      return result;
    }

    // 3. Live Supabase Mode
    try {
      final client = _client;
      if (client == null) {
        throw const ServerFailure('Database client is not available.');
      }

      var query = client.from('profiles').select();

      final districtFilter = filter?.district;
      if (districtFilter != null && districtFilter.isNotEmpty) {
        query = query.eq('assigned_district', districtFilter);
      }
      final roleFilter = filter?.role;
      if (roleFilter != null) {
        query = query.eq('role', roleFilter.toDatabaseValue());
      }
      final activeFilter = filter?.isActive;
      if (activeFilter != null) {
        query = query.eq('is_active', activeFilter);
      }
      final statusFilter = filter?.accountStatus;
      if (statusFilter != null) {
        query = query.eq('account_status', statusFilter.toDatabaseValue());
      }

      final sortBy = filter?.sortBy ?? AdminUsersSortBy.newest;
      PostgrestTransformBuilder<PostgrestList> transformQuery;
      switch (sortBy) {
        case AdminUsersSortBy.newest:
          transformQuery = query.order('created_at', ascending: false);
          break;
        case AdminUsersSortBy.oldest:
          transformQuery = query.order('created_at', ascending: true);
          break;
        case AdminUsersSortBy.name:
          transformQuery = query.order('full_name', ascending: true);
          break;
      }

      final response = await transformQuery;
      final List<dynamic> data = response as List<dynamic>;

      var users = data.map((item) => AppUser.fromMap(item as Map<String, dynamic>)).toList();

      // Client-side text search for responsive filtering
      final queryText = filter?.searchQuery?.trim().toLowerCase();
      if (queryText != null && queryText.isNotEmpty) {
        users = users.where((u) {
          return u.fullName.toLowerCase().contains(queryText) ||
              u.email.toLowerCase().contains(queryText) ||
              (u.phoneNumber ?? '').toLowerCase().contains(queryText);
        }).toList();
      }

      return users;
    } on PostgrestException catch (e) {
      AppLogger.error('PostgrestException during fetchUsers', e, null, 'AdminUserService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error fetching users', e, stack, 'AdminUserService');
      throw const DatabaseFailure('Failed to load user list. Please check your connection.');
    }
  }

  /// Fetches a specific user profile by user ID
  Future<AppUser?> fetchUserById(String targetUserId) async {
    final users = await fetchUsers();
    try {
      return users.firstWhere((u) => u.id == targetUserId);
    } catch (_) {
      return null;
    }
  }

  /// Updates a user's profile, role, assignment, and status through RPC or demo store.
  /// Enforces self-protection: State Admins cannot deactivate themselves or remove
  /// their own admin role if zero active admins would remain.
  Future<AppUser> updateUserProfile({
    required String targetUserId,
    required String fullName,
    String? phone,
    required UserRole role,
    String? assignedDistrict,
    String? assignedCenterId,
    required bool isActive,
  }) async {
    final admin = await _ensureActiveStateAdmin();

    final cleanName = fullName.trim();
    if (cleanName.isEmpty) {
      throw const ValidationFailure('Full name cannot be blank.');
    }

    // Role-specific validation
    if (role == UserRole.districtCoordinator && (assignedDistrict == null || assignedDistrict.trim().isEmpty)) {
      throw const ValidationFailure('A District Coordinator must be assigned to an Odisha district.');
    }

    if (role == UserRole.centerInCharge && (assignedCenterId == null || assignedCenterId.trim().isEmpty)) {
      throw const ValidationFailure('A Center In-charge must be assigned to a specific Dhyana Kendra.');
    }

    // Demo Mode handling
    if (_isDemoMode) {
      final currentUsers = _ref.read(demoAdminUsersProvider);
      final targetIndex = currentUsers.indexWhere((u) => u.id == targetUserId);
      if (targetIndex < 0) {
        throw const DatabaseFailure('User not found.');
      }
      final targetUser = currentUsers[targetIndex];

      // Self-protection validation
      if (admin.id == targetUserId) {
        if (!isActive) {
          throw const ValidationFailure('Self-protection: You cannot deactivate your own State Admin account.');
        }
        if (role != UserRole.stateAdmin) {
          final otherAdmins = currentUsers.where((u) => u.role == UserRole.stateAdmin && u.isActive && u.id != targetUserId).length;
          if (otherAdmins == 0) {
            throw const ValidationFailure('Operation blocked: Cannot remove your admin role. At least one active State Administrator must exist.');
          }
        }
      }

      // Check remaining active state admins if demoting someone else
      if (targetUser.role == UserRole.stateAdmin && (role != UserRole.stateAdmin || !isActive)) {
        final remainingAdmins = currentUsers.where((u) => u.role == UserRole.stateAdmin && u.isActive && u.id != targetUserId).length;
        if (remainingAdmins == 0) {
          throw const ValidationFailure('Operation blocked: Cannot demote or deactivate the last remaining active State Administrator.');
        }
      }

      final updatedUser = targetUser.copyWith(
        fullName: cleanName,
        phoneNumber: phone?.trim().isEmpty == true ? null : phone?.trim(),
        role: role,
        assignedDistrict: role == UserRole.stateAdmin ? null : assignedDistrict?.trim(),
        assignedCenterId: role == UserRole.centerInCharge ? assignedCenterId : null,
        isActive: isActive,
        updatedAt: DateTime.now(),
      );

      _ref.read(demoAdminUsersProvider.notifier).updateUser(updatedUser);

      // Record audit log
      _ref.read(demoAuditLogsProvider.notifier).addLog(
        AdminAuditLogModel(
          id: 'audit-demo-${DateTime.now().millisecondsSinceEpoch}',
          actorId: admin.id,
          actorName: admin.fullName,
          targetUserId: targetUserId,
          targetUserName: targetUser.fullName,
          actionType: role != targetUser.role
              ? 'role_changed'
              : !isActive && targetUser.isActive
                  ? 'user_deactivated'
                  : isActive && !targetUser.isActive
                      ? 'user_activated'
                      : 'profile_updated',
          oldValues: targetUser.toMap(),
          newValues: updatedUser.toMap(),
          notes: 'Updated via State Admin Console (Demo)',
          createdAt: DateTime.now(),
        ),
      );

      return updatedUser;
    }

    // Live Supabase Mode
    try {
      final client = _client;
      if (client == null) {
        throw const ServerFailure('Database client is not available.');
      }

      final dynamic response = await client.rpc<dynamic>('admin_update_user_profile', params: {
        'p_target_user_id': targetUserId,
        'p_full_name': cleanName,
        'p_phone': phone?.trim().isEmpty == true ? null : phone?.trim(),
        'p_role': role.toDatabaseValue(),
        'p_assigned_district': role == UserRole.stateAdmin ? null : (assignedDistrict?.trim().isEmpty == true ? null : assignedDistrict?.trim()),
        'p_assigned_center_id': role == UserRole.centerInCharge ? assignedCenterId : null,
        'p_is_active': isActive,
      });

      if (response == null) {
        throw const DatabaseFailure('No response received from user update RPC.');
      }

      final updated = AppUser.fromMap(response as Map<String, dynamic>);
      _ref.invalidate(adminUsersListProvider);
      _ref.invalidate(adminAuditLogsProvider);
      return updated;
    } on PostgrestException catch (e) {
      AppLogger.error('PostgrestException during updateUserProfile', e, null, 'AdminUserService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      if (e is Failure) rethrow;
      AppLogger.error('Unexpected error in updateUserProfile', e, stack, 'AdminUserService');
      throw const DatabaseFailure('Failed to update user profile. Please check your connection.');
    }
  }

  /// Pre-approves a new coordinator invitation
  Future<CoordinatorInvitationModel> inviteCoordinator({
    required String email,
    required String fullName,
    String? phone,
    required UserRole role,
    String? assignedDistrict,
    String? assignedCenterId,
    String? assignedCenterName,
  }) async {
    final admin = await _ensureActiveStateAdmin();

    final cleanEmail = email.trim().toLowerCase();
    final cleanName = fullName.trim();

    if (cleanEmail.isEmpty || !cleanEmail.contains('@') || !cleanEmail.contains('.')) {
      throw const ValidationFailure('Please enter a valid email address.');
    }
    if (cleanName.isEmpty) {
      throw const ValidationFailure('Full name is required.');
    }

    // Role-district-center validation
    if (role == UserRole.districtCoordinator && (assignedDistrict == null || assignedDistrict.trim().isEmpty)) {
      throw const ValidationFailure('A District Coordinator must be assigned to an Odisha district.');
    }
    if (role == UserRole.centerInCharge && (assignedCenterId == null || assignedCenterId.trim().isEmpty)) {
      throw const ValidationFailure('A Center In-charge must be assigned to a specific Dhyana Kendra.');
    }

    // Demo Mode handling
    if (_isDemoMode) {
      final currentUsers = _ref.read(demoAdminUsersProvider);
      if (currentUsers.any((u) => u.email.toLowerCase().trim() == cleanEmail)) {
        throw ValidationFailure('User with email $cleanEmail is already registered. You can manage them directly from the list.');
      }

      final newInv = CoordinatorInvitationModel(
        id: 'inv-demo-${DateTime.now().millisecondsSinceEpoch}',
        email: cleanEmail,
        fullName: cleanName,
        phoneNumber: phone?.trim().isEmpty == true ? null : phone?.trim(),
        role: role,
        assignedDistrict: role == UserRole.stateAdmin ? null : assignedDistrict?.trim(),
        assignedCenterId: role == UserRole.centerInCharge ? assignedCenterId : null,
        assignedCenterName: role == UserRole.centerInCharge ? assignedCenterName : null,
        isActive: true,
        status: 'pending',
        invitedBy: admin.id,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      _ref.read(demoInvitationsProvider.notifier).addInvitation(newInv);

      // Record audit log
      _ref.read(demoAuditLogsProvider.notifier).addLog(
        AdminAuditLogModel(
          id: 'audit-demo-${DateTime.now().millisecondsSinceEpoch}',
          actorId: admin.id,
          actorName: admin.fullName,
          targetUserName: cleanName,
          actionType: 'coordinator_invited',
          newValues: newInv.toMap(),
          notes: 'Pre-approved for magic-link onboarding (Demo)',
          createdAt: DateTime.now(),
        ),
      );

      return newInv;
    }

    // Live Supabase Mode
    try {
      final client = _client;
      if (client == null) {
        throw const ServerFailure('Database client is not available.');
      }

      final dynamic response = await client.rpc<dynamic>('admin_invite_coordinator', params: {
        'p_email': cleanEmail,
        'p_full_name': cleanName,
        'p_phone': phone?.trim().isEmpty == true ? null : phone?.trim(),
        'p_role': role.toDatabaseValue(),
        'p_assigned_district': role == UserRole.stateAdmin ? null : (assignedDistrict?.trim().isEmpty == true ? null : assignedDistrict?.trim()),
        'p_assigned_center_id': role == UserRole.centerInCharge ? assignedCenterId : null,
      });

      if (response == null) {
        throw const DatabaseFailure('Failed to generate coordinator pre-approval.');
      }

      final invitation = CoordinatorInvitationModel.fromMap(response as Map<String, dynamic>);
      _ref.invalidate(adminInvitationsProvider);
      _ref.invalidate(adminAuditLogsProvider);
      return invitation;
    } on PostgrestException catch (e) {
      AppLogger.error('PostgrestException during admin_invite_coordinator', e, null, 'AdminUserService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      if (e is Failure) rethrow;
      AppLogger.error('Unexpected error in inviteCoordinator', e, stack, 'AdminUserService');
      throw const DatabaseFailure('Failed to invite coordinator. Please check your connection.');
    }
  }

  /// Cancels an existing pending coordinator invitation
  Future<void> revokeInvitation(String invitationId) async {
    final admin = await _ensureActiveStateAdmin();

    // Demo Mode handling
    if (_isDemoMode) {
      final invList = _ref.read(demoInvitationsProvider);
      final inv = invList.firstWhere(
        (i) => i.id == invitationId,
        orElse: () => throw const DatabaseFailure('Invitation not found.'),
      );

      _ref.read(demoInvitationsProvider.notifier).revokeInvitation(invitationId);

      _ref.read(demoAuditLogsProvider.notifier).addLog(
        AdminAuditLogModel(
          id: 'audit-demo-${DateTime.now().millisecondsSinceEpoch}',
          actorId: admin.id,
          actorName: admin.fullName,
          targetUserName: inv.fullName,
          actionType: 'invitation_revoked',
          oldValues: inv.toMap(),
          notes: 'Invitation revoked by State Admin (Demo)',
          createdAt: DateTime.now(),
        ),
      );

      return;
    }

    // Live Supabase Mode
    try {
      final client = _client;
      if (client == null) {
        throw const ServerFailure('Database client is not available.');
      }

      final dynamic response = await client.rpc<bool>('admin_revoke_invitation', params: {
        'p_invitation_id': invitationId,
      });

      if (response != true) {
        throw const DatabaseFailure('Failed to cancel invitation or invitation not found.');
      }

      _ref.invalidate(adminInvitationsProvider);
      _ref.invalidate(adminAuditLogsProvider);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgrestException during revokeInvitation', e, null, 'AdminUserService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      if (e is Failure) rethrow;
      AppLogger.error('Unexpected error in revokeInvitation', e, stack, 'AdminUserService');
      throw const DatabaseFailure('Failed to cancel invitation. Please check your connection.');
    }
  }

  /// Fetches coordinator invitations list
  Future<List<CoordinatorInvitationModel>> fetchInvitations({String? status}) async {
    await _ensureActiveStateAdmin();

    if (_isDemoMode) {
      final list = _ref.read(demoInvitationsProvider);
      if (status != null && status.isNotEmpty) {
        return list.where((i) => i.status == status).toList();
      }
      return list;
    }

    try {
      final client = _client;
      if (client == null) {
        throw const ServerFailure('Database client is not available.');
      }

      var query = client.from('coordinator_invitations').select('*, centers(name)');

      if (status != null && status.isNotEmpty) {
        query = query.eq('status', status);
      }

      final response = await query.order('created_at', ascending: false);
      final List<dynamic> data = response as List<dynamic>;

      return data.map((item) {
        final map = item as Map<String, dynamic>;
        final centerName = (map['centers'] as Map<String, dynamic>?)?['name'] as String?;
        return CoordinatorInvitationModel.fromMap(map, centerName: centerName);
      }).toList();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgrestException during fetchInvitations', e, null, 'AdminUserService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error in fetchInvitations', e, stack, 'AdminUserService');
      throw const DatabaseFailure('Failed to load invitations. Please try again.');
    }
  }

  /// Fetches the immutable audit trail
  Future<List<AdminAuditLogModel>> fetchAuditLogs() async {
    await _ensureActiveStateAdmin();

    if (_isDemoMode) {
      return _ref.read(demoAuditLogsProvider);
    }

    try {
      final client = _client;
      if (client == null) {
        throw const ServerFailure('Database client is not available.');
      }

      final response = await client
          .from('admin_audit_log')
          .select('*, actor:profiles!admin_audit_log_actor_id_fkey(full_name), target:profiles!admin_audit_log_target_user_id_fkey(full_name)')
          .order('created_at', ascending: false);

      final List<dynamic> data = response as List<dynamic>;
      return data.map((item) {
        final map = Map<String, dynamic>.from(item as Map);
        if (map['actor'] is Map) {
          map['actor_name'] = (map['actor'] as Map)['full_name'];
        }
        if (map['target'] is Map) {
          map['target_user_name'] = (map['target'] as Map)['full_name'];
        }
        return AdminAuditLogModel.fromMap(map);
      }).toList();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgrestException during fetchAuditLogs', e, null, 'AdminUserService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error in fetchAuditLogs', e, stack, 'AdminUserService');
      throw const DatabaseFailure('Failed to load audit logs. Please try again.');
    }
  }

  /// Changes an eligible user's role with mandatory reason and security checks
  Future<void> changeUserRole({
    required String targetUserId,
    required UserRole newRole,
    String? assignedDistrict,
    String? assignedCenterId,
    required String reason,
  }) async {
    final admin = await _ensureActiveStateAdmin();

    if (admin.id == targetUserId) {
      throw const ValidationFailure('Security error: Administrators cannot change their own role.');
    }

    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw const ValidationFailure('A reason for the role change is mandatory.');
    }

    // Role-specific validation
    if (newRole == UserRole.districtCoordinator && (assignedDistrict == null || assignedDistrict.trim().isEmpty)) {
      throw const ValidationFailure('A District Coordinator must be assigned to an Odisha district.');
    }

    if (newRole == UserRole.centerInCharge && (assignedCenterId == null || assignedCenterId.trim().isEmpty)) {
      throw const ValidationFailure('A Centre In-charge must be assigned to a specific Dhyana Kendra.');
    }

    if (_isDemoMode) {
      final currentUsers = _ref.read(demoAdminUsersProvider);
      final targetIndex = currentUsers.indexWhere((u) => u.id == targetUserId);
      if (targetIndex < 0) {
        throw const DatabaseFailure('Target user not found.');
      }
      final targetUser = currentUsers[targetIndex];

      // Zero-admin guard if demoting state admin
      if (targetUser.role == UserRole.stateAdmin && newRole != UserRole.stateAdmin) {
        final remainingAdmins = currentUsers
            .where((u) => u.role == UserRole.stateAdmin && u.isActive && u.id != targetUserId)
            .length;
        if (remainingAdmins == 0) {
          throw const ValidationFailure('Operation blocked: Cannot demote the last remaining active State Administrator.');
        }
      }

      // Check conflict for district coordinator
      if (newRole == UserRole.districtCoordinator && assignedDistrict != null) {
        final cleanDist = assignedDistrict.toLowerCase().split('(').first.trim();
        final districts = _ref.read(demoDistrictsProvider);
        final targetDist = districts.firstWhere(
          (d) => d.name.toLowerCase().contains(cleanDist) || cleanDist.contains(d.name.toLowerCase()),
          orElse: () => districts.first,
        );

        if (targetDist.districtLeadId != null && targetDist.districtLeadId != targetUserId) {
          // Reassign: update district lead
          _ref.read(demoDistrictsProvider.notifier).updateDistrict(
                targetDist.copyWith(
                  districtLeadId: targetUserId,
                  districtLeadName: targetUser.fullName,
                ),
              );
        } else {
          _ref.read(demoDistrictsProvider.notifier).updateDistrict(
                targetDist.copyWith(
                  districtLeadId: targetUserId,
                  districtLeadName: targetUser.fullName,
                ),
              );
        }
      }

      // Handle unassigning previous center if moving away from centerInCharge
      if (targetUser.role == UserRole.centerInCharge && newRole != UserRole.centerInCharge) {
        if (targetUser.assignedCenterId != null) {
          final centers = _ref.read(demoCentersProvider);
          try {
            final center = centers.firstWhere((c) => c.id == targetUser.assignedCenterId);
            _ref.read(demoCentersProvider.notifier).updateCenter(center.copyWith(clearIncharge: true));
          } catch (_) {}
        }
      }

      // Handle assigning new center if moving to centerInCharge
      if (newRole == UserRole.centerInCharge && assignedCenterId != null) {
        final centers = _ref.read(demoCentersProvider);
        try {
          final center = centers.firstWhere((c) => c.id == assignedCenterId);
          _ref.read(demoCentersProvider.notifier).updateCenter(
                center.copyWith(inchargeId: targetUserId, inchargeName: targetUser.fullName),
              );
        } catch (_) {}
      }

      // Update user
      final updated = targetUser.copyWith(
        role: newRole,
        assignedDistrict: newRole == UserRole.stateAdmin ? null : assignedDistrict?.trim(),
        assignedCenterId: newRole == UserRole.centerInCharge ? assignedCenterId : null,
        accountStatus: AccountStatus.active,
        isActive: true,
        updatedAt: DateTime.now(),
      );
      _ref.read(demoAdminUsersProvider.notifier).updateUser(updated);

      // Record in demo role change audits
      _ref.read(demoRoleChangeAuditsProvider.notifier).addAudit(
            RoleChangeAuditModel(
              id: 'demo-role-audit-${DateTime.now().microsecondsSinceEpoch}',
              userId: targetUserId,
              userName: targetUser.fullName,
              previousRole: targetUser.role ?? UserRole.volunteerMaster,
              newRole: newRole,
              previousDistrict: targetUser.assignedDistrict,
              newDistrict: assignedDistrict,
              previousCenterId: targetUser.assignedCenterId,
              newCenterId: assignedCenterId,
              changedBy: admin.id,
              changedByName: admin.fullName,
              reason: cleanReason,
              createdAt: DateTime.now(),
            ),
          );

      // Record in demo audit logs
      _ref.read(demoAuditLogsProvider.notifier).addLog(
            AdminAuditLogModel(
              id: 'demo-audit-${DateTime.now().microsecondsSinceEpoch}',
              actorId: admin.id,
              actorName: admin.fullName,
              targetUserId: targetUserId,
              targetUserName: targetUser.fullName,
              actionType: 'role_changed',
              oldValues: {'role': targetUser.role?.toDatabaseValue(), 'district': targetUser.assignedDistrict},
              newValues: {'role': newRole.toDatabaseValue(), 'district': assignedDistrict},
              notes: 'Role changed by State Admin: $cleanReason',
              createdAt: DateTime.now(),
            ),
          );
      return;
    }

    try {
      final client = _client!;
      await client.rpc<dynamic>('admin_change_user_role', params: {
        'p_target_user_id': targetUserId,
        'p_new_role': newRole.toDatabaseValue(),
        'p_assigned_district': assignedDistrict,
        'p_assigned_center_id': assignedCenterId,
        'p_reason': cleanReason,
      });

      _ref.invalidate(adminUsersListProvider);
      _ref.invalidate(adminRoleChangeAuditsProvider);
      _ref.invalidate(adminAuditLogsProvider);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgrestException during changeUserRole', e, null, 'AdminUserService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error changing user role', e, stack, 'AdminUserService');
      throw DatabaseFailure('Failed to change user role: $e');
    }
  }

  /// Approves a pending user application and activates their account
  Future<void> approveUser({
    required String targetUserId,
    String? assignedDistrict,
    String? assignedCenterId,
    String? notes,
  }) async {
    final admin = await _ensureActiveStateAdmin();

    if (_isDemoMode) {
      final currentUsers = _ref.read(demoAdminUsersProvider);
      final targetIndex = currentUsers.indexWhere((u) => u.id == targetUserId);
      if (targetIndex < 0) {
        throw const DatabaseFailure('Target user not found.');
      }
      final targetUser = currentUsers[targetIndex];

      final updated = targetUser.copyWith(
        accountStatus: AccountStatus.active,
        isActive: true,
        assignedDistrict: assignedDistrict ?? targetUser.assignedDistrict,
        assignedCenterId: assignedCenterId ?? targetUser.assignedCenterId,
        approvedBy: admin.id,
        approvedAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _ref.read(demoAdminUsersProvider.notifier).updateUser(updated);

      // If user is district coordinator, update demo district lead applications
      if (targetUser.role == UserRole.districtCoordinator) {
        final apps = _ref.read(demoDistrictLeadAppsProvider);
        for (final app in apps) {
          if (app.userId == targetUserId && app.status == AccountStatus.pendingApproval) {
            _ref.read(demoDistrictLeadAppsProvider.notifier).updateApplication(
                  app.copyWith(
                    status: AccountStatus.active,
                    reviewedBy: admin.id,
                    reviewedAt: DateTime.now(),
                    assignedDistrict: assignedDistrict ?? app.requestedDistrict,
                  ),
                );
          }
        }
      }

      _ref.read(demoAuditLogsProvider.notifier).addLog(
            AdminAuditLogModel(
              id: 'demo-audit-${DateTime.now().microsecondsSinceEpoch}',
              actorId: admin.id,
              actorName: admin.fullName,
              targetUserId: targetUserId,
              targetUserName: targetUser.fullName,
              actionType: 'user_approved',
              oldValues: {'status': targetUser.accountStatus.toDatabaseValue()},
              newValues: {'status': 'ACTIVE'},
              notes: notes ?? 'User account approved by State Admin',
              createdAt: DateTime.now(),
            ),
          );
      return;
    }

    try {
      final client = _client!;
      await client.rpc<dynamic>('admin_approve_user', params: {
        'p_target_user_id': targetUserId,
        'p_assigned_district': assignedDistrict,
        'p_assigned_center_id': assignedCenterId,
        'p_notes': notes,
      });

      _ref.invalidate(adminUsersListProvider);
      _ref.invalidate(adminAuditLogsProvider);
      _ref.invalidate(pendingDistrictLeadAppsCountProvider);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgrestException during approveUser', e, null, 'AdminUserService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error approving user', e, stack, 'AdminUserService');
      throw DatabaseFailure('Failed to approve user: $e');
    }
  }

  /// Rejects a pending user application with mandatory rejection reason
  Future<void> rejectUser({
    required String targetUserId,
    required String rejectionReason,
  }) async {
    final admin = await _ensureActiveStateAdmin();

    final cleanReason = rejectionReason.trim();
    if (cleanReason.isEmpty) {
      throw const ValidationFailure('A rejection reason is mandatory.');
    }

    if (_isDemoMode) {
      final currentUsers = _ref.read(demoAdminUsersProvider);
      final targetIndex = currentUsers.indexWhere((u) => u.id == targetUserId);
      if (targetIndex < 0) {
        throw const DatabaseFailure('Target user not found.');
      }
      final targetUser = currentUsers[targetIndex];

      final updated = targetUser.copyWith(
        accountStatus: AccountStatus.rejected,
        isActive: false,
        rejectionReason: cleanReason,
        rejectedBy: admin.id,
        rejectedAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _ref.read(demoAdminUsersProvider.notifier).updateUser(updated);

      // If user is district coordinator, update demo district lead applications
      if (targetUser.role == UserRole.districtCoordinator) {
        final apps = _ref.read(demoDistrictLeadAppsProvider);
        for (final app in apps) {
          if (app.userId == targetUserId && app.status == AccountStatus.pendingApproval) {
            _ref.read(demoDistrictLeadAppsProvider.notifier).updateApplication(
                  app.copyWith(
                    status: AccountStatus.rejected,
                    reviewedBy: admin.id,
                    reviewedAt: DateTime.now(),
                    rejectionReason: cleanReason,
                  ),
                );
          }
        }
      }

      _ref.read(demoAuditLogsProvider.notifier).addLog(
            AdminAuditLogModel(
              id: 'demo-audit-${DateTime.now().microsecondsSinceEpoch}',
              actorId: admin.id,
              actorName: admin.fullName,
              targetUserId: targetUserId,
              targetUserName: targetUser.fullName,
              actionType: 'user_rejected',
              oldValues: {'status': targetUser.accountStatus.toDatabaseValue()},
              newValues: {'status': 'REJECTED', 'reason': cleanReason},
              notes: 'Account application rejected by State Admin: $cleanReason',
              createdAt: DateTime.now(),
            ),
          );
      return;
    }

    try {
      final client = _client!;
      await client.rpc<dynamic>('admin_reject_user', params: {
        'p_target_user_id': targetUserId,
        'p_rejection_reason': cleanReason,
      });

      _ref.invalidate(adminUsersListProvider);
      _ref.invalidate(adminAuditLogsProvider);
      _ref.invalidate(pendingDistrictLeadAppsCountProvider);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgrestException during rejectUser', e, null, 'AdminUserService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error rejecting user', e, stack, 'AdminUserService');
      throw DatabaseFailure('Failed to reject user: $e');
    }
  }

  /// Fetches role change audit logs
  Future<List<RoleChangeAuditModel>> fetchRoleChangeAudits({int limit = 50}) async {
    await _ensureActiveStateAdmin();

    if (_isDemoMode) {
      return _ref.read(demoRoleChangeAuditsProvider);
    }

    try {
      final client = _client!;
      final response = await client
          .from('role_change_audit')
          .select('*, user:user_id(full_name), changer:changed_by(full_name)')
          .order('created_at', ascending: false)
          .limit(limit);

      final List<dynamic> data = response as List<dynamic>;
      return data.map((item) {
        final map = item as Map<String, dynamic>;
        final userName = (map['user'] as Map<String, dynamic>?)?['full_name'] as String?;
        final changerName = (map['changer'] as Map<String, dynamic>?)?['full_name'] as String?;
        return RoleChangeAuditModel.fromMap({
          ...map,
          'user_name': userName,
          'changed_by_name': changerName,
        });
      }).toList();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgrestException during fetchRoleChangeAudits', e, null, 'AdminUserService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error in fetchRoleChangeAudits', e, stack, 'AdminUserService');
      throw const DatabaseFailure('Failed to load role change audit trail.');
    }
  }
}
