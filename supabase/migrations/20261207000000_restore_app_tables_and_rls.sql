-- ==============================================================================
-- PSSM ODISHA - SAFE RESTORE OF APP TABLES, RLS POLICIES & SCHEMA CACHE RELOAD
-- Project: dqmpciirtepeszrxeahw (pssmodisha.com)
-- Non-destructive: uses IF NOT EXISTS; preserves all existing profiles & data.
-- ==============================================================================

-- 1. Restore missing column on profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS can_review_district_applications BOOLEAN NOT NULL DEFAULT false;

-- 2. coordinator_invitations (with RLS enabled)
CREATE TABLE IF NOT EXISTS public.coordinator_invitations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email TEXT NOT NULL,
  full_name TEXT NOT NULL,
  phone TEXT,
  role TEXT NOT NULL DEFAULT 'master_volunteer'
    CHECK (role IN ('state_admin', 'district_coordinator', 'center_incharge', 'master_volunteer')),
  assigned_district TEXT,
  assigned_center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  is_active BOOLEAN NOT NULL DEFAULT true,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'claimed', 'revoked')),
  invited_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  claimed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  claimed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_coord_inv_email ON public.coordinator_invitations(lower(email));
CREATE INDEX IF NOT EXISTS idx_coord_inv_status ON public.coordinator_invitations(status);
DROP TRIGGER IF EXISTS trigger_coord_inv_updated_at ON public.coordinator_invitations;
CREATE TRIGGER trigger_coord_inv_updated_at
  BEFORE UPDATE ON public.coordinator_invitations
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.coordinator_invitations ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "coord_invitations_select_admin" ON public.coordinator_invitations;
CREATE POLICY "coord_invitations_select_admin" ON public.coordinator_invitations
  FOR SELECT TO authenticated USING (public.is_state_admin() AND public.current_user_is_active());
DROP POLICY IF EXISTS "coord_invitations_insert_disabled" ON public.coordinator_invitations;
CREATE POLICY "coord_invitations_insert_disabled" ON public.coordinator_invitations
  FOR INSERT TO authenticated WITH CHECK (false);
DROP POLICY IF EXISTS "coord_invitations_update_disabled" ON public.coordinator_invitations;
CREATE POLICY "coord_invitations_update_disabled" ON public.coordinator_invitations
  FOR UPDATE TO authenticated USING (false);
DROP POLICY IF EXISTS "coord_invitations_delete_disabled" ON public.coordinator_invitations;
CREATE POLICY "coord_invitations_delete_disabled" ON public.coordinator_invitations
  FOR DELETE TO authenticated USING (false);

-- 3. public_interest_applications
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
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_pub_app_status ON public.public_interest_applications(status);
CREATE INDEX IF NOT EXISTS idx_pub_app_district ON public.public_interest_applications(district);
CREATE INDEX IF NOT EXISTS idx_pub_app_interest ON public.public_interest_applications(interest_type);
CREATE INDEX IF NOT EXISTS idx_pub_app_phone ON public.public_interest_applications(phone);
CREATE INDEX IF NOT EXISTS idx_pub_app_email ON public.public_interest_applications(lower(email));
CREATE INDEX IF NOT EXISTS idx_pub_app_created ON public.public_interest_applications(created_at DESC);
DROP TRIGGER IF EXISTS trigger_public_interest_applications_updated_at ON public.public_interest_applications;
CREATE TRIGGER trigger_public_interest_applications_updated_at
  BEFORE UPDATE ON public.public_interest_applications
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.public_interest_applications ENABLE ROW LEVEL SECURITY;
REVOKE INSERT ON public.public_interest_applications FROM PUBLIC, anon, authenticated;
DROP POLICY IF EXISTS "applications_select_authorized" ON public.public_interest_applications;
CREATE POLICY "applications_select_authorized" ON public.public_interest_applications
  FOR SELECT TO authenticated USING (public.can_review_applications(district));
