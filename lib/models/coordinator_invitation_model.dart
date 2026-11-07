// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - COORDINATOR INVITATION MODEL
// ==============================================================================
//
// What this file does:
// Represents a pre-approved coordinator invitation record:
// Holds the person's email, name, phone, appointed role, district, and Kendra.
//
// Why it is needed:
// Enables passwordless onboarding: State Admin pre-authorizes the coordinator.
// When the coordinator logs in using Magic Link, their account activates with
// these permissions automatically.
//
// Who can edit this:
// Safe to customize demo invitation samples below.
// ==============================================================================

import 'package:intl/intl.dart';
import 'user_role.dart';

class CoordinatorInvitationModel {
  final String id;
  final String email;
  final String fullName;
  final String? phoneNumber;
  final UserRole role;
  final String? assignedDistrict;
  final String? assignedCenterId;
  final String? assignedCenterName;
  final bool isActive;
  final String status; // 'pending', 'claimed', 'revoked'
  final String invitedBy;
  final String? claimedBy;
  final DateTime? claimedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CoordinatorInvitationModel({
    required this.id,
    required this.email,
    required this.fullName,
    this.phoneNumber,
    required this.role,
    this.assignedDistrict,
    this.assignedCenterId,
    this.assignedCenterName,
    this.isActive = true,
    this.status = 'pending',
    required this.invitedBy,
    this.claimedBy,
    this.claimedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPending => status == 'pending';
  bool get isClaimed => status == 'claimed';
  bool get isRevoked => status == 'revoked';

  String get formattedDate => DateFormat('dd MMM yyyy').format(createdAt);

  factory CoordinatorInvitationModel.fromMap(Map<String, dynamic> map, {String? centerName}) {
    return CoordinatorInvitationModel(
      id: map['id'] as String? ?? '',
      email: map['email'] as String? ?? '',
      fullName: map['full_name'] as String? ?? '',
      phoneNumber: map['phone'] as String?,
      role: UserRole.fromString(map['role'] as String?) ?? UserRole.volunteerMaster,
      assignedDistrict: map['assigned_district'] as String?,
      assignedCenterId: map['assigned_center_id'] as String?,
      assignedCenterName: centerName ?? map['center_name'] as String?,
      isActive: map['is_active'] as bool? ?? true,
      status: map['status'] as String? ?? 'pending',
      invitedBy: map['invited_by'] as String? ?? '',
      claimedBy: map['claimed_by'] as String?,
      claimedAt: map['claimed_at'] != null ? DateTime.tryParse(map['claimed_at'] as String) : null,
      createdAt: map['created_at'] != null ? DateTime.tryParse(map['created_at'] as String) ?? DateTime.now() : DateTime.now(),
      updatedAt: map['updated_at'] != null ? DateTime.tryParse(map['updated_at'] as String) ?? DateTime.now() : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'email': email,
      'full_name': fullName,
      'phone': phoneNumber,
      'role': role.toDatabaseValue(),
      'assigned_district': assignedDistrict,
      'assigned_center_id': assignedCenterId,
      'is_active': isActive,
      'status': status,
      'invited_by': invitedBy,
      'claimed_by': claimedBy,
      'claimed_at': claimedAt?.toIso8601String(),
    };
  }

  CoordinatorInvitationModel copyWith({
    String? id,
    String? email,
    String? fullName,
    String? phoneNumber,
    UserRole? role,
    String? assignedDistrict,
    String? assignedCenterId,
    String? assignedCenterName,
    bool? isActive,
    String? status,
    String? invitedBy,
    String? claimedBy,
    DateTime? claimedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CoordinatorInvitationModel(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      role: role ?? this.role,
      assignedDistrict: assignedDistrict ?? this.assignedDistrict,
      assignedCenterId: assignedCenterId ?? this.assignedCenterId,
      assignedCenterName: assignedCenterName ?? this.assignedCenterName,
      isActive: isActive ?? this.isActive,
      status: status ?? this.status,
      invitedBy: invitedBy ?? this.invitedBy,
      claimedBy: claimedBy ?? this.claimedBy,
      claimedAt: claimedAt ?? this.claimedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Realistic Mock Invitations for Demo Mode Testing
  // ---------------------------------------------------------------------------
  static List<CoordinatorInvitationModel> demoInvitations() {
    final now = DateTime.now();
    return [
      CoordinatorInvitationModel(
        id: 'inv-001',
        email: 'sasmita.puri@pssmo.org',
        fullName: 'Sasmita Sahoo',
        phoneNumber: '9861011122',
        role: UserRole.districtCoordinator,
        assignedDistrict: 'Puri',
        status: 'pending',
        invitedBy: 'demo-admin-001',
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
      CoordinatorInvitationModel(
        id: 'inv-002',
        email: 'priyadarshini.balasore@pssmo.org',
        fullName: 'Priyadarshini Das',
        phoneNumber: '9437022233',
        role: UserRole.centerInCharge,
        assignedDistrict: 'Balasore',
        assignedCenterId: 'demo-center-003',
        assignedCenterName: 'Chandaneswar Dhyana Kendra',
        status: 'pending',
        invitedBy: 'demo-admin-001',
        createdAt: now.subtract(const Duration(days: 2)),
        updatedAt: now.subtract(const Duration(days: 2)),
      ),
    ];
  }
}
