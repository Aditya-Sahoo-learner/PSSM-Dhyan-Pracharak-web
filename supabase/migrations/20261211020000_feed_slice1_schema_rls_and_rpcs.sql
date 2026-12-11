-- ==============================================================================
-- PSSM ODISHA DHYAN PRACHARAK — COMMUNITY FEED SLICE 1
-- Migration: 20261211020000_feed_slice1_schema_rls_and_rpcs.sql
-- ==============================================================================
-- 1. Create `public.announcements` with 3 visibility levels & pinning rules.
-- 2. Extend `public.events` with online/hybrid delivery fields.
-- 3. Create `public.feed_reactions` ("Atmavandan") and `public.event_attendees`.
-- 4. Update `prachar_reports` & `prachar-photos` RLS for `anon` approved reads.
-- 5. Create `announcement-photos` bucket (2 MB) & RLS policies.
-- 6. Create `get_community_feed`, `toggle_feed_reaction`, `toggle_event_attending`,
--    and `get_event_attendees` RPCs.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. TABLE: ANNOUNCEMENTS
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.announcements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'general'
    CHECK (category IN ('general', 'camp', 'urgent', 'circular')),
  visibility TEXT NOT NULL DEFAULT 'public'
    CHECK (visibility IN ('public', 'all_logged_in', 'leads_and_admins_only')),
  district TEXT REFERENCES public.districts(name) ON UPDATE CASCADE ON DELETE RESTRICT,
  district_id UUID REFERENCES public.districts(id) ON DELETE RESTRICT,
  image_path TEXT,
  action_url TEXT,
  action_label TEXT,
  is_pinned BOOLEAN NOT NULL DEFAULT false,
  expires_at TIMESTAMPTZ,
  author_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_announcements_visibility ON public.announcements(visibility);
CREATE INDEX IF NOT EXISTS idx_announcements_district ON public.announcements(district);
CREATE INDEX IF NOT EXISTS idx_announcements_district_id ON public.announcements(district_id);
CREATE INDEX IF NOT EXISTS idx_announcements_pinned ON public.announcements(is_pinned, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_announcements_expires ON public.announcements(expires_at);
CREATE INDEX IF NOT EXISTS idx_announcements_author ON public.announcements(author_id);

DROP TRIGGER IF EXISTS trigger_announcements_updated_at ON public.announcements;
CREATE TRIGGER trigger_announcements_updated_at
  BEFORE UPDATE ON public.announcements
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

CREATE OR REPLACE FUNCTION public.guard_announcement_pin_and_scope()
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
  v_pin_count INT;
BEGIN
  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Active account required to publish announcements.';
  END IF;

  IF NOT v_is_admin AND NOT v_is_dl THEN
    RAISE EXCEPTION 'Unauthorized: Only State Admins or District Leads can manage announcements.';
  END IF;

  -- Sync district <-> district_id
  IF NEW.district IS NOT NULL AND NEW.district_id IS NULL THEN
    SELECT id INTO NEW.district_id FROM public.districts WHERE name = NEW.district LIMIT 1;
  ELSIF NEW.district_id IS NOT NULL AND NEW.district IS NULL THEN
    SELECT name INTO NEW.district FROM public.districts WHERE id = NEW.district_id LIMIT 1;
  END IF;

  -- District Leads can only target their own assigned district
  IF NOT v_is_admin THEN
    IF NEW.district IS NULL OR v_dl_district IS NULL OR lower(trim(NEW.district)) <> lower(trim(v_dl_district)) THEN
      RAISE EXCEPTION 'Unauthorized: District Leads can only publish announcements for their own district (%).', COALESCE(v_dl_district, 'unassigned');
    END IF;
  END IF;

  -- Pinning limits: max 2 active statewide pins (State Admin only), max 1 active district pin
  IF NEW.is_pinned = true AND (NEW.expires_at IS NULL OR NEW.expires_at > now()) THEN
    IF NEW.district IS NULL THEN
      IF NOT v_is_admin THEN
        RAISE EXCEPTION 'Unauthorized: Only State Admins can pin statewide announcements.';
      END IF;
      SELECT count(*) INTO v_pin_count
      FROM public.announcements
      WHERE district IS NULL
        AND is_pinned = true
        AND (expires_at IS NULL OR expires_at > now())
        AND id <> NEW.id;
      IF v_pin_count >= 2 THEN
        RAISE EXCEPTION 'Pin limit reached: Maximum 2 active statewide announcements may be pinned at once.';
      END IF;
    ELSE
      SELECT count(*) INTO v_pin_count
      FROM public.announcements
      WHERE district = NEW.district
        AND is_pinned = true
        AND (expires_at IS NULL OR expires_at > now())
        AND id <> NEW.id;
      IF v_pin_count >= 1 THEN
        RAISE EXCEPTION 'Pin limit reached: Maximum 1 active announcement may be pinned for %.', NEW.district;
      END IF;
    END IF;
  END IF;

  IF TG_OP = 'INSERT' THEN
    NEW.author_id := v_caller_id;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_guard_announcement_pin_and_scope ON public.announcements;
CREATE TRIGGER trigger_guard_announcement_pin_and_scope
  BEFORE INSERT OR UPDATE ON public.announcements
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_announcement_pin_and_scope();

ALTER TABLE public.announcements ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "announcements_select_policy" ON public.announcements;
CREATE POLICY "announcements_select_policy" ON public.announcements
  FOR SELECT
  USING (
    (
      (expires_at IS NULL OR expires_at > now())
      AND (
        visibility = 'public'
        OR (
          visibility = 'all_logged_in'
          AND public.current_user_is_active()
        )
        OR (
          visibility = 'leads_and_admins_only'
          AND public.current_user_is_active()
          AND public.current_user_role() IN ('state_admin', 'district_coordinator', 'center_incharge')
        )
      )
    )
    OR public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() = 'district_coordinator'
      AND district = public.current_user_district()
    )
  );

