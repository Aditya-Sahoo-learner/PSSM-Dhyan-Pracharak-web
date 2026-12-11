import 'package:intl/intl.dart';

enum FeedFilterType {
  all('all'),
  announcements('announcements'),
  onlineEvents('online_events'),
  offlineEvents('offline_events'),
  prachar('prachar');

  final String rpcValue;
  const FeedFilterType(this.rpcValue);
}

class EventAttendeeModel {
  final String userId;
  final String fullName;
  final String? role;
  final String? assignedDistrict;

  const EventAttendeeModel({
    required this.userId,
    required this.fullName,
    this.role,
    this.assignedDistrict,
  });

  factory EventAttendeeModel.fromMap(Map<String, dynamic> map) {
    return EventAttendeeModel(
      userId: map['user_id'] as String? ?? '',
      fullName: map['full_name'] as String? ?? 'Member',
      role: map['role'] as String?,
      assignedDistrict: map['assigned_district'] as String?,
    );
  }
}

class FeedItemModel {
  final String itemType; // 'announcement', 'event', 'prachar_report'
  final String itemId;
  final String title;
  final String body;
  final String category;
  final String visibility;
  final String district;
  final String? districtId;
  final String? centerId;
  final String? centerName;
  final String authorDisplay;
  final String? deliveryMode; // 'offline', 'online', 'hybrid'
  final String? meetingUrl;
  final String? meetingPlatform;
  final String? eventLanguage;
  final DateTime? eventDate;
  final String? startTime;
  final String? endTime;
  final String? venue;
  final int? expectedAttendees;
  final int? actualAttendees;
  final int? attendeeCount;
  final int? firstTimeMeditatorCount;
  final List<String> photoUrls;
  final String? actionUrl;
  final String? actionLabel;
  final bool isPinned;
  final String status;
  final int atmavandanCount;
  final bool userHasReacted;
  final int attendingCount;
  final bool userIsAttending;
  final DateTime sortTs;

  const FeedItemModel({
    required this.itemType,
    required this.itemId,
    required this.title,
    required this.body,
    required this.category,
    required this.visibility,
    required this.district,
    this.districtId,
    this.centerId,
    this.centerName,
    required this.authorDisplay,
    this.deliveryMode,
    this.meetingUrl,
    this.meetingPlatform,
    this.eventLanguage,
    this.eventDate,
    this.startTime,
    this.endTime,
    this.venue,
    this.expectedAttendees,
    this.actualAttendees,
    this.attendeeCount,
    this.firstTimeMeditatorCount,
    this.photoUrls = const [],
    this.actionUrl,
    this.actionLabel,
    this.isPinned = false,
    required this.status,
    this.atmavandanCount = 0,
    this.userHasReacted = false,
    this.attendingCount = 0,
    this.userIsAttending = false,
    required this.sortTs,
  });

  bool get isAnnouncement => itemType == 'announcement';
  bool get isEvent => itemType == 'event';
  bool get isPrachar => itemType == 'prachar_report';
  bool get hasOnlineJoin =>
      isEvent &&
      (deliveryMode == 'online' || deliveryMode == 'hybrid') &&
      meetingUrl != null &&
      meetingUrl!.trim().isNotEmpty &&
      (status == 'scheduled' || status == 'ongoing');

  String get formattedDate =>
      eventDate != null ? DateFormat('dd MMM yyyy').format(eventDate!) : DateFormat('dd MMM yyyy').format(sortTs);

