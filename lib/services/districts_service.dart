// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - DISTRICTS SERVICE
// ==============================================================================
//
// What this file does:
// Handles all database communication and business logic for administrative districts
// across Odisha:
// 1. Fetching districts with search, status filtering, and sorting.
// 2. State Admin creation, updating, and deactivation of districts.
// 3. Assigning and reassigning District Leads.
// 4. District Lead querying and updating of permitted district operational info.
// 5. Calculating district-level statistics (total centers, active centers, members).
// 6. Complete in-memory interactive Demo Mode support for testing.
// ==============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/app_user.dart';
import '../models/district_model.dart';
import '../models/user_role.dart';
import 'admin_user_service.dart';
import 'auth_service.dart';
import 'centers_service.dart';
import 'supabase_service.dart';

/// In-memory demo districts notifier for offline and prototype testing
class DemoDistrictsNotifier extends StateNotifier<List<DistrictModel>> {
  DemoDistrictsNotifier() : super(DistrictModel.demoDistricts());

  void addDistrict(DistrictModel district) {
    state = [district, ...state];
  }

  void updateDistrict(DistrictModel updated) {
    state = state.map((d) => d.id == updated.id ? updated : d).toList();
  }

  void reset() {
    state = DistrictModel.demoDistricts();
  }
}

final demoDistrictsProvider = StateNotifierProvider<DemoDistrictsNotifier, List<DistrictModel>>((ref) {
  return DemoDistrictsNotifier();
});

class DistrictsFilter {
  final String? searchQuery;
  final String? status; // 'all', 'active', 'inactive'

  const DistrictsFilter({
    this.searchQuery,
    this.status,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DistrictsFilter &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          status == other.status;

  @override
  int get hashCode => searchQuery.hashCode ^ status.hashCode;
}

final districtsServiceProvider = Provider<DistrictsService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return DistrictsService(client, ref);
});

final districtsListProvider = FutureProvider.family<List<DistrictModel>, DistrictsFilter>((ref, filter) async {
  ref.watch(demoDistrictsProvider);
  final service = ref.read(districtsServiceProvider);
  return service.fetchDistricts(filter: filter);
});

final districtDetailProvider = FutureProvider.family<DistrictModel?, String>((ref, idOrName) async {
  ref.watch(demoDistrictsProvider);
  final service = ref.read(districtsServiceProvider);
  return service.fetchDistrictByIdOrName(idOrName);
});

final myDistrictProvider = FutureProvider<DistrictModel?>((ref) async {
  ref.watch(demoDistrictsProvider);
  final service = ref.read(districtsServiceProvider);
  return service.fetchMyDistrict();
});

class DistrictStats {
  final String districtId;
  final String districtName;
  final int totalCenters;
  final int activeCenters;
  final int underConstructionCenters;
  final int totalActiveMembers;

  const DistrictStats({
    required this.districtId,
    required this.districtName,
    this.totalCenters = 0,
    this.activeCenters = 0,
    this.underConstructionCenters = 0,
    this.totalActiveMembers = 0,
  });

  factory DistrictStats.fromMap(Map<String, dynamic> map) {
    return DistrictStats(
      districtId: map['district_id'] as String? ?? '',
      districtName: map['district_name'] as String? ?? '',
      totalCenters: (map['total_centers'] as num?)?.toInt() ?? 0,
      activeCenters: (map['active_centers'] as num?)?.toInt() ?? 0,
      underConstructionCenters: (map['under_construction_centers'] as num?)?.toInt() ?? 0,
      totalActiveMembers: ((map['total_members'] ?? map['total_active_members']) as num?)?.toInt() ?? 0,
    );
  }
}

class StateCenterStats {
  final int totalCenters;
  final int activeCenters;
  final int underConstruction;
  final int totalDistricts;
  final int activeDistricts;
  final int unassignedCenters;

  const StateCenterStats({
    this.totalCenters = 0,
    this.activeCenters = 0,
    this.underConstruction = 0,
    this.totalDistricts = 30,
    this.activeDistricts = 30,
    this.unassignedCenters = 0,
  });

  factory StateCenterStats.fromMap(Map<String, dynamic> map) {
    return StateCenterStats(
      totalCenters: (map['total_centers'] as num?)?.toInt() ?? 0,
      activeCenters: (map['active_centers'] as num?)?.toInt() ?? 0,
      underConstruction: ((map['under_construction'] ?? map['under_construction_centers']) as num?)?.toInt() ?? 0,
      totalDistricts: (map['total_districts'] as num?)?.toInt() ?? 30,
      activeDistricts: (map['active_districts'] as num?)?.toInt() ?? 30,
      unassignedCenters: (map['unassigned_centers'] as num?)?.toInt() ?? 0,
    );
  }
}

