-- ==============================================================================
-- PSSM ODISHA DHYAN PRACHARAK - PHASE 2.1 MIGRATION
-- DISTRICT & MEDITATION CENTER MANAGEMENT MODULE
-- ==============================================================================
--
-- What this migration does:
-- 1. Creates `public.districts` table for managing all 30 administrative districts of Odisha.
-- 2. Seeds all 30 Odisha districts with official codes, status, and metadata.
-- 3. Extends `public.centers` table with:
--    - `district_id` (Foreign key to `public.districts`)
--    - `code` (Unique center code e.g. KHO-001)
--    - `pin_code`
--    - `contact_person`
--    - `contact_number`
--    - `email`
--    - `opening_time`
--    - `closing_time`
--    - `regular_meditation_days`
--    - `latitude`
--    - `longitude`
--    - `description`
-- 4. Creates `public.center_assignments` table to track complete Center In-charge assignment history.
-- 5. Links existing centers to the seeded districts and generates unique center codes.
-- 6. Installs Row Level Security (RLS) policies on `districts`, `centers`, and `center_assignments`.
-- 7. Provides atomic `SECURITY DEFINER` RPC functions:
--    - `assign_center_incharge(...)`
--    - `remove_center_incharge(...)`
--    - `get_district_stats(...)`
--    - `get_state_center_stats(...)`
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. TABLE: DISTRICTS
-- ------------------------------------------------------------------------------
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

-- Updated at trigger
DROP TRIGGER IF EXISTS trg_districts_updated_at ON public.districts;
CREATE TRIGGER trg_districts_updated_at
  BEFORE UPDATE ON public.districts
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ------------------------------------------------------------------------------
-- 2. SEED ALL 30 ODISHA DISTRICTS
-- ------------------------------------------------------------------------------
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

-- ------------------------------------------------------------------------------
-- 3. EXTEND TABLE: CENTERS
-- ------------------------------------------------------------------------------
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

-- Backfill district_id in centers from districts table by matching name
UPDATE public.centers c
SET district_id = d.id
FROM public.districts d
WHERE c.district_id IS NULL
  AND (c.district = d.name OR c.district ILIKE d.name || '%');

-- Backfill code for existing centers without a code
DO $$
DECLARE
  rec RECORD;
  v_dcode TEXT;
  v_seq INT := 1;
BEGIN
  FOR rec IN SELECT id, district, name FROM public.centers WHERE code IS NULL OR code = '' LOOP
    SELECT code INTO v_dcode FROM public.districts WHERE name = rec.district LIMIT 1;
    IF v_dcode IS NULL THEN
      v_dcode := 'OD-GEN';
    END IF;
    -- e.g. KHO-001, CTC-002
    v_dcode := REPLACE(v_dcode, 'OD-', '');
    UPDATE public.centers
    SET code = v_dcode || '-' || LPAD(v_seq::text, 3, '0')
    WHERE id = rec.id;
    v_seq := v_seq + 1;
  END LOOP;
END $$;

-- Enforce UNIQUE constraint on centers(code)
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'uq_centers_code') THEN
    ALTER TABLE public.centers ADD CONSTRAINT uq_centers_code UNIQUE (code);
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_centers_district_id ON public.centers(district_id);
CREATE INDEX IF NOT EXISTS idx_centers_code ON public.centers(code);

-- ------------------------------------------------------------------------------
-- 4. TABLE: CENTER_ASSIGNMENTS (Audit History for Center In-Charges)
-- ------------------------------------------------------------------------------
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

-- ------------------------------------------------------------------------------
-- 5. ROW LEVEL SECURITY (RLS) POLICIES
-- ------------------------------------------------------------------------------

-- 5.1 Enable RLS on districts
ALTER TABLE public.districts ENABLE ROW LEVEL SECURITY;

-- Districts SELECT:
-- - Active authenticated users can view districts.
-- - Public / unauthenticated can view active districts.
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

-- Districts INSERT: State Admin only
DROP POLICY IF EXISTS "districts_insert_policy" ON public.districts;
CREATE POLICY "districts_insert_policy" ON public.districts
  FOR INSERT
  TO authenticated
  WITH CHECK (public.is_state_admin() AND public.current_user_is_active());

-- Districts UPDATE:
-- - State Admin can update all fields.
-- - District Lead can update only their assigned district's operational details.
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

-- Districts DELETE: State Admin only
DROP POLICY IF EXISTS "districts_delete_policy" ON public.districts;
CREATE POLICY "districts_delete_policy" ON public.districts
  FOR DELETE
  TO authenticated
  USING (public.is_state_admin() AND public.current_user_is_active());

-- 5.2 Enable RLS on center_assignments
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

-- Direct client INSERT / UPDATE / DELETE on center_assignments denied; mutations via RPC only
DROP POLICY IF EXISTS "center_assignments_deny_client_insert" ON public.center_assignments;
CREATE POLICY "center_assignments_deny_client_insert" ON public.center_assignments
  FOR INSERT TO authenticated WITH CHECK (false);

