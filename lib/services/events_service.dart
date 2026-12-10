// Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
//
// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - EVENTS & RETREATS DATA SERVICE
// ==============================================================================
//
// What this file does:
// Handles all database communication for PSSM events, retreats, and camps:
// 1. Fetching scheduled and past events with district, status, and search filters.
// 2. Creating events within the coordinator's authorized district.
// 3. Updating event details (venue, attendance, timings).
// 4. Interactive Demo Mode storage for testing event planning without a live connection.
//
// Why it is needed:
// Centralizes event scheduling logic and enforces PostgreSQL Row Level Security (RLS).
//
// Effect of changing this file:
// Can cause the event calendar to fail loading or prevent coordinators from publishing camps.
// ==============================================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/constants/app_constants.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/event_model.dart';
import '../models/event_photo_model.dart';
import 'auth_service.dart';
import 'connectivity_service.dart';
import 'offline_cache_service.dart';
import 'storage_service.dart';
import 'supabase_service.dart';

/// In-memory demo events notifier for interactive Demo Mode testing
class DemoEventsNotifier extends StateNotifier<List<EventModel>> {
  DemoEventsNotifier() : super(EventModel.demoEvents());

  void addEvent(EventModel event) {
    state = [event, ...state];
  }

  void updateEvent(EventModel event) {
    state = state.map((e) => e.id == event.id ? event : e).toList();
  }

  void reset() {
    state = EventModel.demoEvents();
  }
}

final demoEventsProvider = StateNotifierProvider<DemoEventsNotifier, List<EventModel>>((ref) {
  return DemoEventsNotifier();
});

/// Service class for Events operations
final eventsServiceProvider = Provider<EventsService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return EventsService(client, ref);
});

/// Provider that fetches photos for a given event ID:
final eventPhotosProvider = FutureProvider.family<List<EventPhotoModel>, String>((ref, eventId) async {
  if (eventId.trim().isEmpty) return [];
  final service = ref.read(eventsServiceProvider);
  return service.fetchEventPhotos(eventId);
});

/// Filter parameters for querying events
class EventsFilter {
  final String? searchQuery;
  final String? district;
  final String? eventType;
  final bool? isUpcomingOnly;

