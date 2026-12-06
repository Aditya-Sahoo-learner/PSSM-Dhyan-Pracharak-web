-- ==============================================================================
-- PSSM ODISHA DIGITAL INFRASTRUCTURE — LEAN MVP CLEAN RESET MIGRATION
-- File: supabase/migrations/20261206000000_lean_mvp_reset.sql
-- ==============================================================================
-- WARNING: DESTRUCTIVE RESET FOR A FRESH DATABASE (OR FULL MVP RESET).
-- This script drops all previous app tables/functions in `public` and rebuilds
-- only the lean MVP modules:
--   1. Districts (30 Odisha districts seeded)
--   2. Profiles & Roles (4 roles + approval workflow + member IDs)
--   3. Centers (Dhyana Kendras, public read for active centers)
--   4. Events (Workshops/camps, public read for published events)
--   5. Prachar Reports (Field outreach reports + private photo storage)
--   6. Admin Audit Log (Immutable admin action trail)
-- ==============================================================================

-- ==============================================================================
-- 0. CLEAN RESET (DROP LEGACY & NON-MVP OBJECTS)
-- ==============================================================================
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

-- Non-MVP tables removed to keep MVP lean
DROP TABLE IF EXISTS public.material_transactions CASCADE;
DROP TABLE IF EXISTS public.material_requests CASCADE;
DROP TABLE IF EXISTS public.material_stock CASCADE;
DROP TABLE IF EXISTS public.materials CASCADE;
DROP TABLE IF EXISTS public.public_interest_applications CASCADE;
DROP TABLE IF EXISTS public.district_lead_applications CASCADE;
DROP TABLE IF EXISTS public.coordinator_invitations CASCADE;
DROP TABLE IF EXISTS public.center_assignments CASCADE;
DROP TABLE IF EXISTS public.center_photos CASCADE;
DROP TABLE IF EXISTS public.event_photos CASCADE;
DROP TABLE IF EXISTS public.role_change_audit CASCADE;

-- Core MVP tables (dropped & recreated cleanly)
DROP TABLE IF EXISTS public.admin_audit_log CASCADE;
DROP TABLE IF EXISTS public.prachar_reports CASCADE;
DROP TABLE IF EXISTS public.events CASCADE;
DROP TABLE IF EXISTS public.centers CASCADE;
DROP TABLE IF EXISTS public.profiles CASCADE;
DROP TABLE IF EXISTS public.districts CASCADE;

DROP SEQUENCE IF EXISTS public.member_id_seq CASCADE;