DROP POLICY IF EXISTS "applications_update_authorized" ON public.public_interest_applications;
CREATE POLICY "applications_update_authorized" ON public.public_interest_applications
  FOR UPDATE TO authenticated
  USING (public.can_review_applications(district))
  WITH CHECK (public.can_review_applications(district));
DROP POLICY IF EXISTS "applications_delete_state_admin" ON public.public_interest_applications;
CREATE POLICY "applications_delete_state_admin" ON public.public_interest_applications
  FOR DELETE TO authenticated USING (public.is_state_admin() AND public.current_user_is_active());

-- 4. materials, material_stock, material_requests, material_transactions
CREATE TABLE IF NOT EXISTS public.materials (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  category TEXT NOT NULL CHECK (category IN ('books', 'pamphlets', 'caps', 'posters', 'banners', 'audio_video', 'other')),
  language TEXT NOT NULL DEFAULT 'odia' CHECK (language IN ('odia', 'hindi', 'english', 'multilingual', 'none')),
  unit_of_measure TEXT NOT NULL DEFAULT 'pieces' CHECK (unit_of_measure IN ('pieces', 'bundles', 'boxes', 'sets', 'rolls')),
  minimum_stock_level INTEGER NOT NULL DEFAULT 50 CHECK (minimum_stock_level >= 0),
  description TEXT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_materials_category ON public.materials(category);
CREATE INDEX IF NOT EXISTS idx_materials_language ON public.materials(language);
CREATE INDEX IF NOT EXISTS idx_materials_is_active ON public.materials(is_active);
CREATE INDEX IF NOT EXISTS idx_materials_name ON public.materials(name);
DROP TRIGGER IF EXISTS trigger_materials_updated_at ON public.materials;
CREATE TRIGGER trigger_materials_updated_at
  BEFORE UPDATE ON public.materials
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.materials ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "materials_select_authenticated" ON public.materials;
CREATE POLICY "materials_select_authenticated" ON public.materials
  FOR SELECT TO authenticated USING (public.current_user_is_active());
DROP POLICY IF EXISTS "materials_write_state_admin" ON public.materials;
CREATE POLICY "materials_write_state_admin" ON public.materials
  FOR ALL TO authenticated
  USING (public.is_state_admin() AND public.current_user_is_active())
  WITH CHECK (public.is_state_admin() AND public.current_user_is_active());

CREATE TABLE IF NOT EXISTS public.material_stock (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  material_id UUID NOT NULL REFERENCES public.materials(id) ON DELETE CASCADE,
  district TEXT NOT NULL,
  center_id UUID REFERENCES public.centers(id) ON DELETE CASCADE,
  quantity_available INTEGER NOT NULL DEFAULT 0 CHECK (quantity_available >= 0),
  last_updated_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS idx_material_stock_location
  ON public.material_stock (material_id, district, COALESCE(center_id, '00000000-0000-0000-0000-000000000000'::uuid));
CREATE INDEX IF NOT EXISTS idx_material_stock_district ON public.material_stock(district);
CREATE INDEX IF NOT EXISTS idx_material_stock_center ON public.material_stock(center_id);
CREATE INDEX IF NOT EXISTS idx_material_stock_qty ON public.material_stock(quantity_available);
DROP TRIGGER IF EXISTS trigger_material_stock_updated_at ON public.material_stock;
CREATE TRIGGER trigger_material_stock_updated_at
  BEFORE UPDATE ON public.material_stock
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.material_stock ENABLE ROW LEVEL SECURITY;
REVOKE INSERT, UPDATE, DELETE ON public.material_stock FROM PUBLIC, anon, authenticated;
DROP POLICY IF EXISTS "material_stock_select_authorized" ON public.material_stock;
CREATE POLICY "material_stock_select_authorized" ON public.material_stock
  FOR SELECT TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (public.current_user_role() = 'district_coordinator' AND district = public.current_user_district()) OR
      (public.current_user_role() IN ('center_incharge', 'master_volunteer') AND center_id = public.current_user_center_id())
    )
  );

