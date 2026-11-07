-- Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
-- ==============================================================================
-- PSSM ODISHA COORDINATOR HUB - SUPABASE DATABASE MIGRATION (PHASE 2)
-- ==============================================================================
--
-- What this file does:
-- Sets up the complete PostgreSQL database structure for PSSM Odisha:
-- 1. Creates the 5 core tables: profiles, centers, prachar_reports, events, material_requests.
-- 2. Sets up automatic updated_at timestamp triggers.
-- 3. Sets up a secure trigger on auth.users to auto-create user profiles upon sign-up.
-- 4. Creates helper security functions (current_user_role, is_state_admin, etc.).
-- 5. Enables Row Level Security (RLS) on all tables with strict role-based policies.
-- 6. Adds database-level security triggers against role elevation and unauthorized report approvals.
-- 7. Configures a private Supabase Storage bucket for field prachar photos.
--
-- Security note:
-- Real data isolation is enforced at the database layer through Row Level Security (RLS).
-- Even if an unauthorized user calls the database API directly, RLS blocks them.
--
-- Never use or expose the Supabase "service_role" key in client apps or repositories.
-- Only use the public "anon" key.
-- ==============================================================================

-- Enable UUID extension if not already available
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ==============================================================================
-- 1. REUSABLE TIMESTAMP TRIGGER FUNCTION
-- ==============================================================================
-- What this does: Automatically updates the `updated_at` column whenever a row is modified.
CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

-- ==============================================================================
-- 2. TABLE: PROFILES (User accounts, roles, and district assignments)
-- ==============================================================================
-- Linked 1-to-1 with Supabase auth.users.
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL DEFAULT '',
  phone TEXT,
  role TEXT NOT NULL DEFAULT 'master_volunteer'
    CHECK (role IN ('state_admin', 'district_coordinator', 'center_incharge', 'master_volunteer')),
  assigned_district TEXT,
  assigned_center_id UUID,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Index for speedy role and district scoping queries
CREATE INDEX IF NOT EXISTS idx_profiles_role ON public.profiles(role);
CREATE INDEX IF NOT EXISTS idx_profiles_district ON public.profiles(assigned_district);
CREATE INDEX IF NOT EXISTS idx_profiles_center ON public.profiles(assigned_center_id);

-- Auto-update timestamp trigger
DROP TRIGGER IF EXISTS trigger_profiles_updated_at ON public.profiles;
CREATE TRIGGER trigger_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ==============================================================================
-- 3. TABLE: CENTERS (Dhyana Kendras & Pyramids across Odisha)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.centers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  district TEXT NOT NULL,
  block TEXT,
  village_or_city TEXT,
  address TEXT,
  map_url TEXT,
  center_type TEXT NOT NULL DEFAULT 'Pyramid Kendra',
  seating_capacity INT DEFAULT 50 CHECK (seating_capacity >= 0),
  meditation_timings TEXT DEFAULT '6:00 AM & 6:00 PM',
  incharge_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  status TEXT NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'under_construction', 'inactive')),
  photo_url TEXT,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Foreign key linking profile's assigned center back to centers table safely
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'fk_profiles_assigned_center'
  ) THEN
    ALTER TABLE public.profiles
      ADD CONSTRAINT fk_profiles_assigned_center
      FOREIGN KEY (assigned_center_id) REFERENCES public.centers(id) ON DELETE SET NULL;
  END IF;
END $$;

-- Indexes for center queries by district and in-charge
CREATE INDEX IF NOT EXISTS idx_centers_district ON public.centers(district);
CREATE INDEX IF NOT EXISTS idx_centers_status ON public.centers(status);
CREATE INDEX IF NOT EXISTS idx_centers_incharge ON public.centers(incharge_id);

-- Auto-update timestamp trigger
DROP TRIGGER IF EXISTS trigger_centers_updated_at ON public.centers;
CREATE TRIGGER trigger_centers_updated_at
  BEFORE UPDATE ON public.centers
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ==============================================================================
-- 4. TABLE: PRACHAR_REPORTS (Field outreach & meditation activity reports)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.prachar_reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  district TEXT NOT NULL,
  center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  activity_type TEXT NOT NULL DEFAULT 'Village Meditation',
  location_name TEXT NOT NULL,
  activity_date DATE NOT NULL DEFAULT CURRENT_DATE,
  lead_master_name TEXT,
  attendee_count INT NOT NULL DEFAULT 0 CHECK (attendee_count >= 0),
  first_time_meditator_count INT NOT NULL DEFAULT 0 CHECK (first_time_meditator_count >= 0),
  literature_distributed INT NOT NULL DEFAULT 0 CHECK (literature_distributed >= 0),
  summary TEXT,
  photo_urls TEXT[] NOT NULL DEFAULT '{}',
  status TEXT NOT NULL DEFAULT 'draft'
    CHECK (status IN ('draft', 'submitted', 'approved', 'needs_correction', 'rejected')),
  admin_comment TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Indexes for filtering prachar reports
