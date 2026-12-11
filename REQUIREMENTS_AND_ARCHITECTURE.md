# PSSM Odisha Dhyan Pracharak — Master Requirements & Architecture Specification

**Status:** Locked Blueprint (Compiled from full codebase/DB audit + 6-round architecture interrogation)  
**Target Live URL:** `https://pssmodishadhyanprachar.vercel.app/`  
**Supabase Project:** `pssmodisha.com` (`dqmpciirtepeszrxeahw`, Region: `ap-south-1`)  
**Tech Stack:** Flutter Web PWA (`pubspec.yaml`, Riverpod, GoRouter) + Supabase (PostgreSQL, Auth, RLS, Storage, Edge Functions) + Vercel Static Hosting

---

## 1. Product Vision, Platform & Localization

1. **Primary Platform:** **Flutter Web PWA** running on mobile browsers (Android Chrome / iOS Safari) and desktop browsers, with an optional native Android APK in the future.
2. **Release Scope (Lean Launch vs. Phase 2):**
   * **Lean Launch (In Scope):** Public Discovery Portal (`/`), Districts Directory (30 fixed Odisha districts), Dhyana Kendras (Centers + Photos + Co-Incharges), Meditation Events (+ Photos), Field Prachar Reports (+ Photo Proof), Role-Based Auth & Approvals, and Immutable Admin Audit Log.
   * **Permanently Removed:** `/join` (`public_interest_applications`) and `coordinator_invitations` (replaced 100% by self-signup + approval queue).
   * **Deferred to Phase 2:** Materials & Inventory (`materials`, `material_stock`, `material_requests`, `material_transactions` and all 5 `/materials/*` screens) — drop these 4 tables during Lean Launch cleanup and recreate them in Phase 2.
3. **Full 3-Language UI (Odia, English, Hindi):**
   * Every screen (public and authenticated) must support **Odia (`ଓଡ଼ିଆ`), English, and Hindi (`हिन्दी`)** via Flutter localization (`flutter_localizations` + `l10n` ARB files), persisted in `profiles.preferred_language`.
4. **Offline & Low-Network Strategy (Rural Odisha 4G/2G):**
   * Target design: **Offline-first caching + sync** across active modules.
   * *Architectural Reality Check for Web PWA:* Standard native SQLite (`sqflite`) does not run natively in browsers without heavy WASM/OPFS bundles. On **Flutter Web PWA**, implement **IndexedDB / local cache** for read-only Districts, Kendras, and Events plus an **offline draft & auto-retry submission queue** for Prachar Reports; reserve full SQLite sync if/when a native Android APK is shipped.

---

## 2. Role Hierarchy, Onboarding & Approval Rules

| Role (`profiles.role`) | Onboarding & Approval | Core Permissions |
| :--- | :--- | :--- |
| **`state_admin`** | Granted only by another `state_admin` or via direct DB update (never self-signup). | Full read/write across all 30 districts, user approvals/rejections, role changes, District Lead lifecycle, Kendra verification, Event/Prachar overrides, and `admin_audit_log` read access. |
| **`district_coordinator`** *(District Lead)* | Self-signup -> `PENDING_APPROVAL` -> requires **State Admin** approval (`district_lead_applications`). | Manages Kendras, Events, and **approves/returns Prachar Reports** within their `assigned_district`. **Approves/assigns Centre In-charges** in their `assigned_district`. |
| **`center_incharge`** *(Centre In-charge)* | Self-signup -> `PENDING_APPROVAL` -> approved by **State Admin OR District Lead** of that district. | Manages their assigned Kendra(s) via `center_assignments`, publishes Events for their Kendra, uploads Kendra/Event photos, and views center-linked Prachar Reports. |
| **`master_volunteer`** *(Master / Volunteer)* | Self-signup -> **Instant `ACTIVE`** (`register_master_volunteer`, protected by Turnstile CAPTCHA). | Views district Kendras/Events, submits & edits own Prachar Reports, and views own Profile / Digital Member ID (`PSSM-OD-XXXXXX`). |
| **Public Visitor** *(Unauthenticated)* | No login required. | Read-only access at `/` to active Districts, active Kendras (plus public Kendra photos), and published Events (`scheduled`, `ongoing`, `completed`) + Event photos. |

