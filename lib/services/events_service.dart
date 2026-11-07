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
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/event_model.dart';
import 'auth_service.dart';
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
  final service = ref.watch(eventsServiceProvider);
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
    // 2. LIVE SUPABASE DATABASE PATH (Row Level Security enforced)
    // -------------------------------------------------------------------------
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
}
