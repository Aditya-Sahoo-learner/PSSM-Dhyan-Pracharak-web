// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - DHYANA KENDRA / CENTER DOMAIN MODEL
// ==============================================================================
//
// What this file does:
// Defines the data structure for a Dhyana Kendra, Meditation Hall, or Pyramid
// center across the 30 districts of Odisha.
//
// Translates rows from the Supabase `centers` table into a structured, type-safe
// Dart object used across the Centers directory, search filter, and center edit forms.
// ==============================================================================

import '../core/constants/app_constants.dart';

class CenterModel {
  final String id;
  final String name;
  final String? code;
  final String district;
  final String? districtId;
  final String? block;
  final String? villageOrCity;
  final String? address;
  final String? pinCode;
  final String? contactPerson;
  final String? contactNumber;
  final String? email;
  final String? mapUrl;
  final String centerType;
  final int seatingCapacity;
  final String? openingTime;
  final String? closingTime;
  final String? regularMeditationDays;
  final String meditationTimings;
  final String? inchargeId;
  final String? inchargeName;
  final String status;
  final String? photoUrl;
  final double? latitude;
  final double? longitude;
  final String? description;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CenterModel({
    required this.id,
    required this.name,
    this.code,
    required this.district,
    this.districtId,
    this.block,
    this.villageOrCity,
    this.address,
    this.pinCode,
    this.contactPerson,
    this.contactNumber,
    this.email,
    this.mapUrl,
    this.centerType = 'Pyramid Kendra',
    this.seatingCapacity = 50,
    this.openingTime,
    this.closingTime,
    this.regularMeditationDays,
    this.meditationTimings = '6:00 AM & 6:00 PM',
    this.inchargeId,
    this.inchargeName,
    this.status = AppConstants.statusActive,
    this.photoUrl,
    this.latitude,
    this.longitude,
    this.description,
    this.notes,
    this.createdAt,
    this.updatedAt,
  });

  /// True if the center is currently open and hosting daily meditations
  bool get isActive => status == AppConstants.statusActive;

  /// True if the center is in the process of building its pyramid structure
  bool get isUnderConstruction => status == AppConstants.statusUnderConstruction;

  /// True if this center currently has an assigned Center In-Charge
  bool get hasIncharge => inchargeId != null && inchargeId!.trim().isNotEmpty;

  /// Converts a Supabase database row map into a typed CenterModel object
  factory CenterModel.fromMap(Map<String, dynamic> map) {
    return CenterModel(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? 'Unnamed Kendra',
      code: map['code'] as String?,
      district: map['district'] as String? ?? 'Khordha (Bhubaneswar)',
      districtId: map['district_id'] as String?,
      block: map['block'] as String?,
      villageOrCity: map['village_or_city'] as String?,
      address: map['address'] as String?,
      pinCode: map['pin_code'] as String?,
      contactPerson: map['contact_person'] as String?,
      contactNumber: map['contact_number'] as String?,
      email: map['email'] as String?,
      mapUrl: map['map_url'] as String?,
      centerType: map['center_type'] as String? ?? 'Pyramid Kendra',
      seatingCapacity: (map['seating_capacity'] as num?)?.toInt() ?? 50,
      openingTime: map['opening_time'] as String? ?? '05:30',
      closingTime: map['closing_time'] as String? ?? '20:30',
      regularMeditationDays: map['regular_meditation_days'] as String? ?? 'Daily (ପ୍ରତିଦିନ)',
      meditationTimings: map['meditation_timings'] as String? ?? '6:00 AM & 6:00 PM',
      inchargeId: map['incharge_id'] as String?,
      inchargeName: map['incharge_name'] as String? ?? (map['profiles'] != null ? map['profiles']['full_name'] as String? : null),
      status: map['status'] as String? ?? AppConstants.statusActive,
      photoUrl: map['photo_url'] as String?,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      description: map['description'] as String?,
      notes: map['notes'] as String?,
      createdAt: map['created_at'] != null ? DateTime.tryParse(map['created_at'] as String) : null,
      updatedAt: map['updated_at'] != null ? DateTime.tryParse(map['updated_at'] as String) : null,
    );
  }