### Lifecycle, Rejection & Re-Application Rules
* **No Invitations:** Remove `coordinator_invitations` completely. All field roles enter via `/signup`.
* **Blocked Self-Reapplication:** Accounts in `REJECTED`, `SUSPENDED`, or `REVOKED` status are blocked from self-reapplying via `/signup` or `register_*` RPCs.
* **Admin Reactivation:** A `state_admin` can reactivate/re-approve a previously rejected/suspended user; all historical `centers` and `prachar_reports` remain intact.

---

## 3. Geography & Dhyana Kendras (`districts`, `centers`, `center_assignments`, `center_photos`)

1. **Fixed 30 Odisha Districts:** The 30 seeded rows in `public.districts` are fixed reference data (`OD-ANG` through `OD-SNG`).
2. **Auto-Generated Center Codes:** Database trigger/function auto-generates sequential codes per district (e.g., `KHO-001`, `PRI-001`) on Kendra creation.
3. **Duplicate Prevention & Verification:**
   * Enforce `UNIQUE (lower(trim(name)), district)` on `public.centers`.
   * New Kendras submitted during Centre In-charge `/signup` start with `status = 'inactive'` (pending verification) until verified by the **District Lead** or **State Admin**.
4. **Co-Incharges (`center_assignments`):**
   * Allow multiple co-In-charges per Kendra via `center_assignments`, while `centers.incharge_id` identifies the single primary contact on the Kendra card.
5. **Location & Photos:**
   * Optional Google Maps link (`map_url`) and optional GPS coordinates (`latitude`, `longitude`).
   * Up to **6 photos** per Kendra (`center_photos` + `center-photos` bucket), **publicly readable (`anon`)** for `active` Kendras.

---

## 4. Events & Prachar Reports (`events`, `event_photos`, `prachar_reports`)

1. **Events:**
   * **Who can publish:** `state_admin`, `district_coordinator` (for their district), and `center_incharge` (for their assigned Kendra) can publish events directly.
   * **Discovery:** Informational events only (`expected_attendees`, `actual_attendees` — no public RSVP). Up to **9 photos** (`event_photos` + `event-photos` bucket) **publicly readable (`anon`)** for published events.
2. **Prachar Reports:**
   * **Approval Authority:** **District Leads** can approve/reject/request corrections (`needs_correction`) for reports in their `assigned_district`; **State Admins** can approve/override statewide. *(Requires updating `guard_prachar_report_status` and `prachar_update_policy` to match Dart `UserRole.canApproveReports`.)*
   * **Mandatory Photo Proof:** Drafts may have 0 photos, but transitioning to `submitted` requires **at least 1 photo** (`array_length(photo_urls, 1) >= 1`), up to 5 photos.
   * **24-Hour Post-Approval Edit Window:** Authors may edit an `approved` report within **24 hours** of approval; any post-approval edit must either reset `status` to `submitted` for re-verification or record the diff in `admin_audit_log`.

---

## 5. Public Portal & Privacy Boundaries

