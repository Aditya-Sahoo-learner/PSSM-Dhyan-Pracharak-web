// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - EVENT PHOTO MODEL
// ==============================================================================

class EventPhotoModel {
  final String id;
  final String eventId;
  final String storagePath;
  final bool isPrimary;
  final int sortOrder;
  final String? uploadedBy;
  final DateTime? createdAt;

  const EventPhotoModel({
    required this.id,
    required this.eventId,
    required this.storagePath,
    this.isPrimary = false,
    this.sortOrder = 0,
    this.uploadedBy,
    this.createdAt,
  });

  factory EventPhotoModel.fromMap(Map<String, dynamic> map) {
    return EventPhotoModel(
      id: map['id'] as String? ?? '',
      eventId: map['event_id'] as String? ?? '',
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
      'event_id': eventId,
      'storage_path': storagePath,
      'is_primary': isPrimary,
      'sort_order': sortOrder,
      if (uploadedBy != null) 'uploaded_by': uploadedBy,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  EventPhotoModel copyWith({
    String? id,
    String? eventId,
    String? storagePath,
    bool? isPrimary,
    int? sortOrder,
    String? uploadedBy,
    DateTime? createdAt,
  }) {
    return EventPhotoModel(
      id: id ?? this.id,
      eventId: eventId ?? this.eventId,
      storagePath: storagePath ?? this.storagePath,
      isPrimary: isPrimary ?? this.isPrimary,
      sortOrder: sortOrder ?? this.sortOrder,
      uploadedBy: uploadedBy ?? this.uploadedBy,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