  const EventsFilter({
    this.searchQuery,
    this.district,
    this.eventType,
    this.isUpcomingOnly,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EventsFilter &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          district == other.district &&
          eventType == other.eventType &&
          isUpcomingOnly == other.isUpcomingOnly;

  @override
  int get hashCode => searchQuery.hashCode ^ district.hashCode ^ eventType.hashCode ^ isUpcomingOnly.hashCode;
}

/// Provider that fetches events matching active filters:
final eventsListProvider = FutureProvider.family<List<EventModel>, EventsFilter>((ref, filter) async {
  ref.watch(demoEventsProvider);
  final service = ref.read(eventsServiceProvider);
  return service.fetchEvents(filter: filter);
});

class EventsService {
  final SupabaseClient? _client;
  final Ref _ref;

  EventsService(this._client, this._ref);

  bool get _isDemoMode => _ref.read(isDemoModeProvider);

  /// Fetches events matching filter parameters:
  Future<List<EventModel>> fetchEvents({required EventsFilter filter}) async {
    // -------------------------------------------------------------------------
    // 1. DEMO MODE PATH
    // -------------------------------------------------------------------------
    if (_isDemoMode || _client == null) {
      AppLogger.info('Fetching events from Demo store', 'EventsService');
      final allEvents = _ref.read(demoEventsProvider);

      return allEvents.where((event) {
        // District filter
        if (filter.district != null && filter.district != 'All Districts') {
          if (event.district != filter.district) return false;
        }

        // Event type filter
        if (filter.eventType != null && filter.eventType != 'All Types') {
          if (event.eventType != filter.eventType) return false;
        }

        // Upcoming vs Completed
        if (filter.isUpcomingOnly == true && !event.isUpcoming) {
          return false;
        } else if (filter.isUpcomingOnly == false && event.isUpcoming) {
          return false;
        }

        // Search text
        if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
          final q = filter.searchQuery!.trim().toLowerCase();
          final matchTitle = event.title.toLowerCase().contains(q);
          final matchVenue = event.venue.toLowerCase().contains(q);
          final matchDistrict = event.district.toLowerCase().contains(q);
          final matchOrg = event.organizerName?.toLowerCase().contains(q) ?? false;
          if (!matchTitle && !matchVenue && !matchDistrict && !matchOrg) {
            return false;
          }
        }

        return true;
      }).toList();
    }

    // -------------------------------------------------------------------------
    // 2. LIVE SUPABASE DATABASE PATH (with PWA Offline Cache Fallback)
    // -------------------------------------------------------------------------
    final offlineCache = _ref.read(offlineCacheServiceProvider);
    final isOffline = _ref.read(networkStateProvider) == NetworkState.offline;

    List<EventModel> filterLocally(List<EventModel> source) {
      var list = source.where((event) {
        if (filter.district != null && filter.district != 'All Districts' && filter.district!.isNotEmpty) {
          if (event.district != filter.district) return false;
        }
        if (filter.eventType != null && filter.eventType != 'All Types' && filter.eventType!.isNotEmpty) {
          if (event.eventType != filter.eventType) return false;
        }
        if (filter.isUpcomingOnly == true && !event.isUpcoming) return false;
        if (filter.isUpcomingOnly == false && event.isUpcoming) return false;
        if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
          final q = filter.searchQuery!.trim().toLowerCase();
          final matchTitle = event.title.toLowerCase().contains(q);
          final matchVenue = event.venue.toLowerCase().contains(q);
          final matchDistrict = event.district.toLowerCase().contains(q);
          final matchOrg = event.organizerName?.toLowerCase().contains(q) ?? false;
          if (!matchTitle && !matchVenue && !matchDistrict && !matchOrg) return false;
        }
        return true;
      }).toList();
      return list;
    }

    if (isOffline) {
      final cached = await offlineCache.getCachedEvents();
      if (cached.isNotEmpty) return filterLocally(cached);
    }

    try {
      AppLogger.info('Fetching events from Supabase', 'EventsService');

      var query = _client.from('events').select();

      if (filter.district != null && filter.district != 'All Districts' && filter.district!.isNotEmpty) {
        query = query.eq('district', filter.district!);
      }

      if (filter.eventType != null && filter.eventType != 'All Types' && filter.eventType!.isNotEmpty) {
        query = query.eq('event_type', filter.eventType!);
      }

      final response = await query.order('event_date', ascending: true);
      final List<dynamic> data = response as List<dynamic>;
      var results = data.map((json) => EventModel.fromMap(json as Map<String, dynamic>)).toList();

      if ((filter.district == null || filter.district == 'All Districts') &&
          (filter.searchQuery == null || filter.searchQuery!.trim().isEmpty)) {
        await offlineCache.cacheEvents(results);
      }

      if (filter.isUpcomingOnly == true) {
        results = results.where((e) => e.isUpcoming).toList();
      } else if (filter.isUpcomingOnly == false) {
        results = results.where((e) => !e.isUpcoming).toList();
      }

      if (filter.searchQuery != null && filter.searchQuery!.trim().isNotEmpty) {
        final q = filter.searchQuery!.trim().toLowerCase();
        results = results.where((e) {
          final matchTitle = e.title.toLowerCase().contains(q);
          final matchVenue = e.venue.toLowerCase().contains(q);
          final matchDistrict = e.district.toLowerCase().contains(q);
          final matchOrg = e.organizerName?.toLowerCase().contains(q) ?? false;
          return matchTitle || matchVenue || matchDistrict || matchOrg;
        }).toList();
      }

      return results;
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error fetching events', e, null, 'EventsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error fetching events', e, stack, 'EventsService');
      final cached = await offlineCache.getCachedEvents();
      if (cached.isNotEmpty) {
        return filterLocally(cached);
      }
      throw const DatabaseFailure('Unable to load events. Please check your network.');
    }
  }

