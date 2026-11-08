-- ==============================================================================
-- PSSM ODISHA DHYAN PRACHARAK - PRE-PILOT PART C
-- ==============================================================================
-- Migration: 20261108070000_pre_pilot_part_c.sql
--
-- What this migration does:
-- 1. Creates private Supabase Storage buckets:
--    - 'center-photos' (5 MB limit, JPG/PNG/WebP only)
--    - 'event-photos' (5 MB limit, JPG/PNG/WebP only)
-- 2. Creates tables:
--    - public.center_photos (center_id, storage_path, is_primary, sort_order, uploaded_by, created_at)
--    - public.event_photos (event_id, storage_path, is_primary, sort_order, uploaded_by, created_at)
-- 3. Database Constraints & Triggers for Photo Limits:
--    - Centers: 1 primary + up to 5 more (total max 6 photos per center)
--    - Events: 1 banner + up to 8 more (total max 9 photos per event)
-- 4. Role-Scoped Permission Helpers:
--    - public.can_view_center(UUID), public.can_edit_center(UUID)
--    - public.can_view_event(UUID), public.can_edit_event(UUID)
-- 5. Storage RLS Policies:
--    - 'center-photos':
--        * Path format: {center_id}/{uuid}.{ext}
--        * Upload/Update/Delete: State Admin (all), District Coordinator (their district), Center In-charge (own center)
--        * Read: Anyone who can view the center
--    - 'event-photos':
--        * Path format: {event_id}/{uuid}.{ext}
--        * Upload/Update/Delete: Users who can edit that event (State Admin, DC in district, Organizer)
--        * Read: Anyone who can view the event
-- 6. Secure RPC Functions (Writes ONLY through RPCs):
--    - public.add_center_photo, public.delete_center_photo, public.set_center_primary_photo
--    - public.add_event_photo, public.delete_event_photo, public.set_event_primary_photo
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. Private Storage Buckets: 'center-photos' and 'event-photos'
-- ------------------------------------------------------------------------------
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

-- ------------------------------------------------------------------------------
-- 2. Tables: center_photos and event_photos
-- ------------------------------------------------------------------------------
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

-- ------------------------------------------------------------------------------
-- 3. Photo Limit Integrity Triggers
-- ------------------------------------------------------------------------------
-- Centers: 1 primary + up to 5 additional (max 6 photos total per center)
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

-- Events: 1 banner + up to 8 additional (max 9 photos total per event)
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

-- ------------------------------------------------------------------------------
-- 4. Role-Scoped Permission Helper Functions
-- ------------------------------------------------------------------------------
-- Checks whether current user can view a given center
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

  -- District Coordinator: center in assigned district
  IF v_role = 'district_coordinator' AND v_district IS NOT NULL THEN
    RETURN EXISTS (
      SELECT 1 FROM public.centers c
      WHERE c.id = p_center_id AND c.district = v_district
    );
  END IF;

  -- Center In-Charge: assigned center or incharge_id matches
  IF v_role = 'center_incharge' THEN
    RETURN EXISTS (
      SELECT 1 FROM public.centers c
      WHERE c.id = p_center_id AND (c.id = v_center_id OR c.incharge_id = (SELECT auth.uid()))
    );
  END IF;

  -- Master / Volunteer: assigned center OR assigned district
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

-- Checks whether current user can edit a given center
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

  -- District Coordinator: center in assigned district
  IF v_role = 'district_coordinator' AND v_district IS NOT NULL THEN
    RETURN EXISTS (
      SELECT 1 FROM public.centers c
      WHERE c.id = p_center_id AND c.district = v_district
    );
  END IF;

  -- Center In-Charge: their own center
  IF v_role = 'center_incharge' THEN
    RETURN EXISTS (
      SELECT 1 FROM public.centers c
      WHERE c.id = p_center_id AND (c.id = v_center_id OR c.incharge_id = (SELECT auth.uid()))
    );
  END IF;

  -- Master / Volunteers cannot edit centers
  RETURN false;
END;
$$;

-- Checks whether current user can view a given event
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

-- Checks whether current user can edit a given event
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

  -- District Coordinator: events in assigned district
  IF v_role = 'district_coordinator' AND v_district IS NOT NULL THEN
    RETURN EXISTS (
      SELECT 1 FROM public.events e
      WHERE e.id = p_event_id AND e.district = v_district
    );
  END IF;

  -- Organizer can edit their own event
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

