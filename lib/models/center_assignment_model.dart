// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - CENTER ASSIGNMENT MODEL
// ==============================================================================
//
// What this file does:
// Represents the assignment of an eligible Centre In-Charge to a Dhyana Kendra.
// Captures full historical audit trails: who assigned the coordinator, when,
// and whether the assignment is currently active or archived.
// ==============================================================================

class CenterAssignmentModel {
  final String id;
  final String centerId;
  final String? centerName;
  final String inchargeId;
  final String? inchargeName;
  final String? inchargeEmail;
  final String? inchargePhone;
  final String? assignedBy;
  final String? assignedByName;
  final DateTime assignedAt;

  String? get assignerName => assignedByName;
  final bool isActive;
  final DateTime? endedAt;
  final String? notes;

  const CenterAssignmentModel({
    required this.id,
    required this.centerId,
    this.centerName,
    required this.inchargeId,
    this.inchargeName,
    this.inchargeEmail,
    this.inchargePhone,
    this.assignedBy,
    this.assignedByName,
    required this.assignedAt,
    this.isActive = true,
    this.endedAt,
    this.notes,
  });

  factory CenterAssignmentModel.fromMap(Map<String, dynamic> map) {
    return CenterAssignmentModel(
      id: map['id'] as String? ?? '',
      centerId: map['center_id'] as String? ?? '',
      centerName: map['center_name'] as String? ?? (map['centers'] != null ? map['centers']['name'] as String? : null),
      inchargeId: map['incharge_id'] as String? ?? '',
      inchargeName: map['incharge_name'] as String? ?? (map['incharge'] != null ? map['incharge']['full_name'] as String? : null),
      inchargeEmail: map['incharge_email'] as String? ?? (map['incharge'] != null ? map['incharge']['email'] as String? : null),
      inchargePhone: map['incharge_phone'] as String? ?? (map['incharge'] != null ? map['incharge']['phone_number'] as String? : null),
      assignedBy: map['assigned_by'] as String?,
      assignedByName: map['assigned_by_name'] as String? ?? (map['assigner'] != null ? map['assigner']['full_name'] as String? : null),
      assignedAt: map['assigned_at'] != null ? DateTime.tryParse(map['assigned_at'] as String) ?? DateTime.now() : DateTime.now(),
      isActive: map['is_active'] as bool? ?? true,
      endedAt: map['ended_at'] != null ? DateTime.tryParse(map['ended_at'] as String) : null,
      notes: map['notes'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id.isNotEmpty && !id.startsWith('demo-')) 'id': id,
      'center_id': centerId,
      'incharge_id': inchargeId,
      'assigned_by': assignedBy,
      'is_active': isActive,
      'notes': notes,
    };
  }

  static List<CenterAssignmentModel> demoAssignments() {
    final now = DateTime.now();
    return [
      CenterAssignmentModel(
        id: 'assign-001',
        centerId: 'demo-center-001',
        centerName: 'Patia Pyramid Meditation Kendra',
        inchargeId: 'demo-incharge-001',
        inchargeName: 'Sunita Pattnaik',
        inchargeEmail: 'incharge@pssm-odisha.org',
        inchargePhone: '+91 94371 44556',
        assignedBy: 'demo-admin-001',
        assignedByName: 'PSSM State Administrator',
        assignedAt: now.subtract(const Duration(days: 60)),
        isActive: true,
        notes: 'Initial Kendra establishment and meditation program lead.',
      ),
      CenterAssignmentModel(
        id: 'assign-002',
        centerId: 'demo-center-002',
        centerName: 'Mahanadi Dhyana Kendra',
        inchargeId: 'demo-incharge-002',
        inchargeName: 'Manasmita Sahoo',
        inchargeEmail: 'cuttack.kendra@pssm-odisha.org',
        inchargePhone: '+91 98610 22334',
        assignedBy: 'demo-coordinator-002',
        assignedByName: 'Pradipta Kumar Das',
        assignedAt: now.subtract(const Duration(days: 30)),
        isActive: true,
        notes: 'Appointed by Cuttack District Lead to oversee daily sessions.',
      ),
    ];
  }
}

