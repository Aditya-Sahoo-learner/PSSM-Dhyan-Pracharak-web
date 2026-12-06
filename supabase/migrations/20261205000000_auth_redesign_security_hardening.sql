-- ==============================================================================
-- PSSM ODISHA DHYAN PRACHARAK - AUTH REDESIGN & SECURITY HARDENING
-- Migration: 20261205000000_auth_redesign_security_hardening.sql
-- ==============================================================================
-- Purpose:
-- 1. Harden `current_user_is_active()` and `is_state_admin()` to require both
--    `is_active = true` AND `account_status = 'ACTIVE'`.
-- 2. Harden `guard_profile_updates()` so non-admins can NEVER modify protected
--    fields (`role`, `account_status`, `is_active`, `assigned_district`,
--    `assigned_center_id`, `can_review_district_applications`, approval metadata),
--    unless executed inside a trusted SECURITY DEFINER registration RPC.
-- 3. Harden `register_master_volunteer`, `register_center_incharge`, and
--    `submit_district_lead_application` to prevent role switching, reactivation of
--    rejected/suspended/revoked accounts, or hijacking occupied Kendras.
-- 4. Add `get_centers_for_registration(p_district TEXT)` for safe center
--    selection during Sign Up without exposing sensitive center/in-charge data.
-- ==============================================================================

-- 1. HARDEN RLS HELPER FUNCTIONS
CREATE OR REPLACE FUNCTION public.current_user_is_active()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
  SELECT COALESCE(
    (
      SELECT (is_active = true AND account_status = 'ACTIVE')
      FROM public.profiles
      WHERE id = (SELECT auth.uid())
      LIMIT 1
    ),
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
    (
      SELECT (role = 'state_admin' AND is_active = true AND account_status = 'ACTIVE')
      FROM public.profiles
      WHERE id = (SELECT auth.uid())
      LIMIT 1
    ),
    false
  );
$$;

-- 2. HARDEN PROFILE UPDATE GUARD TRIGGER
CREATE OR REPLACE FUNCTION public.guard_profile_updates()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_trusted_rpc TEXT;
BEGIN
  -- Immutable Member ID check (cannot be changed once assigned)
  IF OLD.member_id IS NOT NULL AND NEW.member_id IS DISTINCT FROM OLD.member_id THEN
    RAISE EXCEPTION 'Access denied: Member ID is immutable and cannot be modified.';
  END IF;

  -- Allow trusted SECURITY DEFINER registration/admin RPCs or active State Admins
  v_trusted_rpc := COALESCE(current_setting('app.trusted_auth_rpc', true), '');
  IF v_trusted_rpc = 'true' OR public.is_state_admin() THEN
    RETURN NEW;
  END IF;

  -- Non-admins can NEVER modify protected role, status, or assignment fields
  IF NEW.role IS DISTINCT FROM OLD.role THEN
    RAISE EXCEPTION 'Access denied: You cannot modify your user role.';
  END IF;

  IF NEW.account_status IS DISTINCT FROM OLD.account_status THEN
    RAISE EXCEPTION 'Access denied: You cannot modify your account approval status.';
  END IF;

  IF NEW.is_active IS DISTINCT FROM OLD.is_active THEN
    RAISE EXCEPTION 'Access denied: You cannot modify your account active state.';
  END IF;

  IF NEW.assigned_district IS DISTINCT FROM OLD.assigned_district THEN
    RAISE EXCEPTION 'Access denied: You cannot modify your assigned district.';
  END IF;

  IF NEW.assigned_center_id IS DISTINCT FROM OLD.assigned_center_id THEN
    RAISE EXCEPTION 'Access denied: You cannot modify your assigned centre.';
  END IF;

  IF NEW.can_review_district_applications IS DISTINCT FROM OLD.can_review_district_applications THEN
    RAISE EXCEPTION 'Access denied: You cannot modify application review permissions.';
  END IF;

  IF NEW.approved_by IS DISTINCT FROM OLD.approved_by
     OR NEW.approved_at IS DISTINCT FROM OLD.approved_at
     OR NEW.rejected_by IS DISTINCT FROM OLD.rejected_by
     OR NEW.rejected_at IS DISTINCT FROM OLD.rejected_at
     OR NEW.rejection_reason IS DISTINCT FROM OLD.rejection_reason THEN
    RAISE EXCEPTION 'Access denied: You cannot modify approval metadata.';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_guard_profile_updates ON public.profiles;
