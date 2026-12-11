import 'package:intl/intl.dart';

class AnnouncementModel {
  final String id;
  final String title;
  final String body;
  final String category; // 'general', 'camp', 'urgent', 'circular'
  final String visibility; // 'public', 'all_logged_in', 'leads_and_admins_only'
  final String? district; // null = All Odisha
  final String? districtId;
  final String? imagePath;
  final String? actionUrl;
  final String? actionLabel;
  final bool isPinned;
  final DateTime? expiresAt;
  final String authorId;
  final String? authorName;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AnnouncementModel({
    required this.id,
    required this.title,
    required this.body,
    this.category = 'general',
    this.visibility = 'public',
    this.district,
    this.districtId,
    this.imagePath,
    this.actionUrl,
    this.actionLabel,
    this.isPinned = false,
    this.expiresAt,
    required this.authorId,
    this.authorName,
    this.createdAt,
    this.updatedAt,
  });

  bool get isExpired => expiresAt != null && expiresAt!.isBefore(DateTime.now());
  bool get isStatewide => district == null || district!.trim().isEmpty;

  String get formattedCreatedAt =>
      createdAt != null ? DateFormat('dd MMM yyyy').format(createdAt!) : '';

  String get formattedExpiresAt =>
      expiresAt != null ? DateFormat('dd MMM yyyy').format(expiresAt!) : 'No expiry';

  factory AnnouncementModel.fromMap(Map<String, dynamic> map) {
    final profileMap = map['profiles'] as Map<String, dynamic>?;
    return AnnouncementModel(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      category: map['category'] as String? ?? 'general',
      visibility: map['visibility'] as String? ?? 'public',
      district: map['district'] as String?,
      districtId: map['district_id'] as String?,
      imagePath: map['image_path'] as String?,
      actionUrl: map['action_url'] as String?,
      actionLabel: map['action_label'] as String?,
      isPinned: map['is_pinned'] as bool? ?? false,
      expiresAt: map['expires_at'] != null ? DateTime.tryParse(map['expires_at'] as String) : null,
      authorId: map['author_id'] as String? ?? '',
      authorName: profileMap?['full_name'] as String? ?? map['author_name'] as String?,
      createdAt: map['created_at'] != null ? DateTime.tryParse(map['created_at'] as String) : null,
      updatedAt: map['updated_at'] != null ? DateTime.tryParse(map['updated_at'] as String) : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id.isNotEmpty && !id.startsWith('demo-')) 'id': id,
      'title': title.trim(),
      'body': body.trim(),
      'category': category,
      'visibility': visibility,
      'district': (district == null || district!.trim().isEmpty || district == 'All Odisha')
          ? null
          : district!.trim(),
      if (districtId != null) 'district_id': districtId,
      'image_path': imagePath?.trim().isEmpty == true ? null : imagePath?.trim(),
      'action_url': actionUrl?.trim().isEmpty == true ? null : actionUrl?.trim(),
      'action_label': actionLabel?.trim().isEmpty == true ? null : actionLabel?.trim(),
      'is_pinned': isPinned,
      'expires_at': expiresAt?.toUtc().toIso8601String(),
      'author_id': authorId,
    };
  }

  AnnouncementModel copyWith({
    String? id,
    String? title,
    String? body,
    String? category,
    String? visibility,
    String? district,
    bool clearDistrict = false,
    String? districtId,
    String? imagePath,
    bool clearImagePath = false,
    String? actionUrl,
    String? actionLabel,
    bool? isPinned,
    DateTime? expiresAt,
    bool clearExpiresAt = false,
    String? authorId,
    String? authorName,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AnnouncementModel(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      category: category ?? this.category,
      visibility: visibility ?? this.visibility,
      district: clearDistrict ? null : (district ?? this.district),
      districtId: clearDistrict ? null : (districtId ?? this.districtId),
      imagePath: clearImagePath ? null : (imagePath ?? this.imagePath),
      actionUrl: actionUrl ?? this.actionUrl,
      actionLabel: actionLabel ?? this.actionLabel,
      isPinned: isPinned ?? this.isPinned,
      expiresAt: clearExpiresAt ? null : (expiresAt ?? this.expiresAt),
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
