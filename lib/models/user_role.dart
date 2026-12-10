// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - USER ROLES & ACCESS LEVELS
// ==============================================================================
//
// What this file does:
// Defines the 4 user types in PSSM Odisha, their English & Odia names,
// and what each person is allowed to do inside the platform.
//
// Why it is needed:
// Crucial for privacy and district autonomy:
// - State Admins: oversee the entire state of Odisha (all 30 districts).
// - District Coordinators: manage Kendras and volunteers in their own district only.
// - Center In-charges: manage operations and meditation hours for their specific Kendra.
// - Masters / Volunteers: submit and view only their own field prachar reports.
//
// Who can edit this:
// Safe to customize English display names (`displayName`) and Odia labels (`odiaLabel`).
// Do NOT change or delete the enum values (`stateAdmin`, `districtCoordinator`, etc.)
// without technical help, as database security policies depend on these exact codes.
// ==============================================================================

enum UserRole {
  stateAdmin,
  districtCoordinator,
  centerInCharge,
  volunteerMaster;

  static const UserRole centerIncharge = UserRole.centerInCharge;
  static const UserRole masterVolunteer = UserRole.volunteerMaster;
  static const UserRole districtLead = UserRole.districtCoordinator;

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] English Display Names
  // ---------------------------------------------------------------------------
  // The official English title displayed on user profile cards:
  String get displayName {
    switch (this) {
      case UserRole.stateAdmin:
        return 'State Admin';
      case UserRole.districtCoordinator:
        return 'District Lead';
      case UserRole.centerInCharge:
        return 'Centre In-charge';
      case UserRole.volunteerMaster:
        return 'Master / Volunteer';
    }
  }

  /// Convenient shorthand alias for displayName:
  String get label => displayName;

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Odia Language Labels (ଓଡ଼ିଆ ନାମ)
  // ---------------------------------------------------------------------------
  // Shown alongside the English role for local accessibility across Odisha:
  String get odiaLabel {
    switch (this) {
      case UserRole.stateAdmin:
        return 'ରାଜ୍ୟ ପ୍ରଶାସକ (Rajya)';
      case UserRole.districtCoordinator:
        return 'ଜିଲ୍ଲା ସଂଯୋଜକ (Jilla)';
      case UserRole.centerInCharge:
        return 'କେନ୍ଦ୍ର ପ୍ରଭାରୀ (Kendra)';
      case UserRole.volunteerMaster:
        return 'ଧ୍ୟାନ ପ୍ରଚାରକ (Pracharak)';
    }
  }

  // ---------------------------------------------------------------------------
  // [CUSTOMIZE HERE] Plain-English Role Explanations
  // ---------------------------------------------------------------------------
  // Explains what each role is responsible for:
  String get description {
    switch (this) {
      case UserRole.stateAdmin:
        return 'Full access to all districts, centers, approvals, and analytics.';
      case UserRole.districtCoordinator:
        return 'Manages centers, masters, and prachar within the assigned district.';
      case UserRole.centerInCharge:
        return 'Manages operations, daily meditation, and records of the assigned Kendra.';
      case UserRole.volunteerMaster:
        return 'Conducts meditation sessions and submits personal prachar reports.';
    }
  }

  // ---------------------------------------------------------------------------
  // DEVELOPER AREA - Change carefully!
  // ---------------------------------------------------------------------------
  // Purpose: Permission checks controlling which screens a user may open.
  // Effect of changing: Giving extra permissions here can expose sensitive admin
  // queues or private coordinator records to regular volunteers.
  bool get canAccessAdminPanel => this == UserRole.stateAdmin;
  bool get canApproveReports => this == UserRole.stateAdmin || this == UserRole.districtCoordinator;
  bool get canManageCenters => this == UserRole.stateAdmin || this == UserRole.districtCoordinator;
  bool get canApproveCenterIncharges => this == UserRole.stateAdmin || this == UserRole.districtCoordinator;

  /// Database string key used in PostgreSQL `profiles.role` column:
  String toDatabaseValue() {
    switch (this) {
      case UserRole.stateAdmin:
        return 'state_admin';
      case UserRole.districtCoordinator:
        return 'district_coordinator';
      case UserRole.centerInCharge:
        return 'center_incharge';
      case UserRole.volunteerMaster:
        return 'master_volunteer';
    }
  }

  /// Helper converting database role strings into standard UserRole types.
  /// Returns null if the user has no appointed role (unapproved account):
  static UserRole? fromString(String? role) {
    if (role == null || role.trim().isEmpty) return null;
    switch (role.toLowerCase().trim()) {
      case 'state_admin':
      case 'stateadmin':
      case 'admin':
        return UserRole.stateAdmin;
      case 'district_coordinator':
      case 'districtcoordinator':
      case 'district_lead':
      case 'districtlead':
      case 'coordinator':
      case 'lead':
        return UserRole.districtCoordinator;
      case 'center_incharge':
      case 'center_in_charge':
      case 'centre_incharge':
      case 'centre_in_charge':
      case 'centerincharge':
      case 'centreincharge':
      case 'center_head':
      case 'centre_head':
        return UserRole.centerInCharge;
      case 'master_volunteer':
      case 'volunteer':
      case 'master':
      case 'volunteer_master':
        return UserRole.volunteerMaster;
      default:
        return null;
    }
  }
}
