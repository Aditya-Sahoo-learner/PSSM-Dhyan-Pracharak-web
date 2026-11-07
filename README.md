# PSSM Odisha Dhyan Pracharak

> **Mobile-First Progressive Web App (PWA) & Operations Platform**  
> Pyramid Spiritual Societies Movement (PSSM), Odisha

---

## 🧘 Overview & Mission

PSSM Odisha Dhyan Pracharak is a dedicated, zero-budget, mobile-first coordination platform built to empower **State Admins, District Coordinators, Center In-charges, Masters, and Volunteers** across all 30 districts of Odisha.

The platform streamlines:
- **Dhyana Kendra Directory**: Managing pyramids, meditation halls, and daily meditation timings.
- **Prachar Reports**: Fast, offline-resilient field logging of village workshops, school sessions, and book distributions with private photo attachments.
- **Events & Retreats**: State and district level full moon meditation camps and workshops.
- **State Admin Queue**: Rapid approvals for Kendra affiliations, material allocations, user onboarding, and role assignments.
- **Materials & Literature Management**: End-to-end tracking of books, pamphlets, pyramid caps, and banners from state warehouses to kendras.
- **Digital Member Identification**: Immutable unique Member ID (`PSSM-OD-000001`) and official Digital ID Cards (`/id-card`).

---

## 🏛️ Architectural Foundation (Phase 1)

```
dhyanajoga/
├── .env.example              # Safe environment variable template (No secrets in git)
├── .env                      # Local environment configuration
├── analysis_options.yaml     # Strict Flutter linting & quality rules
├── pubspec.yaml              # Lean, free-tier-friendly dependencies
├── web/
│   ├── index.html            # PWA web bootstrap & update-checking service worker
│   ├── manifest.json         # PWA installation manifest (standalone mode)
│   └── icons/                # High-res and maskable PWA app icons (192px & 512px)
├── android/                  # Android mobile platform configuration
└── lib/
    ├── main.dart             # Application bootstrap & ProviderScope initialization
    ├── config/               # Safe environment loader & application metadata
    ├── core/
    │   ├── constants/        # M3 colors, dimensions, typography, 30 Odisha districts
    │   ├── errors/           # Typed Failure and AppException classes
    │   └── utils/            # Structured logger & responsive layout utilities
    ├── features/             # Modular feature packages (Splash, Auth, Dashboard, etc.)
    ├── models/               # Domain models & UserRole definitions
    ├── routing/              # Declarative go_router routes & path constants
    ├── services/             # Supabase & network connectivity providers
    ├── shared/widgets/       # Accessible M3 buttons, responsive scaffold, role badges
    └── theme/                # Peaceful white background + saffron primary accent
```

---

## 🎨 Theme & Accessibility Design Decisions

- **Peaceful White Surface (`#FAF9F6` & `#FFFFFF`)**: Evokes the serenity, clarity, and peace of meditation while providing maximum legibility.
- **Saffron Primary Accent (`#E65100`)**: Deep spiritual saffron honoring PSSM tradition and pyramid wisdom.
- **High-Contrast Dark Typography (`#1A1C1E`)**: Optimized for outdoor readability in Odisha daylight.
- **48dp+ Mobile Touch Targets**: All buttons, form fields, and navigation icons comply with WCAG 2.1 AAA touch target standards for seamless one-handed thumb usage on mobile.
- **Network Resilience Simulator**: Integrated top-bar banner to test offline operation for rural field work.

---

## 👥 Role-Based Access Hierarchy

1. **State Admin (ରାଜ୍ୟ ପ୍ରଶାସକ)**: Unrestricted access across all 30 Odisha districts, state-level approval queues, material allocation, and analytical reports.
2. **District Coordinator (ଜିଲ୍ଲା ସଂଯୋଜକ)**: Scoped strictly to their assigned district. Oversees Kendras, assigns masters, and validates local prachar.
3. **Center In-Charge (କେନ୍ଦ୍ର ପ୍ରଭାରୀ)**: Scoped strictly to their assigned Dhyana Kendra. Manages daily meditation timings and local records.
4. **Master / Volunteer (ଧ୍ୟାନ ପ୍ରଚାରକ)**: Field workers conducting village and school camps. Can submit and view only their own prachar reports.

---

## 🚀 Local Setup Instructions

### 1. Prerequisites
- **Flutter SDK**: `>=3.19.0` (Dart `>=3.3.0`)
- **Google Chrome** (for web & PWA testing) or an Android device/emulator