DROP POLICY IF EXISTS "announcements_insert_policy" ON public.announcements;
CREATE POLICY "announcements_insert_policy" ON public.announcements
  FOR INSERT TO authenticated
  WITH CHECK (
    public.current_user_is_active()
    AND author_id = (SELECT auth.uid())
    AND (
      public.is_state_admin()
      OR (
        public.current_user_role() = 'district_coordinator'
        AND district IS NOT NULL
        AND district = public.current_user_district()
      )
    )
  );

DROP POLICY IF EXISTS "announcements_update_policy" ON public.announcements;
CREATE POLICY "announcements_update_policy" ON public.announcements
  FOR UPDATE TO authenticated
  USING (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() = 'district_coordinator'
      AND district = public.current_user_district()
    )
  )
  WITH CHECK (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() = 'district_coordinator'
      AND district IS NOT NULL
      AND district = public.current_user_district()
    )
  );

DROP POLICY IF EXISTS "announcements_delete_policy" ON public.announcements;
CREATE POLICY "announcements_delete_policy" ON public.announcements
  FOR DELETE TO authenticated
  USING (
    public.is_state_admin()
    OR (
      public.current_user_is_active()
      AND public.current_user_role() = 'district_coordinator'
      AND district = public.current_user_district()
    )
  );

-- ------------------------------------------------------------------------------
-- 2. EXTEND `public.events` FOR ONLINE & HYBRID EVENTS
-- ------------------------------------------------------------------------------
ALTER TABLE public.events
  ADD COLUMN IF NOT EXISTS delivery_mode TEXT NOT NULL DEFAULT 'offline',
  ADD COLUMN IF NOT EXISTS meeting_url TEXT,
  ADD COLUMN IF NOT EXISTS meeting_platform TEXT,
  ADD COLUMN IF NOT EXISTS event_language TEXT NOT NULL DEFAULT 'odia';

ALTER TABLE public.events DROP CONSTRAINT IF EXISTS events_delivery_mode_check;
ALTER TABLE public.events ADD CONSTRAINT events_delivery_mode_check
  CHECK (delivery_mode IN ('offline', 'online', 'hybrid'));