CREATE INDEX IF NOT EXISTS idx_prachar_author ON public.prachar_reports(author_id);
CREATE INDEX IF NOT EXISTS idx_prachar_district ON public.prachar_reports(district);
CREATE INDEX IF NOT EXISTS idx_prachar_center ON public.prachar_reports(center_id);
CREATE INDEX IF NOT EXISTS idx_prachar_status ON public.prachar_reports(status);
CREATE INDEX IF NOT EXISTS idx_prachar_date ON public.prachar_reports(activity_date);

-- Auto-update timestamp trigger
DROP TRIGGER IF EXISTS trigger_prachar_reports_updated_at ON public.prachar_reports;
CREATE TRIGGER trigger_prachar_reports_updated_at
  BEFORE UPDATE ON public.prachar_reports
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ==============================================================================
-- 5. TABLE: EVENTS (Workshops, Full-Moon Dhyana Camps, Retreats)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  district TEXT NOT NULL,
  center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  venue TEXT NOT NULL,
  event_date DATE NOT NULL,
  start_time TIME,
  end_time TIME,
  event_type TEXT NOT NULL DEFAULT 'Full Moon Meditation',
  organizer_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  expected_attendees INT DEFAULT 0 CHECK (expected_attendees >= 0),
  actual_attendees INT CHECK (actual_attendees IS NULL OR actual_attendees >= 0),
  status TEXT NOT NULL DEFAULT 'scheduled'
    CHECK (status IN ('scheduled', 'ongoing', 'completed', 'cancelled')),
  description TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Indexes for event calendar lookups
CREATE INDEX IF NOT EXISTS idx_events_district ON public.events(district);
CREATE INDEX IF NOT EXISTS idx_events_date ON public.events(event_date);
CREATE INDEX IF NOT EXISTS idx_events_status ON public.events(status);

-- Auto-update timestamp trigger
DROP TRIGGER IF EXISTS trigger_events_updated_at ON public.events;
CREATE TRIGGER trigger_events_updated_at
  BEFORE UPDATE ON public.events
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ==============================================================================
-- 6. TABLE: MATERIAL_REQUESTS (Pyramid caps, books, audio systems, banners)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.material_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  requester_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  district TEXT NOT NULL,
  center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  item_type TEXT NOT NULL,
  quantity INT NOT NULL DEFAULT 1 CHECK (quantity > 0),
  request_status TEXT NOT NULL DEFAULT 'pending'
    CHECK (request_status IN ('pending', 'approved', 'dispatched', 'delivered', 'rejected')),
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Indexes for material requests
CREATE INDEX IF NOT EXISTS idx_material_district ON public.material_requests(district);
CREATE INDEX IF NOT EXISTS idx_material_requester ON public.material_requests(requester_id);
CREATE INDEX IF NOT EXISTS idx_material_status ON public.material_requests(request_status);

-- Auto-update timestamp trigger
DROP TRIGGER IF EXISTS trigger_material_requests_updated_at ON public.material_requests;
CREATE TRIGGER trigger_material_requests_updated_at
  BEFORE UPDATE ON public.material_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ==============================================================================
-- 7. NEW USER SIGN-UP TRIGGER (Auto-creates safe default profile from auth.users)
-- ==============================================================================
-- Security notes:
-- 1. Always assigns 'master_volunteer' role regardless of user metadata.
-- 2. Never assigns 'state_admin' or district/center privileges at sign-up.
-- 3. Uses search_path = public, auth, pg_temp to prevent path injection.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_full_name TEXT;
  v_phone TEXT;
BEGIN
  v_full_name := COALESCE(
    NEW.raw_user_meta_data->>'full_name',
    SPLIT_PART(NEW.email, '@', 1)
  );

  v_phone := COALESCE(NEW.phone, NEW.raw_user_meta_data->>'phone');

  INSERT INTO public.profiles (
    id,
    full_name,
    phone,
    role,
    assigned_district,
    assigned_center_id,
    is_active
  ) VALUES (
    NEW.id,
    v_full_name,
    v_phone,
    'master_volunteer', -- Always default to volunteer; admin rights granted manually by State Admin
    NULL,
    NULL,
    true
  )
  ON CONFLICT (id) DO UPDATE
  SET
    updated_at = now(),
    full_name = EXCLUDED.full_name;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- ==============================================================================