-- Drop existing functions cleanly so parameter renames never fail with 42P13
DROP FUNCTION IF EXISTS public.get_centers_for_registration(TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.register_master_volunteer(TEXT, TEXT, TEXT, UUID) CASCADE;
DROP FUNCTION IF EXISTS public.admin_approve_user(UUID, TEXT, TEXT, UUID) CASCADE;
DROP FUNCTION IF EXISTS public.admin_approve_user(UUID, TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.admin_reject_user(UUID, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.generate_member_id() CASCADE;
DROP FUNCTION IF EXISTS public.handle_member_id_assignment() CASCADE;
DROP FUNCTION IF EXISTS public.handle_new_user() CASCADE;
DROP FUNCTION IF EXISTS public.guard_profile_updates() CASCADE;
DROP FUNCTION IF EXISTS public.guard_prachar_report_status() CASCADE;
DROP FUNCTION IF EXISTS public.current_user_role() CASCADE;
DROP FUNCTION IF EXISTS public.current_user_district() CASCADE;
DROP FUNCTION IF EXISTS public.current_user_center_id() CASCADE;
DROP FUNCTION IF EXISTS public.current_user_is_active() CASCADE;
DROP FUNCTION IF EXISTS public.is_state_admin() CASCADE;
DROP FUNCTION IF EXISTS public.handle_updated_at() CASCADE;

-- ==============================================================================
-- 1. SHARED TIMESTAMP TRIGGER FUNCTION
-- ==============================================================================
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
-- 2. TABLE: DISTRICTS (30 Odisha Districts)
-- ==============================================================================
CREATE TABLE public.districts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL UNIQUE,
  code TEXT NOT NULL UNIQUE,
  headquarters TEXT,
  contact_number TEXT,
  email TEXT,
  district_lead_id UUID, -- FK added after public.profiles is created
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive')),
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_districts_lead ON public.districts(district_lead_id);
CREATE INDEX idx_districts_status ON public.districts(status);

CREATE TRIGGER trg_districts_updated_at
  BEFORE UPDATE ON public.districts
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ==============================================================================
-- 3. TABLE: PROFILES (1-to-1 with auth.users)
-- ==============================================================================
CREATE SEQUENCE public.member_id_seq START WITH 1 INCREMENT BY 1;

CREATE TABLE public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT,
  full_name TEXT NOT NULL DEFAULT '',
  phone TEXT,
  role TEXT
    CHECK (role IS NULL OR role IN ('state_admin', 'district_coordinator', 'center_incharge', 'master_volunteer')),
  requested_role TEXT
    CHECK (requested_role IS NULL OR requested_role IN ('state_admin', 'district_coordinator', 'center_incharge', 'master_volunteer')),
  assigned_district TEXT REFERENCES public.districts(name) ON UPDATE CASCADE ON DELETE SET NULL,
  assigned_center_id UUID, -- FK added after public.centers is created
  account_status TEXT NOT NULL DEFAULT 'PENDING_APPROVAL'
    CHECK (account_status IN ('PENDING_APPROVAL', 'ACTIVE', 'REJECTED', 'SUSPENDED', 'REVOKED')),
  is_active BOOLEAN NOT NULL DEFAULT false,
  member_id TEXT,
  preferred_language TEXT NOT NULL DEFAULT 'odia'
    CHECK (preferred_language IN ('odia', 'hindi', 'english')),
  address TEXT,
  bio TEXT,
  photo_path TEXT,
  approved_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  approved_at TIMESTAMPTZ,
  rejected_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  rejected_at TIMESTAMPTZ,
  rejection_reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_profiles_email ON public.profiles(lower(email));
CREATE INDEX idx_profiles_role ON public.profiles(role);
CREATE INDEX idx_profiles_district ON public.profiles(assigned_district);
CREATE INDEX idx_profiles_center ON public.profiles(assigned_center_id);
CREATE INDEX idx_profiles_account_status ON public.profiles(account_status);
CREATE INDEX idx_profiles_approved_by ON public.profiles(approved_by);
CREATE INDEX idx_profiles_rejected_by ON public.profiles(rejected_by);
CREATE UNIQUE INDEX idx_profiles_member_id ON public.profiles(member_id) WHERE member_id IS NOT NULL;

CREATE TRIGGER trigger_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- Add deferred FK from districts.district_lead_id -> profiles(id)
ALTER TABLE public.districts
  ADD CONSTRAINT fk_districts_lead
  FOREIGN KEY (district_lead_id) REFERENCES public.profiles(id) ON DELETE SET NULL;

-- ==============================================================================
-- 4. TABLE: CENTERS (Dhyana Kendras & Pyramids)
-- ==============================================================================
CREATE TABLE public.centers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  code TEXT UNIQUE,
  district_id UUID REFERENCES public.districts(id) ON DELETE RESTRICT,
  district TEXT NOT NULL REFERENCES public.districts(name) ON UPDATE CASCADE ON DELETE RESTRICT,
  block TEXT,
  village_or_city TEXT,
  address TEXT,
  pin_code TEXT,
  map_url TEXT,
  latitude DOUBLE PRECISION,
  longitude DOUBLE PRECISION,
  center_type TEXT NOT NULL DEFAULT 'Pyramid Kendra',
  seating_capacity INT DEFAULT 50 CHECK (seating_capacity >= 0),
  meditation_timings TEXT DEFAULT '6:00 AM & 6:00 PM',
  opening_time TEXT DEFAULT '05:30',
  closing_time TEXT DEFAULT '20:30',
  regular_meditation_days TEXT DEFAULT 'Daily (ପ୍ରତିଦିନ)',
  contact_person TEXT,
  contact_number TEXT,
  email TEXT,
  incharge_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  status TEXT NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'under_construction', 'inactive')),
  photo_url TEXT,
  description TEXT,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Link profiles.assigned_center_id -> centers(id)
ALTER TABLE public.profiles
  ADD CONSTRAINT fk_profiles_assigned_center
  FOREIGN KEY (assigned_center_id) REFERENCES public.centers(id) ON DELETE SET NULL;

CREATE INDEX idx_centers_district_id ON public.centers(district_id);
CREATE INDEX idx_centers_district_status ON public.centers(district, status);
CREATE INDEX idx_centers_status ON public.centers(status);
CREATE INDEX idx_centers_incharge ON public.centers(incharge_id);

CREATE TRIGGER trigger_centers_updated_at
  BEFORE UPDATE ON public.centers
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ==============================================================================
-- 5. TABLE: EVENTS (Workshops, Full-Moon Dhyana Camps, Retreats)
-- ==============================================================================
CREATE TABLE public.events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  district_id UUID REFERENCES public.districts(id) ON DELETE RESTRICT,
  district TEXT NOT NULL REFERENCES public.districts(name) ON UPDATE CASCADE ON DELETE RESTRICT,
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

CREATE INDEX idx_events_district_status_date ON public.events(district, status, event_date);
CREATE INDEX idx_events_district_id ON public.events(district_id);
CREATE INDEX idx_events_center_id ON public.events(center_id);
CREATE INDEX idx_events_organizer_id ON public.events(organizer_id);
CREATE INDEX idx_events_date ON public.events(event_date);

CREATE TRIGGER trigger_events_updated_at
  BEFORE UPDATE ON public.events
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ==============================================================================
-- 6. TABLE: PRACHAR_REPORTS (Field Outreach & Meditation Activity Reports)
-- ==============================================================================
CREATE TABLE public.prachar_reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  district_id UUID REFERENCES public.districts(id) ON DELETE RESTRICT,
  district TEXT NOT NULL REFERENCES public.districts(name) ON UPDATE CASCADE ON DELETE RESTRICT,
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

CREATE INDEX idx_prachar_author ON public.prachar_reports(author_id);
CREATE INDEX idx_prachar_district_status_date ON public.prachar_reports(district, status, activity_date DESC);
CREATE INDEX idx_prachar_district_id ON public.prachar_reports(district_id);
CREATE INDEX idx_prachar_center ON public.prachar_reports(center_id);

CREATE TRIGGER trigger_prachar_reports_updated_at
  BEFORE UPDATE ON public.prachar_reports
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ==============================================================================
-- 7. TABLE: ADMIN_AUDIT_LOG (Immutable Administrative Audit Trail)
-- ==============================================================================
CREATE TABLE public.admin_audit_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  target_user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  action_type TEXT NOT NULL,
  old_values JSONB,
  new_values JSONB,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_audit_actor ON public.admin_audit_log(actor_id);
CREATE INDEX idx_audit_target ON public.admin_audit_log(target_user_id);
CREATE INDEX idx_audit_action ON public.admin_audit_log(action_type);
CREATE INDEX idx_audit_created ON public.admin_audit_log(created_at DESC);

-- ==============================================================================
-- 8. MEMBER ID GENERATOR & TRIGGERS
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.generate_member_id()
RETURNS TEXT
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT 'PSSM-OD-' || lpad(nextval('public.member_id_seq')::text, 6, '0');
$$;

CREATE OR REPLACE FUNCTION public.handle_member_id_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.is_active = true AND NEW.account_status = 'ACTIVE' AND (NEW.member_id IS NULL OR NEW.member_id = '') THEN
      NEW.member_id := public.generate_member_id();
    END IF;
    RETURN NEW;
  END IF;

  IF OLD.member_id IS NOT NULL AND NEW.member_id IS DISTINCT FROM OLD.member_id THEN
    RAISE EXCEPTION 'Access denied: Member ID % is immutable.', OLD.member_id;
  END IF;

  IF (OLD.member_id IS NULL OR OLD.member_id = '') AND NEW.is_active = true AND NEW.account_status = 'ACTIVE' THEN
    NEW.member_id := public.generate_member_id();
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trigger_assign_member_id
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_member_id_assignment();

-- ==============================================================================
-- 9. NEW USER SIGN-UP TRIGGER (Creates unapproved profile placeholder)
-- ==============================================================================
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
    NULLIF(trim(NEW.raw_user_meta_data->>'full_name'), ''),
    SPLIT_PART(COALESCE(NEW.email, ''), '@', 1),
    ''
  );
  v_phone := COALESCE(NEW.phone, NEW.raw_user_meta_data->>'phone');

  INSERT INTO public.profiles (
    id, email, full_name, phone, role, account_status, is_active
  ) VALUES (
    NEW.id, NEW.email, v_full_name, v_phone, NULL, 'PENDING_APPROVAL', false
  )
  ON CONFLICT (id) DO UPDATE
  SET email = EXCLUDED.email,
      updated_at = now();

  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- ==============================================================================
