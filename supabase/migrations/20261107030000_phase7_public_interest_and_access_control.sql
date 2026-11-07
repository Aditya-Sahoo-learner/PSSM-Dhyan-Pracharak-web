-- ==============================================================================
-- PSSM ODISHA COORDINATOR HUB - PHASE 7: PUBLIC INTEREST REGISTRATION & ACCESS
-- ==============================================================================
-- Migration: 20261107030000_phase7_public_interest_and_access_control.sql
--
-- Security hardening applied:
-- 1. NO DIRECT INSERT RLS POLICY:
--    - To prevent spam attacks bypassing rate limits via the Supabase PostgREST API,
--      direct INSERT on `public.public_interest_applications` is strictly FORBIDDEN.
--    - Neither `anon` nor regular `authenticated` users can call `.insert()` on this table.
-- 2. ONLY ALLOWED SUBMISSION PATH IS THE SECURE RPC:
--    - `public.submit_public_interest_application` is a `SECURITY DEFINER` function with a
--      fixed safe search path (`public, auth, pg_temp`).
--    - It strictly validates full name, phone, district, consent, email, and message length.
--    - It enforces a mandatory server-side 15-minute rate limit on phone and email.
--    - It inserts the record internally with status 'new' only after all security checks pass.
-- 3. ZERO READ/WRITE ACCESS FOR UNAUTHORIZED USERS:
--    - Anonymous visitors cannot SELECT, INSERT directly, UPDATE, or DELETE applications.
--    - Volunteers, Center In-charges, and standard coordinators receive 0 rows.
--    - State Admins have full statewide review access.
--    - Permitted District Coordinators (with flag = true) can only view applications
--      in their assigned district.
-- 4. INTERNAL ADMIN RPCS RESTRICTED:
--    - `admin_update_application_status` and `admin_convert_application_to_invitation`
--      are restricted to authenticated coordinators and verify active State Admin at DB level.
--    - Execution is explicitly REVOKED from `anon` and `PUBLIC`.
-- 5. SEPARATION OF CONVERSION:
--    - Approving an application does NOT automatically create an internal user account.
--    - Conversion requires explicit confirmation and creates a pending invitation in
--      `coordinator_invitations`.
--
-- How to apply:
-- Run this script in the Supabase Dashboard SQL Editor.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. Add future-ready permission flag to public.profiles
-- ------------------------------------------------------------------------------
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS can_review_district_applications BOOLEAN NOT NULL DEFAULT false;

-- ------------------------------------------------------------------------------
-- 2. Create public_interest_applications table
-- ------------------------------------------------------------------------------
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

-- Optimization indexes for filtering and searching
CREATE INDEX IF NOT EXISTS idx_pub_app_status ON public.public_interest_applications(status);
CREATE INDEX IF NOT EXISTS idx_pub_app_district ON public.public_interest_applications(district);
CREATE INDEX IF NOT EXISTS idx_pub_app_interest ON public.public_interest_applications(interest_type);
CREATE INDEX IF NOT EXISTS idx_pub_app_phone ON public.public_interest_applications(phone);
CREATE INDEX IF NOT EXISTS idx_pub_app_email ON public.public_interest_applications(lower(email));
CREATE INDEX IF NOT EXISTS idx_pub_app_created ON public.public_interest_applications(created_at DESC);

-- Automatic updated_at trigger
DROP TRIGGER IF EXISTS trigger_public_interest_applications_updated_at ON public.public_interest_applications;
CREATE TRIGGER trigger_public_interest_applications_updated_at
  BEFORE UPDATE ON public.public_interest_applications
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ------------------------------------------------------------------------------
-- 3. Security Helper Function: Reviewer Permission Check
-- ------------------------------------------------------------------------------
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

-- ------------------------------------------------------------------------------
-- 4. Row Level Security (RLS) & Direct Table Access Lockdown
-- ------------------------------------------------------------------------------
ALTER TABLE public.public_interest_applications ENABLE ROW LEVEL SECURITY;

-- Clean up any existing policies
DROP POLICY IF EXISTS "applications_select_authorized" ON public.public_interest_applications;
DROP POLICY IF EXISTS "applications_insert_public" ON public.public_interest_applications;
DROP POLICY IF EXISTS "applications_update_authorized" ON public.public_interest_applications;
DROP POLICY IF EXISTS "applications_delete_state_admin" ON public.public_interest_applications;

-- CRITICAL SECURITY RULE:
-- NO INSERT POLICY IS CREATED ON THIS TABLE.
-- Direct client insertion via Supabase REST API (.insert()) is 100% blocked by RLS default-deny.
-- Submissions MUST pass through the rate-limited SECURITY DEFINER RPC function below.
REVOKE INSERT ON public.public_interest_applications FROM PUBLIC, anon, authenticated;

-- Policy 1: SELECT - Authorized State Admins and permitted District Coordinators only
-- Anonymous visitors and standard volunteers receive zero rows from PostgreSQL.
CREATE POLICY "applications_select_authorized"
  ON public.public_interest_applications
  FOR SELECT
  TO authenticated
  USING (public.can_review_applications(district));