  /// Converts this CenterModel into a database JSON map for inserting or updating in Supabase
  Map<String, dynamic> toMap() {
    return {
      if (id.isNotEmpty && !id.startsWith('demo-')) 'id': id,
      'name': name.trim(),
      if (code != null && code!.trim().isNotEmpty) 'code': code!.trim().toUpperCase(),
      'district': district.trim(),
      if (districtId != null && districtId!.trim().isNotEmpty) 'district_id': districtId,
      'block': block?.trim().isEmpty == true ? null : block?.trim(),
      'village_or_city': villageOrCity?.trim().isEmpty == true ? null : villageOrCity?.trim(),
      'address': address?.trim().isEmpty == true ? null : address?.trim(),
      'pin_code': pinCode?.trim().isEmpty == true ? null : pinCode?.trim(),
      'contact_person': contactPerson?.trim().isEmpty == true ? null : contactPerson?.trim(),
      'contact_number': contactNumber?.trim().isEmpty == true ? null : contactNumber?.trim(),
      'email': email?.trim().isEmpty == true ? null : email?.trim(),
      'map_url': mapUrl?.trim().isEmpty == true ? null : mapUrl?.trim(),
      'center_type': centerType,
      'seating_capacity': seatingCapacity,
      'opening_time': openingTime,
      'closing_time': closingTime,
      'regular_meditation_days': regularMeditationDays,
      'meditation_timings': meditationTimings.trim(),
      'incharge_id': inchargeId,
      'status': status,
      'photo_url': photoUrl,
      'latitude': latitude,
      'longitude': longitude,
      'description': description?.trim().isEmpty == true ? null : description?.trim(),
      'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
    };
  }

