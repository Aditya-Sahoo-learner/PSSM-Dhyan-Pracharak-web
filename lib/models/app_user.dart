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

class AppUser {
  final String id;
  final String email;
  final String fullName;
  final String? phoneNumber;
  final UserRole? role;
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

  const AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    this.phoneNumber,
    this.role,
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
  });

  /// Converts a Supabase `profiles` table JSON map into a typed AppUser object:
  factory AppUser.fromMap(Map<String, dynamic> map, {String? email}) {
    return AppUser(
      id: map['id'] as String? ?? '',
      email: email ?? map['email'] as String? ?? '',
      fullName: map['full_name'] as String? ?? 'PSSM Coordinator',
      phoneNumber: map['phone'] as String?,
      role: UserRole.fromString(map['role'] as String?),
      assignedDistrict: map['assigned_district'] as String?,
      assignedCenterId: map['assigned_center_id'] as String?,
      isActive: map['is_active'] as bool? ?? false,
      canReviewDistrictApplications: map['can_review_district_applications'] as bool? ?? false,
      createdAt: map['created_at'] != null ? DateTime.tryParse(map['created_at'] as String) : null,
      updatedAt: map['updated_at'] != null ? DateTime.tryParse(map['updated_at'] as String) : null,
      memberId: map['member_id'] as String?,
      address: map['address'] as String?,
      preferredLanguage: map['preferred_language'] as String? ?? 'odia',
      bio: map['bio'] as String?,
      photoPath: map['photo_path'] as String?,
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
      'assigned_district': assignedDistrict,
      'assigned_center_id': assignedCenterId,
      'is_active': isActive,
      'can_review_district_applications': canReviewDistrictApplications,
      'address': address,
      'preferred_language': preferredLanguage,
      'bio': bio,
      'photo_path': photoPath,
      // Note: member_id is immutable and NOT writable from Flutter client
    };
  }

  AppUser copyWith({
    String? id,
    String? email,
    String? fullName,
    String? phoneNumber,
    UserRole? role,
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
  }) {
    return AppUser(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      role: role ?? this.role,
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
    );
  }

  bool get isApproved => isActive && role != null;
  bool get isStateAdmin => role == UserRole.stateAdmin;
  bool get isDistrictCoordinator => role == UserRole.districtCoordinator;
  bool get isCenterInCharge => role == UserRole.centerInCharge;
  bool get isVolunteer => role == UserRole.volunteerMaster;
  bool get canReviewApplications => isStateAdmin || (isDistrictCoordinator && canReviewDistrictApplications);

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