### 2. Environment Configuration
Clone the repository and prepare your local environment file:
```bash
# Copy the safe template
cp .env.example .env
```
*(Default safe placeholders are preconfigured for Phase 1 preview without requiring a live Supabase project yet).*

### 3. Install Dependencies
```bash
flutter pub get
```

### 4. Run the Application
- **Run in Chrome (Web / PWA)**:
  ```bash
  flutter run -d chrome
  ```
- **Run on Android Debug Mode**:
  ```bash
  flutter run -d android
  ```

### 5. Build for Web / PWA Deployment
```bash
flutter build web --release \
  --dart-define=SUPABASE_URL=https://your-project.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=your-anon-key \
  --dart-define=APP_ENV=production
```
*(The generated `build/web` directory is ready to deploy directly on free static hosts like Cloudflare Pages, Firebase Hosting, or Vercel. SPA routing is supported via `web/_redirects`).*

---

## 🗄️ Database Migrations (In Chronological Order)

All schema changes are tracked as timestamped SQL migrations in `supabase/migrations/` and mirrored in `supabase/schema.sql`:

| Order | Migration File | Scope & Contents |
|---|---|---|
| **1** | `20261105000000_phase2_schema_and_rls.sql` | Baseline PostgreSQL schema, tables (`profiles`, `centers`, `prachar_reports`, `events`, `coordinator_invitations`), baseline RLS, and triggers. |
| **2** | `20261107000000_phase5_storage_policies.sql` | Storage bucket provisioning (`prachar-photos`) and initial storage RLS policies. |
| **3** | `20261107010000_phase5_storage_read_policy_fix.sql` | Hardened storage read policies with district isolation. |
| **4** | `20261107020000_phase6_user_management_and_audit.sql` | Strict invitation-only access, `admin_audit_logs`, State Admin RPC functions, Zero-Admin guard. |
| **5** | `20261107030000_phase7_public_interest_and_access_control.sql` | Public interest applications, anonymous rate-limited RPC `submit_public_interest_application`, district coordinator isolation. |
| **6** | `20261107040000_phase8_materials_and_distribution.sql` | Materials, inventory stock, requests, and transactions audit trail with inventory reduction guard. |
| **7** | `20261107050000_pre_pilot_part_a.sql` | App rebranding, immutable Member ID sequence (`PSSM-OD-XXXXXX`), profile enhancements (address, bio, language, photo_path column). |
| **8** | `20261107060000_pre_pilot_part_b.sql` | Private `profile-photos` storage bucket, storage RLS policies, `update_my_profile_photo` RPC, and avatar update security. |

---

## 🗺️ Development Phases & Current Status

| Phase | Milestone | Scope | Status |
|---|---|---|---|
| **Phase 1** | **Foundation** | Flutter, Riverpod, go_router, M3 Saffron theme, PWA web manifest, placeholder screens | **COMPLETE** |
| **Phase 2** | **Auth & Database** | Supabase Auth (Passwordless Magic Link), PostgreSQL tables, RLS policies | **COMPLETE** |
| **Phase 3** | **Kendras & Directory** | Live Centers directory, search/filters, Add/Edit Kendra, People directory, My Profile | **COMPLETE** |
| **Phase 4** | **Prachar & Events** | Field activity submission, private photo attachments, event scheduling, attendance | **COMPLETE** |
| **Phase 5** | **Storage Security** | Storage RLS policies, signed URL photo viewing, district coordinator photo boundaries | **COMPLETE** |
| **Phase 6** | **State Admin Management** | Invitation-only access enforcement, audit logging, coordinator onboarding, zero-admin guard | **COMPLETE** |
| **Phase 7** | **Public Interest (Join PSSM)** | No-sign-in public form, rate-limited RPC, core-team application review workflow | **COMPLETE** |
| **Phase 8** | **Materials & Literature** | Tracking books, caps, pamphlets from State HQ to centers (Deactivated on standby) | **STANDBY (Flagged)** |
| **Pre-Pilot** | **Rebranding & Identity** | Renamed to PSSM Odisha Dhyan Pracharak, Member ID (`PSSM-OD-XXXXXX`), Digital ID Card, Profile Photos | **COMPLETE** |
| **Core Pilot**| **Core Team Private Pilot** | Production PWA audit, Zero secrets, Cloudflare Pages readiness, Launch Guide, Feedback templates | **ACTIVE PILOT** |
