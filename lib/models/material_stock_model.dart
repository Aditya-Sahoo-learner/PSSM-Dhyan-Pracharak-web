// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MATERIAL STOCK MODEL
// ==============================================================================
//
// What this file does:
// Represents the on-hand physical inventory of a specific material at a given
// physical location (State HQ central warehouse, District warehouse, or Dhyana Kendra).
//
// Why it is needed:
// Tracks quantities, highlights low-stock situations, and supports district/center
// filtering.
// ==============================================================================

import 'material_model.dart';

class MaterialStockModel {
  final String id;
  final String materialId;
  final String district;
  final String? centerId;
  final int quantityAvailable;
  final String? lastUpdatedBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Joined display attributes
  final MaterialModel? material;
  final String? centerName;

  const MaterialStockModel({
    required this.id,
    required this.materialId,
    required this.district,
    this.centerId,
    required this.quantityAvailable,
    this.lastUpdatedBy,
    required this.createdAt,
    required this.updatedAt,
    this.material,
    this.centerName,
  });

  bool get isStateHq => district == 'State HQ';
  bool get isCenterLevel => centerId != null;

  /// Location description in Odia/English
  String get locationLabel {
    if (isStateHq) {
      return 'State HQ Warehouse (ଭୁବନେଶ୍ୱର ମୁଖ୍ୟ ଭଣ୍ଡାର)';
    }
    if (centerName != null && centerName!.isNotEmpty) {
      return '$centerName ($district)';
    }
    return '$district District Warehouse (ଜିଲ୍ଲା ଭଣ୍ଡାର)';
  }

  /// Low stock check against the material's minimum threshold
  bool get isLowStock {
    if (material == null) return false;
    return quantityAvailable <= material!.minimumStockLevel;
  }

  factory MaterialStockModel.fromMap(Map<String, dynamic> map, {MaterialModel? material}) {
    return MaterialStockModel(
      id: map['id'] as String,
      materialId: map['material_id'] as String,
      district: map['district'] as String,
      centerId: map['center_id'] as String?,
      quantityAvailable: (map['quantity_available'] as num?)?.toInt() ?? 0,
      lastUpdatedBy: map['last_updated_by'] as String?,
      createdAt: map['created_at'] != null ? DateTime.parse(map['created_at'] as String) : DateTime.now(),
      updatedAt: map['updated_at'] != null ? DateTime.parse(map['updated_at'] as String) : DateTime.now(),
      material: material ??
          (map['materials'] != null ? MaterialModel.fromMap(map['materials'] as Map<String, dynamic>) : null),
      centerName: map['center_name'] as String? ?? (map['centers'] != null ? (map['centers'] as Map<String, dynamic>)['name'] as String? : null),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'material_id': materialId,
      'district': district,
      'center_id': centerId,
      'quantity_available': quantityAvailable,
      'last_updated_by': lastUpdatedBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  MaterialStockModel copyWith({
    String? id,
    String? materialId,
    String? district,
    String? centerId,
    int? quantityAvailable,
    String? lastUpdatedBy,
    DateTime? createdAt,
    DateTime? updatedAt,
    MaterialModel? material,
    String? centerName,
  }) {
    return MaterialStockModel(
      id: id ?? this.id,
      materialId: materialId ?? this.materialId,
      district: district ?? this.district,
      centerId: centerId ?? this.centerId,
      quantityAvailable: quantityAvailable ?? this.quantityAvailable,
      lastUpdatedBy: lastUpdatedBy ?? this.lastUpdatedBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      material: material ?? this.material,
      centerName: centerName ?? this.centerName,
    );
  }

  /// Demo inventory rows across State HQ, Cuttack, and Khordha
  static List<MaterialStockModel> demoStockList(List<MaterialModel> materials) {
    MaterialModel? findMat(String id) {
      try {
        return materials.firstWhere((m) => m.id == id);
      } catch (_) {
        return null;
      }
    }

    return [
      // State HQ Central Warehouse
      MaterialStockModel(
        id: 'stock-001',
        materialId: 'mat-001',
        district: 'State HQ',
        centerId: null,
        quantityAvailable: 450,
        createdAt: DateTime.now().subtract(const Duration(days: 30)),
        updatedAt: DateTime.now().subtract(const Duration(days: 5)),
        material: findMat('mat-001'),
      ),
      MaterialStockModel(
        id: 'stock-002',
        materialId: 'mat-002',
        district: 'State HQ',
        centerId: null,
        quantityAvailable: 15, // Low stock: minimum is 20!
        createdAt: DateTime.now().subtract(const Duration(days: 30)),
        updatedAt: DateTime.now().subtract(const Duration(days: 2)),
        material: findMat('mat-002'),
      ),
      MaterialStockModel(
        id: 'stock-003',
        materialId: 'mat-003',
        district: 'State HQ',
        centerId: null,
        quantityAvailable: 120,
        createdAt: DateTime.now().subtract(const Duration(days: 30)),
        updatedAt: DateTime.now().subtract(const Duration(days: 10)),
        material: findMat('mat-003'),
      ),

      // Khordha (Bhubaneswar) District Warehouse
      MaterialStockModel(
        id: 'stock-004',
        materialId: 'mat-001',
        district: 'Khordha (Bhubaneswar)',
        centerId: null,
        quantityAvailable: 80,
        createdAt: DateTime.now().subtract(const Duration(days: 20)),
        updatedAt: DateTime.now().subtract(const Duration(days: 4)),
        material: findMat('mat-001'),
      ),
      MaterialStockModel(
        id: 'stock-005',
        materialId: 'mat-002',
        district: 'Khordha (Bhubaneswar)',
        centerId: null,
        quantityAvailable: 5, // Low stock
        createdAt: DateTime.now().subtract(const Duration(days: 20)),
        updatedAt: DateTime.now().subtract(const Duration(days: 3)),
        material: findMat('mat-002'),
      ),

      // Cuttack District Center (Kendra Level)
      MaterialStockModel(
        id: 'stock-006',
        materialId: 'mat-001',
        district: 'Cuttack',
        centerId: 'center-demo-cuttack-001',
        centerName: 'Mahanadi Pyramid Dhyana Kendra',
        quantityAvailable: 35,
        createdAt: DateTime.now().subtract(const Duration(days: 15)),
        updatedAt: DateTime.now().subtract(const Duration(days: 1)),
        material: findMat('mat-001'),
      ),
    ];
  }
}

