// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - PUBLIC INTEREST APPLICATION MODEL
// ==============================================================================
//
// What this file does:
// Represents an expression of interest submitted by an external visitor,
// meditator, or volunteer applicant through the public "Join PSSM Odisha" page.
//
// Why it is needed:
// Keeps public registration data strictly segregated from internal coordinator
// and admin operational tables. Applications must be reviewed and explicitly
// converted by a State Admin before an applicant can ever sign into the portal.
//
// Who can edit this:
// Safe to customize display labels and Odia annotations.
// Do NOT rename database column keys in `fromMap`/`toMap` without developer help.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/constants/app_colors.dart';

class PublicInterestApplicationModel {
  final String id;
  final String fullName;
  final String phone;
  final String? email;
  final String district;
  final String? cityOrVillage;
  final String interestType;
  final String preferredLanguage;
  final String? message;
  final bool consentGiven;
  final String status;
  final String? assignedTo;
  final String? assignedToName;
  final String? reviewedBy;
  final String? reviewedByName;
  final String? reviewNote;
  final DateTime createdAt;
  final DateTime updatedAt;

  const PublicInterestApplicationModel({
    required this.id,
    required this.fullName,
    required this.phone,
    this.email,
    required this.district,
    this.cityOrVillage,
    this.interestType = 'meditation_learner',
    this.preferredLanguage = 'odia',
    this.message,
    this.consentGiven = true,
    this.status = 'new',
    this.assignedTo,
    this.assignedToName,
    this.reviewedBy,
    this.reviewedByName,
    this.reviewNote,
    required this.createdAt,
    required this.updatedAt,
  });

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Allowed Statuses & Interest Types
  // ---------------------------------------------------------------------------
  static const String statusNew = 'new';
  static const String statusUnderReview = 'under_review';
  static const String statusApproved = 'approved';
  static const String statusDeclined = 'declined';
  static const String statusArchived = 'archived';

  static const List<String> allStatuses = [
    statusNew,
    statusUnderReview,
    statusApproved,
    statusDeclined,
    statusArchived,
  ];

  static const String interestMeditationLearner = 'meditation_learner';
  static const String interestEventUpdates = 'event_updates';
  static const String interestVolunteerSeva = 'volunteer_seva';
  static const String interestMasterEnquiry = 'master_enquiry';

  static const List<String> allInterestTypes = [
    interestMeditationLearner,
    interestEventUpdates,
    interestVolunteerSeva,
    interestMasterEnquiry,
  ];

  static const String langOdia = 'odia';
  static const String langHindi = 'hindi';
  static const String langEnglish = 'english';

  static const List<String> allLanguages = [
    langOdia,
    langHindi,
    langEnglish,
  ];

  // Helper properties
  bool get isNew => status == statusNew;
  bool get isUnderReview => status == statusUnderReview;
  bool get isApproved => status == statusApproved;
  bool get isDeclined => status == statusDeclined;
  bool get isArchived => status == statusArchived;

  String get formattedDate => DateFormat('dd MMM yyyy, hh:mm a').format(createdAt);

  String get interestTypeLabel {
    switch (interestType) {
      case interestMeditationLearner:
        return 'Meditation Learner (ଧ୍ୟାନ ଶିକ୍ଷାର୍ଥୀ)';
      case interestEventUpdates:
        return 'Event Updates (କାର୍ଯ୍ୟକ୍ରମ ସୂଚନା)';
      case interestVolunteerSeva:
        return 'Volunteer / Seva (ସ୍ୱେଚ୍ଛାସେବକ / ସେବା)';
      case interestMasterEnquiry:
        return 'Meditation Master Enquiry (ମାଷ୍ଟର ଅନୁସନ୍ଧାନ)';
      default:
        return interestType;
    }
  }

  String get preferredLanguageLabel {
    switch (preferredLanguage) {
      case langOdia:
        return 'Odia (ଓଡ଼ିଆ)';
      case langHindi:
        return 'Hindi (हिन्दी)';
      case langEnglish:
        return 'English';
      default:
        return preferredLanguage;
    }
  }

  String get statusLabel {
    switch (status) {
      case statusNew:
        return 'New (ନୂତନ)';
      case statusUnderReview:
        return 'Under Review (ବିଚାରାଧୀନ)';
      case statusApproved:
        return 'Approved (ଅନୁମୋଦିତ)';
      case statusDeclined:
        return 'Declined (ଅଗ୍ରାହ୍ୟ)';
      case statusArchived:
        return 'Archived (ଅଭିଲେଖିତ)';
      default:
        return status;
    }
  }

  Color get statusColor {
    switch (status) {
      case statusNew:
        return AppColors.saffronPrimary;
      case statusUnderReview:
        return AppColors.alertWarning;
      case statusApproved:
        return AppColors.meditationGreen;
      case statusDeclined:
        return AppColors.alertError;
      case statusArchived:
        return AppColors.textTertiary;
      default:
        return AppColors.textSecondary;
    }
  }