  factory FeedItemModel.fromMap(Map<String, dynamic> map) {
    final photosRaw = map['photo_urls'];
    final photos = photosRaw is List
        ? photosRaw.map((e) => e.toString()).where((s) => s.trim().isNotEmpty).toList()
        : <String>[];

    return FeedItemModel(
      itemType: map['item_type'] as String? ?? 'announcement',
      itemId: map['item_id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      category: map['category'] as String? ?? 'general',
      visibility: map['visibility'] as String? ?? 'public',
      district: map['district'] as String? ?? 'All Odisha',
      districtId: map['district_id'] as String?,
      centerId: map['center_id'] as String?,
      centerName: map['center_name'] as String?,
      authorDisplay: map['author_display'] as String? ?? 'PSSM Odisha',
      deliveryMode: map['delivery_mode'] as String?,
      meetingUrl: map['meeting_url'] as String?,
      meetingPlatform: map['meeting_platform'] as String?,
      eventLanguage: map['event_language'] as String?,
      eventDate: map['event_date'] != null ? DateTime.tryParse(map['event_date'].toString()) : null,
      startTime: map['start_time'] as String?,
      endTime: map['end_time'] as String?,
      venue: map['venue'] as String?,
      expectedAttendees: (map['expected_attendees'] as num?)?.toInt(),
      actualAttendees: (map['actual_attendees'] as num?)?.toInt(),
      attendeeCount: (map['attendee_count'] as num?)?.toInt(),
      firstTimeMeditatorCount: (map['first_time_meditator_count'] as num?)?.toInt(),
      photoUrls: photos,
      actionUrl: map['action_url'] as String?,
      actionLabel: map['action_label'] as String?,
      isPinned: map['is_pinned'] as bool? ?? false,
      status: map['status'] as String? ?? 'active',
      atmavandanCount: (map['atmavandan_count'] as num?)?.toInt() ?? 0,
      userHasReacted: map['user_has_reacted'] as bool? ?? false,
      attendingCount: (map['attending_count'] as num?)?.toInt() ?? 0,
      userIsAttending: map['user_is_attending'] as bool? ?? false,
      sortTs: map['sort_ts'] != null
          ? (DateTime.tryParse(map['sort_ts'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toCacheMap() => {
        'item_type': itemType,
        'item_id': itemId,
        'title': title,
        'body': body,
        'category': category,
        'visibility': visibility,
        'district': district,
        'district_id': districtId,
        'center_id': centerId,
        'center_name': centerName,
        'author_display': authorDisplay,
        'delivery_mode': deliveryMode,
        'meeting_url': meetingUrl,
        'meeting_platform': meetingPlatform,
        'event_language': eventLanguage,
        'event_date': eventDate?.toIso8601String(),
        'start_time': startTime,
        'end_time': endTime,
        'venue': venue,
        'expected_attendees': expectedAttendees,
        'actual_attendees': actualAttendees,
        'attendee_count': attendeeCount,
        'first_time_meditator_count': firstTimeMeditatorCount,
        'photo_urls': photoUrls,
        'action_url': actionUrl,
        'action_label': actionLabel,
        'is_pinned': isPinned,
        'status': status,
        'atmavandan_count': atmavandanCount,
        'user_has_reacted': userHasReacted,
        'attending_count': attendingCount,
        'user_is_attending': userIsAttending,
        'sort_ts': sortTs.toIso8601String(),
      };

  FeedItemModel copyWith({
    int? atmavandanCount,
    bool? userHasReacted,
    int? attendingCount,
    bool? userIsAttending,
  }) {
    return FeedItemModel(
      itemType: itemType,
      itemId: itemId,
      title: title,
      body: body,
      category: category,
      visibility: visibility,
      district: district,
      districtId: districtId,
      centerId: centerId,
      centerName: centerName,
      authorDisplay: authorDisplay,
      deliveryMode: deliveryMode,
      meetingUrl: meetingUrl,
      meetingPlatform: meetingPlatform,
      eventLanguage: eventLanguage,
      eventDate: eventDate,
      startTime: startTime,
      endTime: endTime,
      venue: venue,
      expectedAttendees: expectedAttendees,
      actualAttendees: actualAttendees,
      attendeeCount: attendeeCount,
      firstTimeMeditatorCount: firstTimeMeditatorCount,
      photoUrls: photoUrls,
      actionUrl: actionUrl,
      actionLabel: actionLabel,
      isPinned: isPinned,
      status: status,
      atmavandanCount: atmavandanCount ?? this.atmavandanCount,
      userHasReacted: userHasReacted ?? this.userHasReacted,
      attendingCount: attendingCount ?? this.attendingCount,
      userIsAttending: userIsAttending ?? this.userIsAttending,
      sortTs: sortTs,
    );
  }
}