ALTER TABLE public.events DROP CONSTRAINT IF EXISTS events_meeting_platform_check;
ALTER TABLE public.events ADD CONSTRAINT events_meeting_platform_check
  CHECK (meeting_platform IS NULL OR meeting_platform IN ('zoom', 'google_meet', 'youtube', 'other'));

ALTER TABLE public.events DROP CONSTRAINT IF EXISTS events_event_language_check;
ALTER TABLE public.events ADD CONSTRAINT events_event_language_check
  CHECK (event_language IN ('odia', 'hindi', 'english', 'multilingual'));

CREATE INDEX IF NOT EXISTS idx_events_delivery_mode ON public.events(delivery_mode);

-- ------------------------------------------------------------------------------
-- 3. INTERACTIONS: `public.feed_reactions` & `public.event_attendees`
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.feed_reactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  target_type TEXT NOT NULL CHECK (target_type IN ('announcement', 'event', 'prachar_report')),
  target_id UUID NOT NULL,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  reaction_type TEXT NOT NULL DEFAULT 'atmavandan' CHECK (reaction_type = 'atmavandan'),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (target_type, target_id, user_id, reaction_type)
);

CREATE INDEX IF NOT EXISTS idx_feed_reactions_target ON public.feed_reactions(target_type, target_id);
CREATE INDEX IF NOT EXISTS idx_feed_reactions_user ON public.feed_reactions(user_id);