final districtStatsProvider = FutureProvider.family<DistrictStats, String>((ref, districtName) async {
  final service = ref.read(districtsServiceProvider);
  final map = await service.fetchDistrictStats(districtName);
  return DistrictStats.fromMap(map);
});

final stateCenterStatsProvider = FutureProvider<StateCenterStats>((ref) async {
  ref.watch(demoDistrictsProvider);
  ref.watch(demoCentersProvider);
  final service = ref.read(districtsServiceProvider);
  final map = await service.fetchStateCenterStats();
  return StateCenterStats.fromMap(map);
});

class DistrictsService {
  final SupabaseClient? _client;
  final Ref _ref;

  DistrictsService(this._client, this._ref);

  bool get _isDemoMode => _ref.read(isDemoModeProvider);

  /// Helper to get current profile
  Future<AppUser?> _getCurrentUser() async {
    return _ref.read(currentUserProfileProvider.future).catchError((_) => null);
  }

  /// Fetches districts matching the filter
  Future<List<DistrictModel>> fetchDistricts({
    DistrictsFilter filter = const DistrictsFilter(),
  }) async {
    if (_isDemoMode || _client == null) {
      var list = _ref.read(demoDistrictsProvider);
      final allCenters = _ref.read(demoCentersProvider);

      // Dynamically calculate center counts in demo mode
      list = list.map((d) {
        final dCenters = allCenters.where((c) => c.district.toLowerCase() == d.name.toLowerCase() || c.districtId == d.id).toList();
        final activeC = dCenters.where((c) => c.isActive).length;
        return d.copyWith(
          totalCenters: dCenters.length,
          activeCenters: activeC,
        );
      }).toList();

      if (filter.status != null && filter.status!.isNotEmpty && filter.status != 'all') {
        list = list.where((d) => d.status == filter.status).toList();
      }
      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        list = list.where((d) =>
            d.name.toLowerCase().contains(q) ||
            d.code.toLowerCase().contains(q) ||
            (d.headquarters?.toLowerCase().contains(q) ?? false)).toList();
      }

      // Sort alphabetically by name
      list.sort((a, b) => a.name.compareTo(b.name));
      return list;
    }

    try {
      var query = _client.from('districts').select('*, profiles:district_lead_id(full_name)');

      if (filter.status != null && filter.status!.isNotEmpty && filter.status != 'all') {
        query = query.eq('status', filter.status!);
      }
      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim();
        query = query.or('name.ilike.%$q%,code.ilike.%$q%,headquarters.ilike.%$q%');
      }

      final response = await query.order('name', ascending: true);
      final rawList = response as List;