CREATE TRIGGER trigger_guard_profile_updates
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_profile_updates();

-- 3. HARDEN register_master_volunteer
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
  v_existing public.profiles%ROWTYPE;
  v_clean_name TEXT;
  v_clean_phone TEXT;
  v_clean_district TEXT;
  v_member_id TEXT;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required: You must be signed in to complete registration.';
  END IF;

  SELECT * INTO v_existing FROM public.profiles WHERE id = v_caller_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not initialized. Please try signing up again.';
  END IF;

  -- Prevent existing active, rejected, suspended, or role-assigned users from self-reassigning
  IF v_existing.role IS NOT NULL
     OR v_existing.is_active = true
     OR v_existing.account_status IN ('ACTIVE', 'REJECTED', 'SUSPENDED', 'REVOKED') THEN
    RAISE EXCEPTION 'Access denied: This account already has a role or restricted status and cannot re-register.';
  END IF;

  v_clean_name := trim(COALESCE(p_full_name, ''));
  v_clean_phone := trim(COALESCE(p_phone, ''));
  v_clean_district := trim(COALESCE(p_district, ''));

  IF v_clean_name = '' THEN
    RAISE EXCEPTION 'Validation error: Full name is required.';
  END IF;
  IF v_clean_phone = '' THEN
    RAISE EXCEPTION 'Validation error: Mobile number is required.';
  END IF;
  IF v_clean_district = '' THEN
    RAISE EXCEPTION 'Validation error: District is required.';
  END IF;

  IF p_center_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.centers WHERE id = p_center_id
  ) THEN
    RAISE EXCEPTION 'Validation error: Selected Dhyana Kendra does not exist.';
  END IF;

  v_member_id := v_existing.member_id;
  IF v_member_id IS NULL THEN
    v_member_id := public.generate_member_id();
  END IF;

  PERFORM set_config('app.trusted_auth_rpc', 'true', true);

  UPDATE public.profiles
  SET
    full_name = v_clean_name,
    phone = v_clean_phone,
    role = 'master_volunteer',
    requested_role = 'master_volunteer',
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
    jsonb_build_object('district', v_clean_district, 'center_id', p_center_id, 'member_id', v_member_id),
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

-- 4. HARDEN register_center_incharge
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
  v_existing public.profiles%ROWTYPE;
  v_clean_name TEXT;
  v_clean_phone TEXT;
  v_clean_district TEXT;
  v_clean_center_name TEXT;
  v_center_id UUID;
  v_current_incharge UUID;
  v_member_id TEXT;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required: You must be signed in to complete registration.';
  END IF;

  SELECT * INTO v_existing FROM public.profiles WHERE id = v_caller_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not initialized. Please try signing up again.';
  END IF;

  IF v_existing.role IS NOT NULL
     OR v_existing.is_active = true
     OR v_existing.account_status IN ('ACTIVE', 'REJECTED', 'SUSPENDED', 'REVOKED') THEN
    RAISE EXCEPTION 'Access denied: This account already has a role or restricted status and cannot re-register.';
  END IF;

  v_clean_name := trim(COALESCE(p_full_name, ''));
  v_clean_phone := trim(COALESCE(p_phone, ''));
  v_clean_district := trim(COALESCE(p_district, ''));
  v_clean_center_name := trim(COALESCE(p_center_name, ''));

  IF v_clean_name = '' THEN
    RAISE EXCEPTION 'Validation error: Full name is required.';
  END IF;
  IF v_clean_phone = '' THEN
    RAISE EXCEPTION 'Validation error: Mobile number is required.';
  END IF;
  IF v_clean_district = '' THEN
    RAISE EXCEPTION 'Validation error: District is required.';
  END IF;

  IF p_existing_center_id IS NOT NULL THEN
    SELECT incharge_id INTO v_current_incharge
    FROM public.centers
    WHERE id = p_existing_center_id;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Validation error: Selected Dhyana Kendra does not exist.';
    END IF;

    IF v_current_incharge IS NOT NULL AND v_current_incharge <> v_caller_id THEN
      RAISE EXCEPTION 'Access denied: This Dhyana Kendra already has an assigned Centre In-charge.';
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
      COALESCE(p_center_address, ''),
      v_caller_id,
      'active',
      p_additional_info
    )
    RETURNING id INTO v_center_id;
  END IF;

  v_member_id := v_existing.member_id;
  IF v_member_id IS NULL THEN
    v_member_id := public.generate_member_id();
  END IF;

  PERFORM set_config('app.trusted_auth_rpc', 'true', true);

  INSERT INTO public.center_assignments (
    center_id, incharge_id, assigned_by, assigned_at, is_active, notes
  ) VALUES (
    v_center_id, v_caller_id, v_caller_id, now(), true,
    'Centre In-charge self-registration'
  );

  UPDATE public.profiles
  SET
    full_name = v_clean_name,
    phone = v_clean_phone,
    role = 'center_incharge',
    requested_role = 'center_incharge',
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

