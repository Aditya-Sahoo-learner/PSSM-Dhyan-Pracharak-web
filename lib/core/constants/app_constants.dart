// ==============================================================================
// PSSM ODISHA DHYAN PRACHARAK - APP CONSTANTS & BASIC SETTINGS
// ==============================================================================
//
// What this file does:
// Holds common text values, regional lists (like Odisha districts), and baseline
// numbers used throughout the app.
//
// Why it is needed:
// Instead of typing the app name or list of 30 districts in many different files,
// we define them once here. If you need to update a spelling, phone number, or
// name, changing it here updates it everywhere across the entire app.
//
// Who can edit this:
// Safe for non-technical team members to edit names, contact numbers, and list items.
// Do NOT change variable names (like `appName` or `odishaDistricts`) without developer help.
// ==============================================================================

abstract class AppConstants {
  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] App Identity & Text Displayed on Screens
  // ---------------------------------------------------------------------------
  // You can safely change the text inside the quotation marks:
  static const String appName = 'PSSM Odisha Dhyan Pracharak';
  static const String appShortName = 'Dhyan Pracharak';
  static const String appVersion = '1.0.0 (Core Team Pilot)';
  static const String pssmTagline = 'Pyramid Spiritual Societies Movement - Odisha';

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Materials & Literature Settings (Phase 8)
  // ---------------------------------------------------------------------------
  /// Feature flag to temporarily deactivate or re-enable the Phase 8 Materials,
  /// Literature, and Distribution module.
  /// Setting this flag to true re-enables the module (drawer navigation, dashboard
  /// widgets, routes, and services). Setting it to false safely hides all UI and
  /// redirects material routes to the dashboard.
  static const bool materialsModuleEnabled = false;

  static const String stateHqDistrict = 'State HQ';
  static const int defaultMinimumStockThreshold = 50;

  static const List<String> materialCategories = [
    'books',
    'pamphlets',
    'caps',
    'posters',
    'banners',
    'audio_video',
    'other',
  ];

  static const List<String> materialUnits = [
    'pieces',
    'bundles',
    'boxes',
    'sets',
    'rolls',
  ];

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Prachar & Outreach Activity Types
  // ---------------------------------------------------------------------------
  // Types of meditation prachar activities conducted across Odisha villages and cities:
  static const List<String> pracharActivityTypes = [
    'Village Meditation (ଗ୍ରାମ୍ୟ ଧ୍ୟାନ ପ୍ରଚାର)',
    'School Dhyana Camp (ବିଦ୍ୟାଳୟ ଧ୍ୟାନ)',
    'Full Moon Meditation (ପୂର୍ଣ୍ଣିମା ଧ୍ୟାନ)',
    'Youth Workshop (ଯୁବ କର୍ମଶାଳା)',
    'Hospital / Seva Camp (ସେବା ଶିବିର)',
    'Vegetarian Awareness Rally (ଶାକାହାର ରାଲି)',
    'Door-to-Door Prachar (ଗୃହେ ଗୃହେ ଧ୍ୟାନ)',
    'Special Retreat (ସ୍ୱତନ୍ତ୍ର ସାଧନା ଶିବିର)',
  ];

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Prachar Report Statuses
  // ---------------------------------------------------------------------------
  static const String reportDraft = 'draft';
  static const String reportSubmitted = 'submitted';
  static const String reportApproved = 'approved';
  static const String reportNeedsCorrection = 'needs_correction';
  static const String reportRejected = 'rejected';

  static const List<String> pracharStatuses = [
    reportDraft,
    reportSubmitted,
    reportApproved,
    reportNeedsCorrection,
    reportRejected,
  ];

  /// Returns friendly title for prachar report approval statuses
  static String reportStatusLabel(String status) {
    switch (status) {
      case reportDraft:
        return 'Draft (ଖସଡ଼ା)';
      case reportSubmitted:
        return 'Submitted for Review (ପଠାଯାଇଛି)';
      case reportApproved:
        return 'Approved (ଅନୁମୋଦିତ)';
      case reportNeedsCorrection:
        return 'Needs Correction (ସଂଶୋଧନ ଆବଶ୍ୟକ)';
      case reportRejected:
        return 'Rejected (ଅଗ୍ରାହ୍ୟ)';
      default:
        return status;
    }
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Field Prachar Photo Upload Rules
  // ---------------------------------------------------------------------------
  // Maximum number of evidence photos allowed per outreach report:
  static const int maxPracharPhotos = 5;

  // Maximum file size before compression (2 MB bucket limit):
  static const int maxPhotoFileSizeBytes = 2 * 1024 * 1024; // 2 MB

  // Target compressed file size (300 KB limit for fast rural 4G/2G sync):
  static const int targetCompressedPhotoBytes = 300 * 1024; // 300 KB

  // Max image dimension in pixels (maintains sharp evidence while reducing bytes):
  static const int maxPhotoDimensionPixels = 1280;

  // Allowed file extensions for field photo proofs:
  static const List<String> allowedPhotoExtensions = ['jpg', 'jpeg', 'png', 'webp'];

  // Supabase private storage bucket names:
  static const String pracharPhotosBucket = 'prachar-photos';
  static const String profilePhotosBucket = 'profile-photos';
  static const String centerPhotosBucket = 'center-photos';
  static const String eventPhotosBucket = 'event-photos';
  static const String announcementPhotosBucket = 'announcement-photos';

  // Photo limits (enforced client-side and at database level):
  static const int maxCenterPhotos = 6; // 1 primary + 5 additional
  static const int maxEventPhotos = 9; // 1 banner + 8 additional

  // Default compression quality (0-100):
  static const int defaultPhotoQuality = 80;

  // Duration in seconds for time-limited signed URLs (1 hour = 3600 seconds):
  static const int photoSignedUrlDurationSeconds = 3600;

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Event Types & Retreat Categories
  // ---------------------------------------------------------------------------
  static const List<String> eventTypes = [
    'Full Moon Meditation (ପୂର୍ଣ୍ଣିମା ଧ୍ୟାନ)',
    'State Level Mahotsav (ରାଜ୍ୟ ମହୋତ୍ସବ)',
    'District Retreat (ଜିଲ୍ଲା ଶିବିର)',
    'Master Training (ମାଷ୍ଟର୍ସ ପ୍ରଶିକ୍ଷଣ)',
    'Youth Camp (ଯୁବ ଶିବିର)',
    'Vegetarian Awareness Rally (ଶାକାହାର ଅଭିଯାନ)',
  ];

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Event Statuses
  // ---------------------------------------------------------------------------
  static const String eventScheduled = 'scheduled';
  static const String eventOngoing = 'ongoing';
  static const String eventCompleted = 'completed';
  static const String eventCancelled = 'cancelled';

  static const List<String> eventStatuses = [
    eventScheduled,
    eventOngoing,
    eventCompleted,
    eventCancelled,
  ];

  /// Returns friendly title for event statuses
  static String eventStatusLabel(String status) {
    switch (status) {
      case eventScheduled:
        return 'Scheduled (ନିର୍ଦ୍ଧାରିତ)';
      case eventOngoing:
        return 'Ongoing (ଚାଲୁଅଛି)';
      case eventCompleted:
        return 'Completed (ସମାପ୍ତ)';
      case eventCancelled:
        return 'Cancelled (ବାତିଲ)';
      default:
        return status;
    }
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Dhyana Kendra Center Types
  // ---------------------------------------------------------------------------
  // Categories of meditation centers across Odisha.
  // Safe to add, rename, or reorder inside the list:
  static const List<String> centerTypes = [
    'Permanent Meditation Center',
    'Temporary Meditation Center',
    'Community Meditation Space',
    'Other',
    'Pyramid Kendra',
    'Dhyana Kendra',
    'Home Dhyana Kendra',
    'Spiritual Library',
    'Youth Center',
  ];

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Center Operational Statuses
  // ---------------------------------------------------------------------------
  // Database status values matching PostgreSQL schema check constraint:
  static const String statusActive = 'active';
  static const String statusUnderConstruction = 'under_construction';
  static const String statusInactive = 'inactive';

  static const List<String> centerStatuses = [
    statusActive,
    statusUnderConstruction,
    statusInactive,
  ];

  /// Returns a clean human-readable title for a center status code
  static String statusLabel(String status) {
    switch (status) {
      case statusActive:
        return 'Active (କାର୍ଯ୍ୟକ୍ଷମ)';
      case statusUnderConstruction:
        return 'Under Construction (ନିର୍ମାଣାଧୀନ)';
      case statusInactive:
        return 'Inactive (ନିଷ୍କ୍ରିୟ)';
      default:
        return status;
    }
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Support & State Office Contact Details
  // ---------------------------------------------------------------------------
  // Displayed on the "Access Not Yet Approved" screen and administrative help cards.
  // Replace these placeholder contact details with real PSSM Odisha State Admin
  // support phone number and official coordinator email address:
  static const String supportEmail = 'support@pssm-odisha.org';
  static const String supportPhone = '+91 94370 12345';
  static const String stateOfficeLocation = 'Bhubaneswar, Odisha';

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] 30 Administrative Districts of Odisha
  // ---------------------------------------------------------------------------
  // Used in dropdown menus for filtering centers, field reports, and coordinators.
  // You can adjust spelling or Odia script annotations inside the quotes safely.
  static const List<String> odishaDistricts = [
    'Angul',
    'Balangir',
    'Balasore (Baleswar)',
    'Bargarh',
    'Bhadrak',
    'Boudh',
    'Cuttack',
    'Deogarh (Debagarh)',
    'Dhenkanal',
    'Gajapati',
    'Ganjam',
    'Jagatsinghpur',
    'Jajpur',
    'Jharsuguda',
    'Kalahandi',
    'Kandhamal',
    'Kendrapara',
    'Kendujhar (Keonjhar)',
    'Khordha (Bhubaneswar)',
    'Koraput',
    'Malkangiri',
    'Mayurbhanj',
    'Nabarangpur',
    'Nayagarh',
    'Nuapada',
    'Puri',
    'Rayagada',
    'Sambalpur',
    'Subarnapur (Sonepur)',
    'Sundargarh',
  ];

  // ---------------------------------------------------------------------------
  // DEVELOPER AREA - Change carefully!
  // ---------------------------------------------------------------------------
  // Purpose: Touch sizes and network timeout duration.
  // Effect of changing:
  // - Reducing minTouchTargetSize makes buttons hard to tap for elderly volunteers.
  // - Reducing networkTimeout causes errors on slow 2G/3G mobile networks in rural areas.
  static const double minTouchTargetSize = 48.0;
  static const Duration networkTimeout = Duration(seconds: 15);
}
