-- ==============================================================================
-- PSSM ODISHA — ALLOW ANON PHOTO GALLERY READS VIA can_view_center / can_view_event
-- Migration: 20261211010000_fix_anon_can_view_photos.sql
-- ==============================================================================
-- Fixes `42501: permission denied for function can_view_center` when unauthenticated
-- visitors (`anon`) view active Kendra or published Event photo galleries.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.can_view_center(p_center_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_role TEXT;
  v_district TEXT;
  v_center_id UUID;
BEGIN
  -- Public visitors (`anon`) and all users can view active Kendras
  IF EXISTS (
    SELECT 1 FROM public.centers c
    WHERE c.id = p_center_id AND c.status = 'active'
  ) THEN
    RETURN true;
  END IF;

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

CREATE OR REPLACE FUNCTION public.can_view_event(p_event_id UUID)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_district TEXT;
BEGIN
  -- Public visitors (`anon`) and all users can view published events
  IF EXISTS (
    SELECT 1 FROM public.events e
    WHERE e.id = p_event_id AND e.status IN ('scheduled', 'ongoing', 'completed')
  ) THEN
    RETURN true;
  END IF;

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

REVOKE ALL ON FUNCTION public.can_view_center(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.can_view_center(UUID) TO anon, authenticated;

REVOKE ALL ON FUNCTION public.can_view_event(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.can_view_event(UUID) TO anon, authenticated;

NOTIFY pgrst, 'reload schema';
