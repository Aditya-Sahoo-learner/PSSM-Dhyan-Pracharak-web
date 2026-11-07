// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MATERIAL REQUEST MODEL
// ==============================================================================
//
// What this file does:
// Represents a distribution requisition submitted by a District Coordinator
// or Center In-charge requesting materials from State HQ or district warehouse.
//
// Lifecycle statuses:
// - `draft`: Initial draft saved by requester
// - `submitted`: Formally submitted for State Admin review
// - `approved`: Approved by State Admin, awaiting physical dispatch
// - `partially_fulfilled`: Part of the requested quantity dispatched
// - `fulfilled`: Entire requested quantity dispatched and completed
// - `rejected`: Rejected by State Admin with written explanation
// - `cancelled`: Cancelled by coordinator
// ==============================================================================

import 'material_model.dart';

class MaterialRequestModel {
  final String id;
  final String requesterId;
  final String district;
  final String? centerId;
  final String materialId;
  final int requestedQuantity;
  final String? purpose;
  final String status;
  final String? adminNote;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Joined display attributes
  final MaterialModel? material;
  final String? requesterName;
  final String? centerName;

  static const String statusDraft = 'draft';
  static const String statusSubmitted = 'submitted';
  static const String statusApproved = 'approved';
  static const String statusPartiallyFulfilled = 'partially_fulfilled';
  static const String statusFulfilled = 'fulfilled';
  static const String statusRejected = 'rejected';
  static const String statusCancelled = 'cancelled';

  static const List<String> allStatuses = [
    statusDraft,
    statusSubmitted,
    statusApproved,
    statusPartiallyFulfilled,
    statusFulfilled,
    statusRejected,
    statusCancelled,
  ];

  const MaterialRequestModel({
    required this.id,
    required this.requesterId,
    required this.district,
    this.centerId,
    required this.materialId,
    required this.requestedQuantity,
    this.purpose,
    this.status = statusSubmitted,
    this.adminNote,
    required this.createdAt,
    required this.updatedAt,
    this.material,
    this.requesterName,
    this.centerName,
  });

  /// Odia & English label for requisition status
  String get statusLabel {
    switch (status) {
      case statusDraft:
        return 'Draft (ଖସଡ଼ା)';
      case statusSubmitted:
        return 'Submitted (ଦାଖଲ ହୋଇଛି)';
      case statusApproved:
        return 'Approved (ଅନୁମୋଦିତ)';
      case statusPartiallyFulfilled:
        return 'Partially Fulfilled (ଆଂଶିକ ପଠାଯାଇଛି)';
      case statusFulfilled:
        return 'Fulfilled (ସମ୍ପୂର୍ଣ୍ଣ ପ୍ରଦତ୍ତ)';
      case statusRejected:
        return 'Rejected (ଅଗ୍ରାହ୍ୟ)';
      case statusCancelled:
        return 'Cancelled (ବାତିଲ)';
      default:
        return status;
    }
  }

  bool get canBeCancelled => status == statusDraft || status == statusSubmitted;
  bool get canBeApproved => status == statusSubmitted;
  bool get canBeDispatched => status == statusApproved || status == statusPartiallyFulfilled;

  factory MaterialRequestModel.fromMap(Map<String, dynamic> map, {MaterialModel? material}) {
    return MaterialRequestModel(
      id: map['id'] as String,
      requesterId: map['requester_id'] as String,
      district: map['district'] as String,
      centerId: map['center_id'] as String?,
      materialId: map['material_id'] as String,
      requestedQuantity: (map['requested_quantity'] as num?)?.toInt() ?? 1,
      purpose: map['purpose'] as String?,
      status: (map['request_status'] ?? map['status']) as String? ?? statusSubmitted,
      adminNote: map['admin_note'] as String?,
      createdAt: map['created_at'] != null ? DateTime.parse(map['created_at'] as String) : DateTime.now(),
      updatedAt: map['updated_at'] != null ? DateTime.parse(map['updated_at'] as String) : DateTime.now(),
      material: material ??
          (map['materials'] != null ? MaterialModel.fromMap(map['materials'] as Map<String, dynamic>) : null),
      requesterName: map['requester_name'] as String? ?? (map['profiles'] != null ? (map['profiles'] as Map<String, dynamic>)['full_name'] as String? : null),
      centerName: map['center_name'] as String? ?? (map['centers'] != null ? (map['centers'] as Map<String, dynamic>)['name'] as String? : null),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'requester_id': requesterId,
      'district': district,
      'center_id': centerId,
      'material_id': materialId,
      'requested_quantity': requestedQuantity,
      'purpose': purpose,
      'status': status,
      'request_status': status,
      'admin_note': adminNote,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  MaterialRequestModel copyWith({
    String? id,
    String? requesterId,
    String? district,
    String? centerId,
    String? materialId,
    int? requestedQuantity,
    String? purpose,
    String? status,
    String? adminNote,
    DateTime? createdAt,
    DateTime? updatedAt,
    MaterialModel? material,
    String? requesterName,
    String? centerName,
  }) {
    return MaterialRequestModel(
      id: id ?? this.id,
      requesterId: requesterId ?? this.requesterId,
      district: district ?? this.district,
      centerId: centerId ?? this.centerId,
      materialId: materialId ?? this.materialId,
      requestedQuantity: requestedQuantity ?? this.requestedQuantity,
      purpose: purpose ?? this.purpose,
      status: status ?? this.status,
      adminNote: adminNote ?? this.adminNote,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      material: material ?? this.material,
      requesterName: requesterName ?? this.requesterName,
      centerName: centerName ?? this.centerName,
    );
  }

  /// High quality demo requests for UI and testing
  static List<MaterialRequestModel> demoRequests(List<MaterialModel> materials) {
    MaterialModel? findMat(String id) {
      try {
        return materials.firstWhere((m) => m.id == id);
      } catch (_) {
        return null;
      }
    }

    return [
      MaterialRequestModel(
        id: 'req-demo-001',
        requesterId: 'demo-coordinator-001',
        requesterName: 'Dr. Ramesh Jena',
        district: 'Khordha (Bhubaneswar)',
        centerId: null,
        materialId: 'mat-001',
        requestedQuantity: 50,
        purpose: 'Required for State-level Youth Meditation Camp at Utkal University.',
        status: statusSubmitted,
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
        updatedAt: DateTime.now().subtract(const Duration(days: 2)),
        material: findMat('mat-001'),
      ),
      MaterialRequestModel(
        id: 'req-demo-002',
        requesterId: 'demo-coordinator-002',
        requesterName: 'Smt. Minati Sahoo',
        district: 'Cuttack',
        centerId: 'center-demo-cuttack-001',
        centerName: 'Mahanadi Pyramid Dhyana Kendra',
        materialId: 'mat-003',
        requestedQuantity: 20,
        purpose: 'Replenishing meditation caps for new seekers at Kendra.',
        status: statusApproved,
        adminNote: 'Approved. Dispatched from State HQ stock.',
        createdAt: DateTime.now().subtract(const Duration(days: 4)),
        updatedAt: DateTime.now().subtract(const Duration(days: 1)),
        material: findMat('mat-003'),
      ),
    ];
  }
}