-- 8. SECURITY HELPER FUNCTIONS FOR ROW LEVEL SECURITY (RLS)
-- ==============================================================================
-- Security notes:
-- 1. STABLE and SECURITY DEFINER ensure queries run with system permissions without
--    triggering recursive RLS policy loops on public.profiles.
-- 2. Explicit search_path prevents search-path hijacking attacks.
-- 3. (SELECT auth.uid()) evaluates cleanly within Postgres query optimizer.

CREATE OR REPLACE FUNCTION public.current_user_role()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
  SELECT role FROM public.profiles WHERE id = (SELECT auth.uid()) LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.current_user_district()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
  SELECT assigned_district FROM public.profiles WHERE id = (SELECT auth.uid()) LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.current_user_center_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
  SELECT assigned_center_id FROM public.profiles WHERE id = (SELECT auth.uid()) LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.current_user_is_active()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
  SELECT COALESCE((SELECT is_active FROM public.profiles WHERE id = (SELECT auth.uid()) LIMIT 1), false);
$$;

CREATE OR REPLACE FUNCTION public.is_state_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
  SELECT COALESCE((SELECT role FROM public.profiles WHERE id = (SELECT auth.uid()) LIMIT 1) = 'state_admin', false);
$$;

-- ==============================================================================
-- 9. DEFENSE-IN-DEPTH SECURITY TRIGGERS (ROLE ELEVATION & REPORT GUARDS)
-- ==============================================================================

-- 9.1 Profile Updates Guard: Prevents non-admins from changing roles, districts, centers, or active status
CREATE OR REPLACE FUNCTION public.guard_profile_updates()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  -- If not a state admin, strictly forbid changing administrative fields
  IF NOT public.is_state_admin() THEN
    -- Prevent self-promotion to state_admin or role switching
    IF NEW.role IS DISTINCT FROM OLD.role THEN
      RAISE EXCEPTION 'Access denied: You cannot change your own user role.';
    END IF;

    -- Prevent self-assignment of district
    IF NEW.assigned_district IS DISTINCT FROM OLD.assigned_district THEN
      RAISE EXCEPTION 'Access denied: You cannot change your assigned district.';
    END IF;

    -- Prevent self-assignment of center
    IF NEW.assigned_center_id IS DISTINCT FROM OLD.assigned_center_id THEN
      RAISE EXCEPTION 'Access denied: You cannot change your assigned center.';
    END IF;

    -- Prevent reactivation or tampering with active status
    IF NEW.is_active IS DISTINCT FROM OLD.is_active THEN
      RAISE EXCEPTION 'Access denied: You cannot change your account active status.';
    END IF;

    -- Deactivated accounts cannot edit anything
    IF OLD.is_active = false THEN
      RAISE EXCEPTION 'Access denied: Inactive accounts cannot update profile details.';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_guard_profile_updates ON public.profiles;
CREATE TRIGGER trigger_guard_profile_updates
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_profile_updates();

-- 9.2 Prachar Report Status Guard: Prevents volunteers from approving reports or tampering with admin comments
CREATE OR REPLACE FUNCTION public.guard_prachar_report_status()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  IF NOT public.is_state_admin() THEN
    -- Author must always be the authenticated user
    IF NEW.author_id <> auth.uid() THEN
      RAISE EXCEPTION 'Access denied: You can only create or edit your own prachar reports.';
    END IF;

    -- Inactive accounts cannot submit or modify reports
    IF NOT public.current_user_is_active() THEN
      RAISE EXCEPTION 'Access denied: Inactive accounts cannot submit or update reports.';
    END IF;

    -- On INSERT: volunteers can only create draft or submitted reports with no admin comment
    IF TG_OP = 'INSERT' THEN
      IF NEW.status NOT IN ('draft', 'submitted') THEN
        RAISE EXCEPTION 'Access denied: New reports must start with status "draft" or "submitted".';
      END IF;

      IF NEW.admin_comment IS NOT NULL THEN
        RAISE EXCEPTION 'Access denied: Only State Admins can add admin comments.';
      END IF;
    END IF;

    -- On UPDATE: volunteers cannot approve, reject, or request corrections, nor modify admin comment
    IF TG_OP = 'UPDATE' THEN
      IF OLD.status = 'approved' THEN
        RAISE EXCEPTION 'Access denied: Approved reports are finalized and cannot be modified.';
      END IF;

      IF NEW.status IN ('approved', 'rejected', 'needs_correction') AND NEW.status IS DISTINCT FROM OLD.status THEN
        RAISE EXCEPTION 'Access denied: Only State Admins can approve, reject, or request corrections.';
      END IF;

      IF NEW.admin_comment IS DISTINCT FROM OLD.admin_comment THEN
        RAISE EXCEPTION 'Access denied: Only State Admins can modify admin comments.';
      END IF;

      IF NEW.author_id IS DISTINCT FROM OLD.author_id THEN
        RAISE EXCEPTION 'Access denied: You cannot change the author of a prachar report.';
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_guard_prachar_report_status ON public.prachar_reports;
CREATE TRIGGER trigger_guard_prachar_report_status
  BEFORE INSERT OR UPDATE ON public.prachar_reports
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_prachar_report_status();

