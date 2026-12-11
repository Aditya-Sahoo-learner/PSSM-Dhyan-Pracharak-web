-- ==============================================================================
-- PSSM ODISHA — FIX AMBIGUOUS `name` IN `storage_read_center_photos` RLS
-- Migration: 20261211000000_fix_center_storage_read_policy.sql
-- ==============================================================================
-- Fixes bug where `split_part(name, '/', 1)` inside `EXISTS (SELECT 1 FROM
-- public.centers c ...)` resolved `name` to `c.name` instead of `storage.objects.name`,
-- causing `invalid input syntax for type uuid` on reads and `upsert: true` uploads.
-- ==============================================================================

DROP POLICY IF EXISTS "storage_read_center_photos" ON storage.objects;
CREATE POLICY "storage_read_center_photos" ON storage.objects
  FOR SELECT
  USING (
    bucket_id = 'center-photos'
    AND storage.objects.name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND (
      EXISTS (
        SELECT 1 FROM public.centers c
        WHERE c.id = (split_part(storage.objects.name, '/', 1))::uuid
          AND c.status = 'active'
      )
      OR public.can_view_center((split_part(storage.objects.name, '/', 1))::uuid)
    )
  );

DROP POLICY IF EXISTS "storage_read_event_photos" ON storage.objects;
CREATE POLICY "storage_read_event_photos" ON storage.objects
  FOR SELECT
  USING (
    bucket_id = 'event-photos'
    AND storage.objects.name ~* '^[a-f0-9\-]{36}/[a-f0-9\-]+\.(jpe?g|png|webp)$'
    AND (
      EXISTS (
        SELECT 1 FROM public.events e
        WHERE e.id = (split_part(storage.objects.name, '/', 1))::uuid
          AND e.status IN ('scheduled', 'ongoing', 'completed')
      )
      OR public.can_view_event((split_part(storage.objects.name, '/', 1))::uuid)
    )
  );

NOTIFY pgrst, 'reload schema';
