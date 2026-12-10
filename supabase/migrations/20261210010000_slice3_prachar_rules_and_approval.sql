-- ==============================================================================
-- PSSM ODISHA DHYAN PRACHARAK — SLICE 3: PRACHAR REPORT RULES & APPROVAL
-- Migration: 20261210010000_slice3_prachar_rules_and_approval.sql
-- ==============================================================================
-- 1. Add `approved_at` to `public.prachar_reports` for 24h edit window tracking.
-- 2. Enforce >= 1 photo proof when status = 'submitted' (drafts allow 0 photos).
-- 3. Allow District Leads (`district_coordinator`) to approve/reject/return
--    reports in their `assigned_district` (matching Dart `UserRole.canApproveReports`).
-- 4. Allow authors to edit an approved report within 24 hours of `approved_at`,
--    automatically resetting status to 'submitted' and logging to `admin_audit_log`.
-- ==============================================================================

ALTER TABLE public.prachar_reports
  ADD COLUMN IF NOT EXISTS approved_at TIMESTAMPTZ;

CREATE OR REPLACE FUNCTION public.guard_prachar_report_status()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID := (SELECT auth.uid());
  v_is_admin BOOLEAN := public.is_state_admin();
  v_is_dl BOOLEAN := (public.current_user_role() = 'district_coordinator' AND public.current_user_is_active());
  v_dl_district TEXT := public.current_user_district();
  v_is_district_reviewer BOOLEAN := false;
BEGIN
  IF v_is_dl AND v_dl_district IS NOT NULL AND lower(trim(NEW.district)) = lower(trim(v_dl_district)) THEN
    v_is_district_reviewer := true;
  END IF;

  -- Enforce mandatory photo proof (>= 1 photo) whenever a report is submitted
  IF NEW.status = 'submitted' AND COALESCE(array_length(NEW.photo_urls, 1), 0) < 1 THEN
    RAISE EXCEPTION 'Validation error: At least 1 photo proof is required to submit a Prachar report for review.';
  END IF;

  -- Stamp approved_at when transitioning to 'approved'
  IF NEW.status = 'approved' AND (TG_OP = 'INSERT' OR OLD.status IS DISTINCT FROM 'approved') THEN
    NEW.approved_at := now();
  END IF;

  IF NOT v_is_admin AND NOT v_is_district_reviewer THEN
    -- Author-only path
    IF NEW.author_id <> v_caller_id THEN
      RAISE EXCEPTION 'Access denied: You can only create or edit your own prachar reports.';
    END IF;

    IF NOT public.current_user_is_active() THEN
      RAISE EXCEPTION 'Access denied: Inactive accounts cannot submit or update reports.';
    END IF;

    IF TG_OP = 'INSERT' THEN
      IF NEW.status NOT IN ('draft', 'submitted') THEN
        RAISE EXCEPTION 'Access denied: New reports must start with status "draft" or "submitted".';
      END IF;
      IF NEW.admin_comment IS NOT NULL THEN
        RAISE EXCEPTION 'Access denied: Only reviewers can add admin comments.';
      END IF;
    END IF;

    IF TG_OP = 'UPDATE' THEN
      IF NEW.author_id IS DISTINCT FROM OLD.author_id THEN
        RAISE EXCEPTION 'Access denied: You cannot change the author of a prachar report.';
      END IF;

      IF NEW.admin_comment IS DISTINCT FROM OLD.admin_comment THEN
        RAISE EXCEPTION 'Access denied: Only reviewers can modify admin comments.';
      END IF;

      -- 24-hour edit window for approved reports
      IF OLD.status = 'approved' THEN
        IF OLD.approved_at IS NULL OR now() > (OLD.approved_at + interval '24 hours') THEN
          RAISE EXCEPTION 'Access denied: The 24-hour edit window for this approved report has expired.';
        END IF;
        -- Reset status to submitted for re-verification and clear approved_at
        IF NEW.status NOT IN ('draft', 'submitted') THEN
          NEW.status := 'submitted';
        END IF;
        NEW.approved_at := NULL;

        INSERT INTO public.admin_audit_log (actor_id, target_user_id, action_type, old_values, new_values, notes)
        VALUES (
          v_caller_id, v_caller_id, 'prachar_post_approval_edit',
          jsonb_build_object('report_id', OLD.id, 'old_status', OLD.status, 'approved_at', OLD.approved_at),
          jsonb_build_object('report_id', NEW.id, 'new_status', NEW.status),
          'Author edited approved Prachar report within 24-hour window; reset for re-verification.'
        );
      ELSIF NEW.status IN ('approved', 'rejected', 'needs_correction') AND NEW.status IS DISTINCT FROM OLD.status THEN
        RAISE EXCEPTION 'Access denied: Only District Leads or State Admins can approve, reject, or request corrections.';
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP POLICY IF EXISTS "prachar_update_policy" ON public.prachar_reports;
CREATE POLICY "prachar_update_policy" ON public.prachar_reports
  FOR UPDATE TO authenticated
  USING (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
    OR (
      public.current_user_is_active()
      AND author_id = (SELECT auth.uid())
      AND (
        status IN ('draft', 'needs_correction')
        OR (status = 'approved' AND approved_at IS NOT NULL AND now() <= (approved_at + interval '24 hours'))
      )
    )
  )
  WITH CHECK (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() = 'district_coordinator'
      AND public.current_user_district() IS NOT NULL
      AND district = public.current_user_district()
    )
    OR (
      public.current_user_is_active()
      AND author_id = (SELECT auth.uid())
      AND status IN ('draft', 'submitted')
    )
  );