  /// Converts a PostgreSQL database map into a typed model:
  factory PublicInterestApplicationModel.fromMap(
    Map<String, dynamic> map, {
    String? assignedToName,
    String? reviewedByName,
  }) {
    return PublicInterestApplicationModel(
      id: map['id'] as String? ?? '',
      fullName: map['full_name'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      email: map['email'] as String?,
      district: map['district'] as String? ?? 'Khordha (Bhubaneswar)',
      cityOrVillage: map['city_or_village'] as String?,
      interestType: map['interest_type'] as String? ?? interestMeditationLearner,
      preferredLanguage: map['preferred_language'] as String? ?? langOdia,
      message: map['message'] as String?,
      consentGiven: map['consent_given'] as bool? ?? true,
      status: map['status'] as String? ?? statusNew,
      assignedTo: map['assigned_to'] as String?,
      assignedToName: assignedToName ?? map['assigned_to_name'] as String?,
      reviewedBy: map['reviewed_by'] as String?,
      reviewedByName: reviewedByName ?? map['reviewed_by_name'] as String?,
      reviewNote: map['review_note'] as String?,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  /// Converts model back to map for database insert or update:
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'full_name': fullName,
      'phone': phone,
      'email': email,
      'district': district,
      'city_or_village': cityOrVillage,
      'interest_type': interestType,
      'preferred_language': preferredLanguage,
      'message': message,
      'consent_given': consentGiven,
      'status': status,
      'assigned_to': assignedTo,
      'reviewed_by': reviewedBy,
      'review_note': reviewNote,
    };
  }

  PublicInterestApplicationModel copyWith({
    String? id,
    String? fullName,
    String? phone,
    String? email,
    String? district,
    String? cityOrVillage,
    String? interestType,
    String? preferredLanguage,
    String? message,
    bool? consentGiven,
    String? status,
    String? assignedTo,
    String? assignedToName,
    String? reviewedBy,
    String? reviewedByName,
    String? reviewNote,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PublicInterestApplicationModel(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      district: district ?? this.district,
      cityOrVillage: cityOrVillage ?? this.cityOrVillage,
      interestType: interestType ?? this.interestType,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      message: message ?? this.message,
      consentGiven: consentGiven ?? this.consentGiven,
      status: status ?? this.status,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedToName: assignedToName ?? this.assignedToName,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedByName: reviewedByName ?? this.reviewedByName,
      reviewNote: reviewNote ?? this.reviewNote,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Realistic Demo Applications for Preview Mode
  // ---------------------------------------------------------------------------
  static List<PublicInterestApplicationModel> demoApplications() {
    final now = DateTime.now();
    return [
      PublicInterestApplicationModel(
        id: 'app-demo-001',
        fullName: 'Manas Ranjan Barik',
        phone: '+91 94371 11222',
        email: 'manas.barik@example.com',
        district: 'Khordha (Bhubaneswar)',
        cityOrVillage: 'Patia, Bhubaneswar',
        interestType: interestVolunteerSeva,
        preferredLanguage: langOdia,
        message: 'I have been practicing anapanasati meditation for 2 years and would like to conduct dhyana prachar in local schools.',
        consentGiven: true,
        status: statusNew,
        createdAt: now.subtract(const Duration(hours: 3)),
        updatedAt: now.subtract(const Duration(hours: 3)),
      ),
      PublicInterestApplicationModel(
        id: 'app-demo-002',
        fullName: 'Sujata Priyadarshini',
        phone: '+91 98610 33445',
        email: 'sujata.p@example.com',
        district: 'Cuttack',
        cityOrVillage: 'Choudwar',
        interestType: interestMeditationLearner,
        preferredLanguage: langOdia,
        message: 'Looking for a regular meditation center near Choudwar to learn pyramid dhyana.',
        consentGiven: true,
        status: statusUnderReview,
        assignedToName: 'Dr. Ramesh Jena',
        reviewNote: 'Referred to Choudwar Dhyana Kendra weekly session.',
        createdAt: now.subtract(const Duration(days: 1, hours: 2)),
        updatedAt: now.subtract(const Duration(hours: 5)),
      ),
      PublicInterestApplicationModel(
        id: 'app-demo-003',
        fullName: 'Bikash Chandra Sahoo',
        phone: '+91 70081 55667',
        email: 'bikash.sahoo@example.com',
        district: 'Puri',
        cityOrVillage: 'Konark',
        interestType: interestMasterEnquiry,
        preferredLanguage: langOdia,
        message: 'Desire to invite a senior meditation master for a 3-day spiritual retreat in Konark village.',
        consentGiven: true,
        status: statusApproved,
        assignedToName: 'PSSM State Administrator',
        reviewNote: 'Approved for Konark special retreat. Connected with Puri district team.',
        createdAt: now.subtract(const Duration(days: 3)),
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
      PublicInterestApplicationModel(
        id: 'app-demo-004',
        fullName: 'Amit Kumar Roy',
        phone: '+91 94390 77889',
        email: 'amit.roy@example.com',
        district: 'Sundargarh',
        cityOrVillage: 'Rourkela Steel Township',
        interestType: interestEventUpdates,
        preferredLanguage: langHindi,
        message: 'Please send updates about upcoming full moon meditation workshops in Rourkela.',
        consentGiven: true,
        status: statusNew,
        createdAt: now.subtract(const Duration(days: 4)),
        updatedAt: now.subtract(const Duration(days: 4)),
      ),
    ];
  }
}

