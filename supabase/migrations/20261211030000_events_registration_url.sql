-- ============================================================================
-- Events: Optional Registration / Enrolment Form URL
-- ============================================================================
-- 1. Adds nullable `registration_url` column to `public.events` (for both
--    online and offline events, e.g. Google Forms / registration portal links).
-- 2. Updates `public.get_community_feed` so event cards also receive
--    `e.registration_url` as `action_url` and `'Register / Enrol'` as `action_label`.
-- ============================================================================

ALTER TABLE public.events
  ADD COLUMN IF NOT EXISTS registration_url TEXT;

CREATE OR REPLACE FUNCTION public.get_community_feed(
  p_district_id uuid DEFAULT NULL::uuid,
  p_filter text DEFAULT 'all'::text,
  p_limit integer DEFAULT 15,
  p_offset integer DEFAULT 0
)
RETURNS TABLE(
  item_type text,
  item_id uuid,
  title text,
  body text,
  category text,
  visibility text,
  district text,
  district_id uuid,
  center_id uuid,
  center_name text,
  author_display text,
  delivery_mode text,
  meeting_url text,
  meeting_platform text,
  event_language text,
  event_date date,
  start_time time without time zone,
  end_time time without time zone,
  venue text,
  expected_attendees integer,
  actual_attendees integer,
  attendee_count integer,
  first_time_meditator_count integer,
  photo_urls text[],
  action_url text,
  action_label text,
  is_pinned boolean,
  status text,
  atmavandan_count bigint,
  user_has_reacted boolean,
  attending_count bigint,
  user_is_attending boolean,
  sort_ts timestamp with time zone
)
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'auth', 'pg_temp'
AS $function$
DECLARE
  v_uid UUID := (SELECT auth.uid());
  v_active BOOLEAN := public.current_user_is_active();
  v_role TEXT := public.current_user_role();
  v_district_name TEXT;
  v_limit INT := LEAST(GREATEST(COALESCE(p_limit, 15), 1), 50);
  v_offset INT := GREATEST(COALESCE(p_offset, 0), 0);