1. **Public Entry at `/`:** Unauthenticated visitors land on the **Public Community Feed** at `/` (Announcements, Online/Offline Events, Approved Prachar Highlights, plus quick links to Kendras, Districts, and Coordinator Sign In). See [COMMUNITY_FEED_SPEC.md](file:///c:/Users/USER/Documents/dhyanajoga/COMMUNITY_FEED_SPEC.md) for the full Feed specification.
2. **Strict PII Privacy:**
   * **Visible to `anon`:** Only official Kendra/District contact fields (`centers.contact_number`, `centers.email`, `districts.contact_number`, `districts.email`).
   * **Never visible to `anon`:** `profiles.phone`, `profiles.email`, `profiles.address`, `profiles.bio`, `prachar_reports`, `admin_audit_log`, or `district_lead_applications`.

---

## 6. Security, Audit Trail & Free-Tier Infrastructure

1. **Auth Hardening:**
   * Enable **Leaked Password Protection** (HaveIBeenPwned) in Supabase Auth.
   * Add **Cloudflare Turnstile CAPTCHA** verification on `/signup` and the `mobile-login` Edge Function before public launch.
   * Revoke `EXECUTE` from `PUBLIC` and `anon` on internal `SECURITY DEFINER` triggers/helpers; drop all unused legacy functions in `public`.
2. **Unified Audit Trail:**
   * Keep one immutable **`admin_audit_log`** table (drop `role_change_audit`), readable **only by `state_admin`** (`TO authenticated`). Log all approvals, rejections, role changes, Kendra verifications, and post-approval report edits.
3. **Free-Tier Storage & Bandwidth Optimization:**
   * Compress all uploaded images client-side (using the `image` package) to **max 1280px / ~300 KB** (JPEG/WebP) before upload.
   * Lower `file_size_limit` on all 4 storage buckets (`center-photos`, `event-photos`, `prachar-photos`, `profile-photos`) from 5 MB to **2 MB**.
4. **Deployment Pipeline:**
   * Flutter Web release builds must pass `--base-href /`, `--dart-define=SUPABASE_URL=...`, `--dart-define=SUPABASE_ANON_KEY=...`, and `--dart-define=APP_ENV=production`, served with [vercel.json](file:///c:/Users/USER/Documents/dhyanajoga/vercel.json) SPA rewrites.

---

## 7. Current Codebase vs. Target Architecture — Actionable Gap List

| Area | Current State (Found in Audit) | Required Change to Match Blueprint |
| :--- | :--- | :--- |
| **Public Routing** | `app_router.dart` redirects all `anon` users to `/login`. | Make `/`, `/centers*`, `/events*`, `/districts*` public; move Coordinator Dashboard to `/dashboard` or authenticated `/` view. |
| **Removed Modules** | `join_pssm_screen.dart`, `/materials/*` routes, and 5 DB tables (`public_interest_applications`, `coordinator_invitations`, 4 `material_*` tables, `role_change_audit`) still exist. | Remove `/join`, `/materials/*` UI & routes; drop those 7 tables + unused RPCs cleanly in a Lean Launch migration. |
| **Storage RLS** | `center-photos` and `event-photos` buckets have **0 policies** on `storage.objects`. | Add `anon`+`authenticated` `SELECT` policies (for active Kendras/published Events) and scoped `INSERT`/`UPDATE`/`DELETE` policies. |
| **District Lead Authority** | `admin_approve_user`, `assign_center_incharge`, `guard_prachar_report_status`, and `prachar_update_policy` are `state_admin`-only. | Allow `district_coordinator` to approve Centre In-charges, verify Kendras, and approve/return Prachar Reports in their `assigned_district`. |
| **Prachar Report Rules** | Trigger locks `approved` reports permanently and allows 0 photos on submit. | Require `>= 1` photo on `submitted`; allow author edit within 24h of approval (with re-submission/audit). |
| **Localization** | Only `UserRole.odiaLabel` and `preferred_language` exist. | Add `flutter_localizations` + `intl` ARB translations for English, Odia (`ଓଡ଼ିଆ`), and Hindi (`हिन्दी`). |
| **Image Compression** | `file_size_limit` is 5 MB across buckets. | Enforce client-side compression (~300 KB, max 1280px) and set bucket `file_size_limit = 2097152` (2 MB). |
| **Docs Sync** | `AGENTS.md` says Next.js/Tailwind; `CORE_TEAM_LAUNCH_GUIDE.md` says invite-only. | Update `AGENTS.md` and `CORE_TEAM_LAUNCH_GUIDE.md` to reflect Flutter Web PWA + self-signup + approval flow. |