CREATE TABLE IF NOT EXISTS public.material_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  requester_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  district TEXT NOT NULL,
  center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  material_id UUID NOT NULL REFERENCES public.materials(id) ON DELETE RESTRICT,
  requested_quantity INTEGER NOT NULL CHECK (requested_quantity > 0),
  purpose TEXT,
  request_status TEXT NOT NULL DEFAULT 'submitted'
    CHECK (request_status IN ('draft', 'submitted', 'approved', 'partially_fulfilled', 'fulfilled', 'rejected', 'cancelled')),
  admin_note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_mat_req_requester ON public.material_requests(requester_id);
CREATE INDEX IF NOT EXISTS idx_mat_req_district ON public.material_requests(district);
CREATE INDEX IF NOT EXISTS idx_mat_req_center ON public.material_requests(center_id);
CREATE INDEX IF NOT EXISTS idx_mat_req_status ON public.material_requests(request_status);
CREATE INDEX IF NOT EXISTS idx_mat_req_material ON public.material_requests(material_id);
CREATE INDEX IF NOT EXISTS idx_mat_req_created ON public.material_requests(created_at DESC);
DROP TRIGGER IF EXISTS trigger_material_requests_updated_at ON public.material_requests;
CREATE TRIGGER trigger_material_requests_updated_at
  BEFORE UPDATE ON public.material_requests
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.material_requests ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "material_requests_select_authorized" ON public.material_requests;
CREATE POLICY "material_requests_select_authorized" ON public.material_requests
  FOR SELECT TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (public.current_user_role() = 'district_coordinator' AND district = public.current_user_district()) OR
      (public.current_user_role() = 'center_incharge' AND (center_id = public.current_user_center_id() OR requester_id = (SELECT auth.uid()))) OR
      (public.current_user_role() = 'master_volunteer' AND requester_id = (SELECT auth.uid()))
    )
  );
DROP POLICY IF EXISTS "material_requests_insert_authorized" ON public.material_requests;
CREATE POLICY "material_requests_insert_authorized" ON public.material_requests
  FOR INSERT TO authenticated
  WITH CHECK (
    public.current_user_is_active() AND requester_id = (SELECT auth.uid()) AND (
      public.is_state_admin() OR
      (public.current_user_role() = 'district_coordinator' AND district = public.current_user_district()) OR
      (public.current_user_role() = 'center_incharge' AND center_id = public.current_user_center_id() AND district = public.current_user_district())
    )
  );
DROP POLICY IF EXISTS "material_requests_update_authorized" ON public.material_requests;
CREATE POLICY "material_requests_update_authorized" ON public.material_requests
  FOR UPDATE TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (requester_id = (SELECT auth.uid()) AND request_status IN ('draft', 'submitted'))
    )
  )
  WITH CHECK (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (requester_id = (SELECT auth.uid()) AND request_status IN ('draft', 'submitted', 'cancelled'))
    )
  );
DROP POLICY IF EXISTS "material_requests_delete_authorized" ON public.material_requests;
CREATE POLICY "material_requests_delete_authorized" ON public.material_requests
  FOR DELETE TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (requester_id = (SELECT auth.uid()) AND request_status = 'draft')
    )
  );

CREATE TABLE IF NOT EXISTS public.material_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  material_id UUID NOT NULL REFERENCES public.materials(id) ON DELETE RESTRICT,
  from_district TEXT,
  from_center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  to_district TEXT,
  to_center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  transaction_type TEXT NOT NULL
    CHECK (transaction_type IN ('stock_added', 'dispatched', 'received', 'adjusted', 'returned')),
  linked_request_id UUID REFERENCES public.material_requests(id) ON DELETE SET NULL,
  note TEXT,
  recorded_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_mat_tx_material ON public.material_transactions(material_id);
CREATE INDEX IF NOT EXISTS idx_mat_tx_from_district ON public.material_transactions(from_district);
CREATE INDEX IF NOT EXISTS idx_mat_tx_to_district ON public.material_transactions(to_district);
CREATE INDEX IF NOT EXISTS idx_mat_tx_request ON public.material_transactions(linked_request_id);
CREATE INDEX IF NOT EXISTS idx_mat_tx_type ON public.material_transactions(transaction_type);
CREATE INDEX IF NOT EXISTS idx_mat_tx_created ON public.material_transactions(created_at DESC);

