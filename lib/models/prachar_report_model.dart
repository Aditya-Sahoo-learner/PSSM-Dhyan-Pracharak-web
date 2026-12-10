// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PRACHAR ACTIVITY REPORT MODEL
// ==============================================================================
//
// What this file does:
// Represents a field meditation outreach report logged by a master or volunteer.
// Captures participant numbers, first-time meditators, literature distributed,
// location details, and administrative approval workflow status.
//
// Why it is needed:
// Translates the Supabase `prachar_reports` PostgreSQL table row into a structured
// Dart model used across report submission, list views, and the State Admin approval queue.
//
// Who can edit this:
// Safe to customize demo sample reports in `demoReports()` below.
// Do NOT rename property names without developer help.
// ==============================================================================

import 'package:intl/intl.dart';
import '../core/constants/app_constants.dart';

class PracharReportModel {
  final String id;
  final String authorId;
  final String? authorName;
  final String district;
  final String? centerId;
  final String? centerName;
  final String activityType;
  final String locationName;
  final DateTime activityDate;
  final String? leadMasterName;
  final int attendeeCount;
  final int firstTimeMeditatorCount;
  final int literatureDistributed;
  final String? summary;
  final List<String> photoUrls;
  final String status;
  final String? adminComment;
  final DateTime? approvedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const PracharReportModel({
    required this.id,
    required this.authorId,
    this.authorName,
    required this.district,
    this.centerId,
    this.centerName,
    this.activityType = 'Village Meditation (ଗ୍ରାମ୍ୟ ଧ୍ୟାନ ପ୍ରଚାର)',
    required this.locationName,
    required this.activityDate,
    this.leadMasterName,
    this.attendeeCount = 0,
    this.firstTimeMeditatorCount = 0,
    this.literatureDistributed = 0,
    this.summary,
    this.photoUrls = const [],
    this.status = AppConstants.reportDraft,
    this.adminComment,
    this.approvedAt,
    this.createdAt,
    this.updatedAt,
  });

  bool get isDraft => status == AppConstants.reportDraft;
  bool get isSubmitted => status == AppConstants.reportSubmitted;
  bool get isApproved => status == AppConstants.reportApproved;
  bool get needsCorrection => status == AppConstants.reportNeedsCorrection;
  bool get isRejected => status == AppConstants.reportRejected;
  bool get isWithin24hEditWindow =>
      isApproved &&
      approvedAt != null &&
      DateTime.now().toUtc().isBefore(approvedAt!.toUtc().add(const Duration(hours: 24)));

  /// Human-friendly formatted date string (e.g. "15 Nov 2026")
  String get formattedDate => DateFormat('dd MMM yyyy').format(activityDate);

  /// Database DATE format string (YYYY-MM-DD)
  String get dateString => DateFormat('yyyy-MM-dd').format(activityDate);

