-- Developer area — incorrect changes here may expose private user data or break login. Do not edit unless you understand the change.
-- ==============================================================================
-- PSSM ODISHA COORDINATOR HUB - SUPABASE COMPLETE DATABASE SCHEMA & RLS
-- ==============================================================================
-- To apply this schema:
-- 1. Open your Supabase Dashboard (https://supabase.com/dashboard)
-- 2. Select your Project -> Click "SQL Editor" in the left navigation
-- 3. Copy the entire contents of this file and paste it into the SQL Editor
-- 4. Click "Run" (or Ctrl + Enter)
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
  email TEXT,
  full_name TEXT NOT NULL DEFAULT '',
  phone TEXT,
  role TEXT
    CHECK (role IS NULL OR role IN ('state_admin', 'district_coordinator', 'center_incharge', 'master_volunteer')),
  assigned_district TEXT,
  assigned_center_id UUID,
  is_active BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Index for speedy role and district scoping queries
CREATE INDEX IF NOT EXISTS idx_profiles_email ON public.profiles(email);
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
-- 6B. TABLE: COORDINATOR_INVITATIONS (Magic-Link Onboarding Pre-approvals)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.coordinator_invitations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email TEXT NOT NULL,
  full_name TEXT NOT NULL,
  phone TEXT,
  role TEXT NOT NULL DEFAULT 'master_volunteer'
    CHECK (role IN ('state_admin', 'district_coordinator', 'center_incharge', 'master_volunteer')),
  assigned_district TEXT,
  assigned_center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  is_active BOOLEAN NOT NULL DEFAULT true,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'claimed', 'revoked')),
  invited_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  claimed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  claimed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_coord_inv_email ON public.coordinator_invitations(lower(email));
CREATE INDEX IF NOT EXISTS idx_coord_inv_status ON public.coordinator_invitations(status);

-- ==============================================================================
-- 6C. TABLE: ADMIN_AUDIT_LOG (Immutable Administrative Audit Trail)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.admin_audit_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  target_user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  action_type TEXT NOT NULL,
  old_values JSONB,
  new_values JSONB,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_audit_actor ON public.admin_audit_log(actor_id);
CREATE INDEX IF NOT EXISTS idx_audit_target ON public.admin_audit_log(target_user_id);
CREATE INDEX IF NOT EXISTS idx_audit_action ON public.admin_audit_log(action_type);
CREATE INDEX IF NOT EXISTS idx_audit_created ON public.admin_audit_log(created_at DESC);

-- ==============================================================================
-- 7. NEW USER SIGN-UP TRIGGER (Strict approval: requires pending invitation)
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
  v_clean_email TEXT;
  v_invitation public.coordinator_invitations%ROWTYPE;
BEGIN
  v_clean_email := lower(trim(COALESCE(NEW.email, '')));

  v_full_name := COALESCE(
    NEW.raw_user_meta_data->>'full_name',
    SPLIT_PART(NEW.email, '@', 1)
  );

  v_phone := COALESCE(NEW.phone, NEW.raw_user_meta_data->>'phone');

  -- Check if an active State Admin pre-approved this email
  IF v_clean_email <> '' THEN
    SELECT * INTO v_invitation
    FROM public.coordinator_invitations
    WHERE lower(trim(email)) = v_clean_email AND status = 'pending'
    ORDER BY created_at DESC
    LIMIT 1;

    IF FOUND THEN
      -- Mark invitation as claimed immediately (one-time use)
      UPDATE public.coordinator_invitations
      SET
        status = 'claimed',
        claimed_by = NEW.id,
        claimed_at = now(),
        updated_at = now()
      WHERE id = v_invitation.id;

      -- Log activation in audit trail
      INSERT INTO public.admin_audit_log (
        actor_id,
        target_user_id,
        action_type,
        old_values,
        new_values,
        notes
      ) VALUES (
        v_invitation.invited_by,
        NEW.id,
        'invitation_claimed',
        jsonb_build_object('invitation_id', v_invitation.id, 'role', v_invitation.role),
        jsonb_build_object('user_id', NEW.id, 'email', v_clean_email),
        'Coordinator signed in and claimed pre-approved role'
      );

      -- Insert the authorized, active profile:
      INSERT INTO public.profiles (
        id,
        email,
        full_name,
        phone,
        role,
        assigned_district,
        assigned_center_id,
        is_active
      ) VALUES (
        NEW.id,
        NEW.email,
        COALESCE(nullif(trim(v_invitation.full_name), ''), v_full_name),
        COALESCE(nullif(trim(v_invitation.phone), ''), v_phone),
        v_invitation.role,
        v_invitation.assigned_district,
        v_invitation.assigned_center_id,
        v_invitation.is_active
      )
      ON CONFLICT (id) DO UPDATE
      SET
        email = EXCLUDED.email,
        role = EXCLUDED.role,
        assigned_district = EXCLUDED.assigned_district,
        assigned_center_id = EXCLUDED.assigned_center_id,
        is_active = EXCLUDED.is_active,
        full_name = EXCLUDED.full_name,
        phone = EXCLUDED.phone,
        updated_at = now();

      RETURN NEW;
    END IF;
  END IF;

  -- ----------------------------------------------------------------------------
  -- STRICT RULE: No valid, pending invitation exists for this email!
  -- Do NOT create an active profile.
  -- Do NOT assign default 'master_volunteer' role.
  -- Do NOT grant access to app data.
  -- Store an unapproved, inactive profile placeholder with role = NULL & is_active = false:
  -- ----------------------------------------------------------------------------
  INSERT INTO public.profiles (
    id,
    email,
    full_name,
    phone,
    role,
    assigned_district,
    assigned_center_id,
    is_active
  ) VALUES (
    NEW.id,
    NEW.email,
    v_full_name,
    v_phone,
    NULL,  -- No role assigned
    NULL,  -- No district
    NULL,  -- No Kendra
    false  -- INACTIVE: Access denied
  )
  ON CONFLICT (id) DO UPDATE
  SET
    email = EXCLUDED.email,
    updated_at = now();

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- ==============================================================================
-- 7B. RPC: claim_my_invitation (Allows authenticated user to claim pending invite)
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.claim_my_invitation()
RETURNS public.profiles
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_user_id UUID;
  v_user_email TEXT;
  v_invitation public.coordinator_invitations%ROWTYPE;
  v_updated_profile public.profiles%ROWTYPE;
BEGIN
  v_user_id := auth.uid();
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT lower(trim(email)) INTO v_user_email FROM auth.users WHERE id = v_user_id;
  IF v_user_email IS NULL OR v_user_email = '' THEN
    RETURN NULL;
  END IF;

  -- Look for pending invitation (case-insensitive)
  SELECT * INTO v_invitation
  FROM public.coordinator_invitations
  WHERE lower(trim(email)) = v_user_email AND status = 'pending'
  ORDER BY created_at DESC
  LIMIT 1;

  IF NOT FOUND THEN
    -- Return existing profile (which remains inactive if unapproved)
    SELECT * INTO v_updated_profile FROM public.profiles WHERE id = v_user_id;
    RETURN v_updated_profile;
  END IF;

  -- Mark invitation as claimed
  UPDATE public.coordinator_invitations
  SET
    status = 'claimed',
    claimed_by = v_user_id,
    claimed_at = now(),
    updated_at = now()
  WHERE id = v_invitation.id;

  -- Activate profile with appointed role and assignments
  INSERT INTO public.profiles (
    id, email, full_name, phone, role, assigned_district, assigned_center_id, is_active
  ) VALUES (
    v_user_id,
    v_user_email,
    COALESCE(nullif(trim(v_invitation.full_name), ''), split_part(v_user_email, '@', 1)),
    nullif(trim(v_invitation.phone), ''),
    v_invitation.role,
    v_invitation.assigned_district,
    v_invitation.assigned_center_id,
    v_invitation.is_active
  )
  ON CONFLICT (id) DO UPDATE
  SET
    role = EXCLUDED.role,
    assigned_district = EXCLUDED.assigned_district,
    assigned_center_id = EXCLUDED.assigned_center_id,
    is_active = EXCLUDED.is_active,
    full_name = EXCLUDED.full_name,
    phone = EXCLUDED.phone,
    updated_at = now()
  RETURNING * INTO v_updated_profile;

  -- Record audit log
  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_invitation.invited_by,
    v_user_id,
    'invitation_claimed',
    jsonb_build_object('invitation_id', v_invitation.id, 'role', v_invitation.role),
    jsonb_build_object('user_id', v_user_id, 'email', v_user_email),
    'Claimed pending invitation upon sign in'
  );

  RETURN v_updated_profile;
END;
$$;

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
    id = (SELECT auth.uid()) -- Allows viewing own profile (to see unapproved status card)
    OR (
      public.current_user_is_active() = true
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

DROP POLICY IF EXISTS "profiles_update_policy" ON public.profiles;
CREATE POLICY "profiles_update_policy" ON public.profiles
  FOR UPDATE
  TO authenticated
  USING (
    public.is_state_admin() AND public.current_user_is_active() = true
    OR (id = (SELECT auth.uid()) AND public.current_user_is_active() = true)
  )
  WITH CHECK (
    public.is_state_admin() AND public.current_user_is_active() = true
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
-- - Inactive / unapproved users: strictly denied.
DROP POLICY IF EXISTS "centers_select_policy" ON public.centers;
CREATE POLICY "centers_select_policy" ON public.centers
  FOR SELECT
  TO authenticated
  USING (
    public.current_user_is_active() = true
    AND (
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
    )
  );

DROP POLICY IF EXISTS "centers_insert_policy" ON public.centers;
CREATE POLICY "centers_insert_policy" ON public.centers
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.current_user_is_active() = true
    AND (
      public.is_state_admin()
      OR (
        public.current_user_role() = 'district_coordinator'
        AND public.current_user_district() IS NOT NULL
        AND district = public.current_user_district()
      )
    )
  );

DROP POLICY IF EXISTS "centers_update_policy" ON public.centers;
CREATE POLICY "centers_update_policy" ON public.centers
  FOR UPDATE
  TO authenticated
  USING (
    public.current_user_is_active() = true
    AND (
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
  )
  WITH CHECK (
    public.current_user_is_active() = true
    AND (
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
    )
  );

DROP POLICY IF EXISTS "centers_delete_policy" ON public.centers;
CREATE POLICY "centers_delete_policy" ON public.centers
  FOR DELETE
  TO authenticated
  USING (public.is_state_admin() AND public.current_user_is_active() = true);

-- ------------------------------------------------------------------------------
-- RLS POLICIES: PRACHAR_REPORTS
-- ------------------------------------------------------------------------------
-- Strict Scoping:
-- - Inactive / unapproved accounts: strictly denied.
-- - Authors view only their own reports.
-- - District Coordinators view reports in their assigned district.
-- - Center In-charges view reports attached to their assigned center.
-- - State Admin views all reports.
DROP POLICY IF EXISTS "prachar_select_policy" ON public.prachar_reports;
CREATE POLICY "prachar_select_policy" ON public.prachar_reports
  FOR SELECT
  TO authenticated
  USING (
    public.current_user_is_active() = true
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
    public.current_user_is_active() = true
    AND (
      public.is_state_admin()
      OR (
        public.current_user_district() IS NOT NULL
        AND district = public.current_user_district()
      )
      OR organizer_id = (SELECT auth.uid())
    )
  );

DROP POLICY IF EXISTS "events_insert_policy" ON public.events;
CREATE POLICY "events_insert_policy" ON public.events
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.current_user_is_active() = true
    AND (
      public.is_state_admin()
      OR (
        public.current_user_role() = 'district_coordinator'
        AND public.current_user_district() IS NOT NULL
        AND district = public.current_user_district()
      )
    )
  );

DROP POLICY IF EXISTS "events_update_policy" ON public.events;
CREATE POLICY "events_update_policy" ON public.events
  FOR UPDATE
  TO authenticated
  USING (
    public.current_user_is_active() = true
    AND (
      public.is_state_admin()
      OR (
        public.current_user_role() = 'district_coordinator'
        AND public.current_user_district() IS NOT NULL
        AND district = public.current_user_district()
      )
      OR organizer_id = (SELECT auth.uid())
    )
  )
  WITH CHECK (
    public.current_user_is_active() = true
    AND (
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
    )
  );

DROP POLICY IF EXISTS "events_delete_policy" ON public.events;
CREATE POLICY "events_delete_policy" ON public.events
  FOR DELETE
  TO authenticated
  USING (
    public.current_user_is_active() = true
    AND (
      public.is_state_admin()
      OR (
        public.current_user_role() = 'district_coordinator'
        AND public.current_user_district() IS NOT NULL
        AND district = public.current_user_district()
      )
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
    public.current_user_is_active() = true
    AND (
      public.is_state_admin()
      OR requester_id = (SELECT auth.uid())
      OR (
        public.current_user_role() = 'district_coordinator'
        AND public.current_user_district() IS NOT NULL
        AND district = public.current_user_district()
      )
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
-- Ensure the storage bucket exists, is PRIVATE (public = false), and enforces file constraints
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'prachar-photos',
  'prachar-photos',
  false,
  5242880, -- 5 MB maximum file size limit
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = 5242880,
  allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp'];

-- Drop legacy / previous storage policies
DROP POLICY IF EXISTS "storage_upload_prachar_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_read_prachar_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_update_prachar_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_delete_prachar_photos" ON storage.objects;

-- Upload policy: Authenticated active authors can upload ONLY to their own folder: <auth.uid()>/<report-id>/filename
-- The report must exist in prachar_reports and be in 'draft' or 'needs_correction' status.
CREATE POLICY "storage_upload_prachar_photos" ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active() = true
    AND (
      (auth.uid())::text = (storage.foldername(name))[1]
      OR (auth.uid())::text = split_part(name, '/', 1)
    )
    AND EXISTS (
      SELECT 1 FROM public.prachar_reports pr
      WHERE (
        pr.id::text = (storage.foldername(name))[2]
        OR pr.id::text = split_part(name, '/', 2)
      )
      AND pr.author_id = (SELECT auth.uid())
      AND pr.status IN ('draft', 'needs_correction')
    )
  );

-- Read policy:
-- 1. State Admins can view all photos statewide.
-- 2. Authors (including Masters/Volunteers) can view ONLY photos attached to their own reports.
-- 3. District Coordinators can ONLY view photos for reports in their assigned district.
-- 4. Center In-charges can ONLY view photos for reports linked to their Kendra.
-- 5. Non-author volunteers in the same district have ZERO access to other authors' photos.
-- 6. Inactive and anonymous users have ZERO access.
CREATE POLICY "storage_read_prachar_photos" ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active() = true
    AND (
      -- State Admin statewide access
      public.is_state_admin()

      -- Scoped access linked to the specific prachar report:
      OR EXISTS (
        SELECT 1 FROM public.prachar_reports pr
        WHERE (
          pr.id::text = (storage.foldername(name))[2]
          OR pr.id::text = split_part(name, '/', 2)
        )
        AND (
          -- Report Author viewing own report photos
          pr.author_id = (SELECT auth.uid())

          -- District Coordinator strictly scoped to reports in their assigned district
          OR (
            public.current_user_role() = 'district_coordinator'
            AND public.current_user_district() IS NOT NULL
            AND pr.district = public.current_user_district()
          )

          -- Center In-charge strictly scoped to reports linked to their assigned Kendra
          OR (
            public.current_user_role() = 'center_incharge'
            AND public.current_user_center_id() IS NOT NULL
            AND pr.center_id = public.current_user_center_id()
          )
        )
      )
    )
  );

-- Update (Replace) policy:
-- Authors can replace photos ONLY for their own reports while in draft or needs_correction.
-- State Admins CANNOT replace photos (field evidence lock).
CREATE POLICY "storage_update_prachar_photos" ON storage.objects
  FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active() = true
    AND (
      (auth.uid())::text = (storage.foldername(name))[1]
      OR (auth.uid())::text = split_part(name, '/', 1)
    )
    AND EXISTS (
      SELECT 1 FROM public.prachar_reports pr
      WHERE (
        pr.id::text = (storage.foldername(name))[2]
        OR pr.id::text = split_part(name, '/', 2)
      )
      AND pr.author_id = (SELECT auth.uid())
      AND pr.status IN ('draft', 'needs_correction')
    )
  )
  WITH CHECK (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active() = true
    AND (
      (auth.uid())::text = (storage.foldername(name))[1]
      OR (auth.uid())::text = split_part(name, '/', 1)
    )
  );

-- Delete policy: Authenticated authors can delete ONLY their own uploaded photos while in draft or needs_correction.
-- State Admins CANNOT delete photos in Phase 5.
CREATE POLICY "storage_delete_prachar_photos" ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active() = true
    AND (
      (auth.uid())::text = (storage.foldername(name))[1]
      OR (auth.uid())::text = split_part(name, '/', 1)
    )
    AND EXISTS (
      SELECT 1 FROM public.prachar_reports pr
      WHERE (
        pr.id::text = (storage.foldername(name))[2]
        OR pr.id::text = split_part(name, '/', 2)
      )
      AND pr.author_id = (SELECT auth.uid())
      AND pr.status IN ('draft', 'needs_correction')
    )
  );

-- ==============================================================================
-- 12. RLS POLICIES FOR USER MANAGEMENT & AUDIT LOGS (PHASE 6)
-- ==============================================================================
-- coordinator_invitations: ONLY active State Admins can SELECT
DROP POLICY IF EXISTS "coord_invitations_select_admin" ON public.coordinator_invitations;
CREATE POLICY "coord_invitations_select_admin" ON public.coordinator_invitations
  FOR SELECT
  TO authenticated
  USING (
    public.is_state_admin() AND public.current_user_is_active() = true
  );

DROP POLICY IF EXISTS "coord_invitations_insert_disabled" ON public.coordinator_invitations;
CREATE POLICY "coord_invitations_insert_disabled" ON public.coordinator_invitations
  FOR INSERT TO authenticated WITH CHECK (false);

DROP POLICY IF EXISTS "coord_invitations_update_disabled" ON public.coordinator_invitations;
CREATE POLICY "coord_invitations_update_disabled" ON public.coordinator_invitations
  FOR UPDATE TO authenticated USING (false);

DROP POLICY IF EXISTS "coord_invitations_delete_disabled" ON public.coordinator_invitations;
CREATE POLICY "coord_invitations_delete_disabled" ON public.coordinator_invitations
  FOR DELETE TO authenticated USING (false);

