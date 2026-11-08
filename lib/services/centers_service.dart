// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - DHYANA KENDRAS DATA SERVICE
// ==============================================================================
//
// What this file does:
// Handles all database communication for Dhyana Kendras (Meditation Centers):
// 1. Fetching centers from the Supabase `centers` table with district, status,
//    and search filtering.
// 2. Creating a new center (`createCenter`).
// 3. Updating an existing center (`updateCenter`).
// 4. In Demo Mode, provides interactive local memory storage so non-technical
//    coordinators can test adding and editing centers without a backend connection.
//
// Why it is needed:
// Centralizes all center CRUD operations. Ensures all database queries use the
// safe public `anon` key, letting PostgreSQL Row Level Security (RLS) enforce
// district and center ownership rules automatically.
//
// Effect of changing this file:
// Can cause centers not to load, fail search queries, or crash center creation forms.
// ==============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_constants.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/center_model.dart';
import '../models/center_photo_model.dart';
import 'auth_service.dart';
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
  final String? status;

  const CentersFilter({
    this.searchQuery,
    this.district,
    this.status,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CentersFilter &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          district == other.district &&
          status == other.status;

  @override
  int get hashCode => searchQuery.hashCode ^ district.hashCode ^ status.hashCode;
}

/// Provider that fetches centers based on search, district, and status filters:
final centersListProvider = FutureProvider.family<List<CenterModel>, CentersFilter>((ref, filter) async {
  final service = ref.read(centersServiceProvider);
  return service.fetchCenters(filter: filter);
});

class CentersService {
  final SupabaseClient? _client;
  final Ref _ref;

  CentersService(this._client, this._ref);

  /// Checks if live Supabase is active or if the app is running in Demo Mode
  bool get _isDemoMode => _ref.read(isDemoModeProvider);

  /// Fetches centers matching the given filters:
  Future<List<CenterModel>> fetchCenters({required CentersFilter filter}) async {
    // -------------------------------------------------------------------------
    // 1. DEMO MODE PATH (Local in-memory preview)
    // -------------------------------------------------------------------------
    if (_isDemoMode || _client == null) {
      AppLogger.info('Fetching centers from local Demo store', 'CentersService');
      final allDemo = _ref.read(demoCentersProvider);

      return allDemo.where((center) {
        // District filter
        if (filter.district != null && filter.district != 'All Districts') {
          if (center.district != filter.district) return false;
        }

        // Status filter
        if (filter.status != null && filter.status != 'all') {
          if (center.status != filter.status) return false;
        }

        // Search text query (matches name, district, block, or village/city)
        if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
          final q = filter.searchQuery!.trim().toLowerCase();
          final matchName = center.name.toLowerCase().contains(q);
          final matchDistrict = center.district.toLowerCase().contains(q);
          final matchBlock = center.block?.toLowerCase().contains(q) ?? false;
          final matchVillage = center.villageOrCity?.toLowerCase().contains(q) ?? false;
          final matchAddress = center.address?.toLowerCase().contains(q) ?? false;

          if (!matchName && !matchDistrict && !matchBlock && !matchVillage && !matchAddress) {
            return false;
          }
        }

        return true;
      }).toList();
    }

    // -------------------------------------------------------------------------
    // 2. LIVE SUPABASE DATABASE PATH (Row Level Security strictly enforced)
    // -------------------------------------------------------------------------
    try {
      AppLogger.info('Fetching centers from Supabase', 'CentersService');

      var query = _client.from('centers').select();

      // District filter (if not "All Districts")
      if (filter.district != null && filter.district != 'All Districts' && filter.district!.isNotEmpty) {
        query = query.eq('district', filter.district!);
      }

      // Status filter (if not "all")
      if (filter.status != null && filter.status != 'all' && filter.status!.isNotEmpty) {
        query = query.eq('status', filter.status!);
      }

      // Order by name ascending
      final response = await query.order('name', ascending: true);

      final List<dynamic> data = response as List<dynamic>;
      var results = data.map((json) => CenterModel.fromMap(json as Map<String, dynamic>)).toList();

      // Client-side text search across combined text fields for instant responsiveness
      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        results = results.where((center) {
          final matchName = center.name.toLowerCase().contains(q);
          final matchDistrict = center.district.toLowerCase().contains(q);
          final matchBlock = center.block?.toLowerCase().contains(q) ?? false;
          final matchVillage = center.villageOrCity?.toLowerCase().contains(q) ?? false;
          final matchAddress = center.address?.toLowerCase().contains(q) ?? false;
          return matchName || matchDistrict || matchBlock || matchVillage || matchAddress;
        }).toList();
      }

      return results;
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error fetching centers', e, null, 'CentersService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error fetching centers', e, stack, 'CentersService');
      throw const DatabaseFailure('Unable to load centers. Please check your network connection.');
    }
  }

  /// Creates a new Dhyana Kendra record:
  Future<CenterModel> createCenter(CenterModel center) async {
    // 1. Demo Mode
    if (_isDemoMode || _client == null) {
      final newCenter = center.copyWith(
        id: 'demo-center-${DateTime.now().millisecondsSinceEpoch}',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _ref.read(demoCentersProvider.notifier).addCenter(newCenter);
      return newCenter;
    }

    // 2. Live Supabase
    try {
      AppLogger.info('Inserting center: ${center.name}', 'CentersService');
      final insertData = center.toMap();

      final response = await _client
          .from('centers')
          .insert(insertData)
          .select()
          .single();

      return CenterModel.fromMap(response);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error creating center', e, null, 'CentersService');
      throw DatabaseFailure(
        e.code == '42501'
            ? 'Access denied by Row Level Security: You are not authorized to create centers in this district.'
            : e.message,
        code: e.code,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error creating center', e, stack, 'CentersService');
      throw const DatabaseFailure('Failed to register center. Please try again.');
    }
  }

  /// Updates an existing Dhyana Kendra record:
  Future<CenterModel> updateCenter(CenterModel center) async {
    // 1. Demo Mode
    if (_isDemoMode || _client == null) {
      final updatedCenter = center.copyWith(updatedAt: DateTime.now());
      _ref.read(demoCentersProvider.notifier).updateCenter(updatedCenter);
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

      return CenterModel.fromMap(response);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error updating center', e, null, 'CentersService');
      throw DatabaseFailure(
        e.code == '42501'
            ? 'Access denied by Row Level Security: You do not have permission to edit this center.'
            : e.message,
        code: e.code,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error updating center', e, stack, 'CentersService');
      throw const DatabaseFailure('Failed to update center. Please try again.');
    }
  }

  // ---------------------------------------------------------------------------
  // 3. CENTER PHOTOS MANAGEMENT (Pre-Pilot Part C)
  // ---------------------------------------------------------------------------
  static final Map<String, List<CenterPhotoModel>> _demoCenterPhotos = {};

  static void clearDemoCenterPhotos() => _demoCenterPhotos.clear();

  /// Fetches all photos associated with a center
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

  /// Adds a photo to a center via secure RPC
  Future<CenterPhotoModel> addCenterPhoto({
    required String centerId,
    required String storagePath,
    bool isPrimary = false,
    int sortOrder = 0,
  }) async {
    if (centerId.trim().isEmpty || storagePath.trim().isEmpty) {
      throw const DatabaseFailure('Center ID and storage path are required.');
    }

    // Demo Mode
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

    // Live Supabase via secure RPC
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

  /// Deletes a center photo via secure RPC and removes it from storage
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

  /// Sets a photo as the primary banner for a center via secure RPC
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
}

