// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - ADMINISTRATIVE AUDIT LOG MODEL
// ==============================================================================
//
// What this file does:
// Represents an immutable security audit trail record:
// Captures who (actor_id), performed what administrative action (action_type),
// on which coordinator (target_user_id), with old and new values.
//
// Why it is needed:
// Provides complete accountability for role assignments, coordinator onboarding,
// and account status changes across PSSM Odisha.
//
// Who can edit this:
// Safe to customize visible display labels. Do NOT remove core fields.
// ==============================================================================

import 'package:intl/intl.dart';

class AdminAuditLogModel {
  final String id;
  final String actorId;
  final String? actorName;
  final String? targetUserId;
  final String? targetUserName;
  final String actionType;
  final Map<String, dynamic>? oldValues;
  final Map<String, dynamic>? newValues;
  final String? notes;
  final DateTime createdAt;

  const AdminAuditLogModel({
    required this.id,
    required this.actorId,
    this.actorName,
    this.targetUserId,
    this.targetUserName,
    required this.actionType,
    this.oldValues,
    this.newValues,
    this.notes,
    required this.createdAt,
  });

  /// Formatted date string for user-friendly display (e.g. "07 Nov 2026, 10:30 AM")
  String get formattedDate => DateFormat('dd MMM yyyy, hh:mm a').format(createdAt);

  /// Friendly human-readable action label with Odia subtitle
  String get displayAction {
    switch (actionType) {
      case 'role_changed':
        return 'Role Changed (ଭୂମିକା ପରିବର୍ତ୍ତନ)';
      case 'user_activated':
        return 'Account Activated (ଖାତା ସକ୍ରିୟ)';
      case 'user_deactivated':
        return 'Account Deactivated (ଖାତା ନିଷ୍କ୍ରିୟ)';
      case 'district_reassigned':
        return 'District Reassigned (ଜିଲ୍ଲା ପରିବର୍ତ୍ତନ)';
      case 'center_reassigned':
        return 'Center Reassigned (କେନ୍ଦ୍ର ପରିବର୍ତ୍ତନ)';
      case 'coordinator_invited':
        return 'Coordinator Pre-approved (ନୂତନ ସଂଯୋଜକ ଆମନ୍ତ୍ରଣ)';
      case 'invitation_claimed':
        return 'Onboarding Completed (ସଂଯୋଜକ ଯୋଗଦାନ)';
      case 'invitation_revoked':
        return 'Invitation Cancelled (ଆମନ୍ତ୍ରଣ ବାତିଲ)';
      default:
        return 'Profile Updated (ବିବରଣୀ ପରିବର୍ତ୍ତନ)';
    }
  }

  factory AdminAuditLogModel.fromMap(Map<String, dynamic> map) {
    return AdminAuditLogModel(
      id: map['id'] as String? ?? '',
      actorId: map['actor_id'] as String? ?? '',
      actorName: map['actor_name'] as String?,
      targetUserId: map['target_user_id'] as String?,
      targetUserName: map['target_user_name'] as String?,
      actionType: map['action_type'] as String? ?? 'profile_updated',
      oldValues: map['old_values'] is Map<String, dynamic> ? map['old_values'] as Map<String, dynamic> : null,
      newValues: map['new_values'] is Map<String, dynamic> ? map['new_values'] as Map<String, dynamic> : null,
      notes: map['notes'] as String?,
      createdAt: map['created_at'] != null ? DateTime.tryParse(map['created_at'] as String) ?? DateTime.now() : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'actor_id': actorId,
      'target_user_id': targetUserId,
      'action_type': actionType,
      'old_values': oldValues,
      'new_values': newValues,
      'notes': notes,
      'created_at': createdAt.toIso8601String(),
    };
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Realistic Mock Audit Logs for Demo Mode Testing
  // ---------------------------------------------------------------------------
  static List<AdminAuditLogModel> demoLogs() {
    final now = DateTime.now();
    return [
      AdminAuditLogModel(
        id: 'log-001',
        actorId: 'demo-admin-001',
        actorName: 'Brahmarshi State Admin',
        targetUserId: 'demo-coord-001',
        targetUserName: 'Dr. Ramesh Jena',
        actionType: 'role_changed',
        oldValues: {'role': 'master_volunteer', 'assigned_district': null},
        newValues: {'role': 'district_coordinator', 'assigned_district': 'Khordha (Bhubaneswar)'},
        notes: 'Appointed District Coordinator for Khordha district',
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
      AdminAuditLogModel(
        id: 'log-002',
        actorId: 'demo-admin-001',
        actorName: 'Brahmarshi State Admin',
        targetUserId: null,
        targetUserName: 'Sasmita Sahoo',
        actionType: 'coordinator_invited',
        oldValues: null,
        newValues: {
          'email': 'sasmita.puri@pssmo.org',
          'role': 'district_coordinator',
          'assigned_district': 'Puri',
        },
        notes: 'Pre-approved for Puri District Coordinator via Magic Link',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      AdminAuditLogModel(
        id: 'log-003',
        actorId: 'demo-admin-001',
        actorName: 'Brahmarshi State Admin',
        targetUserId: 'demo-incharge-001',
        targetUserName: 'Manoj Kumar Patnaik',
        actionType: 'center_reassigned',
        oldValues: {'assigned_center_id': null},
        newValues: {'assigned_center_id': 'demo-center-001'},
        notes: 'Assigned as In-charge for Maha Pyramid Dhyana Kendra',
        createdAt: now.subtract(const Duration(days: 3)),
      ),
    ];
  }
}