BEGIN
  IF p_district_id IS NOT NULL THEN
    SELECT d.name INTO v_district_name FROM public.districts d WHERE d.id = p_district_id LIMIT 1;
  END IF;

  RETURN QUERY
  WITH unified AS (
    SELECT
      'announcement'::TEXT AS item_type,
      a.id AS item_id,
      a.title,
      a.body,
      a.category,
      a.visibility,
      COALESCE(a.district, 'All Odisha') AS district,
      a.district_id,
      NULL::UUID AS center_id,
      NULL::TEXT AS center_name,
      CASE
        WHEN v_uid IS NULL THEN 'PSSM Odisha'
        ELSE COALESCE(NULLIF(trim(p.full_name), ''), 'PSSM Odisha')
      END AS author_display,
      NULL::TEXT AS delivery_mode,
      NULL::TEXT AS meeting_url,
      NULL::TEXT AS meeting_platform,
      NULL::TEXT AS event_language,
      NULL::DATE AS event_date,
      NULL::TIME AS start_time,
      NULL::TIME AS end_time,
      NULL::TEXT AS venue,
      NULL::INT AS expected_attendees,
      NULL::INT AS actual_attendees,
      NULL::INT AS attendee_count,
      NULL::INT AS first_time_meditator_count,
      CASE WHEN a.image_path IS NOT NULL THEN ARRAY[a.image_path] ELSE '{}'::TEXT[] END AS photo_urls,
      a.action_url,
      a.action_label,
      a.is_pinned,
      'active'::TEXT AS status,
      COALESCE((
        SELECT count(*) FROM public.feed_reactions fr
        WHERE fr.target_type = 'announcement' AND fr.target_id = a.id AND fr.reaction_type = 'atmavandan'
      ), 0) AS atmavandan_count,
      CASE WHEN v_uid IS NOT NULL THEN EXISTS (
        SELECT 1 FROM public.feed_reactions fr
        WHERE fr.target_type = 'announcement' AND fr.target_id = a.id AND fr.user_id = v_uid AND fr.reaction_type = 'atmavandan'
      ) ELSE false END AS user_has_reacted,
      0::BIGINT AS attending_count,
      false AS user_is_attending,
      a.created_at AS sort_ts
    FROM public.announcements a
    LEFT JOIN public.profiles p ON p.id = a.author_id
    WHERE p_filter IN ('all', 'announcements')
      AND (a.expires_at IS NULL OR a.expires_at > now())
      AND (
        a.visibility = 'public'
        OR (a.visibility = 'all_logged_in' AND v_uid IS NOT NULL AND v_active)
        OR (a.visibility = 'leads_and_admins_only' AND v_uid IS NOT NULL AND v_active AND v_role IN ('state_admin', 'district_coordinator', 'center_incharge'))
      )
      AND (
        p_district_id IS NULL
        OR a.district_id IS NULL
        OR a.district_id = p_district_id
        OR (v_district_name IS NOT NULL AND a.district = v_district_name)
      )

    UNION ALL

    SELECT
      'event'::TEXT AS item_type,
      e.id AS item_id,
      e.title,
      COALESCE(e.description, '') AS body,
      e.event_type AS category,
      'public'::TEXT AS visibility,
      e.district,
      e.district_id,
      e.center_id,
      c.name AS center_name,
      CASE
        WHEN v_uid IS NULL THEN COALESCE(c.name, 'PSSM ' || e.district || ' Team')
        ELSE COALESCE(NULLIF(trim(p.full_name), ''), c.name, 'PSSM ' || e.district || ' Team')
      END AS author_display,
      e.delivery_mode,
      e.meeting_url,
      e.meeting_platform,
      e.event_language,
      e.event_date,
      e.start_time,
      e.end_time,
      e.venue,
      e.expected_attendees,
      e.actual_attendees,
      NULL::INT AS attendee_count,
      NULL::INT AS first_time_meditator_count,
      COALESCE((
        SELECT array_agg(ep.storage_path ORDER BY ep.is_primary DESC, ep.sort_order ASC)
        FROM public.event_photos ep
        WHERE ep.event_id = e.id
      ), '{}'::TEXT[]) AS photo_urls,
      NULLIF(trim(e.registration_url), '') AS action_url,
      CASE
        WHEN NULLIF(trim(e.registration_url), '') IS NOT NULL THEN 'Register / Enrol'
        ELSE NULL
      END AS action_label,
      false AS is_pinned,
      e.status,
      COALESCE((
        SELECT count(*) FROM public.feed_reactions fr
        WHERE fr.target_type = 'event' AND fr.target_id = e.id AND fr.reaction_type = 'atmavandan'
      ), 0) AS atmavandan_count,
      CASE WHEN v_uid IS NOT NULL THEN EXISTS (
        SELECT 1 FROM public.feed_reactions fr
        WHERE fr.target_type = 'event' AND fr.target_id = e.id AND fr.user_id = v_uid AND fr.reaction_type = 'atmavandan'
      ) ELSE false END AS user_has_reacted,
      COALESCE((
        SELECT count(*) FROM public.event_attendees ea
        WHERE ea.event_id = e.id
      ), 0) AS attending_count,
      CASE WHEN v_uid IS NOT NULL THEN EXISTS (
        SELECT 1 FROM public.event_attendees ea
        WHERE ea.event_id = e.id AND ea.user_id = v_uid
      ) ELSE false END AS user_is_attending,
      (e.event_date::TIMESTAMPTZ + COALESCE(e.start_time, '06:00'::TIME)) AS sort_ts
    FROM public.events e
    LEFT JOIN public.centers c ON c.id = e.center_id
    LEFT JOIN public.profiles p ON p.id = e.organizer_id
    WHERE (
        p_filter = 'all'
        OR (p_filter = 'online_events' AND e.delivery_mode IN ('online', 'hybrid'))
        OR (p_filter = 'offline_events' AND e.delivery_mode IN ('offline', 'hybrid'))
      )
      AND (
        e.status IN ('scheduled', 'ongoing')
        OR (e.status = 'completed' AND e.event_date >= (CURRENT_DATE - INTERVAL '7 days'))
      )
      AND (
        p_district_id IS NULL
        OR e.district_id = p_district_id
        OR (v_district_name IS NOT NULL AND e.district = v_district_name)
      )

    UNION ALL

    SELECT
      'prachar_report'::TEXT AS item_type,
      pr.id AS item_id,
      pr.activity_type || ' — ' || pr.location_name AS title,
      COALESCE(pr.summary, '') AS body,
      pr.activity_type AS category,
      'public'::TEXT AS visibility,
      pr.district,
      pr.district_id,
      pr.center_id,
      c.name AS center_name,
      CASE
        WHEN v_uid IS NULL THEN COALESCE(c.name, 'PSSM ' || pr.district || ' Team')
        ELSE COALESCE(NULLIF(trim(pr.lead_master_name), ''), NULLIF(trim(p.full_name), ''), c.name, 'PSSM ' || pr.district || ' Team')
      END AS author_display,
      NULL::TEXT AS delivery_mode,
      NULL::TEXT AS meeting_url,
      NULL::TEXT AS meeting_platform,
      NULL::TEXT AS event_language,
      pr.activity_date AS event_date,
      NULL::TIME AS start_time,
      NULL::TIME AS end_time,
      pr.location_name AS venue,
      NULL::INT AS expected_attendees,
      NULL::INT AS actual_attendees,
      pr.attendee_count,
      pr.first_time_meditator_count,
      pr.photo_urls,
      NULL::TEXT AS action_url,
      NULL::TEXT AS action_label,
      false AS is_pinned,
      pr.status,
      COALESCE((
        SELECT count(*) FROM public.feed_reactions fr
        WHERE fr.target_type = 'prachar_report' AND fr.target_id = pr.id AND fr.reaction_type = 'atmavandan'
      ), 0) AS atmavandan_count,
      CASE WHEN v_uid IS NOT NULL THEN EXISTS (
        SELECT 1 FROM public.feed_reactions fr
        WHERE fr.target_type = 'prachar_report' AND fr.target_id = pr.id AND fr.user_id = v_uid AND fr.reaction_type = 'atmavandan'
      ) ELSE false END AS user_has_reacted,
      0::BIGINT AS attending_count,
      false AS user_is_attending,
      COALESCE(pr.approved_at, pr.created_at) AS sort_ts
    FROM public.prachar_reports pr
    LEFT JOIN public.centers c ON c.id = pr.center_id
    LEFT JOIN public.profiles p ON p.id = pr.author_id
    WHERE p_filter IN ('all', 'prachar')
      AND pr.status = 'approved'
      AND (
        p_district_id IS NULL
        OR pr.district_id = p_district_id
        OR (v_district_name IS NOT NULL AND pr.district = v_district_name)
      )
  )
  SELECT *
  FROM unified u
  ORDER BY u.is_pinned DESC, u.sort_ts DESC
  LIMIT v_limit
  OFFSET v_offset;
END;
$function$;

NOTIFY pgrst, 'reload schema';
