// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MASTERS & VOLUNTEERS (PEOPLE) SERVICE
// ==============================================================================
//
// What this file does:
// Manages coordinator and member profile records:
// 1. Fetching members from the Supabase `profiles` table with district, role,
//    and search filtering.
// 2. Enforcing role visibility rules:
//    - State Admins can view all members statewide.
//    - District Coordinators can view members only in their assigned district.
//    - Volunteers cannot browse the directory.
// 3. Updating the user's own profile (`full_name` and `phone` only).
//
// Why it is needed:
// Protects personal phone numbers and coordinator data according to PSSM Odisha
// privacy standards and PostgreSQL Row Level Security (RLS).
//
// Effect of changing this file:
// Can expose private phone numbers to unauthorized roles or prevent coordinators
// from updating their contact details.
// ==============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/app_user.dart';
import '../models/user_role.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

/// In-memory demo profiles state notifier for interactive Demo Mode testing
class DemoPeopleNotifier extends StateNotifier<List<AppUser>> {
  DemoPeopleNotifier() : super(AppUser.demoPeople());

  void updatePerson(
    String id,
    String fullName,
    String? phone, {
    String? address,
    String? preferredLanguage,
    String? bio,
    String? photoPath,
  }) {
    state = state.map((p) {
      if (p.id == id) {
        return p.copyWith(
          fullName: fullName,
          phoneNumber: phone,
          address: address,
          preferredLanguage: preferredLanguage,
          bio: bio,
          photoPath: photoPath ?? p.photoPath,
        );
      }
      return p;
    }).toList();
  }

  void updatePhoto(String id, String? photoPath) {
    state = state.map((p) {
      if (p.id == id) {
        return p.copyWith(photoPath: photoPath);
      }
      return p;
    }).toList();
  }

  void reset() {
    state = AppUser.demoPeople();
  }
}

final demoPeopleProvider = StateNotifierProvider<DemoPeopleNotifier, List<AppUser>>((ref) {
  return DemoPeopleNotifier();
});

/// Service class for People directory operations
final peopleServiceProvider = Provider<PeopleService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return PeopleService(client, ref);
});

/// Filter parameters for searching and filtering the People directory
class PeopleFilter {
  final String? searchQuery;
  final String? district;
  final UserRole? roleFilter;

  const PeopleFilter({
    this.searchQuery,
    this.district,
    this.roleFilter,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PeopleFilter &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          district == other.district &&
          roleFilter == other.roleFilter;

  @override
  int get hashCode => searchQuery.hashCode ^ district.hashCode ^ roleFilter.hashCode;
}

/// Provider that fetches the People list based on filters and user authorization:
final peopleListProvider = FutureProvider.family<List<AppUser>, PeopleFilter>((ref, filter) async {
  final service = ref.watch(peopleServiceProvider);
  return service.fetchPeople(filter: filter);
});

class PeopleService {
  final SupabaseClient? _client;
  final Ref _ref;

  PeopleService(this._client, this._ref);

  bool get _isDemoMode => _ref.read(isDemoModeProvider);

  /// Fetches people matching search and filter criteria with role-based restrictions
  Future<List<AppUser>> fetchPeople({required PeopleFilter filter}) async {
    final currentUser = await _ref.read(currentUserProfileProvider.future);
    final userRole = currentUser?.role ?? UserRole.volunteerMaster;

    // -------------------------------------------------------------------------
    // 1. DEMO MODE PATH
    // -------------------------------------------------------------------------
    if (_isDemoMode || _client == null) {
      AppLogger.info('Fetching people from local Demo store', 'PeopleService');

      // Masters / Volunteers are restricted from browsing the state directory
      if (userRole == UserRole.volunteerMaster) {
        return [];
      }

      final allDemo = _ref.read(demoPeopleProvider);

      return allDemo.where((person) {
        // District scoping:
        // District Coordinators see only members in their district
        if (userRole == UserRole.districtCoordinator) {
          final myDistrict = currentUser?.assignedDistrict;
          if (myDistrict != null && person.assignedDistrict != myDistrict) {
            return false;
          }
        } else if (filter.district != null && filter.district != 'All Districts') {
          if (person.assignedDistrict != filter.district) return false;
        }

        // Role filter
        if (filter.roleFilter != null) {
          if (person.role != filter.roleFilter) return false;
        }

        // Search text query
        if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
          final q = filter.searchQuery!.trim().toLowerCase();
          final matchName = person.fullName.toLowerCase().contains(q);
          final matchDistrict = person.assignedDistrict?.toLowerCase().contains(q) ?? false;
          final matchPhone = person.phoneNumber?.contains(q) ?? false;
          final matchRole = person.role?.displayName.toLowerCase().contains(q) ?? false;

          if (!matchName && !matchDistrict && !matchPhone && !matchRole) {
            return false;
          }
        }

        return true;
      }).toList();
    }

    // -------------------------------------------------------------------------
    // 2. LIVE SUPABASE DATABASE PATH (Row Level Security enforced)
    // -------------------------------------------------------------------------
    // Volunteers cannot browse directory
    if (userRole == UserRole.volunteerMaster) {
      return [];
    }

    try {
      AppLogger.info('Fetching profiles from Supabase', 'PeopleService');

      var query = _client.from('profiles').select();

      // District filter (for State Admins; District Coordinators are filtered by RLS automatically)
      if (userRole == UserRole.stateAdmin &&
          filter.district != null &&
          filter.district != 'All Districts' &&
          filter.district!.isNotEmpty) {
        query = query.eq('assigned_district', filter.district!);
      }

      // Role filter
      if (filter.roleFilter != null) {
        query = query.eq('role', filter.roleFilter!.toDatabaseValue());
      }

      final response = await query.order('full_name', ascending: true);
      final List<dynamic> data = response as List<dynamic>;
      var results = data.map((json) => AppUser.fromMap(json as Map<String, dynamic>)).toList();

      // Text search
      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        results = results.where((person) {
          final matchName = person.fullName.toLowerCase().contains(q);
          final matchDistrict = person.assignedDistrict?.toLowerCase().contains(q) ?? false;
          final matchPhone = person.phoneNumber?.contains(q) ?? false;
          final matchRole = person.role?.displayName.toLowerCase().contains(q) ?? false;
          return matchName || matchDistrict || matchPhone || matchRole;
        }).toList();
      }

      return results;
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error fetching profiles', e, null, 'PeopleService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error fetching profiles', e, stack, 'PeopleService');
      throw const DatabaseFailure('Unable to load member directory. Please check connection.');
    }
  }