-- 10. RLS HELPER FUNCTIONS
-- ==============================================================================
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
  SELECT COALESCE(
    (SELECT (is_active = true AND account_status = 'ACTIVE') FROM public.profiles WHERE id = (SELECT auth.uid()) LIMIT 1),
    false
  );
$$;

CREATE OR REPLACE FUNCTION public.is_state_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
  SELECT COALESCE(
    (SELECT (role = 'state_admin' AND is_active = true AND account_status = 'ACTIVE') FROM public.profiles WHERE id = (SELECT auth.uid()) LIMIT 1),
    false
  );
$$;

-- ==============================================================================
-- 11. DEFENSE-IN-DEPTH GUARD TRIGGERS
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.guard_profile_updates()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_trusted_rpc TEXT;
BEGIN
  IF OLD.member_id IS NOT NULL AND NEW.member_id IS DISTINCT FROM OLD.member_id THEN
    RAISE EXCEPTION 'Access denied: Member ID is immutable and cannot be modified.';
  END IF;

  v_trusted_rpc := COALESCE(current_setting('app.trusted_auth_rpc', true), '');
  IF v_trusted_rpc = 'true' OR public.is_state_admin() THEN
    RETURN NEW;
  END IF;

  IF OLD.is_active = false OR OLD.account_status <> 'ACTIVE' THEN
    RAISE EXCEPTION 'Access denied: Inactive accounts cannot update profile details.';
  END IF;

  IF NEW.role IS DISTINCT FROM OLD.role
     OR NEW.requested_role IS DISTINCT FROM OLD.requested_role
     OR NEW.account_status IS DISTINCT FROM OLD.account_status
     OR NEW.is_active IS DISTINCT FROM OLD.is_active
     OR NEW.assigned_district IS DISTINCT FROM OLD.assigned_district
     OR NEW.assigned_center_id IS DISTINCT FROM OLD.assigned_center_id
     OR NEW.approved_by IS DISTINCT FROM OLD.approved_by
     OR NEW.approved_at IS DISTINCT FROM OLD.approved_at
     OR NEW.rejected_by IS DISTINCT FROM OLD.rejected_by
     OR NEW.rejected_at IS DISTINCT FROM OLD.rejected_at
     OR NEW.rejection_reason IS DISTINCT FROM OLD.rejection_reason THEN
    RAISE EXCEPTION 'Access denied: You cannot modify protected role, status, or assignment fields.';
  END IF;

  IF NEW.photo_path IS DISTINCT FROM OLD.photo_path AND NEW.photo_path IS NOT NULL AND NEW.photo_path <> '' THEN
    IF NOT (NEW.photo_path ~* ('^' || OLD.id::text || '/avatar\.(jpe?g|png|webp)$')) THEN
      RAISE EXCEPTION 'Access denied: photo_path must match {user_id}/avatar.{ext}.';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