  /// Creates a new event record:
  Future<EventModel> createEvent(EventModel event) async {
    final currentUser = await _ref.read(currentUserProfileProvider.future);
    final currentUserId = currentUser?.id ?? '';
    final orgName = currentUser?.fullName ?? 'PSSM Coordinator';

    // 1. Demo Mode
    if (_isDemoMode || _client == null) {
      final newEvent = event.copyWith(
        id: 'demo-event-${DateTime.now().millisecondsSinceEpoch}',
        organizerId: currentUserId.isNotEmpty ? currentUserId : 'demo-coordinator-001',
        organizerName: orgName,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _ref.read(demoEventsProvider.notifier).addEvent(newEvent);
      return newEvent;
    }

    // 2. Live Supabase
    try {
      AppLogger.info('Inserting event: ${event.title}', 'EventsService');
      final insertData = event.toMap();
      insertData['organizer_id'] = _client.auth.currentUser!.id;

      final response = await _client
          .from('events')
          .insert(insertData)
          .select()
          .single();

      return EventModel.fromMap(response);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error creating event', e, null, 'EventsService');
      throw DatabaseFailure(
        e.code == '42501'
            ? 'Access denied by Row Level Security: You can only schedule events within your assigned district.'
            : e.message,
        code: e.code,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error creating event', e, stack, 'EventsService');
      throw const DatabaseFailure('Failed to schedule event. Please try again.');
    }
  }

  /// Updates an existing event:
  Future<EventModel> updateEvent(EventModel event) async {
    // 1. Demo Mode
    if (_isDemoMode || _client == null) {
      final updated = event.copyWith(updatedAt: DateTime.now());
      _ref.read(demoEventsProvider.notifier).updateEvent(updated);
      return updated;
    }

    // 2. Live Supabase
    try {
      AppLogger.info('Updating event ID: ${event.id}', 'EventsService');
      final updateData = event.toMap();

      final response = await _client
          .from('events')
          .update(updateData)
          .eq('id', event.id)
          .select()
          .single();

      return EventModel.fromMap(response);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error updating event', e, null, 'EventsService');
      throw DatabaseFailure(
        e.code == '42501'
            ? 'Access denied by Row Level Security: You do not have permission to edit this event.'
            : e.message,
        code: e.code,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error updating event', e, stack, 'EventsService');
      throw const DatabaseFailure('Failed to update event. Please try again.');
    }
  }

  // ---------------------------------------------------------------------------
  // 3. EVENT PHOTOS MANAGEMENT (Pre-Pilot Part C)
  // ---------------------------------------------------------------------------
  static final Map<String, List<EventPhotoModel>> _demoEventPhotos = {};

  static void clearDemoEventPhotos() => _demoEventPhotos.clear();

  /// Fetches all photos associated with an event
  Future<List<EventPhotoModel>> fetchEventPhotos(String eventId) async {
    if (eventId.trim().isEmpty) return [];

    if (_isDemoMode || _client == null) {
      return List.from(_demoEventPhotos[eventId] ?? []);
    }

    try {
      final response = await _client
          .from('event_photos')
          .select()
          .eq('event_id', eventId)
          .order('is_primary', ascending: false)
          .order('sort_order', ascending: true)
          .order('created_at', ascending: true);

      final List<dynamic> data = response as List<dynamic>;
      return data.map((json) => EventPhotoModel.fromMap(json as Map<String, dynamic>)).toList();
    } on PostgrestException catch (e) {
      AppLogger.error('Error fetching event photos', e, null, 'EventsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e) {
      AppLogger.error('Unexpected error fetching event photos', e, null, 'EventsService');
      return [];
    }
  }

  /// Adds a photo to an event via secure RPC
  Future<EventPhotoModel> addEventPhoto({
    required String eventId,
    required String storagePath,
    bool isPrimary = false,
    int sortOrder = 0,
  }) async {
    if (eventId.trim().isEmpty || storagePath.trim().isEmpty) {
      throw const DatabaseFailure('Event ID and storage path are required.');
    }

    // Demo Mode
    if (_isDemoMode || _client == null) {
      final list = _demoEventPhotos[eventId] ?? [];
      if (list.length >= AppConstants.maxEventPhotos) {
        throw const DatabaseFailure(
          'Photo limit exceeded: An event can have at most 9 photos (1 banner + 8 additional).',
        );
      }

      final shouldBePrimary = isPrimary || list.isEmpty;
      if (shouldBePrimary) {
        for (var i = 0; i < list.length; i++) {
          list[i] = list[i].copyWith(isPrimary: false);
        }
      }

      final newPhoto = EventPhotoModel(
        id: 'demo-photo-${DateTime.now().millisecondsSinceEpoch}-${list.length}',
        eventId: eventId,
        storagePath: storagePath,
        isPrimary: shouldBePrimary,
        sortOrder: sortOrder == 0 ? list.length : sortOrder,
        createdAt: DateTime.now(),
      );

      list.add(newPhoto);
      _demoEventPhotos[eventId] = list;
      _ref.invalidate(eventPhotosProvider(eventId));
      _ref.invalidate(eventsListProvider);
      return newPhoto;
    }

    // Live Supabase via secure RPC
    try {
      final response = await _client.rpc<dynamic>('add_event_photo', params: {
        'p_event_id': eventId,
        'p_storage_path': storagePath,
        'p_is_primary': isPrimary,
        'p_sort_order': sortOrder,
      });

      final map = response as Map<String, dynamic>;
      final photoId = map['photo_id'] as String? ?? '';
      final newPhoto = EventPhotoModel(
        id: photoId,
        eventId: eventId,
        storagePath: storagePath,
        isPrimary: map['is_primary'] as bool? ?? isPrimary,
        sortOrder: sortOrder,
        createdAt: DateTime.now(),
      );

      _ref.invalidate(eventPhotosProvider(eventId));
      _ref.invalidate(eventsListProvider);
      return newPhoto;
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error adding event photo', e, null, 'EventsService');
      throw DatabaseFailure(
        e.code == '42501'
            ? 'Access denied by Row Level Security: You do not have permission to add photos for this event.'
            : e.message,
        code: e.code,
      );
    } catch (e, stack) {
      AppLogger.error('Unexpected error adding event photo', e, stack, 'EventsService');
      throw DatabaseFailure(e.toString().replaceAll('Exception: ', ''));
    }
  }

  /// Deletes an event photo via secure RPC and removes it from storage
  Future<void> deleteEventPhoto({
    required String photoId,
    required String eventId,
    String? storagePath,
  }) async {
    if (photoId.trim().isEmpty) return;

    if (_isDemoMode || _client == null) {
      final list = _demoEventPhotos[eventId] ?? [];
      final idx = list.indexWhere((p) => p.id == photoId);
      if (idx != -1) {
        final removed = list.removeAt(idx);
        if (removed.isPrimary && list.isNotEmpty) {
          list[0] = list[0].copyWith(isPrimary: true);
        }
      }
      _demoEventPhotos[eventId] = list;
      if (storagePath != null) {
        await _ref.read(storageServiceProvider).deleteEventPhotoFromStorage(storagePath);
      }
      _ref.invalidate(eventPhotosProvider(eventId));
      _ref.invalidate(eventsListProvider);
      return;
    }

    try {
      await _client.rpc<dynamic>('delete_event_photo', params: {
        'p_photo_id': photoId,
      });

      if (storagePath != null && storagePath.isNotEmpty) {
        await _ref.read(storageServiceProvider).deleteEventPhotoFromStorage(storagePath);
      }

      _ref.invalidate(eventPhotosProvider(eventId));
      _ref.invalidate(eventsListProvider);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error deleting event photo', e, null, 'EventsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error deleting event photo', e, stack, 'EventsService');
      throw const DatabaseFailure('Failed to remove photo.');
    }
  }

  /// Sets a photo as the primary banner for an event via secure RPC
  Future<void> setEventPrimaryPhoto({
    required String photoId,
    required String eventId,
  }) async {
    if (photoId.trim().isEmpty) return;

    if (_isDemoMode || _client == null) {
      final list = _demoEventPhotos[eventId] ?? [];
      for (var i = 0; i < list.length; i++) {
        list[i] = list[i].copyWith(isPrimary: list[i].id == photoId);
      }
      _demoEventPhotos[eventId] = list;
      _ref.invalidate(eventPhotosProvider(eventId));
      _ref.invalidate(eventsListProvider);
      return;
    }

    try {
      await _client.rpc<dynamic>('set_event_primary_photo', params: {
        'p_photo_id': photoId,
      });

      _ref.invalidate(eventPhotosProvider(eventId));
      _ref.invalidate(eventsListProvider);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error setting primary photo', e, null, 'EventsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error setting primary photo', e, stack, 'EventsService');
      throw const DatabaseFailure('Failed to update primary photo.');
    }
  }
}
