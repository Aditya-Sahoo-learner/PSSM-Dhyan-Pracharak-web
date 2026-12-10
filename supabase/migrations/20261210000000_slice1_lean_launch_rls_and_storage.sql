-- ==============================================================================
-- PSSM ODISHA DHYAN PRACHARAK — SLICE 1: LEAN LAUNCH CLEANUP, PUBLIC RLS & STORAGE
-- Migration: 20261210000000_slice1_lean_launch_rls_and_storage.sql
-- ==============================================================================
-- Safe on existing data: does NOT drop or modify rows in profiles, districts,
-- centers, events, prachar_reports, or admin_audit_log.
-- ==============================================================================

-- 1. DROP DECOMMISSIONED & DEFERRED (PHASE 2) TABLES & UNUSED RPCS
DROP TABLE IF EXISTS public.material_transactions CASCADE;
DROP TABLE IF EXISTS public.material_requests CASCADE;
DROP TABLE IF EXISTS public.material_stock CASCADE;
DROP TABLE IF EXISTS public.materials CASCADE;
DROP TABLE IF EXISTS public.public_interest_applications CASCADE;
DROP TABLE IF EXISTS public.coordinator_invitations CASCADE;
DROP TABLE IF EXISTS public.role_change_audit CASCADE;

DROP FUNCTION IF EXISTS public.admin_add_or_adjust_stock(UUID, TEXT, UUID, INTEGER, TEXT, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.admin_approve_material_request(UUID, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.admin_reject_material_request(UUID, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.user_cancel_material_request(UUID, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.dispatch_material_stock(UUID, TEXT, UUID, TEXT, UUID, INTEGER, UUID, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.confirm_material_receipt(UUID, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.submit_public_interest_application(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BOOLEAN, TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.admin_update_application_status(UUID, TEXT, TEXT, UUID) CASCADE;
DROP FUNCTION IF EXISTS public.admin_convert_application_to_invitation(UUID, TEXT, TEXT, UUID) CASCADE;
DROP FUNCTION IF EXISTS public.can_review_applications(TEXT) CASCADE;
DROP FUNCTION IF EXISTS public.admin_revoke_invitation(UUID) CASCADE;
DROP FUNCTION IF EXISTS public.admin_invite_coordinator(TEXT, TEXT, TEXT, TEXT, TEXT, UUID) CASCADE;
DROP FUNCTION IF EXISTS public.claim_my_invitation() CASCADE;

-- 2. PUBLIC (anon) + SCOPED READ POLICIES FOR CENTERS, EVENTS & PHOTOS
-- Note: `profiles` remains strictly `TO authenticated`, so personal phone numbers
-- and emails are never exposed to `anon` visitors.

DROP POLICY IF EXISTS "centers_select_policy" ON public.centers;
DROP POLICY IF EXISTS "centers_select_public_and_scoped" ON public.centers;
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

DROP POLICY IF EXISTS "events_select_policy" ON public.events;
DROP POLICY IF EXISTS "events_select_public_and_scoped" ON public.events;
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

DROP POLICY IF EXISTS "center_photos_select_policy" ON public.center_photos;
CREATE POLICY "center_photos_select_policy" ON public.center_photos
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.centers c
      WHERE c.id = center_id AND c.status = 'active'
    )
    OR public.can_view_center(center_id)
  );

DROP POLICY IF EXISTS "event_photos_select_policy" ON public.event_photos;
CREATE POLICY "event_photos_select_policy" ON public.event_photos
  FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.events e
      WHERE e.id = event_id AND e.status IN ('scheduled', 'ongoing', 'completed')
    )
    OR public.can_view_event(event_id)
  );

-- 3. DISTRICT LEAD AUTHORITY FOR CENTRE IN-CHARGE APPROVAL & ASSIGNMENT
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
  v_caller_id UUID := (SELECT auth.uid());
  v_is_admin BOOLEAN;
  v_is_dl BOOLEAN;
  v_caller_district TEXT;
  v_target public.profiles%ROWTYPE;
  v_final_role TEXT;
  v_final_district TEXT;
  v_final_center UUID;
  v_member_id TEXT;
BEGIN
  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Active account required.';
  END IF;

  v_is_admin := public.is_state_admin();
  v_is_dl := (public.current_user_role() = 'district_coordinator');
  v_caller_district := public.current_user_district();

  IF NOT v_is_admin AND NOT v_is_dl THEN
    RAISE EXCEPTION 'Unauthorized: Only State Admins or District Leads may approve users.';
  END IF;

  SELECT * INTO v_target FROM public.profiles WHERE id = p_target_user_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user not found.';
  END IF;

  v_final_role := COALESCE(NULLIF(trim(p_role), ''), v_target.requested_role, v_target.role, 'master_volunteer');
  v_final_district := COALESCE(NULLIF(trim(p_assigned_district), ''), v_target.assigned_district);
  v_final_center := COALESCE(p_assigned_center_id, v_target.assigned_center_id);

  -- District Leads can ONLY approve Centre In-charges within their own assigned_district
  IF NOT v_is_admin THEN
    IF v_final_role <> 'center_incharge' THEN
      RAISE EXCEPTION 'Unauthorized: District Leads can only approve Centre In-charges.';
    END IF;
    IF v_caller_district IS NULL OR v_final_district IS NULL OR lower(trim(v_final_district)) <> lower(trim(v_caller_district)) THEN
      RAISE EXCEPTION 'Unauthorized: You can only approve Centre In-charges in your own district (%).', COALESCE(v_caller_district, 'unassigned');
    END IF;
  END IF;

  v_member_id := COALESCE(NULLIF(v_target.member_id, ''), public.generate_member_id());
  PERFORM set_config('app.trusted_auth_rpc', 'true', true);

  UPDATE public.profiles
  SET role = v_final_role,
      assigned_district = v_final_district,
      assigned_center_id = v_final_center,
      account_status = 'ACTIVE',
      is_active = true,
      member_id = v_member_id,
      approved_by = v_caller_id,
      approved_at = now(),
      updated_at = now()
  WHERE id = p_target_user_id;

  INSERT INTO public.admin_audit_log (actor_id, target_user_id, action_type, old_values, new_values, notes)
  VALUES (
    v_caller_id, p_target_user_id, 'user_approved',
    jsonb_build_object('role', v_target.role, 'account_status', v_target.account_status),
    jsonb_build_object('role', v_final_role, 'account_status', 'ACTIVE', 'district', v_final_district, 'center_id', v_final_center, 'member_id', v_member_id),
    CASE WHEN v_is_admin THEN 'Approved by State Admin' ELSE 'Approved by District Lead' END
  );

  RETURN jsonb_build_object('success', true, 'member_id', v_member_id, 'role', v_final_role);
END;
$$;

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
  v_caller_id UUID := (SELECT auth.uid());
  v_is_admin BOOLEAN;
  v_is_dl BOOLEAN;
  v_caller_district TEXT;
  v_center public.centers%ROWTYPE;
  v_incharge public.profiles%ROWTYPE;
BEGIN
  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Active account required.';
  END IF;

  v_is_admin := public.is_state_admin();
  v_is_dl := (public.current_user_role() = 'district_coordinator');
  v_caller_district := public.current_user_district();

  SELECT * INTO v_center FROM public.centers WHERE id = p_center_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Dhyana Kendra not found.';
  END IF;

  IF NOT v_is_admin THEN
    IF NOT v_is_dl OR v_caller_district IS NULL OR lower(trim(v_center.district)) <> lower(trim(v_caller_district)) THEN
      RAISE EXCEPTION 'Unauthorized: Only State Admins or the District Lead for % may assign in-charges.', v_center.district;
    END IF;
  END IF;

  SELECT * INTO v_incharge FROM public.profiles WHERE id = p_incharge_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user profile not found.';
  END IF;

  -- Mark previous primary assignment ended if different, keep co-incharge history clean
  UPDATE public.center_assignments
  SET is_active = false, ended_at = now()
  WHERE center_id = p_center_id AND incharge_id = p_incharge_id AND is_active = true;

  INSERT INTO public.center_assignments (center_id, incharge_id, assigned_by, is_active, notes)
  VALUES (p_center_id, p_incharge_id, v_caller_id, true, p_notes);

  UPDATE public.centers
  SET incharge_id = p_incharge_id,
      updated_at = now()
  WHERE id = p_center_id;

  PERFORM set_config('app.trusted_auth_rpc', 'true', true);
  UPDATE public.profiles
  SET role = COALESCE(NULLIF(role, ''), 'center_incharge'),
      assigned_district = COALESCE(assigned_district, v_center.district),
      assigned_center_id = p_center_id,
      account_status = 'ACTIVE',
      is_active = true,
      updated_at = now()
  WHERE id = p_incharge_id;

  INSERT INTO public.admin_audit_log (actor_id, target_user_id, action_type, new_values, notes)
  VALUES (
    v_caller_id, p_incharge_id, 'center_incharge_assigned',
    jsonb_build_object('center_id', p_center_id, 'center_name', v_center.name, 'district', v_center.district),
    COALESCE(p_notes, 'Centre In-charge assigned')
  );

  RETURN jsonb_build_object('success', true, 'center_id', p_center_id, 'incharge_id', p_incharge_id);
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
  v_caller_id UUID := (SELECT auth.uid());
  v_is_admin BOOLEAN;
  v_is_dl BOOLEAN;
  v_caller_district TEXT;
  v_center public.centers%ROWTYPE;
  v_old_incharge UUID;
BEGIN
  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Active account required.';
  END IF;

  v_is_admin := public.is_state_admin();
  v_is_dl := (public.current_user_role() = 'district_coordinator');
  v_caller_district := public.current_user_district();

  SELECT * INTO v_center FROM public.centers WHERE id = p_center_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Dhyana Kendra not found.';
  END IF;

  IF NOT v_is_admin THEN
    IF NOT v_is_dl OR v_caller_district IS NULL OR lower(trim(v_center.district)) <> lower(trim(v_caller_district)) THEN
      RAISE EXCEPTION 'Unauthorized: Only State Admins or the District Lead for % may remove in-charges.', v_center.district;
    END IF;
  END IF;

  v_old_incharge := v_center.incharge_id;

  UPDATE public.center_assignments
  SET is_active = false, ended_at = now(), notes = COALESCE(p_reason, notes)
  WHERE center_id = p_center_id AND is_active = true;

  UPDATE public.centers
  SET incharge_id = NULL,
      updated_at = now()
  WHERE id = p_center_id;

  IF v_old_incharge IS NOT NULL THEN
    PERFORM set_config('app.trusted_auth_rpc', 'true', true);
    UPDATE public.profiles
    SET assigned_center_id = NULL,
        updated_at = now()
    WHERE id = v_old_incharge AND assigned_center_id = p_center_id;
  END IF;

  INSERT INTO public.admin_audit_log (actor_id, target_user_id, action_type, old_values, notes)
  VALUES (
    v_caller_id, v_old_incharge, 'center_incharge_removed',
    jsonb_build_object('center_id', p_center_id, 'center_name', v_center.name),
    COALESCE(p_reason, 'Centre In-charge removed')
  );

  RETURN jsonb_build_object('success', true, 'center_id', p_center_id);
END;
$$;

-- 4. STORAGE BUCKETS (2 MB CAP) & MISSING RLS POLICIES FOR center-photos & event-photos
UPDATE storage.buckets
SET file_size_limit = 2097152 -- 2 MB
WHERE id IN ('center-photos', 'event-photos', 'prachar-photos', 'profile-photos');

-- center-photos policies
DROP POLICY IF EXISTS "storage_read_center_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_upload_center_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_update_center_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_delete_center_photos" ON storage.objects;

CREATE POLICY "storage_read_center_photos" ON storage.objects
  FOR SELECT
  USING (
    bucket_id = 'center-photos'
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND (
      EXISTS (
        SELECT 1 FROM public.centers c
        WHERE c.id = (split_part(name, '/', 1))::uuid AND c.status = 'active'
      )
      OR public.can_view_center((split_part(name, '/', 1))::uuid)
    )
  );

CREATE POLICY "storage_upload_center_photos" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'center-photos'
    AND public.current_user_is_active()
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_center((split_part(name, '/', 1))::uuid)
  );

CREATE POLICY "storage_update_center_photos" ON storage.objects
  FOR UPDATE TO authenticated
  USING (
    bucket_id = 'center-photos'
    AND public.current_user_is_active()
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_center((split_part(name, '/', 1))::uuid)
  )
  WITH CHECK (
    bucket_id = 'center-photos'
    AND public.current_user_is_active()
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_center((split_part(name, '/', 1))::uuid)
  );

CREATE POLICY "storage_delete_center_photos" ON storage.objects
  FOR DELETE TO authenticated
  USING (
    bucket_id = 'center-photos'
    AND public.current_user_is_active()
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_center((split_part(name, '/', 1))::uuid)
  );

-- event-photos policies
DROP POLICY IF EXISTS "storage_read_event_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_upload_event_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_update_event_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_delete_event_photos" ON storage.objects;

CREATE POLICY "storage_read_event_photos" ON storage.objects
  FOR SELECT
  USING (
    bucket_id = 'event-photos'
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND (
      EXISTS (
        SELECT 1 FROM public.events e
        WHERE e.id = (split_part(name, '/', 1))::uuid AND e.status IN ('scheduled', 'ongoing', 'completed')
      )
      OR public.can_view_event((split_part(name, '/', 1))::uuid)
    )
  );

CREATE POLICY "storage_upload_event_photos" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'event-photos'
    AND public.current_user_is_active()
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_event((split_part(name, '/', 1))::uuid)
  );

CREATE POLICY "storage_update_event_photos" ON storage.objects
  FOR UPDATE TO authenticated
  USING (
    bucket_id = 'event-photos'
    AND public.current_user_is_active()
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_event((split_part(name, '/', 1))::uuid)
  )
  WITH CHECK (
    bucket_id = 'event-photos'
    AND public.current_user_is_active()
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_event((split_part(name, '/', 1))::uuid)
  );

CREATE POLICY "storage_delete_event_photos" ON storage.objects
  FOR DELETE TO authenticated
  USING (
    bucket_id = 'event-photos'
    AND public.current_user_is_active()
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_event((split_part(name, '/', 1))::uuid)
  );

-- 5. RELOAD POSTGREST SCHEMA CACHE
NOTIFY pgrst, 'reload schema';