CREATE TRIGGER trigger_guard_profile_updates
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_profile_updates();

CREATE OR REPLACE FUNCTION public.guard_prachar_report_status()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  IF NOT public.is_state_admin() THEN
    IF NEW.author_id <> (SELECT auth.uid()) THEN
      RAISE EXCEPTION 'Access denied: You can only create or edit your own prachar reports.';
    END IF;

    IF NOT public.current_user_is_active() THEN
      RAISE EXCEPTION 'Access denied: Inactive accounts cannot submit or update reports.';
    END IF;

    IF TG_OP = 'INSERT' THEN
      IF NEW.status NOT IN ('draft', 'submitted') THEN
        RAISE EXCEPTION 'Access denied: New reports must start with status "draft" or "submitted".';
      END IF;
      IF NEW.admin_comment IS NOT NULL THEN
        RAISE EXCEPTION 'Access denied: Only State Admins can add admin comments.';
      END IF;
    END IF;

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

CREATE TRIGGER trigger_guard_prachar_report_status
  BEFORE INSERT OR UPDATE ON public.prachar_reports
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_prachar_report_status();

-- ==============================================================================
-- 12. ROW LEVEL SECURITY (ENABLED ON ALL MVP TABLES)
-- ==============================================================================
ALTER TABLE public.districts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.centers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.prachar_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_audit_log ENABLE ROW LEVEL SECURITY;

-- --- DISTRICTS ---
CREATE POLICY "districts_select_policy" ON public.districts
  FOR SELECT
  USING (
    status = 'active'
    OR public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() = 'district_coordinator'
      AND (name = public.current_user_district() OR district_lead_id = (SELECT auth.uid()))
    )
  );

CREATE POLICY "districts_insert_policy" ON public.districts
  FOR INSERT TO authenticated
  WITH CHECK (public.is_state_admin());

CREATE POLICY "districts_update_policy" ON public.districts
  FOR UPDATE TO authenticated
  USING (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() = 'district_coordinator'
      AND (name = public.current_user_district() OR district_lead_id = (SELECT auth.uid()))
    )
  )
  WITH CHECK (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() = 'district_coordinator'
      AND (name = public.current_user_district() OR district_lead_id = (SELECT auth.uid()))
    )
  );

CREATE POLICY "districts_delete_policy" ON public.districts
  FOR DELETE TO authenticated
  USING (public.is_state_admin());

-- --- PROFILES ---
CREATE POLICY "profiles_select_policy" ON public.profiles
  FOR SELECT TO authenticated
  USING (
    id = (SELECT auth.uid())
    OR (
      public.current_user_is_active()
      AND (
        public.is_state_admin()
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
      )
    )
  );

CREATE POLICY "profiles_update_policy" ON public.profiles
  FOR UPDATE TO authenticated
  USING (
    public.is_state_admin()
    OR (id = (SELECT auth.uid()) AND public.current_user_is_active())
  )
  WITH CHECK (
    public.is_state_admin()
    OR (
      id = (SELECT auth.uid())
      AND public.current_user_is_active()
      AND role IS NOT DISTINCT FROM public.current_user_role()
      AND assigned_district IS NOT DISTINCT FROM public.current_user_district()
      AND assigned_center_id IS NOT DISTINCT FROM public.current_user_center_id()
      AND is_active = true
      AND account_status = 'ACTIVE'
    )
  );

CREATE POLICY "profiles_delete_policy" ON public.profiles
  FOR DELETE TO authenticated
  USING (public.is_state_admin());

-- --- CENTERS (Public visitors can read active centers) ---
CREATE POLICY "centers_select_public_and_scoped" ON public.centers
  FOR SELECT
  USING (
    status = 'active'
    OR (
      public.current_user_is_active()
      AND (
        public.is_state_admin()
        OR (
          public.current_user_role() = 'district_coordinator'
          AND public.current_user_district() IS NOT NULL
          AND district = public.current_user_district()
        )
        OR (
          public.current_user_role() = 'center_incharge'
          AND (id = public.current_user_center_id() OR incharge_id = (SELECT auth.uid()))
        )
      )
    )
  );

CREATE POLICY "centers_insert_policy" ON public.centers
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
  );