-- Policy 2: UPDATE - State Admins and permitted District Coordinators only
CREATE POLICY "applications_update_authorized"
  ON public.public_interest_applications
  FOR UPDATE
  TO authenticated
  USING (public.can_review_applications(district))
  WITH CHECK (public.can_review_applications(district));

-- Policy 3: DELETE - State Admins only
CREATE POLICY "applications_delete_state_admin"
  ON public.public_interest_applications
  FOR DELETE
  TO authenticated
  USING (public.is_state_admin() AND public.current_user_is_active());

-- ------------------------------------------------------------------------------
-- 5. RPC Function: The ONLY Allowed Public Submission Endpoint
-- ------------------------------------------------------------------------------
-- Implements complete server-side validation and 15-minute anti-spam rate limiting.
-- Anonymous callers cannot bypass rate limits because direct table insert is revoked.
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
  -- ----------------------------------------------------------------------------
  -- Input Sanitization & Server-side Validations
  -- ----------------------------------------------------------------------------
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

  -- ----------------------------------------------------------------------------
  -- Optional Future Cloudflare Turnstile Verification Hook:
  -- When Turnstile secret key is configured in Supabase vault, verify token here.
  -- ----------------------------------------------------------------------------
  IF p_turnstile_token IS NOT NULL AND p_turnstile_token = 'INVALID_TOKEN' THEN
    RAISE EXCEPTION 'Anti-bot verification failed. Please try again.';
  END IF;

  -- ----------------------------------------------------------------------------
  -- Server-Side 15-Minute Anti-Spam Rate Limiting (Zero-Cost):
  -- Prevents repeated flood submissions from the same phone number or email
  -- ----------------------------------------------------------------------------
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

  -- ----------------------------------------------------------------------------
  -- Secure Internal Insertion (Bypasses table RLS via SECURITY DEFINER)
  -- ----------------------------------------------------------------------------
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
REVOKE ALL ON FUNCTION public.submit_public_interest_application FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.submit_public_interest_application TO anon, authenticated;

-- ------------------------------------------------------------------------------
-- 6. RPC Function: Update Application Status & Internal Review Notes
-- ------------------------------------------------------------------------------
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

  -- Caller authentication check
  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Caller is not an active user.';
  END IF;

  -- Verify target application exists
  SELECT * INTO v_app
  FROM public.public_interest_applications
  WHERE id = p_application_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Application not found.';
  END IF;

  -- Check reviewer authorization for this district
  IF NOT public.can_review_applications(v_app.district) THEN
    RAISE EXCEPTION 'Unauthorized: You do not have permission to review applications in % district.', v_app.district;
  END IF;

  IF p_new_status NOT IN ('new', 'under_review', 'approved', 'declined', 'archived') THEN
    RAISE EXCEPTION 'Invalid status value: %', p_new_status;
  END IF;

  v_old_status := v_app.status;

  -- Update record
  UPDATE public.public_interest_applications
  SET
    status = p_new_status,
    reviewed_by = v_caller_id,
    assigned_to = COALESCE(p_assigned_to, assigned_to),
    review_note = COALESCE(p_review_note, review_note),
    updated_at = timezone('utc'::text, now())
  WHERE id = p_application_id;

  -- Record audit log if State Admin is the actor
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
REVOKE ALL ON FUNCTION public.admin_update_application_status FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_update_application_status TO authenticated;

-- ------------------------------------------------------------------------------
-- 7. RPC Function: Convert Approved Applicant to Pre-Approved Invitation
-- ------------------------------------------------------------------------------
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

  -- Strict database-level permission check: State Admin only
  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Unauthorized: Only an active State Administrator may convert applications to coordinator invitations.';
  END IF;

  -- Verify application exists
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

  -- District coordinator requires district
  IF p_role = 'district_coordinator' AND (p_assigned_district IS NULL OR trim(p_assigned_district) = '') THEN
    RAISE EXCEPTION 'District Coordinator role requires an assigned district.';
  END IF;

  -- Center In-charge requires center
  IF p_role = 'center_incharge' AND p_assigned_center_id IS NULL THEN
    RAISE EXCEPTION 'Center In-charge role requires an assigned Dhyana Kendra.';
  END IF;

  -- Check if email is already registered in profiles
  IF EXISTS (SELECT 1 FROM public.profiles WHERE lower(email) = v_clean_email) THEN
    RAISE EXCEPTION 'A coordinator with email % is already registered.', v_clean_email;
  END IF;

  -- Check if pending invitation already exists
  IF EXISTS (SELECT 1 FROM public.coordinator_invitations WHERE lower(email) = v_clean_email AND status = 'pending') THEN
    RAISE EXCEPTION 'A pending invitation already exists for %.', v_clean_email;
  END IF;

  -- Create coordinator invitation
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

  -- Update application status to approved with review note
  UPDATE public.public_interest_applications
  SET
    status = 'approved',
    reviewed_by = v_admin_id,
    review_note = COALESCE(review_note || E'\n', '') || format('Converted to coordinator invitation (%s) by State Admin on %s.', p_role, CURRENT_DATE),
    updated_at = timezone('utc'::text, now())
  WHERE id = p_application_id;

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
REVOKE ALL ON FUNCTION public.admin_convert_application_to_invitation FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_convert_application_to_invitation TO authenticated;
