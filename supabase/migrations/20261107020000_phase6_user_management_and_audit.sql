-- ==============================================================================
-- PSSM ODISHA COORDINATOR HUB - PHASE 6: STATE ADMIN USER MANAGEMENT & AUDIT
-- ==============================================================================
-- Migration: 20261107020000_phase6_user_management_and_audit.sql
--
-- What this migration does:
-- 1. Adds `email` column to `public.profiles` and backfills it from `auth.users`.
-- 2. Modifies `public.profiles.role` to allow NULL and drops default 'master_volunteer'.
--    Sets `public.profiles.is_active` default to false so uninvited signups are never active.
-- 3. Creates `public.coordinator_invitations` for safe, passwordless magic-link onboarding.
-- 4. Creates `public.admin_audit_log` for tracking administrative actions.
-- 5. Creates secure PostgreSQL RPC functions:
--    - `public.admin_update_user_profile`: Allows State Admin to update roles, districts,
--      centers, and active status with strict server-side validation and self-protection.
--    - `public.admin_invite_coordinator`: Pre-approves new coordinators before sign-in.
--    - `public.admin_revoke_invitation`: Cancels pending invitations.
--    - `public.claim_my_invitation`: Allows an authenticated user to claim an invitation.
-- 6. Replaces `public.handle_new_user()` trigger with STRICT ONBOARDING RULES:
--    - Only an email with a valid, pending, non-revoked record in `coordinator_invitations`
--      receives an active profile, appointed role, district, and Kendra assignment.
--    - An uninvited email receives an inactive profile with role = NULL, district = NULL,
--      center = NULL, and is_active = false.
--    - The old Phase 2 automatic 'master_volunteer' fallback is completely eliminated.
-- 7. Hardens Row Level Security (RLS) across all tables to require `current_user_is_active() = true`.
--
-- Security rules enforced:
-- - Invitation email matching is strictly case-insensitive (`lower(trim(email))`).
-- - A revoked or claimed invitation cannot be reused.
-- - Inactive profiles cannot access centers, reports, events, or other users' data.
-- - Direct client-side changes to roles, districts, centers, invitations, and audit logs are blocked.
-- - Administrative RPCs verify caller authentication and active State Admin at the database level.
-- - State Admins cannot deactivate their own account or revoke their own State Admin role.
-- - Prevents leaving the organization with zero active State Admins.
-- - Zero exposure or usage of the Supabase service_role key.
--
-- How to apply:
-- Run this script in the Supabase Dashboard SQL Editor.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. Add email column to public.profiles and backfill from auth.users
-- ------------------------------------------------------------------------------
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS email TEXT;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'auth' AND table_name = 'users') THEN
    UPDATE public.profiles p
    SET email = u.email
    FROM auth.users u
    WHERE p.id = u.id AND p.email IS NULL;
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_profiles_email ON public.profiles(lower(email));

-- ------------------------------------------------------------------------------
-- 1B. Modify public.profiles constraints for strict approval architecture
-- Drop default 'master_volunteer' and NOT NULL constraint so unapproved users
-- have role = NULL and is_active = false.
-- ------------------------------------------------------------------------------
ALTER TABLE public.profiles ALTER COLUMN role DROP DEFAULT;
ALTER TABLE public.profiles ALTER COLUMN role DROP NOT NULL;
ALTER TABLE public.profiles ALTER COLUMN is_active SET DEFAULT false;

ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS profiles_role_check;
ALTER TABLE public.profiles ADD CONSTRAINT profiles_role_check
  CHECK (role IS NULL OR role IN ('state_admin', 'district_coordinator', 'center_incharge', 'master_volunteer'));

-- ------------------------------------------------------------------------------
-- 2. Create coordinator_invitations table (Magic-link onboarding pre-approval)
-- ------------------------------------------------------------------------------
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

-- ------------------------------------------------------------------------------
-- 3. Create admin_audit_log table (Immutable security audit trail)
-- ------------------------------------------------------------------------------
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

-- ------------------------------------------------------------------------------
-- 4. Enable Row Level Security (RLS) on new tables
-- ------------------------------------------------------------------------------
ALTER TABLE public.coordinator_invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_audit_log ENABLE ROW LEVEL SECURITY;

-- 4.1 coordinator_invitations: ONLY active State Admins can SELECT
DROP POLICY IF EXISTS "coord_invitations_select_admin" ON public.coordinator_invitations;
CREATE POLICY "coord_invitations_select_admin" ON public.coordinator_invitations
  FOR SELECT
  TO authenticated
  USING (
    public.is_state_admin() AND public.current_user_is_active() = true
  );

