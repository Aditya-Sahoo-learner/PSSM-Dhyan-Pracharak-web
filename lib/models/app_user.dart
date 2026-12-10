// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - APPLICATION USER PROFILE MODEL
// ==============================================================================
//
// What this file does:
// Represents an authenticated PSSM coordinator, master, or admin.
//
// Why it is needed:
// Translates the raw PostgreSQL `profiles` table row into a structured Dart object
// containing the user's name, phone, role, and assigned Odisha district.
//
// Who can edit this:
// Safe to tweak demo mock users for testing.
// Do NOT rename fields without developer help.
// ==============================================================================

import 'user_role.dart';

enum AccountStatus {
  pendingApproval,
  active,
  rejected,
  suspended,
  revoked;

  String get label {
    switch (this) {
      case AccountStatus.pendingApproval:
        return 'Pending Approval';
      case AccountStatus.active:
        return 'Active';
      case AccountStatus.rejected:
        return 'Rejected';
      case AccountStatus.suspended:
        return 'Suspended';
      case AccountStatus.revoked:
        return 'Revoked';
    }
  }

  String get odiaLabel {
    switch (this) {
      case AccountStatus.pendingApproval:
        return 'ଅନୁମୋଦନ ଅପେକ୍ଷିତ (Pending)';
      case AccountStatus.active:
        return 'ସକ୍ରିୟ (Active)';
      case AccountStatus.rejected:
        return 'ଅଗ୍ରାହ୍ୟ (Rejected)';
      case AccountStatus.suspended:
        return 'ସ୍ଥଗିତ (Suspended)';
      case AccountStatus.revoked:
        return 'ରଦ୍ଦ (Revoked)';
    }
  }

  String toDatabaseValue() {
    switch (this) {
      case AccountStatus.pendingApproval:
        return 'PENDING_APPROVAL';
      case AccountStatus.active:
        return 'ACTIVE';
      case AccountStatus.rejected:
        return 'REJECTED';
      case AccountStatus.suspended:
        return 'SUSPENDED';
      case AccountStatus.revoked:
        return 'REVOKED';
    }
  }

  static AccountStatus fromString(String? val, {bool isActive = false}) {
    if (val == null) {
      return isActive ? AccountStatus.active : AccountStatus.pendingApproval;
    }
    switch (val.toUpperCase().trim()) {
      case 'PENDING_APPROVAL':
      case 'PENDING':
        return AccountStatus.pendingApproval;
      case 'ACTIVE':
      case 'APPROVED':
        return AccountStatus.active;
      case 'REJECTED':
        return AccountStatus.rejected;
      case 'SUSPENDED':
        return AccountStatus.suspended;
      case 'REVOKED':
        return AccountStatus.revoked;
      default:
        return isActive ? AccountStatus.active : AccountStatus.pendingApproval;
    }
  }
}

class AppUser {
  final String id;
  final String email;
  final String fullName;
  final String? phoneNumber;
  final UserRole? role;
  final AccountStatus accountStatus;
  final String? assignedDistrict;
  final String? assignedCenterId;
  final bool isActive;
  final bool canReviewDistrictApplications;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  // Pre-Pilot Part A: Immutable Member ID and Extended Profile Fields
  final String? memberId;
  final String? address;
  final String preferredLanguage;
  final String? bio;
  final String? photoPath;

  // Registration, Approval & Role Transition tracking
  final UserRole? requestedRole;
  final String? approvedBy;
  final DateTime? approvedAt;
  final String? rejectedBy;
  final DateTime? rejectedAt;
  final String? rejectionReason;

