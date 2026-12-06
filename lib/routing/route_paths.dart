// ==============================================================================
// PSSM ODISHA COORDINATOR HUB - URL ROUTE PATHS
// ==============================================================================
//
// What this file does:
// Defines the web browser URL paths for every screen in the application
// (e.g. `/centers` for Dhyana Kendras, `/prachar` for Field Reports).
//
// Why it is needed:
// Because this app is a Progressive Web App (PWA), users can bookmark URLs,
// share links to specific Kendras, or use the browser back/forward buttons.
//
// Who can edit this:
// Safe to inspect. Do NOT change path strings without developer help because
// deep links and server redirect rules rely on these exact paths.
// ==============================================================================

abstract class RoutePaths {
  static const String splash = '/splash'; // Startup loading screen
  static const String login = '/login'; // Sign In screen (Email or Mobile + Password)
  static const String signup = '/signup'; // Role-based Sign Up screen
  static const String dashboard = '/'; // Main coordinator dashboard (homepage)
  static const String centers = '/centers'; // Dhyana Kendras directory
  static const String centerDetail = '/centers/detail'; // Kendra detail and photo gallery
  static const String addCenter = '/centers/new'; // Register a new Dhyana Kendra
  static const String editCenter = '/centers/edit'; // Edit an existing Kendra
  static const String prachar = '/prachar'; // Meditation prachar & activity reports
  static const String addPrachar = '/prachar/new'; // Submit a new field activity report
  static const String editPrachar = '/prachar/edit'; // Edit a draft or returned report
  static const String events = '/events'; // Events, workshops, and retreats
  static const String eventDetail = '/events/detail'; // Event detail and photo gallery
  static const String addEvent = '/events/new'; // Schedule a new meditation event
  static const String editEvent = '/events/edit'; // Edit an existing event
  static const String people = '/people'; // Directory of Masters and Volunteers
  static const String profile = '/profile'; // My Profile screen (edit personal details)
  static const String idCard = '/id-card'; // My PSSM ID Card (Digital Member Identity)
  static const String unapproved = '/unapproved'; // Access not yet approved screen
  static const String restricted = '/restricted'; // Unauthorized access attempt page
  static const String configMissing = '/config-missing'; // Missing backend configuration screen (release mode)
  static const String join = '/join'; // Public "Join PSSM Odisha" interest registration (no sign-in required)
  static const String admin = '/admin'; // State Admin approval queue
  static const String adminUsers = '/admin/users'; // State Admin user management & coordinator onboarding
  static const String adminApplications = '/admin/applications'; // Core-team public applications review
  static const String adminDistrictLeads = '/admin/district-leads'; // State Admin District Lead management console
  static const String districtLeadStatus = '/district-lead/status'; // Candidate application status tracking page

  // District Management (Phase 2.1)
  static const String districts = '/districts'; // Districts directory & coordination
  static const String districtDetail = '/districts/detail'; // District detail & centers
  static const String addDistrict = '/districts/new'; // Register district (State Admin)
  static const String editDistrict = '/districts/edit'; // Edit district details

  // Phase 8: Materials & Distribution Management
  static const String materials = '/materials'; // Materials & literature catalogue
  static const String materialStock = '/materials/stock'; // District & center inventory stock levels
  static const String materialRequests = '/materials/requests'; // Material requisitions & dispatch queue
  static const String addMaterialRequest = '/materials/requests/new'; // Submit material requisition
  static const String materialTransactions = '/materials/transactions'; // Movement audit trail
}
