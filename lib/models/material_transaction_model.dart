// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MATERIAL TRANSACTION MODEL
// ==============================================================================
//
// What this file does:
// Represents an immutable stock movement record (additions, dispatches,
// confirmations of receipt, adjustments, returns).
//
// Why it is needed:
// Provides an indisputable audit trail of where materials entered the system,
// who approved the dispatch, and when the receiving coordinator confirmed receipt.
// ==============================================================================

import 'material_model.dart';

class MaterialTransactionModel {
  final String id;
  final String materialId;
  final String? fromDistrict;
  final String? fromCenterId;
  final String? toDistrict;
  final String? toCenterId;
  final int quantity;
  final String transactionType;
  final String? linkedRequestId;
  final String? note;
  final String recordedBy;
  final DateTime createdAt;

  // Joined display attributes
  final MaterialModel? material;
  final String? recordedByName;
  final String? fromCenterName;
  final String? toCenterName;

  static const String typeStockAdded = 'stock_added';
  static const String typeDispatched = 'dispatched';
  static const String typeReceived = 'received';
  static const String typeAdjusted = 'adjusted';
  static const String typeReturned = 'returned';

  static const List<String> allTypes = [
    typeStockAdded,
    typeDispatched,
    typeReceived,
    typeAdjusted,
    typeReturned,
  ];

  const MaterialTransactionModel({
    required this.id,
    required this.materialId,
    this.fromDistrict,
    this.fromCenterId,
    this.toDistrict,
    this.toCenterId,
    required this.quantity,
    required this.transactionType,
    this.linkedRequestId,
    this.note,
    required this.recordedBy,
    required this.createdAt,
    this.material,
    this.recordedByName,
    this.fromCenterName,
    this.toCenterName,
  });

  /// Odia & English label for transaction types
  String get transactionTypeLabel {
    switch (transactionType) {
      case typeStockAdded:
        return 'Stock Added (ଭଣ୍ଡାର ଯୋଡ଼ାଗଲା)';
      case typeDispatched:
        return 'Dispatched (ପଠାଗଲା)';
      case typeReceived:
        return 'Received (ପ୍ରାପ୍ତ ହେଲା)';
      case typeAdjusted:
        return 'Adjusted (ସଂଶୋଧିତ)';
      case typeReturned:
        return 'Returned (ଫେରସ୍ତ)';
      default:
        return transactionType;
    }
  }

  /// Readable route description (e.g. State HQ -> Cuttack)
  String get routeDescription {
    final from = fromCenterName ?? fromDistrict ?? 'State Warehouse';
    final to = toCenterName ?? toDistrict ?? 'Warehouse';
    return '$from ➔ $to';
  }

  factory MaterialTransactionModel.fromMap(Map<String, dynamic> map, {MaterialModel? material}) {
    return MaterialTransactionModel(
      id: map['id'] as String,
      materialId: map['material_id'] as String,
      fromDistrict: map['from_district'] as String?,
      fromCenterId: map['from_center_id'] as String?,
      toDistrict: map['to_district'] as String?,
      toCenterId: map['to_center_id'] as String?,
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      transactionType: map['transaction_type'] as String? ?? typeStockAdded,
      linkedRequestId: map['linked_request_id'] as String?,
      note: map['note'] as String?,
      recordedBy: map['recorded_by'] as String? ?? '',
      createdAt: map['created_at'] != null ? DateTime.parse(map['created_at'] as String) : DateTime.now(),
      material: material ??
          (map['materials'] != null ? MaterialModel.fromMap(map['materials'] as Map<String, dynamic>) : null),
      recordedByName: map['recorded_by_name'] as String? ?? (map['profiles'] != null ? (map['profiles'] as Map<String, dynamic>)['full_name'] as String? : null),
      fromCenterName: map['from_center_name'] as String?,
      toCenterName: map['to_center_name'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'material_id': materialId,
      'from_district': fromDistrict,
      'from_center_id': fromCenterId,
      'to_district': toDistrict,
      'to_center_id': toCenterId,
      'quantity': quantity,
      'transaction_type': transactionType,
      'linked_request_id': linkedRequestId,
      'note': note,
      'recorded_by': recordedBy,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Demo transaction records
  static List<MaterialTransactionModel> demoTransactions(List<MaterialModel> materials) {
    MaterialModel? findMat(String id) {
      try {
        return materials.firstWhere((m) => m.id == id);
      } catch (_) {
        return null;
      }
    }

    return [
      MaterialTransactionModel(
        id: 'tx-001',
        materialId: 'mat-001',
        fromDistrict: null,
        fromCenterId: null,
        toDistrict: 'State HQ',
        toCenterId: null,
        quantity: 500,
        transactionType: typeStockAdded,
        note: 'New printing shipment received from Berhampur press.',
        recordedBy: 'demo-admin-001',
        recordedByName: 'PSSM State Administrator',
        createdAt: DateTime.now().subtract(const Duration(days: 25)),
        material: findMat('mat-001'),
      ),
      MaterialTransactionModel(
        id: 'tx-002',
        materialId: 'mat-001',
        fromDistrict: 'State HQ',
        fromCenterId: null,
        toDistrict: 'Khordha (Bhubaneswar)',
        toCenterId: null,
        quantity: 80,
        transactionType: typeDispatched,
        note: 'Dispatched for Khordha district camps.',
        recordedBy: 'demo-admin-001',
        recordedByName: 'PSSM State Administrator',
        createdAt: DateTime.now().subtract(const Duration(days: 12)),
        material: findMat('mat-001'),
      ),
      MaterialTransactionModel(
        id: 'tx-003',
        materialId: 'mat-001',
        fromDistrict: 'State HQ',
        fromCenterId: null,
        toDistrict: 'Khordha (Bhubaneswar)',
        toCenterId: null,
        quantity: 80,
        transactionType: typeReceived,
        note: 'Confirmed receipt of dispatch tx-002.',
        recordedBy: 'demo-coordinator-001',
        recordedByName: 'Dr. Ramesh Jena',
        createdAt: DateTime.now().subtract(const Duration(days: 10)),
        material: findMat('mat-001'),
      ),
    ];
  }
}

