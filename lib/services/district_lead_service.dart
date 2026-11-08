// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - DISTRICT LEAD APPLICATION & APPROVAL SERVICE
// ==============================================================================
//
// What this file does:
// Manages the complete lifecycle of District Lead applications and administrative
// approvals/rejections:
// 1. Candidate application submission via RPC `submit_district_lead_application`.
// 2. Fetching current applicant's status via RPC `get_my_district_lead_application`.
// 3. State Admin querying of pending, approved, rejected, and suspended applications.
// 4. State Admin approval via RPC `approve_district_lead_application`.
// 5. State Admin rejection with mandatory reason via RPC `reject_district_lead_application`.
// 6. District Lead suspension, reactivation, and district reassignment.
// 7. Complete in-memory interactive Demo Mode support for testing.
// ==============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/admin_audit_log_model.dart';
import '../models/app_user.dart';
import '../models/district_lead_application_model.dart';
import '../models/user_role.dart';
import 'admin_user_service.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

/// In-memory demo applications state notifier for offline and prototype testing
class DemoDistrictLeadAppsNotifier extends StateNotifier<List<DistrictLeadApplicationModel>> {
  DemoDistrictLeadAppsNotifier() : super(DistrictLeadApplicationModel.demoApplications());

  void addApplication(DistrictLeadApplicationModel app) {
    state = [app, ...state.where((a) => a.id != app.id && a.userId != app.userId)];
  }

  void updateApplication(DistrictLeadApplicationModel updatedApp) {
    state = state.map((a) => a.id == updatedApp.id ? updatedApp : a).toList();
  }

  void reset() {
    state = DistrictLeadApplicationModel.demoApplications();
  }
}

final demoDistrictLeadAppsProvider = StateNotifierProvider<DemoDistrictLeadAppsNotifier, List<DistrictLeadApplicationModel>>((ref) {
  return DemoDistrictLeadAppsNotifier();
});

class DistrictLeadAppsFilter {
  final String? status;
  final String? district;
  final String? searchQuery;

  const DistrictLeadAppsFilter({
    this.status,
    this.district,
    this.searchQuery,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DistrictLeadAppsFilter &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          district == other.district &&
          searchQuery == other.searchQuery;

  @override
  int get hashCode => status.hashCode ^ district.hashCode ^ searchQuery.hashCode;
}

final districtLeadServiceProvider = Provider<DistrictLeadService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return DistrictLeadService(client, ref);
});

final myDistrictLeadApplicationProvider = FutureProvider<DistrictLeadApplicationModel?>((ref) async {
  ref.watch(demoDistrictLeadAppsProvider);
  final service = ref.read(districtLeadServiceProvider);
  return service.fetchMyApplication();
});

final districtLeadApplicationsListProvider = FutureProvider.family<List<DistrictLeadApplicationModel>, DistrictLeadAppsFilter>((ref, filter) async {
  ref.watch(demoDistrictLeadAppsProvider);
  final service = ref.read(districtLeadServiceProvider);
  return service.fetchApplications(filter: filter);
});

final pendingDistrictLeadAppsCountProvider = FutureProvider<int>((ref) async {
  ref.watch(demoDistrictLeadAppsProvider);
  final service = ref.read(districtLeadServiceProvider);
  final apps = await service.fetchApplications(
    filter: const DistrictLeadAppsFilter(status: 'PENDING_APPROVAL'),
  );
  return apps.length;
});

class DistrictLeadService {
  final SupabaseClient? _client;
  final Ref _ref;

  DistrictLeadService(this._client, this._ref);

  bool get _isDemoMode => _ref.read(isDemoModeProvider);

