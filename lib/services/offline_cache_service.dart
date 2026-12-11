import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/app_logger.dart';
import '../models/center_model.dart';
import '../models/event_model.dart';
import '../models/feed_item_model.dart';
import '../models/prachar_report_model.dart';
import 'prachar_service.dart';
import 'storage_service.dart';

const _cachedCentersKey = 'pssm_cached_centers_v1';
const _cachedEventsKey = 'pssm_cached_events_v1';
const _cachedFeedKey = 'pssm_cached_feed_v1';
const _queuedPracharKey = 'pssm_queued_prachar_v1';

class QueuedPhotoPayload {
  final String base64Bytes;
  final String extension;

  const QueuedPhotoPayload({
    required this.base64Bytes,
    required this.extension,
  });

  Map<String, dynamic> toJson() => {
        'base64Bytes': base64Bytes,
        'extension': extension,
      };

  factory QueuedPhotoPayload.fromJson(Map<String, dynamic> json) => QueuedPhotoPayload(
        base64Bytes: json['base64Bytes'] as String? ?? '',
        extension: json['extension'] as String? ?? 'jpg',
      );
}

class QueuedPracharReport {
  final String localId;
  final Map<String, dynamic> reportMap;
  final String targetStatus;
  final List<QueuedPhotoPayload> photos;
  final DateTime queuedAt;

  const QueuedPracharReport({
    required this.localId,
    required this.reportMap,
    required this.targetStatus,
    required this.photos,
    required this.queuedAt,
  });

  Map<String, dynamic> toJson() => {
        'localId': localId,
        'reportMap': reportMap,
        'targetStatus': targetStatus,
        'photos': photos.map((p) => p.toJson()).toList(),
        'queuedAt': queuedAt.toIso8601String(),
      };

  factory QueuedPracharReport.fromJson(Map<String, dynamic> json) => QueuedPracharReport(
        localId: json['localId'] as String? ?? '',
        reportMap: Map<String, dynamic>.from(json['reportMap'] as Map? ?? {}),
        targetStatus: json['targetStatus'] as String? ?? AppConstants.reportDraft,
        photos: (json['photos'] as List? ?? [])
            .map((e) => QueuedPhotoPayload.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        queuedAt: DateTime.tryParse(json['queuedAt'] as String? ?? '') ?? DateTime.now(),
      );
}

final offlineCacheServiceProvider = Provider<OfflineCacheService>((ref) {
  return OfflineCacheService();
});

final offlinePracharQueueProvider =
    StateNotifierProvider<OfflinePracharQueueNotifier, List<QueuedPracharReport>>((ref) {
  return OfflinePracharQueueNotifier(ref);
});

class OfflineCacheService {
  Future<void> cacheCenters(List<CenterModel> centers) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(centers.map((c) => _centerToCacheMap(c)).toList());
      await prefs.setString(_cachedCentersKey, encoded);
    } catch (e) {
      AppLogger.error('Failed to cache centers locally', e, null, 'OfflineCacheService');
    }
  }

  Future<List<CenterModel>> getCachedCenters() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachedCentersKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => CenterModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      AppLogger.error('Failed to read cached centers', e, null, 'OfflineCacheService');
      return const [];
    }
  }

  Future<void> cacheEvents(List<EventModel> events) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(events.map((ev) => _eventToCacheMap(ev)).toList());
      await prefs.setString(_cachedEventsKey, encoded);
    } catch (e) {
      AppLogger.error('Failed to cache events locally', e, null, 'OfflineCacheService');
    }
  }

  Future<List<EventModel>> getCachedEvents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachedEventsKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => EventModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      AppLogger.error('Failed to read cached events', e, null, 'OfflineCacheService');
      return const [];
    }
  }

  Future<void> cacheFeedItems(List<FeedItemModel> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final trimmed = items.take(20).map((e) => e.toCacheMap()).toList();
      await prefs.setString(_cachedFeedKey, jsonEncode(trimmed));
    } catch (e) {
      AppLogger.error('Failed to cache feed items locally', e, null, 'OfflineCacheService');
    }
  }

  Future<List<FeedItemModel>> getCachedFeedItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachedFeedKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => FeedItemModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      AppLogger.error('Failed to read cached feed items', e, null, 'OfflineCacheService');
      return const [];
    }
  }

  Map<String, dynamic> _centerToCacheMap(CenterModel c) {
    final map = c.toMap();
    map['id'] = c.id;
    map['incharge_name'] = c.inchargeName;
    map['created_at'] = c.createdAt?.toIso8601String();
    map['updated_at'] = c.updatedAt?.toIso8601String();
    return map;
  }

  Map<String, dynamic> _eventToCacheMap(EventModel e) {
    final map = e.toMap();
    map['id'] = e.id;
    map['organizer_name'] = e.organizerName;
    map['created_at'] = e.createdAt?.toIso8601String();
    map['updated_at'] = e.updatedAt?.toIso8601String();
    return map;
  }
}

