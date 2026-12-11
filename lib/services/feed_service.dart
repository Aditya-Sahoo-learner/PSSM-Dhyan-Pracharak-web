import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/errors/failure.dart';
import '../core/utils/app_logger.dart';
import '../models/feed_item_model.dart';
import 'auth_service.dart';
import 'connectivity_service.dart';
import 'districts_service.dart';
import 'offline_cache_service.dart';
import 'supabase_service.dart';

final feedServiceProvider = Provider<FeedService>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return FeedService(client, ref);
});

class FeedState {
  final List<FeedItemModel> items;
  final FeedFilterType filter;
  final bool myDistrictOnly;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final bool isFromCache;
  final String? error;

  const FeedState({
    this.items = const [],
    this.filter = FeedFilterType.all,
    this.myDistrictOnly = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.isFromCache = false,
    this.error,
  });

  FeedState copyWith({
    List<FeedItemModel>? items,
    FeedFilterType? filter,
    bool? myDistrictOnly,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    bool? isFromCache,
    String? error,
    bool clearError = false,
  }) {
    return FeedState(
      items: items ?? this.items,
      filter: filter ?? this.filter,
      myDistrictOnly: myDistrictOnly ?? this.myDistrictOnly,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      isFromCache: isFromCache ?? this.isFromCache,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final feedControllerProvider = StateNotifierProvider<FeedController, FeedState>((ref) {
  return FeedController(ref);
});

class FeedController extends StateNotifier<FeedState> {
  final Ref _ref;
  static const int _pageSize = 15;
  bool _initializedScope = false;

  FeedController(this._ref) : super(const FeedState(isLoading: true)) {
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    final user = _ref.read(currentUserProfileProvider).valueOrNull;
    if (!_initializedScope && user != null && !user.isStateAdmin && user.assignedDistrict != null) {
      _initializedScope = true;
      state = state.copyWith(myDistrictOnly: true);
    }
    await refresh();
  }

  Future<String?> _resolveDistrictId() async {
    if (!state.myDistrictOnly) return null;
    final user = _ref.read(currentUserProfileProvider).valueOrNull;
    final districtName = user?.assignedDistrict;
    if (districtName == null || districtName.trim().isEmpty) return null;

    try {
      final districts = await _ref.read(districtsListProvider(const DistrictsFilter()).future);
      for (final d in districts) {
        if (d.name.toLowerCase() == districtName.toLowerCase()) {
          return d.id;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> setFilter(FeedFilterType filter) async {
    if (state.filter == filter) return;
    state = state.copyWith(filter: filter, hasMore: true);
    await refresh();
  }

  Future<void> toggleDistrictScope(bool myDistrictOnly) async {
    if (state.myDistrictOnly == myDistrictOnly) return;
    state = state.copyWith(myDistrictOnly: myDistrictOnly, hasMore: true);
    await refresh();
  }

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final districtId = await _resolveDistrictId();
      final result = await _ref.read(feedServiceProvider).fetchFeed(
            districtId: districtId,
            filter: state.filter,
            limit: _pageSize,
            offset: 0,
          );
      state = state.copyWith(
        items: result.items,
        hasMore: result.items.length >= _pageSize,
        isLoading: false,
        isFromCache: result.fromCache,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceAll('Exception: ', '').replaceAll('DatabaseFailure: ', ''),
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final districtId = await _resolveDistrictId();
      final result = await _ref.read(feedServiceProvider).fetchFeed(
            districtId: districtId,
            filter: state.filter,
            limit: _pageSize,
            offset: state.items.length,
          );
      state = state.copyWith(
        items: [...state.items, ...result.items],
        hasMore: result.items.length >= _pageSize,
        isLoadingMore: false,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<void> toggleAtmavandan(FeedItemModel item) async {
    final prevReacted = item.userHasReacted;
    final prevCount = item.atmavandanCount;
    final optimisticReacted = !prevReacted;
    final optimisticCount = (prevCount + (optimisticReacted ? 1 : -1)).clamp(0, 1 << 30);

    _replaceItem(item.copyWith(userHasReacted: optimisticReacted, atmavandanCount: optimisticCount));

    try {
      final res = await _ref.read(feedServiceProvider).toggleAtmavandan(
            targetType: item.itemType,
            targetId: item.itemId,
          );
      _replaceItem(item.copyWith(userHasReacted: res.reacted, atmavandanCount: res.count));
    } catch (e) {
      _replaceItem(item.copyWith(userHasReacted: prevReacted, atmavandanCount: prevCount));
      rethrow;
    }
  }

  Future<void> toggleAttending(FeedItemModel item) async {
    if (!item.isEvent) return;
    final prevAttending = item.userIsAttending;
    final prevCount = item.attendingCount;
    final optimisticAttending = !prevAttending;
    final optimisticCount = (prevCount + (optimisticAttending ? 1 : -1)).clamp(0, 1 << 30);

    _replaceItem(item.copyWith(userIsAttending: optimisticAttending, attendingCount: optimisticCount));

    try {
      final res = await _ref.read(feedServiceProvider).toggleEventAttending(item.itemId);
      _replaceItem(item.copyWith(userIsAttending: res.attending, attendingCount: res.count));
    } catch (e) {
      _replaceItem(item.copyWith(userIsAttending: prevAttending, attendingCount: prevCount));
      rethrow;
    }
  }

  void _replaceItem(FeedItemModel updated) {
    state = state.copyWith(
      items: state.items
          .map((e) => (e.itemType == updated.itemType && e.itemId == updated.itemId) ? updated : e)
          .toList(),
    );
  }
}

class FeedService {
  final SupabaseClient? _client;
  final Ref _ref;

  FeedService(this._client, this._ref);

  bool get _isDemoMode => _ref.read(isDemoModeProvider);

  Future<({List<FeedItemModel> items, bool fromCache})> fetchFeed({
    String? districtId,
    FeedFilterType filter = FeedFilterType.all,
    int limit = 15,
    int offset = 0,
  }) async {
    final offlineCache = _ref.read(offlineCacheServiceProvider);
    final isOffline = _ref.read(networkStateProvider) == NetworkState.offline;

    List<FeedItemModel> filterCache(List<FeedItemModel> cached) {
      return cached.where((item) {
        switch (filter) {
          case FeedFilterType.announcements:
            return item.isAnnouncement;
          case FeedFilterType.onlineEvents:
            return item.isEvent && (item.deliveryMode == 'online' || item.deliveryMode == 'hybrid');
          case FeedFilterType.offlineEvents:
            return item.isEvent && (item.deliveryMode == 'offline' || item.deliveryMode == 'hybrid');
          case FeedFilterType.prachar:
            return item.isPrachar;
          case FeedFilterType.all:
            return true;
        }
      }).toList();
    }

    if (isOffline || _isDemoMode || _client == null) {
      final cached = await offlineCache.getCachedFeedItems();
      return (items: offset == 0 ? filterCache(cached) : <FeedItemModel>[], fromCache: true);
    }

    try {
      final response = await _client.rpc<dynamic>('get_community_feed', params: {
        'p_district_id': districtId,
        'p_filter': filter.rpcValue,
        'p_limit': limit,
        'p_offset': offset,
      });

      final list = response as List<dynamic>;
      final items = list
          .map((e) => FeedItemModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();

      if (offset == 0 && districtId == null && filter == FeedFilterType.all) {
        await offlineCache.cacheFeedItems(items);
      }

      return (items: items, fromCache: false);
    } on PostgrestException catch (e) {
      AppLogger.error('PostgreSQL error fetching community feed', e, null, 'FeedService');
      throw DatabaseFailure(e.message, code: e.code);
    } catch (e, stack) {
      AppLogger.error('Network error fetching community feed', e, stack, 'FeedService');
      final cached = await offlineCache.getCachedFeedItems();
      if (cached.isNotEmpty && offset == 0) {
        return (items: filterCache(cached), fromCache: true);
      }
      throw const DatabaseFailure('Unable to load Community Feed. Please check your connection.');
    }
  }

  Future<({bool reacted, int count})> toggleAtmavandan({
    required String targetType,
    required String targetId,
  }) async {
    if (_client == null || _isDemoMode) {
      return (reacted: true, count: 1);
    }
    final res = await _client.rpc<dynamic>('toggle_feed_reaction', params: {
      'p_target_type': targetType,
      'p_target_id': targetId,
    });
    final map = Map<String, dynamic>.from(res as Map);
    return (
      reacted: map['reacted'] as bool? ?? false,
      count: (map['count'] as num?)?.toInt() ?? 0,
    );
  }

  Future<({bool attending, int count})> toggleEventAttending(String eventId) async {
    if (_client == null || _isDemoMode) {
      return (attending: true, count: 1);
    }
    final res = await _client.rpc<dynamic>('toggle_event_attending', params: {
      'p_event_id': eventId,
    });
    final map = Map<String, dynamic>.from(res as Map);
    return (
      attending: map['attending'] as bool? ?? false,
      count: (map['count'] as num?)?.toInt() ?? 0,
    );
  }

  Future<List<EventAttendeeModel>> fetchEventAttendees(String eventId) async {
    if (_client == null || _isDemoMode) return const [];
    final res = await _client.rpc<dynamic>('get_event_attendees', params: {
      'p_event_id': eventId,
    });
    final list = res as List<dynamic>;
    return list
        .map((e) => EventAttendeeModel.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}