-- Allow photo upload/update/delete during draft, needs_correction, or 24h post-approval edit window
DROP POLICY IF EXISTS "storage_upload_prachar_photos" ON storage.objects;
CREATE POLICY "storage_upload_prachar_photos" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active()
    AND (SELECT auth.uid())::text = split_part(name, '/', 1)
    AND EXISTS (
      SELECT 1 FROM public.prachar_reports pr
      WHERE pr.id::text = split_part(name, '/', 2)
        AND pr.author_id = (SELECT auth.uid())
        AND (
          pr.status IN ('draft', 'needs_correction')
          OR (pr.status = 'approved' AND pr.approved_at IS NOT NULL AND now() <= (pr.approved_at + interval '24 hours'))
        )
    )
  );

DROP POLICY IF EXISTS "storage_update_prachar_photos" ON storage.objects;
CREATE POLICY "storage_update_prachar_photos" ON storage.objects
  FOR UPDATE TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active()
    AND (SELECT auth.uid())::text = split_part(name, '/', 1)
    AND EXISTS (
      SELECT 1 FROM public.prachar_reports pr
      WHERE pr.id::text = split_part(name, '/', 2)
        AND pr.author_id = (SELECT auth.uid())
        AND (
          pr.status IN ('draft', 'needs_correction')
          OR (pr.status = 'approved' AND pr.approved_at IS NOT NULL AND now() <= (pr.approved_at + interval '24 hours'))
        )
    )
  )
  WITH CHECK (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active()
    AND (SELECT auth.uid())::text = split_part(name, '/', 1)
  );

DROP POLICY IF EXISTS "storage_delete_prachar_photos" ON storage.objects;
CREATE POLICY "storage_delete_prachar_photos" ON storage.objects
  FOR DELETE TO authenticated
  USING (
    bucket_id = 'prachar-photos'
    AND public.current_user_is_active()
    AND (SELECT auth.uid())::text = split_part(name, '/', 1)
    AND EXISTS (
      SELECT 1 FROM public.prachar_reports pr
      WHERE pr.id::text = split_part(name, '/', 2)
        AND pr.author_id = (SELECT auth.uid())
        AND (
          pr.status IN ('draft', 'needs_correction')
          OR (pr.status = 'approved' AND pr.approved_at IS NOT NULL AND now() <= (pr.approved_at + interval '24 hours'))
        )
    )
  );

NOTIFY pgrst, 'reload schema';