CREATE POLICY "centers_update_policy" ON public.centers
  FOR UPDATE TO authenticated
  USING (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND (
        (
          public.current_user_role() = 'district_coordinator'
          AND public.current_user_district() IS NOT NULL
          AND district = public.current_user_district()
        )
        OR (
          public.current_user_role() = 'center_incharge'
          AND (id = public.current_user_center_id() OR incharge_id = (SELECT auth.uid()))
        )
      )
    )
  )
  WITH CHECK (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND (
        (
          public.current_user_role() = 'district_coordinator'
          AND public.current_user_district() IS NOT NULL
          AND district = public.current_user_district()
        )
        OR (
          public.current_user_role() = 'center_incharge'
          AND (id = public.current_user_center_id() OR incharge_id = (SELECT auth.uid()))
          AND district = public.current_user_district()
        )
      )
    )
  );

CREATE POLICY "centers_delete_policy" ON public.centers
  FOR DELETE TO authenticated
  USING (public.is_state_admin());

-- --- EVENTS (Public visitors can read scheduled/ongoing/completed events) ---
CREATE POLICY "events_select_public_and_scoped" ON public.events
  FOR SELECT
  USING (
    status IN ('scheduled', 'ongoing', 'completed')
    OR (
      public.current_user_is_active()
      AND (
        public.is_state_admin()
        OR (public.current_user_district() IS NOT NULL AND district = public.current_user_district())
        OR organizer_id = (SELECT auth.uid())
      )
    )
  );

CREATE POLICY "events_insert_policy" ON public.events
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() IN ('district_coordinator', 'center_incharge')
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
  );

CREATE POLICY "events_update_policy" ON public.events
  FOR UPDATE TO authenticated
  USING (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND (
        (
          public.current_user_role() = 'district_coordinator'
          AND public.current_user_district() IS NOT NULL
          AND district = public.current_user_district()
        )
        OR organizer_id = (SELECT auth.uid())
      )
    )
  )
  WITH CHECK (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND (
        (
          public.current_user_role() = 'district_coordinator'
          AND public.current_user_district() IS NOT NULL
          AND district = public.current_user_district()
        )
        OR (
          organizer_id = (SELECT auth.uid())
          AND (public.current_user_district() IS NULL OR district = public.current_user_district())
        )
      )
    )
  );

CREATE POLICY "events_delete_policy" ON public.events
  FOR DELETE TO authenticated
  USING (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
  );

-- --- PRACHAR_REPORTS ---
CREATE POLICY "prachar_select_policy" ON public.prachar_reports
  FOR SELECT TO authenticated
  USING (
    public.current_user_is_active()
    AND (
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
    )
  );

CREATE POLICY "prachar_insert_policy" ON public.prachar_reports
  FOR INSERT TO authenticated
  WITH CHECK (
    author_id = (SELECT auth.uid())
    AND status IN ('draft', 'submitted')
    AND admin_comment IS NULL
    AND public.current_user_is_active()
  );

CREATE POLICY "prachar_update_policy" ON public.prachar_reports
  FOR UPDATE TO authenticated
  USING (
    public.is_state_admin()
    OR (
      author_id = (SELECT auth.uid())
      AND status IN ('draft', 'needs_correction')
      AND public.current_user_is_active()
    )
  )
  WITH CHECK (
    public.is_state_admin()
    OR (
      author_id = (SELECT auth.uid())
      AND status IN ('draft', 'submitted')
      AND public.current_user_is_active()
    )
  );

CREATE POLICY "prachar_delete_policy" ON public.prachar_reports
  FOR DELETE TO authenticated
  USING (
    public.is_state_admin()
    OR (
      author_id = (SELECT auth.uid())
      AND status = 'draft'
      AND public.current_user_is_active()
    )
  );

-- --- ADMIN_AUDIT_LOG (Immutable; State Admin read-only) ---
CREATE POLICY "admin_audit_log_select_admin" ON public.admin_audit_log
  FOR SELECT TO authenticated
  USING (public.is_state_admin());

CREATE POLICY "admin_audit_log_insert_disabled" ON public.admin_audit_log
  FOR INSERT TO authenticated WITH CHECK (false);

CREATE POLICY "admin_audit_log_update_disabled" ON public.admin_audit_log
  FOR UPDATE TO authenticated USING (false);

CREATE POLICY "admin_audit_log_delete_disabled" ON public.admin_audit_log
  FOR DELETE TO authenticated USING (false);

-- ==============================================================================
-- 13. STORAGE BUCKETS & POLICIES (Prachar Photos + Profile Avatars)
-- ==============================================================================
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
  ('prachar-photos', 'prachar-photos', false, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp']),
  ('profile-photos', 'profile-photos', false, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp'])
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = 5242880,
  allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp'];

DROP POLICY IF EXISTS "storage_upload_prachar_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_read_prachar_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_update_prachar_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_delete_prachar_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_upload_profile_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_read_profile_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_update_profile_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_delete_profile_photos" ON storage.objects;

CREATE POLICY "storage_upload_prachar_photos" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active()
    AND (SELECT auth.uid())::text = split_part(name, '/', 1)
    AND EXISTS (
      SELECT 1 FROM public.prachar_reports pr
      WHERE pr.id::text = split_part(name, '/', 2)
        AND pr.author_id = (SELECT auth.uid())
        AND pr.status IN ('draft', 'needs_correction')
    )
  );

CREATE POLICY "storage_read_prachar_photos" ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active()
    AND (
      public.is_state_admin()
      OR EXISTS (
        SELECT 1 FROM public.prachar_reports pr
        WHERE pr.id::text = split_part(name, '/', 2)
          AND (
            pr.author_id = (SELECT auth.uid())
            OR (public.current_user_role() = 'district_coordinator' AND pr.district = public.current_user_district())
            OR (public.current_user_role() = 'center_incharge' AND pr.center_id = public.current_user_center_id())
          )
      )
    )
  );

