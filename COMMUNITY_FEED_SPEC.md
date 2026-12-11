# PSSM Odisha Dhyan Pracharak — Community Feed Specification

**Status:** Locked Blueprint (Compiled from 6-round architecture & UX interrogation)  
**Target Entry Points:**
* **Unauthenticated (`anon`):** `/` renders the **Public Community Feed** (with quick links to Kendras, Events, Districts, and Coordinator Sign In / Sign Up).
* **Authenticated Users:** `/` remains the **Coordinator Dashboard** (with a prominent Community Feed preview/section and 1-tap access to the full Feed stream).

---

## 1. Feed Mix, Ranking, Filtering & Aging Rules

1. **Unified Feed Sources:**
   * **Official Announcements** (`public.announcements`)
   * **Online, Hybrid & Offline Events** (`public.events`)
   * **Approved Field Prachar Stories** (`public.prachar_reports` where `status = 'approved'`)
2. **Ranking & Pinning:**
   * **Pinned Announcements at the top:**
     * Up to **2** statewide pinned announcements (`state_admin` only) when viewing All Odisha.
     * Up to **1** district-pinned announcement (`district_coordinator` for their `assigned_district`) when filtered to that district.
   * **Chronological Stream below pins:** Unified stream sorted by `feed_timestamp DESC` (`published_at` / `event_date` / `approved_at`).
3. **Filter Bar (360px Mobile-First):**
   * **Scope Toggle:** `My District` (default for District Leads, Centre In-charges, Volunteers) <-> `All Odisha` (default for `anon` and State Admins).
   * **Horizontal Filter Chips:** `All`, `Announcements`, `Online Events`, `Offline Kendras`, `Prachar Stories`.
4. **Aging & Expiry:**
   * **Announcements:** Hidden automatically once `expires_at < now()`.
   * **Completed Events:** Stay in the Feed for **7 days** after `event_date` (highlighting `actual_attendees` impact), then drop from the default Feed while remaining searchable/filterable in `/events` -> Past Events.
   * **Cancelled Events:** Never shown in the Feed.

---

## 2. Database Schema & Storage Extensions

### 2.1 New Table: `public.announcements`
```sql
CREATE TABLE public.announcements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'general'
    CHECK (category IN ('general', 'camp', 'urgent', 'circular')),
  visibility TEXT NOT NULL DEFAULT 'public'
    CHECK (visibility IN ('public', 'all_logged_in', 'leads_and_admins_only')),
  district TEXT REFERENCES public.districts(name) ON UPDATE CASCADE ON DELETE RESTRICT, -- NULL = All Odisha
  image_path TEXT, -- optional 1 flyer image in `announcement-photos` (<= 300 KB)
  action_url TEXT,
  action_label TEXT,
  is_pinned BOOLEAN NOT NULL DEFAULT false,
  expires_at TIMESTAMPTZ,
  author_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
```
* **Publishing Authority:**
  * `state_admin`: Can create/edit/delete statewide (`district IS NULL`) or district-specific announcements, and set `is_pinned = true` statewide (max 2 active statewide pins enforced in trigger/RPC).
  * `district_coordinator`: Can create/edit/delete announcements **only** for `district = current_user_district()`, and set `is_pinned = true` for **max 1** active pin in their district.
* **Visibility Matrix:**
  * `public`: Visible to `anon` + all logged-in roles.
  * `all_logged_in`: Visible to all active authenticated roles (`state_admin`, `district_coordinator`, `center_incharge`, `master_volunteer`).
  * `leads_and_admins_only`: Visible only to active `state_admin`, `district_coordinator`, and `center_incharge` (hidden from `master_volunteer` and `anon`).

### 2.2 Extend `public.events` for Online & Hybrid Events
```sql
ALTER TABLE public.events
  ADD COLUMN IF NOT EXISTS delivery_mode TEXT NOT NULL DEFAULT 'offline'
    CHECK (delivery_mode IN ('offline', 'online', 'hybrid')),
  ADD COLUMN IF NOT EXISTS meeting_url TEXT,
  ADD COLUMN IF NOT EXISTS meeting_platform TEXT
    CHECK (meeting_platform IS NULL OR meeting_platform IN ('zoom', 'google_meet', 'youtube', 'other')),
  ADD COLUMN IF NOT EXISTS event_language TEXT NOT NULL DEFAULT 'odia'
    CHECK (event_language IN ('odia', 'hindi', 'english', 'multilingual'));
```
* Public (`anon`) visitors can see `meeting_url` and tap **"Join Online"** on published online/hybrid events.