  /// Updates safe fields (full_name, phone, address, preferred_language, bio) for the user's own profile:
  Future<void> updateMyProfile({
    required String userId,
    required String fullName,
    String? phone,
    String? address,
    String? preferredLanguage,
    String? bio,
  }) async {
    final cleanName = fullName.trim();
    if (cleanName.isEmpty) {
      throw const DatabaseFailure('Full name cannot be empty.');
    }

    final cleanPhone = phone?.trim();
    final cleanAddress = address?.trim();
    final cleanLang = preferredLanguage?.trim().toLowerCase() ?? 'odia';
    final cleanBio = bio?.trim();

    // 1. Demo Mode
    if (_isDemoMode || _client == null) {
      AppLogger.info('Updating demo profile: $cleanName', 'PeopleService');
      _ref.read(demoPeopleProvider.notifier).updatePerson(
            userId,
            cleanName,
            cleanPhone,
            address: cleanAddress?.isEmpty == true ? null : cleanAddress,
            preferredLanguage: cleanLang,
            bio: cleanBio?.isEmpty == true ? null : cleanBio,
          );
      // Invalidate current user profile provider so header and drawer update instantly
      _ref.invalidate(currentUserProfileProvider);
      return;
    }

    // 2. Live Supabase (Calls secure update_my_profile RPC or updates guarded profile table)
    try {
      AppLogger.info('Updating Supabase profile for user: $userId', 'PeopleService');

      try {
        await _client.rpc<dynamic>('update_my_profile', params: {
          'p_full_name': cleanName,
          'p_phone': cleanPhone?.isEmpty == true ? null : cleanPhone,
          'p_address': cleanAddress?.isEmpty == true ? null : cleanAddress,
          'p_preferred_language': cleanLang,
          'p_bio': cleanBio?.isEmpty == true ? null : cleanBio,
        });
      } catch (rpcErr) {
        AppLogger.info('RPC update_my_profile fallback to direct update: $rpcErr', 'PeopleService');
        await _client.from('profiles').update({
          'full_name': cleanName,
          'phone': cleanPhone?.isEmpty == true ? null : cleanPhone,
          'address': cleanAddress?.isEmpty == true ? null : cleanAddress,
          'preferred_language': cleanLang,
          'bio': cleanBio?.isEmpty == true ? null : cleanBio,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', userId);
      }

      // Refresh current user profile provider
      _ref.invalidate(currentUserProfileProvider);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error updating profile', e, null, 'PeopleService');
      throw DatabaseFailure(
        e.code == '42501'
            ? 'Access denied by Row Level Security: You can only edit your own personal details.'
            : e.message,
        code: e.code,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error updating profile', e, stack, 'PeopleService');
      throw const DatabaseFailure('Failed to save profile. Please try again.');
    }
  }

  /// Updates profile photo path for current user:
  Future<void> updateMyProfilePhoto({
    required String userId,
    String? photoPath,
  }) async {
    // 1. Demo Mode
    if (_isDemoMode || _client == null) {
      AppLogger.info('Updating demo profile photo for $userId', 'PeopleService');
      _ref.read(demoPeopleProvider.notifier).updatePhoto(userId, photoPath);
      _ref.invalidate(currentUserProfileProvider);
      return;
    }

    // 2. Live Supabase RPC
    try {
      AppLogger.info('Updating Supabase profile photo for $userId', 'PeopleService');
      try {
        await _client.rpc<dynamic>('update_my_profile_photo', params: {
          'p_photo_path': photoPath,
        });
      } catch (rpcErr) {
        AppLogger.info('RPC update_my_profile_photo fallback: $rpcErr', 'PeopleService');
        await _client.from('profiles').update({
          'photo_path': photoPath,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', userId);
      }
      _ref.invalidate(currentUserProfileProvider);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error updating profile photo', e, null, 'PeopleService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error updating profile photo', e, stack, 'PeopleService');
      throw const DatabaseFailure('Failed to save profile photo.');
    }
  }
}