-- admin_audit_log: ONLY active State Admins can SELECT. Logs are immutable.
DROP POLICY IF EXISTS "admin_audit_log_select_admin" ON public.admin_audit_log;
CREATE POLICY "admin_audit_log_select_admin" ON public.admin_audit_log
  FOR SELECT
  TO authenticated
  USING (
    public.is_state_admin() AND public.current_user_is_active() = true
  );

DROP POLICY IF EXISTS "admin_audit_log_insert_disabled" ON public.admin_audit_log;
CREATE POLICY "admin_audit_log_insert_disabled" ON public.admin_audit_log
  FOR INSERT TO authenticated WITH CHECK (false);

DROP POLICY IF EXISTS "admin_audit_log_update_disabled" ON public.admin_audit_log;
CREATE POLICY "admin_audit_log_update_disabled" ON public.admin_audit_log
  FOR UPDATE TO authenticated USING (false);

DROP POLICY IF EXISTS "admin_audit_log_delete_disabled" ON public.admin_audit_log;
CREATE POLICY "admin_audit_log_delete_disabled" ON public.admin_audit_log
  FOR DELETE TO authenticated USING (false);

-- ==============================================================================
-- 13. STATE ADMIN USER MANAGEMENT RPC FUNCTIONS (PHASE 6)
-- ==============================================================================

-- 13.1 Update User Profile with self-protection and zero-admin prevention
CREATE OR REPLACE FUNCTION public.admin_update_user_profile(
  p_target_user_id UUID,
  p_full_name TEXT,
  p_phone TEXT,
  p_role TEXT,
  p_assigned_district TEXT,
  p_assigned_center_id UUID,
  p_is_active BOOLEAN
)
RETURNS public.profiles
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_old_profile public.profiles%ROWTYPE;
  v_updated_profile public.profiles%ROWTYPE;
  v_active_admin_count INT;
  v_action_type TEXT := 'profile_updated';
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Access denied: Only active State Administrators can update coordinator roles and profiles.';
  END IF;

  SELECT * INTO v_old_profile
  FROM public.profiles
  WHERE id = p_target_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user profile not found.';
  END IF;

  IF p_target_user_id = v_caller_id THEN
    IF p_is_active = false THEN
      RAISE EXCEPTION 'Security error: You cannot deactivate your own State Administrator account.';
    END IF;

    IF p_role <> 'state_admin' THEN
      RAISE EXCEPTION 'Security error: You cannot revoke your own State Administrator role.';
    END IF;
  END IF;

  IF v_old_profile.role = 'state_admin' AND (p_role <> 'state_admin' OR p_is_active = false) THEN
    SELECT COUNT(*) INTO v_active_admin_count
    FROM public.profiles
    WHERE role = 'state_admin' AND is_active = true AND id <> p_target_user_id;

    IF v_active_admin_count = 0 THEN
      RAISE EXCEPTION 'Security error: Cannot demote or deactivate the last remaining active State Administrator in Odisha.';
    END IF;
  END IF;

  IF p_role NOT IN ('state_admin', 'district_coordinator', 'center_incharge', 'master_volunteer') THEN
    RAISE EXCEPTION 'Invalid role: %', p_role;
  END IF;

  IF p_role = 'district_coordinator' AND (p_assigned_district IS NULL OR trim(p_assigned_district) = '') THEN
    RAISE EXCEPTION 'Validation error: A District Coordinator must be assigned to an Odisha district.';
  END IF;

  IF p_role = 'center_incharge' AND p_assigned_center_id IS NULL THEN
    RAISE EXCEPTION 'Validation error: A Center In-charge must be assigned to a specific Dhyana Kendra.';
  END IF;

  IF p_assigned_center_id IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM public.centers WHERE id = p_assigned_center_id) THEN
      RAISE EXCEPTION 'Validation error: The specified Dhyana Kendra does not exist.';
    END IF;
  END IF;

  IF v_old_profile.role <> p_role THEN
    v_action_type := 'role_changed';
  ELSIF v_old_profile.is_active <> p_is_active THEN
    v_action_type := CASE WHEN p_is_active THEN 'user_activated' ELSE 'user_deactivated' END;
  ELSIF v_old_profile.assigned_district IS DISTINCT FROM p_assigned_district THEN
    v_action_type := 'district_reassigned';
  ELSIF v_old_profile.assigned_center_id IS DISTINCT FROM p_assigned_center_id THEN
    v_action_type := 'center_reassigned';
  END IF;

  UPDATE public.profiles
  SET
    full_name = trim(p_full_name),
    phone = nullif(trim(p_phone), ''),
    role = p_role,
    assigned_district = nullif(trim(p_assigned_district), ''),
    assigned_center_id = p_assigned_center_id,
    is_active = p_is_active,
    updated_at = now()
  WHERE id = p_target_user_id
  RETURNING * INTO v_updated_profile;

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    old_values,
    new_values,
    notes
  ) VALUES (
    v_caller_id,
    p_target_user_id,
    v_action_type,
    jsonb_build_object(
      'full_name', v_old_profile.full_name,
      'phone', v_old_profile.phone,
      'role', v_old_profile.role,
      'assigned_district', v_old_profile.assigned_district,
      'assigned_center_id', v_old_profile.assigned_center_id,
      'is_active', v_old_profile.is_active
    ),
    jsonb_build_object(
      'full_name', v_updated_profile.full_name,
      'phone', v_updated_profile.phone,
      'role', v_updated_profile.role,
      'assigned_district', v_updated_profile.assigned_district,
      'assigned_center_id', v_updated_profile.assigned_center_id,
      'is_active', v_updated_profile.is_active
    ),
    'Updated via State Admin Console'
  );

  RETURN v_updated_profile;
END;
$$;

-- 13.2 Pre-approve and invite a new coordinator
CREATE OR REPLACE FUNCTION public.admin_invite_coordinator(
  p_email TEXT,
  p_full_name TEXT,
  p_phone TEXT,
  p_role TEXT,
  p_assigned_district TEXT,
  p_assigned_center_id UUID
)
RETURNS public.coordinator_invitations
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_clean_email TEXT;
  v_invitation public.coordinator_invitations%ROWTYPE;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Access denied: Only active State Administrators can pre-approve and invite coordinators.';
  END IF;

  v_clean_email := lower(trim(p_email));
  IF v_clean_email = '' OR v_clean_email NOT LIKE '%@%' THEN
    RAISE EXCEPTION 'Validation error: A valid email address is required.';
  END IF;

  IF EXISTS (SELECT 1 FROM public.profiles WHERE lower(email) = v_clean_email) THEN
    RAISE EXCEPTION 'User with email % is already registered. You can update their role directly from the Manage Users screen.', v_clean_email;
  END IF;

  IF p_role = 'district_coordinator' AND (p_assigned_district IS NULL OR trim(p_assigned_district) = '') THEN
    RAISE EXCEPTION 'Validation error: A District Coordinator must be assigned to an Odisha district.';
  END IF;

  IF p_role = 'center_incharge' AND p_assigned_center_id IS NULL THEN
    RAISE EXCEPTION 'Validation error: A Center In-charge must be assigned to a specific Dhyana Kendra.';
  END IF;

  INSERT INTO public.coordinator_invitations (
    email,
    full_name,
    phone,
    role,
    assigned_district,
    assigned_center_id,
    is_active,
    status,
    invited_by
  ) VALUES (
    v_clean_email,
    trim(p_full_name),
    nullif(trim(p_phone), ''),
    p_role,
    nullif(trim(p_assigned_district), ''),
    p_assigned_center_id,
    true,
    'pending',
    v_caller_id
  )
  ON CONFLICT DO NOTHING
  RETURNING * INTO v_invitation;

  IF v_invitation.id IS NULL THEN
    UPDATE public.coordinator_invitations
    SET
      full_name = trim(p_full_name),
      phone = nullif(trim(p_phone), ''),
      role = p_role,
      assigned_district = nullif(trim(p_assigned_district), ''),
      assigned_center_id = p_assigned_center_id,
      status = 'pending',
      invited_by = v_caller_id,
      updated_at = now()
    WHERE lower(email) = v_clean_email AND status = 'pending'
    RETURNING * INTO v_invitation;
  END IF;

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    old_values,
    new_values,
    notes
  ) VALUES (
    v_caller_id,
    NULL,
    'coordinator_invited',
    NULL,
    jsonb_build_object(
      'email', v_clean_email,
      'full_name', p_full_name,
      'role', p_role,
      'assigned_district', p_assigned_district,
      'assigned_center_id', p_assigned_center_id
    ),
    'Pre-approved for magic-link onboarding'
  );

  RETURN v_invitation;
END;
$$;

-- 13.3 Revoke an invitation
CREATE OR REPLACE FUNCTION public.admin_revoke_invitation(
  p_invitation_id UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_inv public.coordinator_invitations%ROWTYPE;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Access denied: Only active State Administrators can revoke invitations.';
  END IF;

  SELECT * INTO v_inv
  FROM public.coordinator_invitations
  WHERE id = p_invitation_id AND status = 'pending';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pending invitation not found.';
  END IF;

  UPDATE public.coordinator_invitations
  SET status = 'revoked', updated_at = now()
  WHERE id = p_invitation_id;

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    old_values,
    new_values,
    notes
  ) VALUES (
    v_caller_id,
    NULL,
    'invitation_revoked',
    jsonb_build_object('email', v_inv.email, 'role', v_inv.role),
    jsonb_build_object('status', 'revoked'),
    'Invitation revoked by State Admin'
  );

  RETURN true;
END;
$$;

-- ==============================================================================
-- 14. REVOKE PUBLIC EXECUTE ON INTERNAL TRIGGER FUNCTIONS
-- ==============================================================================
-- Security best practice: Prevent direct external execution of internal trigger functions
REVOKE EXECUTE ON FUNCTION public.handle_updated_at() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.guard_profile_updates() FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.guard_prachar_report_status() FROM PUBLIC, anon, authenticated;

-- ==============================================================================
-- 15. PHASE 7: PUBLIC INTEREST APPLICATIONS & CORE-TEAM ACCESS CONTROL
-- ==============================================================================

-- 15.1 Permission flag on profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS can_review_district_applications BOOLEAN NOT NULL DEFAULT false;

-- 15.2 Table: public_interest_applications
CREATE TABLE IF NOT EXISTS public.public_interest_applications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  full_name TEXT NOT NULL,
  phone TEXT NOT NULL,
  email TEXT,
  district TEXT NOT NULL,
  city_or_village TEXT,
  interest_type TEXT NOT NULL DEFAULT 'meditation_learner'
    CHECK (interest_type IN ('meditation_learner', 'event_updates', 'volunteer_seva', 'master_enquiry')),
  preferred_language TEXT NOT NULL DEFAULT 'odia'
    CHECK (preferred_language IN ('odia', 'hindi', 'english')),
  message TEXT,
  consent_given BOOLEAN NOT NULL CHECK (consent_given = true),
  status TEXT NOT NULL DEFAULT 'new'
    CHECK (status IN ('new', 'under_review', 'approved', 'declined', 'archived')),
  assigned_to UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  review_note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_pub_app_status ON public.public_interest_applications(status);
CREATE INDEX IF NOT EXISTS idx_pub_app_district ON public.public_interest_applications(district);
CREATE INDEX IF NOT EXISTS idx_pub_app_interest ON public.public_interest_applications(interest_type);
CREATE INDEX IF NOT EXISTS idx_pub_app_phone ON public.public_interest_applications(phone);
CREATE INDEX IF NOT EXISTS idx_pub_app_email ON public.public_interest_applications(lower(email));
CREATE INDEX IF NOT EXISTS idx_pub_app_created ON public.public_interest_applications(created_at DESC);