### 2.3 Interactions: `public.feed_reactions` ("Atmavandan 🙏") & `public.event_attendees` ("I'm Attending")
```sql
CREATE TABLE public.feed_reactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  target_type TEXT NOT NULL CHECK (target_type IN ('announcement', 'event', 'prachar_report')),
  target_id UUID NOT NULL,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  reaction_type TEXT NOT NULL DEFAULT 'atmavandan' CHECK (reaction_type = 'atmavandan'),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (target_type, target_id, user_id, reaction_type)
);

CREATE TABLE public.event_attendees (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (event_id, user_id)
);
```
* **Atmavandan 🙏:** Logged-in active users can toggle 1 reaction per post; total counts are visible to everyone (`anon` + logged-in), while `anon` cannot toggle.
* **I'm Attending:** Logged-in active users can toggle attendance on Events. Total count is visible to everyone; the attendee list (displaying **only** `full_name`, `role`, and `assigned_district` — never `phone` or `email`) is visible to all logged-in users via a safe `get_event_attendees(p_event_id)` RPC.
* **No Comments:** Comments are intentionally excluded to avoid moderation overhead.
* **Share to WhatsApp:** Available on every card (clean deep link + summary text).

### 2.4 Prachar Reports & Storage Privacy in the Public Feed
* All `approved` Prachar Reports auto-publish to both `anon` and logged-in Feeds.
* **Safe Public Projection (`get_community_feed` `SECURITY DEFINER` RPC):**
  * When `auth.uid() IS NULL` (`anon`), `author_name` and `lead_master_name` are **masked** to `"PSSM <District> Team"` (or the linked Kendra name) so personal volunteer names/phones are never leaked.
  * When authenticated, authorized coordinator/team attribution is shown (still without personal phones/emails).
* **Storage Policies:**
  * New `announcement-photos` bucket (max **2 MB**, client-compressed to **<= 300 KB / 1280px**), public `SELECT` for `visibility = 'public'` announcements.
  * Update `prachar-photos` `SELECT` policy on `storage.objects` to allow `anon` read **only** when the linked `prachar_reports.status = 'approved'` (keeping `draft`, `submitted`, `needs_correction`, `rejected` photos strictly private).

---

## 3. Media, Pagination & Offline PWA Strategy

1. **Pagination:** Fetch **15 items per page** via `get_community_feed(p_filter, p_district, p_limit, p_offset)` with pull-to-refresh and "Load More" / infinite scroll.
2. **Bandwidth Optimization (4G/2G):**
   * Multi-photo Prachar and Event cards load **only the primary/first thumbnail** + a `+N` badge in the Feed; remaining photos load lazily only when the user taps/swipes into the gallery.
   * All uploaded announcement flyers and event/prachar photos are compressed client-side to **<= 300 KB / max 1280px**.
3. **Offline Cache:** Cache the latest **15–20 Feed items** in `SharedPreferences` (`OfflineCacheService`) for offline reading.
4. **3-Language Localization (EN / ଓଡ଼ିଆ / हिन्दी):**
   * Translate all Feed UI chrome, filter chips, **"Atmavandan 🙏"**, **"I'm Attending"**, **"Join Online"**, and **"Share to WhatsApp"** labels via `AppStrings`.
   * User-entered Announcement/Event/Prachar titles and bodies render as written by the author.

---

## 4. Vertical Implementation Slices

1. **Feed Slice 1 (SQL & Storage):** Create `announcements`, `feed_reactions`, `event_attendees`, `events` online columns, `announcement-photos` bucket + RLS, `prachar-photos` `anon` approved-only read policy, and `get_community_feed` / `toggle_feed_reaction` / `toggle_event_attending` / `get_event_attendees` RPCs.
2. **Feed Slice 2 (Feed UI & Public `/` Entry):** Build `FeedScreen`, `FeedCard` variants (Announcement, Online/Offline Event, Prachar Story), filter chips, `My District / All Odisha` toggle, 15-item pagination, lazy `+N` photo badge, and offline cache; wire `/` for `anon` + Dashboard Feed section for logged-in users.
3. **Feed Slice 3 (Announcements & Online Events Authoring):** Build Announcement create/edit/pin UI (State Admin & District Lead) and extend `EventFormScreen` with `delivery_mode`, `meeting_url`, `meeting_platform`, and `event_language`.
4. **Feed Slice 4 (Interactions & Sharing):** Wire **Atmavandan 🙏**, **I'm Attending** + attendee list modal, **Share to WhatsApp**, and EN/OR/HI translations.
