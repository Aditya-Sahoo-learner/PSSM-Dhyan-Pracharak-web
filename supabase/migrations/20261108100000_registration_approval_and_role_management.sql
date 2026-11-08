-- ==============================================================================
-- PSSM ODISHA DHYAN PRACHARAK - REGISTRATION, APPROVAL & ROLE MANAGEMENT SCHEMA
-- Migration: 20261108100000_registration_approval_and_role_management.sql
--
-- Contents:
-- 1. Profiles Table Extension:
--    - requested_role, approved_by, approved_at, rejected_by, rejected_at, rejection_reason
-- 2. Role Change Audit Table:
--    - public.role_change_audit with immutable audit trail
-- 3. Security Definer RPC Functions:
--    - admin_change_user_role: atomic, role transition validation & audit logging
--    - admin_approve_user: validates role/district, activates account, updates applications
--    - admin_reject_user: requires rejection reason, deactivates account
-- 4. Row Level Security:
--    - Strict State Admin permissions for role changes and approvals
-- ==============================================================================

-- 1. Extend public.profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS requested_role TEXT,
  ADD COLUMN IF NOT EXISTS approved_by UUID REFERENCES public.profiles(id),
  ADD COLUMN IF NOT EXISTS approved_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS rejected_by UUID REFERENCES public.profiles(id),
  ADD COLUMN IF NOT EXISTS rejected_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS rejection_reason TEXT;

-- 2. Create public.role_change_audit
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

-- 3. RPC: admin_change_user_role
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
  v_existing_lead_name TEXT;
BEGIN
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Access denied: Only active State Administrators can change user roles.';
  END IF;

  -- Block self role change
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

  -- Normalize role string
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

  -- Zero-Admin Guard
  IF v_old_profile.role = 'state_admin' AND v_clean_role <> 'state_admin' THEN
    SELECT COUNT(*) INTO v_active_admin_count
    FROM public.profiles
    WHERE role = 'state_admin' AND is_active = true AND id <> p_target_user_id;

    IF v_active_admin_count = 0 THEN
      RAISE EXCEPTION 'Security error: Cannot demote the last remaining active State Administrator in Odisha.';
    END IF;
  END IF;

  v_clean_district := nullif(trim(COALESCE(p_assigned_district, '')), '');

  -- Role Transition: Leaving CENTRE_IN_CHARGE
  IF v_old_profile.role = 'center_incharge' AND v_clean_role <> 'center_incharge' THEN
    -- Deactivate any active assignments in center_assignments
    UPDATE public.center_assignments
    SET
      is_active = false,
      unassigned_at = now(),
      unassigned_by = v_caller_id,
      notes = COALESCE(notes || ' | ', '') || 'Unassigned: Role changed to ' || v_clean_role
    WHERE incharge_id = p_target_user_id AND is_active = true;

    -- Clear from centers table
    UPDATE public.centers
    SET incharge_id = NULL
    WHERE incharge_id = p_target_user_id;
  END IF;

  -- Role Transition: Leaving DISTRICT_COORDINATOR
  IF v_old_profile.role = 'district_coordinator' AND v_clean_role <> 'district_coordinator' THEN
    UPDATE public.districts
    SET district_lead_id = NULL
    WHERE district_lead_id = p_target_user_id;
  END IF;

  -- Role Transition: Becoming CENTRE_IN_CHARGE
  IF v_clean_role = 'center_incharge' THEN
    IF p_assigned_center_id IS NULL THEN
      RAISE EXCEPTION 'Validation error: A Centre In-charge must be assigned to a specific Dhyana Kendra.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.centers WHERE id = p_assigned_center_id) THEN
      RAISE EXCEPTION 'Validation error: The specified Dhyana Kendra does not exist.';
    END IF;

    -- Single Active Center rule check
    IF EXISTS (
      SELECT 1 FROM public.centers
      WHERE incharge_id = p_target_user_id AND id <> p_assigned_center_id
    ) THEN
      -- Automatically deassign from previous center if any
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

    -- Assign to new center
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

  -- Role Transition: Becoming DISTRICT_COORDINATOR
  IF v_clean_role = 'district_coordinator' THEN
    IF v_clean_district IS NULL THEN
      RAISE EXCEPTION 'Validation error: A District Coordinator must be assigned to an Odisha district.';
    END IF;

    -- Verify no conflicting active coordinator for this district
    SELECT district_lead_id INTO v_existing_lead_id
    FROM public.districts
    WHERE name ILIKE v_clean_district || '%' AND district_lead_id IS NOT NULL AND district_lead_id <> p_target_user_id
    LIMIT 1;

    IF v_existing_lead_id IS NOT NULL THEN
      SELECT full_name INTO v_existing_lead_name FROM public.profiles WHERE id = v_existing_lead_id;
      -- Note: Reassigning replaces old lead
      UPDATE public.districts
      SET district_lead_id = p_target_user_id
      WHERE name ILIKE v_clean_district || '%';
    ELSE
      UPDATE public.districts
      SET district_lead_id = p_target_user_id
      WHERE name ILIKE v_clean_district || '%';
    END IF;
  END IF;

  -- Update profiles table
  UPDATE public.profiles
  SET
    role = v_clean_role,
    assigned_district = v_clean_district,
    assigned_center_id = CASE WHEN v_clean_role = 'center_incharge' THEN p_assigned_center_id ELSE NULL END,
    account_status = 'ACTIVE',
    is_active = true,
    updated_at = now()
  WHERE id = p_target_user_id;

  -- Record in role_change_audit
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

  -- Record in admin_audit_log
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

-- 4. RPC: admin_approve_user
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

  -- Member ID generation if missing
  v_member_id := v_user.member_id;
  IF v_member_id IS NULL THEN
    v_member_id := public.generate_member_id();
  END IF;

  -- If user requested district coordinator, update application table if present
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

  -- Update profile status to ACTIVE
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

  -- Audit Log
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

-- 5. RPC: admin_reject_user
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

  -- Update application table if present
  UPDATE public.district_lead_applications
  SET
    application_status = 'REJECTED',
    rejection_reason = v_clean_reason,
    reviewed_by = v_caller_id,
    reviewed_at = now(),
    updated_at = now()
  WHERE user_id = p_target_user_id AND application_status = 'PENDING_APPROVAL';

  -- Update profile status to REJECTED
  UPDATE public.profiles
  SET
    account_status = 'REJECTED',
    is_active = false,
    rejected_by = v_caller_id,
    rejected_at = now(),
    rejection_reason = v_clean_reason,
    updated_at = now()
  WHERE id = p_target_user_id;

  -- Audit Log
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

-- 6. RPC: register_center_incharge (Extended for Existing or Proposed Center)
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
