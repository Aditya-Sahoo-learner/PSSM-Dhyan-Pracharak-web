-- ==============================================================================
-- PSSM ODISHA COORDINATOR HUB - PHASE 5 STORAGE SECURITY POLICIES
-- ==============================================================================
-- Migration: 20261107000000_phase5_storage_policies.sql
--
-- What this file does:
-- Tightens and hardens Row Level Security (RLS) on Supabase private storage for
-- field meditation prachar photo uploads.
--
-- Security rules enforced:
-- 1. Bucket 'prachar-photos' is strictly private (public = false).
-- 2. Upload path format enforced: <auth.uid()>/<report-id>/<photo-name>.webp
-- 3. Authors can upload and edit photos ONLY for their own reports while in
--    'draft' or 'needs_correction' status.
-- 4. Authors can view their own report photos.
-- 5. State Admins can view all report photos across all 30 districts for review.
-- 6. State Admins CANNOT delete or replace photos (preserving field evidence integrity).
-- 7. District Coordinators can view photos ONLY for reports located within their
--    assigned district.
-- 8. Anonymous / unauthenticated access is completely blocked (returns 403 Forbidden).
--
-- How to apply:
-- Run this script in the Supabase Dashboard SQL Editor.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. Ensure 'prachar-photos' bucket is PRIVATE and enforce file constraints
-- ------------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'prachar-photos',
  'prachar-photos',
  false,
  5242880, -- 5 MB maximum file size limit
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = 5242880,
  allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp'];

-- ------------------------------------------------------------------------------
-- 2. Drop legacy / previous storage policies on 'prachar-photos'
-- ------------------------------------------------------------------------------
DROP POLICY IF EXISTS "storage_upload_prachar_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_read_prachar_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_update_prachar_photos" ON storage.objects;
DROP POLICY IF EXISTS "storage_delete_prachar_photos" ON storage.objects;

-- ------------------------------------------------------------------------------
-- 3. INSERT (Upload) Policy:
-- Authenticated active authors can upload ONLY to their own folder:
--   Path format: <auth.uid()>/<report-id>/<photo-name>
-- The report must exist and be in 'draft' or 'needs_correction' status.
-- ------------------------------------------------------------------------------
CREATE POLICY "storage_upload_prachar_photos" ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active() = true
    AND (
      (auth.uid())::text = (storage.foldername(name))[1]
      OR (auth.uid())::text = split_part(name, '/', 1)
    )
    AND EXISTS (
      SELECT 1 FROM public.prachar_reports pr
      WHERE (
        pr.id::text = (storage.foldername(name))[2]
        OR pr.id::text = split_part(name, '/', 2)
      )
      AND pr.author_id = (SELECT auth.uid())
      AND pr.status IN ('draft', 'needs_correction')
    )
  );

-- ------------------------------------------------------------------------------
-- 4. SELECT (Read / Signed URL Generation) Policy:
-- Rules:
-- a) State Admins can view all photos statewide.
-- b) Authors can view their own photos.
-- c) District Coordinators can view photos ONLY for reports in their assigned district.
-- d) Center In-charges can view photos for reports linked to their Kendra.
-- e) Anonymous / public access is strictly forbidden.
-- ------------------------------------------------------------------------------
CREATE POLICY "storage_read_prachar_photos" ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND (
      -- State Admin statewide review
      public.is_state_admin()

      -- Report author viewing own evidence
      OR (auth.uid())::text = (storage.foldername(name))[1]
      OR (auth.uid())::text = split_part(name, '/', 1)

      -- District Coordinator scoped strictly to reports in their district
      OR (
        public.current_user_role() = 'district_coordinator'
        AND public.current_user_district() IS NOT NULL
        AND EXISTS (
          SELECT 1 FROM public.prachar_reports pr
          WHERE (
            pr.id::text = (storage.foldername(name))[2]
            OR pr.id::text = split_part(name, '/', 2)
          )
          AND pr.district = public.current_user_district()
        )
      )

      -- Center In-charge scoped to reports tied to their center
      OR (
        public.current_user_role() = 'center_incharge'
        AND public.current_user_center_id() IS NOT NULL
        AND EXISTS (
          SELECT 1 FROM public.prachar_reports pr
          WHERE (
            pr.id::text = (storage.foldername(name))[2]
            OR pr.id::text = split_part(name, '/', 2)
          )
          AND pr.center_id = public.current_user_center_id()
        )
      )
    )
  );

-- ------------------------------------------------------------------------------
-- 5. UPDATE (Replace) Policy:
-- Authors can replace photos ONLY for their own reports while in draft or
-- needs_correction. State Admins CANNOT replace photos (field evidence lock).
-- ------------------------------------------------------------------------------
CREATE POLICY "storage_update_prachar_photos" ON storage.objects
  FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active() = true
    AND (
      (auth.uid())::text = (storage.foldername(name))[1]
      OR (auth.uid())::text = split_part(name, '/', 1)
    )
    AND EXISTS (
      SELECT 1 FROM public.prachar_reports pr
      WHERE (
        pr.id::text = (storage.foldername(name))[2]
        OR pr.id::text = split_part(name, '/', 2)
      )
      AND pr.author_id = (SELECT auth.uid())
      AND pr.status IN ('draft', 'needs_correction')
    )
  )
  WITH CHECK (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active() = true
    AND (
      (auth.uid())::text = (storage.foldername(name))[1]
      OR (auth.uid())::text = split_part(name, '/', 1)
    )
  );

-- ------------------------------------------------------------------------------
-- 6. DELETE (Remove Photo) Policy:
-- Authors can delete photos ONLY for their own reports while in draft or
-- needs_correction. State Admins CANNOT delete photos in Phase 5.
-- ------------------------------------------------------------------------------
CREATE POLICY "storage_delete_prachar_photos" ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active() = true
    AND (
      (auth.uid())::text = (storage.foldername(name))[1]
      OR (auth.uid())::text = split_part(name, '/', 1)
    )
    AND EXISTS (
      SELECT 1 FROM public.prachar_reports pr
      WHERE (
        pr.id::text = (storage.foldername(name))[2]
        OR pr.id::text = split_part(name, '/', 2)
      )
      AND pr.author_id = (SELECT auth.uid())
      AND pr.status IN ('draft', 'needs_correction')
    )
  );