ALTER TABLE public.material_transactions ENABLE ROW LEVEL SECURITY;
REVOKE INSERT, UPDATE, DELETE ON public.material_transactions FROM PUBLIC, anon, authenticated;
DROP POLICY IF EXISTS "material_transactions_select_authorized" ON public.material_transactions;
CREATE POLICY "material_transactions_select_authorized" ON public.material_transactions
  FOR SELECT TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (public.current_user_role() = 'district_coordinator' AND (from_district = public.current_user_district() OR to_district = public.current_user_district())) OR
      (public.current_user_role() = 'center_incharge' AND (from_center_id = public.current_user_center_id() OR to_center_id = public.current_user_center_id()))
    )
  );

-- 5. center_photos & event_photos
CREATE TABLE IF NOT EXISTS public.center_photos (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  center_id UUID NOT NULL REFERENCES public.centers(id) ON DELETE CASCADE,
  storage_path TEXT NOT NULL,
  is_primary BOOLEAN NOT NULL DEFAULT false,
  sort_order INT NOT NULL DEFAULT 0,
  uploaded_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_center_photos_center_id ON public.center_photos(center_id);
CREATE INDEX IF NOT EXISTS idx_center_photos_primary ON public.center_photos(center_id, is_primary);
DROP TRIGGER IF EXISTS trg_check_center_photo_limit ON public.center_photos;
CREATE TRIGGER trg_check_center_photo_limit
  BEFORE INSERT ON public.center_photos
  FOR EACH ROW EXECUTE FUNCTION public.check_center_photo_limit();

ALTER TABLE public.center_photos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "center_photos_select_policy" ON public.center_photos;
CREATE POLICY "center_photos_select_policy" ON public.center_photos
  FOR SELECT TO authenticated USING (public.can_view_center(center_id));

CREATE TABLE IF NOT EXISTS public.event_photos (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id UUID NOT NULL REFERENCES public.events(id) ON DELETE CASCADE,
  storage_path TEXT NOT NULL,
  is_primary BOOLEAN NOT NULL DEFAULT false,
  sort_order INT NOT NULL DEFAULT 0,
  uploaded_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_event_photos_event_id ON public.event_photos(event_id);
CREATE INDEX IF NOT EXISTS idx_event_photos_primary ON public.event_photos(event_id, is_primary);
DROP TRIGGER IF EXISTS trg_check_event_photo_limit ON public.event_photos;
CREATE TRIGGER trg_check_event_photo_limit
  BEFORE INSERT ON public.event_photos
  FOR EACH ROW EXECUTE FUNCTION public.check_event_photo_limit();

ALTER TABLE public.event_photos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "event_photos_select_policy" ON public.event_photos;
CREATE POLICY "event_photos_select_policy" ON public.event_photos
  FOR SELECT TO authenticated USING (public.can_view_event(event_id));

-- 6. district_lead_applications
CREATE TABLE IF NOT EXISTS public.district_lead_applications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  email TEXT NOT NULL,
  phone TEXT,
  state TEXT NOT NULL DEFAULT 'Odisha',
  requested_district TEXT NOT NULL,
  assigned_district TEXT,
  organizational_experience TEXT,
  application_reason TEXT,
  additional_info TEXT,
  application_status TEXT NOT NULL DEFAULT 'PENDING_APPROVAL'
    CHECK (application_status IN ('PENDING_APPROVAL', 'APPROVED', 'REJECTED', 'SUSPENDED', 'REVOKED')),
  rejection_reason TEXT,
  reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_dl_apps_user ON public.district_lead_applications(user_id);
CREATE INDEX IF NOT EXISTS idx_dl_apps_status ON public.district_lead_applications(application_status);
CREATE INDEX IF NOT EXISTS idx_dl_apps_district ON public.district_lead_applications(requested_district);
CREATE INDEX IF NOT EXISTS idx_dl_apps_created ON public.district_lead_applications(created_at DESC);
DROP TRIGGER IF EXISTS trigger_district_lead_apps_updated_at ON public.district_lead_applications;
CREATE TRIGGER trigger_district_lead_apps_updated_at
  BEFORE UPDATE ON public.district_lead_applications
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

ALTER TABLE public.district_lead_applications ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "district_lead_apps_select_policy" ON public.district_lead_applications;
CREATE POLICY "district_lead_apps_select_policy" ON public.district_lead_applications
  FOR SELECT TO authenticated USING (public.is_state_admin() OR user_id = (SELECT auth.uid()));
DROP POLICY IF EXISTS "district_lead_apps_insert_policy" ON public.district_lead_applications;
CREATE POLICY "district_lead_apps_insert_policy" ON public.district_lead_applications
  FOR INSERT TO authenticated WITH CHECK (false);
DROP POLICY IF EXISTS "district_lead_apps_update_policy" ON public.district_lead_applications;
CREATE POLICY "district_lead_apps_update_policy" ON public.district_lead_applications
  FOR UPDATE TO authenticated USING (false);
DROP POLICY IF EXISTS "district_lead_apps_delete_policy" ON public.district_lead_applications;
CREATE POLICY "district_lead_apps_delete_policy" ON public.district_lead_applications
  FOR DELETE TO authenticated USING (false);

-- 7. center_assignments
CREATE TABLE IF NOT EXISTS public.center_assignments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  center_id UUID NOT NULL REFERENCES public.centers(id) ON DELETE CASCADE,
  incharge_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  assigned_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  assigned_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  is_active BOOLEAN NOT NULL DEFAULT true,
  ended_at TIMESTAMPTZ,
  notes TEXT
);
CREATE INDEX IF NOT EXISTS idx_center_assignments_center ON public.center_assignments(center_id);
CREATE INDEX IF NOT EXISTS idx_center_assignments_incharge ON public.center_assignments(incharge_id);
CREATE INDEX IF NOT EXISTS idx_center_assignments_active ON public.center_assignments(center_id, is_active);

ALTER TABLE public.center_assignments ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "center_assignments_select_policy" ON public.center_assignments;
CREATE POLICY "center_assignments_select_policy" ON public.center_assignments
  FOR SELECT TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR incharge_id = (SELECT auth.uid()) OR public.can_view_center(center_id)
    )
  );
