// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - DHYANA KENDRA / CENTER DOMAIN MODEL
// ==============================================================================
//
// What this file does:
// Defines the data structure for a Dhyana Kendra, Meditation Hall, or Pyramid
// center across the 30 districts of Odisha.
//
// Why it is needed:
// Translates raw rows from the Supabase `centers` table into a structured, type-safe
// Dart object used across the Centers directory, search filter, and center edit forms.
//
// Who can edit this:
// Safe to adjust mock demo centers in the `demoCenters` list below.
// Do NOT rename property names without developer help.
// ==============================================================================

import '../core/constants/app_constants.dart';

class CenterModel {
  final String id;
  final String name;
  final String district;
  final String? block;
  final String? villageOrCity;
  final String? address;
  final String? mapUrl;
  final String centerType;
  final int seatingCapacity;
  final String meditationTimings;
  final String? inchargeId;
  final String status;
  final String? photoUrl;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CenterModel({
    required this.id,
    required this.name,
    required this.district,
    this.block,
    this.villageOrCity,
    this.address,
    this.mapUrl,
    this.centerType = 'Pyramid Kendra',
    this.seatingCapacity = 50,
    this.meditationTimings = '6:00 AM & 6:00 PM',
    this.inchargeId,
    this.status = AppConstants.statusActive,
    this.photoUrl,
    this.notes,
    this.createdAt,
    this.updatedAt,
  });

  /// True if the center is currently open and hosting daily meditations
  bool get isActive => status == AppConstants.statusActive;

  /// True if the center is in the process of building its pyramid structure
  bool get isUnderConstruction => status == AppConstants.statusUnderConstruction;

  /// Converts a Supabase database row map into a typed CenterModel object
  factory CenterModel.fromMap(Map<String, dynamic> map) {
    return CenterModel(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? 'Unnamed Kendra',
      district: map['district'] as String? ?? 'Khordha (Bhubaneswar)',
      block: map['block'] as String?,
      villageOrCity: map['village_or_city'] as String?,
      address: map['address'] as String?,
      mapUrl: map['map_url'] as String?,
      centerType: map['center_type'] as String? ?? 'Pyramid Kendra',
      seatingCapacity: (map['seating_capacity'] as num?)?.toInt() ?? 50,
      meditationTimings: map['meditation_timings'] as String? ?? '6:00 AM & 6:00 PM',
      inchargeId: map['incharge_id'] as String?,
      status: map['status'] as String? ?? AppConstants.statusActive,
      photoUrl: map['photo_url'] as String?,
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
      'district': district.trim(),
      'block': block?.trim().isEmpty == true ? null : block?.trim(),
      'village_or_city': villageOrCity?.trim().isEmpty == true ? null : villageOrCity?.trim(),
      'address': address?.trim().isEmpty == true ? null : address?.trim(),
      'map_url': mapUrl?.trim().isEmpty == true ? null : mapUrl?.trim(),
      'center_type': centerType,
      'seating_capacity': seatingCapacity,
      'meditation_timings': meditationTimings.trim(),
      'incharge_id': inchargeId,
      'status': status,
      'photo_url': photoUrl,
      'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
    };
  }

  CenterModel copyWith({
    String? id,
    String? name,
    String? district,
    String? block,
    String? villageOrCity,
    String? address,
    String? mapUrl,
    String? centerType,
    int? seatingCapacity,
    String? meditationTimings,
    String? inchargeId,
    String? status,
    String? photoUrl,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CenterModel(
      id: id ?? this.id,
      name: name ?? this.name,
      district: district ?? this.district,
      block: block ?? this.block,
      villageOrCity: villageOrCity ?? this.villageOrCity,
      address: address ?? this.address,
      mapUrl: mapUrl ?? this.mapUrl,
      centerType: centerType ?? this.centerType,
      seatingCapacity: seatingCapacity ?? this.seatingCapacity,
      meditationTimings: meditationTimings ?? this.meditationTimings,
      inchargeId: inchargeId ?? this.inchargeId,
      status: status ?? this.status,
      photoUrl: photoUrl ?? this.photoUrl,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Realistic Mock Centers for Demo Mode & Offline Previews
  // ---------------------------------------------------------------------------
  // These records are only used when Supabase credentials are not yet configured.
  // Never mixed with live database records.
  static List<CenterModel> demoCenters() {
    return [
      const CenterModel(
        id: 'demo-center-001',
        name: 'Maha Pyramid Dhyana Kendra',
        district: 'Khordha (Bhubaneswar)',
        block: 'Bhubaneswar Sadar',
        villageOrCity: 'Patia, Bhubaneswar',
        address: 'Plot 42, Near KIIT Square, Patia, Bhubaneswar',
        mapUrl: 'https://maps.google.com/?q=20.3541,85.8184',
        centerType: 'Pyramid Kendra',
        seatingCapacity: 120,
        meditationTimings: '5:30 AM & 6:30 PM',
        inchargeId: 'demo-incharge-001',
        status: 'active',
        notes: 'Main pyramid hall with 51x51 energy copper cap.',
      ),
      const CenterModel(
        id: 'demo-center-002',
        name: 'Mahanadi Maitreya Dhyana Kendra',
        district: 'Cuttack',
        block: 'Barabati',
        villageOrCity: 'Ring Road, Cuttack',
        address: 'Near Chahata Ghat, Ring Road, Cuttack',
        mapUrl: 'https://maps.google.com/?q=20.4625,85.8828',
        centerType: 'Dhyana Kendra',
        seatingCapacity: 60,
        meditationTimings: '6:00 AM & 6:00 PM',
        inchargeId: null,
        status: 'active',
        notes: 'Peaceful riverside morning sadhana center.',
      ),
      const CenterModel(
        id: 'demo-center-003',
        name: 'Jagannath Dhyana Dham',
        district: 'Puri',
        block: 'Puri Sadar',
        villageOrCity: 'VIP Road, Puri',
        address: 'Near Ramachandi Temple Road, Puri',
        mapUrl: 'https://maps.google.com/?q=19.8135,85.8312',
        centerType: 'Pyramid Kendra',
        seatingCapacity: 90,
        meditationTimings: '5:00 AM & 7:00 PM',
        inchargeId: null,
        status: 'under_construction',
        notes: 'Pyramid roof installation underway. Opening scheduled next full moon.',
      ),
      const CenterModel(
        id: 'demo-center-004',
        name: 'Rourkela Steel City Pyramid',
        district: 'Sundargarh',
        block: 'Rourkela Urban',
        villageOrCity: 'Sector 5, Rourkela',
        address: 'Community Center Complex, Sector 5, Rourkela',
        mapUrl: 'https://maps.google.com/?q=22.2604,84.8536',
        centerType: 'Home Dhyana Kendra',
        seatingCapacity: 35,
        meditationTimings: '6:30 AM & 6:30 PM',
        inchargeId: null,
        status: 'active',
        notes: 'Conducts weekly youth and vegetarian awareness camps.',
      ),
      const CenterModel(
        id: 'demo-center-005',
        name: 'Koraput Hilltop Meditation Hall',
        district: 'Koraput',
        block: 'Jeypore',
        villageOrCity: 'Jeypore Town',
        address: 'Old Post Office Lane, Jeypore, Koraput',
        mapUrl: null,
        centerType: 'Meditation Center',
        seatingCapacity: 45,
        meditationTimings: '6:00 AM & 5:30 PM',
        inchargeId: null,
        status: 'inactive',
        notes: 'Temporarily closed for renovation.',
      ),
    ];
  }
}

