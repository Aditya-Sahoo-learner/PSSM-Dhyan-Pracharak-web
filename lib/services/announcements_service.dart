import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/announcement_model.dart';
import 'auth_service.dart';
import 'supabase_service.dart';

final announcementsServiceProvider = Provider<AnnouncementsService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return AnnouncementsService(client, ref);
});

final announcementsListProvider = FutureProvider<List<AnnouncementModel>>((ref) async {
  final service = ref.watch(announcementsServiceProvider);
  return service.fetchAnnouncements();
});

class AnnouncementsService {
  final SupabaseClient? _client;
  final Ref _ref;

  AnnouncementsService(this._client, this._ref);

  bool get _isDemoMode => _ref.read(isDemoModeProvider);

  Future<List<AnnouncementModel>> fetchAnnouncements() async {
    if (_isDemoMode || _client == null) {
      return const [];
    }

    try {
      final response = await _client
          .from('announcements')
          .select('*, profiles:author_id(full_name)')
          .order('is_pinned', ascending: false)
          .order('created_at', ascending: false);

      final list = response as List<dynamic>;
      return list
          .map((e) => AnnouncementModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error fetching announcements', e, null, 'AnnouncementsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error fetching announcements', e, stack, 'AnnouncementsService');
      throw const DatabaseFailure('Unable to load announcements. Please check your connection.');
    }
  }

  Future<AnnouncementModel> createAnnouncement(AnnouncementModel announcement) async {
    if (_isDemoMode || _client == null) {
      return announcement.copyWith(
        id: 'demo-ann-${DateTime.now().millisecondsSinceEpoch}',
        createdAt: DateTime.now(),
      );
    }

    try {
      final data = announcement.toMap();
      data['author_id'] = _client.auth.currentUser!.id;

      final response = await _client
          .from('announcements')
          .insert(data)
          .select()
          .single();

      _ref.invalidate(announcementsListProvider);
      return AnnouncementModel.fromMap(Map<String, dynamic>.from(response));
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error creating announcement', e, null, 'AnnouncementsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error creating announcement', e, stack, 'AnnouncementsService');
      throw const DatabaseFailure('Failed to publish announcement.');
    }
  }

  Future<AnnouncementModel> updateAnnouncement(AnnouncementModel announcement) async {
    if (_isDemoMode || _client == null) {
      return announcement;
    }

    try {
      final data = announcement.toMap();
      data.remove('id');
      data.remove('author_id');

      final response = await _client
          .from('announcements')
          .update(data)
          .eq('id', announcement.id)
          .select()
          .single();

      _ref.invalidate(announcementsListProvider);
      return AnnouncementModel.fromMap(Map<String, dynamic>.from(response));
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error updating announcement', e, null, 'AnnouncementsService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Unexpected error updating announcement', e, stack, 'AnnouncementsService');
      throw const DatabaseFailure('Failed to update announcement.');
    }
  }

  Future<void> deleteAnnouncement(String id) async {
    if (_isDemoMode || _client == null) return;
    try {
      await _client.from('announcements').delete().eq('id', id);
      _ref.invalidate(announcementsListProvider);
    } on PostgrestException catch (e) {
      throw DatabaseFailure(e.message, code: e.code);
    }
  }

  Future<AnnouncementModel> togglePin(AnnouncementModel announcement) async {
    return updateAnnouncement(announcement.copyWith(isPinned: !announcement.isPinned));
  }
}