DROP POLICY IF EXISTS "center_assignments_deny_client_insert" ON public.center_assignments;
CREATE POLICY "center_assignments_deny_client_insert" ON public.center_assignments
  FOR INSERT TO authenticated WITH CHECK (false);
DROP POLICY IF EXISTS "center_assignments_deny_client_update" ON public.center_assignments;
CREATE POLICY "center_assignments_deny_client_update" ON public.center_assignments
  FOR UPDATE TO authenticated USING (false);
DROP POLICY IF EXISTS "center_assignments_deny_client_delete" ON public.center_assignments;
CREATE POLICY "center_assignments_deny_client_delete" ON public.center_assignments
  FOR DELETE TO authenticated USING (false);

-- 8. role_change_audit
CREATE TABLE IF NOT EXISTS public.role_change_audit (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  previous_role TEXT NOT NULL,
  new_role TEXT NOT NULL,
  previous_district TEXT,
  new_district TEXT,
  previous_center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  new_center_id UUID REFERENCES public.centers(id) ON DELETE SET NULL,
  changed_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  reason TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_role_change_user ON public.role_change_audit(user_id);
CREATE INDEX IF NOT EXISTS idx_role_change_changed_by ON public.role_change_audit(changed_by);
CREATE INDEX IF NOT EXISTS idx_role_change_created ON public.role_change_audit(created_at DESC);

ALTER TABLE public.role_change_audit ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "role_change_audit_select_admin" ON public.role_change_audit;
CREATE POLICY "role_change_audit_select_admin" ON public.role_change_audit
  FOR SELECT TO authenticated USING (public.is_state_admin() AND public.current_user_is_active());

-- 9. Reload PostgREST schema cache
NOTIFY pgrst, 'reload schema';