ALTER TABLE public.feed_reactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "feed_reactions_select_public" ON public.feed_reactions;
CREATE POLICY "feed_reactions_select_public" ON public.feed_reactions
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "feed_reactions_insert_auth" ON public.feed_reactions;
CREATE POLICY "feed_reactions_insert_auth" ON public.feed_reactions
  FOR INSERT TO authenticated
  WITH CHECK (public.current_user_is_active() AND user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "feed_reactions_delete_auth" ON public.feed_reactions;
CREATE POLICY "feed_reactions_delete_auth" ON public.feed_reactions
  FOR DELETE TO authenticated
  USING (public.current_user_is_active() AND user_id = (SELECT auth.uid()));

CREATE TABLE IF NOT EXISTS public.event_attendees (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (event_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_event_attendees_event ON public.event_attendees(event_id);
CREATE INDEX IF NOT EXISTS idx_event_attendees_user ON public.event_attendees(user_id);

ALTER TABLE public.event_attendees ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "event_attendees_select_public" ON public.event_attendees;
CREATE POLICY "event_attendees_select_public" ON public.event_attendees
  FOR SELECT USING (true);

DROP POLICY IF EXISTS "event_attendees_insert_auth" ON public.event_attendees;
CREATE POLICY "event_attendees_insert_auth" ON public.event_attendees
  FOR INSERT TO authenticated
  WITH CHECK (public.current_user_is_active() AND user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "event_attendees_delete_auth" ON public.event_attendees;
CREATE POLICY "event_attendees_delete_auth" ON public.event_attendees
  FOR DELETE TO authenticated
  USING (public.current_user_is_active() AND user_id = (SELECT auth.uid()));

-- ------------------------------------------------------------------------------
-- 4. APPROVED PRACHAR REPORTS & PHOTOS: ANON READ ACCESS
-- ------------------------------------------------------------------------------
DROP POLICY IF EXISTS "prachar_select_policy" ON public.prachar_reports;
CREATE POLICY "prachar_select_policy" ON public.prachar_reports
  FOR SELECT
  USING (
    status = 'approved'
    OR (
      public.current_user_is_active()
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
    )
  );

DROP POLICY IF EXISTS "storage_read_prachar_photos" ON storage.objects;
CREATE POLICY "storage_read_prachar_photos" ON storage.objects
  FOR SELECT
  USING (
    bucket_id = 'prachar-photos'
    AND (
      EXISTS (
        SELECT 1 FROM public.prachar_reports pr
        WHERE pr.id::text = split_part(storage.objects.name, '/', 2)
          AND (
            pr.status = 'approved'
            OR (
              public.current_user_is_active()
              AND (
                public.is_state_admin()
                OR pr.author_id = (SELECT auth.uid())
                OR (
                  public.current_user_role() = 'district_coordinator'
                  AND public.current_user_district() IS NOT NULL
                  AND pr.district = public.current_user_district()
                )
                OR (
                  public.current_user_role() = 'center_incharge'
                  AND public.current_user_center_id() IS NOT NULL
                  AND pr.center_id = public.current_user_center_id()
                )
              )
            )
          )
      )
    )
  );

-- ------------------------------------------------------------------------------
-- 5. STORAGE BUCKET & POLICIES: `announcement-photos` (2 MB CAP)
-- ------------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'announcement-photos',
  'announcement-photos',
  false,
  2097152,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = 2097152,
  allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp'];

DROP POLICY IF EXISTS "storage_read_announcement_photos" ON storage.objects;
CREATE POLICY "storage_read_announcement_photos" ON storage.objects
  FOR SELECT
  USING (
    bucket_id = 'announcement-photos'
    AND (
      EXISTS (
        SELECT 1 FROM public.announcements a
        WHERE a.image_path = storage.objects.name
          AND (a.expires_at IS NULL OR a.expires_at > now())
          AND (
            a.visibility = 'public'
            OR (a.visibility = 'all_logged_in' AND public.current_user_is_active())
            OR (
              a.visibility = 'leads_and_admins_only'
              AND public.current_user_is_active()
              AND public.current_user_role() IN ('state_admin', 'district_coordinator', 'center_incharge')
            )
          )
      )
      OR public.is_state_admin()
      OR (
        public.current_user_is_active()
        AND public.current_user_role() = 'district_coordinator'
      )
    )
  );

DROP POLICY IF EXISTS "storage_upload_announcement_photos" ON storage.objects;
CREATE POLICY "storage_upload_announcement_photos" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'announcement-photos'
    AND public.current_user_is_active()
    AND (
      public.is_state_admin()
      OR public.current_user_role() = 'district_coordinator'
    )
  );

DROP POLICY IF EXISTS "storage_update_announcement_photos" ON storage.objects;
CREATE POLICY "storage_update_announcement_photos" ON storage.objects
  FOR UPDATE TO authenticated
  USING (
    bucket_id = 'announcement-photos'
    AND public.current_user_is_active()
    AND (
      public.is_state_admin()
      OR public.current_user_role() = 'district_coordinator'
    )
  )
  WITH CHECK (
    bucket_id = 'announcement-photos'
    AND public.current_user_is_active()
    AND (
      public.is_state_admin()
      OR public.current_user_role() = 'district_coordinator'
    )
  );

DROP POLICY IF EXISTS "storage_delete_announcement_photos" ON storage.objects;
CREATE POLICY "storage_delete_announcement_photos" ON storage.objects
  FOR DELETE TO authenticated
  USING (
    bucket_id = 'announcement-photos'
    AND public.current_user_is_active()
    AND (
      public.is_state_admin()
      OR public.current_user_role() = 'district_coordinator'
    )
  );

-- ------------------------------------------------------------------------------
-- 6. RPCS: COMMUNITY FEED, ATMAVANDAN REACTIONS & EVENT ATTENDEES
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.toggle_feed_reaction(
  p_target_type TEXT,
  p_target_id UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_uid UUID := (SELECT auth.uid());
  v_reacted BOOLEAN;
  v_count BIGINT;
BEGIN
  IF v_uid IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Sign in with an active account to send Atmavandan.';
  END IF;

  IF p_target_type NOT IN ('announcement', 'event', 'prachar_report') THEN
    RAISE EXCEPTION 'Invalid target_type: %', p_target_type;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.feed_reactions
    WHERE target_type = p_target_type
      AND target_id = p_target_id
      AND user_id = v_uid
      AND reaction_type = 'atmavandan'
  ) THEN
    DELETE FROM public.feed_reactions
    WHERE target_type = p_target_type
      AND target_id = p_target_id
      AND user_id = v_uid
      AND reaction_type = 'atmavandan';
    v_reacted := false;
  ELSE
    INSERT INTO public.feed_reactions (target_type, target_id, user_id, reaction_type)
    VALUES (p_target_type, p_target_id, v_uid, 'atmavandan');
    v_reacted := true;
  END IF;

  SELECT count(*) INTO v_count
  FROM public.feed_reactions
  WHERE target_type = p_target_type
    AND target_id = p_target_id
    AND reaction_type = 'atmavandan';

  RETURN jsonb_build_object('reacted', v_reacted, 'count', v_count);
END;
$$;

CREATE OR REPLACE FUNCTION public.toggle_event_attending(p_event_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_uid UUID := (SELECT auth.uid());
  v_attending BOOLEAN;
  v_count BIGINT;
BEGIN
  IF v_uid IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Sign in with an active account to RSVP.';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.event_attendees
    WHERE event_id = p_event_id AND user_id = v_uid
  ) THEN
    DELETE FROM public.event_attendees
    WHERE event_id = p_event_id AND user_id = v_uid;
    v_attending := false;
  ELSE
    INSERT INTO public.event_attendees (event_id, user_id)
    VALUES (p_event_id, v_uid);
    v_attending := true;
  END IF;

  SELECT count(*) INTO v_count
  FROM public.event_attendees
  WHERE event_id = p_event_id;

  RETURN jsonb_build_object('attending', v_attending, 'count', v_count);
END;
$$;

CREATE OR REPLACE FUNCTION public.get_event_attendees(p_event_id UUID)
RETURNS TABLE (
  user_id UUID,
  full_name TEXT,
  role TEXT,
  assigned_district TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  IF (SELECT auth.uid()) IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized: Active account required to view attendee list.';
  END IF;

  RETURN QUERY
  SELECT
    p.id AS user_id,
    p.full_name,
    p.role,
    p.assigned_district
  FROM public.event_attendees ea
  JOIN public.profiles p ON p.id = ea.user_id
  WHERE ea.event_id = p_event_id
  ORDER BY ea.created_at ASC;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_community_feed(
  p_district_id UUID DEFAULT NULL,
  p_filter TEXT DEFAULT 'all',
  p_limit INT DEFAULT 15,
  p_offset INT DEFAULT 0
)
RETURNS TABLE (
  item_type TEXT,
  item_id UUID,
  title TEXT,
  body TEXT,
  category TEXT,
  visibility TEXT,
  district TEXT,
  district_id UUID,
  center_id UUID,
  center_name TEXT,
  author_display TEXT,
  delivery_mode TEXT,
  meeting_url TEXT,
  meeting_platform TEXT,
  event_language TEXT,
  event_date DATE,
  start_time TIME,
  end_time TIME,
  venue TEXT,
  expected_attendees INT,
  actual_attendees INT,
  attendee_count INT,
  first_time_meditator_count INT,
  photo_urls TEXT[],
  action_url TEXT,
  action_label TEXT,
  is_pinned BOOLEAN,
  status TEXT,
  atmavandan_count BIGINT,
  user_has_reacted BOOLEAN,
  attending_count BIGINT,
  user_is_attending BOOLEAN,
  sort_ts TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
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
    -- 1. Announcements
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

    -- 2. Events (Scheduled, Ongoing, or Completed within 7 days)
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
      NULL::TEXT AS action_url,
      NULL::TEXT AS action_label,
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

    -- 3. Approved Prachar Reports (personal names masked for `anon`)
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
$$;

REVOKE ALL ON FUNCTION public.get_community_feed(UUID, TEXT, INT, INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_community_feed(UUID, TEXT, INT, INT) TO anon, authenticated;

REVOKE ALL ON FUNCTION public.toggle_feed_reaction(TEXT, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.toggle_feed_reaction(TEXT, UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.toggle_event_attending(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.toggle_event_attending(UUID) TO authenticated;

REVOKE ALL ON FUNCTION public.get_event_attendees(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_event_attendees(UUID) TO authenticated;

NOTIFY pgrst, 'reload schema';