class OfflinePracharQueueNotifier extends StateNotifier<List<QueuedPracharReport>> {
  final Ref _ref;
  bool _isSyncing = false;

  OfflinePracharQueueNotifier(this._ref) : super(const []) {
    _loadQueue();
  }

  Future<void> _loadQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_queuedPracharKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as List<dynamic>;
      state = decoded
          .map((e) => QueuedPracharReport.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      AppLogger.error('Failed to load offline prachar queue', e, null, 'OfflinePracharQueue');
    }
  }

  Future<void> _persistQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _queuedPracharKey,
        jsonEncode(state.map((e) => e.toJson()).toList()),
      );
    } catch (e) {
      AppLogger.error('Failed to persist offline prachar queue', e, null, 'OfflinePracharQueue');
    }
  }

  Future<void> enqueueReport({
    required PracharReportModel report,
    required String targetStatus,
    required List<({Uint8List bytes, String extension})> localPhotos,
  }) async {
    final item = QueuedPracharReport(
      localId: 'offline-${DateTime.now().millisecondsSinceEpoch}',
      reportMap: report.toMap(),
      targetStatus: targetStatus,
      photos: localPhotos
          .map(
            (p) => QueuedPhotoPayload(
              base64Bytes: base64Encode(p.bytes),
              extension: p.extension,
            ),
          )
          .toList(),
      queuedAt: DateTime.now(),
    );
    state = [...state, item];
    await _persistQueue();
  }

  Future<int> syncQueuedReports() async {
    if (_isSyncing || state.isEmpty) return 0;
    _isSyncing = true;
    int syncedCount = 0;

    try {
      final pracharService = _ref.read(pracharServiceProvider);
      final storageService = _ref.read(storageServiceProvider);
      final remaining = <QueuedPracharReport>[];

      for (final item in state) {
        try {
          final baseReport = PracharReportModel.fromMap(item.reportMap).copyWith(
            status: item.photos.isNotEmpty ? AppConstants.reportDraft : item.targetStatus,
          );
          var saved = await pracharService.createReport(baseReport);

          if (item.photos.isNotEmpty) {
            final uploadedPaths = <String>[...saved.photoUrls];
            for (int i = 0; i < item.photos.length; i++) {
              final photo = item.photos[i];
              final bytes = base64Decode(photo.base64Bytes);
              final path = await storageService.uploadPracharPhoto(
                reportId: saved.id,
                slotIndex: i + 1,
                imageBytes: bytes,
                extension: photo.extension,
              );
              uploadedPaths.add(path);
            }
            saved = await pracharService.updateReport(
              saved.copyWith(
                photoUrls: uploadedPaths,
                status: item.targetStatus,
              ),
            );
          }

          syncedCount++;
        } catch (e) {
          AppLogger.error('Failed syncing queued report ${item.localId}', e, null, 'OfflinePracharQueue');
          remaining.add(item);
        }
      }

      state = remaining;
      await _persistQueue();
      if (syncedCount > 0) {
        _ref.invalidate(pracharListProvider);
      }
      return syncedCount;
    } finally {
      _isSyncing = false;
    }
  }
}
