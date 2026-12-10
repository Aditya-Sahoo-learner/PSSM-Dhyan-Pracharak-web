// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - DHYANA KENDRAS DATA SERVICE
// ==============================================================================
//
// What this file does:
// Handles all database communication for Dhyana Kendras (Meditation Centers):
// 1. Fetching centers from the Supabase `centers` table with district, status,
//    block, center type, and search filtering.
// 2. Creating a new center (`createCenter`) with unique code validation.
// 3. Updating an existing center (`updateCenter`) with role permission guards.
// 4. Center In-charge assignment and reassignment with audit history.
// 5. In Demo Mode, provides interactive local memory storage so non-technical
//    coordinators can test adding and editing centers without a backend connection.
// ==============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_constants.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/admin_audit_log_model.dart';
import '../models/app_user.dart';
import '../models/center_assignment_model.dart';
import '../models/center_model.dart';
import '../models/center_photo_model.dart';
import '../models/user_role.dart';
import 'admin_user_service.dart';
import 'auth_service.dart';
import 'connectivity_service.dart';
import 'offline_cache_service.dart';
import 'storage_service.dart';
import 'supabase_service.dart';

/// In-memory demo centers state notifier for interactive Demo Mode testing
class DemoCentersNotifier extends StateNotifier<List<CenterModel>> {
  DemoCentersNotifier() : super(CenterModel.demoCenters());

  void addCenter(CenterModel center) {
    state = [center, ...state];
  }

  void updateCenter(CenterModel center) {
    state = state.map((c) => c.id == center.id ? center : c).toList();
  }

  void reset() {
    state = CenterModel.demoCenters();
  }
}

final demoCentersProvider = StateNotifierProvider<DemoCentersNotifier, List<CenterModel>>((ref) {
  return DemoCentersNotifier();
});

/// In-memory demo center assignments history notifier
class DemoCenterAssignmentsNotifier extends StateNotifier<List<CenterAssignmentModel>> {
  DemoCenterAssignmentsNotifier() : super(CenterAssignmentModel.demoAssignments());

  void addAssignment(CenterAssignmentModel assignment) {
    state = [assignment, ...state];
  }

  void endAssignment(String centerId, String inchargeId) {
    state = state.map((a) {
      if (a.centerId == centerId && a.inchargeId == inchargeId && a.isActive) {
        return CenterAssignmentModel(
          id: a.id,
          centerId: a.centerId,
          centerName: a.centerName,
          inchargeId: a.inchargeId,
          inchargeName: a.inchargeName,
          inchargeEmail: a.inchargeEmail,
          inchargePhone: a.inchargePhone,
          assignedBy: a.assignedBy,
          assignedByName: a.assignedByName,
          assignedAt: a.assignedAt,
          isActive: false,
          endedAt: DateTime.now(),
          notes: a.notes,
        );
      }
      return a;
    }).toList();
  }

  void reset() {
    state = CenterAssignmentModel.demoAssignments();
  }
}

final demoCenterAssignmentsProvider = StateNotifierProvider<DemoCenterAssignmentsNotifier, List<CenterAssignmentModel>>((ref) {
  return DemoCenterAssignmentsNotifier();
});

/// Service class for Centers operations
final centersServiceProvider = Provider<CentersService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return CentersService(client, ref);
});

/// Provider that fetches photos for a given center ID:
final centerPhotosProvider = FutureProvider.family<List<CenterPhotoModel>, String>((ref, centerId) async {
  if (centerId.trim().isEmpty) return [];
  final service = ref.read(centersServiceProvider);
  return service.fetchCenterPhotos(centerId);
});

/// Query filter parameter object for searching and filtering centers
class CentersFilter {
  final String? searchQuery;
  final String? district;
  final String? block;
  final String? centerType;
  final String? status;
  final bool sortAlphabetical;

