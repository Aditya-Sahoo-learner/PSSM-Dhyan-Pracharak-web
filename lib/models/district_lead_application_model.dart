// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - DISTRICT LEAD APPLICATION MODEL
// ==============================================================================
//
// What this file does:
// Represents an application submitted by a coordinator candidate applying for
// the District Lead role in an Odisha district.
//
// Why it is needed:
// Enforces mandatory State Admin review. District Leads never gain access
// automatically upon signup; their credentials remain pending until verified
// and approved by a State Administrator.
// ==============================================================================

import 'app_user.dart';

class DistrictLeadApplicationModel {
  final String id;
  final String userId;
  final String fullName;
  final String email;
  final String? phone;
  final String state;
  final String requestedDistrict;
  final String? assignedDistrict;
  final String? organizationalExperience;
  final String? applicationReason;
  final String? additionalInfo;
  final AccountStatus status;
  final String? rejectionReason;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  const DistrictLeadApplicationModel({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.email,
    this.phone,
    this.state = 'Odisha',
    required this.requestedDistrict,
    this.assignedDistrict,
    this.organizationalExperience,
    this.applicationReason,
    this.additionalInfo,
    this.status = AccountStatus.pendingApproval,
    this.rejectionReason,
    this.reviewedBy,
    this.reviewedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPending => status == AccountStatus.pendingApproval;
  bool get isApproved => status == AccountStatus.active;
  bool get isRejected => status == AccountStatus.rejected;
  bool get isSuspended => status == AccountStatus.suspended;
  bool get isRevoked => status == AccountStatus.revoked;

  factory DistrictLeadApplicationModel.fromMap(Map<String, dynamic> map) {
    return DistrictLeadApplicationModel(
      id: map['id'] as String? ?? '',
      userId: map['user_id'] as String? ?? '',
      fullName: map['full_name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      phone: map['phone'] as String?,
      state: map['state'] as String? ?? 'Odisha',
      requestedDistrict: map['requested_district'] as String? ?? '',
      assignedDistrict: map['assigned_district'] as String?,
      organizationalExperience: map['organizational_experience'] as String?,
      applicationReason: map['application_reason'] as String?,
      additionalInfo: map['additional_info'] as String?,
      status: AccountStatus.fromString(map['application_status'] as String?),
      rejectionReason: map['rejection_reason'] as String?,
      reviewedBy: map['reviewed_by'] as String?,
      reviewedAt: map['reviewed_at'] != null ? DateTime.tryParse(map['reviewed_at'] as String) : null,
      createdAt: map['created_at'] != null ? DateTime.tryParse(map['created_at'] as String) ?? DateTime.now() : DateTime.now(),
      updatedAt: map['updated_at'] != null ? DateTime.tryParse(map['updated_at'] as String) ?? DateTime.now() : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'full_name': fullName,
      'email': email,
      'phone': phone,
      'state': state,
      'requested_district': requestedDistrict,
      'assigned_district': assignedDistrict,
      'organizational_experience': organizationalExperience,
      'application_reason': applicationReason,
      'additional_info': additionalInfo,
      'application_status': status.toDatabaseValue(),
      'rejection_reason': rejectionReason,
      'reviewed_by': reviewedBy,
      'reviewed_at': reviewedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  DistrictLeadApplicationModel copyWith({
    String? id,
    String? userId,
    String? fullName,
    String? email,
    String? phone,
    String? state,
    String? requestedDistrict,
    String? assignedDistrict,
    String? organizationalExperience,
    String? applicationReason,
    String? additionalInfo,
    AccountStatus? status,
    String? rejectionReason,
    String? reviewedBy,
    DateTime? reviewedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DistrictLeadApplicationModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      state: state ?? this.state,
      requestedDistrict: requestedDistrict ?? this.requestedDistrict,
      assignedDistrict: assignedDistrict ?? this.assignedDistrict,
      organizationalExperience: organizationalExperience ?? this.organizationalExperience,
      applicationReason: applicationReason ?? this.applicationReason,
      additionalInfo: additionalInfo ?? this.additionalInfo,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Demo mock applications for testing in Demo/offline mode:
  static List<DistrictLeadApplicationModel> demoApplications() {
    final now = DateTime.now();
    return [
      DistrictLeadApplicationModel(
        id: 'dl-app-001',
        userId: 'demo-coordinator-001',
        fullName: 'Dr. Ramesh Jena',
        email: 'coordinator@pssm-odisha.org',
        phone: '+91 94370 12345',
        state: 'Odisha',
        requestedDistrict: 'Khordha',
        assignedDistrict: 'Khordha',
        organizationalExperience: 'Active meditation coordinator for 8 years. Organized 50+ workshops in Bhubaneswar.',
        applicationReason: 'Keen to expand pyramid meditation across Khordha and support rural village pracharaks.',
        status: AccountStatus.active,
        reviewedBy: 'user-admin-001',
        reviewedAt: now.subtract(const Duration(days: 30)),
        createdAt: now.subtract(const Duration(days: 35)),
        updatedAt: now.subtract(const Duration(days: 30)),
      ),
      DistrictLeadApplicationModel(
        id: 'dl-app-002',
        userId: 'demo-applicant-cuttack',
        fullName: 'Smt. Minati Sahu',
        email: 'minati.cuttack@gmail.com',
        phone: '+91 98610 54321',
        state: 'Odisha',
        requestedDistrict: 'Cuttack',
        organizationalExperience: 'Practicing Anapanasati meditation for 5 years. Managed Kendra activities in Millennium City.',
        applicationReason: 'Wants to coordinate outreach across Cuttack district and unify local volunteer efforts.',
        status: AccountStatus.pendingApproval,
        createdAt: now.subtract(const Duration(days: 2)),
        updatedAt: now.subtract(const Duration(days: 2)),
      ),
      DistrictLeadApplicationModel(
        id: 'dl-app-003',
        userId: 'demo-applicant-puri',
        fullName: 'Sri Manoj Kumar Panda',
        email: 'manoj.puri@yahoo.com',
        phone: '+91 94372 99881',
        state: 'Odisha',
        requestedDistrict: 'Puri',
        organizationalExperience: 'Conducted weekend meditation sessions at Konark and Brahmagiri.',
        applicationReason: 'Aspires to lead seaside pyramid centers and coordinate youth spiritual camps.',
        status: AccountStatus.pendingApproval,
        createdAt: now.subtract(const Duration(hours: 12)),
        updatedAt: now.subtract(const Duration(hours: 12)),
      ),
      DistrictLeadApplicationModel(
        id: 'dl-app-004',
        userId: 'demo-applicant-balasore',
        fullName: 'Sri Debendra Mohanty',
        email: 'debendra.balasore@gmail.com',
        phone: '+91 94380 77665',
        state: 'Odisha',
        requestedDistrict: 'Balasore',
        organizationalExperience: '1 year of general yoga practice.',
        applicationReason: 'Seeking leadership role.',
        status: AccountStatus.rejected,
        rejectionReason: 'Requires more active field experience with PSSM Odisha Anapanasati meditation programs before undertaking district-wide leadership.',
        reviewedBy: 'user-admin-001',
        reviewedAt: now.subtract(const Duration(days: 5)),
        createdAt: now.subtract(const Duration(days: 10)),
        updatedAt: now.subtract(const Duration(days: 5)),
      ),
      DistrictLeadApplicationModel(
        id: 'dl-app-005',
        userId: 'demo-applicant-sambalpur',
        fullName: 'Sri Pradeep Kumar Barik',
        email: 'pradeep.sambalpur@gmail.com',
        phone: '+91 94371 88776',
        state: 'Odisha',
        requestedDistrict: 'Sambalpur',
        assignedDistrict: 'Sambalpur',
        organizationalExperience: 'Led Western Odisha meditation festivals.',
        applicationReason: 'Expand pyramid meditation centers in Hirakud and Burla.',
        status: AccountStatus.suspended,
        rejectionReason: 'Temporarily suspended due to inactivity; awaiting district coordinator renewal.',
        reviewedBy: 'user-admin-001',
        reviewedAt: now.subtract(const Duration(days: 60)),
        createdAt: now.subtract(const Duration(days: 90)),
        updatedAt: now.subtract(const Duration(days: 15)),
      ),
    ];
  }
}