-- ------------------------------------------------------------------------------
-- 5. Row Level Security on center_photos and event_photos
-- ------------------------------------------------------------------------------
ALTER TABLE public.center_photos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_photos ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "center_photos_select_policy" ON public.center_photos;
CREATE POLICY "center_photos_select_policy" ON public.center_photos
  FOR SELECT
  TO authenticated
  USING (public.can_view_center(center_id));

-- Direct table INSERT/UPDATE/DELETE is disallowed; writes occur via secure RPCs only.
DROP POLICY IF EXISTS "center_photos_insert_policy" ON public.center_photos;
DROP POLICY IF EXISTS "center_photos_update_policy" ON public.center_photos;
DROP POLICY IF EXISTS "center_photos_delete_policy" ON public.center_photos;

DROP POLICY IF EXISTS "event_photos_select_policy" ON public.event_photos;
CREATE POLICY "event_photos_select_policy" ON public.event_photos
  FOR SELECT
  TO authenticated
  USING (public.can_view_event(event_id));

-- Direct table INSERT/UPDATE/DELETE is disallowed; writes occur via secure RPCs only.
DROP POLICY IF EXISTS "event_photos_insert_policy" ON public.event_photos;
DROP POLICY IF EXISTS "event_photos_update_policy" ON public.event_photos;
DROP POLICY IF EXISTS "event_photos_delete_policy" ON public.event_photos;

-- ------------------------------------------------------------------------------
-- 6. Storage RLS Policies on storage.objects
-- ------------------------------------------------------------------------------
-- Center Photos:
DROP POLICY IF EXISTS "storage_upload_center_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_update_center_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_delete_center_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_read_center_photos" ON storage.objects;

-- Upload (INSERT):
CREATE POLICY "storage_upload_center_photos" ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'center-photos'
    AND public.current_user_is_active() = true
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_center((split_part(name, '/', 1))::uuid)
  );

-- Replace (UPDATE):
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

-- Delete (DELETE):
CREATE POLICY "storage_delete_center_photos" ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'center-photos'
    AND public.current_user_is_active() = true
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_center((split_part(name, '/', 1))::uuid)
  );

-- Read (SELECT): Anyone who can view the center
CREATE POLICY "storage_read_center_photos" ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'center-photos'
    AND public.current_user_is_active() = true
    AND public.can_view_center((split_part(name, '/', 1))::uuid)
  );

-- Event Photos:
DROP POLICY IF EXISTS "storage_upload_event_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_update_event_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_delete_event_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_read_event_photos" ON storage.objects;

-- Upload (INSERT):
CREATE POLICY "storage_upload_event_photos" ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'event-photos'
    AND public.current_user_is_active() = true
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_event((split_part(name, '/', 1))::uuid)
  );

-- Replace (UPDATE):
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

-- Delete (DELETE):
CREATE POLICY "storage_delete_event_photos" ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'event-photos'
    AND public.current_user_is_active() = true
    AND name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND public.can_edit_event((split_part(name, '/', 1))::uuid)
  );

-- Read (SELECT): Anyone who can view the event
CREATE POLICY "storage_read_event_photos" ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'event-photos'
    AND public.current_user_is_active() = true
    AND public.can_view_event((split_part(name, '/', 1))::uuid)
  );

-- ------------------------------------------------------------------------------
-- 7. Secure RPC Functions: Centers
-- ------------------------------------------------------------------------------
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

  -- Verify max photos limit (max 6)
  SELECT count(*) INTO v_existing_count FROM public.center_photos WHERE center_id = p_center_id;
  IF v_existing_count >= 6 THEN
    RAISE EXCEPTION 'Photo limit exceeded: A center can have at most 6 photos (1 primary + 5 additional).';
  END IF;

  -- If this photo is designated primary or is the first photo, clear primary on previous photos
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

  -- Update legacy center photo_url if primary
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

  -- If the deleted photo was primary, promote the next available photo if one exists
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

-- ------------------------------------------------------------------------------
-- 8. Secure RPC Functions: Events
-- ------------------------------------------------------------------------------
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

  -- Verify max photos limit (max 9: 1 banner + 8 additional)
  SELECT count(*) INTO v_existing_count FROM public.event_photos WHERE event_id = p_event_id;
  IF v_existing_count >= 9 THEN
    RAISE EXCEPTION 'Photo limit exceeded: An event can have at most 9 photos (1 banner + 8 additional).';
  END IF;

  -- If this photo is designated primary or is the first photo, clear primary on previous photos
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

  -- If the deleted photo was primary, promote the next available photo if one exists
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