-- ==============================================================================
-- 10. ROW LEVEL SECURITY (RLS) POLICIES
-- ==============================================================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.centers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.prachar_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.material_requests ENABLE ROW LEVEL SECURITY;

-- ------------------------------------------------------------------------------
-- RLS POLICIES: PROFILES
-- ------------------------------------------------------------------------------
DROP POLICY IF EXISTS "profiles_select_policy" ON public.profiles;
CREATE POLICY "profiles_select_policy" ON public.profiles
  FOR SELECT
  TO authenticated
  USING (
    id = (SELECT auth.uid())
    OR public.is_state_admin()
    OR (
      public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND assigned_district = public.current_user_district()
    )
    OR (
      public.current_user_role() = 'center_incharge'
      AND public.current_user_center_id() IS NOT NULL
      AND assigned_center_id = public.current_user_center_id()
    )
  );

DROP POLICY IF EXISTS "profiles_update_policy" ON public.profiles;
CREATE POLICY "profiles_update_policy" ON public.profiles
  FOR UPDATE
  TO authenticated
  USING (
    id = (SELECT auth.uid()) OR public.is_state_admin()
  )
  WITH CHECK (
    public.is_state_admin()
    OR (
      id = (SELECT auth.uid())
      AND public.current_user_is_active() = true
      AND role = public.current_user_role()
      AND assigned_district IS NOT DISTINCT FROM public.current_user_district()
      AND assigned_center_id IS NOT DISTINCT FROM public.current_user_center_id()
      AND is_active = true
    )
  );

DROP POLICY IF EXISTS "profiles_delete_policy" ON public.profiles;
CREATE POLICY "profiles_delete_policy" ON public.profiles
  FOR DELETE
  TO authenticated
  USING (public.is_state_admin());