-- Direct client modifications disabled: all operations managed through secure RPCs
DROP POLICY IF EXISTS "coord_invitations_insert_disabled" ON public.coordinator_invitations;
CREATE POLICY "coord_invitations_insert_disabled" ON public.coordinator_invitations
  FOR INSERT TO authenticated WITH CHECK (false);

DROP POLICY IF EXISTS "coord_invitations_update_disabled" ON public.coordinator_invitations;
CREATE POLICY "coord_invitations_update_disabled" ON public.coordinator_invitations
  FOR UPDATE TO authenticated USING (false);

DROP POLICY IF EXISTS "coord_invitations_delete_disabled" ON public.coordinator_invitations;
CREATE POLICY "coord_invitations_delete_disabled" ON public.coordinator_invitations
  FOR DELETE TO authenticated USING (false);

-- 4.2 admin_audit_log: ONLY active State Admins can SELECT. Logs are immutable.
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

-- ------------------------------------------------------------------------------
-- 5. RPC: admin_update_user_profile
-- What it does:
-- Validates caller permissions, prevents self-harm/lockout, validates role-district-center
-- rules, updates the target profile, and creates an audit log entry.
-- ------------------------------------------------------------------------------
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
  -- 1. Authenticate caller
  v_caller_id := auth.uid();
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  -- 2. Verify caller is an active State Admin at database level
  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Access denied: Only active State Administrators can update coordinator roles and profiles.';
  END IF;

  -- 3. Retrieve existing profile
  SELECT * INTO v_old_profile
  FROM public.profiles
  WHERE id = p_target_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user profile not found.';
  END IF;

  -- 4. Self-protection guards (State Admin cannot deactivate self or remove own admin role)
  IF p_target_user_id = v_caller_id THEN
    IF p_is_active = false THEN
      RAISE EXCEPTION 'Security error: You cannot deactivate your own State Administrator account.';
    END IF;

    IF p_role <> 'state_admin' THEN
      RAISE EXCEPTION 'Security error: You cannot revoke your own State Administrator role.';
    END IF;
  END IF;

  -- 5. Prevent leaving the organization with zero active State Admins
  IF v_old_profile.role = 'state_admin' AND (p_role <> 'state_admin' OR p_is_active = false) THEN
    SELECT COUNT(*) INTO v_active_admin_count
    FROM public.profiles
    WHERE role = 'state_admin' AND is_active = true AND id <> p_target_user_id;

    IF v_active_admin_count = 0 THEN
      RAISE EXCEPTION 'Security error: Cannot demote or deactivate the last remaining active State Administrator in Odisha.';
    END IF;
  END IF;

  -- 6. Validate role definitions
  IF p_role NOT IN ('state_admin', 'district_coordinator', 'center_incharge', 'master_volunteer') THEN
    RAISE EXCEPTION 'Invalid role: %', p_role;
  END IF;

  -- 7. Validate role relationships
  -- 7a. District Coordinators strictly require an assigned district
  IF p_role = 'district_coordinator' AND (p_assigned_district IS NULL OR trim(p_assigned_district) = '') THEN
    RAISE EXCEPTION 'Validation error: A District Coordinator must be assigned to an Odisha district.';
  END IF;

  -- 7b. Center In-charges strictly require an assigned Dhyana Kendra
  IF p_role = 'center_incharge' AND p_assigned_center_id IS NULL THEN
    RAISE EXCEPTION 'Validation error: A Center In-charge must be assigned to a specific Dhyana Kendra.';
  END IF;

  -- 7c. If center is assigned, verify center exists
  IF p_assigned_center_id IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM public.centers WHERE id = p_assigned_center_id) THEN
      RAISE EXCEPTION 'Validation error: The specified Dhyana Kendra does not exist.';
    END IF;
  END IF;

  -- 8. Determine specific audit action type
  IF v_old_profile.role IS DISTINCT FROM p_role THEN
    v_action_type := 'role_changed';
  ELSIF v_old_profile.is_active <> p_is_active THEN
    v_action_type := CASE WHEN p_is_active THEN 'user_activated' ELSE 'user_deactivated' END;
  ELSIF v_old_profile.assigned_district IS DISTINCT FROM p_assigned_district THEN
    v_action_type := 'district_reassigned';
  ELSIF v_old_profile.assigned_center_id IS DISTINCT FROM p_assigned_center_id THEN
    v_action_type := 'center_reassigned';
  END IF;

  -- 9. Perform the update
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

  -- 10. Record immutable audit log entry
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