  CenterModel copyWith({
    String? id,
    String? name,
    String? code,
    String? district,
    String? districtId,
    String? block,
    String? villageOrCity,
    String? address,
    String? pinCode,
    String? contactPerson,
    String? contactNumber,
    String? email,
    String? mapUrl,
    String? centerType,
    int? seatingCapacity,
    String? openingTime,
    String? closingTime,
    String? regularMeditationDays,
    String? meditationTimings,
    String? inchargeId,
    String? inchargeName,
    bool clearIncharge = false,
    String? status,
    String? photoUrl,
    double? latitude,
    double? longitude,
    String? description,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CenterModel(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      district: district ?? this.district,
      districtId: districtId ?? this.districtId,
      block: block ?? this.block,
      villageOrCity: villageOrCity ?? this.villageOrCity,
      address: address ?? this.address,
      pinCode: pinCode ?? this.pinCode,
      contactPerson: contactPerson ?? this.contactPerson,
      contactNumber: contactNumber ?? this.contactNumber,
      email: email ?? this.email,
      mapUrl: mapUrl ?? this.mapUrl,
      centerType: centerType ?? this.centerType,
      seatingCapacity: seatingCapacity ?? this.seatingCapacity,
      openingTime: openingTime ?? this.openingTime,
      closingTime: closingTime ?? this.closingTime,
      regularMeditationDays: regularMeditationDays ?? this.regularMeditationDays,
      meditationTimings: meditationTimings ?? this.meditationTimings,
      inchargeId: clearIncharge ? null : (inchargeId ?? this.inchargeId),
      inchargeName: clearIncharge ? null : (inchargeName ?? this.inchargeName),
      status: status ?? this.status,
      photoUrl: photoUrl ?? this.photoUrl,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      description: description ?? this.description,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // ---------------------------------------------------------------------------
  // Realistic Mock Centers for Demo Mode & Offline Previews
  // ---------------------------------------------------------------------------
  static List<CenterModel> demoCenters() {
    return [
      const CenterModel(
        id: 'demo-center-001',
        name: 'Maha Pyramid Dhyana Kendra',
        code: 'KHO-001',
        district: 'Khordha (Bhubaneswar)',
        districtId: 'dist-019',
        block: 'Bhubaneswar Sadar',
        villageOrCity: 'Patia, Bhubaneswar',
        address: 'Plot 42, Near KIIT Square, Patia, Bhubaneswar',
        pinCode: '751024',
        contactPerson: 'Sunita Pattnaik',
        contactNumber: '+91 94371 44556',
        email: 'patia.kendra@pssm-odisha.org',
        mapUrl: 'https://maps.google.com/?q=20.3541,85.8184',
        centerType: 'Permanent Meditation Center',
        seatingCapacity: 120,
        openingTime: '05:00',
        closingTime: '21:00',
        regularMeditationDays: 'Daily (ପ୍ରତିଦିନ)',
        meditationTimings: '5:30 AM & 6:30 PM',
        inchargeId: 'demo-incharge-001',
        inchargeName: 'Sunita Pattnaik',
        status: 'active',
        description: 'Flagship pyramid center with high-energy copper cap and daily anapanasati classes.',
        notes: 'Main pyramid hall with 51x51 energy copper cap.',
      ),
      const CenterModel(
        id: 'demo-center-002',
        name: 'Mahanadi Maitreya Dhyana Kendra',
        code: 'CTC-001',
        district: 'Cuttack',
        districtId: 'dist-007',
        block: 'Barabati',
        villageOrCity: 'Ring Road, Cuttack',
        address: 'Near Chahata Ghat, Ring Road, Cuttack',
        pinCode: '753008',
        contactPerson: 'Manasmita Sahoo',
        contactNumber: '+91 98610 22334',
        email: 'cuttack.kendra@pssm-odisha.org',
        mapUrl: 'https://maps.google.com/?q=20.4625,85.8828',
        centerType: 'Permanent Meditation Center',
        seatingCapacity: 60,
        openingTime: '05:30',
        closingTime: '20:30',
        regularMeditationDays: 'Daily (ପ୍ରତିଦିନ)',
        meditationTimings: '6:00 AM & 6:00 PM',
        inchargeId: 'demo-incharge-002',
        inchargeName: 'Manasmita Sahoo',
        status: 'active',
        description: 'Peaceful riverside meditation retreat hall along the Mahanadi bank.',
        notes: 'Peaceful riverside morning sadhana center.',
      ),
      const CenterModel(
        id: 'demo-center-003',
        name: 'Jagannath Dhyana Dham',
        code: 'PRI-001',
        district: 'Puri',
        districtId: 'dist-026',
        block: 'Puri Sadar',
        villageOrCity: 'VIP Road, Puri',
        address: 'Near Ramachandi Temple Road, Puri',
        pinCode: '752002',
        contactPerson: 'Sri Manoj Kumar Panda',
        contactNumber: '+91 94372 99881',
        email: 'puri.kendra@pssm-odisha.org',
        mapUrl: 'https://maps.google.com/?q=19.8135,85.8312',
        centerType: 'Permanent Meditation Center',
        seatingCapacity: 90,
        openingTime: '05:00',
        closingTime: '21:30',
        regularMeditationDays: 'Daily (ପ୍ରତିଦିନ)',
        meditationTimings: '5:00 AM & 7:00 PM',
        inchargeId: null,
        status: 'under_construction',
        description: 'Under-construction pyramid hall near the sacred coast of Puri.',
        notes: 'Pyramid roof installation underway. Opening scheduled next full moon.',
      ),
      const CenterModel(
        id: 'demo-center-004',
        name: 'Rourkela Steel City Pyramid',
        code: 'SNG-001',
        district: 'Sundargarh',
        districtId: 'dist-030',
        block: 'Rourkela Urban',
        villageOrCity: 'Sector 5, Rourkela',
        address: 'Community Center Complex, Sector 5, Rourkela',
        pinCode: '769002',
        contactPerson: 'Bikash Mohapatra',
        contactNumber: '+91 94370 55667',
        email: 'rourkela@pssm-odisha.org',
        mapUrl: 'https://maps.google.com/?q=22.2604,84.8536',
        centerType: 'Community Meditation Space',
        seatingCapacity: 35,
        openingTime: '06:00',
        closingTime: '20:00',
        regularMeditationDays: 'Mon, Wed, Fri, Sun',
        meditationTimings: '6:30 AM & 6:30 PM',
        inchargeId: null,
        status: 'active',
        description: 'Community dhyana hall serving steel plant township families and youth.',
        notes: 'Conducts weekly youth and vegetarian awareness camps.',
      ),
      const CenterModel(
        id: 'demo-center-005',
        name: 'Koraput Hilltop Meditation Hall',
        code: 'KPT-001',
        district: 'Koraput',
        districtId: 'dist-020',
        block: 'Jeypore',
        villageOrCity: 'Jeypore Town',
        address: 'Old Post Office Lane, Jeypore, Koraput',
        pinCode: '764001',
        contactPerson: 'Smt. Anita Pradhan',
        contactNumber: '+91 94370 77889',
        email: 'koraput@pssm-odisha.org',
        mapUrl: null,
        centerType: 'Temporary Meditation Center',
        seatingCapacity: 45,
        openingTime: '06:00',
        closingTime: '19:00',
        regularMeditationDays: 'Weekends (ଶନି ଓ ରବିବାର)',
        meditationTimings: '6:00 AM & 5:30 PM',
        inchargeId: null,
        status: 'inactive',
        description: 'Hill valley hall temporarily paused for building renovation.',
        notes: 'Temporarily closed for renovation.',
      ),
    ];
  }
}