  const AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    this.phoneNumber,
    this.role,
    this.accountStatus = AccountStatus.active,
    this.assignedDistrict,
    this.assignedCenterId,
    this.isActive = true,
    this.canReviewDistrictApplications = false,
    this.createdAt,
    this.updatedAt,
    this.memberId,
    this.address,
    this.preferredLanguage = 'odia',
    this.bio,
    this.photoPath,
    this.requestedRole,
    this.approvedBy,
    this.approvedAt,
    this.rejectedBy,
    this.rejectedAt,
    this.rejectionReason,
  });

  /// Converts a Supabase `profiles` table JSON map into a typed AppUser object:
  factory AppUser.fromMap(Map<String, dynamic> map, {String? email}) {
    final active = map['is_active'] as bool? ?? false;
    return AppUser(
      id: map['id'] as String? ?? '',
      email: email ?? map['email'] as String? ?? '',
      fullName: map['full_name'] as String? ?? 'PSSM Coordinator',
      phoneNumber: map['phone'] as String?,
      role: UserRole.fromString(map['role'] as String?),
      accountStatus: AccountStatus.fromString(map['account_status'] as String?, isActive: active),
      assignedDistrict: map['assigned_district'] as String?,
      assignedCenterId: map['assigned_center_id'] as String?,
      isActive: active,
      canReviewDistrictApplications: map['can_review_district_applications'] as bool? ?? false,
      createdAt: map['created_at'] != null ? DateTime.tryParse(map['created_at'] as String) : null,
      updatedAt: map['updated_at'] != null ? DateTime.tryParse(map['updated_at'] as String) : null,
      memberId: map['member_id'] as String?,
      address: map['address'] as String?,
      preferredLanguage: map['preferred_language'] as String? ?? 'odia',
      bio: map['bio'] as String?,
      photoPath: map['photo_path'] as String?,
      requestedRole: map['requested_role'] != null ? UserRole.fromString(map['requested_role'] as String?) : null,
      approvedBy: map['approved_by'] as String?,
      approvedAt: map['approved_at'] != null ? DateTime.tryParse(map['approved_at'] as String) : null,
      rejectedBy: map['rejected_by'] as String?,
      rejectedAt: map['rejected_at'] != null ? DateTime.tryParse(map['rejected_at'] as String) : null,
      rejectionReason: map['rejection_reason'] as String?,
    );
  }

  /// Factory creating an unapproved, inactive user representation:
  factory AppUser.unapproved({
    required String id,
    required String email,
    String? fullName,
  }) {
    return AppUser(
      id: id,
      email: email,
      fullName: fullName ?? (email.isNotEmpty ? email.split('@').first : 'Pending Approval'),
      role: null,
      accountStatus: AccountStatus.pendingApproval,
      isActive: false,
      canReviewDistrictApplications: false,
      memberId: null, // Unapproved users get NO member ID
      preferredLanguage: 'odia',
    );
  }

  /// Converts AppUser back to JSON map for database updates:
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'email': email,
      'full_name': fullName,
      'phone': phoneNumber,
      'role': role?.toDatabaseValue(),
      'account_status': accountStatus.toDatabaseValue(),
      'assigned_district': assignedDistrict,
      'assigned_center_id': assignedCenterId,
      'is_active': isActive,
      'can_review_district_applications': canReviewDistrictApplications,
      'address': address,
      'preferred_language': preferredLanguage,
      'bio': bio,
      'photo_path': photoPath,
      'requested_role': requestedRole?.toDatabaseValue(),
      'approved_by': approvedBy,
      'approved_at': approvedAt?.toIso8601String(),
      'rejected_by': rejectedBy,
      'rejected_at': rejectedAt?.toIso8601String(),
      'rejection_reason': rejectionReason,
      // Note: member_id is immutable and NOT writable from Flutter client
    };
  }

  AppUser copyWith({
    String? id,
    String? email,
    String? fullName,
    String? phoneNumber,
    UserRole? role,
    AccountStatus? accountStatus,
    String? assignedDistrict,
    String? assignedCenterId,
    bool? isActive,
    bool? canReviewDistrictApplications,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? memberId,
    String? address,
    String? preferredLanguage,
    String? bio,
    String? photoPath,
    UserRole? requestedRole,
    String? approvedBy,
    DateTime? approvedAt,
    String? rejectedBy,
    DateTime? rejectedAt,
    String? rejectionReason,
  }) {
    return AppUser(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      role: role ?? this.role,
      accountStatus: accountStatus ?? this.accountStatus,
      assignedDistrict: assignedDistrict ?? this.assignedDistrict,
      assignedCenterId: assignedCenterId ?? this.assignedCenterId,
      isActive: isActive ?? this.isActive,
      canReviewDistrictApplications: canReviewDistrictApplications ?? this.canReviewDistrictApplications,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      memberId: memberId ?? this.memberId,
      address: address ?? this.address,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      bio: bio ?? this.bio,
      photoPath: photoPath ?? this.photoPath,
      requestedRole: requestedRole ?? this.requestedRole,
      approvedBy: approvedBy ?? this.approvedBy,
      approvedAt: approvedAt ?? this.approvedAt,
      rejectedBy: rejectedBy ?? this.rejectedBy,
      rejectedAt: rejectedAt ?? this.rejectedAt,
      rejectionReason: rejectionReason ?? this.rejectionReason,
    );
  }

  bool get isApproved => isActive && role != null && accountStatus == AccountStatus.active;
  bool get isPendingApproval => accountStatus == AccountStatus.pendingApproval || (!isActive && role != null);
  bool get isRejected => accountStatus == AccountStatus.rejected;
  bool get isSuspended => accountStatus == AccountStatus.suspended;
  bool get isRevoked => accountStatus == AccountStatus.revoked;
  bool get isStateAdmin => role == UserRole.stateAdmin;
  bool get isDistrictCoordinator => role == UserRole.districtCoordinator;
  bool get isCenterInCharge => role == UserRole.centerInCharge;
  bool get isVolunteer => role == UserRole.volunteerMaster;
  bool get canReviewApplications => isStateAdmin || (isDistrictCoordinator && canReviewDistrictApplications);

  /// Access control flags for pending vs approved district coordinators
  bool get isApprovedDistrictCoordinator => isDistrictCoordinator && isApproved;
  bool get isPendingDistrictCoordinator => isDistrictCoordinator && isPendingApproval;
  bool get canManageDistricts => isStateAdmin || isApprovedDistrictCoordinator;
  bool get canCreateCenters => isStateAdmin || isApprovedDistrictCoordinator;
  bool get canAssignIncharge => isStateAdmin || isApprovedDistrictCoordinator;
  bool get canApproveCenterIncharges => isStateAdmin || isApprovedDistrictCoordinator;

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Demo Profiles for Offline & Preview Testing
  // ---------------------------------------------------------------------------
  factory AppUser.mockGuest() {
    return const AppUser(
      id: 'demo-coordinator-001',
      email: 'coordinator@pssm-odisha.org',
      fullName: 'Dr. Ramesh Jena',
      phoneNumber: '+91 94370 12345',
      role: UserRole.districtCoordinator,
      assignedDistrict: 'Khordha (Bhubaneswar)',
      memberId: 'PSSM-OD-000001',
      address: 'Plot 42, Saheed Nagar, Bhubaneswar',
      preferredLanguage: 'odia',
      bio: 'Dedicated Dhyan Pracharak and meditation guide since 2014.',
    );
  }

  factory AppUser.mockStateAdmin() {
    return const AppUser(
      id: 'demo-admin-001',
      email: 'admin@pssm-odisha.org',
      fullName: 'PSSM State Administrator',
      phoneNumber: '+91 94371 99999',
      role: UserRole.stateAdmin,
      assignedDistrict: null,
      memberId: 'PSSM-OD-000002',
      address: 'State Coordination Office, Bhubaneswar',
      preferredLanguage: 'odia',
      bio: 'PSSM Odisha State Coordination Team',
    );
  }

  factory AppUser.mockInCharge() {
    return const AppUser(
      id: 'demo-incharge-001',
      email: 'incharge@pssm-odisha.org',
      fullName: 'Sunita Pattnaik',
      phoneNumber: '+91 94371 44556',
      role: UserRole.centerInCharge,
      assignedDistrict: 'Khordha (Bhubaneswar)',
      assignedCenterId: 'demo-center-001',
      memberId: 'PSSM-OD-000003',
      address: 'Pyramid Kendra, Patia, Bhubaneswar',
      preferredLanguage: 'odia',
      bio: 'Center in-charge overseeing daily evening group meditation.',
    );
  }

  factory AppUser.mockVolunteer() {
    return const AppUser(
      id: 'demo-volunteer-001',
      email: 'volunteer@pssm-odisha.org',
      fullName: 'Akash Mohanty',
      phoneNumber: '+91 98612 00000',
      role: UserRole.volunteerMaster,
      assignedDistrict: 'Cuttack',
      memberId: 'PSSM-OD-000004',
      address: 'Badambadi, Cuttack',
      preferredLanguage: 'odia',
      bio: 'Youth meditation wing coordinator and book distribution seva.',
    );
  }

  factory AppUser.mockPendingDistrictCoordinator() {
    return AppUser(
      id: 'demo-lead-applicant-001',
      email: 'sambalpur.applicant@pssm-odisha.org',
      fullName: 'Somanath Mishra',
      phoneNumber: '+91 94373 55667',
      role: UserRole.districtCoordinator,
      accountStatus: AccountStatus.pendingApproval,
      assignedDistrict: 'Sambalpur',
      isActive: true,
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
      preferredLanguage: 'odia',
      bio: 'Applicant for District Coordinator role in Sambalpur.',
    );
  }

  factory AppUser.mockRejectedDistrictCoordinator() {
    return AppUser(
      id: 'demo-lead-rejected-001',
      email: 'rejected.lead@pssm-odisha.org',
      fullName: 'Bhabani Sankar Panda',
      phoneNumber: '+91 94375 77889',
      role: UserRole.districtCoordinator,
      accountStatus: AccountStatus.rejected,
      assignedDistrict: 'Balasore',
      isActive: false,
      rejectionReason: 'Candidate lacks the required 2+ years of organizational meditation field experience.',
      createdAt: DateTime.now().subtract(const Duration(days: 15)),
      preferredLanguage: 'odia',
    );
  }

  /// List of sample masters and coordinators for Demo Mode testing across Odisha
  static List<AppUser> demoPeople() {
    return [
      AppUser.mockStateAdmin(),
      AppUser.mockGuest(),
      const AppUser(
        id: 'demo-coordinator-002',
        email: 'cuttack.coord@pssm-odisha.org',
        fullName: 'Pradipta Kumar Das',
        phoneNumber: '+91 94372 88877',
        role: UserRole.districtCoordinator,
        assignedDistrict: 'Cuttack',
        memberId: 'PSSM-OD-000005',
        address: 'Choudhury Bazar, Cuttack',
        preferredLanguage: 'odia',
        bio: 'District-wide school meditation outreach coordinator.',
      ),
      AppUser.mockInCharge(),
      const AppUser(
        id: 'demo-incharge-002',
        email: 'cuttack.kendra@pssm-odisha.org',
        fullName: 'Manasmita Sahoo',
        phoneNumber: '+91 98610 22334',
        role: UserRole.centerInCharge,
        assignedDistrict: 'Cuttack',
        assignedCenterId: 'demo-center-002',
        memberId: 'PSSM-OD-000006',
        address: 'Mahanadi Vihar, Cuttack',
        preferredLanguage: 'odia',
        bio: 'Mahanadi Pyramid Kendra daily operations in-charge.',
      ),
      AppUser.mockVolunteer(),
      AppUser.mockPendingDistrictCoordinator(),
      AppUser.mockRejectedDistrictCoordinator(),
      const AppUser(
        id: 'demo-volunteer-002',
        email: 'khordha.youth@pssm-odisha.org',
        fullName: 'Bikram Keshari Rout',
        phoneNumber: '+91 97780 44551',
        role: UserRole.volunteerMaster,
        assignedDistrict: 'Khordha (Bhubaneswar)',
        memberId: 'PSSM-OD-000007',
        address: 'Nayapalli, Bhubaneswar',
        preferredLanguage: 'odia',
        bio: 'College youth dhyana awareness volunteer.',
      ),
      const AppUser(
        id: 'demo-volunteer-003',
        email: 'puri.volunteer@pssm-odisha.org',
        fullName: 'Madhusmita Nayak',
        phoneNumber: '+91 94378 11223',
        role: UserRole.volunteerMaster,
        assignedDistrict: 'Puri',
        memberId: 'PSSM-OD-000008',
        address: 'Grand Road, Puri',
        preferredLanguage: 'odia',
        bio: 'Pilgrim town meditation seva volunteer.',
      ),
      const AppUser(
        id: 'demo-volunteer-004',
        email: 'sundargarh.master@pssm-odisha.org',
        fullName: 'Rajesh Sharma',
        phoneNumber: '+91 98613 77889',
        role: UserRole.volunteerMaster,
        assignedDistrict: 'Sundargarh',
        memberId: 'PSSM-OD-000009',
        address: 'Civil Township, Rourkela',
        preferredLanguage: 'hindi',
        bio: 'Western Odisha tribal and rural prachar master.',
      ),
    ];
  }
}