CREATE POLICY "storage_update_prachar_photos" ON storage.objects
  FOR UPDATE TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active()
    AND (SELECT auth.uid())::text = split_part(name, '/', 1)
    AND EXISTS (
      SELECT 1 FROM public.prachar_reports pr
      WHERE pr.id::text = split_part(name, '/', 2)
        AND pr.author_id = (SELECT auth.uid())
        AND pr.status IN ('draft', 'needs_correction')
    )
  )
  WITH CHECK (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active()
    AND (SELECT auth.uid())::text = split_part(name, '/', 1)
  );

CREATE POLICY "storage_delete_prachar_photos" ON storage.objects
  FOR DELETE TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active()
    AND (SELECT auth.uid())::text = split_part(name, '/', 1)
    AND EXISTS (
      SELECT 1 FROM public.prachar_reports pr
      WHERE pr.id::text = split_part(name, '/', 2)
        AND pr.author_id = (SELECT auth.uid())
        AND pr.status IN ('draft', 'needs_correction')
    )
  );

CREATE POLICY "storage_upload_profile_photos" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'profile-photos'
    AND public.current_user_is_active()
    AND name ~* ('^' || (SELECT auth.uid())::text || '/avatar\.(jpe?g|png|webp)$')
  );

CREATE POLICY "storage_update_profile_photos" ON storage.objects
  FOR UPDATE TO authenticated
  USING (
    bucket_id = 'profile-photos'
    AND public.current_user_is_active()
    AND name ~* ('^' || (SELECT auth.uid())::text || '/avatar\.(jpe?g|png|webp)$')
  )
  WITH CHECK (
    bucket_id = 'profile-photos'
    AND public.current_user_is_active()
    AND name ~* ('^' || (SELECT auth.uid())::text || '/avatar\.(jpe?g|png|webp)$')
  );

CREATE POLICY "storage_delete_profile_photos" ON storage.objects
  FOR DELETE TO authenticated
  USING (
    bucket_id = 'profile-photos'
    AND public.current_user_is_active()
    AND name ~* ('^' || (SELECT auth.uid())::text || '/avatar\.(jpe?g|png|webp)$')
  );

CREATE POLICY "storage_read_profile_photos" ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'profile-photos'
    AND public.current_user_is_active()
    AND (
      public.is_state_admin()
      OR (SELECT auth.uid())::text = split_part(name, '/', 1)
      OR (
        public.current_user_role() = 'district_coordinator'
        AND public.current_user_district() IS NOT NULL
        AND EXISTS (
          SELECT 1 FROM public.profiles p
          WHERE p.id::text = split_part(name, '/', 1)
            AND p.assigned_district = public.current_user_district()
        )
      )
    )
  );

