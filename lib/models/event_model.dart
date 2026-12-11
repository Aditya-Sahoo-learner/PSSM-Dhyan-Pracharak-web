// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - EVENT & RETREAT DOMAIN MODEL
// ==============================================================================
//
// What this file does:
// Represents a scheduled PSSM event (Full Moon Meditation Camp, Master Training,
// State Level Mahotsav, or District Retreat).
//
// Why it is needed:
// Translates the Supabase `events` table row into a structured Dart object used
// across the Events calendar list, event scheduling forms, and coordinator dashboard.
//
// Who can edit this:
// Safe to customize demo sample events in `demoEvents()` below.
// Do NOT rename property names without developer help.
// ==============================================================================

import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';

class EventModel {
  final String id;
  final String title;
  final String district;
  final String? centerId;
  final String? centerName;
  final String venue;
  final DateTime eventDate;
  final String? startTime;
  final String? endTime;
  final String eventType;
  final String? organizerId;
  final String? organizerName;
  final int expectedAttendees;
  final int? actualAttendees;
  final String status;
  final String? description;
  final String deliveryMode; // 'offline', 'online', 'hybrid'
  final String? meetingUrl;
  final String? meetingPlatform; // 'zoom', 'google_meet', 'youtube', 'other'
  final String eventLanguage; // 'odia', 'hindi', 'english', 'multilingual'
  final String? registrationUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const EventModel({
    required this.id,
    required this.title,
    required this.district,
    this.centerId,
    this.centerName,
    required this.venue,
    required this.eventDate,
    this.startTime,
    this.endTime,
    this.eventType = 'Full Moon Meditation (ପୂର୍ଣ୍ଣିମା ଧ୍ୟାନ)',
    this.organizerId,
    this.organizerName,
    this.expectedAttendees = 0,
    this.actualAttendees,
    this.status = AppConstants.eventScheduled,
    this.description,
    this.deliveryMode = 'offline',
    this.meetingUrl,
    this.meetingPlatform,
    this.eventLanguage = 'odia',
    this.registrationUrl,
    this.createdAt,
    this.updatedAt,
  });

  bool get isScheduled => status == AppConstants.eventScheduled;
  bool get isOngoing => status == AppConstants.eventOngoing;
  bool get isCompleted => status == AppConstants.eventCompleted;
  bool get isCancelled => status == AppConstants.eventCancelled;
  bool get isOnline => deliveryMode == 'online';
  bool get isHybrid => deliveryMode == 'hybrid';
  bool get hasMeetingLink =>
      (deliveryMode == 'online' || deliveryMode == 'hybrid') &&
      meetingUrl != null &&
      meetingUrl!.trim().isNotEmpty;
  bool get hasRegistrationLink =>
      registrationUrl != null && registrationUrl!.trim().isNotEmpty;

  /// True if the event date is today or in the future
  bool get isUpcoming {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final eventDay = DateTime(eventDate.year, eventDate.month, eventDate.day);
    return !eventDay.isBefore(today);
  }

  /// Formatted date string (e.g. "15 Nov 2026")
  String get formattedDate => DateFormat('dd MMM yyyy').format(eventDate);

  /// Database DATE string (YYYY-MM-DD)
  String get dateString => DateFormat('yyyy-MM-dd').format(eventDate);

