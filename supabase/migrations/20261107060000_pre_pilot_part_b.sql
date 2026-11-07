-- ==============================================================================
-- PSSM ODISHA DHYAN PRACHARAK - PRE-PILOT PART B
-- ==============================================================================
-- Migration: 20261107060000_pre_pilot_part_b.sql
--
-- What this migration does:
-- 1. Creates private Supabase Storage bucket 'profile-photos' (5 MB limit, image types only).
-- 2. Enforces strict storage path format: {user_id}/avatar.{ext} (where ext IN jpg, jpeg, png, webp).
-- 3. Storage RLS Policies on storage.objects:
--    - INSERT (Upload): User can upload only to their own {auth.uid()}/avatar.{ext} path.
--    - UPDATE (Replace): User can replace only their own {auth.uid()}/avatar.{ext} path.
--    - DELETE (Remove): User can delete only their own {auth.uid()}/avatar.{ext} path.
--    - SELECT (Read):
--        * Active users can read their own photo.
--        * State Admin can read all profile photos statewide.
--        * District Coordinator can read only photos of members in their assigned district.
--        * No one else (Volunteers, Center In-charges for other centers/districts, public) can read others' photos.
--        * Anonymous/public access is completely blocked.
-- 4. Database Trigger Integrity:
--    - Updates guard_profile_updates() on public.profiles:
--        * Blocks any direct update to photo_path pointing to another user's folder.
--        * Enforces format: {user_id}/avatar.{ext}.
-- 5. Secure RPC Functions:
--    - public.update_my_profile_photo(p_photo_path TEXT)
--        * Atomic update/removal of photo_path for the authenticated active user.
--        * Verifies caller identity and validates path format before setting.
--    - Updates public.update_my_profile to accept optional p_photo_path.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. Private Storage Bucket: 'profile-photos'
-- ------------------------------------------------------------------------------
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

-- ------------------------------------------------------------------------------
-- 2. Drop legacy / previous storage policies on 'profile-photos'
-- ------------------------------------------------------------------------------
DROP POLICY IF EXISTS "storage_upload_profile_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_read_profile_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_update_profile_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_delete_profile_photos" ON storage.objects;

-- ------------------------------------------------------------------------------
-- 3. Storage Policies on storage.objects
-- ------------------------------------------------------------------------------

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
-- State Admin: statewide access
-- Own photo: author access
-- District Coordinator: only members in assigned district
CREATE POLICY "storage_read_profile_photos" ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'profile-photos'
    AND public.current_user_is_active() = true
    AND (
      -- 1. State Admin statewide access
      public.is_state_admin()

      -- 2. Own photo
      OR (auth.uid())::text = split_part(name, '/', 1)

      -- 3. District Coordinator: users in same assigned district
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

-- ------------------------------------------------------------------------------
-- 4. Guard Profile Updates Trigger: Enforce photo_path Integrity
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.guard_profile_updates()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  -- 1. Universal Immutability: Member ID cannot be modified once set
  IF OLD.member_id IS NOT NULL AND NEW.member_id IS DISTINCT FROM OLD.member_id THEN
    RAISE EXCEPTION 'Access denied: Member ID is immutable and cannot be modified.';
  END IF;

  -- 2. Non-admin restrictions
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

    -- Prevent self-activation or tampering with active status
    IF NEW.is_active IS DISTINCT FROM OLD.is_active THEN
      RAISE EXCEPTION 'Access denied: You cannot change your account active status.';
    END IF;

    -- Prevent manual setting of member_id
    IF NEW.member_id IS DISTINCT FROM OLD.member_id THEN
      RAISE EXCEPTION 'Access denied: Member ID can only be generated by the system.';
    END IF;

    -- Deactivated accounts cannot edit anything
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

-- ------------------------------------------------------------------------------
-- 5. Secure Profile Photo RPCs
-- ------------------------------------------------------------------------------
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

-- Explicitly drop the obsolete overload(s) from Part A to avoid 42725 function ambiguity
DROP FUNCTION IF EXISTS public.update_my_profile(TEXT, TEXT, TEXT, TEXT, TEXT);
DROP FUNCTION IF EXISTS public.update_my_profile(TEXT, TEXT);

-- Update update_my_profile to also accept optional p_photo_path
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

REVOKE ALL ON FUNCTION public.update_my_profile(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_my_profile(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO authenticated;