-- ==============================================================================
-- 14. ESSENTIAL MVP RPC FUNCTIONS
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.get_centers_for_registration(p_district TEXT)
RETURNS TABLE (
  id UUID,
  name TEXT,
  district TEXT,
  has_incharge BOOLEAN
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT c.id, c.name, c.district, (c.incharge_id IS NOT NULL) AS has_incharge
  FROM public.centers c
  WHERE c.status = 'active'
    AND lower(trim(c.district)) = lower(trim(COALESCE(p_district, '')))
  ORDER BY c.name ASC;
$$;

CREATE OR REPLACE FUNCTION public.register_master_volunteer(
  p_full_name TEXT,
  p_phone TEXT,
  p_district TEXT,
  p_center_id UUID DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID := (SELECT auth.uid());
  v_existing public.profiles%ROWTYPE;
  v_member_id TEXT;
BEGIN
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT * INTO v_existing FROM public.profiles WHERE id = v_caller_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not initialized.';
  END IF;

  IF v_existing.role IS NOT NULL
     OR v_existing.is_active = true
     OR v_existing.account_status IN ('ACTIVE', 'REJECTED', 'SUSPENDED', 'REVOKED') THEN
    RAISE EXCEPTION 'Access denied: Account already has a role or restricted status.';
  END IF;

  IF p_center_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.centers WHERE id = p_center_id) THEN
    RAISE EXCEPTION 'Selected Dhyana Kendra does not exist.';
  END IF;

  v_member_id := COALESCE(v_existing.member_id, public.generate_member_id());
  PERFORM set_config('app.trusted_auth_rpc', 'true', true);

  UPDATE public.profiles
  SET full_name = trim(p_full_name),
      phone = trim(p_phone),
      role = 'master_volunteer',
      requested_role = 'master_volunteer',
      assigned_district = trim(p_district),
      assigned_center_id = p_center_id,
      account_status = 'ACTIVE',
      is_active = true,
      member_id = v_member_id
  WHERE id = v_caller_id;

  INSERT INTO public.admin_audit_log (actor_id, target_user_id, action_type, new_values, notes)
  VALUES (
    v_caller_id, v_caller_id, 'volunteer_registered',
    jsonb_build_object('district', trim(p_district), 'center_id', p_center_id, 'member_id', v_member_id),
    'Master / Volunteer self-registration completed'
  );

  RETURN jsonb_build_object('success', true, 'role', 'master_volunteer', 'status', 'ACTIVE', 'member_id', v_member_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_approve_user(
  p_target_user_id UUID,
  p_role TEXT DEFAULT NULL,
  p_assigned_district TEXT DEFAULT NULL,
  p_assigned_center_id UUID DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_admin_id UUID := (SELECT auth.uid());
  v_target public.profiles%ROWTYPE;
  v_final_role TEXT;
  v_member_id TEXT;
BEGIN
  IF NOT public.is_state_admin() THEN
    RAISE EXCEPTION 'Unauthorized: Only active State Admins can approve users.';
  END IF;

  SELECT * INTO v_target FROM public.profiles WHERE id = p_target_user_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user not found.';
  END IF;

  v_final_role := COALESCE(p_role, v_target.requested_role, v_target.role, 'master_volunteer');
  v_member_id := COALESCE(v_target.member_id, public.generate_member_id());

  UPDATE public.profiles
  SET role = v_final_role,
      assigned_district = COALESCE(p_assigned_district, v_target.assigned_district),
      assigned_center_id = COALESCE(p_assigned_center_id, v_target.assigned_center_id),
      account_status = 'ACTIVE',
      is_active = true,
      member_id = v_member_id,
      approved_by = v_admin_id,
      approved_at = now()
  WHERE id = p_target_user_id;

  INSERT INTO public.admin_audit_log (actor_id, target_user_id, action_type, old_values, new_values, notes)
  VALUES (
    v_admin_id, p_target_user_id, 'user_approved',
    jsonb_build_object('role', v_target.role, 'account_status', v_target.account_status),
    jsonb_build_object('role', v_final_role, 'account_status', 'ACTIVE', 'member_id', v_member_id),
    'Approved by State Admin'
  );

  RETURN jsonb_build_object('success', true, 'member_id', v_member_id, 'role', v_final_role);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_reject_user(
  p_target_user_id UUID,
  p_reason TEXT DEFAULT 'Application rejected by State Admin'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_admin_id UUID := (SELECT auth.uid());
  v_target public.profiles%ROWTYPE;
BEGIN
  IF NOT public.is_state_admin() THEN
    RAISE EXCEPTION 'Unauthorized: Only active State Admins can reject users.';
  END IF;

  SELECT * INTO v_target FROM public.profiles WHERE id = p_target_user_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user not found.';
  END IF;

  UPDATE public.profiles
  SET account_status = 'REJECTED',
      is_active = false,
      rejected_by = v_admin_id,
      rejected_at = now(),
      rejection_reason = p_reason
  WHERE id = p_target_user_id;

  INSERT INTO public.admin_audit_log (actor_id, target_user_id, action_type, old_values, new_values, notes)
  VALUES (
    v_admin_id, p_target_user_id, 'user_rejected',
    jsonb_build_object('account_status', v_target.account_status),
    jsonb_build_object('account_status', 'REJECTED', 'reason', p_reason),
    p_reason
  );

  RETURN jsonb_build_object('success', true, 'status', 'REJECTED');
END;
$$;

REVOKE ALL ON FUNCTION public.get_centers_for_registration(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_centers_for_registration(TEXT) TO anon, authenticated;

REVOKE ALL ON FUNCTION public.register_master_volunteer(TEXT, TEXT, TEXT, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_master_volunteer(TEXT, TEXT, TEXT, UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.admin_approve_user(UUID, TEXT, TEXT, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_approve_user(UUID, TEXT, TEXT, UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.admin_reject_user(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_reject_user(UUID, TEXT) TO authenticated;

-- ==============================================================================
-- 15. SEED DATA: ALL 30 ODISHA DISTRICTS
-- ==============================================================================
INSERT INTO public.districts (name, code, headquarters, contact_number, email, notes) VALUES
  ('Angul', 'OD-ANG', 'Angul', '+91 94370 01001', 'angul@pssm-odisha.org', 'Central Odisha industrial & tribal meditation outreach'),
  ('Balangir', 'OD-BLG', 'Balangir', '+91 94370 01002', 'balangir@pssm-odisha.org', 'Western Odisha cultural and rural prachar'),
  ('Balasore (Baleswar)', 'OD-BLS', 'Balasore', '+91 94370 01003', 'balasore@pssm-odisha.org', 'Northern coastal district pyramid centers'),
  ('Bargarh', 'OD-BRG', 'Bargarh', '+91 94370 01004', 'bargarh@pssm-odisha.org', 'Agricultural hub and village meditation movement'),
  ('Bhadrak', 'OD-BDK', 'Bhadrak', '+91 94370 01005', 'bhadrak@pssm-odisha.org', 'Coastal youth meditation and book prachar'),
  ('Boudh', 'OD-BOU', 'Boudh', '+91 94370 01006', 'boudh@pssm-odisha.org', 'Central Mahanadi valley spiritual centers'),
  ('Cuttack', 'OD-CTC', 'Cuttack', '+91 94370 01007', 'cuttack@pssm-odisha.org', 'Millennium city pyramid kendra and youth network'),
  ('Deogarh (Debagarh)', 'OD-DEG', 'Deogarh', '+91 94370 01008', 'deogarh@pssm-odisha.org', 'Waterfall valley retreats and rural seva'),
  ('Dhenkanal', 'OD-DHK', 'Dhenkanal', '+91 94370 01009', 'dhenkanal@pssm-odisha.org', 'Kapilash hill meditation and forest kendras'),
  ('Gajapati', 'OD-GJP', 'Paralakhemundi', '+91 94370 01010', 'gajapati@pssm-odisha.org', 'Southern border hills meditation outreach'),
  ('Ganjam', 'OD-GJM', 'Berhampur', '+91 94370 01011', 'ganjam@pssm-odisha.org', 'Silk city coastal pyramid and grand mahotsavs'),
  ('Jagatsinghpur', 'OD-JSP', 'Jagatsinghpur', '+91 94370 01012', 'jagatsinghpur@pssm-odisha.org', 'Port and coastal village dhyana network'),
  ('Jajpur', 'OD-JJP', 'Jajpur Town', '+91 94370 01013', 'jajpur@pssm-odisha.org', 'Ancient Biraja Kshetra and industrial belt'),
  ('Jharsuguda', 'OD-JHG', 'Jharsuguda', '+91 94370 01014', 'jharsuguda@pssm-odisha.org', 'Western gateway industrial workforce dhyana'),
  ('Kalahandi', 'OD-KLD', 'Bhawanipatna', '+91 94370 01015', 'kalahandi@pssm-odisha.org', 'South-western plateau village outreach'),
  ('Kandhamal', 'OD-KDM', 'Phulbani', '+91 94370 01016', 'kandhamal@pssm-odisha.org', 'Highland pine hills and peaceful forest kendras'),
  ('Kendrapara', 'OD-KNP', 'Kendrapara', '+91 94370 01017', 'kendrapara@pssm-odisha.org', 'Bhitarkanika delta community meditation halls'),
  ('Kendujhar (Keonjhar)', 'OD-KNJ', 'Kendujhar', '+91 94370 01018', 'keonjhar@pssm-odisha.org', 'Mineral rich hills tribal village dhyana'),
  ('Khordha (Bhubaneswar)', 'OD-KHO', 'Bhubaneswar', '+91 94370 01019', 'khordha@pssm-odisha.org', 'State capital central coordinator hub & pyramids'),
  ('Koraput', 'OD-KPT', 'Jeypore', '+91 94370 01020', 'koraput@pssm-odisha.org', 'Deomali hill station & tribal spiritual retreats'),
  ('Malkangiri', 'OD-MLK', 'Malkangiri', '+91 94370 01021', 'malkangiri@pssm-odisha.org', 'Southern frontier village anapanasati classes'),
  ('Mayurbhanj', 'OD-MBJ', 'Baripada', '+91 94370 01022', 'mayurbhanj@pssm-odisha.org', 'Similipal biosphere green pyramid sanctuaries'),
  ('Nabarangpur', 'OD-NBP', 'Nabarangpur', '+91 94370 01023', 'nabarangpur@pssm-odisha.org', 'Highland agriculture belt rural meditation centers'),
  ('Nayagarh', 'OD-NYG', 'Nayagarh', '+91 94370 01024', 'nayagarh@pssm-odisha.org', 'Sugar valley and temple town dhyana kendras'),
  ('Nuapada', 'OD-NPD', 'Nuapada', '+91 94370 01025', 'nuapada@pssm-odisha.org', 'Western border village prachar and retreats'),
  ('Puri', 'OD-PRI', 'Puri', '+91 94370 01026', 'puri@pssm-odisha.org', 'Sri Jagannath Dham seaside pyramid meditation'),
  ('Rayagada', 'OD-RYG', 'Rayagada', '+91 94370 01027', 'rayagada@pssm-odisha.org', 'Nagavali river valley spiritual youth camps'),
  ('Sambalpur', 'OD-SBP', 'Sambalpur', '+91 94370 01028', 'sambalpur@pssm-odisha.org', 'Mahanadi reservoir and western cultural center'),
  ('Subarnapur (Sonepur)', 'OD-SON', 'Sonepur', '+91 94370 01029', 'sonepur@pssm-odisha.org', 'Temple city of Western Odisha pyramid halls'),
  ('Sundargarh', 'OD-SNG', 'Rourkela', '+91 94370 01030', 'sundargarh@pssm-odisha.org', 'Steel city and northern tribal meditation kendras')
ON CONFLICT (name) DO UPDATE SET
  code = EXCLUDED.code,
  headquarters = EXCLUDED.headquarters,
  updated_at = now();