  /// Converts a Supabase database row map into a typed EventModel
  factory EventModel.fromMap(Map<String, dynamic> map) {
    DateTime parsedDate;
    if (map['event_date'] != null) {
      parsedDate = DateTime.tryParse(map['event_date'] as String) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    return EventModel(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? 'Untitled Event',
      district: map['district'] as String? ?? 'Khordha (Bhubaneswar)',
      centerId: map['center_id'] as String?,
      centerName: map['center_name'] as String?,
      venue: map['venue'] as String? ?? 'Venue to be announced',
      eventDate: parsedDate,
      startTime: map['start_time'] as String?,
      endTime: map['end_time'] as String?,
      eventType: map['event_type'] as String? ?? 'Full Moon Meditation',
      organizerId: map['organizer_id'] as String?,
      organizerName: map['organizer_name'] as String?,
      expectedAttendees: (map['expected_attendees'] as num?)?.toInt() ?? 0,
      actualAttendees: (map['actual_attendees'] as num?)?.toInt(),
      status: map['status'] as String? ?? AppConstants.eventScheduled,
      description: map['description'] as String?,
      deliveryMode: map['delivery_mode'] as String? ?? 'offline',
      meetingUrl: map['meeting_url'] as String?,
      meetingPlatform: map['meeting_platform'] as String?,
      eventLanguage: map['event_language'] as String? ?? 'odia',
      registrationUrl: map['registration_url'] as String?,
      createdAt: map['created_at'] != null ? DateTime.tryParse(map['created_at'] as String) : null,
      updatedAt: map['updated_at'] != null ? DateTime.tryParse(map['updated_at'] as String) : null,
    );
  }

  /// Converts this model to a database JSON map for insert/update in Supabase
  Map<String, dynamic> toMap() {
    return {
      if (id.isNotEmpty && !id.startsWith('demo-')) 'id': id,
      'title': title.trim(),
      'district': district.trim(),
      'center_id': centerId,
      'venue': venue.trim(),
      'event_date': dateString,
      'start_time': startTime,
      'end_time': endTime,
      'event_type': eventType,
      'organizer_id': organizerId,
      'expected_attendees': expectedAttendees,
      if (actualAttendees != null) 'actual_attendees': actualAttendees,
      'status': status,
      'description': description?.trim().isEmpty == true ? null : description?.trim(),
      'delivery_mode': deliveryMode,
      'meeting_url': (deliveryMode == 'offline' || meetingUrl?.trim().isEmpty == true)
          ? null
          : meetingUrl?.trim(),
      'meeting_platform': (deliveryMode == 'offline') ? null : meetingPlatform,
      'event_language': eventLanguage,
      'registration_url':
          registrationUrl?.trim().isEmpty == true ? null : registrationUrl?.trim(),
    };
  }

  EventModel copyWith({
    String? id,
    String? title,
    String? district,
    String? centerId,
    String? centerName,
    String? venue,
    DateTime? eventDate,
    String? startTime,
    String? endTime,
    String? eventType,
    String? organizerId,
    String? organizerName,
    int? expectedAttendees,
    int? actualAttendees,
    String? status,
    String? description,
    String? deliveryMode,
    String? meetingUrl,
    String? meetingPlatform,
    String? eventLanguage,
    String? registrationUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return EventModel(
      id: id ?? this.id,
      title: title ?? this.title,
      district: district ?? this.district,
      centerId: centerId ?? this.centerId,
      centerName: centerName ?? this.centerName,
      venue: venue ?? this.venue,
      eventDate: eventDate ?? this.eventDate,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      eventType: eventType ?? this.eventType,
      organizerId: organizerId ?? this.organizerId,
      organizerName: organizerName ?? this.organizerName,
      expectedAttendees: expectedAttendees ?? this.expectedAttendees,
      actualAttendees: actualAttendees ?? this.actualAttendees,
      status: status ?? this.status,
      description: description ?? this.description,
      deliveryMode: deliveryMode ?? this.deliveryMode,
      meetingUrl: meetingUrl ?? this.meetingUrl,
      meetingPlatform: meetingPlatform ?? this.meetingPlatform,
      eventLanguage: eventLanguage ?? this.eventLanguage,
      registrationUrl: registrationUrl ?? this.registrationUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Realistic Mock Events for Demo Mode Testing
  // ---------------------------------------------------------------------------
  static List<EventModel> demoEvents() {
    final now = DateTime.now();
    return [
      EventModel(
        id: 'demo-event-001',
        title: 'Odisha Full Moon Purnima Dhyana Mahotsav',
        district: 'Khordha (Bhubaneswar)',
        centerId: 'demo-center-001',
        centerName: 'Maha Pyramid Dhyana Kendra',
        venue: 'Patia Pyramid Grounds, Bhubaneswar',
        eventDate: now.add(const Duration(days: 8)),
        startTime: '05:30 PM',
        endTime: '09:00 PM',
        eventType: 'Full Moon Meditation (ପୂର୍ଣ୍ଣିମା ଧ୍ୟାନ)',
        organizerId: 'demo-admin-001',
        organizerName: 'PSSM State Administration',
        expectedAttendees: 500,
        status: AppConstants.eventScheduled,
        description: 'Grand full moon meditation session under the open sky and pyramid caps. Free vegetarian prasadam provided.',
      ),
      EventModel(
        id: 'demo-event-002',
        title: 'Cuttack Youth Dhyana & Ahimsa Workshop',
        district: 'Cuttack',
        centerId: 'demo-center-002',
        centerName: 'Mahanadi Maitreya Dhyana Kendra',
        venue: 'Mahanadi Ring Road Kendra Hall',
        eventDate: now.add(const Duration(days: 14)),
        startTime: '09:00 AM',
        endTime: '01:00 PM',
        eventType: 'Youth Camp (ଯୁବ ଶିବିର)',
        organizerId: 'demo-coordinator-002',
        organizerName: 'Pradipta Kumar Das',
        expectedAttendees: 120,
        status: AppConstants.eventScheduled,
        description: 'Mindfulness and breath meditation training for college students and youth volunteers.',
      ),
      EventModel(
        id: 'demo-event-003',
        title: 'Puri District Master Training Retreat',
        district: 'Puri',
        centerId: 'demo-center-003',
        centerName: 'Jagannath Dhyana Dham',
        venue: 'VIP Road Meditation Ashram, Puri',
        eventDate: now.subtract(const Duration(days: 10)),
        startTime: '06:00 AM',
        endTime: '06:00 PM',
        eventType: 'Master Training (ମାଷ୍ଟର୍ସ ପ୍ରଶିକ୍ଷଣ)',
        organizerId: 'demo-coordinator-001',
        organizerName: 'Dr. Ramesh Jena',
        expectedAttendees: 60,
        actualAttendees: 68,
        status: AppConstants.eventCompleted,
        description: 'Intensive 1-day Sadhana and leadership orientation for senior pyramid masters.',
      ),
    ];
  }
}

