// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - CENTER PHOTO MODEL
// ==============================================================================

class CenterPhotoModel {
  final String id;
  final String centerId;
  final String storagePath;
  final bool isPrimary;
  final int sortOrder;
  final String? uploadedBy;
  final DateTime? createdAt;

  const CenterPhotoModel({
    required this.id,
    required this.centerId,
    required this.storagePath,
    this.isPrimary = false,
    this.sortOrder = 0,
    this.uploadedBy,
    this.createdAt,
  });

  factory CenterPhotoModel.fromMap(Map<String, dynamic> map) {
    return CenterPhotoModel(
      id: map['id'] as String? ?? '',
      centerId: map['center_id'] as String? ?? '',
      storagePath: map['storage_path'] as String? ?? '',
      isPrimary: map['is_primary'] as bool? ?? false,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      uploadedBy: map['uploaded_by'] as String?,
      createdAt: map['created_at'] != null ? DateTime.tryParse(map['created_at'] as String) : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id.isNotEmpty && !id.startsWith('demo-')) 'id': id,
      'center_id': centerId,
      'storage_path': storagePath,
      'is_primary': isPrimary,
      'sort_order': sortOrder,
      if (uploadedBy != null) 'uploaded_by': uploadedBy,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  CenterPhotoModel copyWith({
    String? id,
    String? centerId,
    String? storagePath,
    bool? isPrimary,
    int? sortOrder,
    String? uploadedBy,
    DateTime? createdAt,
  }) {
    return CenterPhotoModel(
      id: id ?? this.id,
      centerId: centerId ?? this.centerId,
      storagePath: storagePath ?? this.storagePath,
      isPrimary: isPrimary ?? this.isPrimary,
      sortOrder: sortOrder ?? this.sortOrder,
      uploadedBy: uploadedBy ?? this.uploadedBy,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