      return rawList.map((row) => DistrictModel.fromMap(Map<String, dynamic>.from(row as Map))).toList();
    } on PostgrestException catch (e) {
      AppLogger.error('Error fetching districts', e, null, 'DistrictsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error fetching districts', e, stack, 'DistrictsService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Fetches a district by ID or name
  Future<DistrictModel?> fetchDistrictByIdOrName(String idOrName) async {
    final list = await fetchDistricts();
    final q = idOrName.trim().toLowerCase();
    try {
      return list.firstWhere(
        (d) =>
            d.id == idOrName ||
            d.name.toLowerCase() == q ||
            d.name.toLowerCase().split('(').first.trim() == q ||
            d.code.toLowerCase() == q,
      );
    } catch (_) {
      return null;
    }
  }

  /// Fetches the assigned district for the current District Lead
  Future<DistrictModel?> fetchMyDistrict() async {
    final user = await _getCurrentUser();
    if (user == null || user.assignedDistrict == null) return null;
    return fetchDistrictByIdOrName(user.assignedDistrict!);
  }

  /// State Admin: Create a new district
  Future<DistrictModel> createDistrict({
    required String name,
    required String code,
    String? headquarters,
    String? contactNumber,
    String? email,
    String? notes,
    String? districtLeadId,
  }) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isStateAdmin) {
      throw const PermissionFailure('Access denied: Only State Admins can create new districts.');
    }

    final cleanName = name.trim();
    final cleanCode = code.trim().toUpperCase();

    if (cleanName.isEmpty) throw const DatabaseFailure('District name is required.');
    if (cleanCode.isEmpty) throw const DatabaseFailure('District code is required (e.g. OD-KHO).');

    // Duplicate check
    final existing = await fetchDistricts();
    if (existing.any((d) =>
        d.name.toLowerCase() == cleanName.toLowerCase() ||
        d.name.toLowerCase().split('(').first.trim() == cleanName.toLowerCase())) {
      throw DatabaseFailure('A district named "$cleanName" already exists.');
    }
    if (existing.any((d) => d.code.toUpperCase() == cleanCode)) {
      throw DatabaseFailure('District code "$cleanCode" is already in use.');
    }

    if (_isDemoMode || _client == null) {
      final newDistrict = DistrictModel(
        id: 'dist-${DateTime.now().millisecondsSinceEpoch}',
        name: cleanName,
        code: cleanCode,
        headquarters: headquarters?.trim(),
        contactNumber: contactNumber?.trim(),
        email: email?.trim(),
        notes: notes?.trim(),
        districtLeadId: districtLeadId,
        status: 'active',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      _ref.read(demoDistrictsProvider.notifier).addDistrict(newDistrict);
      _invalidateProviders();
      return newDistrict;
    }

    try {
      final response = await _client.from('districts').insert({
        'name': cleanName,
        'code': cleanCode,
        'headquarters': headquarters?.trim().isEmpty == true ? null : headquarters?.trim(),
        'contact_number': contactNumber?.trim().isEmpty == true ? null : contactNumber?.trim(),
        'email': email?.trim().isEmpty == true ? null : email?.trim(),
        'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
        'district_lead_id': districtLeadId,
        'status': 'active',
      }).select().single();

      _invalidateProviders();
      return DistrictModel.fromMap(Map<String, dynamic>.from(response));
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error creating district', e, null, 'DistrictsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error creating district', e, stack, 'DistrictsService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Update district information
  Future<void> updateDistrict({
    required String id,
    String? name,
    String? code,
    String? headquarters,
    String? contactNumber,
    String? email,
    String? notes,
    String? status,
    String? districtLeadId,
  }) async {
    final user = await _getCurrentUser();
    if (user == null) {
      throw const PermissionFailure('You must be signed in to update district records.');
    }

    final target = await fetchDistrictByIdOrName(id);
    if (target == null) throw const DatabaseFailure('District not found.');

    final isStateAdmin = user.isStateAdmin;
    final isAssignedLead = user.isDistrictCoordinator &&
        (target.districtLeadId == user.id ||
         (user.assignedDistrict != null &&
          (user.assignedDistrict!.toLowerCase() == target.name.toLowerCase() ||
           target.name.toLowerCase().contains(user.assignedDistrict!.toLowerCase()) ||
           user.assignedDistrict!.toLowerCase().contains(target.name.toLowerCase()))));

    if (!isStateAdmin && !isAssignedLead) {
      throw const PermissionFailure('Access denied: You do not have permission to edit this district.');
    }

    // District Leads cannot rename, change code, reassign lead, or change status
    if (!isStateAdmin) {
      if (name != null && name.trim() != target.name) {
        throw const PermissionFailure('District Leads cannot alter the official district name.');
      }
      if (code != null && code.trim().toUpperCase() != target.code) {
        throw const PermissionFailure('District Leads cannot alter the district code.');
      }
      if (status != null && status != target.status) {
        throw const PermissionFailure('District Leads cannot activate or deactivate districts.');
      }
      if (districtLeadId != null && districtLeadId != target.districtLeadId) {
        throw const PermissionFailure('District Leads cannot reassign district coordinators.');
      }
    }

    if (_isDemoMode || _client == null) {
      final updated = target.copyWith(
        name: isStateAdmin ? (name?.trim() ?? target.name) : target.name,
        code: isStateAdmin ? (code?.trim().toUpperCase() ?? target.code) : target.code,
        headquarters: headquarters?.trim() ?? target.headquarters,
        contactNumber: contactNumber?.trim() ?? target.contactNumber,
        email: email?.trim() ?? target.email,
        notes: notes?.trim() ?? target.notes,
        status: isStateAdmin ? (status ?? target.status) : target.status,
        districtLeadId: isStateAdmin ? (districtLeadId ?? target.districtLeadId) : target.districtLeadId,
        updatedAt: DateTime.now(),
      );

      _ref.read(demoDistrictsProvider.notifier).updateDistrict(updated);
      _invalidateProviders();
      return;
    }

    try {
      final updates = <String, dynamic>{
        'headquarters': headquarters?.trim(),
        'contact_number': contactNumber?.trim(),
        'email': email?.trim(),
        'notes': notes?.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (isStateAdmin) {
        if (name != null && name.trim().isNotEmpty) updates['name'] = name.trim();
        if (code != null && code.trim().isNotEmpty) updates['code'] = code.trim().toUpperCase();
        if (status != null) updates['status'] = status;
        if (districtLeadId != null) updates['district_lead_id'] = districtLeadId;
      }

      await _client.from('districts').update(updates).eq('id', id);
      _invalidateProviders();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error updating district', e, null, 'DistrictsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error updating district', e, stack, 'DistrictsService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// State Admin: Assign or reassign District Lead
  Future<void> assignDistrictLead({
    required String districtId,
    required String leadUserId,
    String? notes,
  }) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isStateAdmin) {
      throw const PermissionFailure('Access denied: Only State Admins can assign District Leads.');
    }

    final targetDistrict = await fetchDistrictByIdOrName(districtId);
    if (targetDistrict == null) throw const DatabaseFailure('District not found.');

    if (_isDemoMode || _client == null) {
      final userList = _ref.read(demoAdminUsersProvider);
      final leadIdx = userList.indexWhere((u) => u.id == leadUserId);
      String leadName = 'Assigned Coordinator';
      if (leadIdx >= 0) {
        leadName = userList[leadIdx].fullName;
        final u = userList[leadIdx].copyWith(
          role: UserRole.districtCoordinator,
          assignedDistrict: targetDistrict.name,
          accountStatus: AccountStatus.active,
          isActive: true,
        );
        _ref.read(demoAdminUsersProvider.notifier).updateUser(u);
      }

      final updated = targetDistrict.copyWith(
        districtLeadId: leadUserId,
        districtLeadName: leadName,
        updatedAt: DateTime.now(),
      );

      _ref.read(demoDistrictsProvider.notifier).updateDistrict(updated);
      _invalidateProviders();
      return;
    }

    try {
      await _client.from('districts').update({
        'district_lead_id': leadUserId,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', districtId);

      // Update user profile's assigned district
      await _client.from('profiles').update({
        'role': 'district_coordinator',
        'assigned_district': targetDistrict.name,
        'account_status': 'ACTIVE',
        'is_active': true,
      }).eq('id', leadUserId);

      _invalidateProviders();
    } on PostgrestException catch (e) {
      AppLogger.error('Error assigning district lead', e, null, 'DistrictsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e) {
      throw DatabaseFailure(e.toString());
    }
  }

  /// State Admin: Toggle district status between active & inactive
  Future<void> toggleDistrictStatus({
    required String districtId,
    required String newStatus,
  }) async {
    final user = await _getCurrentUser();
    if (user == null || !user.isStateAdmin) {
      throw const PermissionFailure('Access denied: Only State Admins can change district status.');
    }

    await updateDistrict(id: districtId, status: newStatus);
  }

  /// Calculates or fetches district statistics
  Future<Map<String, dynamic>> fetchDistrictStats(String districtName) async {
    if (_isDemoMode || _client == null) {
      final centers = _ref.read(demoCentersProvider).where(
        (c) => c.district.toLowerCase() == districtName.toLowerCase(),
      ).toList();

      final activeCenters = centers.where((c) => c.isActive).length;
      final underConstruction = centers.where((c) => c.isUnderConstruction).length;
      final assignedIncharges = centers.where((c) => c.hasIncharge).length;

      final members = _ref.read(demoAdminUsersProvider).where(
        (u) => u.assignedDistrict?.toLowerCase() == districtName.toLowerCase() && u.isActive,
      ).length;

      return {
        'district_name': districtName,
        'total_centers': centers.length,
        'active_centers': activeCenters,
        'under_construction_centers': underConstruction,
        'assigned_incharges': assignedIncharges,
        'total_members': members,
      };
    }

    try {
      final res = await _client.rpc<dynamic>('get_district_stats', params: {
        'p_district_name': districtName,
      });
      return Map<String, dynamic>.from(res as Map);
    } catch (_) {
      return {
        'district_name': districtName,
        'total_centers': 0,
        'active_centers': 0,
        'under_construction_centers': 0,
        'assigned_incharges': 0,
        'total_members': 0,
      };
    }
  }

  /// Fetches statewide statistics for State Admin dashboard
  Future<Map<String, dynamic>> fetchStateCenterStats() async {
    if (_isDemoMode || _client == null) {
      final districts = _ref.read(demoDistrictsProvider);
      final centers = _ref.read(demoCentersProvider);

      return {
        'total_districts': districts.length,
        'active_districts': districts.where((d) => d.isActive).length,
        'total_centers': centers.length,
        'active_centers': centers.where((c) => c.isActive).length,
        'under_construction_centers': centers.where((c) => c.isUnderConstruction).length,
        'unassigned_centers': centers.where((c) => !c.hasIncharge).length,
      };
    }

    try {
      final res = await _client.rpc<dynamic>('get_state_center_stats');
      return Map<String, dynamic>.from(res as Map);
    } catch (_) {
      return {
        'total_districts': 30,
        'active_districts': 30,
        'total_centers': 0,
        'active_centers': 0,
        'under_construction_centers': 0,
        'unassigned_centers': 0,
      };
    }
  }

  void _invalidateProviders() {
    try {
      _ref.invalidate(districtsListProvider);
    } catch (_) {}
    try {
      _ref.invalidate(districtDetailProvider);
    } catch (_) {}
    try {
      _ref.invalidate(myDistrictProvider);
    } catch (_) {}
    try {
      _ref.invalidate(stateCenterStatsProvider);
    } catch (_) {}
  }
}