  const CentersFilter({
    this.searchQuery,
    this.district,
    this.block,
    this.centerType,
    this.status,
    this.sortAlphabetical = false,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CentersFilter &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          district == other.district &&
          block == other.block &&
          centerType == other.centerType &&
          status == other.status &&
          sortAlphabetical == other.sortAlphabetical;

  @override
  int get hashCode =>
      searchQuery.hashCode ^
      district.hashCode ^
      block.hashCode ^
      centerType.hashCode ^
      status.hashCode ^
      sortAlphabetical.hashCode;
}

/// Provider that fetches centers based on search, district, and status filters:
final centersListProvider = FutureProvider.family<List<CenterModel>, CentersFilter>((ref, filter) async {
  ref.watch(demoCentersProvider);
  final service = ref.read(centersServiceProvider);
  return service.fetchCenters(filter: filter);
});

/// Provider that fetches single center by ID
final centerDetailProvider = FutureProvider.family<CenterModel?, String>((ref, centerId) async {
  ref.watch(demoCentersProvider);
  final service = ref.read(centersServiceProvider);
  return service.fetchCenterById(centerId);
});

/// Provider that fetches assignments for a given center:
final centerAssignmentsProvider = FutureProvider.family<List<CenterAssignmentModel>, String>((ref, centerId) async {
  ref.watch(demoCenterAssignmentsProvider);
  final service = ref.read(centersServiceProvider);
  return service.fetchCenterAssignments(centerId);
});

/// Provider for eligible users who can be assigned as Center In-Charge
final eligibleInchargesProvider = FutureProvider.family<List<AppUser>, String?>((ref, district) async {
  final service = ref.read(centersServiceProvider);
  return service.fetchEligibleIncharges(district: district);
});

class CentersService {
  final SupabaseClient? _client;
  final Ref _ref;

  CentersService(this._client, this._ref);

  /// Checks if live Supabase is active or if the app is running in Demo Mode
  bool get _isDemoMode => _ref.read(isDemoModeProvider);

  Future<AppUser?> _getCurrentUser() async {
    return _ref.read(currentUserProfileProvider.future).catchError((_) => null);
  }

  /// Fetches a specific center by ID
  Future<CenterModel?> fetchCenterById(String centerId) async {
    final centers = await fetchCenters(filter: const CentersFilter());
    try {
      return centers.firstWhere((c) => c.id == centerId);
    } catch (_) {
      return null;
    }
  }

  /// Fetches centers matching the given filters:
  Future<List<CenterModel>> fetchCenters({required CentersFilter filter}) async {
    // -------------------------------------------------------------------------
    // 1. DEMO MODE PATH (Local in-memory preview)
    // -------------------------------------------------------------------------
    if (_isDemoMode || _client == null) {
      AppLogger.info('Fetching centers from local Demo store', 'CentersService');
      final allDemo = _ref.read(demoCentersProvider);

      final results = allDemo.where((center) {
        // District filter
        if (filter.district != null && filter.district != 'All Districts' && filter.district!.isNotEmpty) {
          if (center.district.toLowerCase() != filter.district!.toLowerCase()) return false;
        }

        // Block filter
        if (filter.block != null && filter.block!.isNotEmpty && filter.block != 'All Blocks') {
          if (center.block?.toLowerCase() != filter.block!.toLowerCase()) return false;
        }

        // Center Type filter
        if (filter.centerType != null && filter.centerType!.isNotEmpty && filter.centerType != 'All Types') {
          if (center.centerType != filter.centerType) return false;
        }

        // Status filter
        if (filter.status != null && filter.status != 'all' && filter.status!.isNotEmpty) {
          if (center.status != filter.status) return false;
        }

        // Search text query (matches name, code, district, block, or village/city)
        if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
          final q = filter.searchQuery!.trim().toLowerCase();
          final matchName = center.name.toLowerCase().contains(q);
          final matchCode = center.code?.toLowerCase().contains(q) ?? false;
          final matchDistrict = center.district.toLowerCase().contains(q);
          final matchBlock = center.block?.toLowerCase().contains(q) ?? false;
          final matchVillage = center.villageOrCity?.toLowerCase().contains(q) ?? false;
          final matchAddress = center.address?.toLowerCase().contains(q) ?? false;

          if (!matchName && !matchCode && !matchDistrict && !matchBlock && !matchVillage && !matchAddress) {
            return false;
          }
        }

        return true;
      }).toList();

      if (filter.sortAlphabetical) {
        results.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      }

      return results;
    }

    // -------------------------------------------------------------------------
    // 2. LIVE SUPABASE DATABASE PATH (with PWA Offline Cache Fallback)
    // -------------------------------------------------------------------------
    final offlineCache = _ref.read(offlineCacheServiceProvider);
    final isOffline = _ref.read(networkStateProvider) == NetworkState.offline;

    List<CenterModel> filterLocally(List<CenterModel> source) {
      var list = source.where((center) {
        if (filter.district != null && filter.district != 'All Districts' && filter.district!.isNotEmpty) {
          if (center.district.toLowerCase() != filter.district!.toLowerCase()) return false;
        }
        if (filter.block != null && filter.block!.isNotEmpty && filter.block != 'All Blocks') {
          if (center.block?.toLowerCase() != filter.block!.toLowerCase()) return false;
        }
        if (filter.centerType != null && filter.centerType!.isNotEmpty && filter.centerType != 'All Types') {
          if (center.centerType != filter.centerType) return false;
        }
        if (filter.status != null && filter.status != 'all' && filter.status!.isNotEmpty) {
          if (center.status != filter.status) return false;
        }
        if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
          final q = filter.searchQuery!.trim().toLowerCase();
          final matchName = center.name.toLowerCase().contains(q);
          final matchCode = center.code?.toLowerCase().contains(q) ?? false;
          final matchDistrict = center.district.toLowerCase().contains(q);
          final matchBlock = center.block?.toLowerCase().contains(q) ?? false;
          final matchVillage = center.villageOrCity?.toLowerCase().contains(q) ?? false;
          final matchAddress = center.address?.toLowerCase().contains(q) ?? false;
          if (!matchName && !matchCode && !matchDistrict && !matchBlock && !matchVillage && !matchAddress) {
            return false;
          }
        }
        return true;
      }).toList();
      if (filter.sortAlphabetical) {
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      }
      return list;
    }

    if (isOffline) {
      final cached = await offlineCache.getCachedCenters();
      if (cached.isNotEmpty) return filterLocally(cached);
    }

    try {
      AppLogger.info('Fetching centers from Supabase', 'CentersService');

      var query = _client.from('centers').select('*, profiles:incharge_id(full_name)');

      // District filter (if not "All Districts")
      if (filter.district != null && filter.district != 'All Districts' && filter.district!.isNotEmpty) {
        query = query.eq('district', filter.district!);
      }

      // Block filter
      if (filter.block != null && filter.block!.isNotEmpty && filter.block != 'All Blocks') {
        query = query.eq('block', filter.block!);
      }

      // Center Type filter
      if (filter.centerType != null && filter.centerType!.isNotEmpty && filter.centerType != 'All Types') {
        query = query.eq('center_type', filter.centerType!);
      }

      // Status filter (if not "all")
      if (filter.status != null && filter.status != 'all' && filter.status!.isNotEmpty) {
        query = query.eq('status', filter.status!);
      }

      // Order by name ascending
      final response = await query.order('name', ascending: true);

      final List<dynamic> data = response as List<dynamic>;
      var results = data.map((json) => CenterModel.fromMap(json as Map<String, dynamic>)).toList();

      if ((filter.district == null || filter.district == 'All Districts') &&
          (filter.searchQuery == null || filter.searchQuery!.trim().isEmpty)) {
        await offlineCache.cacheCenters(results);
      }

      // Client-side text search across combined text fields for instant responsiveness
      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        results = results.where((center) {
          final matchName = center.name.toLowerCase().contains(q);
          final matchCode = center.code?.toLowerCase().contains(q) ?? false;
          final matchDistrict = center.district.toLowerCase().contains(q);
          final matchBlock = center.block?.toLowerCase().contains(q) ?? false;
          final matchVillage = center.villageOrCity?.toLowerCase().contains(q) ?? false;
          final matchAddress = center.address?.toLowerCase().contains(q) ?? false;
          return matchName || matchCode || matchDistrict || matchBlock || matchVillage || matchAddress;
        }).toList();
      }

      if (filter.sortAlphabetical) {
        results.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      }

      return results;
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error fetching centers', e, null, 'CentersService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error fetching centers', e, stack, 'CentersService');
      final cached = await offlineCache.getCachedCenters();
      if (cached.isNotEmpty) {
        return filterLocally(cached);
      }
      throw const DatabaseFailure('Unable to load centers. Please check your network connection.');
    }
  }

  /// Creates a new Dhyana Kendra record:
  Future<CenterModel> createCenter(CenterModel center) async {
    final user = await _getCurrentUser();
    if (user != null) {
      if (user.isVolunteer || user.isCenterInCharge) {
        throw const PermissionFailure('Access denied: You do not have permission to register new centers.');
      }
      if (user.isDistrictCoordinator) {
        final myDistrict = user.assignedDistrict;
        if (myDistrict == null ||
            (!center.district.toLowerCase().contains(myDistrict.toLowerCase()) &&
             !myDistrict.toLowerCase().contains(center.district.toLowerCase()))) {
          throw PermissionFailure('Access denied: District Leads can register centers only within their assigned district ($myDistrict).');
        }
      }
    }

    if (center.name.trim().isEmpty) throw const DatabaseFailure('Center name is required.');
    if (center.district.trim().isEmpty) throw const DatabaseFailure('District is required.');

    // Auto-generate code if empty or validate uniqueness
    String centerCode = (center.code ?? '').trim().toUpperCase();
    final allCenters = await fetchCenters(filter: const CentersFilter());

    if (centerCode.isEmpty) {
      final prefix = center.district.replaceAll(RegExp(r'[^A-Za-z]'), '').substring(0, 3).toUpperCase();
      final count = allCenters.where((c) => c.district.toLowerCase() == center.district.toLowerCase()).length + 1;
      centerCode = '$prefix-${count.toString().padLeft(3, '0')}';
    } else {
      if (allCenters.any((c) => (c.code ?? '').toUpperCase() == centerCode)) {
        throw DatabaseFailure('Center code "$centerCode" is already in use. Please choose a unique code.');
      }
    }

    final centerToSave = center.copyWith(code: centerCode);

    // 1. Demo Mode
    if (_isDemoMode || _client == null) {
      final newCenter = centerToSave.copyWith(
        id: centerToSave.id.isNotEmpty && !centerToSave.id.startsWith('temp')
            ? centerToSave.id
            : 'demo-center-${DateTime.now().microsecondsSinceEpoch}',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _ref.read(demoCentersProvider.notifier).addCenter(newCenter);
      _invalidateProviders();
      return newCenter;
    }

    // 2. Live Supabase
    try {
      AppLogger.info('Inserting center: ${centerToSave.name}', 'CentersService');
      final insertData = centerToSave.toMap();

      final response = await _client
          .from('centers')
          .insert(insertData)
          .select()
          .single();

      _invalidateProviders();
      return CenterModel.fromMap(response);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error creating center', e, null, 'CentersService');
      if (e.message.contains('uq_centers_code') || e.code == '23505') {
        throw DatabaseFailure('Center code "$centerCode" is already registered. Please choose a unique code.');
      }
      throw DatabaseFailure(
        e.code == '42501'
            ? 'Access denied by Row Level Security: You are not authorized to create centers in this district.'
            : e.message,
        code: e.code,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error creating center', e, stack, 'CentersService');
      if (e is Failure) rethrow;
      throw const DatabaseFailure('Failed to register center. Please try again.');
    }
  }

  /// Updates an existing Dhyana Kendra record:
  Future<CenterModel> updateCenter(CenterModel center) async {
    final user = await _getCurrentUser();
    if (user != null) {
      if (user.isVolunteer) {
        throw const PermissionFailure('Access denied: Volunteers cannot modify center details.');
      }

      if (user.isDistrictCoordinator) {
        final myDistrict = user.assignedDistrict;
        if (myDistrict == null ||
            (!center.district.toLowerCase().contains(myDistrict.toLowerCase()) &&
             !myDistrict.toLowerCase().contains(center.district.toLowerCase()))) {
          throw PermissionFailure('Access denied: District Leads can edit centers only in their assigned district ($myDistrict).');
        }
      }

      if (user.isCenterInCharge) {
        if (user.assignedCenterId != center.id && user.id != center.inchargeId) {
          throw const PermissionFailure('Access denied: Centre In-charges can edit only their assigned center.');
        }

        // Center In-Charges cannot alter status, district, or in-charge
        final existing = await fetchCenterById(center.id);
        if (existing != null) {
          if (center.status != existing.status) {
            throw const PermissionFailure('Centre In-charges cannot modify the center operational status.');
          }
          if (center.district != existing.district) {
            throw const PermissionFailure('Centre In-charges cannot transfer a center to another district.');
          }
        }
      }
    }

    // Code uniqueness check if changed
    if (center.code != null && center.code!.trim().isNotEmpty) {
      final cleanCode = center.code!.trim().toUpperCase();
      final allCenters = await fetchCenters(filter: const CentersFilter());
      if (allCenters.any((c) => c.id != center.id && (c.code ?? '').toUpperCase() == cleanCode)) {
        throw DatabaseFailure('Center code "$cleanCode" is already used by another center.');
      }
    }

    // 1. Demo Mode
    if (_isDemoMode || _client == null) {
      final updatedCenter = center.copyWith(updatedAt: DateTime.now());
      _ref.read(demoCentersProvider.notifier).updateCenter(updatedCenter);
      _invalidateProviders();
      return updatedCenter;
    }

    // 2. Live Supabase
    try {
      AppLogger.info('Updating center ID: ${center.id}', 'CentersService');
      final updateData = center.toMap();

      final response = await _client
          .from('centers')
          .update(updateData)
          .eq('id', center.id)
          .select()
          .single();

      _invalidateProviders();
      return CenterModel.fromMap(response);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error updating center', e, null, 'CentersService');
      if (e.message.contains('uq_centers_code') || e.code == '23505') {
        throw DatabaseFailure('Center code "${center.code}" is already in use by another center.');
      }
      throw DatabaseFailure(
        e.code == '42501'
            ? 'Access denied by Row Level Security: You do not have permission to edit this center.'
            : e.message,
        code: e.code,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error updating center', e, stack, 'CentersService');
      if (e is Failure) rethrow;
      throw const DatabaseFailure('Failed to update center. Please try again.');
    }
  }

  // ---------------------------------------------------------------------------
  // 3. CENTER IN-CHARGE ASSIGNMENT & HISTORY
  // ---------------------------------------------------------------------------

  /// Fetches assignment history for a center
  Future<List<CenterAssignmentModel>> fetchCenterAssignments(String centerId) async {
    if (_isDemoMode || _client == null) {
      return _ref.read(demoCenterAssignmentsProvider).where((a) => a.centerId == centerId).toList();
    }

    try {
      final response = await _client
          .from('center_assignments')
          .select('*, incharge:incharge_id(full_name, email, phone_number), assigner:assigned_by(full_name), centers:center_id(name)')
          .eq('center_id', centerId)
          .order('assigned_at', ascending: false);

      final List<dynamic> data = response as List<dynamic>;
      return data.map((row) => CenterAssignmentModel.fromMap(Map<String, dynamic>.from(row as Map))).toList();
    } on PostgrestException catch (e) {
      AppLogger.error('Error fetching center assignments', e, null, 'CentersService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e) {
      return [];
    }
  }

  /// Fetches eligible users who can be assigned as Center In-Charge
  Future<List<AppUser>> fetchEligibleIncharges({String? district}) async {
    if (_isDemoMode || _client == null) {
      final users = _ref.read(demoAdminUsersProvider);
      return users.where((u) {
        if (!u.isActive) return false;
        if (u.role != UserRole.centerInCharge) return false;
        if (district != null && district.isNotEmpty && district != 'All Districts') {
          if (u.assignedDistrict != null && u.assignedDistrict!.toLowerCase() != district.toLowerCase()) {
            return false;
          }
        }
        return true;
      }).toList();
    }

    try {
      var query = _client.from('profiles').select().eq('role', 'center_incharge').eq('is_active', true);
      if (district != null && district.isNotEmpty && district != 'All Districts') {
        query = query.eq('assigned_district', district);
      }
      final response = await query.order('full_name', ascending: true);
      return (response as List).map((row) => AppUser.fromMap(Map<String, dynamic>.from(row as Map))).toList();
    } catch (e) {
      AppLogger.warn('Error fetching eligible in-charges: $e', 'CentersService');
      return [];
    }
  }

  /// Assigns an eligible user as Center In-Charge
  Future<void> assignCenterIncharge({
    required String centerId,
    required String inchargeId,
    String? notes,
  }) async {
    final caller = await _getCurrentUser();
    if (caller == null) {
      throw const PermissionFailure('Session expired. Please sign in to assign a Center In-charge.');
    }

    final center = await fetchCenterById(centerId);
    if (center == null) throw const DatabaseFailure('Center not found.');

    if (caller.isDistrictCoordinator) {
      final myDistrict = caller.assignedDistrict;
      if (myDistrict == null ||
          (!center.district.toLowerCase().contains(myDistrict.toLowerCase()) &&
           !myDistrict.toLowerCase().contains(center.district.toLowerCase()))) {
        throw PermissionFailure('District Leads can assign Center In-charges only within their assigned district ($myDistrict).');
      }
    } else if (!caller.isStateAdmin) {
      throw const PermissionFailure('Access denied: Only State Admins and District Leads can assign Center In-charges.');
    }

    if (caller.id == inchargeId && !caller.isStateAdmin) {
      throw const PermissionFailure('Self-assignment is not permitted.');
    }

    if (_isDemoMode || _client == null) {
      final userList = _ref.read(demoAdminUsersProvider);
      final candidateIdx = userList.indexWhere((u) => u.id == inchargeId);
      if (candidateIdx == -1) throw const DatabaseFailure('Candidate user not found.');
      final candidate = userList[candidateIdx];

      if (candidate.role != UserRole.centerInCharge) {
        throw const DatabaseFailure('Selected member does not hold the CENTRE_IN_CHARGE role.');
      }
      if (!candidate.isActive) {
        throw const DatabaseFailure('Selected member account is inactive.');
      }

      // Check if candidate is already assigned to another center
      final allCenters = _ref.read(demoCentersProvider);
      final alreadyAssigned = (candidate.assignedCenterId != null &&
              candidate.assignedCenterId!.isNotEmpty &&
              candidate.assignedCenterId != centerId) ||
          allCenters.any((c) => c.id != centerId && c.inchargeId == inchargeId && c.isActive);
      if (alreadyAssigned) {
        throw DatabaseFailure('Coordinator ${candidate.fullName} is already in charge of another active center.');
      }

      // End prior active assignment for this center
      _ref.read(demoCenterAssignmentsProvider.notifier).endAssignment(centerId, center.inchargeId ?? '');

      // Create new assignment record
      final assignment = CenterAssignmentModel(
        id: 'assign-${DateTime.now().millisecondsSinceEpoch}',
        centerId: centerId,
        centerName: center.name,
        inchargeId: inchargeId,
        inchargeName: candidate.fullName,
        inchargeEmail: candidate.email,
        inchargePhone: candidate.phoneNumber,
        assignedBy: caller.id,
        assignedByName: caller.fullName,
        assignedAt: DateTime.now(),
        isActive: true,
        notes: notes,
      );
      _ref.read(demoCenterAssignmentsProvider.notifier).addAssignment(assignment);

      // Update Center
      final updatedCenter = center.copyWith(
        inchargeId: inchargeId,
        inchargeName: candidate.fullName,
        updatedAt: DateTime.now(),
      );
      _ref.read(demoCentersProvider.notifier).updateCenter(updatedCenter);

      // Update User Profile's assignedCenterId
      final updatedUser = candidate.copyWith(
        assignedCenterId: centerId,
        updatedAt: DateTime.now(),
      );
      _ref.read(demoAdminUsersProvider.notifier).updateUser(updatedUser);

      // Add audit log
      _ref.read(demoAuditLogsProvider.notifier).addLog(
        AdminAuditLogModel(
          id: 'audit-${DateTime.now().millisecondsSinceEpoch}',
          actorId: caller.id,
          actorName: caller.fullName,
          targetUserId: inchargeId,
          actionType: 'ASSIGN_CENTER_INCHARGE',
          notes: 'Assigned as In-Charge of ${center.name} (${center.district}).',
          createdAt: DateTime.now(),
        ),
      );

      _invalidateProviders();
      return;
    }

    try {
      await _client.rpc<dynamic>('assign_center_incharge', params: {
        'p_center_id': centerId,
        'p_incharge_id': inchargeId,
        'p_notes': notes,
      });
      _invalidateProviders();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error assigning center in-charge', e, null, 'CentersService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error assigning center in-charge', e, stack, 'CentersService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Removes an in-charge from a center
  Future<void> removeCenterIncharge({
    required String centerId,
    String? reason,
  }) async {
    final caller = await _getCurrentUser();
    if (caller == null) {
      throw const PermissionFailure('Session expired. Please sign in to remove an in-charge.');
    }

    final center = await fetchCenterById(centerId);
    if (center == null) throw const DatabaseFailure('Center not found.');

    if (caller.isDistrictCoordinator) {
      final myDistrict = caller.assignedDistrict;
      if (myDistrict == null || myDistrict.toLowerCase() != center.district.toLowerCase()) {
        throw PermissionFailure('District Leads can manage only centers in their assigned district ($myDistrict).');
      }
    } else if (!caller.isStateAdmin) {
      throw const PermissionFailure('Access denied: Only State Admins and District Leads can remove Center In-charges.');
    }

    if (_isDemoMode || _client == null) {
      final currentInchargeId = center.inchargeId;
      if (currentInchargeId != null) {
        _ref.read(demoCenterAssignmentsProvider.notifier).endAssignment(centerId, currentInchargeId);

        final userList = _ref.read(demoAdminUsersProvider);
        final uIdx = userList.indexWhere((u) => u.id == currentInchargeId);
        if (uIdx != -1) {
          final u = userList[uIdx].copyWith(assignedCenterId: null, updatedAt: DateTime.now());
          _ref.read(demoAdminUsersProvider.notifier).updateUser(u);
        }
      }

      final updatedCenter = center.copyWith(
        clearIncharge: true,
        updatedAt: DateTime.now(),
      );
      _ref.read(demoCentersProvider.notifier).updateCenter(updatedCenter);

      _invalidateProviders();
      return;
    }

    try {
      await _client.rpc<dynamic>('remove_center_incharge', params: {
        'p_center_id': centerId,
        'p_reason': reason,
      });
      _invalidateProviders();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error removing center in-charge', e, null, 'CentersService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error removing center in-charge', e, stack, 'CentersService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  // ---------------------------------------------------------------------------
  // 4. CENTER PHOTOS MANAGEMENT (Pre-Pilot Part C)
  // ---------------------------------------------------------------------------
  static final Map<String, List<CenterPhotoModel>> _demoCenterPhotos = {};

  static void clearDemoCenterPhotos() => _demoCenterPhotos.clear();

  Future<List<CenterPhotoModel>> fetchCenterPhotos(String centerId) async {
    if (centerId.trim().isEmpty) return [];

    if (_isDemoMode || _client == null) {
      return List.from(_demoCenterPhotos[centerId] ?? []);
    }

    try {
      final response = await _client
          .from('center_photos')
          .select()
          .eq('center_id', centerId)
          .order('is_primary', ascending: false)
          .order('sort_order', ascending: true)
          .order('created_at', ascending: true);

      final List<dynamic> data = response as List<dynamic>;
      return data.map((json) => CenterPhotoModel.fromMap(json as Map<String, dynamic>)).toList();
    } on PostgrestException catch (e) {
      AppLogger.error('Error fetching center photos', e, null, 'CentersService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e) {
      AppLogger.error('Unexpected error fetching center photos', e, null, 'CentersService');
      return [];
    }
  }

  Future<CenterPhotoModel> addCenterPhoto({
    required String centerId,
    required String storagePath,
    bool isPrimary = false,
    int sortOrder = 0,
  }) async {
    if (centerId.trim().isEmpty || storagePath.trim().isEmpty) {
      throw const DatabaseFailure('Center ID and storage path are required.');
    }

    if (_isDemoMode || _client == null) {
      final list = _demoCenterPhotos[centerId] ?? [];
      if (list.length >= AppConstants.maxCenterPhotos) {
        throw const DatabaseFailure(
          'Photo limit exceeded: A center can have at most 6 photos (1 primary + 5 additional).',
        );
      }

      final shouldBePrimary = isPrimary || list.isEmpty;
      if (shouldBePrimary) {
        for (var i = 0; i < list.length; i++) {
          list[i] = list[i].copyWith(isPrimary: false);
        }
      }

      final newPhoto = CenterPhotoModel(
        id: 'demo-photo-${DateTime.now().millisecondsSinceEpoch}-${list.length}',
        centerId: centerId,
        storagePath: storagePath,
        isPrimary: shouldBePrimary,
        sortOrder: sortOrder == 0 ? list.length : sortOrder,
        createdAt: DateTime.now(),
      );

      list.add(newPhoto);
      _demoCenterPhotos[centerId] = list;
      _ref.invalidate(centerPhotosProvider(centerId));
      _ref.invalidate(centersListProvider);
      return newPhoto;
    }

    try {
      final response = await _client.rpc<dynamic>('add_center_photo', params: {
        'p_center_id': centerId,
        'p_storage_path': storagePath,
        'p_is_primary': isPrimary,
        'p_sort_order': sortOrder,
      });

      final map = response as Map<String, dynamic>;
      final photoId = map['photo_id'] as String? ?? '';
      final newPhoto = CenterPhotoModel(
        id: photoId,
        centerId: centerId,
        storagePath: storagePath,
        isPrimary: map['is_primary'] as bool? ?? isPrimary,
        sortOrder: sortOrder,
        createdAt: DateTime.now(),
      );

      _ref.invalidate(centerPhotosProvider(centerId));
      _ref.invalidate(centersListProvider);
      return newPhoto;
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error adding center photo', e, null, 'CentersService');
      throw DatabaseFailure(
        e.code == '42501'
            ? 'Access denied by Row Level Security: You do not have permission to add photos for this center.'
            : e.message,
        code: e.code,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error adding center photo', e, stack, 'CentersService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<void> deleteCenterPhoto({
    required String photoId,
    required String centerId,
    String? storagePath,
  }) async {
    if (photoId.trim().isEmpty) return;

    if (_isDemoMode || _client == null) {
      final list = _demoCenterPhotos[centerId] ?? [];
      final idx = list.indexWhere((p) => p.id == photoId);
      if (idx != -1) {
        final removed = list.removeAt(idx);
        if (removed.isPrimary && list.isNotEmpty) {
          list[0] = list[0].copyWith(isPrimary: true);
        }
      }
      _demoCenterPhotos[centerId] = list;
      if (storagePath != null) {
        await _ref.read(storageServiceProvider).deleteCenterPhotoFromStorage(storagePath);
      }
      _ref.invalidate(centerPhotosProvider(centerId));
      _ref.invalidate(centersListProvider);
      return;
    }

    try {
      await _client.rpc<dynamic>('delete_center_photo', params: {
        'p_photo_id': photoId,
      });

      if (storagePath != null && storagePath.isNotEmpty) {
        await _ref.read(storageServiceProvider).deleteCenterPhotoFromStorage(storagePath);
      }

      _ref.invalidate(centerPhotosProvider(centerId));
      _ref.invalidate(centersListProvider);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error deleting center photo', e, null, 'CentersService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error deleting center photo', e, stack, 'CentersService');
      throw const DatabaseFailure('Failed to remove photo.');
    }
  }

  Future<void> setCenterPrimaryPhoto({
    required String photoId,
    required String centerId,
  }) async {
    if (photoId.trim().isEmpty) return;

    if (_isDemoMode || _client == null) {
      final list = _demoCenterPhotos[centerId] ?? [];
      for (var i = 0; i < list.length; i++) {
        list[i] = list[i].copyWith(isPrimary: list[i].id == photoId);
      }
      _demoCenterPhotos[centerId] = list;
      _ref.invalidate(centerPhotosProvider(centerId));
      _ref.invalidate(centersListProvider);
      return;
    }

    try {
      await _client.rpc<dynamic>('set_center_primary_photo', params: {
        'p_photo_id': photoId,
      });

      _ref.invalidate(centerPhotosProvider(centerId));
      _ref.invalidate(centersListProvider);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error setting primary photo', e, null, 'CentersService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error setting primary photo', e, stack, 'CentersService');
      throw const DatabaseFailure('Failed to update primary photo.');
    }
  }

  void _invalidateProviders() {
    try {
      _ref.invalidate(centersListProvider);
    } catch (_) {}
    try {
      _ref.invalidate(centerDetailProvider);
    } catch (_) {}
  }
}