  /// Submits a new District Lead application
  Future<Map<String, dynamic>> submitApplication({
    required String fullName,
    required String phone,
    required String requestedDistrict,
    required String organizationalExperience,
    required String applicationReason,
    String? additionalInfo,
    String state = 'Odisha',
  }) async {
    final cleanName = fullName.trim();
    final cleanDistrict = requestedDistrict.trim();

    if (cleanName.isEmpty) {
      throw const DatabaseFailure('Full name is required.');
    }
    if (cleanDistrict.isEmpty) {
      throw const DatabaseFailure('Requested district is required.');
    }

    if (_isDemoMode || _client == null) {
      final now = DateTime.now();
      final currentAuthUser = _ref.read(authServiceProvider).currentAuthUser;
      final userId = currentAuthUser?.id ?? 'demo-user-${now.millisecondsSinceEpoch}';
      final email = currentAuthUser?.email ?? 'applicant@pssm-odisha.org';

      final newApp = DistrictLeadApplicationModel(
        id: 'dl-app-${now.millisecondsSinceEpoch}',
        userId: userId,
        fullName: cleanName,
        email: email,
        phone: phone.trim(),
        state: state,
        requestedDistrict: cleanDistrict,
        organizationalExperience: organizationalExperience.trim(),
        applicationReason: applicationReason.trim(),
        additionalInfo: additionalInfo?.trim(),
        status: AccountStatus.pendingApproval,
        createdAt: now,
        updatedAt: now,
      );

      _ref.read(demoDistrictLeadAppsProvider.notifier).addApplication(newApp);

      // In demo mode, update the mock user profile
      final updatedUser = AppUser(
        id: userId,
        email: email,
        fullName: cleanName,
        phoneNumber: phone.trim(),
        role: UserRole.districtCoordinator,
        accountStatus: AccountStatus.pendingApproval,
        assignedDistrict: cleanDistrict,
        isActive: false,
      );
      _ref.read(demoAdminUsersProvider.notifier).addUser(updatedUser);
      try {
        _ref.invalidate(myDistrictLeadApplicationProvider);
        _ref.invalidate(currentUserProfileProvider);
      } catch (_) {}

      return {
        'success': true,
        'application_id': newApp.id,
        'status': 'PENDING_APPROVAL',
        'message': 'Your District Lead application has been submitted successfully.',
      };
    }

    try {
      final response = await _client.rpc<dynamic>('submit_district_lead_application', params: {
        'p_full_name': cleanName,
        'p_phone': phone.trim(),
        'p_requested_district': cleanDistrict,
        'p_organizational_experience': organizationalExperience.trim(),
        'p_application_reason': applicationReason.trim(),
        'p_additional_info': additionalInfo?.trim(),
        'p_state': state,
      });

      try {
        _ref.invalidate(myDistrictLeadApplicationProvider);
        _ref.invalidate(currentUserProfileProvider);
      } catch (_) {}
      return Map<String, dynamic>.from(response as Map);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error submitting District Lead application', e, null, 'DistrictLeadService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error submitting District Lead application', e, stack, 'DistrictLeadService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetches the authenticated user's latest District Lead application
  Future<DistrictLeadApplicationModel?> fetchMyApplication() async {
    if (_isDemoMode || _client == null) {
      final currentAuthUser = _ref.read(authServiceProvider).currentAuthUser;
      final userProfile = await _ref.read(currentUserProfileProvider.future).catchError((_) => null);
      final userId = userProfile?.id ?? currentAuthUser?.id ?? 'demo-coordinator-001';
      final email = userProfile?.email ?? currentAuthUser?.email;
      final list = _ref.read(demoDistrictLeadAppsProvider);
      try {
        return list.firstWhere((a) => a.userId == userId || (email != null && a.email == email));
      } catch (_) {
        if (userProfile?.isPendingApproval == true) {
          final pending = list.cast<DistrictLeadApplicationModel?>().firstWhere(
            (a) => a?.status == AccountStatus.pendingApproval,
            orElse: () => null,
          );
          if (pending != null) return pending;
        }
        return list.isNotEmpty ? list.first : null;
      }
    }

    try {
      final response = await _client.rpc<dynamic>('get_my_district_lead_application');
      if (response == null) return null;
      return DistrictLeadApplicationModel.fromMap(Map<String, dynamic>.from(response as Map));
    } on PostgrestException catch (e) {
      AppLogger.error('Error fetching my district lead application', e, null, 'DistrictLeadService');
      return null;
    } catch (e) {
      AppLogger.warn('Unexpected error fetching my application: $e', 'DistrictLeadService');
      return null;
    }
  }

  /// Fetches all applications matching the given filters (State Admin console)
  Future<List<DistrictLeadApplicationModel>> fetchApplications({
    DistrictLeadAppsFilter filter = const DistrictLeadAppsFilter(),
  }) async {
    if (_isDemoMode || _client == null) {
      var list = _ref.read(demoDistrictLeadAppsProvider);

      if (filter.status != null && filter.status!.isNotEmpty && filter.status != 'all') {
        list = list.where((a) => a.status.toDatabaseValue() == filter.status).toList();
      }
      if (filter.district != null && filter.district!.isNotEmpty && filter.district != 'All Districts') {
        list = list.where((a) => a.requestedDistrict == filter.district || a.assignedDistrict == filter.district).toList();
      }
      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        list = list.where((a) =>
            a.fullName.toLowerCase().contains(q) ||
            a.email.toLowerCase().contains(q) ||
            (a.phone?.contains(q) ?? false)).toList();
      }
      return list;
    }

    try {
      var query = _client.from('district_lead_applications').select();

      if (filter.status != null && filter.status!.isNotEmpty && filter.status != 'all') {
        query = query.eq('application_status', filter.status!);
      }
      if (filter.district != null && filter.district!.isNotEmpty && filter.district != 'All Districts') {
        query = query.eq('requested_district', filter.district!);
      }
      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim();
        query = query.or('full_name.ilike.%$q%,email.ilike.%$q%,phone.ilike.%$q%');
      }

      final response = await query.order('created_at', ascending: false);
      final list = (response as List).map((row) => DistrictLeadApplicationModel.fromMap(row as Map<String, dynamic>)).toList();
      return list;
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error fetching district lead applications', e, null, 'DistrictLeadService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error fetching district lead applications', e, stack, 'DistrictLeadService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetches a specific application by its ID
  Future<DistrictLeadApplicationModel?> fetchApplicationById(String id) async {
    final apps = await fetchApplications();
    try {
      return apps.firstWhere((a) => a.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Verifies that the caller has an active State Administrator account
  Future<AppUser> _ensureActiveStateAdmin() async {
    final currentUser = await _ref.read(currentUserProfileProvider.future).catchError((_) => null);
    if (currentUser == null) {
      throw const PermissionFailure('Access denied: Only active State Administrators can perform this action.');
    }
    if (!currentUser.isStateAdmin || !currentUser.isActive) {
      throw const PermissionFailure('Access denied: Only active State Administrators can perform this action.');
    }
    return currentUser;
  }

  /// State Admin: Approves a District Lead application and assigns district
  Future<void> approveApplication({
    required String applicationId,
    required String assignedDistrict,
    String? notes,
  }) async {
    final actor = await _ensureActiveStateAdmin();
    if (applicationId.isEmpty) throw const DatabaseFailure('Application ID is required.');
    if (assignedDistrict.trim().isEmpty) throw const DatabaseFailure('Assigned district is required.');

    if (_isDemoMode || _client == null) {
      final list = _ref.read(demoDistrictLeadAppsProvider);
      final index = list.indexWhere((a) => a.id == applicationId);
      if (index >= 0) {
        final target = list[index];
        final updated = target.copyWith(
          status: AccountStatus.active,
          assignedDistrict: assignedDistrict.trim(),
          reviewedBy: actor.id,
          reviewedAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _ref.read(demoDistrictLeadAppsProvider.notifier).updateApplication(updated);

        // Update corresponding demo user
        final userList = _ref.read(demoAdminUsersProvider);
        final userIdx = userList.indexWhere((u) => u.id == target.userId || u.email == target.email);
        if (userIdx >= 0) {
          final u = userList[userIdx].copyWith(
            role: UserRole.districtCoordinator,
            assignedDistrict: assignedDistrict.trim(),
            accountStatus: AccountStatus.active,
            isActive: true,
          );
          _ref.read(demoAdminUsersProvider.notifier).updateUser(u);
        } else {
          final u = AppUser(
            id: target.userId,
            email: target.email,
            fullName: target.fullName,
            phoneNumber: target.phone,
            role: UserRole.districtCoordinator,
            assignedDistrict: assignedDistrict.trim(),
            accountStatus: AccountStatus.active,
            isActive: true,
            createdAt: target.createdAt,
            updatedAt: DateTime.now(),
          );
          _ref.read(demoAdminUsersProvider.notifier).addUser(u);
        }

        _ref.read(demoAuditLogsProvider.notifier).addLog(
          AdminAuditLogModel(
            id: 'audit-${DateTime.now().millisecondsSinceEpoch}',
            actorId: actor.id,
            actorName: actor.fullName,
            targetUserId: target.userId,
            actionType: 'APPROVE_DISTRICT_LEAD',
            notes: notes ?? 'Approved District Lead for $assignedDistrict',
            createdAt: DateTime.now(),
          ),
        );
      }
      _invalidateProviders();
      return;
    }

    try {
      await _client.rpc<dynamic>('approve_district_lead_application', params: {
        'p_application_id': applicationId,
        'p_assigned_district': assignedDistrict.trim(),
        'p_notes': notes,
      });
      _invalidateProviders();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error approving application', e, null, 'DistrictLeadService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error approving application', e, stack, 'DistrictLeadService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// State Admin: Rejects a District Lead application with a mandatory reason
  Future<void> rejectApplication({
    required String applicationId,
    required String rejectionReason,
  }) async {
    final actor = await _ensureActiveStateAdmin();
    final cleanReason = rejectionReason.trim();
    if (applicationId.isEmpty) throw const DatabaseFailure('Application ID is required.');
    if (cleanReason.isEmpty) throw const DatabaseFailure('Rejection reason is required.');

    if (_isDemoMode || _client == null) {
      final list = _ref.read(demoDistrictLeadAppsProvider);
      final index = list.indexWhere((a) => a.id == applicationId);
      if (index >= 0) {
        final target = list[index];
        final updated = target.copyWith(
          status: AccountStatus.rejected,
          rejectionReason: cleanReason,
          reviewedBy: actor.id,
          reviewedAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        _ref.read(demoDistrictLeadAppsProvider.notifier).updateApplication(updated);

        final userList = _ref.read(demoAdminUsersProvider);
        final userIdx = userList.indexWhere((u) => u.id == target.userId || u.email == target.email);
        if (userIdx >= 0) {
          final u = userList[userIdx].copyWith(
            accountStatus: AccountStatus.rejected,
            isActive: false,
          );
          _ref.read(demoAdminUsersProvider.notifier).updateUser(u);
        } else {
          final u = AppUser(
            id: target.userId,
            email: target.email,
            fullName: target.fullName,
            phoneNumber: target.phone,
            role: UserRole.districtCoordinator,
            assignedDistrict: target.requestedDistrict,
            accountStatus: AccountStatus.rejected,
            isActive: false,
            createdAt: target.createdAt,
            updatedAt: DateTime.now(),
          );
          _ref.read(demoAdminUsersProvider.notifier).addUser(u);
        }

        _ref.read(demoAuditLogsProvider.notifier).addLog(
          AdminAuditLogModel(
            id: 'audit-${DateTime.now().millisecondsSinceEpoch}',
            actorId: actor.id,
            actorName: actor.fullName,
            targetUserId: target.userId,
            actionType: 'REJECT_DISTRICT_LEAD',
            notes: cleanReason,
            createdAt: DateTime.now(),
          ),
        );
      }
      _invalidateProviders();
      return;
    }

    try {
      await _client.rpc<dynamic>('reject_district_lead_application', params: {
        'p_application_id': applicationId,
        'p_rejection_reason': cleanReason,
      });
      _invalidateProviders();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error rejecting application', e, null, 'DistrictLeadService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error rejecting application', e, stack, 'DistrictLeadService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// State Admin: Suspends a District Lead's access
  Future<void> suspendDistrictLead({
    required String userId,
    required String reason,
  }) async {
    final actor = await _ensureActiveStateAdmin();
    if (userId.isEmpty) throw const DatabaseFailure('User ID is required.');

    if (_isDemoMode || _client == null) {
      final userList = _ref.read(demoAdminUsersProvider);
      final idx = userList.indexWhere((u) => u.id == userId);
      if (idx >= 0) {
        final u = userList[idx].copyWith(
          accountStatus: AccountStatus.suspended,
          isActive: false,
        );
        _ref.read(demoAdminUsersProvider.notifier).updateUser(u);
      }
      final appList = _ref.read(demoDistrictLeadAppsProvider);
      final appIdx = appList.indexWhere((a) => a.userId == userId && a.isApproved);
      if (appIdx >= 0) {
        final a = appList[appIdx].copyWith(status: AccountStatus.suspended);
        _ref.read(demoDistrictLeadAppsProvider.notifier).updateApplication(a);
      }
      _ref.read(demoAuditLogsProvider.notifier).addLog(
        AdminAuditLogModel(
          id: 'audit-${DateTime.now().millisecondsSinceEpoch}',
          actorId: actor.id,
          actorName: actor.fullName,
          targetUserId: userId,
          actionType: 'SUSPEND_DISTRICT_LEAD',
          notes: reason,
          createdAt: DateTime.now(),
        ),
      );
      _invalidateProviders();
      return;
    }

    try {
      await _client.rpc<dynamic>('suspend_district_lead', params: {
        'p_user_id': userId,
        'p_reason': reason,
      });
      _invalidateProviders();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error suspending district lead', e, null, 'DistrictLeadService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error suspending district lead', e, stack, 'DistrictLeadService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// State Admin: Reactivates a suspended District Lead
  Future<void> reactivateDistrictLead({
    required String userId,
    String? reason,
  }) async {
    final actor = await _ensureActiveStateAdmin();
    if (userId.isEmpty) throw const DatabaseFailure('User ID is required.');

    if (_isDemoMode || _client == null) {
      final userList = _ref.read(demoAdminUsersProvider);
      final idx = userList.indexWhere((u) => u.id == userId);
      if (idx >= 0) {
        final u = userList[idx].copyWith(
          accountStatus: AccountStatus.active,
          isActive: true,
        );
        _ref.read(demoAdminUsersProvider.notifier).updateUser(u);
      }
      final appList = _ref.read(demoDistrictLeadAppsProvider);
      final appIdx = appList.indexWhere((a) => a.userId == userId && a.isSuspended);
      if (appIdx >= 0) {
        final a = appList[appIdx].copyWith(status: AccountStatus.active);
        _ref.read(demoDistrictLeadAppsProvider.notifier).updateApplication(a);
      }
      _ref.read(demoAuditLogsProvider.notifier).addLog(
        AdminAuditLogModel(
          id: 'audit-${DateTime.now().millisecondsSinceEpoch}',
          actorId: actor.id,
          actorName: actor.fullName,
          targetUserId: userId,
          actionType: 'REACTIVATE_DISTRICT_LEAD',
          notes: reason ?? 'Reactivated by State Admin',
          createdAt: DateTime.now(),
        ),
      );
      _invalidateProviders();
      return;
    }

    try {
      await _client.rpc<dynamic>('reactivate_district_lead', params: {
        'p_user_id': userId,
        'p_reason': reason,
      });
      _invalidateProviders();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error reactivating district lead', e, null, 'DistrictLeadService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error reactivating district lead', e, stack, 'DistrictLeadService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// State Admin: Reassigns a District Lead to a different district
  Future<void> reassignDistrictLead({
    required String userId,
    required String newDistrict,
    String? reason,
  }) async {
    final actor = await _ensureActiveStateAdmin();
    if (userId.isEmpty) throw const DatabaseFailure('User ID is required.');
    final cleanDistrict = newDistrict.trim();
    if (cleanDistrict.isEmpty) throw const DatabaseFailure('New district is required.');

    if (_isDemoMode || _client == null) {
      final userList = _ref.read(demoAdminUsersProvider);
      final idx = userList.indexWhere((u) => u.id == userId);
      if (idx >= 0) {
        final u = userList[idx].copyWith(assignedDistrict: cleanDistrict);
        _ref.read(demoAdminUsersProvider.notifier).updateUser(u);
      }
      final appList = _ref.read(demoDistrictLeadAppsProvider);
      final appIdx = appList.indexWhere((a) => a.userId == userId && a.isApproved);
      if (appIdx >= 0) {
        final a = appList[appIdx].copyWith(assignedDistrict: cleanDistrict);
        _ref.read(demoDistrictLeadAppsProvider.notifier).updateApplication(a);
      }
      _ref.read(demoAuditLogsProvider.notifier).addLog(
        AdminAuditLogModel(
          id: 'audit-${DateTime.now().millisecondsSinceEpoch}',
          actorId: actor.id,
          actorName: actor.fullName,
          targetUserId: userId,
          actionType: 'REASSIGN_DISTRICT_LEAD',
          notes: reason ?? 'Reassigned to $cleanDistrict',
          createdAt: DateTime.now(),
        ),
      );
      _invalidateProviders();
      return;
    }

    try {
      await _client.rpc<dynamic>('reassign_district_lead', params: {
        'p_user_id': userId,
        'p_new_district': cleanDistrict,
        'p_reason': reason,
      });
      _invalidateProviders();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error reassigning district lead', e, null, 'DistrictLeadService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error reassigning district lead', e, stack, 'DistrictLeadService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// State Admin: Revokes District Lead privileges
  Future<void> revokeDistrictLead({
    required String userId,
    required String reason,
  }) async {
    final actor = await _ensureActiveStateAdmin();
    if (userId.isEmpty) throw const DatabaseFailure('User ID is required.');

    if (_isDemoMode || _client == null) {
      final userList = _ref.read(demoAdminUsersProvider);
      final idx = userList.indexWhere((u) => u.id == userId);
      if (idx >= 0) {
        final u = userList[idx].copyWith(
          role: UserRole.volunteerMaster,
          accountStatus: AccountStatus.revoked,
          isActive: false,
        );
        _ref.read(demoAdminUsersProvider.notifier).updateUser(u);
      }
      _ref.read(demoAuditLogsProvider.notifier).addLog(
        AdminAuditLogModel(
          id: 'audit-${DateTime.now().millisecondsSinceEpoch}',
          actorId: actor.id,
          actorName: actor.fullName,
          targetUserId: userId,
          actionType: 'REVOKE_DISTRICT_LEAD',
          notes: reason,
          createdAt: DateTime.now(),
        ),
      );
      _invalidateProviders();
      return;
    }

    try {
      await _client.rpc<dynamic>('revoke_district_lead', params: {
        'p_user_id': userId,
        'p_reason': reason,
      });
      _invalidateProviders();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error revoking district lead', e, null, 'DistrictLeadService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error revoking district lead', e, stack, 'DistrictLeadService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  void _invalidateProviders() {
    try {
      _ref.invalidate(myDistrictLeadApplicationProvider);
    } catch (_) {}
    try {
      _ref.invalidate(districtLeadApplicationsListProvider);
    } catch (_) {}
    try {
      _ref.invalidate(adminUsersListProvider);
    } catch (_) {}
    try {
      _ref.invalidate(currentUserProfileProvider);
    } catch (_) {}
  }
}
