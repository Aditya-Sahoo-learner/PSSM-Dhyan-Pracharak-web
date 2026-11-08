// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - ROLE CHANGE AUDIT MODEL
// ==============================================================================
//
// What this file does:
// Represents an immutable historical record of a role change made by State Admin.
//
// Fields:
// - id: Unique UUID of the audit entry
// - userId: ID of the user whose role was modified
// - userName: Display name of the user
// - previousRole: Role prior to the change
// - newRole: New role assigned
// - previousDistrict / newDistrict: District assignment before/after
// - previousCenterId / newCenterId: Center assignment before/after
// - changedBy: UUID of the State Admin who authorized the change
// - changedByName: Name of the State Admin
// - reason: Mandatory justification for the role change
// - createdAt: Timestamp of the change
// ==============================================================================

import 'user_role.dart';

class RoleChangeAuditModel {
  final String id;
  final String userId;
  final String? userName;
  final UserRole previousRole;
  final UserRole newRole;
  final String? previousDistrict;
  final String? newDistrict;
  final String? previousCenterId;
  final String? newCenterId;
  final String changedBy;
  final String? changedByName;
  final String reason;
  final DateTime createdAt;

  const RoleChangeAuditModel({
    required this.id,
    required this.userId,
    this.userName,
    required this.previousRole,
    required this.newRole,
    this.previousDistrict,
    this.newDistrict,
    this.previousCenterId,
    this.newCenterId,
    required this.changedBy,
    this.changedByName,
    required this.reason,
    required this.createdAt,
  });

  factory RoleChangeAuditModel.fromMap(Map<String, dynamic> map) {
    return RoleChangeAuditModel(
      id: map['id'] as String? ?? '',
      userId: map['user_id'] as String? ?? '',
      userName: map['user_name'] as String?,
      previousRole: UserRole.fromString(map['previous_role'] as String?) ?? UserRole.volunteerMaster,
      newRole: UserRole.fromString(map['new_role'] as String?) ?? UserRole.volunteerMaster,
      previousDistrict: map['previous_district'] as String?,
      newDistrict: map['new_district'] as String?,
      previousCenterId: map['previous_center_id'] as String?,
      newCenterId: map['new_center_id'] as String?,
      changedBy: map['changed_by'] as String? ?? '',
      changedByName: map['changed_by_name'] as String?,
      reason: map['reason'] as String? ?? '',
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'previous_role': previousRole.toDatabaseValue(),
      'new_role': newRole.toDatabaseValue(),
      'previous_district': previousDistrict,
      'new_district': newDistrict,
      'previous_center_id': previousCenterId,
      'new_center_id': newCenterId,
      'changed_by': changedBy,
      'reason': reason,
      'created_at': createdAt.toIso8601String(),
    };
  }

  String get formattedDate {
    return '${createdAt.day.toString().padLeft(2, '0')}/${createdAt.month.toString().padLeft(2, '0')}/${createdAt.year}';
  }

  static List<RoleChangeAuditModel> demoRoleChanges() {
    final now = DateTime.now();
    return [
      RoleChangeAuditModel(
        id: 'role-audit-1',
        userId: 'demo-user-002',
        userName: 'Sunita Pattnaik',
        previousRole: UserRole.volunteerMaster,
        newRole: UserRole.centerInCharge,
        previousDistrict: 'Khordha',
        newDistrict: 'Khordha',
        newCenterId: 'demo-center-1',
        changedBy: 'demo-admin-001',
        changedByName: 'Bikram Keshari Rout',
        reason: 'Appointed as Centre In-charge for Bhubaneswar Main Pyramid Kendra.',
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      RoleChangeAuditModel(
        id: 'role-audit-2',
        userId: 'demo-user-003',
        userName: 'Pradipta Kumar Das',
        previousRole: UserRole.centerInCharge,
        newRole: UserRole.districtCoordinator,
        previousDistrict: 'Cuttack',
        newDistrict: 'Cuttack',
        changedBy: 'demo-admin-001',
        changedByName: 'Bikram Keshari Rout',
        reason: 'Promoted to District Coordinator to oversee district meditation centers.',
        createdAt: now.subtract(const Duration(days: 10)),
      ),
    ];
  }
}
