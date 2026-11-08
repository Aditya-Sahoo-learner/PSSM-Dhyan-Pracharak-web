# 🧘 PSSM Odisha Dhyan Pracharak — Team Customization Guide

Welcome to the **PSSM Odisha Dhyan Pracharak** customization guide! This document is written in simple, non-technical language so that any member of the PSSM Odisha administrative team can safely update text, colors, contact numbers, and basic settings without needing a developer.

---

## 🟢 Quick Safety Summary: What You Can & Cannot Edit

| File Path | What It Controls | Safety Level | Can I Edit It? |
|---|---|---|---|
| `lib/core/constants/app_constants.dart` | App name, hotline phone, support email, 30 Odisha districts, center types, statuses | 🟢 **Safe** | **Yes** (Change text inside quotes) |
| `lib/core/constants/app_colors.dart` | Saffron shades, background white, green status colors | 🟢 **Safe** | **Yes** (Change color hex codes) |
| `lib/models/user_role.dart` | Role display names in English and Odia | 🟢 **Safe** | **Yes** (Edit `displayName` & `odiaLabel`) |
| `lib/models/center_model.dart` | Demo center list for offline testing | 🟡 **Caution** | **Yes** (Edit mock centers inside `demoCenters()`) |
| `lib/models/prachar_report_model.dart` | Demo field outreach reports for offline testing | 🟡 **Caution** | **Yes** (Edit mock reports in `demoReports()`) |
| `lib/models/event_model.dart` | Demo meditation camps and events for offline testing | 🟡 **Caution** | **Yes** (Edit mock events in `demoEvents()`) |
| `lib/features/auth/presentation/login_screen.dart` | Login instructions, button text, OTP info note | 🟡 **Caution** | **Yes** (Edit UI text inside quotes) |
| `lib/features/centers/presentation/centers_screen.dart` | Centers directory headings, filter labels | 🟡 **Caution** | **Yes** (Edit visible labels inside quotes) |
| `lib/features/centers/presentation/center_form_screen.dart` | Kendra registration form fields and hints | 🟡 **Caution** | **Yes** (Edit field hints & labels) |
| `lib/features/prachar/presentation/prachar_screen.dart` | Prachar reports list, status chips, search | 🟡 **Caution** | **Yes** (Edit visible labels inside quotes) |
| `lib/features/prachar/presentation/prachar_form_screen.dart` | Prachar reporting form fields, guidance notes | 🟡 **Caution** | **Yes** (Edit hints & Odia annotations) |
| `lib/features/admin/presentation/admin_screen.dart` | State Admin review queue, dialog text | 🟡 **Caution** | **Yes** (Edit dialog labels & prompts) |
| `lib/features/admin/presentation/admin_users_screen.dart` | State Admin user directory, role manager & onboarding | 🟡 **Caution** | **Yes** (Edit dialog labels & prompts) |
| `lib/models/coordinator_invitation_model.dart` | Pre-approved coordinator invitation model & samples | 🟢 **Safe** | **Yes** (Edit demo sample invitations) |
| `lib/models/admin_audit_log_model.dart` | Administrative security audit trail model & labels | 🟢 **Safe** | **Yes** (Edit display labels) |
| `lib/features/events/presentation/events_screen.dart` | Events list, upcoming/past toggle labels | 🟡 **Caution** | **Yes** (Edit visible text) |
| `lib/features/events/presentation/event_form_screen.dart` | Event scheduling form fields & time formats | 🟡 **Caution** | **Yes** (Edit field hints & guidelines) |
| `lib/features/people/presentation/people_screen.dart` | People directory headers, privacy notice | 🟡 **Caution** | **Yes** (Edit notice text) |
| `lib/features/profile/presentation/my_profile_screen.dart` | My Profile screen labels, seva focus & address | 🟡 **Caution** | **Yes** (Edit visible labels) |
| `lib/features/profile/presentation/id_card_screen.dart` | Digital ID Card view, card watermark & layout | 🟡 **Caution** | **Yes** (Edit visible labels) |
| `web/index.html` | Browser tab title, loading splash text | 🟢 **Safe** | **Yes** (Look for `[CUSTOMIZE HERE]`) |
| `web/manifest.json` | Name shown when installed on Android phone home screen | 🟢 **Safe** | **Yes** (Edit `name` and `short_name`) |
| `web/icons/` | App icons and logo | 🟢 **Safe** | **Yes** (Replace PNG image files) |
| `lib/shared/widgets/app_scaffold.dart` | Navigation menu labels ("Home", "Kendras", etc.) | 🟡 **Caution** | **Yes** (Edit visible labels only) |
| `.env` | Local backend Supabase URL & anon key | 🔴 **Developer Area** | **Only for technical setup** (Follow Section 7) |
| `supabase/schema.sql` | Database tables, triggers, and RLS security rules | 🔴 **Developer Area** | **No** (Security-sensitive SQL) |
| `lib/services/admin_user_service.dart` | User management database queries & RPCs | 🔴 **Developer Area** | **No** (Database service) |
| `lib/services/prachar_service.dart` | Prachar reports database queries, review queue, & demo store | 🔴 **Developer Area** | **No** (Database service) |
| `lib/services/events_service.dart` | Events database queries, CRUD, & demo store | 🔴 **Developer Area** | **No** (Database service) |
| `lib/services/centers_service.dart` | Centers database queries, CRUD, & demo store | 🔴 **Developer Area** | **No** (Database service) |
| `lib/services/people_service.dart` | People directory & profile update logic | 🔴 **Developer Area** | **No** (Database service) |
| `lib/services/auth_service.dart` | Authentication state, login & session logic | 🔴 **Developer Area** | **No** (Security-sensitive) |
| `lib/config/env.dart` | Environment variable security loader | 🔴 **Developer Area** | **No** (Security-sensitive) |
| `lib/services/supabase_service.dart` | Database and login connection | 🔴 **Developer Area** | **No** (Security-sensitive) |
| `lib/routing/app_router.dart` | Screen navigation engine & login guards | 🔴 **Developer Area** | **No** (May break page transitions) |
| `lib/main.dart` | App startup engine | 🔴 **Developer Area** | **No** (May cause startup crashes) |

---

## 1. How to Change the App Name & Tagline

Open `lib/core/constants/app_constants.dart` in your text editor. Look for the section marked `[CUSTOMIZE HERE]`:

```dart
// You can safely change the text inside the quotation marks:
static const String appName = 'PSSM Odisha Dhyan Pracharak';
static const String appShortName = 'Dhyan Pracharak';
static const String pssmTagline = 'Pyramid Spiritual Societies Movement - Odisha';
```

- **Rule**: Keep the quotation marks `' ... '` around your text.
- To also change the title displayed in Chrome browser tabs, open `web/index.html`:
  ```html
  <title>PSSM Odisha Dhyan Pracharak</title>
  ```
- To change the name shown under the app icon on Android phones, open `web/manifest.json`:
  ```json
  "name": "PSSM Odisha Dhyan Pracharak",
  "short_name": "Dhyan Pracharak"
  ```

---

## 2. How to Change Theme Colors

All visual colors are defined in one place: `lib/core/constants/app_colors.dart`.

Every color begins with `Color(0xFF......)`. The last 6 characters are standard hex color codes:
- `0xFFE65100`: Deep vibrant Saffron (Current primary)
- `0xFFFF8F00`: Sunrise Amber
- `0xFF2E7D32`: Forest Meditation Green
- `0xFFFAF9F6`: Peaceful Off-White (Screen background)
- `0xFF1A1C1E`: High-contrast dark text

### Example: Want a brighter orange?
Open `lib/core/constants/app_colors.dart` and update:
```dart
static const Color saffronPrimary = Color(0xFFFF7A00); // Changed to bright orange
```
Save the file. The entire app (buttons, active tabs, header icons) will update automatically.

---

## 3. How to Replace the Logo & App Icon

The app icons are located in the `web/icons/` folder:
- `web/icons/Icon-192.png`: 192 × 192 pixel square PNG (Standard phone icon).
- `web/icons/Icon-512.png`: 512 × 512 pixel square PNG (High-resolution icon).
- `web/icons/Icon-maskable-192.png`: 192 × 192 pixel maskable PNG (Adapts to round phone icons).
- `web/icons/Icon-maskable-512.png`: 512 × 512 pixel maskable PNG.
- `web/favicon.png`: 32 × 32 pixel small favicon (Shown in desktop browser tabs).

### Steps to replace:
1. Prepare your new PSSM logo as a square PNG file.
2. Export it in the exact pixel dimensions listed above.
3. Replace the files inside `web/icons/` with your new image files using the exact same file names.

---

## 4. How to Change User Role Names (English & Odia)

Open `lib/models/user_role.dart`. Look for `[CUSTOMIZE HERE]`:

```dart
String get displayName {
  switch (this) {
    case UserRole.stateAdmin:
      return 'State Admin';
    case UserRole.districtCoordinator:
      return 'District Coordinator';
    case UserRole.centerInCharge:
      return 'Center In-Charge';
    case UserRole.volunteerMaster:
      return 'Master / Volunteer';
  }
}
```

To adjust the Odia language transliteration:
```dart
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
```
You can edit the text inside the quotes safely.

---

## 5. How to Change Navigation Menu Items

Open `lib/shared/widgets/app_scaffold.dart`.

### Bottom Bar on Mobile:
Look for `bottomNavigationBar` around line 150:
```dart
NavigationDestination(
  icon: Icon(Icons.temple_buddhist_outlined),
  selectedIcon: Icon(Icons.temple_buddhist_rounded),
  label: 'Kendras', // Change this label
),
```

### Side Menu (Drawer):
Look for `_buildAppDrawer` around line 190. You will see items like:
```dart
ListTile(
  leading: const Icon(Icons.temple_buddhist_outlined, color: AppColors.saffronPrimary),
  title: const Text('Dhyana Kendras (Centers)'), // Change this text
  ...
),
```

---

## 6. How to Customize Center Types & Categories

Open `lib/core/constants/app_constants.dart`. Look for `[CUSTOMIZE HERE] Dhyana Kendra Center Types`:

```dart
static const List<String> centerTypes = [
  'Pyramid Kendra',
  'Dhyana Kendra',
  'Home Dhyana Kendra',
  'Spiritual Library',
  'Youth Center',
];
```

- You can safely add new center categories or rename existing ones by changing the text inside the quotation marks `' ... '`.
- These appear automatically in the Kendra registration dropdown menu.

---

## 7. Technical Administrator Guide: Connecting the Real Supabase Backend

The app is built to run safely in **Demo Mode** whenever credentials are not configured. This allows team members to test screens and roles locally without touching the live database.

When a technical administrator is ready to link the app to a real Supabase cloud project, follow these exact steps:

### Step 1: Create a Free Supabase Project
1. Log in to [supabase.com](https://supabase.com) (Free Tier is 100% sufficient for PSSM Odisha operations).
2. Click **New Project**, choose a project name (e.g., `pssm-odisha-hub`), and set a strong database password.
3. Select region `South Asia (Mumbai)` for the lowest latency in Odisha.

### Step 2: Retrieve the Project URL and Anon Key
1. In your Supabase Dashboard, navigate to **Project Settings** (gear icon at the bottom left) > **API**.
2. Under **Project URL**, copy the `URL` (looks like `https://abcdefghijklm.supabase.co`).
3. Under **Project API keys**, copy the `anon` / `public` key.

> [!CAUTION]
> **CRITICAL SECURITY RULE — NEVER USE THE SERVICE_ROLE KEY:**
> The `anon` key is safe for client applications because all data access is strictly governed by PostgreSQL Row Level Security (RLS) policies.
> **NEVER** copy, share, commit, or place the `service_role` key into Flutter code, `.env`, or repository files! The `service_role` key bypasses all security rules and would expose confidential coordinator and member data to the public internet.

### Step 3: Configure the Local `.env` File
1. In the root directory of this repository, copy `.env.example` and name the new file `.env`:
   ```bash
   cp .env.example .env
   ```
2. Open `.env` and fill in your copied credentials:
   ```env
   SUPABASE_URL=https://your-project-id.supabase.co
   SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
   ```
3. Save the file. The `.env` file is permanently ignored in `.gitignore` so your secrets will **never** be pushed to GitHub or Cloudflare/Vercel repositories.

### Step 4: Run the Database & RLS Migration
1. In your Supabase Dashboard, click on **SQL Editor** in the left sidebar.
2. Click **New Query**.
3. Open the file [`supabase/schema.sql`](supabase/schema.sql) in your code editor, copy its entire contents, and paste them into the Supabase SQL Editor.
4. Click **Run** (green button).
5. This creates:
   - All 5 core tables (`profiles`, `centers`, `prachar_reports`, `events`, `material_requests`).
   - The private photo storage bucket `prachar-photos`.
   - Automated timestamp and user-registration triggers.
   - Comprehensive Row Level Security (RLS) policies ensuring coordinators only see data for their assigned districts.

### Step 5: Configure Supabase Auth for Passwordless Magic Links
1. Go to **Authentication** > **Providers** in the Supabase Dashboard.
2. Ensure **Email** is turned **ON**.
3. Enable **Confirm email** or **Allow OTP / Magic Link sign-in**.
4. Go to **Authentication** > **URL Configuration**.
5. Set the **Site URL** to your app's address (e.g., `http://localhost:3000` for local development, or your production URL like `https://pssm-odisha.pages.dev`).
6. Add `http://localhost:*/**` to **Redirect URLs** so local testing links redirect correctly into your browser session.

---

## 8. 🔴 Files That Must NOT Be Edited Without Technical Help

Never edit the following files unless guided by the lead software engineer:

1. **`supabase/schema.sql`**: Database structure, functions, triggers, and Row Level Security policies. Any modification can expose coordinator data or cause app crashes.
2. **`lib/services/centers_service.dart`**: Centers database queries, CRUD mutations, and Demo storage.
3. **`lib/services/people_service.dart`**: People directory queries, RLS scoping, and profile update logic.
4. **`lib/services/auth_service.dart`**: Authentication state machine, magic link dispatch, and session tracking.
5. **`lib/services/supabase_service.dart`**: Cloud database connection lifecycle.
6. **`lib/config/env.dart`**: Handles security secrets.
7. **`lib/routing/app_router.dart`**: Controls security access rules and screen routing guards.
8. **`.env`**: Contains actual passwords, tokens, and database keys.

Every sensitive file carries this warning at the top:
> `Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.`

---

## 9. How to Test Changes Safely Before Publishing

Before sharing any updates with coordinators:

1. Open a terminal in the project folder.
2. Check for syntax mistakes by running:
   ```bash
   flutter analyze
   ```
   If it outputs `No issues found!`, all your changes are valid.
3. Run automated tests:
   ```bash
   flutter test
   ```
4. Test in Chrome:
   ```bash
   flutter run -d chrome
   ```
5. When ready to publish to Cloudflare Pages or Firebase Hosting:
   ```bash
   flutter build web --release
   ```
   Upload the contents of the `build/web` folder to your hosting provider.

---

## 10. Phase 4 Workflows: Prachar Reporting, State Admin Approvals & Events

### A. Prachar Field Report Lifecycle
1. **Draft (`draft`)**:
   - Saved privately by the author.
   - Author can continue editing at any time.
   - Does NOT appear in the State Admin approval queue or statewide metrics.
2. **Submitted (`submitted`)**:
   - Sent to State Admin approval queue.
   - **Locked**: author cannot modify or tamper with numbers while under review.
3. **Approved (`approved`)**:
   - Verified by State Admin.
   - Permanently locked.
   - Counts toward official monthly dashboard metrics (Participants, First-timers).
4. **Needs Correction (`needs_correction`)**:
   - Returned by State Admin with a specific comment (e.g., "Clarify school name").
   - Unlocked so the author can edit and re-submit.
5. **Rejected (`rejected`)**:
   - Marked inactive with an administrative reason.

### B. Role & District Scoping Rules
- **State Admin**: Full statewide access across all 30 districts; reviews, approves, rejects, or requests corrections in the Approval Queue (`/admin`).
- **District Coordinator**: Automatically locked to their assigned district. Cannot submit reports or schedule events for another district.
- **Master / Volunteer**: Can submit reports for their field activities; receives an access restriction gate on the State Admin review console (`/admin`).

### C. Photo Upload Status
- **Phase 5 Status**: Live photo proof uploads are fully active! Up to 3 field proof photos (Banner/Camp, Meditators, Literature distribution) can be attached per report.
- Photos are compressed on-device before uploading to stay within the free-tier bandwidth, and stored in the private `prachar-photos` bucket under PostgreSQL Row Level Security.

### D. Customizing Activity Types & Event Types
Open `lib/core/constants/app_constants.dart` to add or update activity types and event types:
```dart
// Prachar Activity Types (shown in report form dropdown)
static const List<String> pracharActivityTypes = [
  'Village Meditation (ଗ୍ରାମ୍ୟ ଧ୍ୟାନ ପ୍ରଚାର)',
  'School Dhyana Camp (ବିଦ୍ୟାଳୟ ଧ୍ୟାନ)',
  'Full Moon Meditation (ପୂର୍ଣ୍ଣିମା ଧ୍ୟାନ)',
  'Youth Workshop (ଯୁବ କର୍ମଶାଳା)',
  // Add new outreach types here
];

// Event & Retreat Types (shown in event scheduler)
static const List<String> eventTypes = [
  'Full Moon Meditation (ପୂର୍ଣ୍ଣିମା ଧ୍ୟାନ)',
  'Dhyana Mahotsav (ମହାଧ୍ୟାନ ମହୋତ୍ସବ)',
  'Master Training (ପ୍ରଶିକ୍ଷଣ ଶିବିର)',
  'Youth Camp (ଯୁବ ଶିବିର)',
  // Add new event categories here
];
```

---

## 11. Phase 5: Secure Prachar Photo Uploads & Private Storage

### A. Security Architecture & Role-Based Photo Access
Field activity photos are stored in a private Supabase Storage bucket named `prachar-photos` with `public = false`.
1. **Never Public**: Photos cannot be indexed by search engines or accessed by unauthorized web visitors.
2. **Path Convention**: Every photo is uploaded to:
   ```text
   <author_id>/<report_id>/photo_<slot>_<timestamp>.<ext>
   ```
3. **Row Level Security on Storage (`storage.objects`)**:
   - **Upload (`INSERT`)**: Authors can upload only under their own `auth.uid()` folder, and only if the linked report is in `draft` or `needs_correction` status.
   - **View (`SELECT`) — Security Hardened**:
     - **Report Author**: Can view ONLY photos attached to their own reports.
     - **State Admin**: Can view all report photos across all 30 districts for review.
     - **District Coordinator**: Can view photos ONLY for reports located within their assigned district (`role = 'district_coordinator' AND pr.district = current_user_district()`).
     - **Center In-charge**: Can view photos ONLY for reports linked to their assigned Kendra (`role = 'center_incharge' AND pr.center_id = current_user_center_id()`).
     - **Master / Volunteer**: Can view photos ONLY for reports where they are the author. Non-author volunteers in the same district have zero access.
     - **Inactive Users**: Automatically blocked.
     - **Anonymous Access**: Completely blocked (403 Forbidden).
   - **Update / Replace (`UPDATE`)**: Only the report author can replace photos, and only while the report is `draft` or `needs_correction`. State Admins cannot replace or tamper with an author's photos.
   - **Delete (`DELETE`)**: Only the author can delete photos while in `draft` or `needs_correction`. State Admins cannot delete field proof photos.
4. **Time-Limited Signed URLs**: When authorized coordinators or admins view a report, temporary 1-hour signed URLs are generated. No permanent public links or access tokens are stored in the database.

### B. Applying the Storage Migrations in Supabase Dashboard
When you are ready to configure private photo storage on your live Supabase project:
1. Log in to your [Supabase Dashboard](https://supabase.com/dashboard).
2. Open your project.
3. In the left navigation menu, click **SQL Editor**.
4. Click **New Query**.
5. First, run `supabase/migrations/20261107000000_phase5_storage_policies.sql` to initialize the bucket and baseline policies.
6. Next, run `supabase/migrations/20261107010000_phase5_storage_read_policy_fix.sql` to apply the hardened read policy.
   - This migration contains **only production DDL** (no synthetic test rows or cleanup blocks).
   - Result will display: `Success. No rows returned`.
7. In the left menu, click **Storage** > **Buckets** to confirm that the `prachar-photos` bucket is listed with a padlock icon (Private).

### C. Running the Automated RLS Security Test Suite
To verify that all 9 role security assertions hold in your Supabase environment:
1. In the Supabase SQL Editor, open a new query.
2. Copy and paste the contents of `supabase/tests/storage_photo_access_test.sql`.
3. Click **Run**.
4. The test creates temporary users in `auth.users`, switches session JWT claims for each role, queries `storage.objects` under real RLS, and executes an automatic `ROLLBACK` at the end (leaving zero test data in your database).
5. Verify the console output reports:
   ```text
   NOTICE: ✓ TEST 1 PASSED: State Admin sees all photos statewide (count = 2).
   NOTICE: ✓ TEST 2 PASSED: Report Author sees only their own report photos (count = 1).
   NOTICE: ✓ TEST 3 PASSED: District Coordinator sees photos in their assigned district (count = 1).
   NOTICE: ✓ TEST 4 PASSED: Puri DC sees only Puri photos, blocked from Cuttack (count = 1).
   NOTICE: ✓ TEST 5 PASSED: Center In-charge sees photos linked to their assigned Kendra (count = 1).
   NOTICE: ✓ TEST 6 PASSED: Center In-charge blocked from photos of other centers (count = 0).
   NOTICE: ✓ TEST 7 PASSED: Non-author volunteer in same district is strictly DENIED (count = 0).
   NOTICE: ✓ TEST 8 PASSED: Inactive account is strictly DENIED (count = 0).
   NOTICE: ✓ TEST 9 PASSED: Anonymous caller is strictly DENIED (count = 0).
   NOTICE: ALL 9 STORAGE RLS SECURITY ASSERTIONS PASSED SUCCESSFULLY!
   ```

### D. Photo Settings & Customization
You can customize photo limits and target file sizes in `lib/core/constants/app_constants.dart`:
```dart
// Maximum number of photos allowed per prachar report (Default: 3)
static const int maxPracharPhotos = 3;

// Raw file size limit before processing (Default: 5 MB)
static const int maxPhotoFileSizeBytes = 5 * 1024 * 1024;

// Target compressed file size to preserve free-tier bandwidth (Default: 500 KB)
static const int targetCompressedPhotoBytes = 500 * 1024;

// Maximum pixel dimension for automatic resizing (Default: 1280px)
static const int maxPhotoDimensionPixels = 1280;

// Allowed file extensions (Default: jpg, jpeg, png, webp)
static const List<String> allowedPhotoExtensions = ['jpg', 'jpeg', 'png', 'webp'];

// Expiration time for temporary signed URLs in seconds (Default: 1 hour = 3600 seconds)
static const int photoSignedUrlDurationSeconds = 3600;
```

---

## 9. State Admin User Management & Coordinator Onboarding (Phase 6)

In **Phase 6**, we added a dedicated administrative area where State Administrators can manage users, assign roles, onboard coordinators, and inspect the security audit trail directly from the app.

### A. Accessing the Management Console
1. Log in as an active **State Administrator** (in Demo Mode, select the State Admin persona).
2. Open the navigation drawer and tap **"Manage Users & Roles"** (or click the quick shortcut from the State Admin Queue).
3. The screen has 3 main tabs:
   - **Users & Roles**: View all coordinators and masters statewide. Search by name, email, or phone. Filter by district, role, or active status.
   - **Invitations**: View pre-approved coordinator onboarding requests and revoke pending invitations if needed.
   - **Security Audit Log**: Review an immutable chronological history of all administrative actions.

### B. How Passwordless Coordinator Onboarding Works
To keep the platform 100% free (₹0 budget) and completely safe, we do not require passwords or paid third-party user management tools:
1. The **State Administrator** taps the **"+ Invite Coordinator"** button.
2. The admin enters:
   - Coordinator's **Email Address** (must be accurate; matched case-insensitively).
   - **Full Name** and optional phone number.
   - Appointed **Role** (District Coordinator, Center In-charge, Master/Volunteer, or State Admin).
   - Assigned **District** (mandatory for District Coordinators).
   - Assigned **Dhyana Kendra** (mandatory for Center In-charges).
3. The system saves this record in the `coordinator_invitations` table with status `pending`.
4. The admin shares the web app link with the new coordinator.
5. When the coordinator enters their email on the login screen, Supabase sends them a secure, free **Magic Sign-In Link**.
6. When they click the link, the backend trigger (`handle_new_user`) automatically matches their lowercase email to the pre-approved invitation, assigns them their designated role, district, and Kendra, and marks the invitation as `claimed`.

### C. Strict Pre-Approval Rule (Zero Unapproved Access)
To protect confidential coordinator contacts, meditation outreach reports, and Kendra assets:
- **No Automatic Default Roles**: The old fallback that granted `master_volunteer` to unknown signups has been **completely removed**.
- **Uninvited Signups are Locked Out**: If an email address without a pending invitation signs in, the database trigger creates their profile with `role = NULL` and `is_active = false`.
- **Friendly "Access Not Yet Approved" Screen**: The Flutter app immediately routes uninvited users to `/unapproved`. This screen displays:
  - Their signed-in email address.
  - A reassuring explanation in English and Odia (*ପ୍ରବେଶ ଅନୁମୋଦିତ ହୋଇନାହିଁ*).
  - State Admin support phone and email contacts.
  - A **"Check Approval Status"** button. If their State Admin sends an invitation later, clicking this button invokes the secure PostgreSQL RPC `claim_my_invitation()` to link the invite and activate their account without requiring manual database edits.
- **Strict Row Level Security (RLS)**: Every single table (`profiles`, `centers`, `prachar_reports`, `events`, `material_requests`) requires `public.current_user_is_active() = true`. Even if an unapproved user modifies client-side JavaScript or HTTP requests, PostgreSQL blocks all database queries at the server level.

### D. Self-Protection & Lockout Guards
To protect the organization from accidental lockouts or human error:
1. **Self-Deactivation Guard**: A State Admin cannot deactivate their own account.
2. **Zero Admin Guard**: A State Admin cannot demote themselves or another admin if that would leave zero active State Administrators in PSSM Odisha.
3. **Role Validation Guard**:
   - Every **District Coordinator** must have an assigned Odisha district.
   - Every **Center In-charge** must have an assigned Dhyana Kendra.
4. **Confirmation Dialogs**: Every role change, district reassignment, or account deactivation displays a clear confirmation dialog summarizing old vs. new values before changes are saved.
5. **No Reuse of Invitations**: Revoked or claimed invitations cannot be used again.

### E. Security Audit Trail
Every time an administrative action is performed (updating a role, activating/deactivating an account, inviting a coordinator, or cancelling an invitation), the system writes an entry to the `admin_audit_log` table:
- Captures who performed the action (`actor_id`).
- Captures target coordinator affected (`target_user_id`).
- Stores previous values (`old_values`) and updated values (`new_values`).
- **Logs are immutable**: Once written, audit log records cannot be edited or deleted by any user or administrator.

---

## 10. Public Interest Registration & Core-Team Access Control (Phase 7)

In **Phase 7**, we introduced a completely separate public-facing registration experience, allowing meditators, spiritual seekers, and prospective volunteers to connect with PSSM Odisha without gaining any unauthorized access to internal coordinator data.

### A. The Public "Join PSSM Odisha" Experience (`/join`)
1. **No Sign-In Required**: Public visitors, meditators, or citizens can navigate directly to `/join` or click **"New to PSSM? Join / Express Interest"** on the login screen.
2. **Collected Information**:
   - **Full Name** (mandatory)
   - **Mobile Number** (mandatory, 10-digit Indian phone format)
   - **Email** (optional)
   - **District in Odisha** (mandatory dropdown of all 30 Odisha districts)
   - **City / Village / Block** (optional)
   - **Interest Type** (Meditation Learner, Event Updates, Volunteer / Seva, or Master Enquiry)
   - **Preferred Language** (Odia, Hindi, or English)
   - **Short Message** (optional, up to 500 characters)
   - **Consent Checkbox** (mandatory verification that PSSM Odisha may contact them)
3. **Data Minimization & Privacy Protection**:
   - The app strictly **does NOT** collect Aadhaar numbers, financial/banking information, passwords, or health records.
   - An embedded privacy notice reassures applicants that their details are strictly confidential and will never be shared with commercial third parties.
4. **Zero-Cost Anti-Spam Protection**:
   - **Honeypot Bot Trap**: An invisible field traps automated bots and silently drops spam submissions.
   - **Minimum Form Duration Check**: Submissions completed under 2 seconds are blocked as automated spam.
   - **Client Cooldown**: Restricts rapid repeated submissions from the same browser.
   - **Database-Level Rate Limit**: PostgreSQL checks if the phone number submitted within the last 15 minutes, rejecting automated floods.

### B. Segregated Data Storage (`public_interest_applications`)
Public submissions are stored in an isolated table (`public_interest_applications`) completely separate from internal coordinator accounts:
- **Anonymous visitors** can **only INSERT** new applications with status `new`.
- **Anonymous visitors CANNOT read, list, update, or delete** any applications.
- **Ordinary Volunteers, Center In-charges, and Meditators** receive zero read access (blocked by PostgreSQL Row Level Security).
- **State Administrators** have statewide access to view, search, filter, and review all applications.
- **District Coordinators** cannot view applications by default. However, a future-ready permission flag (`can_review_district_applications = true` on `profiles`) allows the Core Team to delegate review of district-specific applications to selected coordinators.

### C. Core-Team Application Management Console (`/admin/applications`)
State Administrators (and authorized district reviewers) manage incoming interest through a dedicated dashboard:
1. **Search & Filter**:
   - Search by applicant name, mobile number, email, or village.
   - Filter by status (`New`, `Under Review`, `Approved`, `Declined`, `Archived`).
   - Filter by Odisha district and interest type.
2. **Review & Internal Notes**:
   - Admins can update status with confirmation.
   - Add internal review notes (e.g., *"Connected with Choudwar Kendra weekly camp"*) that are strictly private and never exposed to applicants.
3. **Conversion to Coordinator Invitations**:
   - If an applicant expresses interest in becoming a volunteer or master, a State Admin can tap **"Convert to Invite"**.
   - Requires explicit confirmation: selects appointed role (Volunteer, In-charge, Coordinator), assigned district, and optional Kendra.
   - **Important Product Rule**: Conversion creates a pre-approved record in `coordinator_invitations` with status `pending`. It **does NOT** automatically create an active portal user account. The applicant must sign in using their invitation via passwordless Magic Link to activate their profile.

### D. Direct URL Protection & "Access Restricted" Screen (`/restricted`)
Because this is a Progressive Web App (PWA):
1. Any direct URL access to administrative pages (`/admin`, `/admin/users`, `/admin/applications`) is intercepted by GoRouter guards before screens can build.
2. If an unauthorized user attempts to open an admin URL, they are immediately redirected to `/restricted`.
3. The **Access Restricted** screen clearly and respectfully explains why permission was denied and provides a one-tap button to return to the Dashboard.

---

## 12. Phase 8: Materials, Literature & Distribution Management

In **Phase 8**, we implemented comprehensive inventory and distribution management, allowing PSSM Odisha to track meditation literature, books, pamphlets, pyramid caps, posters, and banners from state-level warehouses down to individual Dhyana Kendras.

### A. Material Catalogue Management (`/materials`)
The materials catalogue maintains standard information for every official PSSM item distributed across Odisha:
1. **Safe Material Categories**:
   - `books`: Meditation books, Patriji literature, spiritual science publications.
   - `pamphlets`: 4-page flyers and leaflets for public outreach camps (e.g. Anapanasati Dhyana leaflets).
   - `caps`: 51° 51' pyramid meditation head caps for seekers.
   - `posters`: Laminated spiritual posters (*"Vegetarianism is Spiritual"*, *Anapanasati 3 Golden Rules*).
   - `banners`: Flex entrance banners for Kendras and roadside camps.
   - `audio_video`: CDs, pen drives, or media materials.
   - `other`: Miscellaneous supplies.
2. **Units of Measure**:
   - `pieces`: Individual units (e.g., books, caps, banners).
   - `bundles`: 100-piece bundles (e.g., leaflets).
   - `boxes`: Bulk packages.
   - `sets`: Bundled sets of literature.
   - `rolls`: Ribbon or banner rolls.
3. **Thresholds & Alerts**:
   - Each material defines a `minimum_stock_level` (default: 50).
   - Whenever physical inventory in a district or state warehouse falls at or below this threshold, an amber/red **Low-Stock Alert** card automatically surfaces on the State Admin Dashboard.

### B. Multi-Tier Inventory Levels (`/materials/stock`)
Inventory is tracked at three distinct physical tiers:
1. **State HQ Central Warehouse**:
   - Identified by district `'State HQ'`. Holds state-level bulk printing shipments.
2. **District Warehouses**:
   - District-level stock stored with the District Coordinator for local camp distribution.
3. **Dhyana Kendras (Center Level)**:
   - Center stock allocated to a specific Kendra (linked via `center_id`).

### C. Security & The Non-Negative Stock Guarantee
**Critical Security Protection**:
- Direct client-side `INSERT`, `UPDATE`, or `DELETE` on the `material_stock` table is **100% blocked and revoked** at the PostgreSQL level.
- Stock changes can **ONLY** be executed via atomic `SECURITY DEFINER` RPC functions (`admin_add_or_adjust_stock`, `dispatch_material_stock`, `confirm_material_receipt`).
- The database enforces `CHECK (quantity_available >= 0)` on every row. Any attempt to dispatch or adjust stock below zero is immediately rejected by the database engine.

### D. Requisitions & Dispatch Lifecycle (`/materials/requests`)
1. **Submit Requisition**:
   - District Coordinators and Center In-charges can submit requests specifying the item, requested quantity, and outreach camp purpose.
   - District Coordinators can only request for their assigned district.
   - Center In-charges can only request for their assigned Kendra.
2. **State Admin Approval**:
   - State Administrators review incoming requisitions.
   - Admins can approve with written instructions or reject with an explanation.
3. **Physical Dispatch**:
   - Upon approval, the State Admin (or dispatching coordinator) selects the source warehouse and records the dispatched quantity.
   - The source inventory is **atomically decremented** immediately.
   - If the dispatched quantity satisfies the request, status moves to `fulfilled`; otherwise `partially_fulfilled`.
4. **Receipt Confirmation**:
   - When the physical shipment arrives at the destination district or Kendra, the receiving coordinator taps **"Confirm Receipt"**.
   - Destination inventory is **atomically incremented**, and the transaction is permanently recorded in `material_transactions`.

### E. Movement History & Audit Trail (`/materials/transactions`)
Every inventory movement is logged in an immutable audit table with:
- Timestamp and author (`recorded_by`)
- Visual route (`Origin ➔ Destination`)
- Movement type (`stock_added`, `dispatched`, `received`, `adjusted`, `returned`)
- Permanent administrative audit log record in `admin_audit_log`.

---

## 15. Pre-Pilot Part A: App Renaming, Unique Member ID & Digital ID Cards

In **Pre-Pilot Part A**, the application was officially renamed to **PSSM Odisha Dhyan Pracharak** and enhanced with formal membership identification and digital identity cards:

### A. App Renaming
- **Full App Title**: `PSSM Odisha Dhyan Pracharak`
- **Short Name**: `Dhyan Pracharak`
- Displayed across browser tab headers, PWA manifests, splash screen, dashboard header, navigation drawer, and login screens.

### B. Unique Member ID (`PSSM-OD-000001`)
1. **Format**: Exactly `PSSM-OD-000001` (prefix `PSSM-OD-` followed by a 6-digit zero-padded number).
2. **Database Generation Only**:
   - Generated exclusively via PostgreSQL sequence `public.member_id_seq` and trigger function `handle_member_id_assignment()`.
   - Client applications (Flutter) have zero write permissions over this column.
3. **Approval-Bound**:
   - Assigned **only** when an account becomes approved/active (`is_active = true`).
   - Unapproved or pending accounts receive `NULL`.
4. **Strict Immutability**:
   - The database trigger strictly blocks any update or deletion to `member_id` once assigned, even from State Admins through the client.

### C. Personal Profile Fields (`/profile`)
Coordinators and volunteers can safely edit their own personal information without touching administrative controls:
- **Editable Safe Fields**:
  - Full Name (`full_name`)
  - Phone Number (`phone`)
  - Address / Village / City (`address`)
  - Preferred Language (`preferred_language`: `odia`, `hindi`, `english`)
  - Short Bio / Seva Interest (`bio`)
- **Admin-Locked Fields (Protected by RLS & Triggers)**:
  - Unique Member ID
  - System Role
  - Assigned District
  - Assigned Center (Kendra)
  - Account Active Status

### D. Digital Identity Card (`/id-card`)
A digital ID card is accessible from the navigation drawer ("My PSSM ID Card") and from My Profile:
1. **Contents**:
   - Saffron PSSM Odisha banner & pyramid emblem
   - Photo placeholder avatar (actual photo upload coming in Part B)
   - Full Name
   - Verified Member ID badge
   - Role Badge & Odia designation
   - District & Center assignment
   - Contact phone number & address
   - Preferred language & seva focus
   - Active account verification badge
   - Issuing authority watermark: PSSM Odisha Trust
2. **Field Visibility Matrix**:

| Viewer Role | Target Card | Name & Member ID | Role & Center | Status | Phone & Address | Seva Focus |
|---|---|:---:|:---:|:---:|:---:|:---:|
| **Self (Any Role)** | Own Card | ✅ Full | ✅ Full | ✅ Full | ✅ Full | ✅ Full |
| **State Admin** | Any Card Statewide | ✅ Full | ✅ Full | ✅ Full | ✅ Full | ✅ Full |
| **District Coordinator** | Member in Assigned District | ✅ Full | ✅ Full | ✅ Full | ✅ Permitted | ✅ Permitted |
| **District Coordinator** | Member in Different District | ❌ BLOCKED | ❌ BLOCKED | ❌ BLOCKED | ❌ BLOCKED | ❌ BLOCKED |
| **Master / Volunteer** | Other Users' Cards | ❌ BLOCKED | ❌ BLOCKED | ❌ BLOCKED | ❌ BLOCKED | ❌ BLOCKED |
| **Unapproved / Public** | Any Card | ❌ BLOCKED | ❌ BLOCKED | ❌ BLOCKED | ❌ BLOCKED | ❌ BLOCKED |

---

## 17. Pre-Pilot Part B: Reusable Secure Image System & Profile Photos

In **Pre-Pilot Part B**, the platform was upgraded with an enterprise-grade, reusable image pipeline and private profile photos for coordinators and meditators:

### A. Core Architectural Components
1. **Shared Image Service (`StorageService`)**:
   - Manages all image operations for profile photos (`profile-photos` bucket) and field reports (`prachar-photos` bucket).
   - Handles device camera & gallery picking via `image_picker`.
   - Client-side validation: extension check, 5 MB file size limit, and genuine byte magic number detection.
   - Background off-thread compression (`compute()`): resizes to max 1280px, encodes to JPEG (~80 quality, targeting <= 500 KB), and automatically strips EXIF/GPS location metadata.
   - Time-limited signed URL generation (1 hour / 3600 seconds) — zero public bucket exposure.
2. **Unified Image Component (`SecureImageWidget`)**:
   - One shared widget used everywhere: My Profile, ID card, People directory, and Admin user cards.
   - Circular avatar or rounded card modes.
   - Smooth fallback to user initials on soft saffron container.
   - Verified active badge overlay.
   - Interactive camera/gallery action sheet, compression progress overlay, and 1-click retry on failure (active on My Profile only).

### B. Storage Architecture & Path Integrity
- **Bucket**: `profile-photos` (private: `public = false`).
- **File size limit**: 5 MB (`5242880` bytes).
- **MIME types**: `image/jpeg`, `image/png`, `image/webp`.
- **Enforced Path Format**: `{user_id}/avatar.{ext}`.
- **Path Tampering Protection**:
  - The storage RLS policy enforces that the path must match `^<auth.uid()>/avatar.(jpg|jpeg|png|webp)$`.
  - The database trigger `trigger_guard_profile_updates` blocks direct client updates to `profiles.photo_path` pointing to any foreign folder or non-avatar filename.
  - Profile updates go through the dedicated `update_my_profile_photo` RPC function.

### C. Storage Permission Matrix

| Operation | Requester Role | Target Path | Allowed? | Enforced By |
|---|---|---|:---:|---|
| **INSERT (Upload)** | Active User | Own `{auth.uid()}/avatar.{ext}` | ✅ Yes | Storage RLS Policy |
| **INSERT (Upload)** | Any User | Foreign `{other_id}/avatar.{ext}` | ❌ Blocked (403) | Storage RLS Policy |
| **UPDATE (Replace)** | Active User | Own `{auth.uid()}/avatar.{ext}` | ✅ Yes | Storage RLS Policy |
| **DELETE (Remove)** | Active User | Own `{auth.uid()}/avatar.{ext}` | ✅ Yes | Storage RLS Policy |
| **DELETE (Remove)** | Admin / Other | Another user's avatar | ❌ Blocked (403) | Storage RLS Policy |
| **SELECT (Read)** | State Admin | Any avatar statewide | ✅ Yes | Storage RLS Policy |
| **SELECT (Read)** | Active User | Own avatar | ✅ Yes | Storage RLS Policy |
| **SELECT (Read)** | District Coordinator | Member in assigned district | ✅ Yes | Storage RLS Policy |
| **SELECT (Read)** | District Coordinator | Member in different district | ❌ Blocked (403) | Storage RLS Policy |
| **SELECT (Read)** | Master / Volunteer | Another user's avatar | ❌ Blocked (403) | Storage RLS Policy |
| **SELECT (Read)** | Unauthenticated / Public | Any avatar | ❌ Blocked (403) | Storage RLS (Private Bucket) |
| **Update `photo_path`** | Active User | Valid own path | ✅ Yes | `update_my_profile_photo` RPC |
| **Update `photo_path`** | Any User | Foreign path injection | ❌ Blocked | `guard_profile_updates` Trigger |

### D. Applying the Part B Migration
1. Open the [Supabase Dashboard](https://supabase.com/dashboard) -> **SQL Editor**.
2. Run `supabase/migrations/20261107060000_pre_pilot_part_b.sql`.
   - Creates the private `profile-photos` bucket.
   - Installs storage RLS policies for upload, replace, remove, and role-scoped read.
   - Installs `guard_profile_updates()` trigger protection on `photo_path`.
   - Installs `update_my_profile_photo(p_photo_path)` and updates `update_my_profile`.

---

## 18. Re-Enabling Phase 8 (Materials, Literature & Distribution Module)

The Materials & Literature management module is currently kept in a clean standby state via a single feature flag (`AppConstants.materialsModuleEnabled = false`). All models, services, screens, routing definitions, tests, and database migration scripts remain fully implemented and tested.

When your team is ready to activate stock and distribution tracking across PSSM Odisha, follow these 3 steps:

### Step 1: Set the Feature Flag to `true`
Open `lib/core/constants/app_constants.dart` and change:
```dart
static const bool materialsModuleEnabled = false;
```
to:
```dart
static const bool materialsModuleEnabled = true;
```
Saving this file immediately enables the Materials navigation items, dashboard widgets, and all associated routes in the Flutter app.

### Step 2: Apply the Database Migration (If Not Already Run)
If the database tables and RPC functions have not been executed on your Supabase production project yet:
1. Open the [Supabase Dashboard](https://supabase.com/dashboard) and go to your project.
2. Navigate to the **SQL Editor** in the left sidebar.
3. Open or copy the full contents of:
   `supabase/migrations/20261107040000_phase8_materials_and_distribution.sql`
4. Click **Run**.
   - This creates `materials`, `material_stock`, `material_requests`, and `material_transactions` tables.
   - Sets up hardened Row-Level Security (RLS) policies scoped by district and center.
   - Installs the transactional dispatch and fulfillment database functions (`fulfill_material_request` and `record_material_dispatch`).

### Step 3: Verify with Manual Test Steps
Sign in to the web or mobile app to verify each capability:
1. **Navigation Drawer**: Open the side menu and verify that the "Materials & Literature" section appears with **Catalogue**, **Inventory Stock**, **Requisitions**, and **Movement History**.
2. **Dashboard Overview**:
   - Check that the Phase 8 summary card ("Materials & Literature Distribution") and Quick Operation buttons appear.
   - If any item's stock drops below its threshold, verify the Low-Stock Alert banner displays with a 1-click requisition link.
3. **Catalogue (`/materials`)**: As State Admin, add a test book or pamphlet (e.g. *Dhyana Jagat Magazine*, Odia) and confirm it shows in the catalogue.
4. **Stock Levels (`/materials/stock`)**: Check statewide stock (State Admin) or district stock (District Coordinator).
5. **Requisition Lifecycle (`/materials/requests`)**:
   - As a Center In-charge or Coordinator, submit a request for materials.
   - As State Admin or District Coordinator, approve and fulfill or dispatch the request.
   - Confirm stock automatically updates without negative balances and creates an immutable entry in **Movement History (`/materials/transactions`)**.

---

## 19. Pre-Pilot Part C: Center & Event Multi-Photo System and Back Navigation

In **Pre-Pilot Part C**, the platform was upgraded with multi-photo gallery management for Kendras (Centers) and Meditation Camps/Events, along with universal back navigation:

### A. Core Architectural Components
1. **Extended Storage & Media Pipeline (`StorageService`)**:
   - Private Supabase Storage buckets: `center-photos` and `event-photos` (`public = false`, 5 MB raw limit, JPEG/PNG/WebP).
   - Byte-level magic number validation preventing renamed executable uploads.
   - Off-thread compression (`compute()`): automatically downsizes images to max 1280px, encodes to ~80 quality JPEG, and strips sensitive EXIF/GPS location metadata.
   - Time-limited signed URLs (1 hour / 3600 seconds) for all private media viewing.
2. **Multi-Photo Picker Component (`MultiPhotoPickerWidget`)**:
   - Reusable widget for adding, inspecting, and managing up to 6 center photos and up to 9 event photos.
   - Supports camera and gallery selection, image previews, primary/banner badge indicators, and per-photo removal.
   - Shows live upload progress and individual error badges with 1-click retry.
   - Two-phase form flow: the center or event database record is saved first to generate its record ID; photos are then uploaded against that ID. If any photo upload fails, the record is safely preserved and the user can retry uploading the failed images.
3. **Photo Gallery & Full-Screen Viewer (`PhotoGalleryWidget`)**:
   - Embedded on Center Detail (`/centers/detail`) and Event Detail (`/events/detail`) screens.
   - Displays a photo carousel/grid with primary thumbnail, photo count counter, and tap-to-open full-screen modal with pinch-to-zoom (`InteractiveViewer`).
   - Clean empty states, loading indicators, and offline fallback notice.
4. **Universal Back Navigation Engine (`AppScaffold`)**:
   - Every screen across the app except the main Dashboard (`/`) automatically renders a standardized back arrow button in the `AppBar`.
   - On tap, it pops the navigation history (`context.pop()`) or cleanly redirects to the Dashboard (`context.go('/')`) if accessed via a direct link or refreshed page.
   - The main Dashboard retains its full-sized menu drawer icon and shows no back button.

---

### B. Storage Architecture, Limits & Path Integrity

| Entity | Storage Bucket | Allowed File Types | Path Format | Maximum Photos Allowed | Primary Designation |
|---|---|---|---|:---:|---|
| **Centers (Kendras)** | `center-photos` | JPEG, PNG, WebP (max 5 MB) | `{center_id}/{uuid}.{ext}` | **6** (1 primary + 5 additional) | `is_primary = true` |
| **Events (Camps)** | `event-photos` | JPEG, PNG, WebP (max 5 MB) | `{event_id}/{uuid}.{ext}` | **9** (1 banner + 8 additional) | `is_primary = true` (Banner) |
| **User Profiles** | `profile-photos` | JPEG, PNG, WebP (max 5 MB) | `{user_id}/avatar.{ext}` | **1** | Avatar |
| **Prachar Reports** | `prachar-photos` | JPEG, PNG, WebP (max 5 MB) | `{report_id}/{uuid}.{ext}` | **3** | Report evidence |

> [!IMPORTANT]
> **Database-Level Limit Enforcement**:
> In addition to UI counter checks, photo limits are strictly enforced inside PostgreSQL via database triggers `check_center_photo_limit()` and `check_event_photo_limit()`. Any rogue script or API injection attempting to insert a 7th photo for a center or a 10th photo for an event is immediately rejected with an SQL exception.

---

### C. Multi-Photo Security & Permission Matrix

| Operation | Requester Role | Target Entity | Allowed? | Enforced By |
|---|---|---|:---:|---|
| **Center Photo Write (Add/Delete/Set Primary)** | State Admin | Any Kendra statewide | ✅ Yes | Secure RPCs (`add_center_photo`, `delete_center_photo`, `set_center_primary_photo`) & Storage RLS |
| **Center Photo Write** | District Coordinator | Kendra in assigned district | ✅ Yes | Secure RPCs & Storage RLS |
| **Center Photo Write** | District Coordinator | Kendra in another district | ❌ Blocked (403) | Database RPC Role Check & Storage RLS |
| **Center Photo Write** | Center In-charge | Assigned Kendra | ✅ Yes | Secure RPCs & Storage RLS |
| **Center Photo Write** | Center In-charge | Another Kendra | ❌ Blocked (403) | Database RPC Role Check & Storage RLS |
| **Center Photo Write** | Volunteer / Master | Any Kendra | ❌ Blocked (403) | Database RPC Role Check & Storage RLS |
| **Center Photo Read** | Authenticated User | Active Kendra (or own draft/unapproved) | ✅ Yes | Storage RLS (`can_view_center`) & Signed URLs |
| **Center Photo Read** | Unauthenticated / Public | Any Kendra | ❌ Blocked (403) | Storage RLS (Private Bucket) |
| **Event Photo Write (Add/Delete/Set Banner)** | State Admin | Any Event statewide | ✅ Yes | Secure RPCs (`add_event_photo`, `delete_event_photo`, `set_event_primary_photo`) & Storage RLS |
| **Event Photo Write** | District Coordinator | Event in assigned district | ✅ Yes | Secure RPCs & Storage RLS |
| **Event Photo Write** | District Coordinator | Event in another district | ❌ Blocked (403) | Database RPC Role Check & Storage RLS |
| **Event Photo Write** | Event Creator / Center In-charge | Associated Event | ✅ Yes | Secure RPCs & Storage RLS |
| **Event Photo Write** | Volunteer / Master | Another's Event | ❌ Blocked (403) | Database RPC Role Check & Storage RLS |
| **Event Photo Read** | Authenticated User | Published Event (or own draft) | ✅ Yes | Storage RLS (`can_view_event`) & Signed URLs |
| **Event Photo Read** | Unauthenticated / Public | Any Event | ❌ Blocked (403) | Storage RLS (Private Bucket) |

---

### D. Applying the Part C Migration
1. Open the [Supabase Dashboard](https://supabase.com/dashboard) -> **SQL Editor**.
2. Run `supabase/migrations/20261108070000_pre_pilot_part_c.sql`.
   - Creates private storage buckets `center-photos` and `event-photos`.
   - Creates tables `public.center_photos` and `public.event_photos` with foreign keys and cascade rules.
   - Installs limit triggers (`check_center_photo_limit`, `check_event_photo_limit`).
   - Installs role helper functions (`can_view_center`, `can_edit_center`, `can_view_event`, `can_edit_event`).
   - Installs hardened storage RLS policies for uploads, updates, deletes, and signed URL generation.
   - Installs atomic RPC functions for adding photos, deleting photos, and toggling primary/banner photos.

---

## 20. Complete Chronological Database Migration Sequence

All database migrations must be applied in exact timestamped order on a new Supabase project:

| Order | Migration File | Description & Contents |
|:---:|---|---|
| **1** | `supabase/migrations/20261105000000_phase2_schema_and_rls.sql` | Baseline PostgreSQL schema, tables (`profiles`, `centers`, `prachar_reports`, `events`, `coordinator_invitations`), baseline RLS, and triggers. |
| **2** | `supabase/migrations/20261107000000_phase5_storage_policies.sql` | Storage bucket provisioning (`prachar-photos`) and initial storage RLS policies. |
| **3** | `supabase/migrations/20261107010000_phase5_storage_read_policy_fix.sql` | Hardened storage read policies with district isolation. |
| **4** | `supabase/migrations/20261107020000_phase6_user_management_and_audit.sql` | Strict invitation-only access, `admin_audit_logs`, State Admin RPC functions, Zero-Admin guard. |
| **5** | `supabase/migrations/20261107030000_phase7_public_interest_and_access_control.sql` | Public interest applications, anonymous rate-limited RPC `submit_public_interest_application`, district coordinator isolation. |
| **6** | `supabase/migrations/20261107040000_phase8_materials_and_distribution.sql` | Materials, inventory stock, requests, and transactions audit trail with inventory reduction guard. |
| **7** | `supabase/migrations/20261107050000_pre_pilot_part_a.sql` | App rebranding, immutable Member ID sequence (`PSSM-OD-XXXXXX`), profile enhancements (address, bio, language, photo_path column). |
| **8** | `supabase/migrations/20261107060000_pre_pilot_part_b.sql` | Private `profile-photos` storage bucket, storage RLS policies, `update_my_profile_photo` RPC, and avatar update security. |
| **9** | `supabase/migrations/20261108070000_pre_pilot_part_c.sql` | Private `center-photos` & `event-photos` buckets, `center_photos` & `event_photos` tables, limit triggers (max 6 / max 9), secure RPCs, and storage RLS. |
| **10** | `supabase/migrations/20261108080000_four_role_auth_and_district_lead_approval.sql` | Four-role authentication schema, `account_status` column, `district_lead_applications` table, self-escalation guard `guard_profile_updates()`, and 10 secure RPCs. |
| **11** | `supabase/migrations/20261108090000_phase21_district_and_center_management.sql` | Districts table (30 Odisha districts seeded), centers schema extension (unique code, GPS, hours, contact, days), center_assignments table with history, and atomic RPCs (`assign_center_incharge`, `remove_center_incharge`). |

> [!NOTE]
> For a fresh database setup, you can either run each migration in the numbered order above, or execute `supabase/schema.sql`, which contains the consolidated current production schema.

---

## 21. Four-Role Authentication, Registration & District Lead Approval System

### A. Role Hierarchy & Access Boundaries
PSSM Odisha Dhyan Pracharak organizes seva responsibilities across four distinct user roles:

```
STATE ADMIN (ରାଜ୍ୟ ପ୍ରଶାସକ)
    │
    ▼
DISTRICT LEAD / COORDINATOR (ଜିଲ୍ଲା ସଂଯୋଜକ)
    │
    ▼
CENTRE IN-CHARGE (କେନ୍ଦ୍ର ପ୍ରଭାରୀ)
    │
    ▼
MASTER / VOLUNTEER (ଧ୍ୟାନ ପ୍ରଚାରକ)
```

| Role | Database Enum | Public Registration? | Activation Process | Assigned Scope | Key Capabilities |
|---|---|:---:|---|---|---|
| **Master / Volunteer** | `master_volunteer` / `volunteer_master` | ✅ Yes | **Instant Active Account** | State-wide or district | Submit Prachar reports with photos, view public Kendra directory, digital ID card, upcoming events. |
| **Centre In-Charge** | `centre_in_charge` / `center_in_charge` | ✅ Yes | **Instant Active Account + Auto Kendra Provisioning** | Assigned Kendra | Manage local Dhyana Kendra operations, timings, add Kendra photos, organize local camps. |
| **District Lead** | `district_lead` / `district_coordinator` | ✅ Yes | **PENDING_APPROVAL (Mandatory State Admin Review)** | Assigned District | Coordinate Kendra network, review local reports, guide volunteers, monitor district activities. Blocked from dashboard until approved. |
| **State Admin** | `state_admin` | ❌ Restricted | **Authorized Setup / Invitation Only** | Statewide (all 30 districts) | Approve/reject District Leads, reassign districts, suspend/reactivate accounts, manage materials, review audit log. |

---

### B. District Lead Application Lifecycle
Candidates applying for District Lead select the role during registration and submit their seva experience and vision for the district:
1. **Candidate Registration**: Account status is set to `PENDING_APPROVAL` with `is_active = FALSE`.
2. **Status Routing**: Unapproved or pending District Leads are automatically redirected to `/district-lead/status`. They cannot access coordinator dashboards or services.
3. **State Admin Approval Console** (`/admin/district-leads`): State Admins can filter across 5 tabs:
   - **Tab A — Pending Applications**: Review candidate experience, phone, email, and requested district.
   - **Tab B — Approved Leads**: View active leads with district reassignment, suspension, and revocation options.
   - **Tab C — Rejected Applications**: View rejection reasons and notes.
   - **Tab D — Suspended Leads**: Temporarily paused leads with one-click reactivation.
   - **Tab E — Application History**: Complete chronological log of all applications.
4. **Administrative Actions & Security Controls**:
   - **Approve**: Confirms or reassigns district, sets status `ACTIVE`, activates account.
   - **Reject**: Requires a mandatory non-empty reason, keeps dashboard access blocked.
   - **Suspend**: Immediately halts district privileges without deleting profile.
   - **Reactivate**: Restores active status.
   - **Reassign**: Transfers coordinator to a different Odisha district.
   - **Revoke**: Reverts user to Master / Volunteer.

All administrative mutations are protected by `SECURITY DEFINER` RPCs that enforce caller role checks, log immutable audit records into `admin_audit_log`, and prevent client-side privilege escalation.

---

## 22. Phase 2.1 — District & Meditation Center Management

### A. Organizational Hierarchy
The PSSM Odisha organizational structure establishes clear reporting lines and operational boundaries:

```
PSSM ODISHA (ରାଜ୍ୟ ସଂଘ)
│
├── State Administration (ରାଜ୍ୟ ପ୍ରଶାସକ)
│   ├── All 30 Districts Oversight
│   └── Multi-Kendra Policy & District Lead Appointments
│
├── Districts (ଜିଲ୍ଲା ସଂଯୋଜନା)
│   ├── District Lead / Coordinator (ଜିଲ୍ଲା ସଂଯୋଜକ - 1 per district)
│   ├── Meditation Centers (ଧ୍ୟାନ କେନ୍ଦ୍ରଗୁଡ଼ିକ - multiple per district)
│   │   ├── Centre In-charge (କେନ୍ଦ୍ର ପ୍ରଭାରୀ - 1 active per center)
│   │   ├── Masters / Senior Practitioners
│   │   └── Volunteers (ସ୍ୱେଚ୍ଛାସେବକ)
│   │
│   └── District Activity Records & Outreach Reports
```

- Each center belongs to **exactly one district**.
- Each district can have **one active District Lead**.
- Each center can have **one active Center In-charge**.

---

### B. 30 Odisha Administrative Districts
All 30 Odisha districts are systematically seeded with standardized `OD-01` to `OD-30` codes, headquarters, contact phone, contact email, and operational notes:

| Code | District Name | Headquarters | Code | District Name | Headquarters |
|:---:|---|---|:---:|---|---|
| `OD-01` | Angul | Angul | `OD-16` | Kandhamal | Phulbani |
| `OD-02` | Balangir | Balangir | `OD-17` | Kendrapara | Kendrapara |
| `OD-03` | Balasore | Baleswar | `OD-18` | Kendujhar (Keonjhar) | Kendujhar |
| `OD-04` | Bargarh | Bargarh | `OD-19` | Khordha | Bhubaneswar |
| `OD-05` | Bhadrak | Bhadrak | `OD-20` | Koraput | Koraput |
| `OD-06` | Boudh | Boudh | `OD-21` | Malkangiri | Malkangiri |
| `OD-07` | Cuttack | Cuttack | `OD-22` | Mayurbhanj | Baripada |
| `OD-08` | Deogarh | Deogarh | `OD-23` | Nabarangpur | Nabarangpur |
| `OD-09` | Dhenkanal | Dhenkanal | `OD-24` | Nayagarh | Nayagarh |
| `OD-10` | Gajapati | Paralakhemundi | `OD-25` | Nuapada | Nuapada |
| `OD-11` | Ganjam | Chhatrapur | `OD-26` | Puri | Puri |
| `OD-12` | Jagatsinghpur | Jagatsinghpur | `OD-27` | Rayagada | Rayagada |
| `OD-13` | Jajpur | Panikoili | `OD-28` | Sambalpur | Sambalpur |
| `OD-14` | Jharsuguda | Jharsuguda | `OD-29` | Subarnapur (Sonepur) | Sonepur |
| `OD-15` | Kalahandi | Bhawanipatna | `OD-30` | Sundargarh | Sundargarh |

---

### C. Role Permissions & Access Control Matrix

| Capability / Action | State Admin | District Lead | Centre In-Charge | Master / Volunteer |
|---|:---:|:---:|:---:|:---:|
| **View 30 Districts Directory** | ✅ Statewide | ✅ Statewide | ✅ Statewide | ✅ Statewide |
| **Edit District Operational Details** (HQ, Phone, Email, Notes) | ✅ Any District | ✅ Own District Only | ❌ No | ❌ No |
| **Edit District Name, Code, or Status** | ✅ Yes | ❌ Blocked | ❌ No | ❌ No |
| **Create New District** | ✅ Yes | ❌ Blocked | ❌ No | ❌ No |
| **Assign District Lead** | ✅ Yes | ❌ Blocked | ❌ No | ❌ No |
| **Create New Kendra** | ✅ Statewide | ✅ In Assigned District | ❌ Blocked | ❌ Blocked |
| **Edit Kendra Operations** (Timings, Capacity, Photos, Contacts) | ✅ Any Kendra | ✅ In Assigned District | ✅ Assigned Kendra Only | ❌ Blocked |
| **Edit Kendra Status, District, Code** | ✅ Yes | ✅ In Assigned District | ❌ Locked / Read-Only | ❌ Blocked |
| **Assign / Remove Centre In-Charge** | ✅ Statewide | ✅ In Assigned District | ❌ Blocked | ❌ Blocked |
| **View Kendra Directory & Filter** | ✅ Full Access | ✅ Full Access | ✅ Full Access | ✅ Full Access |

---

### D. Centre In-Charge Assignment Rules & Workflow

1. **Role Verification**: Candidate user must hold `centre_in_charge` (or `center_in_charge`) role and have active account status (`is_active = TRUE`).
2. **Single Active Center Guard**: A Centre In-charge cannot be active on multiple centers simultaneously. If already assigned to an active center, assignment to a second center is rejected.
3. **Cross-District Boundary**: District Leads cannot assign in-charges to centers outside their assigned district.
4. **Self-Assignment Guard**: District Leads cannot assign themselves as a Centre In-charge.
5. **Removal & Audit Trail**: Removing an in-charge sets their assignment record `is_active = FALSE`, sets `unassigned_at = NOW()`, records the removal reason, and clears the center's `incharge_id`.
6. **Audit History Tracking**: Every assignment and unassignment is logged in the `center_assignments` table with timestamp, assigner ID, candidate ID, center ID, and notes.

---

---

## 14. Registration, User Approval & Dynamic Role Management (Feature Upgrade)

In this upgrade, we implemented a comprehensive role selection, non-blocking onboarding, and administrative role management architecture for PSSM Odisha.

### A. Role Selection on Create Account (`/login`)
The registration experience now incorporates role selection directly into the account creation flow:

1. **Available Public Roles**:
   - **Master / Volunteer (ଧ୍ୟାନ ପ୍ରଚାରକ)**: Immediate access to grassroots outreach, attending sessions, reporting prachar, and viewing kendras.
   - **Centre In-charge (କେନ୍ଦ୍ର ପ୍ରଭାରୀ)**: Immediate access to manage their assigned Dhyana Kendra, schedule meditation sessions, and coordinate local volunteers.
   - **District Coordinator (ଜିଲ୍ଲା ସଂଯୋଜକ)**: Submits application for State Admin review.

2. **Public State Admin Exclusion**:
   - **State Admin accounts cannot be created via public registration under any circumstances**. State Admin privileges can only be appointed by existing State Administrators via the Manage Users dashboard or direct database seeding.

3. **Conditional Registration Fields**:
   - **Master / Volunteer**:
     - District selection (all 30 Odisha districts).
     - Optional Meditation Center dropdown (filtered by the selected district).
   - **Centre In-charge**:
     - District selection.
     - Option to select an **Existing Kendra** or propose a **New Kendra** (name, address, additional info).
   - **District Coordinator**:
     - Requested District dropdown.
     - Relevant Seva Experience (text area).
     - Reason for applying (text area).
     - Vision for developing meditation activities in the district (text area).
     - Mandatory approval notice banner informing applicants that administrative district controls require State Admin review.

---

### B. First-Time District Coordinator Access (Non-Blocking Dashboard)
To prevent frustrating access blocks for newly registered leaders:

1. **Non-Blocking Dashboard Access**:
   - When a District Coordinator registers and logs in for the first time, they **do NOT** encounter a blocked screen or access denied error.
   - They land directly on the **Dashboard** (`/dashboard`).

2. **Prominent Status Banner**:
   - The Dashboard displays a highlighted banner:
     *"Application Pending State Admin Approval: Your District Coordinator application is awaiting State Admin approval. You can use basic PSSM features while your application is being reviewed. District management permissions will become available after approval."*

3. **Accessible Operational Features**:
   - Profile management (`/profile`).
   - Kendras Directory & details (`/centers`, `/centers/:id`).
   - Events Directory & details (`/events`, `/events/:id`).
   - Dhyana Prachar reporting (`/prachar`, `/prachar/new`).

4. **Locked Privileged Features Before Approval**:
   - Creating new districts (`/districts/new`).
   - Editing district headquarters, contacts, or status (`/districts/:id/edit`).
   - Appointing or removing Centre In-charges (`assign_center_incharge`).
   - Creating new Kendras with coordinator authority (`/centers/new`).

5. **Seamless Post-Approval Experience**:
   - Once a State Admin approves the application, all district management privileges automatically unlock across the application without requiring the coordinator to re-register or log out.

---

### C. State Admin Manage Users & Roles Screen (`/admin/users`)
Organized into **5 dedicated, easily navigable tabs**:

| Tab | Purpose & Features |
|---|---|
| **Tab 1: All Users** | Statewide directory of all users. Includes search (name/email/phone), filters (role, district, account status), and sorting (Newest, Oldest, Alphabetical A-Z). Prominent **CHANGE ROLE** button on each card. |
| **Tab 2: Pending Approvals** | Dedicated queue of `PENDING_APPROVAL` applicants. Displays candidate contact details, requested district, seva experience, motivation, and vision. Actions: **Approve**, **Reject** (with mandatory reason), **View Details**. |
| **Tab 3: Active Users** | Active coordinators, in-charges, and volunteers. Quick actions: **CHANGE ROLE**, **Edit Profile**, **Suspend**. |
| **Tab 4: Suspended Users** | Inactive or paused accounts. Actions: **Reactivate**, **CHANGE ROLE**, **Edit Profile**. |
| **Tab 5: Rejected Applications** | Historical log of rejected applications. Displays rejection reason, rejection date, and reviewed by info. Action: **Reconsider & Approve**. |

---

### D. Dedicated "CHANGE ROLE" Modal & Security Guards
Every user card in the State Admin console features a prominent **CHANGE ROLE** button opening a dedicated modal:

1. **Modal Details**:
   - Displays User Name, Email, and current role with a color-coded `RoleBadge`.
   - **New Role Dropdown**: State Admin, District Coordinator, Centre In-charge, Master / Volunteer.
   - **Conditional District Selection**: Mandatory when assigning District Coordinator or Centre In-charge.
   - **Conditional Kendra Selection**: Mandatory when assigning Centre In-charge.
   - **Reason for Role Change**: Mandatory justification recorded for accountability.
   - **Confirmation Checkbox**: Mandatory explicit consent before saving.

2. **Role Transition Rules**:
   - **Volunteer ➔ Centre In-charge**: Promotes volunteer and assigns them to lead a specific Kendra.
   - **Centre In-charge ➔ Volunteer**: Returns coordinator to general seva while preserving historical prachar logs.
   - **Volunteer ➔ District Coordinator**: Promotes volunteer to oversee district operations.
   - **District Coordinator ➔ Volunteer**: Reassigns coordinator upon seva rotation.
   - **Centre In-charge ➔ District Coordinator**: Promotes successful Kendra lead to district leadership.

3. **Strict Security Guards**:
   - **Self-Role Change Guard**: A State Admin cannot modify their own role.
   - **Zero-Admin Demotion Guard**: Demoting the last active State Admin is strictly blocked by PostgreSQL and client validation.
   - **Non-Admin Execution Guard**: Only active State Administrators (`is_active = TRUE` and `role = 'state_admin'`) can execute role changes. All other callers are rejected with `PermissionFailure`.
   - **Immutable Audit Trail**: Every role modification records an immutable log entry in the `role_change_audit` table.

---

### E. Database Migration 12
Run `supabase/migrations/20261108100000_registration_approval_and_role_management.sql` via Supabase SQL Editor:
- Extends `profiles` table with approval and rejection tracking columns: `requested_role`, `approved_by`, `approved_at`, `rejected_by`, `rejected_at`, `rejection_reason`.
- Creates `public.role_change_audit` table with foreign keys, index, and RLS policies (State Admin read-only, client writes denied).
- Installs atomic `SECURITY DEFINER` RPCs:
  - `admin_change_user_role(p_target_user_id, p_new_role, p_district, p_center_id, p_reason)`
  - `admin_approve_user(p_target_user_id, p_assigned_district, p_assigned_center_id)`
  - `admin_reject_user(p_target_user_id, p_rejection_reason)`
  - Updated `register_center_incharge(..., p_existing_center_id)` supporting both proposed and existing Kendra registration.
- Configured in `supabase/schema.sql` (Section 22).