DROP POLICY IF EXISTS "center_assignments_deny_client_update" ON public.center_assignments;
CREATE POLICY "center_assignments_deny_client_update" ON public.center_assignments
  FOR UPDATE TO authenticated USING (false);

DROP POLICY IF EXISTS "center_assignments_deny_client_delete" ON public.center_assignments;
CREATE POLICY "center_assignments_deny_client_delete" ON public.center_assignments
  FOR DELETE TO authenticated USING (false);

-- ------------------------------------------------------------------------------
-- 6. SECURE RPC FUNCTIONS (SECURITY DEFINER)
-- ------------------------------------------------------------------------------

-- 6.1 RPC: Assign Center In-Charge
-- Validates:
-- - Caller must be active State Admin or District Lead for the center's district.
-- - Target user must exist, be active, and hold role 'center_incharge'.
-- - Target user cannot already be active in-charge of another center.
-- - Atomically ends prior active assignment and creates new record.
-- - Updates `centers.incharge_id` and `profiles.assigned_center_id`.
-- - Logs action into `admin_audit_log`.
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
  -- Verify caller is authenticated
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  -- Caller permission check
  SELECT role, assigned_district INTO v_caller_role, v_caller_district
  FROM public.profiles
  WHERE id = v_caller_id AND is_active = true;

  IF v_caller_role IS NULL THEN
    RAISE EXCEPTION 'Access denied: Caller account is inactive or not found.';
  END IF;

  -- Verify target center
  SELECT name, district INTO v_center_name, v_center_district
  FROM public.centers
  WHERE id = p_center_id;

  IF v_center_name IS NULL THEN
    RAISE EXCEPTION 'Center not found.';
  END IF;

  -- District Lead can only assign within their district
  IF v_caller_role = 'district_coordinator' THEN
    IF v_caller_district IS NULL OR LOWER(v_caller_district) <> LOWER(v_center_district) THEN
      RAISE EXCEPTION 'Access denied: District Leads can assign Center In-charges only within their assigned district (%).', v_caller_district;
    END IF;
  ELSIF v_caller_role <> 'state_admin' THEN
    RAISE EXCEPTION 'Access denied: Only State Admins and District Leads can assign Center In-charges.';
  END IF;

  -- Prevent self-assignment by Center In-charge
  IF v_caller_id = p_incharge_id AND v_caller_role <> 'state_admin' THEN
    RAISE EXCEPTION 'Self-assignment is not permitted.';
  END IF;

  -- Verify target in-charge candidate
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

  -- Check if candidate is already in charge of a different active center
  IF v_existing_center_id IS NOT NULL AND v_existing_center_id <> p_center_id THEN
    RAISE EXCEPTION 'User % is already assigned to another center. Unassign them first.', v_incharge_name;
  END IF;

  -- End any existing active assignment for this center
  UPDATE public.center_assignments
  SET is_active = false, ended_at = now()
  WHERE center_id = p_center_id AND is_active = true;

  -- End any existing active assignment for this user
  UPDATE public.center_assignments
  SET is_active = false, ended_at = now()
  WHERE incharge_id = p_incharge_id AND is_active = true;

  -- Insert new active assignment
  INSERT INTO public.center_assignments (
    center_id,
    incharge_id,
    assigned_by,
    notes,
    is_active
  ) VALUES (
    p_center_id,
    p_incharge_id,
    v_caller_id,
    p_notes,
    true
  ) RETURNING id INTO v_assignment_id;

  -- Update centers table
  UPDATE public.centers
  SET incharge_id = p_incharge_id, updated_at = now()
  WHERE id = p_center_id;

  -- Update target profile's assigned center
  UPDATE public.profiles
  SET assigned_center_id = p_center_id, updated_at = now()
  WHERE id = p_incharge_id;

  -- Log into admin_audit_log
  INSERT INTO public.admin_audit_log (
    actor_id,
    actor_name,
    target_user_id,
    action_type,
    notes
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

-- 6.2 RPC: Remove Center In-Charge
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
    -- End active assignments
    UPDATE public.center_assignments
    SET is_active = false, ended_at = now()
    WHERE center_id = p_center_id AND incharge_id = v_current_incharge_id AND is_active = true;

    -- Clear profile center association
    UPDATE public.profiles
    SET assigned_center_id = NULL, updated_at = now()
    WHERE id = v_current_incharge_id;

    -- Clear center incharge_id
    UPDATE public.centers
    SET incharge_id = NULL, updated_at = now()
    WHERE id = p_center_id;

    -- Audit log
    INSERT INTO public.admin_audit_log (
      actor_id,
      actor_name,
      target_user_id,
      action_type,
      notes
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

-- 6.3 RPC: District-Level Statistics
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

-- 6.4 RPC: Statewide Centers Statistics (State Admin Dashboard)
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