-- 5. HARDEN submit_district_lead_application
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
  v_existing public.profiles%ROWTYPE;
  v_caller_email TEXT;
  v_app_id UUID;
  v_clean_name TEXT;
  v_clean_phone TEXT;
  v_clean_district TEXT;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required: You must be signed in to submit an application.';
  END IF;

  SELECT * INTO v_existing FROM public.profiles WHERE id = v_caller_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile not initialized. Please try signing up again.';
  END IF;

  IF v_existing.is_active = true OR v_existing.account_status IN ('ACTIVE', 'SUSPENDED', 'REVOKED') THEN
    RAISE EXCEPTION 'Access denied: Active or restricted accounts cannot submit a new District Lead registration.';
  END IF;

  IF v_existing.role IS NOT NULL AND v_existing.role <> 'district_coordinator' THEN
    RAISE EXCEPTION 'Access denied: Account already has an assigned role.';
  END IF;

  IF v_existing.role = 'district_coordinator' AND v_existing.account_status = 'PENDING_APPROVAL' THEN
    RAISE EXCEPTION 'Your District Lead application has already been submitted and is awaiting State Admin approval.';
  END IF;

  v_clean_name := trim(COALESCE(p_full_name, ''));
  v_clean_phone := trim(COALESCE(p_phone, ''));
  v_clean_district := trim(COALESCE(p_requested_district, ''));

  IF v_clean_name = '' THEN
    RAISE EXCEPTION 'Validation error: Full name is required.';
  END IF;
  IF v_clean_phone = '' THEN
    RAISE EXCEPTION 'Validation error: Mobile number is required.';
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
    v_clean_phone,
    COALESCE(p_state, 'Odisha'),
    v_clean_district,
    p_organizational_experience,
    p_application_reason,
    p_additional_info,
    'PENDING_APPROVAL'
  )
  RETURNING id INTO v_app_id;

  PERFORM set_config('app.trusted_auth_rpc', 'true', true);

  UPDATE public.profiles
  SET
    full_name = v_clean_name,
    phone = v_clean_phone,
    role = 'district_coordinator',
    requested_role = 'district_coordinator',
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
    'message', 'Your District Lead application has been submitted successfully. Your account is awaiting approval from the State Admin.'
  );
END;
$$;

-- 6. SAFE REGISTRATION CENTERS LOOKUP (ONLY ID, NAME, DISTRICT)
CREATE OR REPLACE FUNCTION public.get_centers_for_registration(
  p_district TEXT
)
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
  SELECT
    c.id,
    c.name,
    c.district,
    (c.incharge_id IS NOT NULL) AS has_incharge
  FROM public.centers c
  WHERE c.status = 'active'
    AND lower(trim(c.district)) = lower(trim(COALESCE(p_district, '')))
  ORDER BY c.name ASC;
$$;

GRANT EXECUTE ON FUNCTION public.get_centers_for_registration(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.register_master_volunteer TO authenticated;
GRANT EXECUTE ON FUNCTION public.register_center_incharge TO authenticated;
GRANT EXECUTE ON FUNCTION public.submit_district_lead_application TO authenticated;