  /// Converts a Supabase database row map into a typed PracharReportModel
  factory PracharReportModel.fromMap(Map<String, dynamic> map) {
    DateTime parsedDate;
    if (map['activity_date'] != null) {
      parsedDate = DateTime.tryParse(map['activity_date'] as String) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    List<String> photos = [];
    if (map['photo_urls'] != null) {
      if (map['photo_urls'] is List) {
        photos = (map['photo_urls'] as List).map((e) => e.toString()).toList();
      }
    }

    return PracharReportModel(
      id: map['id'] as String? ?? '',
      authorId: map['author_id'] as String? ?? '',
      authorName: map['author_name'] as String?,
      district: map['district'] as String? ?? 'Khordha (Bhubaneswar)',
      centerId: map['center_id'] as String?,
      centerName: map['center_name'] as String?,
      activityType: map['activity_type'] as String? ?? 'Village Meditation',
      locationName: map['location_name'] as String? ?? 'Outreach Location',
      activityDate: parsedDate,
      leadMasterName: map['lead_master_name'] as String?,
      attendeeCount: (map['attendee_count'] as num?)?.toInt() ?? 0,
      firstTimeMeditatorCount: (map['first_time_meditator_count'] as num?)?.toInt() ?? 0,
      literatureDistributed: (map['literature_distributed'] as num?)?.toInt() ?? 0,
      summary: map['summary'] as String?,
      photoUrls: photos,
      status: map['status'] as String? ?? AppConstants.reportDraft,
      adminComment: map['admin_comment'] as String?,
      approvedAt: map['approved_at'] != null ? DateTime.tryParse(map['approved_at'] as String) : null,
      createdAt: map['created_at'] != null ? DateTime.tryParse(map['created_at'] as String) : null,
      updatedAt: map['updated_at'] != null ? DateTime.tryParse(map['updated_at'] as String) : null,
    );
  }

  /// Converts this model to a database JSON map for insert/update in Supabase
  Map<String, dynamic> toMap() {
    return {
      if (id.isNotEmpty && !id.startsWith('demo-')) 'id': id,
      'author_id': authorId,
      'district': district.trim(),
      'center_id': centerId,
      'activity_type': activityType,
      'location_name': locationName.trim(),
      'activity_date': dateString,
      'lead_master_name': leadMasterName?.trim().isEmpty == true ? null : leadMasterName?.trim(),
      'attendee_count': attendeeCount,
      'first_time_meditator_count': firstTimeMeditatorCount,
      'literature_distributed': literatureDistributed,
      'summary': summary?.trim().isEmpty == true ? null : summary?.trim(),
      'photo_urls': photoUrls,
      'status': status,
      if (adminComment != null) 'admin_comment': adminComment,
    };
  }

  PracharReportModel copyWith({
    String? id,
    String? authorId,
    String? authorName,
    String? district,
    String? centerId,
    String? centerName,
    String? activityType,
    String? locationName,
    DateTime? activityDate,
    String? leadMasterName,
    int? attendeeCount,
    int? firstTimeMeditatorCount,
    int? literatureDistributed,
    String? summary,
    List<String>? photoUrls,
    String? status,
    String? adminComment,
    DateTime? approvedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PracharReportModel(
      id: id ?? this.id,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      district: district ?? this.district,
      centerId: centerId ?? this.centerId,
      centerName: centerName ?? this.centerName,
      activityType: activityType ?? this.activityType,
      locationName: locationName ?? this.locationName,
      activityDate: activityDate ?? this.activityDate,
      leadMasterName: leadMasterName ?? this.leadMasterName,
      attendeeCount: attendeeCount ?? this.attendeeCount,
      firstTimeMeditatorCount: firstTimeMeditatorCount ?? this.firstTimeMeditatorCount,
      literatureDistributed: literatureDistributed ?? this.literatureDistributed,
      summary: summary ?? this.summary,
      photoUrls: photoUrls ?? this.photoUrls,
      status: status ?? this.status,
      adminComment: adminComment ?? this.adminComment,
      approvedAt: approvedAt ?? this.approvedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Realistic Mock Prachar Reports for Demo Mode Testing
  // ---------------------------------------------------------------------------
  static List<PracharReportModel> demoReports() {
    return [
      PracharReportModel(
        id: 'demo-report-001',
        authorId: 'demo-volunteer-001',
        authorName: 'Akash Mohanty',
        district: 'Cuttack',
        centerId: 'demo-center-002',
        centerName: 'Mahanadi Maitreya Dhyana Kendra',
        activityType: 'Village Meditation (ଗ୍ରାମ୍ୟ ଧ୍ୟାନ ପ୍ରଚାର)',
        locationName: 'Athagarh Grama Panchayat Hall',
        activityDate: DateTime.now().subtract(const Duration(days: 2)),
        leadMasterName: 'Master Akash Mohanty',
        attendeeCount: 75,
        firstTimeMeditatorCount: 42,
        literatureDistributed: 50,
        summary: 'Conducted Anapanasati meditation for 45 minutes. Villagers experienced deep silence and asked for weekly sessions.',
        status: AppConstants.reportApproved,
        adminComment: 'Well organized session. Ensure books reach school headmaster as well.',
      ),
      PracharReportModel(
        id: 'demo-report-002',
        authorId: 'demo-coordinator-001',
        authorName: 'Dr. Ramesh Jena',
        district: 'Khordha (Bhubaneswar)',
        centerId: 'demo-center-001',
        centerName: 'Maha Pyramid Dhyana Kendra',
        activityType: 'School Dhyana Camp (ବିଦ୍ୟାଳୟ ଧ୍ୟାନ)',
        locationName: 'Govt High School, Patia',
        activityDate: DateTime.now().subtract(const Duration(days: 1)),
        leadMasterName: 'Dr. Ramesh Jena',
        attendeeCount: 160,
        firstTimeMeditatorCount: 130,
        literatureDistributed: 100,
        summary: 'Taught students breathing awareness meditation. Teachers also participated enthusiastically.',
        status: AppConstants.reportSubmitted, // Awaiting State Admin review
        adminComment: null,
      ),
      PracharReportModel(
        id: 'demo-report-003',
        authorId: 'demo-volunteer-001',
        authorName: 'Akash Mohanty',
        district: 'Cuttack',
        centerId: null,
        activityType: 'Door-to-Door Prachar (ଗୃହେ ଗୃହେ ଧ୍ୟାନ)',
        locationName: 'Salipur Ward 4',
        activityDate: DateTime.now().subtract(const Duration(days: 4)),
        leadMasterName: 'Akash Mohanty',
        attendeeCount: 28,
        firstTimeMeditatorCount: 18,
        literatureDistributed: 30,
        summary: 'Visited 12 households and introduced vegetarian lifestyle and pyramid caps.',
        status: AppConstants.reportNeedsCorrection,
        adminComment: 'Please attach the specific village ward details or lead coordinator name.',
      ),
      PracharReportModel(
        id: 'demo-report-004',
        authorId: 'demo-volunteer-001',
        authorName: 'Akash Mohanty',
        district: 'Cuttack',
        centerId: null,
        activityType: 'Vegetarian Awareness Rally (ଶାକାହାର ରାଲି)',
        locationName: 'Badambadi Square to Link Road',
        activityDate: DateTime.now(),
        leadMasterName: 'Master Akash Mohanty',
        attendeeCount: 45,
        firstTimeMeditatorCount: 10,
        literatureDistributed: 80,
        summary: 'Walked with vegetarian posters and distributed Dhyana Jagat leaflets.',
        status: AppConstants.reportDraft, // Draft mode
        adminComment: null,
      ),
    ];
  }
}