-- Trigger for auto updated_at
DROP TRIGGER IF EXISTS trigger_public_interest_applications_updated_at ON public.public_interest_applications;
CREATE TRIGGER trigger_public_interest_applications_updated_at
  BEFORE UPDATE ON public.public_interest_applications
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- 15.3 Reviewer helper function
CREATE OR REPLACE FUNCTION public.can_review_applications(p_district TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
  SELECT (
    public.is_state_admin() AND public.current_user_is_active()
  ) OR (
    public.current_user_is_active() AND
    public.current_user_role() = 'district_coordinator' AND
    p_district = public.current_user_district() AND
    EXISTS (
      SELECT 1 FROM public.profiles
      WHERE id = (SELECT auth.uid())
        AND can_review_district_applications = true
    )
  );
$$;

-- 15.4 Row Level Security (RLS) & Direct Table Access Lockdown
ALTER TABLE public.public_interest_applications ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "applications_select_authorized" ON public.public_interest_applications;
DROP POLICY IF EXISTS "applications_insert_public" ON public.public_interest_applications;
DROP POLICY IF EXISTS "applications_update_authorized" ON public.public_interest_applications;
DROP POLICY IF EXISTS "applications_delete_state_admin" ON public.public_interest_applications;

-- CRITICAL SECURITY RULE:
-- NO INSERT POLICY IS CREATED ON THIS TABLE.
-- Direct client insertion via Supabase REST API (.insert()) is 100% blocked by RLS default-deny.
-- Submissions MUST pass through the rate-limited SECURITY DEFINER RPC function below.
REVOKE INSERT ON public.public_interest_applications FROM PUBLIC, anon, authenticated;

CREATE POLICY "applications_select_authorized"
  ON public.public_interest_applications
  FOR SELECT
  TO authenticated
  USING (public.can_review_applications(district));

CREATE POLICY "applications_update_authorized"
  ON public.public_interest_applications
  FOR UPDATE
  TO authenticated
  USING (public.can_review_applications(district))
  WITH CHECK (public.can_review_applications(district));

CREATE POLICY "applications_delete_state_admin"
  ON public.public_interest_applications
  FOR DELETE
  TO authenticated
  USING (public.is_state_admin() AND public.current_user_is_active());

-- 15.5 RPC Functions: Public Submission with Server-Side Validation & Anti-Spam
CREATE OR REPLACE FUNCTION public.submit_public_interest_application(
  p_full_name TEXT,
  p_phone TEXT,
  p_email TEXT DEFAULT NULL,
  p_district TEXT DEFAULT NULL,
  p_city_or_village TEXT DEFAULT NULL,
  p_interest_type TEXT DEFAULT 'meditation_learner',
  p_preferred_language TEXT DEFAULT 'odia',
  p_message TEXT DEFAULT NULL,
  p_consent_given BOOLEAN DEFAULT true,
  p_turnstile_token TEXT DEFAULT NULL -- Prepared for optional future Cloudflare Turnstile verification
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_clean_name TEXT;
  v_clean_phone TEXT;
  v_clean_email TEXT;
  v_clean_district TEXT;
  v_clean_message TEXT;
  v_app_id UUID;
BEGIN
  -- Input Sanitization & Server-side Validations
  v_clean_name := trim(p_full_name);
  v_clean_phone := trim(regexp_replace(p_phone, '[^0-9+]', '', 'g'));
  v_clean_email := lower(nullif(trim(p_email), ''));
  v_clean_district := trim(p_district);
  v_clean_message := nullif(trim(p_message), '');

  -- 1. Full Name Validation: 2 to 100 characters
  IF v_clean_name IS NULL OR char_length(v_clean_name) < 2 OR char_length(v_clean_name) > 100 THEN
    RAISE EXCEPTION 'Full name must be between 2 and 100 characters.';
  END IF;

  -- 2. Phone Validation: Must contain 10 to 15 digits
  IF v_clean_phone IS NULL OR char_length(regexp_replace(v_clean_phone, '[^0-9]', '', 'g')) < 10 OR char_length(v_clean_phone) > 15 THEN
    RAISE EXCEPTION 'Please provide a valid 10-digit mobile number.';
  END IF;

  -- 3. Email Validation (if provided): Format and length check
  IF v_clean_email IS NOT NULL THEN
    IF char_length(v_clean_email) > 255 OR v_clean_email NOT LIKE '%_@__%.__%' THEN
      RAISE EXCEPTION 'Please provide a valid email address.';
    END IF;
  END IF;

  -- 4. District Validation: Required, max 60 chars
  IF v_clean_district IS NULL OR char_length(v_clean_district) < 2 OR char_length(v_clean_district) > 60 THEN
    RAISE EXCEPTION 'Please select your district in Odisha.';
  END IF;

  -- 5. Interest Type Validation
  IF p_interest_type NOT IN ('meditation_learner', 'event_updates', 'volunteer_seva', 'master_enquiry') THEN
    RAISE EXCEPTION 'Invalid interest type.';
  END IF;

  -- 6. Preferred Language Validation
  IF p_preferred_language NOT IN ('odia', 'hindi', 'english') THEN
    RAISE EXCEPTION 'Invalid preferred language.';
  END IF;

  -- 7. Mandatory Consent Check
  IF p_consent_given IS NOT TRUE THEN
    RAISE EXCEPTION 'Explicit consent is required to submit your enquiry.';
  END IF;

  -- 8. Maximum Message Length Validation (1000 characters)
  IF v_clean_message IS NOT NULL AND char_length(v_clean_message) > 1000 THEN
    RAISE EXCEPTION 'Message must not exceed 1000 characters.';
  END IF;

  -- Optional Future Cloudflare Turnstile Verification Hook
  IF p_turnstile_token IS NOT NULL AND p_turnstile_token = 'INVALID_TOKEN' THEN
    RAISE EXCEPTION 'Anti-bot verification failed. Please try again.';
  END IF;

  -- Server-Side 15-Minute Anti-Spam Rate Limiting (Zero-Cost)
  IF EXISTS (
    SELECT 1 FROM public.public_interest_applications
    WHERE phone = v_clean_phone
      AND created_at > (timezone('utc'::text, now()) - INTERVAL '15 minutes')
  ) THEN
    RAISE EXCEPTION 'An application with this phone number was recently received. Please allow 15 minutes before submitting again.';
  END IF;

  IF v_clean_email IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.public_interest_applications
    WHERE lower(email) = v_clean_email
      AND created_at > (timezone('utc'::text, now()) - INTERVAL '15 minutes')
  ) THEN
    RAISE EXCEPTION 'An application with this email was recently received. Please allow 15 minutes before submitting again.';
  END IF;

  -- Secure Internal Insertion (Bypasses table RLS via SECURITY DEFINER)
  INSERT INTO public.public_interest_applications (
    full_name,
    phone,
    email,
    district,
    city_or_village,
    interest_type,
    preferred_language,
    message,
    consent_given,
    status
  ) VALUES (
    v_clean_name,
    v_clean_phone,
    v_clean_email,
    v_clean_district,
    nullif(trim(p_city_or_village), ''),
    p_interest_type,
    p_preferred_language,
    v_clean_message,
    true,
    'new'
  )
  RETURNING id INTO v_app_id;

  RETURN jsonb_build_object(
    'success', true,
    'id', v_app_id,
    'message', 'Application submitted successfully. A PSSM Odisha coordinator will reach out to you.'
  );
END;
$$;

-- Execution granted ONLY to anon and authenticated for public submissions
REVOKE ALL ON FUNCTION public.submit_public_interest_application(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BOOLEAN, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.submit_public_interest_application(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BOOLEAN, TEXT) TO anon, authenticated;

CREATE OR REPLACE FUNCTION public.admin_update_application_status(
  p_application_id UUID,
  p_new_status TEXT,
  p_review_note TEXT DEFAULT NULL,
  p_assigned_to UUID DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_app RECORD;
  v_caller_id UUID;
  v_old_status TEXT;
BEGIN
  v_caller_id := (SELECT auth.uid());

  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Caller is not an active user.';
  END IF;

  SELECT * INTO v_app
  FROM public.public_interest_applications
  WHERE id = p_application_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Application not found.';
  END IF;

  IF NOT public.can_review_applications(v_app.district) THEN
    RAISE EXCEPTION 'Unauthorized: You do not have permission to review applications in % district.', v_app.district;
  END IF;

  IF p_new_status NOT IN ('new', 'under_review', 'approved', 'declined', 'archived') THEN
    RAISE EXCEPTION 'Invalid status value: %', p_new_status;
  END IF;

  v_old_status := v_app.status;

  UPDATE public.public_interest_applications
  SET
    status = p_new_status,
    reviewed_by = v_caller_id,
    assigned_to = COALESCE(p_assigned_to, assigned_to),
    review_note = COALESCE(p_review_note, review_note),
    updated_at = timezone('utc'::text, now())
  WHERE id = p_application_id;

  IF public.is_state_admin() THEN
    INSERT INTO public.admin_audit_log (
      actor_id,
      target_user_id,
      action_type,
      old_values,
      new_values,
      notes
    ) VALUES (
      v_caller_id,
      NULL,
      'application_status_updated',
      jsonb_build_object('application_id', p_application_id, 'status', v_old_status),
      jsonb_build_object('application_id', p_application_id, 'status', p_new_status, 'note', p_review_note),
      format('Application for %s in %s changed to %s', v_app.full_name, v_app.district, p_new_status)
    );
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'message', format('Application status updated to %s.', p_new_status)
  );
END;
$$;

-- Anonymous users CANNOT call internal administrative RPCs!
REVOKE ALL ON FUNCTION public.admin_update_application_status(UUID, TEXT, TEXT, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_update_application_status(UUID, TEXT, TEXT, UUID) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_convert_application_to_invitation(
  p_application_id UUID,
  p_role TEXT,
  p_assigned_district TEXT DEFAULT NULL,
  p_assigned_center_id UUID DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_app RECORD;
  v_admin_id UUID;
  v_invitation_id UUID;
  v_clean_email TEXT;
BEGIN
  v_admin_id := (SELECT auth.uid());

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Unauthorized: Only an active State Administrator may convert applications to coordinator invitations.';
  END IF;

  SELECT * INTO v_app
  FROM public.public_interest_applications
  WHERE id = p_application_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Application not found.';
  END IF;

  v_clean_email := lower(nullif(trim(v_app.email), ''));
  IF v_clean_email IS NULL THEN
    RAISE EXCEPTION 'Cannot convert application without a valid email address. Please update applicant email first.';
  END IF;

  IF p_role NOT IN ('state_admin', 'district_coordinator', 'center_incharge', 'master_volunteer') THEN
    RAISE EXCEPTION 'Invalid role: %', p_role;
  END IF;

  IF p_role = 'district_coordinator' AND (p_assigned_district IS NULL OR trim(p_assigned_district) = '') THEN
    RAISE EXCEPTION 'District Coordinator role requires an assigned district.';
  END IF;

  IF p_role = 'center_incharge' AND p_assigned_center_id IS NULL THEN
    RAISE EXCEPTION 'Center In-charge role requires an assigned Dhyana Kendra.';
  END IF;

  IF EXISTS (SELECT 1 FROM public.profiles WHERE lower(email) = v_clean_email) THEN
    RAISE EXCEPTION 'A coordinator with email % is already registered.', v_clean_email;
  END IF;

  IF EXISTS (SELECT 1 FROM public.coordinator_invitations WHERE lower(email) = v_clean_email AND status = 'pending') THEN
    RAISE EXCEPTION 'A pending invitation already exists for %.', v_clean_email;
  END IF;

  INSERT INTO public.coordinator_invitations (
    email,
    full_name,
    phone,
    role,
    assigned_district,
    assigned_center_id,
    is_active,
    status,
    invited_by
  ) VALUES (
    v_clean_email,
    v_app.full_name,
    v_app.phone,
    p_role,
    p_assigned_district,
    p_assigned_center_id,
    true,
    'pending',
    v_admin_id
  )
  RETURNING id INTO v_invitation_id;

  UPDATE public.public_interest_applications
  SET
    status = 'approved',
    reviewed_by = v_admin_id,
    review_note = COALESCE(review_note || E'\n', '') || format('Converted to coordinator invitation (%s) by State Admin on %s.', p_role, CURRENT_DATE),
    updated_at = timezone('utc'::text, now())
  WHERE id = p_application_id;

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    old_values,
    new_values,
    notes
  ) VALUES (
    v_admin_id,
    NULL,
    'application_converted_to_invitation',
    jsonb_build_object('application_id', p_application_id, 'old_status', v_app.status),
    jsonb_build_object('invitation_id', v_invitation_id, 'email', v_clean_email, 'role', p_role, 'district', p_assigned_district),
    format('Converted application for %s into coordinator invitation (%s)', v_app.full_name, p_role)
  );

  RETURN jsonb_build_object(
    'success', true,
    'invitation_id', v_invitation_id,
    'message', format('Successfully created coordinator invitation for %s. They may now sign in using magic link.', v_app.full_name)
  );
END;
$$;

-- Anonymous users CANNOT call internal conversion RPC!
REVOKE ALL ON FUNCTION public.admin_convert_application_to_invitation(UUID, TEXT, TEXT, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_convert_application_to_invitation(UUID, TEXT, TEXT, UUID) TO authenticated;


-- ==============================================================================
-- 16. MATERIALS, LITERATURE & DISTRIBUTION MANAGEMENT (PHASE 8)
-- ==============================================================================

-- 16.1 Table: public.materials
CREATE TABLE IF NOT EXISTS public.materials (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  category TEXT NOT NULL CHECK (category IN ('books', 'pamphlets', 'caps', 'posters', 'banners', 'audio_video', 'other')),
  language TEXT NOT NULL DEFAULT 'odia' CHECK (language IN ('odia', 'hindi', 'english', 'multilingual', 'none')),
  unit_of_measure TEXT NOT NULL DEFAULT 'pieces' CHECK (unit_of_measure IN ('pieces', 'bundles', 'boxes', 'sets', 'rolls')),
  minimum_stock_level INTEGER NOT NULL DEFAULT 50 CHECK (minimum_stock_level >= 0),
  description TEXT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_materials_category ON public.materials(category);
CREATE INDEX IF NOT EXISTS idx_materials_language ON public.materials(language);
CREATE INDEX IF NOT EXISTS idx_materials_is_active ON public.materials(is_active);
CREATE INDEX IF NOT EXISTS idx_materials_name ON public.materials(name);

DROP TRIGGER IF EXISTS trigger_materials_updated_at ON public.materials;
CREATE TRIGGER trigger_materials_updated_at
  BEFORE UPDATE ON public.materials
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- 16.2 Table: public.material_stock
CREATE TABLE IF NOT EXISTS public.material_stock (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  material_id UUID NOT NULL REFERENCES public.materials(id) ON DELETE CASCADE,
  district TEXT NOT NULL,
  center_id UUID REFERENCES public.centers(id) ON DELETE CASCADE,
  quantity_available INTEGER NOT NULL DEFAULT 0 CHECK (quantity_available >= 0),
  last_updated_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_material_stock_location
  ON public.material_stock (material_id, district, COALESCE(center_id, '00000000-0000-0000-0000-000000000000'::uuid));

CREATE INDEX IF NOT EXISTS idx_material_stock_district ON public.material_stock(district);
CREATE INDEX IF NOT EXISTS idx_material_stock_center ON public.material_stock(center_id);
CREATE INDEX IF NOT EXISTS idx_material_stock_qty ON public.material_stock(quantity_available);

DROP TRIGGER IF EXISTS trigger_material_stock_updated_at ON public.material_stock;
CREATE TRIGGER trigger_material_stock_updated_at
  BEFORE UPDATE ON public.material_stock
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- 16.3 Table: public.material_requests
CREATE TABLE IF NOT EXISTS public.material_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  requester_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  district TEXT NOT NULL,
  center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  material_id UUID NOT NULL REFERENCES public.materials(id) ON DELETE RESTRICT,
  requested_quantity INTEGER NOT NULL CHECK (requested_quantity > 0),
  purpose TEXT,
  request_status TEXT NOT NULL DEFAULT 'submitted'
    CHECK (request_status IN ('draft', 'submitted', 'approved', 'partially_fulfilled', 'fulfilled', 'rejected', 'cancelled')),
  admin_note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_mat_req_requester ON public.material_requests(requester_id);
CREATE INDEX IF NOT EXISTS idx_mat_req_district ON public.material_requests(district);
CREATE INDEX IF NOT EXISTS idx_mat_req_center ON public.material_requests(center_id);
CREATE INDEX IF NOT EXISTS idx_mat_req_status ON public.material_requests(request_status);
CREATE INDEX IF NOT EXISTS idx_mat_req_material ON public.material_requests(material_id);
CREATE INDEX IF NOT EXISTS idx_mat_req_created ON public.material_requests(created_at DESC);

DROP TRIGGER IF EXISTS trigger_material_requests_updated_at ON public.material_requests;
CREATE TRIGGER trigger_material_requests_updated_at
  BEFORE UPDATE ON public.material_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- 16.4 Table: public.material_transactions
CREATE TABLE IF NOT EXISTS public.material_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  material_id UUID NOT NULL REFERENCES public.materials(id) ON DELETE RESTRICT,
  from_district TEXT,
  from_center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  to_district TEXT,
  to_center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  transaction_type TEXT NOT NULL
    CHECK (transaction_type IN ('stock_added', 'dispatched', 'received', 'adjusted', 'returned')),
  linked_request_id UUID REFERENCES public.material_requests(id) ON DELETE SET NULL,
  note TEXT,
  recorded_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_mat_tx_material ON public.material_transactions(material_id);
CREATE INDEX IF NOT EXISTS idx_mat_tx_from_district ON public.material_transactions(from_district);
CREATE INDEX IF NOT EXISTS idx_mat_tx_to_district ON public.material_transactions(to_district);
CREATE INDEX IF NOT EXISTS idx_mat_tx_request ON public.material_transactions(linked_request_id);
CREATE INDEX IF NOT EXISTS idx_mat_tx_type ON public.material_transactions(transaction_type);
CREATE INDEX IF NOT EXISTS idx_mat_tx_created ON public.material_transactions(created_at DESC);

-- 16.5 Row Level Security (RLS)
ALTER TABLE public.materials ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "materials_select_authenticated" ON public.materials;
DROP POLICY IF EXISTS "materials_write_state_admin" ON public.materials;

CREATE POLICY "materials_select_authenticated"
  ON public.materials
  FOR SELECT
  TO authenticated
  USING (public.current_user_is_active());

CREATE POLICY "materials_write_state_admin"
  ON public.materials
  FOR ALL
  TO authenticated
  USING (public.is_state_admin() AND public.current_user_is_active())
  WITH CHECK (public.is_state_admin() AND public.current_user_is_active());

ALTER TABLE public.material_stock ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "material_stock_select_authorized" ON public.material_stock;
DROP POLICY IF EXISTS "material_stock_insert_disabled" ON public.material_stock;
DROP POLICY IF EXISTS "material_stock_update_disabled" ON public.material_stock;
DROP POLICY IF EXISTS "material_stock_delete_disabled" ON public.material_stock;

REVOKE INSERT, UPDATE, DELETE ON public.material_stock FROM PUBLIC, anon, authenticated;

CREATE POLICY "material_stock_select_authorized"
  ON public.material_stock
  FOR SELECT
  TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (public.current_user_role() = 'district_coordinator' AND district = public.current_user_district()) OR
      (public.current_user_role() IN ('center_incharge', 'master_volunteer') AND center_id = public.current_user_center_id())
    )
  );

ALTER TABLE public.material_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "material_requests_select_authorized" ON public.material_requests;
DROP POLICY IF EXISTS "material_requests_insert_authorized" ON public.material_requests;
DROP POLICY IF EXISTS "material_requests_update_authorized" ON public.material_requests;
DROP POLICY IF EXISTS "material_requests_delete_authorized" ON public.material_requests;

CREATE POLICY "material_requests_select_authorized"
  ON public.material_requests
  FOR SELECT
  TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (public.current_user_role() = 'district_coordinator' AND district = public.current_user_district()) OR
      (public.current_user_role() = 'center_incharge' AND (center_id = public.current_user_center_id() OR requester_id = (SELECT auth.uid()))) OR
      (public.current_user_role() = 'master_volunteer' AND requester_id = (SELECT auth.uid()))
    )
  );

CREATE POLICY "material_requests_insert_authorized"
  ON public.material_requests
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.current_user_is_active() AND
    requester_id = (SELECT auth.uid()) AND (
      public.is_state_admin() OR
      (public.current_user_role() = 'district_coordinator' AND district = public.current_user_district()) OR
      (public.current_user_role() = 'center_incharge' AND center_id = public.current_user_center_id() AND district = public.current_user_district())
    )
  );

CREATE POLICY "material_requests_update_authorized"
  ON public.material_requests
  FOR UPDATE
  TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (requester_id = (SELECT auth.uid()) AND request_status IN ('draft', 'submitted'))
    )
  )
  WITH CHECK (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (requester_id = (SELECT auth.uid()) AND request_status IN ('draft', 'submitted', 'cancelled'))
    )
  );

CREATE POLICY "material_requests_delete_authorized"
  ON public.material_requests
  FOR DELETE
  TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (requester_id = (SELECT auth.uid()) AND request_status = 'draft')
    )
  );

ALTER TABLE public.material_transactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "material_transactions_select_authorized" ON public.material_transactions;

REVOKE INSERT, UPDATE, DELETE ON public.material_transactions FROM PUBLIC, anon, authenticated;

CREATE POLICY "material_transactions_select_authorized"
  ON public.material_transactions
  FOR SELECT
  TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (public.current_user_role() = 'district_coordinator' AND (
        from_district = public.current_user_district() OR
        to_district = public.current_user_district()
      )) OR
      (public.current_user_role() = 'center_incharge' AND (
        from_center_id = public.current_user_center_id() OR
        to_center_id = public.current_user_center_id()
      ))
    )
  );