-- ------------------------------------------------------------------------------
-- 6. RPC: admin_invite_coordinator
-- What it does:
-- Pre-approves a new coordinator with an appointed role and district/center.
-- Validates that the caller is an active State Admin.
-- If an unapproved user already signed up with this email (is_active = false),
-- activates them directly.
-- ------------------------------------------------------------------------------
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
  v_existing_profile public.profiles%ROWTYPE;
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

  -- Check if user is already an active member in profiles
  SELECT * INTO v_existing_profile
  FROM public.profiles
  WHERE lower(trim(email)) = v_clean_email AND is_active = true;

  IF FOUND THEN
    RAISE EXCEPTION 'User with email % is already an active coordinator. You can update their role directly from the Manage Users screen.', v_clean_email;
  END IF;

  -- Role relationship validation
  IF p_role = 'district_coordinator' AND (p_assigned_district IS NULL OR trim(p_assigned_district) = '') THEN
    RAISE EXCEPTION 'Validation error: A District Coordinator must be assigned to an Odisha district.';
  END IF;

  IF p_role = 'center_incharge' AND p_assigned_center_id IS NULL THEN
    RAISE EXCEPTION 'Validation error: A Center In-charge must be assigned to a specific Dhyana Kendra.';
  END IF;

  -- Insert or update pending invitation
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

  -- If conflict, update existing pending record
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
    WHERE lower(trim(email)) = v_clean_email AND status = 'pending'
    RETURNING * INTO v_invitation;
  END IF;

  -- If user already had an unapproved/inactive profile, activate it immediately
  UPDATE public.profiles
  SET
    full_name = trim(p_full_name),
    phone = nullif(trim(p_phone), ''),
    role = p_role,
    assigned_district = nullif(trim(p_assigned_district), ''),
    assigned_center_id = p_assigned_center_id,
    is_active = true,
    updated_at = now()
  WHERE lower(trim(email)) = v_clean_email AND is_active = false;

  -- Audit log entry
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

-- ------------------------------------------------------------------------------
-- 7. RPC: admin_revoke_invitation
-- What it does:
-- Cancels a pending invitation so it can no longer be claimed.
-- ------------------------------------------------------------------------------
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
    RAISE EXCEPTION 'Pending invitation not found or already claimed/revoked.';
  END IF;

  UPDATE public.coordinator_invitations
  SET
    status = 'revoked',
    updated_at = now()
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

-- ------------------------------------------------------------------------------
-- 8. RPC: claim_my_invitation
-- What it does:
-- Allows an authenticated user to claim an invitation matching their auth email.
-- If no pending invitation exists, returns their current inactive profile.
-- ------------------------------------------------------------------------------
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

-- ------------------------------------------------------------------------------
-- 9. STRICT NEW USER SIGN-UP TRIGGER: handle_new_user()
-- What it does:
-- 1. Checks if the signing-in email has a valid 'pending' invitation in coordinator_invitations.
-- 2. If valid invitation found:
--    - Assigns appointed role, district, and Kendra.
--    - Marks invitation as 'claimed' (cannot be reused).
--    - Logs audit trail entry.
--    - Activates profile (is_active = true).
-- 3. If NO valid pending invitation found:
--    - STRICT RULE:
--    - Does NOT create an active profile.
--    - Does NOT assign default 'master_volunteer' role.
--    - Does NOT grant access to app data.
--    - Inserts inactive placeholder profile: role = NULL, assigned_district = NULL,
--      assigned_center_id = NULL, is_active = false.
-- ------------------------------------------------------------------------------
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

-- ------------------------------------------------------------------------------
-- 10. HARDEN ROW LEVEL SECURITY POLICIES: Inactive profiles cannot access app data
-- ------------------------------------------------------------------------------

-- 10.1 PROFILES: User can read only own profile, or active admins/DCs can read scoped members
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

-- 10.2 CENTERS: Inactive accounts strictly denied access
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

-- 10.3 PRACHAR REPORTS: Inactive accounts strictly denied access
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

-- 10.4 EVENTS: Inactive accounts strictly denied access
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

-- 10.5 MATERIAL REQUESTS: Inactive accounts strictly denied access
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
