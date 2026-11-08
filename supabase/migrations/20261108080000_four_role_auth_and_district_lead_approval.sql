-- ==============================================================================
-- PSSM ODISHA DHYAN PRACHARAK - FOUR-ROLE AUTHENTICATION & DISTRICT LEAD APPROVAL
-- Migration: 20261108080000_four_role_auth_and_district_lead_approval.sql
-- ==============================================================================
-- Purpose:
-- 1. Extend profiles with account_status ('PENDING_APPROVAL', 'ACTIVE', 'REJECTED', 'SUSPENDED', 'REVOKED').
-- 2. Create district_lead_applications table with full application lifecycle support.
-- 3. Implement secure approval, rejection, suspension, reactivation, and registration RPCs.
-- 4. Enforce strict hierarchy and role immutability guards.
-- ==============================================================================

-- 1. PROFILES ENHANCEMENT: account_status and role check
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

-- Update existing unapproved profiles to have account_status = 'PENDING_APPROVAL'
UPDATE public.profiles
SET account_status = 'PENDING_APPROVAL'
WHERE is_active = false AND (role IS NULL OR account_status = 'ACTIVE');

CREATE INDEX IF NOT EXISTS idx_profiles_account_status ON public.profiles(account_status);

-- 2. TABLE: DISTRICT_LEAD_APPLICATIONS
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

-- Trigger for auto-updating updated_at
DROP TRIGGER IF EXISTS trigger_district_lead_apps_updated_at ON public.district_lead_applications;
CREATE TRIGGER trigger_district_lead_apps_updated_at
  BEFORE UPDATE ON public.district_lead_applications
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- 3. ROW LEVEL SECURITY ON district_lead_applications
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

-- Direct client mutations blocked; all changes must pass through SECURITY DEFINER RPCs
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

-- 4. UPDATE GUARD_PROFILE_UPDATES TRIGGER FUNCTION
-- Protects role, account_status, and district from direct client modification while allowing RPCs
CREATE OR REPLACE FUNCTION public.guard_profile_updates()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  -- Immutable Member ID check
  IF OLD.member_id IS NOT NULL AND NEW.member_id IS DISTINCT FROM OLD.member_id THEN
    RAISE EXCEPTION 'Access denied: Member ID is immutable and cannot be modified.';
  END IF;

  -- If not a state admin, restrict updates
  IF NOT public.is_state_admin() THEN
    -- Prevent changing role once already assigned
    IF OLD.role IS NOT NULL AND NEW.role IS DISTINCT FROM OLD.role THEN
      RAISE EXCEPTION 'Access denied: You cannot change your own user role.';
    END IF;

    -- State Admin role can NEVER be self-assigned
    IF (OLD.role IS NULL OR OLD.role <> 'state_admin') AND NEW.role = 'state_admin' THEN
      RAISE EXCEPTION 'Access denied: State Admin privileges cannot be self-assigned.';
    END IF;

    -- Prevent self-assignment of district if already appointed
    IF OLD.role IS NOT NULL AND NEW.assigned_district IS DISTINCT FROM OLD.assigned_district THEN
      RAISE EXCEPTION 'Access denied: You cannot change your assigned district.';
    END IF;

    -- Prevent self-assignment of center if already appointed
    IF OLD.role IS NOT NULL AND NEW.assigned_center_id IS DISTINCT FROM OLD.assigned_center_id THEN
      RAISE EXCEPTION 'Access denied: You cannot change your assigned center.';
    END IF;

    -- Prevent self-activation or changing account status if already set
    IF OLD.role IS NOT NULL AND NEW.account_status IS DISTINCT FROM OLD.account_status THEN
      RAISE EXCEPTION 'Access denied: You cannot change your account approval status.';
    END IF;

    -- Inactive users cannot self-activate
    IF OLD.is_active = false AND NEW.is_active = true AND OLD.role IS NOT NULL THEN
      RAISE EXCEPTION 'Access denied: Inactive accounts cannot self-activate.';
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

-- 5. SECURE RPC: submit_district_lead_application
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

  -- Create or update application record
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

  -- Set caller profile to PENDING_APPROVAL and role = district_coordinator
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

  -- Record in audit log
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

-- 6. SECURE RPC: get_my_district_lead_application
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

-- 7. SECURE RPC: approve_district_lead_application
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

  -- Ensure Member ID exists
  SELECT member_id INTO v_member_id FROM public.profiles WHERE id = v_app.user_id;
  IF v_member_id IS NULL THEN
    v_member_id := public.generate_member_id();
  END IF;

  -- Update application status
  UPDATE public.district_lead_applications
  SET
    application_status = 'APPROVED',
    assigned_district = COALESCE(nullif(trim(p_assigned_district), ''), v_app.requested_district),
    reviewed_by = v_admin_id,
    reviewed_at = now(),
    updated_at = now()
  WHERE id = p_application_id;

  -- Activate user profile as district_coordinator
  UPDATE public.profiles
  SET
    role = 'district_coordinator',
    assigned_district = COALESCE(nullif(trim(p_assigned_district), ''), v_app.requested_district),
    account_status = 'ACTIVE',
    is_active = true,
    member_id = v_member_id,
    updated_at = now()
  WHERE id = v_app.user_id;

  -- Record audit log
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

-- 8. SECURE RPC: reject_district_lead_application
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

  -- Update application record
  UPDATE public.district_lead_applications
  SET
    application_status = 'REJECTED',
    rejection_reason = trim(p_rejection_reason),
    reviewed_by = v_admin_id,
    reviewed_at = now(),
    updated_at = now()
  WHERE id = p_application_id;

  -- Update user profile
  UPDATE public.profiles
  SET
    account_status = 'REJECTED',
    is_active = false,
    updated_at = now()
  WHERE id = v_app.user_id;

  -- Record audit log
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

-- 9. SECURE RPC: suspend_district_lead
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

  -- Prevent suspending oneself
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

-- 10. SECURE RPC: reactivate_district_lead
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

-- 11. SECURE RPC: reassign_district_lead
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

-- 12. SECURE RPC: revoke_district_lead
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

-- 13. SECURE RPC: register_master_volunteer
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

-- 14. SECURE RPC: register_center_incharge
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

  -- Create or link the Kendra in centers table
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

-- 15. PERMISSIONS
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