-- 16.6 Atomic Inventory RPC Functions
CREATE OR REPLACE FUNCTION public.admin_add_or_adjust_stock(
  p_material_id UUID,
  p_district TEXT,
  p_center_id UUID,
  p_quantity_change INTEGER,
  p_transaction_type TEXT,
  p_note TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_current_stock public.material_stock%ROWTYPE;
  v_new_qty INTEGER;
  v_mat RECORD;
  v_stock_id UUID;
  v_tx_id UUID;
BEGIN
  v_caller_id := (SELECT auth.uid());

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Unauthorized: Only an active State Administrator may add or adjust inventory stock.';
  END IF;

  SELECT * INTO v_mat FROM public.materials WHERE id = p_material_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Material not found.';
  END IF;

  IF p_transaction_type NOT IN ('stock_added', 'adjusted') THEN
    RAISE EXCEPTION 'Invalid transaction type for stock adjustment: %', p_transaction_type;
  END IF;

  SELECT * INTO v_current_stock
  FROM public.material_stock
  WHERE material_id = p_material_id
    AND district = p_district
    AND (
      (center_id IS NULL AND p_center_id IS NULL) OR
      (center_id = p_center_id)
    )
  FOR UPDATE;

  IF FOUND THEN
    v_new_qty := v_current_stock.quantity_available + p_quantity_change;
    IF v_new_qty < 0 THEN
      RAISE EXCEPTION 'Insufficient stock: Current stock is %, cannot adjust by % (would result in %)',
        v_current_stock.quantity_available, p_quantity_change, v_new_qty;
    END IF;

    UPDATE public.material_stock
    SET quantity_available = v_new_qty,
        last_updated_by = v_caller_id,
        updated_at = timezone('utc'::text, now())
    WHERE id = v_current_stock.id
    RETURNING id INTO v_stock_id;
  ELSE
    IF p_quantity_change < 0 THEN
      RAISE EXCEPTION 'Cannot adjust new stock location with a negative quantity (%): record does not exist yet.', p_quantity_change;
    END IF;

    v_new_qty := p_quantity_change;

    INSERT INTO public.material_stock (
      material_id, district, center_id, quantity_available, last_updated_by
    ) VALUES (
      p_material_id, p_district, p_center_id, v_new_qty, v_caller_id
    )
    RETURNING id INTO v_stock_id;
  END IF;

  INSERT INTO public.material_transactions (
    material_id, from_district, from_center_id, to_district, to_center_id,
    quantity, transaction_type, linked_request_id, note, recorded_by
  ) VALUES (
    p_material_id, NULL, NULL, p_district, p_center_id,
    abs(p_quantity_change), p_transaction_type, NULL, p_note, v_caller_id
  )
  RETURNING id INTO v_tx_id;

  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, NULL, 'material_stock_adjusted',
    jsonb_build_object('material_id', p_material_id, 'district', p_district, 'center_id', p_center_id, 'old_quantity', COALESCE(v_current_stock.quantity_available, 0)),
    jsonb_build_object('material_id', p_material_id, 'district', p_district, 'center_id', p_center_id, 'new_quantity', v_new_qty, 'delta', p_quantity_change, 'transaction_id', v_tx_id),
    COALESCE(p_note, format('Adjusted stock of %s in %s by %s to %s', v_mat.name, p_district, p_quantity_change, v_new_qty))
  );

  RETURN jsonb_build_object(
    'success', true,
    'stock_id', v_stock_id,
    'new_quantity', v_new_qty,
    'message', format('Stock of %s updated successfully. New quantity available: %s', v_mat.name, v_new_qty)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_approve_material_request(
  p_request_id UUID,
  p_admin_note TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_req public.material_requests%ROWTYPE;
BEGIN
  v_caller_id := (SELECT auth.uid());

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Unauthorized: Only an active State Administrator may approve material requests.';
  END IF;

  SELECT * INTO v_req FROM public.material_requests WHERE id = p_request_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Material request not found.';
  END IF;

  IF v_req.request_status != 'submitted' THEN
    RAISE EXCEPTION 'Only submitted requests can be approved. Current status: %', v_req.request_status;
  END IF;

  UPDATE public.material_requests
  SET request_status = 'approved',
      admin_note = COALESCE(p_admin_note, admin_note),
      updated_at = timezone('utc'::text, now())
  WHERE id = p_request_id;

  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, v_req.requester_id, 'material_request_approved',
    jsonb_build_object('request_id', p_request_id, 'old_status', v_req.request_status),
    jsonb_build_object('request_id', p_request_id, 'status', 'approved', 'admin_note', p_admin_note),
    format('Approved material request for %s units in %s', v_req.requested_quantity, v_req.district)
  );

  RETURN jsonb_build_object('success', true, 'message', 'Material request approved successfully.');
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_reject_material_request(
  p_request_id UUID,
  p_admin_note TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_req public.material_requests%ROWTYPE;
BEGIN
  v_caller_id := (SELECT auth.uid());

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Unauthorized: Only an active State Administrator may reject material requests.';
  END IF;

  IF p_admin_note IS NULL OR trim(p_admin_note) = '' THEN
    RAISE EXCEPTION 'Rejection note is mandatory when rejecting a material request.';
  END IF;

  SELECT * INTO v_req FROM public.material_requests WHERE id = p_request_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Material request not found.';
  END IF;

  IF v_req.request_status NOT IN ('submitted', 'approved') THEN
    RAISE EXCEPTION 'Cannot reject request in status: %', v_req.request_status;
  END IF;

  UPDATE public.material_requests
  SET request_status = 'rejected',
      admin_note = p_admin_note,
      updated_at = timezone('utc'::text, now())
  WHERE id = p_request_id;

  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, v_req.requester_id, 'material_request_rejected',
    jsonb_build_object('request_id', p_request_id, 'old_status', v_req.request_status),
    jsonb_build_object('request_id', p_request_id, 'status', 'rejected', 'admin_note', p_admin_note),
    format('Rejected material request: %s', p_admin_note)
  );

  RETURN jsonb_build_object('success', true, 'message', 'Material request rejected.');
END;
$$;

CREATE OR REPLACE FUNCTION public.user_cancel_material_request(
  p_request_id UUID,
  p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_req public.material_requests%ROWTYPE;
BEGIN
  v_caller_id := (SELECT auth.uid());

  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized.';
  END IF;

  SELECT * INTO v_req FROM public.material_requests WHERE id = p_request_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Material request not found.';
  END IF;

  IF NOT (public.is_state_admin() OR v_req.requester_id = v_caller_id) THEN
    RAISE EXCEPTION 'Unauthorized: You can only cancel your own material requests.';
  END IF;

  IF v_req.request_status NOT IN ('draft', 'submitted') THEN
    RAISE EXCEPTION 'Cannot cancel request once approved or in fulfillment.';
  END IF;

  UPDATE public.material_requests
  SET request_status = 'cancelled',
      admin_note = COALESCE(admin_note || E'\n', '') || format('Cancelled: %s', COALESCE(p_reason, 'Cancelled by requester')),
      updated_at = timezone('utc'::text, now())
  WHERE id = p_request_id;

  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, v_req.requester_id, 'material_request_cancelled',
    jsonb_build_object('request_id', p_request_id, 'old_status', v_req.request_status),
    jsonb_build_object('request_id', p_request_id, 'status', 'cancelled'),
    COALESCE(p_reason, 'Material request cancelled by coordinator')
  );

  RETURN jsonb_build_object('success', true, 'message', 'Material request cancelled.');
END;
$$;

CREATE OR REPLACE FUNCTION public.dispatch_material_stock(
  p_material_id UUID,
  p_from_district TEXT,
  p_from_center_id UUID,
  p_to_district TEXT,
  p_to_center_id UUID,
  p_quantity INTEGER,
  p_linked_request_id UUID DEFAULT NULL,
  p_note TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_caller_role TEXT;
  v_caller_dist TEXT;
  v_source_stock public.material_stock%ROWTYPE;
  v_req public.material_requests%ROWTYPE;
  v_tx_id UUID;
  v_total_dispatched INTEGER;
BEGIN
  v_caller_id := (SELECT auth.uid());
  v_caller_role := public.current_user_role();
  v_caller_dist := public.current_user_district();

  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized.';
  END IF;

  IF NOT (
    public.is_state_admin() OR
    (v_caller_role = 'district_coordinator' AND p_from_district = v_caller_dist)
  ) THEN
    RAISE EXCEPTION 'Unauthorized: You do not have permission to dispatch materials from %.', p_from_district;
  END IF;

  IF p_quantity <= 0 THEN
    RAISE EXCEPTION 'Dispatch quantity must be greater than zero.';
  END IF;

  IF p_linked_request_id IS NOT NULL THEN
    SELECT * INTO v_req FROM public.material_requests WHERE id = p_linked_request_id;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Linked material request not found.';
    END IF;
    IF v_req.request_status NOT IN ('approved', 'partially_fulfilled') THEN
      RAISE EXCEPTION 'Cannot dispatch against request with status: % (must be approved)', v_req.request_status;
    END IF;
  END IF;

  SELECT * INTO v_source_stock
  FROM public.material_stock
  WHERE material_id = p_material_id
    AND district = p_from_district
    AND (
      (center_id IS NULL AND p_from_center_id IS NULL) OR
      (center_id = p_from_center_id)
    )
  FOR UPDATE;

  IF NOT FOUND OR v_source_stock.quantity_available < p_quantity THEN
    RAISE EXCEPTION 'Insufficient stock: Available quantity at % is %, requested to dispatch %.',
      p_from_district, COALESCE(v_source_stock.quantity_available, 0), p_quantity;
  END IF;

  UPDATE public.material_stock
  SET quantity_available = quantity_available - p_quantity,
      last_updated_by = v_caller_id,
      updated_at = timezone('utc'::text, now())
  WHERE id = v_source_stock.id;

  INSERT INTO public.material_transactions (
    material_id, from_district, from_center_id, to_district, to_center_id,
    quantity, transaction_type, linked_request_id, note, recorded_by
  ) VALUES (
    p_material_id, p_from_district, p_from_center_id, p_to_district, p_to_center_id,
    p_quantity, 'dispatched', p_linked_request_id, p_note, v_caller_id
  )
  RETURNING id INTO v_tx_id;

  IF p_linked_request_id IS NOT NULL THEN
    SELECT COALESCE(SUM(quantity), 0) INTO v_total_dispatched
    FROM public.material_transactions
    WHERE linked_request_id = p_linked_request_id AND transaction_type = 'dispatched';

    IF v_total_dispatched >= v_req.requested_quantity THEN
      UPDATE public.material_requests
      SET request_status = 'fulfilled', updated_at = timezone('utc'::text, now())
      WHERE id = p_linked_request_id;
    ELSE
      UPDATE public.material_requests
      SET request_status = 'partially_fulfilled', updated_at = timezone('utc'::text, now())
      WHERE id = p_linked_request_id;
    END IF;
  END IF;

  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, v_req.requester_id, 'material_dispatched',
    jsonb_build_object('source_stock_before', v_source_stock.quantity_available),
    jsonb_build_object('transaction_id', v_tx_id, 'quantity', p_quantity, 'from_district', p_from_district, 'to_district', p_to_district),
    format('Dispatched %s units from %s to %s', p_quantity, p_from_district, p_to_district)
  );

  RETURN jsonb_build_object(
    'success', true,
    'transaction_id', v_tx_id,
    'remaining_source_stock', v_source_stock.quantity_available - p_quantity,
    'message', format('Successfully dispatched %s units to %s.', p_quantity, p_to_district)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.confirm_material_receipt(
  p_dispatch_transaction_id UUID,
  p_note TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_caller_role TEXT;
  v_caller_dist TEXT;
  v_caller_center UUID;
  v_dispatch public.material_transactions%ROWTYPE;
  v_rx_tx_id UUID;
  v_stock_id UUID;
  v_new_stock_qty INTEGER;
BEGIN
  v_caller_id := (SELECT auth.uid());
  v_caller_role := public.current_user_role();
  v_caller_dist := public.current_user_district();
  v_caller_center := public.current_user_center_id();

  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized.';
  END IF;

  SELECT * INTO v_dispatch
  FROM public.material_transactions
  WHERE id = p_dispatch_transaction_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Dispatch transaction not found.';
  END IF;

  IF v_dispatch.transaction_type != 'dispatched' THEN
    RAISE EXCEPTION 'Transaction is not a dispatch (type: %).', v_dispatch.transaction_type;
  END IF;

  IF NOT (
    public.is_state_admin() OR
    (v_dispatch.to_center_id IS NOT NULL AND v_caller_center = v_dispatch.to_center_id) OR
    (v_caller_role = 'district_coordinator' AND v_dispatch.to_district = v_caller_dist)
  ) THEN
    RAISE EXCEPTION 'Unauthorized: You are not authorized to confirm receipt for % / %.',
      v_dispatch.to_district, COALESCE(v_dispatch.to_center_id::text, 'District Warehouse');
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.material_transactions
    WHERE transaction_type = 'received'
      AND note LIKE format('%%Confirmed receipt of dispatch %s%%', p_dispatch_transaction_id)
  ) THEN
    RAISE EXCEPTION 'Receipt for this dispatch transaction has already been confirmed.';
  END IF;

  INSERT INTO public.material_stock (
    material_id, district, center_id, quantity_available, last_updated_by
  ) VALUES (
    v_dispatch.material_id, v_dispatch.to_district, v_dispatch.to_center_id, v_dispatch.quantity, v_caller_id
  )
  ON CONFLICT (material_id, district, COALESCE(center_id, '00000000-0000-0000-0000-000000000000'::uuid))
  DO UPDATE SET
    quantity_available = material_stock.quantity_available + EXCLUDED.quantity_available,
    last_updated_by = EXCLUDED.last_updated_by,
    updated_at = timezone('utc'::text, now())
  RETURNING id, quantity_available INTO v_stock_id, v_new_stock_qty;

  INSERT INTO public.material_transactions (
    material_id, from_district, from_center_id, to_district, to_center_id,
    quantity, transaction_type, linked_request_id, note, recorded_by
  ) VALUES (
    v_dispatch.material_id, v_dispatch.from_district, v_dispatch.from_center_id,
    v_dispatch.to_district, v_dispatch.to_center_id, v_dispatch.quantity,
    'received', v_dispatch.linked_request_id,
    format('Confirmed receipt of dispatch %s. %s', p_dispatch_transaction_id, COALESCE(p_note, '')),
    v_caller_id
  )
  RETURNING id INTO v_rx_tx_id;

  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, NULL, 'material_receipt_confirmed',
    jsonb_build_object('dispatch_transaction_id', p_dispatch_transaction_id),
    jsonb_build_object('receipt_transaction_id', v_rx_tx_id, 'new_quantity', v_new_stock_qty),
    format('Confirmed receipt of %s units in %s', v_dispatch.quantity, v_dispatch.to_district)
  );

  RETURN jsonb_build_object(
    'success', true,
    'transaction_id', v_rx_tx_id,
    'new_stock_quantity', v_new_stock_qty,
    'message', format('Receipt confirmed. New stock available at destination: %s units.', v_new_stock_qty)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_add_or_adjust_stock(UUID, TEXT, UUID, INTEGER, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_add_or_adjust_stock(UUID, TEXT, UUID, INTEGER, TEXT, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.admin_approve_material_request(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_approve_material_request(UUID, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.admin_reject_material_request(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_reject_material_request(UUID, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.user_cancel_material_request(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.user_cancel_material_request(UUID, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.dispatch_material_stock(UUID, TEXT, UUID, TEXT, UUID, INTEGER, UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dispatch_material_stock(UUID, TEXT, UUID, TEXT, UUID, INTEGER, UUID, TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.confirm_material_receipt(UUID, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_material_receipt(UUID, TEXT) TO authenticated;


-- ==============================================================================
-- 17. PRE-PILOT PART A: MEMBER ID, EXTENDED PROFILE FIELDS, & IMMUTABILITY
-- ==============================================================================

-- 17.1 Schema Extensions on public.profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS member_id TEXT,
  ADD COLUMN IF NOT EXISTS address TEXT,
  ADD COLUMN IF NOT EXISTS preferred_language TEXT NOT NULL DEFAULT 'odia',
  ADD COLUMN IF NOT EXISTS bio TEXT,
  ADD COLUMN IF NOT EXISTS photo_path TEXT;

ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS profiles_preferred_language_check;
ALTER TABLE public.profiles ADD CONSTRAINT profiles_preferred_language_check
  CHECK (preferred_language IN ('odia', 'hindi', 'english'));

CREATE UNIQUE INDEX IF NOT EXISTS idx_profiles_member_id
  ON public.profiles(member_id) WHERE member_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_profiles_lang ON public.profiles(preferred_language);

-- 17.2 Member ID Sequence
CREATE SEQUENCE IF NOT EXISTS public.member_id_seq START WITH 1 INCREMENT BY 1;

-- 17.3 Automatic Member ID Assignment Trigger & Immutability Enforcement
CREATE OR REPLACE FUNCTION public.handle_member_id_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  -- INSERT OPERATION
  IF TG_OP = 'INSERT' THEN
    IF NEW.is_active = true THEN
      NEW.member_id := 'PSSM-OD-' || lpad(nextval('public.member_id_seq')::text, 6, '0');
    ELSE
      NEW.member_id := NULL;
    END IF;
    RETURN NEW;
  END IF;

  -- UPDATE OPERATION
  IF OLD.member_id IS NOT NULL AND NEW.member_id IS DISTINCT FROM OLD.member_id THEN
    RAISE EXCEPTION 'Access denied: Member ID % is immutable and cannot be modified or cleared.', OLD.member_id;
  END IF;

  IF (OLD.member_id IS NULL OR OLD.member_id = '') AND NEW.is_active = true THEN
    NEW.member_id := 'PSSM-OD-' || lpad(nextval('public.member_id_seq')::text, 6, '0');
  END IF;

  IF NEW.is_active = false AND (OLD.member_id IS NULL OR OLD.member_id = '') THEN
    NEW.member_id := NULL;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_assign_member_id ON public.profiles;
CREATE TRIGGER trigger_assign_member_id
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_member_id_assignment();

-- 17.4 Strengthen Profile Updates Guard
CREATE OR REPLACE FUNCTION public.guard_profile_updates()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  IF OLD.member_id IS NOT NULL AND NEW.member_id IS DISTINCT FROM OLD.member_id THEN
    RAISE EXCEPTION 'Access denied: Member ID is immutable and cannot be modified.';
  END IF;

  IF NOT public.is_state_admin() THEN
    IF NEW.role IS DISTINCT FROM OLD.role THEN
      RAISE EXCEPTION 'Access denied: You cannot change your own user role.';
    END IF;

    IF NEW.assigned_district IS DISTINCT FROM OLD.assigned_district THEN
      RAISE EXCEPTION 'Access denied: You cannot change your assigned district.';
    END IF;

    IF NEW.assigned_center_id IS DISTINCT FROM OLD.assigned_center_id THEN
      RAISE EXCEPTION 'Access denied: You cannot change your assigned center.';
    END IF;

    IF NEW.is_active IS DISTINCT FROM OLD.is_active THEN
      RAISE EXCEPTION 'Access denied: You cannot change your account active status.';
    END IF;

    IF NEW.member_id IS DISTINCT FROM OLD.member_id THEN
      RAISE EXCEPTION 'Access denied: Member ID can only be generated by the system.';
    END IF;

    IF OLD.is_active = false THEN
      RAISE EXCEPTION 'Access denied: Inactive accounts cannot update profile details.';
    END IF;

    -- Strict photo_path integrity:
    -- Non-admin cannot point photo_path to another user's folder or violate format
    IF NEW.photo_path IS DISTINCT FROM OLD.photo_path THEN
      IF NEW.photo_path IS NOT NULL AND NEW.photo_path <> '' THEN
        IF NOT (NEW.photo_path ~* ('^' || OLD.id::text || '/avatar\.(jpe?g|png|webp)$')) THEN
          RAISE EXCEPTION 'Access denied: photo_path must match your own avatar path format ({user_id}/avatar.{ext}).';
        END IF;
      END IF;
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

-- 17.5 Secure Self-Update RPC: `update_my_profile`
CREATE OR REPLACE FUNCTION public.update_my_profile(
  p_full_name TEXT,
  p_phone TEXT DEFAULT NULL,
  p_address TEXT DEFAULT NULL,
  p_preferred_language TEXT DEFAULT 'odia',
  p_bio TEXT DEFAULT NULL,
  p_photo_path TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_clean_name TEXT;
  v_clean_lang TEXT;
  v_clean_photo TEXT;
BEGIN
  v_caller_id := (SELECT auth.uid());

  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Only an active, approved coordinator can update their profile.';
  END IF;

  v_clean_name := trim(COALESCE(p_full_name, ''));
  IF length(v_clean_name) < 2 THEN
    RAISE EXCEPTION 'Full name must be at least 2 characters.';
  END IF;

  v_clean_lang := lower(trim(COALESCE(p_preferred_language, 'odia')));
  IF v_clean_lang NOT IN ('odia', 'hindi', 'english') THEN
    v_clean_lang := 'odia';
  END IF;

  IF p_photo_path IS NOT NULL THEN
    v_clean_photo := trim(p_photo_path);
    IF v_clean_photo <> '' THEN
      IF NOT (v_clean_photo ~* ('^' || v_caller_id::text || '/avatar\.(jpe?g|png|webp)$')) THEN
        RAISE EXCEPTION 'Invalid photo path format: must be %/avatar.{jpg,jpeg,png,webp}', v_caller_id::text;
      END IF;
    ELSE
      v_clean_photo := NULL;
    END IF;
  END IF;

  UPDATE public.profiles
  SET full_name = v_clean_name,
      phone = NULLIF(trim(p_phone), ''),
      address = NULLIF(trim(p_address), ''),
      preferred_language = v_clean_lang,
      bio = NULLIF(trim(p_bio), ''),
      photo_path = CASE WHEN p_photo_path IS NOT NULL THEN v_clean_photo ELSE photo_path END,
      updated_at = timezone('utc'::text, now())
  WHERE id = v_caller_id;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'Profile updated successfully.'
  );
END;
$$;

-- Explicitly drop obsolete overloads
DROP FUNCTION IF EXISTS public.update_my_profile(TEXT, TEXT, TEXT, TEXT, TEXT);
DROP FUNCTION IF EXISTS public.update_my_profile(TEXT, TEXT);

REVOKE ALL ON FUNCTION public.update_my_profile(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_my_profile(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO authenticated;

-- ==============================================================================
-- 18. PRE-PILOT PART B: SECURE PROFILE PHOTOS & STORAGE RLS POLICIES
-- ==============================================================================

-- 18.1 Private Storage Bucket: 'profile-photos'
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'profile-photos',
  'profile-photos',
  false,
  5242880, -- 5 MB in bytes
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = 5242880,
  allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp'];

-- 18.2 Storage Policies on storage.objects for 'profile-photos'
DROP POLICY IF EXISTS "storage_upload_profile_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_read_profile_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_update_profile_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_delete_profile_photos" ON storage.objects;

-- INSERT: User can upload only to their own path: {auth.uid()}/avatar.{ext}
CREATE POLICY "storage_upload_profile_photos" ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'profile-photos'
    AND public.current_user_is_active() = true
    AND name ~* ('^' || (auth.uid())::text || '/avatar\.(jpe?g|png|webp)$')
  );

-- UPDATE: User can replace only their own photo
CREATE POLICY "storage_update_profile_photos" ON storage.objects
  FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'profile-photos'
    AND public.current_user_is_active() = true
    AND name ~* ('^' || (auth.uid())::text || '/avatar\.(jpe?g|png|webp)$')
  )
  WITH CHECK (
    bucket_id = 'profile-photos'
    AND public.current_user_is_active() = true
    AND name ~* ('^' || (auth.uid())::text || '/avatar\.(jpe?g|png|webp)$')
  );

-- DELETE: User can delete only their own photo
CREATE POLICY "storage_delete_profile_photos" ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'profile-photos'
    AND public.current_user_is_active() = true
    AND name ~* ('^' || (auth.uid())::text || '/avatar\.(jpe?g|png|webp)$')
  );

-- SELECT: Read permission matrix
CREATE POLICY "storage_read_profile_photos" ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'profile-photos'
    AND public.current_user_is_active() = true
    AND (
      public.is_state_admin()
      OR (auth.uid())::text = split_part(name, '/', 1)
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

-- 18.3 Secure Profile Photo RPC: `update_my_profile_photo`
CREATE OR REPLACE FUNCTION public.update_my_profile_photo(p_photo_path TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_clean_path TEXT;
BEGIN
  v_caller_id := (SELECT auth.uid());
  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Only an active coordinator can update their profile photo.';
  END IF;

  v_clean_path := trim(COALESCE(p_photo_path, ''));
  IF v_clean_path <> '' THEN
    IF NOT (v_clean_path ~* ('^' || v_caller_id::text || '/avatar\.(jpe?g|png|webp)$')) THEN
      RAISE EXCEPTION 'Invalid photo path format: must be %/avatar.{jpg,jpeg,png,webp}', v_caller_id::text;
    END IF;

    UPDATE public.profiles
    SET photo_path = v_clean_path,
        updated_at = timezone('utc'::text, now())
    WHERE id = v_caller_id;
  ELSE
    UPDATE public.profiles
    SET photo_path = NULL,
        updated_at = timezone('utc'::text, now())
    WHERE id = v_caller_id;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'Profile photo updated successfully.',
    'photo_path', NULLIF(v_clean_path, '')
  );
END;
$$;

REVOKE ALL ON FUNCTION public.update_my_profile_photo(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_my_profile_photo(TEXT) TO authenticated;



-- ==============================================================================
-- 19. PRE-PILOT PART C: SECURE MULTI-PHOTO STORAGE & GALLERY (CENTERS & EVENTS)
-- ==============================================================================

-- 19.1 Private Storage Buckets: 'center-photos' and 'event-photos'
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
  (
    'center-photos',
    'center-photos',
    false,
    5242880, -- 5 MB
    ARRAY['image/jpeg', 'image/png', 'image/webp']
  ),
  (
    'event-photos',
    'event-photos',
    false,
    5242880, -- 5 MB
    ARRAY['image/jpeg', 'image/png', 'image/webp']
  )
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = 5242880,
  allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp'];

-- 19.2 Tables: center_photos and event_photos
CREATE TABLE IF NOT EXISTS public.center_photos (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  center_id UUID NOT NULL REFERENCES public.centers(id) ON DELETE CASCADE,
  storage_path TEXT NOT NULL,
  is_primary BOOLEAN NOT NULL DEFAULT false,
  sort_order INT NOT NULL DEFAULT 0,
  uploaded_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_center_photos_center_id ON public.center_photos(center_id);
CREATE INDEX IF NOT EXISTS idx_center_photos_primary ON public.center_photos(center_id, is_primary);

CREATE TABLE IF NOT EXISTS public.event_photos (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
  storage_path TEXT NOT NULL,
  is_primary BOOLEAN NOT NULL DEFAULT false,
  sort_order INT NOT NULL DEFAULT 0,
  uploaded_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_event_photos_event_id ON public.event_photos(event_id);
CREATE INDEX IF NOT EXISTS idx_event_photos_primary ON public.event_photos(event_id, is_primary);

-- 19.3 Photo Limit Integrity Triggers
CREATE OR REPLACE FUNCTION public.check_center_photo_limit()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  IF (SELECT count(*) FROM public.center_photos WHERE center_id = NEW.center_id AND id <> NEW.id) >= 6 THEN
    RAISE EXCEPTION 'Photo limit exceeded: A center can have at most 6 photos (1 primary + 5 additional).';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_check_center_photo_limit ON public.center_photos;
CREATE TRIGGER trg_check_center_photo_limit
  BEFORE INSERT ON public.center_photos
  FOR EACH ROW
  EXECUTE FUNCTION public.check_center_photo_limit();

CREATE OR REPLACE FUNCTION public.check_event_photo_limit()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  IF (SELECT count(*) FROM public.event_photos WHERE event_id = NEW.event_id AND id <> NEW.id) >= 9 THEN
    RAISE EXCEPTION 'Photo limit exceeded: An event can have at most 9 photos (1 banner + 8 additional).';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_check_event_photo_limit ON public.event_photos;
CREATE TRIGGER trg_check_event_photo_limit
  BEFORE INSERT ON public.event_photos
  FOR EACH ROW
  EXECUTE FUNCTION public.check_event_photo_limit();

-- 19.4 Role-Scoped Permission Helpers
CREATE OR REPLACE FUNCTION public.can_view_center(p_center_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_role TEXT;
  v_district TEXT;
  v_center_id UUID;
BEGIN
  IF NOT public.current_user_is_active() THEN
    RETURN false;
  END IF;

  IF public.is_state_admin() THEN
    RETURN true;
  END IF;

  v_role := public.current_user_role();
  v_district := public.current_user_district();
  v_center_id := public.current_user_center_id();

  IF v_role = 'district_coordinator' AND v_district IS NOT NULL THEN
    RETURN EXISTS (
      SELECT 1 FROM public.centers c
      WHERE c.id = p_center_id AND c.district = v_district
    );
  END IF;

  IF v_role = 'center_incharge' THEN
    RETURN EXISTS (
      SELECT 1 FROM public.centers c
      WHERE c.id = p_center_id AND (c.id = v_center_id OR c.incharge_id = (SELECT auth.uid()))
    );
  END IF;

  IF v_role = 'master_volunteer' THEN
    RETURN EXISTS (
      SELECT 1 FROM public.centers c
      WHERE c.id = p_center_id AND (
        (v_center_id IS NOT NULL AND c.id = v_center_id)
        OR (v_district IS NOT NULL AND c.district = v_district)
      )
    );
  END IF;

  RETURN false;
END;
$$;

CREATE OR REPLACE FUNCTION public.can_edit_center(p_center_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_role TEXT;
  v_district TEXT;
  v_center_id UUID;
BEGIN
  IF NOT public.current_user_is_active() THEN
    RETURN false;
  END IF;

  IF public.is_state_admin() THEN
    RETURN true;
  END IF;

  v_role := public.current_user_role();
  v_district := public.current_user_district();
  v_center_id := public.current_user_center_id();

  IF v_role = 'district_coordinator' AND v_district IS NOT NULL THEN
    RETURN EXISTS (
      SELECT 1 FROM public.centers c
      WHERE c.id = p_center_id AND c.district = v_district
    );
  END IF;

  IF v_role = 'center_incharge' THEN
    RETURN EXISTS (
      SELECT 1 FROM public.centers c
      WHERE c.id = p_center_id AND (c.id = v_center_id OR c.incharge_id = (SELECT auth.uid()))
    );
  END IF;

  RETURN false;
END;
$$;

CREATE OR REPLACE FUNCTION public.can_view_event(p_event_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_district TEXT;
BEGIN
  IF NOT public.current_user_is_active() THEN
    RETURN false;
  END IF;

  IF public.is_state_admin() THEN
    RETURN true;
  END IF;

  v_district := public.current_user_district();

  RETURN EXISTS (
    SELECT 1 FROM public.events e
    WHERE e.id = p_event_id AND (
      (v_district IS NOT NULL AND e.district = v_district)
      OR e.organizer_id = (SELECT auth.uid())
    )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.can_edit_event(p_event_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_role TEXT;
  v_district TEXT;
BEGIN
  IF NOT public.current_user_is_active() THEN
    RETURN false;
  END IF;

  IF public.is_state_admin() THEN
    RETURN true;
  END IF;

  v_role := public.current_user_role();
  v_district := public.current_user_district();

  IF v_role = 'district_coordinator' AND v_district IS NOT NULL THEN
    RETURN EXISTS (
      SELECT 1 FROM public.events e
      WHERE e.id = p_event_id AND e.district = v_district
    );
  END IF;

  RETURN EXISTS (
    SELECT 1 FROM public.events e
    WHERE e.id = p_event_id AND e.organizer_id = (SELECT auth.uid())
  );
END;
$$;

REVOKE ALL ON FUNCTION public.can_view_center(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_view_center(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.can_edit_center(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_edit_center(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.can_view_event(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_view_event(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.can_edit_event(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_edit_event(UUID) TO authenticated;

-- 19.5 Row Level Security on center_photos and event_photos
ALTER TABLE public.center_photos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_photos ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "center_photos_select_policy" ON public.center_photos;
CREATE POLICY "center_photos_select_policy" ON public.center_photos
  FOR SELECT
  TO authenticated
  USING (public.can_view_center(center_id));

DROP POLICY IF EXISTS "center_photos_insert_policy" ON public.center_photos;
DROP POLICY IF EXISTS "center_photos_update_policy" ON public.center_photos;
DROP POLICY IF EXISTS "center_photos_delete_policy" ON public.center_photos;

DROP POLICY IF EXISTS "event_photos_select_policy" ON public.event_photos;
CREATE POLICY "event_photos_select_policy" ON public.event_photos
  FOR SELECT
  TO authenticated
  USING (public.can_view_event(event_id));

DROP POLICY IF EXISTS "event_photos_insert_policy" ON public.event_photos;
DROP POLICY IF EXISTS "event_photos_update_policy" ON public.event_photos;
DROP POLICY IF EXISTS "event_photos_delete_policy" ON public.event_photos;

-- 19.6 Storage RLS Policies
DROP POLICY IF EXISTS "storage_upload_center_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_update_center_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_delete_center_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_read_center_photos" ON storage.objects;

CREATE POLICY "storage_upload_center_photos" ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'center-photos'
    AND public.current_user_is_active() = true
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_center((split_part(name, '/', 1))::uuid)
  );

CREATE POLICY "storage_update_center_photos" ON storage.objects
  FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'center-photos'
    AND public.current_user_is_active() = true
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_center((split_part(name, '/', 1))::uuid)
  )
  WITH CHECK (
    bucket_id = 'center-photos'
    AND public.current_user_is_active() = true
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_center((split_part(name, '/', 1))::uuid)
  );

CREATE POLICY "storage_delete_center_photos" ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'center-photos'
    AND public.current_user_is_active() = true
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_center((split_part(name, '/', 1))::uuid)
  );

CREATE POLICY "storage_read_center_photos" ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'center-photos'
    AND public.current_user_is_active() = true
    AND public.can_view_center((split_part(name, '/', 1))::uuid)
  );

DROP POLICY IF EXISTS "storage_upload_event_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_update_event_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_delete_event_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_read_event_photos" ON storage.objects;

CREATE POLICY "storage_upload_event_photos" ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'event-photos'
    AND public.current_user_is_active() = true
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_event((split_part(name, '/', 1))::uuid)
  );

CREATE POLICY "storage_update_event_photos" ON storage.objects
  FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'event-photos'
    AND public.current_user_is_active() = true
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_event((split_part(name, '/', 1))::uuid)
  )
  WITH CHECK (
    bucket_id = 'event-photos'
    AND public.current_user_is_active() = true
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_event((split_part(name, '/', 1))::uuid)
  );

CREATE POLICY "storage_delete_event_photos" ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'event-photos'
    AND public.current_user_is_active() = true
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_event((split_part(name, '/', 1))::uuid)
  );

CREATE POLICY "storage_read_event_photos" ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'event-photos'
    AND public.current_user_is_active() = true
    AND public.can_view_event((split_part(name, '/', 1))::uuid)
  );

-- 19.7 Secure RPC Functions: Centers
CREATE OR REPLACE FUNCTION public.add_center_photo(
  p_center_id UUID,
  p_storage_path TEXT,
  p_is_primary BOOLEAN DEFAULT false,
  p_sort_order INT DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_clean_path TEXT;
  v_photo_id UUID;
  v_existing_count INT;
BEGIN
  v_caller_id := (SELECT auth.uid());
  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Only an active coordinator can upload center photos.';
  END IF;

  IF NOT public.can_edit_center(p_center_id) THEN
    RAISE EXCEPTION 'Access denied: You do not have permission to add photos for this center.';
  END IF;

  v_clean_path := trim(COALESCE(p_storage_path, ''));
  IF NOT (v_clean_path ~* ('^' || p_center_id::text || '/[a-f0-9\-]+\.(jpe?g|png|webp)$')) THEN
    RAISE EXCEPTION 'Invalid storage path: must follow format %/{uuid}.{jpg,jpeg,png,webp}', p_center_id::text;
  END IF;

  SELECT count(*) INTO v_existing_count FROM public.center_photos WHERE center_id = p_center_id;
  IF v_existing_count >= 6 THEN
    RAISE EXCEPTION 'Photo limit exceeded: A center can have at most 6 photos (1 primary + 5 additional).';
  END IF;

  IF p_is_primary = true OR v_existing_count = 0 THEN
    UPDATE public.center_photos
    SET is_primary = false
    WHERE center_id = p_center_id;
  END IF;

  INSERT INTO public.center_photos (
    center_id,
    storage_path,
    is_primary,
    sort_order,
    uploaded_by
  ) VALUES (
    p_center_id,
    v_clean_path,
    (CASE WHEN v_existing_count = 0 THEN true ELSE COALESCE(p_is_primary, false) END),
    COALESCE(p_sort_order, v_existing_count),
    v_caller_id
  )
  RETURNING id INTO v_photo_id;

  IF p_is_primary = true OR v_existing_count = 0 THEN
    UPDATE public.centers
    SET photo_url = v_clean_path,
        updated_at = timezone('utc'::text, now())
    WHERE id = p_center_id;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'Center photo added successfully.',
    'photo_id', v_photo_id,
    'storage_path', v_clean_path,
    'is_primary', (CASE WHEN v_existing_count = 0 THEN true ELSE COALESCE(p_is_primary, false) END)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_center_photo(p_photo_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_center_id UUID;
  v_storage_path TEXT;
  v_was_primary BOOLEAN;
  v_next_photo_id UUID;
  v_next_storage_path TEXT;
BEGIN
  v_caller_id := (SELECT auth.uid());
  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Only an active coordinator can delete center photos.';
  END IF;

  SELECT center_id, storage_path, is_primary
  INTO v_center_id, v_storage_path, v_was_primary
  FROM public.center_photos
  WHERE id = p_photo_id;

  IF v_center_id IS NULL THEN
    RAISE EXCEPTION 'Photo not found.';
  END IF;

  IF NOT public.can_edit_center(v_center_id) THEN
    RAISE EXCEPTION 'Access denied: You do not have permission to delete photos for this center.';
  END IF;

  DELETE FROM public.center_photos WHERE id = p_photo_id;

  IF v_was_primary THEN
    SELECT id, storage_path INTO v_next_photo_id, v_next_storage_path
    FROM public.center_photos
    WHERE center_id = v_center_id
    ORDER BY sort_order ASC, created_at ASC
    LIMIT 1;

    IF v_next_photo_id IS NOT NULL THEN
      UPDATE public.center_photos
      SET is_primary = true
      WHERE id = v_next_photo_id;

      UPDATE public.centers
      SET photo_url = v_next_storage_path,
          updated_at = timezone('utc'::text, now())
      WHERE id = v_center_id;
    ELSE
      UPDATE public.centers
      SET photo_url = NULL,
          updated_at = timezone('utc'::text, now())
      WHERE id = v_center_id;
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'Center photo deleted successfully.',
    'deleted_photo_id', p_photo_id,
    'storage_path', v_storage_path
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.set_center_primary_photo(p_photo_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_center_id UUID;
  v_storage_path TEXT;
BEGIN
  IF NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Only an active coordinator can modify center photos.';
  END IF;

  SELECT center_id, storage_path
  INTO v_center_id, v_storage_path
  FROM public.center_photos
  WHERE id = p_photo_id;

  IF v_center_id IS NULL THEN
    RAISE EXCEPTION 'Photo not found.';
  END IF;

  IF NOT public.can_edit_center(v_center_id) THEN
    RAISE EXCEPTION 'Access denied: You do not have permission to edit this center.';
  END IF;

  UPDATE public.center_photos
  SET is_primary = false
  WHERE center_id = v_center_id;

  UPDATE public.center_photos
  SET is_primary = true
  WHERE id = p_photo_id;

  UPDATE public.centers
  SET photo_url = v_storage_path,
      updated_at = timezone('utc'::text, now())
  WHERE id = v_center_id;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'Primary center photo set successfully.',
    'photo_id', p_photo_id,
    'storage_path', v_storage_path
  );
END;
$$;

REVOKE ALL ON FUNCTION public.add_center_photo(UUID, TEXT, BOOLEAN, INT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.add_center_photo(UUID, TEXT, BOOLEAN, INT) TO authenticated;

REVOKE ALL ON FUNCTION public.delete_center_photo(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_center_photo(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.set_center_primary_photo(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_center_primary_photo(UUID) TO authenticated;

-- 19.8 Secure RPC Functions: Events
CREATE OR REPLACE FUNCTION public.add_event_photo(
  p_event_id UUID,
  p_storage_path TEXT,
  p_is_primary BOOLEAN DEFAULT false,
  p_sort_order INT DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_clean_path TEXT;
  v_photo_id UUID;
  v_existing_count INT;
BEGIN
  v_caller_id := (SELECT auth.uid());
  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Only an active coordinator can upload event photos.';
  END IF;

  IF NOT public.can_edit_event(p_event_id) THEN
    RAISE EXCEPTION 'Access denied: You do not have permission to add photos for this event.';
  END IF;

  v_clean_path := trim(COALESCE(p_storage_path, ''));
  IF NOT (v_clean_path ~* ('^' || p_event_id::text || '/[a-f0-9\-]+\.(jpe?g|png|webp)$')) THEN
    RAISE EXCEPTION 'Invalid storage path: must follow format %/{uuid}.{jpg,jpeg,png,webp}', p_event_id::text;
  END IF;

  SELECT count(*) INTO v_existing_count FROM public.event_photos WHERE event_id = p_event_id;
  IF v_existing_count >= 9 THEN
    RAISE EXCEPTION 'Photo limit exceeded: An event can have at most 9 photos (1 banner + 8 additional).';
  END IF;

  IF p_is_primary = true OR v_existing_count = 0 THEN
    UPDATE public.event_photos
    SET is_primary = false
    WHERE event_id = p_event_id;
  END IF;

  INSERT INTO public.event_photos (
    event_id,
    storage_path,
    is_primary,
    sort_order,
    uploaded_by
  ) VALUES (
    p_event_id,
    v_clean_path,
    (CASE WHEN v_existing_count = 0 THEN true ELSE COALESCE(p_is_primary, false) END),
    COALESCE(p_sort_order, v_existing_count),
    v_caller_id
  )
  RETURNING id INTO v_photo_id;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'Event photo added successfully.',
    'photo_id', v_photo_id,
    'storage_path', v_clean_path,
    'is_primary', (CASE WHEN v_existing_count = 0 THEN true ELSE COALESCE(p_is_primary, false) END)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.delete_event_photo(p_photo_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_event_id UUID;
  v_storage_path TEXT;
  v_was_primary BOOLEAN;
  v_next_photo_id UUID;
BEGIN
  v_caller_id := (SELECT auth.uid());
  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Only an active coordinator can delete event photos.';
  END IF;

  SELECT event_id, storage_path, is_primary
  INTO v_event_id, v_storage_path, v_was_primary
  FROM public.event_photos
  WHERE id = p_photo_id;

  IF v_event_id IS NULL THEN
    RAISE EXCEPTION 'Photo not found.';
  END IF;

  IF NOT public.can_edit_event(v_event_id) THEN
    RAISE EXCEPTION 'Access denied: You do not have permission to delete photos for this event.';
  END IF;

  DELETE FROM public.event_photos WHERE id = p_photo_id;

  IF v_was_primary THEN
    SELECT id INTO v_next_photo_id
    FROM public.event_photos
    WHERE event_id = v_event_id
    ORDER BY sort_order ASC, created_at ASC
    LIMIT 1;

    IF v_next_photo_id IS NOT NULL THEN
      UPDATE public.event_photos
      SET is_primary = true
      WHERE id = v_next_photo_id;
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'Event photo deleted successfully.',
    'deleted_photo_id', p_photo_id,
    'storage_path', v_storage_path
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.set_event_primary_photo(p_photo_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_event_id UUID;
  v_storage_path TEXT;
BEGIN
  IF NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Only an active coordinator can modify event photos.';
  END IF;

  SELECT event_id, storage_path
  INTO v_event_id, v_storage_path
  FROM public.event_photos
  WHERE id = p_photo_id;

  IF v_event_id IS NULL THEN
    RAISE EXCEPTION 'Photo not found.';
  END IF;

  IF NOT public.can_edit_event(v_event_id) THEN
    RAISE EXCEPTION 'Access denied: You do not have permission to edit this event.';
  END IF;

  UPDATE public.event_photos
  SET is_primary = false
  WHERE event_id = v_event_id;

  UPDATE public.event_photos
  SET is_primary = true
  WHERE id = p_photo_id;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'Primary banner photo set successfully.',
    'photo_id', p_photo_id,
    'storage_path', v_storage_path
  );
END;
$$;

REVOKE ALL ON FUNCTION public.add_event_photo(UUID, TEXT, BOOLEAN, INT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.add_event_photo(UUID, TEXT, BOOLEAN, INT) TO authenticated;

REVOKE ALL ON FUNCTION public.delete_event_photo(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_event_photo(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.set_event_primary_photo(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_event_primary_photo(UUID) TO authenticated;

-- ==============================================================================
-- 20. FOUR-ROLE AUTHENTICATION & DISTRICT LEAD APPROVAL SYSTEM
-- ==============================================================================

-- 20.1 PROFILES ENHANCEMENT: account_status
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'profiles' AND column_name = 'account_status'
  ) THEN
    ALTER TABLE public.profiles
      ADD COLUMN account_status TEXT NOT NULL DEFAULT 'ACTIVE'
      CHECK (account_status IN ('PENDING_APPROVAL', 'ACTIVE', 'REJECTED', 'SUSPENDED', 'REVOKED'));
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_profiles_account_status ON public.profiles(account_status);

-- 20.2 TABLE: DISTRICT_LEAD_APPLICATIONS
CREATE TABLE IF NOT EXISTS public.district_lead_applications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  email TEXT NOT NULL,
  phone TEXT,
  state TEXT NOT NULL DEFAULT 'Odisha',
  requested_district TEXT NOT NULL,
  assigned_district TEXT,
  organizational_experience TEXT,
  application_reason TEXT,
  additional_info TEXT,
  application_status TEXT NOT NULL DEFAULT 'PENDING_APPROVAL'
    CHECK (application_status IN ('PENDING_APPROVAL', 'APPROVED', 'REJECTED', 'SUSPENDED', 'REVOKED')),
  rejection_reason TEXT,
  reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_dl_apps_user ON public.district_lead_applications(user_id);
CREATE INDEX IF NOT EXISTS idx_dl_apps_status ON public.district_lead_applications(application_status);
CREATE INDEX IF NOT EXISTS idx_dl_apps_district ON public.district_lead_applications(requested_district);
CREATE INDEX IF NOT EXISTS idx_dl_apps_created ON public.district_lead_applications(created_at DESC);

DROP TRIGGER IF EXISTS trigger_district_lead_apps_updated_at ON public.district_lead_applications;
CREATE TRIGGER trigger_district_lead_apps_updated_at
  BEFORE UPDATE ON public.district_lead_applications
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- 20.3 RLS ON DISTRICT_LEAD_APPLICATIONS
ALTER TABLE public.district_lead_applications ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "district_lead_apps_select_policy" ON public.district_lead_applications;
CREATE POLICY "district_lead_apps_select_policy"
  ON public.district_lead_applications
  FOR SELECT
  TO authenticated
  USING (
    public.is_state_admin()
    OR user_id = auth.uid()
  );

DROP POLICY IF EXISTS "district_lead_apps_insert_policy" ON public.district_lead_applications;
CREATE POLICY "district_lead_apps_insert_policy"
  ON public.district_lead_applications
  FOR INSERT
  TO authenticated
  WITH CHECK (false);

DROP POLICY IF EXISTS "district_lead_apps_update_policy" ON public.district_lead_applications;
CREATE POLICY "district_lead_apps_update_policy"
  ON public.district_lead_applications
  FOR UPDATE
  TO authenticated
  USING (false);

DROP POLICY IF EXISTS "district_lead_apps_delete_policy" ON public.district_lead_applications;
CREATE POLICY "district_lead_apps_delete_policy"
  ON public.district_lead_applications
  FOR DELETE
  TO authenticated
  USING (false);

-- 20.4 SECURE RPCS FOR DISTRICT LEAD LIFECYCLE & REGISTRATIONS
CREATE OR REPLACE FUNCTION public.submit_district_lead_application(
  p_full_name TEXT,
  p_phone TEXT,
  p_requested_district TEXT,
  p_organizational_experience TEXT,
  p_application_reason TEXT,
  p_additional_info TEXT DEFAULT NULL,
  p_state TEXT DEFAULT 'Odisha'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_caller_email TEXT;
  v_app_id UUID;
  v_clean_name TEXT;
  v_clean_district TEXT;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required: You must be signed in to submit an application.';
  END IF;

  v_clean_name := trim(COALESCE(p_full_name, ''));
  v_clean_district := trim(COALESCE(p_requested_district, ''));

  IF v_clean_name = '' THEN
    RAISE EXCEPTION 'Validation error: Full name is required.';
  END IF;
  IF v_clean_district = '' THEN
    RAISE EXCEPTION 'Validation error: Requested district is required.';
  END IF;

  SELECT email INTO v_caller_email
  FROM auth.users
  WHERE id = v_caller_id;

  INSERT INTO public.district_lead_applications (
    user_id,
    full_name,
    email,
    phone,
    state,
    requested_district,
    organizational_experience,
    application_reason,
    additional_info,
    application_status
  ) VALUES (
    v_caller_id,
    v_clean_name,
    COALESCE(v_caller_email, ''),
    p_phone,
    COALESCE(p_state, 'Odisha'),
    v_clean_district,
    p_organizational_experience,
    p_application_reason,
    p_additional_info,
    'PENDING_APPROVAL'
  )
  RETURNING id INTO v_app_id;

  UPDATE public.profiles
  SET
    full_name = v_clean_name,
    phone = p_phone,
    role = 'district_coordinator',
    assigned_district = v_clean_district,
    account_status = 'PENDING_APPROVAL',
    is_active = false,
    updated_at = now()
  WHERE id = v_caller_id;

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    new_values,
    notes
  ) VALUES (
    v_caller_id,
    v_caller_id,
    'district_lead_applied',
    jsonb_build_object(
      'application_id', v_app_id,
      'requested_district', v_clean_district,
      'status', 'PENDING_APPROVAL'
    ),
    'District Lead application submitted for review'
  );

  RETURN jsonb_build_object(
    'success', true,
    'application_id', v_app_id,
    'status', 'PENDING_APPROVAL',
    'message', 'Your District Lead application has been submitted successfully.'
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_my_district_lead_application()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_app RECORD;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RETURN NULL;
  END IF;

  SELECT * INTO v_app
  FROM public.district_lead_applications
  WHERE user_id = v_caller_id
  ORDER BY created_at DESC
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  RETURN jsonb_build_object(
    'id', v_app.id,
    'user_id', v_app.user_id,
    'full_name', v_app.full_name,
    'email', v_app.email,
    'phone', v_app.phone,
    'state', v_app.state,
    'requested_district', v_app.requested_district,
    'assigned_district', v_app.assigned_district,
    'organizational_experience', v_app.organizational_experience,
    'application_reason', v_app.application_reason,
    'additional_info', v_app.additional_info,
    'application_status', v_app.application_status,
    'rejection_reason', v_app.rejection_reason,
    'reviewed_by', v_app.reviewed_by,
    'reviewed_at', v_app.reviewed_at,
    'created_at', v_app.created_at,
    'updated_at', v_app.updated_at
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.approve_district_lead_application(
  p_application_id UUID,
  p_assigned_district TEXT,
  p_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_admin_id UUID;
  v_app public.district_lead_applications%ROWTYPE;
  v_member_id TEXT;
BEGIN
  v_admin_id := auth.uid();
  IF NOT public.is_state_admin() THEN
    RAISE EXCEPTION 'Access denied: Only active State Admins can approve District Lead applications.';
  END IF;

  SELECT * INTO v_app
  FROM public.district_lead_applications
  WHERE id = p_application_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Application not found: No record matches ID %.', p_application_id;
  END IF;

  SELECT member_id INTO v_member_id FROM public.profiles WHERE id = v_app.user_id;
  IF v_member_id IS NULL THEN
    v_member_id := public.generate_member_id();
  END IF;

  UPDATE public.district_lead_applications
  SET
    application_status = 'APPROVED',
    assigned_district = COALESCE(nullif(trim(p_assigned_district), ''), v_app.requested_district),
    reviewed_by = v_admin_id,
    reviewed_at = now(),
    updated_at = now()
  WHERE id = p_application_id;

  UPDATE public.profiles
  SET
    role = 'district_coordinator',
    assigned_district = COALESCE(nullif(trim(p_assigned_district), ''), v_app.requested_district),
    account_status = 'ACTIVE',
    is_active = true,
    member_id = v_member_id,
    updated_at = now()
  WHERE id = v_app.user_id;

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    old_values,
    new_values,
    notes
  ) VALUES (
    v_admin_id,
    v_app.user_id,
    'district_lead_approved',
    jsonb_build_object('application_id', p_application_id, 'status', v_app.application_status),
    jsonb_build_object('assigned_district', p_assigned_district, 'status', 'APPROVED', 'member_id', v_member_id),
    COALESCE(p_notes, 'District Lead approved by State Admin')
  );

  RETURN jsonb_build_object(
    'success', true,
    'message', 'District Lead application approved successfully.',
    'assigned_district', p_assigned_district
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.reject_district_lead_application(
  p_application_id UUID,
  p_rejection_reason TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_admin_id UUID;
  v_app public.district_lead_applications%ROWTYPE;
BEGIN
  v_admin_id := auth.uid();
  IF NOT public.is_state_admin() THEN
    RAISE EXCEPTION 'Access denied: Only active State Admins can reject District Lead applications.';
  END IF;

  IF trim(COALESCE(p_rejection_reason, '')) = '' THEN
    RAISE EXCEPTION 'Validation error: A rejection reason must be specified.';
  END IF;

  SELECT * INTO v_app
  FROM public.district_lead_applications
  WHERE id = p_application_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Application not found: No record matches ID %.', p_application_id;
  END IF;

  UPDATE public.district_lead_applications
  SET
    application_status = 'REJECTED',
    rejection_reason = trim(p_rejection_reason),
    reviewed_by = v_admin_id,
    reviewed_at = now(),
    updated_at = now()
  WHERE id = p_application_id;

  UPDATE public.profiles
  SET
    account_status = 'REJECTED',
    is_active = false,
    updated_at = now()
  WHERE id = v_app.user_id;

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    old_values,
    new_values,
    notes
  ) VALUES (
    v_admin_id,
    v_app.user_id,
    'district_lead_rejected',
    jsonb_build_object('application_id', p_application_id, 'status', v_app.application_status),
    jsonb_build_object('status', 'REJECTED', 'reason', trim(p_rejection_reason)),
    'District Lead application rejected by State Admin'
  );

  RETURN jsonb_build_object(
    'success', true,
    'message', 'District Lead application rejected.'
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.suspend_district_lead(
  p_user_id UUID,
  p_reason TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_admin_id UUID;
BEGIN
  v_admin_id := auth.uid();
  IF NOT public.is_state_admin() THEN
    RAISE EXCEPTION 'Access denied: Only active State Admins can suspend District Leads.';
  END IF;

  IF p_user_id = v_admin_id THEN
    RAISE EXCEPTION 'Self-protection: You cannot suspend your own administrative account.';
  END IF;

  UPDATE public.profiles
  SET
    account_status = 'SUSPENDED',
    is_active = false,
    updated_at = now()
  WHERE id = p_user_id;

  UPDATE public.district_lead_applications
  SET
    application_status = 'SUSPENDED',
    updated_at = now()
  WHERE user_id = p_user_id AND application_status = 'APPROVED';

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    notes
  ) VALUES (
    v_admin_id,
    p_user_id,
    'district_lead_suspended',
    COALESCE(p_reason, 'District Lead suspended by State Admin')
  );

  RETURN jsonb_build_object('success', true, 'message', 'District Lead suspended successfully.');
END;
$$;

CREATE OR REPLACE FUNCTION public.reactivate_district_lead(
  p_user_id UUID,
  p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_admin_id UUID;
BEGIN
  v_admin_id := auth.uid();
  IF NOT public.is_state_admin() THEN
    RAISE EXCEPTION 'Access denied: Only active State Admins can reactivate District Leads.';
  END IF;

  UPDATE public.profiles
  SET
    account_status = 'ACTIVE',
    is_active = true,
    updated_at = now()
  WHERE id = p_user_id;

  UPDATE public.district_lead_applications
  SET
    application_status = 'APPROVED',
    updated_at = now()
  WHERE user_id = p_user_id AND application_status = 'SUSPENDED';

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    notes
  ) VALUES (
    v_admin_id,
    p_user_id,
    'district_lead_reactivated',
    COALESCE(p_reason, 'District Lead reactivated by State Admin')
  );

  RETURN jsonb_build_object('success', true, 'message', 'District Lead reactivated successfully.');
END;
$$;

CREATE OR REPLACE FUNCTION public.reassign_district_lead(
  p_user_id UUID,
  p_new_district TEXT,
  p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_admin_id UUID;
  v_old_district TEXT;
BEGIN
  v_admin_id := auth.uid();
  IF NOT public.is_state_admin() THEN
    RAISE EXCEPTION 'Access denied: Only active State Admins can reassign districts.';
  END IF;

  IF trim(COALESCE(p_new_district, '')) = '' THEN
    RAISE EXCEPTION 'Validation error: A valid new district is required.';
  END IF;

  SELECT assigned_district INTO v_old_district FROM public.profiles WHERE id = p_user_id;

  UPDATE public.profiles
  SET
    assigned_district = trim(p_new_district),
    updated_at = now()
  WHERE id = p_user_id;

  UPDATE public.district_lead_applications
  SET
    assigned_district = trim(p_new_district),
    updated_at = now()
  WHERE user_id = p_user_id AND application_status = 'APPROVED';

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    old_values,
    new_values,
    notes
  ) VALUES (
    v_admin_id,
    p_user_id,
    'district_lead_reassigned',
    jsonb_build_object('district', v_old_district),
    jsonb_build_object('district', trim(p_new_district)),
    COALESCE(p_reason, 'District reassigned by State Admin')
  );

  RETURN jsonb_build_object('success', true, 'message', 'District reassigned successfully.');
END;
$$;

CREATE OR REPLACE FUNCTION public.revoke_district_lead(
  p_user_id UUID,
  p_reason TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_admin_id UUID;
BEGIN
  v_admin_id := auth.uid();
  IF NOT public.is_state_admin() THEN
    RAISE EXCEPTION 'Access denied: Only active State Admins can revoke District Lead privileges.';
  END IF;

  IF p_user_id = v_admin_id THEN
    RAISE EXCEPTION 'Self-protection: You cannot revoke your own administrative account.';
  END IF;

  UPDATE public.profiles
  SET
    role = 'master_volunteer',
    account_status = 'REVOKED',
    is_active = false,
    updated_at = now()
  WHERE id = p_user_id;

  UPDATE public.district_lead_applications
  SET
    application_status = 'REVOKED',
    updated_at = now()
  WHERE user_id = p_user_id;

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    notes
  ) VALUES (
    v_admin_id,
    p_user_id,
    'district_lead_revoked',
    COALESCE(p_reason, 'District Lead privileges revoked by State Admin')
  );

  RETURN jsonb_build_object('success', true, 'message', 'District Lead privileges revoked.');
END;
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
  v_caller_id UUID;
  v_clean_name TEXT;
  v_clean_district TEXT;
  v_member_id TEXT;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required: You must be signed in to complete registration.';
  END IF;

  v_clean_name := trim(COALESCE(p_full_name, ''));
  v_clean_district := trim(COALESCE(p_district, ''));

  IF v_clean_name = '' THEN
    RAISE EXCEPTION 'Validation error: Full name is required.';
  END IF;
  IF v_clean_district = '' THEN
    RAISE EXCEPTION 'Validation error: District is required.';
  END IF;

  SELECT member_id INTO v_member_id FROM public.profiles WHERE id = v_caller_id;
  IF v_member_id IS NULL THEN
    v_member_id := public.generate_member_id();
  END IF;

  UPDATE public.profiles
  SET
    full_name = v_clean_name,
    phone = p_phone,
    role = 'master_volunteer',
    assigned_district = v_clean_district,
    assigned_center_id = p_center_id,
    account_status = 'ACTIVE',
    is_active = true,
    member_id = v_member_id,
    updated_at = now()
  WHERE id = v_caller_id;

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    new_values,
    notes
  ) VALUES (
    v_caller_id,
    v_caller_id,
    'volunteer_registered',
    jsonb_build_object('district', v_clean_district, 'member_id', v_member_id),
    'Master / Volunteer self-registration completed'
  );

  RETURN jsonb_build_object(
    'success', true,
    'role', 'master_volunteer',
    'status', 'ACTIVE',
    'member_id', v_member_id,
    'message', 'Master / Volunteer registration successful.'
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.register_center_incharge(
  p_full_name TEXT,
  p_phone TEXT,
  p_district TEXT,
  p_center_name TEXT,
  p_center_address TEXT,
  p_additional_info TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_clean_name TEXT;
  v_clean_district TEXT;
  v_clean_center_name TEXT;
  v_center_id UUID;
  v_member_id TEXT;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required: You must be signed in to complete registration.';
  END IF;

  v_clean_name := trim(COALESCE(p_full_name, ''));
  v_clean_district := trim(COALESCE(p_district, ''));
  v_clean_center_name := trim(COALESCE(p_center_name, ''));

  IF v_clean_name = '' THEN
    RAISE EXCEPTION 'Validation error: Full name is required.';
  END IF;
  IF v_clean_district = '' THEN
    RAISE EXCEPTION 'Validation error: District is required.';
  END IF;
  IF v_clean_center_name = '' THEN
    RAISE EXCEPTION 'Validation error: Centre name is required.';
  END IF;

  INSERT INTO public.centers (
    name,
    district,
    address,
    incharge_id,
    status,
    notes
  ) VALUES (
    v_clean_center_name,
    v_clean_district,
    p_center_address,
    v_caller_id,
    'active',
    p_additional_info
  )
  RETURNING id INTO v_center_id;

  SELECT member_id INTO v_member_id FROM public.profiles WHERE id = v_caller_id;
  IF v_member_id IS NULL THEN
    v_member_id := public.generate_member_id();
  END IF;

  UPDATE public.profiles
  SET
    full_name = v_clean_name,
    phone = p_phone,
    role = 'center_incharge',
    assigned_district = v_clean_district,
    assigned_center_id = v_center_id,
    account_status = 'ACTIVE',
    is_active = true,
    member_id = v_member_id,
    updated_at = now()
  WHERE id = v_caller_id;

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    new_values,
    notes
  ) VALUES (
    v_caller_id,
    v_caller_id,
    'center_incharge_registered',
    jsonb_build_object('center_id', v_center_id, 'center_name', v_clean_center_name, 'member_id', v_member_id),
    'Centre In-charge self-registration completed with Kendra creation'
  );

  RETURN jsonb_build_object(
    'success', true,
    'center_id', v_center_id,
    'role', 'center_incharge',
    'status', 'ACTIVE',
    'member_id', v_member_id,
    'message', 'Centre In-charge registration successful.'
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.submit_district_lead_application TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_district_lead_application TO authenticated;
GRANT EXECUTE ON FUNCTION public.approve_district_lead_application TO authenticated;
GRANT EXECUTE ON FUNCTION public.reject_district_lead_application TO authenticated;
GRANT EXECUTE ON FUNCTION public.suspend_district_lead TO authenticated;
GRANT EXECUTE ON FUNCTION public.reactivate_district_lead TO authenticated;
GRANT EXECUTE ON FUNCTION public.reassign_district_lead TO authenticated;
GRANT EXECUTE ON FUNCTION public.revoke_district_lead TO authenticated;
GRANT EXECUTE ON FUNCTION public.register_master_volunteer TO authenticated;
GRANT EXECUTE ON FUNCTION public.register_center_incharge TO authenticated;

REVOKE EXECUTE ON FUNCTION public.submit_district_lead_application FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.get_my_district_lead_application FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.approve_district_lead_application FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.reject_district_lead_application FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.suspend_district_lead FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.reactivate_district_lead FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.reassign_district_lead FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.revoke_district_lead FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.register_master_volunteer FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.register_center_incharge FROM anon, PUBLIC;



-- ==============================================================================
-- 21. PHASE 2.1 — DISTRICT & MEDITATION CENTER MANAGEMENT MODULE
-- ==============================================================================

-- 21.1 Table: districts
CREATE TABLE IF NOT EXISTS public.districts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL UNIQUE,
  code TEXT NOT NULL UNIQUE,
  district_lead_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  contact_number TEXT,
  email TEXT,
  headquarters TEXT,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive')),
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_districts_name ON public.districts(name);
CREATE INDEX IF NOT EXISTS idx_districts_code ON public.districts(code);
CREATE INDEX IF NOT EXISTS idx_districts_lead ON public.districts(district_lead_id);
CREATE INDEX IF NOT EXISTS idx_districts_status ON public.districts(status);

DROP TRIGGER IF EXISTS trg_districts_updated_at ON public.districts;
CREATE TRIGGER trg_districts_updated_at
  BEFORE UPDATE ON public.districts
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- 21.2 Seed all 30 Odisha Districts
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

-- 21.3 Extend Table: centers
ALTER TABLE public.centers
  ADD COLUMN IF NOT EXISTS district_id UUID REFERENCES public.districts(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS code TEXT,
  ADD COLUMN IF NOT EXISTS pin_code TEXT,
  ADD COLUMN IF NOT EXISTS contact_person TEXT,
  ADD COLUMN IF NOT EXISTS contact_number TEXT,
  ADD COLUMN IF NOT EXISTS email TEXT,
  ADD COLUMN IF NOT EXISTS opening_time TEXT DEFAULT '05:30',
  ADD COLUMN IF NOT EXISTS closing_time TEXT DEFAULT '20:30',
  ADD COLUMN IF NOT EXISTS regular_meditation_days TEXT DEFAULT 'Daily (ପ୍ରତିଦିନ)',
  ADD COLUMN IF NOT EXISTS latitude DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS longitude DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS description TEXT;

UPDATE public.centers c
SET district_id = d.id
FROM public.districts d
WHERE c.district_id IS NULL
  AND (c.district = d.name OR c.district ILIKE d.name || '%');

DO $$
DECLARE
  rec RECORD;
  v_dcode TEXT;
  v_seq INT := 1;
BEGIN
  FOR rec IN SELECT id, district, name FROM public.centers WHERE code IS NULL OR code = '' LOOP
    SELECT code INTO v_dcode FROM public.districts WHERE name = rec.district LIMIT 1;
    IF v_dcode IS NULL THEN v_dcode := 'OD-GEN'; END IF;
    v_dcode := REPLACE(v_dcode, 'OD-', '');
    UPDATE public.centers
    SET code = v_dcode || '-' || LPAD(v_seq::text, 3, '0')
    WHERE id = rec.id;
    v_seq := v_seq + 1;
  END LOOP;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uq_centers_code') THEN
    ALTER TABLE public.centers ADD CONSTRAINT uq_centers_code UNIQUE (code);
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_centers_district_id ON public.centers(district_id);
CREATE INDEX IF NOT EXISTS idx_centers_code ON public.centers(code);

-- 21.4 Table: center_assignments
CREATE TABLE IF NOT EXISTS public.center_assignments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  center_id UUID NOT NULL REFERENCES public.centers(id) ON DELETE CASCADE,
  incharge_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  assigned_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  assigned_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  is_active BOOLEAN NOT NULL DEFAULT true,
  ended_at TIMESTAMPTZ,
  notes TEXT
);

CREATE INDEX IF NOT EXISTS idx_center_assignments_center ON public.center_assignments(center_id);
CREATE INDEX IF NOT EXISTS idx_center_assignments_incharge ON public.center_assignments(incharge_id);
CREATE INDEX IF NOT EXISTS idx_center_assignments_active ON public.center_assignments(center_id, is_active);

-- 21.5 RLS Policies
ALTER TABLE public.districts ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "districts_select_policy" ON public.districts;
CREATE POLICY "districts_select_policy" ON public.districts
  FOR SELECT
  USING (
    status = 'active'
    OR public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() = 'district_coordinator'
      AND (name = public.current_user_district() OR district_lead_id = auth.uid())
    )
  );

DROP POLICY IF EXISTS "districts_insert_policy" ON public.districts;
CREATE POLICY "districts_insert_policy" ON public.districts
  FOR INSERT
  TO authenticated
  WITH CHECK (public.is_state_admin() AND public.current_user_is_active());

DROP POLICY IF EXISTS "districts_update_policy" ON public.districts;
CREATE POLICY "districts_update_policy" ON public.districts
  FOR UPDATE
  TO authenticated
  USING (
    public.current_user_is_active()
    AND (
      public.is_state_admin()
      OR (
        public.current_user_role() = 'district_coordinator'
        AND (name = public.current_user_district() OR district_lead_id = auth.uid())
      )
    )
  )
  WITH CHECK (
    public.current_user_is_active()
    AND (
      public.is_state_admin()
      OR (
        public.current_user_role() = 'district_coordinator'
        AND (name = public.current_user_district() OR district_lead_id = auth.uid())
      )
    )
  );

DROP POLICY IF EXISTS "districts_delete_policy" ON public.districts;
CREATE POLICY "districts_delete_policy" ON public.districts
  FOR DELETE
  TO authenticated
  USING (public.is_state_admin() AND public.current_user_is_active());

ALTER TABLE public.center_assignments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "center_assignments_select_policy" ON public.center_assignments;
CREATE POLICY "center_assignments_select_policy" ON public.center_assignments
  FOR SELECT
  TO authenticated
  USING (
    public.current_user_is_active()
    AND (
      public.is_state_admin()
      OR incharge_id = auth.uid()
      OR public.can_view_center(center_id)
    )
  );

DROP POLICY IF EXISTS "center_assignments_deny_client_insert" ON public.center_assignments;
CREATE POLICY "center_assignments_deny_client_insert" ON public.center_assignments
  FOR INSERT TO authenticated WITH CHECK (false);

DROP POLICY IF EXISTS "center_assignments_deny_client_update" ON public.center_assignments;
CREATE POLICY "center_assignments_deny_client_update" ON public.center_assignments
  FOR UPDATE TO authenticated USING (false);

DROP POLICY IF EXISTS "center_assignments_deny_client_delete" ON public.center_assignments;
CREATE POLICY "center_assignments_deny_client_delete" ON public.center_assignments
  FOR DELETE TO authenticated USING (false);

-- 21.6 RPCs
CREATE OR REPLACE FUNCTION public.assign_center_incharge(
  p_center_id UUID,
  p_incharge_id UUID,
  p_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID := auth.uid();
  v_caller_role TEXT;
  v_caller_district TEXT;
  v_center_district TEXT;
  v_center_name TEXT;
  v_incharge_role TEXT;
  v_incharge_status TEXT;
  v_incharge_is_active BOOLEAN;
  v_incharge_name TEXT;
  v_existing_center_id UUID;
  v_assignment_id UUID;
BEGIN
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT role, assigned_district INTO v_caller_role, v_caller_district
  FROM public.profiles
  WHERE id = v_caller_id AND is_active = true;

  IF v_caller_role IS NULL THEN
    RAISE EXCEPTION 'Access denied: Caller account is inactive or not found.';
  END IF;

  SELECT name, district INTO v_center_name, v_center_district
  FROM public.centers
  WHERE id = p_center_id;

  IF v_center_name IS NULL THEN
    RAISE EXCEPTION 'Center not found.';
  END IF;

  IF v_caller_role = 'district_coordinator' THEN
    IF v_caller_district IS NULL OR LOWER(v_caller_district) <> LOWER(v_center_district) THEN
      RAISE EXCEPTION 'Access denied: District Leads can assign Center In-charges only within their assigned district (%).', v_caller_district;
    END IF;
  ELSIF v_caller_role <> 'state_admin' THEN
    RAISE EXCEPTION 'Access denied: Only State Admins and District Leads can assign Center In-charges.';
  END IF;

  IF v_caller_id = p_incharge_id AND v_caller_role <> 'state_admin' THEN
    RAISE EXCEPTION 'Self-assignment is not permitted.';
  END IF;

  SELECT role, account_status, is_active, full_name, assigned_center_id
  INTO v_incharge_role, v_incharge_status, v_incharge_is_active, v_incharge_name, v_existing_center_id
  FROM public.profiles
  WHERE id = p_incharge_id;

  IF v_incharge_name IS NULL THEN
    RAISE EXCEPTION 'Target user not found.';
  END IF;

  IF NOT v_incharge_is_active OR v_incharge_status <> 'ACTIVE' THEN
    RAISE EXCEPTION 'Target user is not an active approved member.';
  END IF;

  IF v_incharge_role <> 'center_incharge' THEN
    RAISE EXCEPTION 'Target user must have the CENTRE_IN_CHARGE role. Current role: %', v_incharge_role;
  END IF;

  IF v_existing_center_id IS NOT NULL AND v_existing_center_id <> p_center_id THEN
    RAISE EXCEPTION 'User % is already assigned to another center. Unassign them first.', v_incharge_name;
  END IF;

  UPDATE public.center_assignments
  SET is_active = false, ended_at = now()
  WHERE center_id = p_center_id AND is_active = true;

  UPDATE public.center_assignments
  SET is_active = false, ended_at = now()
  WHERE incharge_id = p_incharge_id AND is_active = true;

  INSERT INTO public.center_assignments (
    center_id, incharge_id, assigned_by, notes, is_active
  ) VALUES (
    p_center_id, p_incharge_id, v_caller_id, p_notes, true
  ) RETURNING id INTO v_assignment_id;

  UPDATE public.centers
  SET incharge_id = p_incharge_id, updated_at = now()
  WHERE id = p_center_id;

  UPDATE public.profiles
  SET assigned_center_id = p_center_id, updated_at = now()
  WHERE id = p_incharge_id;

  INSERT INTO public.admin_audit_log (
    actor_id, actor_name, target_user_id, action_type, notes
  ) VALUES (
    v_caller_id,
    (SELECT full_name FROM public.profiles WHERE id = v_caller_id),
    p_incharge_id,
    'ASSIGN_CENTER_INCHARGE',
    'Assigned as In-Charge of ' || v_center_name || ' (' || v_center_district || '). Notes: ' || COALESCE(p_notes, 'None')
  );

  RETURN jsonb_build_object(
    'success', true,
    'assignment_id', v_assignment_id,
    'center_id', p_center_id,
    'center_name', v_center_name,
    'incharge_id', p_incharge_id,
    'incharge_name', v_incharge_name
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.remove_center_incharge(
  p_center_id UUID,
  p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID := auth.uid();
  v_caller_role TEXT;
  v_caller_district TEXT;
  v_center_district TEXT;
  v_center_name TEXT;
  v_current_incharge_id UUID;
BEGIN
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT role, assigned_district INTO v_caller_role, v_caller_district
  FROM public.profiles
  WHERE id = v_caller_id AND is_active = true;

  SELECT name, district, incharge_id INTO v_center_name, v_center_district, v_current_incharge_id
  FROM public.centers
  WHERE id = p_center_id;

  IF v_center_name IS NULL THEN
    RAISE EXCEPTION 'Center not found.';
  END IF;

  IF v_caller_role = 'district_coordinator' THEN
    IF v_caller_district IS NULL OR LOWER(v_caller_district) <> LOWER(v_center_district) THEN
      RAISE EXCEPTION 'Access denied: District Leads can manage only their assigned district.';
    END IF;
  ELSIF v_caller_role <> 'state_admin' THEN
    RAISE EXCEPTION 'Access denied: Administrative privileges required.';
  END IF;

  IF v_current_incharge_id IS NOT NULL THEN
    UPDATE public.center_assignments
    SET is_active = false, ended_at = now()
    WHERE center_id = p_center_id AND incharge_id = v_current_incharge_id AND is_active = true;

    UPDATE public.profiles
    SET assigned_center_id = NULL, updated_at = now()
    WHERE id = v_current_incharge_id;

    UPDATE public.centers
    SET incharge_id = NULL, updated_at = now()
    WHERE id = p_center_id;

    INSERT INTO public.admin_audit_log (
      actor_id, actor_name, target_user_id, action_type, notes
    ) VALUES (
      v_caller_id,
      (SELECT full_name FROM public.profiles WHERE id = v_caller_id),
      v_current_incharge_id,
      'REMOVE_CENTER_INCHARGE',
      'Unassigned from ' || v_center_name || '. Reason: ' || COALESCE(p_reason, 'None')
    );
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'center_id', p_center_id,
    'center_name', v_center_name
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_district_stats(p_district_name TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_total_centers INT := 0;
  v_active_centers INT := 0;
  v_under_construction INT := 0;
  v_assigned_incharges INT := 0;
  v_total_members INT := 0;
BEGIN
  SELECT
    count(*),
    count(*) FILTER (WHERE status = 'active'),
    count(*) FILTER (WHERE status = 'under_construction'),
    count(*) FILTER (WHERE incharge_id IS NOT NULL)
  INTO v_total_centers, v_active_centers, v_under_construction, v_assigned_incharges
  FROM public.centers
  WHERE district = p_district_name OR district ILIKE p_district_name || '%';

  SELECT count(*)
  INTO v_total_members
  FROM public.profiles
  WHERE (assigned_district = p_district_name OR assigned_district ILIKE p_district_name || '%')
    AND is_active = true;

  RETURN jsonb_build_object(
    'district_name', p_district_name,
    'total_centers', v_total_centers,
    'active_centers', v_active_centers,
    'under_construction_centers', v_under_construction,
    'assigned_incharges', v_assigned_incharges,
    'total_members', v_total_members
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.get_state_center_stats()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_total_districts INT := 0;
  v_active_districts INT := 0;
  v_total_centers INT := 0;
  v_active_centers INT := 0;
  v_under_construction INT := 0;
  v_unassigned_centers INT := 0;
BEGIN
  SELECT
    count(*),
    count(*) FILTER (WHERE status = 'active')
  INTO v_total_districts, v_active_districts
  FROM public.districts;

  SELECT
    count(*),
    count(*) FILTER (WHERE status = 'active'),
    count(*) FILTER (WHERE status = 'under_construction'),
    count(*) FILTER (WHERE incharge_id IS NULL)
  INTO v_total_centers, v_active_centers, v_under_construction, v_unassigned_centers
  FROM public.centers;

  RETURN jsonb_build_object(
    'total_districts', v_total_districts,
    'active_districts', v_active_districts,
    'total_centers', v_total_centers,
    'active_centers', v_active_centers,
    'under_construction_centers', v_under_construction,
    'unassigned_centers', v_unassigned_centers
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.assign_center_incharge TO authenticated;
GRANT EXECUTE ON FUNCTION public.remove_center_incharge TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_district_stats TO authenticated, anon;
GRANT EXECUTE ON FUNCTION public.get_state_center_stats TO authenticated, anon;

REVOKE EXECUTE ON FUNCTION public.assign_center_incharge FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.remove_center_incharge FROM anon, PUBLIC;


-- ==============================================================================
-- 22. REGISTRATION, USER APPROVAL & ROLE MANAGEMENT
-- ==============================================================================

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS requested_role TEXT,
  ADD COLUMN IF NOT EXISTS approved_by UUID REFERENCES public.profiles(id),
  ADD COLUMN IF NOT EXISTS approved_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS rejected_by UUID REFERENCES public.profiles(id),
  ADD COLUMN IF NOT EXISTS rejected_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS rejection_reason TEXT;

CREATE TABLE IF NOT EXISTS public.role_change_audit (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  previous_role TEXT NOT NULL,
  new_role TEXT NOT NULL,
  previous_district TEXT,
  new_district TEXT,
  previous_center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  new_center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  changed_by UUID NOT NULL REFERENCES public.profiles(id),
  reason TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_role_change_user ON public.role_change_audit(user_id);
CREATE INDEX IF NOT EXISTS idx_role_change_changed_by ON public.role_change_audit(changed_by);
CREATE INDEX IF NOT EXISTS idx_role_change_created ON public.role_change_audit(created_at DESC);

ALTER TABLE public.role_change_audit ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "role_change_audit_select_admin" ON public.role_change_audit;
CREATE POLICY "role_change_audit_select_admin" ON public.role_change_audit
  FOR SELECT USING (public.is_state_admin() AND public.current_user_is_active());

CREATE OR REPLACE FUNCTION public.admin_change_user_role(
  p_target_user_id UUID,
  p_new_role TEXT,
  p_assigned_district TEXT DEFAULT NULL,
  p_assigned_center_id UUID DEFAULT NULL,
  p_reason TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_old_profile public.profiles%ROWTYPE;
  v_clean_role TEXT;
  v_clean_district TEXT;
  v_clean_reason TEXT;
  v_active_admin_count INT;
  v_existing_lead_id UUID;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Access denied: Only active State Administrators can change user roles.';
  END IF;

  IF p_target_user_id = v_caller_id THEN
    RAISE EXCEPTION 'Security error: Administrators cannot change their own role.';
  END IF;

  v_clean_reason := trim(COALESCE(p_reason, ''));
  IF v_clean_reason = '' THEN
    RAISE EXCEPTION 'Validation error: A reason for the role change is mandatory.';
  END IF;

  SELECT * INTO v_old_profile
  FROM public.profiles
  WHERE id = p_target_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user not found.';
  END IF;

  v_clean_role := lower(trim(p_new_role));
  IF v_clean_role IN ('district_lead', 'district coordinator', 'coordinator') THEN
    v_clean_role := 'district_coordinator';
  ELSIF v_clean_role IN ('centre_in_charge', 'center incharge', 'center_in_charge') THEN
    v_clean_role := 'center_incharge';
  ELSIF v_clean_role IN ('master_volunteer', 'volunteer', 'master / volunteer') THEN
    v_clean_role := 'master_volunteer';
  ELSIF v_clean_role IN ('state_admin', 'admin') THEN
    v_clean_role := 'state_admin';
  END IF;

  IF v_clean_role NOT IN ('state_admin', 'district_coordinator', 'center_incharge', 'master_volunteer') THEN
    RAISE EXCEPTION 'Invalid role: %', p_new_role;
  END IF;

  IF v_old_profile.role = 'state_admin' AND v_clean_role <> 'state_admin' THEN
    SELECT COUNT(*) INTO v_active_admin_count
    FROM public.profiles
    WHERE role = 'state_admin' AND is_active = true AND id <> p_target_user_id;

    IF v_active_admin_count = 0 THEN
      RAISE EXCEPTION 'Security error: Cannot demote the last remaining active State Administrator in Odisha.';
    END IF;
  END IF;

  v_clean_district := nullif(trim(COALESCE(p_assigned_district, '')), '');

  IF v_old_profile.role = 'center_incharge' AND v_clean_role <> 'center_incharge' THEN
    UPDATE public.center_assignments
    SET
      is_active = false,
      unassigned_at = now(),
      unassigned_by = v_caller_id,
      notes = COALESCE(notes || ' | ', '') || 'Unassigned: Role changed to ' || v_clean_role
    WHERE incharge_id = p_target_user_id AND is_active = true;

    UPDATE public.centers
    SET incharge_id = NULL
    WHERE incharge_id = p_target_user_id;
  END IF;

  IF v_old_profile.role = 'district_coordinator' AND v_clean_role <> 'district_coordinator' THEN
    UPDATE public.districts
    SET district_lead_id = NULL
    WHERE district_lead_id = p_target_user_id;
  END IF;

  IF v_clean_role = 'center_incharge' THEN
    IF p_assigned_center_id IS NULL THEN
      RAISE EXCEPTION 'Validation error: A Centre In-charge must be assigned to a specific Dhyana Kendra.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.centers WHERE id = p_assigned_center_id) THEN
      RAISE EXCEPTION 'Validation error: The specified Dhyana Kendra does not exist.';
    END IF;

    IF EXISTS (
      SELECT 1 FROM public.centers
      WHERE incharge_id = p_target_user_id AND id <> p_assigned_center_id
    ) THEN
      UPDATE public.center_assignments
      SET
        is_active = false,
        unassigned_at = now(),
        unassigned_by = v_caller_id,
        notes = 'Reassigned to another Kendra via Change Role'
      WHERE incharge_id = p_target_user_id AND is_active = true;

      UPDATE public.centers
      SET incharge_id = NULL
      WHERE incharge_id = p_target_user_id AND id <> p_assigned_center_id;
    END IF;

    UPDATE public.center_assignments
    SET is_active = false, unassigned_at = now(), unassigned_by = v_caller_id
    WHERE center_id = p_assigned_center_id AND is_active = true;

    INSERT INTO public.center_assignments (
      center_id, incharge_id, assigned_by, assigned_at, is_active, notes
    ) VALUES (
      p_assigned_center_id, p_target_user_id, v_caller_id, now(), true,
      'Assigned via State Admin Change Role: ' || v_clean_reason
    );

    UPDATE public.centers
    SET incharge_id = p_target_user_id
    WHERE id = p_assigned_center_id;
  END IF;

  IF v_clean_role = 'district_coordinator' THEN
    IF v_clean_district IS NULL THEN
      RAISE EXCEPTION 'Validation error: A District Coordinator must be assigned to an Odisha district.';
    END IF;

    UPDATE public.districts
    SET district_lead_id = p_target_user_id
    WHERE name ILIKE v_clean_district || '%';
  END IF;

  UPDATE public.profiles
  SET
    role = v_clean_role,
    assigned_district = v_clean_district,
    assigned_center_id = CASE WHEN v_clean_role = 'center_incharge' THEN p_assigned_center_id ELSE NULL END,
    account_status = 'ACTIVE',
    is_active = true,
    updated_at = now()
  WHERE id = p_target_user_id;

  INSERT INTO public.role_change_audit (
    user_id, previous_role, new_role,
    previous_district, new_district,
    previous_center_id, new_center_id,
    changed_by, reason, created_at
  ) VALUES (
    p_target_user_id, v_old_profile.role, v_clean_role,
    v_old_profile.assigned_district, v_clean_district,
    v_old_profile.assigned_center_id, p_assigned_center_id,
    v_caller_id, v_clean_reason, now()
  );

  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, p_target_user_id, 'role_changed',
    jsonb_build_object(
      'role', v_old_profile.role,
      'district', v_old_profile.assigned_district,
      'center_id', v_old_profile.assigned_center_id
    ),
    jsonb_build_object(
      'role', v_clean_role,
      'district', v_clean_district,
      'center_id', p_assigned_center_id
    ),
    'Role changed by State Admin: ' || v_clean_reason
  );

  RETURN jsonb_build_object(
    'success', true,
    'message', 'User role updated to ' || v_clean_role || ' successfully.',
    'new_role', v_clean_role
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_approve_user(
  p_target_user_id UUID,
  p_assigned_district TEXT DEFAULT NULL,
  p_assigned_center_id UUID DEFAULT NULL,
  p_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_user public.profiles%ROWTYPE;
  v_clean_district TEXT;
  v_member_id TEXT;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Access denied: Only active State Administrators can approve accounts.';
  END IF;

  SELECT * INTO v_user
  FROM public.profiles
  WHERE id = p_target_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user not found.';
  END IF;

  v_clean_district := COALESCE(nullif(trim(p_assigned_district), ''), v_user.assigned_district);

  v_member_id := v_user.member_id;
  IF v_member_id IS NULL THEN
    v_member_id := public.generate_member_id();
  END IF;

  IF v_user.role = 'district_coordinator' THEN
    UPDATE public.district_lead_applications
    SET
      application_status = 'APPROVED',
      assigned_district = v_clean_district,
      reviewed_by = v_caller_id,
      reviewed_at = now(),
      updated_at = now()
    WHERE user_id = p_target_user_id AND application_status = 'PENDING_APPROVAL';

    IF v_clean_district IS NOT NULL THEN
      UPDATE public.districts
      SET district_lead_id = p_target_user_id
      WHERE name ILIKE v_clean_district || '%';
    END IF;
  END IF;

  UPDATE public.profiles
  SET
    account_status = 'ACTIVE',
    is_active = true,
    member_id = v_member_id,
    assigned_district = v_clean_district,
    assigned_center_id = COALESCE(p_assigned_center_id, v_user.assigned_center_id),
    approved_by = v_caller_id,
    approved_at = now(),
    updated_at = now()
  WHERE id = p_target_user_id;

  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, p_target_user_id, 'user_approved',
    jsonb_build_object('account_status', v_user.account_status, 'is_active', v_user.is_active),
    jsonb_build_object('account_status', 'ACTIVE', 'is_active', true, 'member_id', v_member_id),
    COALESCE(p_notes, 'User account approved by State Admin')
  );

  RETURN jsonb_build_object(
    'success', true,
    'message', 'User account approved and activated.',
    'member_id', v_member_id
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_reject_user(
  p_target_user_id UUID,
  p_rejection_reason TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_clean_reason TEXT;
  v_user public.profiles%ROWTYPE;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Access denied: Only active State Administrators can reject accounts.';
  END IF;

  v_clean_reason := trim(COALESCE(p_rejection_reason, ''));
  IF v_clean_reason = '' THEN
    RAISE EXCEPTION 'Validation error: A rejection reason must be specified.';
  END IF;

  SELECT * INTO v_user
  FROM public.profiles
  WHERE id = p_target_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user not found.';
  END IF;

  UPDATE public.district_lead_applications
  SET
    application_status = 'REJECTED',
    rejection_reason = v_clean_reason,
    reviewed_by = v_caller_id,
    reviewed_at = now(),
    updated_at = now()
  WHERE user_id = p_target_user_id AND application_status = 'PENDING_APPROVAL';

  UPDATE public.profiles
  SET
    account_status = 'REJECTED',
    is_active = false,
    rejected_by = v_caller_id,
    rejected_at = now(),
    rejection_reason = v_clean_reason,
    updated_at = now()
  WHERE id = p_target_user_id;

  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, p_target_user_id, 'user_rejected',
    jsonb_build_object('account_status', v_user.account_status),
    jsonb_build_object('account_status', 'REJECTED', 'reason', v_clean_reason),
    'Account application rejected by State Admin'
  );

  RETURN jsonb_build_object(
    'success', true,
    'message', 'User account rejected.'
  );
END;
$$;

-- 22.4 RPC: register_center_incharge (Extended for Existing or Proposed Center)
CREATE OR REPLACE FUNCTION public.register_center_incharge(
  p_full_name TEXT,
  p_phone TEXT,
  p_district TEXT,
  p_center_name TEXT DEFAULT '',
  p_center_address TEXT DEFAULT '',
  p_additional_info TEXT DEFAULT NULL,
  p_existing_center_id UUID DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_clean_name TEXT;
  v_clean_district TEXT;
  v_clean_center_name TEXT;
  v_center_id UUID;
  v_member_id TEXT;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required: You must be signed in to complete registration.';
  END IF;

  v_clean_name := trim(COALESCE(p_full_name, ''));
  v_clean_district := trim(COALESCE(p_district, ''));
  v_clean_center_name := trim(COALESCE(p_center_name, ''));

  IF v_clean_name = '' THEN
    RAISE EXCEPTION 'Validation error: Full name is required.';
  END IF;
  IF v_clean_district = '' THEN
    RAISE EXCEPTION 'Validation error: District is required.';
  END IF;

  IF p_existing_center_id IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM public.centers WHERE id = p_existing_center_id) THEN
      RAISE EXCEPTION 'Validation error: Selected Dhyana Kendra does not exist.';
    END IF;
    v_center_id := p_existing_center_id;
    UPDATE public.centers
    SET incharge_id = v_caller_id
    WHERE id = v_center_id;
  ELSE
    IF v_clean_center_name = '' THEN
      RAISE EXCEPTION 'Validation error: Centre name is required.';
    END IF;

    INSERT INTO public.centers (
      name,
      district,
      address,
      incharge_id,
      status,
      notes
    ) VALUES (
      v_clean_center_name,
      v_clean_district,
      p_center_address,
      v_caller_id,
      'active',
      p_additional_info
    )
    RETURNING id INTO v_center_id;
  END IF;

  SELECT member_id INTO v_member_id FROM public.profiles WHERE id = v_caller_id;
  IF v_member_id IS NULL THEN
    v_member_id := public.generate_member_id();
  END IF;

  -- Record assignment in center_assignments
  INSERT INTO public.center_assignments (
    center_id, incharge_id, assigned_by, assigned_at, is_active, notes
  ) VALUES (
    v_center_id, v_caller_id, v_caller_id, now(), true,
    'Centre In-charge self-registration'
  );

  -- Update profile to center_incharge
  UPDATE public.profiles
  SET
    full_name = v_clean_name,
    phone = p_phone,
    role = 'center_incharge',
    assigned_district = v_clean_district,
    assigned_center_id = v_center_id,
    account_status = 'ACTIVE',
    is_active = true,
    member_id = v_member_id,
    updated_at = now()
  WHERE id = v_caller_id;

  INSERT INTO public.admin_audit_log (
    actor_id,
    target_user_id,
    action_type,
    new_values,
    notes
  ) VALUES (
    v_caller_id,
    v_caller_id,
    'center_incharge_registered',
    jsonb_build_object('center_id', v_center_id, 'district', v_clean_district, 'member_id', v_member_id),
    'Centre In-charge registration completed'
  );

  RETURN jsonb_build_object(
    'success', true,
    'center_id', v_center_id,
    'role', 'center_incharge',
    'status', 'ACTIVE',
    'member_id', v_member_id,
    'message', 'Centre In-charge registration successful.'
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.admin_change_user_role TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_approve_user TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_reject_user TO authenticated;
GRANT EXECUTE ON FUNCTION public.register_center_incharge TO authenticated;
REVOKE EXECUTE ON FUNCTION public.admin_change_user_role FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.admin_approve_user FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.admin_reject_user FROM anon, PUBLIC;
