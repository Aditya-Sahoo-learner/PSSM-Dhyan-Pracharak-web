// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - MATERIAL & LITERATURE MODEL
// ==============================================================================
//
// What this file does:
// Represents meditation literature, books, pamphlets, banners, and outreach
// materials distributed across Odisha Kendras.
//
// Why it is needed:
// Provides type-safe material definitions, categories, language tags, and
// threshold levels for low-stock alerting.
//
// Who can edit this:
// - Safe to add display helper labels or tweak demo materials.
// - Database schema requires exact category keys: books, pamphlets, caps,
//   posters, banners, audio_video, other.
// ==============================================================================

class MaterialModel {
  final String id;
  final String name;
  final String category;
  final String language;
  final String unitOfMeasure;
  final int minimumStockLevel;
  final String? description;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Categories
  static const String categoryBooks = 'books';
  static const String categoryPamphlets = 'pamphlets';
  static const String categoryCaps = 'caps';
  static const String categoryPosters = 'posters';
  static const String categoryBanners = 'banners';
  static const String categoryAudioVideo = 'audio_video';
  static const String categoryOther = 'other';

  static const List<String> allCategories = [
    categoryBooks,
    categoryPamphlets,
    categoryCaps,
    categoryPosters,
    categoryBanners,
    categoryAudioVideo,
    categoryOther,
  ];

  // Units of measure
  static const String unitPieces = 'pieces';
  static const String unitBundles = 'bundles';
  static const String unitBoxes = 'boxes';
  static const String unitSets = 'sets';
  static const String unitRolls = 'rolls';

  static const List<String> allUnits = [
    unitPieces,
    unitBundles,
    unitBoxes,
    unitSets,
    unitRolls,
  ];

  // Languages
  static const String langOdia = 'odia';
  static const String langHindi = 'hindi';
  static const String langEnglish = 'english';
  static const String langMultilingual = 'multilingual';
  static const String langNone = 'none';

  static const List<String> allLanguages = [
    langOdia,
    langHindi,
    langEnglish,
    langMultilingual,
    langNone,
  ];