-- ------------------------------------------------------------------------------
-- RLS POLICIES: CENTERS
-- ------------------------------------------------------------------------------
-- Strict Scoping:
-- - State Admin: access all centers.
-- - District Coordinator: access only centers in their assigned district.
-- - Center In-charge: access ONLY their assigned center (cannot access other centers).
-- - Master / Volunteer: access only their assigned center or centers in their assigned district.
DROP POLICY IF EXISTS "centers_select_policy" ON public.centers;
CREATE POLICY "centers_select_policy" ON public.centers
  FOR SELECT
  TO authenticated
  USING (
    public.is_state_admin()
    OR (
      public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
    OR (
      public.current_user_role() = 'center_incharge'
      AND public.current_user_center_id() IS NOT NULL
      AND id = public.current_user_center_id()
    )
    OR (
      public.current_user_role() = 'master_volunteer'
      AND (
        (public.current_user_center_id() IS NOT NULL AND id = public.current_user_center_id())
        OR (public.current_user_district() IS NOT NULL AND district = public.current_user_district())
      )
    )
  );

DROP POLICY IF EXISTS "centers_insert_policy" ON public.centers;
CREATE POLICY "centers_insert_policy" ON public.centers
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.is_state_admin()
    OR (
      public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
  );

DROP POLICY IF EXISTS "centers_update_policy" ON public.centers;
CREATE POLICY "centers_update_policy" ON public.centers
  FOR UPDATE
  TO authenticated
  USING (
    public.is_state_admin()
    OR (
      public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
    OR (
      public.current_user_role() = 'center_incharge'
      AND public.current_user_center_id() IS NOT NULL
      AND id = public.current_user_center_id()
    )
  )
  WITH CHECK (
    public.is_state_admin()
    OR (
      public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
    OR (
      public.current_user_role() = 'center_incharge'
      AND public.current_user_center_id() IS NOT NULL
      AND id = public.current_user_center_id()
      AND district = public.current_user_district()
    )
  );

DROP POLICY IF EXISTS "centers_delete_policy" ON public.centers;
CREATE POLICY "centers_delete_policy" ON public.centers
  FOR DELETE
  TO authenticated
  USING (public.is_state_admin());

-- ------------------------------------------------------------------------------
-- RLS POLICIES: PRACHAR_REPORTS
-- ------------------------------------------------------------------------------
-- Strict Scoping:
-- - Authors view only their own reports.
-- - District Coordinators view reports in their assigned district.
-- - Center In-charges view reports attached to their assigned center.
-- - State Admin views all reports.
DROP POLICY IF EXISTS "prachar_select_policy" ON public.prachar_reports;
CREATE POLICY "prachar_select_policy" ON public.prachar_reports
  FOR SELECT
  TO authenticated
  USING (
    author_id = (SELECT auth.uid())
    OR public.is_state_admin()
    OR (
      public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
    OR (
      public.current_user_role() = 'center_incharge'
      AND public.current_user_center_id() IS NOT NULL
      AND center_id = public.current_user_center_id()
    )
  );

DROP POLICY IF EXISTS "prachar_insert_policy" ON public.prachar_reports;
CREATE POLICY "prachar_insert_policy" ON public.prachar_reports
  FOR INSERT
  TO authenticated
  WITH CHECK (
    author_id = (SELECT auth.uid())
    AND status IN ('draft', 'submitted')
    AND admin_comment IS NULL
    AND public.current_user_is_active() = true
  );

DROP POLICY IF EXISTS "prachar_update_policy" ON public.prachar_reports;
CREATE POLICY "prachar_update_policy" ON public.prachar_reports
  FOR UPDATE
  TO authenticated
  USING (
    public.is_state_admin()
    OR (
      author_id = (SELECT auth.uid())
      AND status IN ('draft', 'needs_correction')
      AND public.current_user_is_active() = true
    )
  )
  WITH CHECK (
    public.is_state_admin()
    OR (
      author_id = (SELECT auth.uid())
      AND status IN ('draft', 'submitted')
      AND public.current_user_is_active() = true
    )
  );

DROP POLICY IF EXISTS "prachar_delete_policy" ON public.prachar_reports;
CREATE POLICY "prachar_delete_policy" ON public.prachar_reports
  FOR DELETE
  TO authenticated
  USING (
    public.is_state_admin()
    OR (
      author_id = (SELECT auth.uid())
      AND status = 'draft'
      AND public.current_user_is_active() = true
    )
  );

-- ------------------------------------------------------------------------------
-- RLS POLICIES: EVENTS
-- ------------------------------------------------------------------------------
DROP POLICY IF EXISTS "events_select_policy" ON public.events;
CREATE POLICY "events_select_policy" ON public.events
  FOR SELECT
  TO authenticated
  USING (
    public.is_state_admin()
    OR (
      public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
    OR organizer_id = (SELECT auth.uid())
  );

DROP POLICY IF EXISTS "events_insert_policy" ON public.events;
CREATE POLICY "events_insert_policy" ON public.events
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.is_state_admin()
    OR (
      public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
      AND public.current_user_is_active() = true
    )
  );

DROP POLICY IF EXISTS "events_update_policy" ON public.events;
CREATE POLICY "events_update_policy" ON public.events
  FOR UPDATE
  TO authenticated
  USING (
    public.is_state_admin()
    OR (
      public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
    OR organizer_id = (SELECT auth.uid())
  )
  WITH CHECK (
    public.is_state_admin()
    OR (
      public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
    OR (
      organizer_id = (SELECT auth.uid())
      AND (
        public.current_user_district() IS NULL
        OR district = public.current_user_district()
      )
    )
  );

DROP POLICY IF EXISTS "events_delete_policy" ON public.events;
CREATE POLICY "events_delete_policy" ON public.events
  FOR DELETE
  TO authenticated
  USING (
    public.is_state_admin()
    OR (
      public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
  );

-- ------------------------------------------------------------------------------
-- RLS POLICIES: MATERIAL_REQUESTS
-- ------------------------------------------------------------------------------
DROP POLICY IF EXISTS "material_select_policy" ON public.material_requests;
CREATE POLICY "material_select_policy" ON public.material_requests
  FOR SELECT
  TO authenticated
  USING (
    public.is_state_admin()
    OR requester_id = (SELECT auth.uid())
    OR (
      public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
  );

DROP POLICY IF EXISTS "material_insert_policy" ON public.material_requests;
CREATE POLICY "material_insert_policy" ON public.material_requests
  FOR INSERT
  TO authenticated
  WITH CHECK (
    requester_id = (SELECT auth.uid())
    AND public.current_user_is_active() = true
    AND (
      public.is_state_admin()
      OR (
        public.current_user_district() IS NOT NULL
        AND district = public.current_user_district()
      )
    )
  );

DROP POLICY IF EXISTS "material_update_policy" ON public.material_requests;
CREATE POLICY "material_update_policy" ON public.material_requests
  FOR UPDATE
  TO authenticated
  USING (
    public.is_state_admin()
    OR (
      requester_id = (SELECT auth.uid())
      AND request_status = 'pending'
      AND public.current_user_is_active() = true
    )
  )
  WITH CHECK (
    public.is_state_admin()
    OR (
      requester_id = (SELECT auth.uid())
      AND request_status = 'pending'
      AND public.current_user_is_active() = true
      AND (
        public.current_user_district() IS NULL
        OR district = public.current_user_district()
      )
    )
  );

DROP POLICY IF EXISTS "material_delete_policy" ON public.material_requests;
CREATE POLICY "material_delete_policy" ON public.material_requests
  FOR DELETE
  TO authenticated
  USING (
    public.is_state_admin()
    OR (
      requester_id = (SELECT auth.uid())
      AND request_status = 'pending'
      AND public.current_user_is_active() = true
    )
  );

-- ==============================================================================
-- 11. SUPABASE STORAGE BUCKET & POLICIES (Field Prachar Photos)
-- ==============================================================================
-- Ensure the storage bucket exists and is set to PRIVATE (public = false)
INSERT INTO storage.buckets (id, name, public)
VALUES ('prachar-photos', 'prachar-photos', false)
ON CONFLICT (id) DO UPDATE SET public = false;

-- Upload policy: Authenticated and active users can upload ONLY to their own folder: <auth.uid()>/filename
DROP POLICY IF EXISTS "storage_upload_prachar_photos" ON storage.objects;
CREATE POLICY "storage_upload_prachar_photos" ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'prachar-photos'
    AND (auth.uid())::text = (storage.foldername(name))[1]
    AND public.current_user_is_active() = true
  );

-- Read policy:
-- 1. State Admins can view all photos.
-- 2. Authors can view their own uploaded photos.
-- 3. District Coordinators can ONLY view photos uploaded by authors in their assigned district.
-- 4. Center In-charges can ONLY view photos uploaded by authors assigned to their center.
-- 5. Anonymous / public users have ZERO access.
DROP POLICY IF EXISTS "storage_read_prachar_photos" ON storage.objects;
CREATE POLICY "storage_read_prachar_photos" ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND (
      public.is_state_admin()
      OR (auth.uid())::text = (storage.foldername(name))[1]
      OR (
        public.current_user_role() = 'district_coordinator'
        AND public.current_user_district() IS NOT NULL
        AND EXISTS (
          SELECT 1 FROM public.profiles p
          WHERE p.id::text = (storage.foldername(name))[1]
            AND p.assigned_district = public.current_user_district()
        )
      )
      OR (
        public.current_user_role() = 'center_incharge'
        AND public.current_user_center_id() IS NOT NULL
        AND EXISTS (
          SELECT 1 FROM public.profiles p
          WHERE p.id::text = (storage.foldername(name))[1]
            AND p.assigned_center_id = public.current_user_center_id()
        )
      )
    )
  );

-- Delete policy: Authenticated users can delete only their own uploaded photos; State Admins can delete any
DROP POLICY IF EXISTS "storage_delete_prachar_photos" ON storage.objects;
CREATE POLICY "storage_delete_prachar_photos" ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND (
      public.is_state_admin()
      OR (auth.uid())::text = (storage.foldername(name))[1]
    )
  );

-- ==============================================================================
-- 12. REVOKE PUBLIC EXECUTE ON INTERNAL TRIGGER FUNCTIONS
-- ==============================================================================
-- Security best practice: Prevent direct external execution of internal trigger functions
REVOKE EXECUTE ON FUNCTION public.handle_updated_at() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.guard_profile_updates() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.guard_prachar_report_status() FROM PUBLIC, anon, authenticated;