  const MaterialModel({
    required this.id,
    required this.name,
    required this.category,
    required this.language,
    required this.unitOfMeasure,
    this.minimumStockLevel = 50,
    this.description,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Category label in Odia & English
  String get categoryLabel {
    switch (category) {
      case categoryBooks:
        return 'Books (ପୁସ୍ତକ)';
      case categoryPamphlets:
        return 'Pamphlets (ଲିଫ୍‌ଲେଟ୍ / ପତ୍ରିକା)';
      case categoryCaps:
        return 'Pyramid Caps (ଧ୍ୟାନ ଟୋପି)';
      case categoryPosters:
        return 'Posters (ପୋଷ୍ଟର)';
      case categoryBanners:
        return 'Banners (ବ୍ୟାନର)';
      case categoryAudioVideo:
        return 'Audio/Video (ଅଡିଓ / ଭିଡିଓ)';
      case categoryOther:
      default:
        return 'Other Material (ଅନ୍ୟାନ୍ୟ)';
    }
  }

  /// Unit label in Odia & English
  String get unitLabel {
    switch (unitOfMeasure) {
      case unitPieces:
        return 'Pieces (ଖଣ୍ଡ)';
      case unitBundles:
        return 'Bundles (ବିଡ଼ା - 100 pcs)';
      case unitBoxes:
        return 'Boxes (ବାକ୍ସ)';
      case unitSets:
        return 'Sets (ସେଟ୍)';
      case unitRolls:
        return 'Rolls (ରୋଲ୍)';
      default:
        return unitOfMeasure;
    }
  }

  /// Language label in Odia & English
  String get languageLabel {
    switch (language) {
      case langOdia:
        return 'Odia (ଓଡ଼ିଆ)';
      case langHindi:
        return 'Hindi (हिन्दी)';
      case langEnglish:
        return 'English';
      case langMultilingual:
        return 'Multilingual (ବହୁଭାଷୀ)';
      case langNone:
      default:
        return 'General / None';
    }
  }

  factory MaterialModel.fromMap(Map<String, dynamic> map) {
    return MaterialModel(
      id: map['id'] as String,
      name: map['name'] as String,
      category: map['category'] as String? ?? categoryOther,
      language: map['language'] as String? ?? langOdia,
      unitOfMeasure: map['unit_of_measure'] as String? ?? unitPieces,
      minimumStockLevel: (map['minimum_stock_level'] as num?)?.toInt() ?? 50,
      description: map['description'] as String?,
      isActive: map['is_active'] as bool? ?? true,
      createdAt: map['created_at'] != null ? DateTime.parse(map['created_at'] as String) : DateTime.now(),
      updatedAt: map['updated_at'] != null ? DateTime.parse(map['updated_at'] as String) : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'language': language,
      'unit_of_measure': unitOfMeasure,
      'minimum_stock_level': minimumStockLevel,
      'description': description,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  MaterialModel copyWith({
    String? id,
    String? name,
    String? category,
    String? language,
    String? unitOfMeasure,
    int? minimumStockLevel,
    String? description,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MaterialModel(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      language: language ?? this.language,
      unitOfMeasure: unitOfMeasure ?? this.unitOfMeasure,
      minimumStockLevel: minimumStockLevel ?? this.minimumStockLevel,
      description: description ?? this.description,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// High quality baseline demo materials
  static List<MaterialModel> demoMaterials() {
    return [
      MaterialModel(
        id: 'mat-001',
        name: 'Dhyana O Manava Jeevana (ଧ୍ୟାନ ଓ ମାନବ ଜୀବନ)',
        category: categoryBooks,
        language: langOdia,
        unitOfMeasure: unitPieces,
        minimumStockLevel: 50,
        description: 'Core introductory book by Brahmarshi Patriji translated into Odia.',
        isActive: true,
        createdAt: DateTime.now().subtract(const Duration(days: 60)),
        updatedAt: DateTime.now().subtract(const Duration(days: 60)),
      ),
      MaterialModel(
        id: 'mat-002',
        name: 'Anapanasati Meditation Leaflet (ଆନାପାନସତି ପତ୍ରିକା)',
        category: categoryPamphlets,
        language: langOdia,
        unitOfMeasure: unitBundles,
        minimumStockLevel: 20, // 20 bundles = 2000 pcs
        description: 'Foldable 4-page guide for first-time meditators at public outreach camps.',
        isActive: true,
        createdAt: DateTime.now().subtract(const Duration(days: 45)),
        updatedAt: DateTime.now().subtract(const Duration(days: 45)),
      ),
      MaterialModel(
        id: 'mat-003',
        name: 'Pyramid Meditation Cap - 51° 51\' (ପିରାମିଡ୍ ଟୋପି)',
        category: categoryCaps,
        language: langNone,
        unitOfMeasure: unitPieces,
        minimumStockLevel: 30,
        description: 'Handmade copper-wire pyramid head cap for focused meditation.',
        isActive: true,
        createdAt: DateTime.now().subtract(const Duration(days: 30)),
        updatedAt: DateTime.now().subtract(const Duration(days: 30)),
      ),
      MaterialModel(
        id: 'mat-004',
        name: 'Vegetarianism is Spiritual - Poster (ଶାକାହାର ହିଁ ଧର୍ମ)',
        category: categoryPosters,
        language: langOdia,
        unitOfMeasure: unitPieces,
        minimumStockLevel: 25,
        description: 'Large laminated poster for Dhyana Kendra walls and school rallies.',
        isActive: true,
        createdAt: DateTime.now().subtract(const Duration(days: 20)),
        updatedAt: DateTime.now().subtract(const Duration(days: 20)),
      ),
      MaterialModel(
        id: 'mat-005',
        name: 'PSSM Odisha Kendra Welcome Flex Banner 6x3 ft',
        category: categoryBanners,
        language: langMultilingual,
        unitOfMeasure: unitPieces,
        minimumStockLevel: 10,
        description: 'Weatherproof flex banner with eyelets for center entrance.',
        isActive: true,
        createdAt: DateTime.now().subtract(const Duration(days: 15)),
        updatedAt: DateTime.now().subtract(const Duration(days: 15)),
      ),
    ];
  }
}

