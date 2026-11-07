-- ==============================================================================
-- PSSM ODISHA COORDINATOR HUB - PHASE 8: MATERIALS & DISTRIBUTION MANAGEMENT
-- ==============================================================================
-- Migration: 20261107040000_phase8_materials_and_distribution.sql
--
-- What this migration does:
-- 1. Creates `materials` catalogue table (meditation books, pamphlets, caps, posters, banners).
-- 2. Creates `material_stock` inventory table (state warehouse, district, and center stock levels).
-- 3. Creates `material_requests` table (district & center coordinator distribution requests).
-- 4. Creates `material_transactions` table (immutable audit trail of additions, dispatches, receipts, adjustments).
-- 5. Hardens Row Level Security (RLS) on all 4 tables:
--    - Direct table updates on `material_stock` are 100% REVOKED from client roles.
--    - All stock changes MUST occur via atomic SECURITY DEFINER RPC functions.
--    - Non-negative stock constraints enforced at database level (quantity_available >= 0).
-- 6. Adds atomic RPC functions with audit logging for:
--    - `admin_add_or_adjust_stock`
--    - `admin_approve_material_request`
--    - `admin_reject_material_request`
--    - `user_cancel_material_request`
--    - `dispatch_material_stock`
--    - `confirm_material_receipt`
--
-- How to apply:
-- Run this script in the Supabase Dashboard SQL Editor.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. Table: public.materials (Materials & Literature Catalogue)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.materials (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  category TEXT NOT NULL CHECK (category IN ('books', 'pamphlets', 'caps', 'posters', 'banners', 'audio_video', 'other')),
  language TEXT NOT NULL DEFAULT 'odia' CHECK (language IN ('odia', 'hindi', 'english', 'multilingual', 'none')),
  unit_of_measure TEXT NOT NULL DEFAULT 'pieces' CHECK (unit_of_measure IN ('pieces', 'bundles', 'boxes', 'sets', 'rolls')),
  minimum_stock_level INTEGER NOT NULL DEFAULT 50 CHECK (minimum_stock_level >= 0),
  description TEXT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Optimization indexes
CREATE INDEX IF NOT EXISTS idx_materials_category ON public.materials(category);
CREATE INDEX IF NOT EXISTS idx_materials_language ON public.materials(language);
CREATE INDEX IF NOT EXISTS idx_materials_is_active ON public.materials(is_active);
CREATE INDEX IF NOT EXISTS idx_materials_name ON public.materials(name);

-- Auto updated_at trigger
DROP TRIGGER IF EXISTS trigger_materials_updated_at ON public.materials;
CREATE TRIGGER trigger_materials_updated_at
  BEFORE UPDATE ON public.materials
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ------------------------------------------------------------------------------
-- 2. Table: public.material_stock (Multi-Tier Inventory Levels)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.material_stock (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  material_id UUID NOT NULL REFERENCES public.materials(id) ON DELETE CASCADE,
  district TEXT NOT NULL, -- e.g. 'State HQ' for central warehouse or district name
  center_id UUID REFERENCES public.centers(id) ON DELETE CASCADE, -- NULL for district/state warehouse
  quantity_available INTEGER NOT NULL DEFAULT 0 CHECK (quantity_available >= 0),
  last_updated_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Ensure only one stock record exists per material per physical location
CREATE UNIQUE INDEX IF NOT EXISTS idx_material_stock_location
  ON public.material_stock (material_id, district, COALESCE(center_id, '00000000-0000-0000-0000-000000000000'::uuid));

CREATE INDEX IF NOT EXISTS idx_material_stock_district ON public.material_stock(district);
CREATE INDEX IF NOT EXISTS idx_material_stock_center ON public.material_stock(center_id);
CREATE INDEX IF NOT EXISTS idx_material_stock_qty ON public.material_stock(quantity_available);

-- Auto updated_at trigger
DROP TRIGGER IF EXISTS trigger_material_stock_updated_at ON public.material_stock;
CREATE TRIGGER trigger_material_stock_updated_at
  BEFORE UPDATE ON public.material_stock
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ------------------------------------------------------------------------------
-- 3. Table: public.material_requests (Distribution Requisitions)
-- ------------------------------------------------------------------------------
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
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Ensure Phase 8 columns exist and constraint is updated if table was previously created in Phase 2
ALTER TABLE public.material_requests
  ADD COLUMN IF NOT EXISTS material_id UUID REFERENCES public.materials(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS requested_quantity INTEGER CHECK (requested_quantity > 0),
  ADD COLUMN IF NOT EXISTS purpose TEXT,
  ADD COLUMN IF NOT EXISTS request_status TEXT DEFAULT 'submitted',
  ADD COLUMN IF NOT EXISTS admin_note TEXT;

ALTER TABLE public.material_requests DROP CONSTRAINT IF EXISTS material_requests_request_status_check;
ALTER TABLE public.material_requests DROP CONSTRAINT IF EXISTS material_requests_status_check;
ALTER TABLE public.material_requests ADD CONSTRAINT material_requests_request_status_check
  CHECK (request_status IN ('draft', 'submitted', 'approved', 'partially_fulfilled', 'fulfilled', 'rejected', 'cancelled', 'pending', 'dispatched', 'delivered'));

CREATE INDEX IF NOT EXISTS idx_mat_req_requester ON public.material_requests(requester_id);
CREATE INDEX IF NOT EXISTS idx_mat_req_district ON public.material_requests(district);
CREATE INDEX IF NOT EXISTS idx_mat_req_center ON public.material_requests(center_id);
CREATE INDEX IF NOT EXISTS idx_mat_req_status ON public.material_requests(request_status);
CREATE INDEX IF NOT EXISTS idx_mat_req_material ON public.material_requests(material_id);
CREATE INDEX IF NOT EXISTS idx_mat_req_created ON public.material_requests(created_at DESC);

-- Auto updated_at trigger
DROP TRIGGER IF EXISTS trigger_material_requests_updated_at ON public.material_requests;
CREATE TRIGGER trigger_material_requests_updated_at
  BEFORE UPDATE ON public.material_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_updated_at();

-- ------------------------------------------------------------------------------
-- 4. Table: public.material_transactions (Immutable Movement Audit Log)
-- ------------------------------------------------------------------------------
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
  created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_mat_tx_material ON public.material_transactions(material_id);
CREATE INDEX IF NOT EXISTS idx_mat_tx_from_district ON public.material_transactions(from_district);
CREATE INDEX IF NOT EXISTS idx_mat_tx_to_district ON public.material_transactions(to_district);
CREATE INDEX IF NOT EXISTS idx_mat_tx_request ON public.material_transactions(linked_request_id);
CREATE INDEX IF NOT EXISTS idx_mat_tx_type ON public.material_transactions(transaction_type);
CREATE INDEX IF NOT EXISTS idx_mat_tx_created ON public.material_transactions(created_at DESC);

-- ------------------------------------------------------------------------------
-- 5. Row Level Security (RLS) Configuration
-- ------------------------------------------------------------------------------

-- 5.1 MATERIALS
ALTER TABLE public.materials ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "materials_select_authenticated" ON public.materials;
DROP POLICY IF EXISTS "materials_write_state_admin" ON public.materials;

-- Any active internal coordinator may view the materials catalogue
CREATE POLICY "materials_select_authenticated"
  ON public.materials
  FOR SELECT
  TO authenticated
  USING (public.current_user_is_active());

-- Only State Administrators may add, update, or remove catalogue items
CREATE POLICY "materials_write_state_admin"
  ON public.materials
  FOR ALL
  TO authenticated
  USING (public.is_state_admin() AND public.current_user_is_active())
  WITH CHECK (public.is_state_admin() AND public.current_user_is_active());

-- 5.2 MATERIAL STOCK
ALTER TABLE public.material_stock ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "material_stock_select_authorized" ON public.material_stock;
DROP POLICY IF EXISTS "material_stock_insert_disabled" ON public.material_stock;
DROP POLICY IF EXISTS "material_stock_update_disabled" ON public.material_stock;
DROP POLICY IF EXISTS "material_stock_delete_disabled" ON public.material_stock;

-- CRITICAL SECURITY RULE:
-- Direct table insertion, update, and deletion is completely blocked from client PostgREST calls.
-- All stock mutations MUST be executed via the atomic SECURITY DEFINER RPCs below.
REVOKE INSERT, UPDATE, DELETE ON public.material_stock FROM PUBLIC, anon, authenticated;

-- Stock read policy strictly enforces district & center boundaries
CREATE POLICY "material_stock_select_authorized"
  ON public.material_stock
  FOR SELECT
  TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (public.current_user_role() = 'district_coordinator' AND district = public.current_user_district()) OR
      (public.current_user_role() IN ('center_incharge', 'master_volunteer') AND center_id = public.current_user_center_id())
    )
  );

-- 5.3 MATERIAL REQUESTS
ALTER TABLE public.material_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "material_requests_select_authorized" ON public.material_requests;
DROP POLICY IF EXISTS "material_requests_insert_authorized" ON public.material_requests;
DROP POLICY IF EXISTS "material_requests_update_authorized" ON public.material_requests;
DROP POLICY IF EXISTS "material_requests_delete_authorized" ON public.material_requests;

-- Request read policy
CREATE POLICY "material_requests_select_authorized"
  ON public.material_requests
  FOR SELECT
  TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (public.current_user_role() = 'district_coordinator' AND district = public.current_user_district()) OR
      (public.current_user_role() = 'center_incharge' AND (center_id = public.current_user_center_id() OR requester_id = (SELECT auth.uid()))) OR
      (public.current_user_role() = 'master_volunteer' AND requester_id = (SELECT auth.uid()))
    )
  );

-- Requisition creation policy
CREATE POLICY "material_requests_insert_authorized"
  ON public.material_requests
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.current_user_is_active() AND
    requester_id = (SELECT auth.uid()) AND (
      public.is_state_admin() OR
      (public.current_user_role() = 'district_coordinator' AND district = public.current_user_district()) OR
      (public.current_user_role() = 'center_incharge' AND center_id = public.current_user_center_id() AND district = public.current_user_district())
    )
  );

-- Requisition update policy (Draft / Submitted only by requester, or State Admin)
CREATE POLICY "material_requests_update_authorized"
  ON public.material_requests
  FOR UPDATE
  TO authenticated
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

-- Requisition deletion policy (Drafts only by requester, or State Admin)
CREATE POLICY "material_requests_delete_authorized"
  ON public.material_requests
  FOR DELETE
  TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (requester_id = (SELECT auth.uid()) AND request_status = 'draft')
    )
  );

-- 5.4 MATERIAL TRANSACTIONS
ALTER TABLE public.material_transactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "material_transactions_select_authorized" ON public.material_transactions;

-- Direct client mutation is blocked; recorded by RPC functions only
REVOKE INSERT, UPDATE, DELETE ON public.material_transactions FROM PUBLIC, anon, authenticated;

CREATE POLICY "material_transactions_select_authorized"
  ON public.material_transactions
  FOR SELECT
  TO authenticated
  USING (
    public.current_user_is_active() AND (
      public.is_state_admin() OR
      (public.current_user_role() = 'district_coordinator' AND (
        from_district = public.current_user_district() OR
        to_district = public.current_user_district()
      )) OR
      (public.current_user_role() = 'center_incharge' AND (
        from_center_id = public.current_user_center_id() OR
        to_center_id = public.current_user_center_id()
      ))
    )
  );

-- ------------------------------------------------------------------------------
-- 6. Atomic Inventory RPC Functions
-- ------------------------------------------------------------------------------

-- 6.1 RPC: Add Initial Stock or Adjust Stock (State Admin Only)
CREATE OR REPLACE FUNCTION public.admin_add_or_adjust_stock(
  p_material_id UUID,
  p_district TEXT,
  p_center_id UUID,
  p_quantity_change INTEGER,
  p_transaction_type TEXT,
  p_note TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_current_stock public.material_stock%ROWTYPE;
  v_new_qty INTEGER;
  v_mat RECORD;
  v_stock_id UUID;
  v_tx_id UUID;
BEGIN
  v_caller_id := (SELECT auth.uid());

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Unauthorized: Only an active State Administrator may add or adjust inventory stock.';
  END IF;

  SELECT * INTO v_mat FROM public.materials WHERE id = p_material_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Material not found.';
  END IF;

  IF p_transaction_type NOT IN ('stock_added', 'adjusted') THEN
    RAISE EXCEPTION 'Invalid transaction type for stock adjustment: %', p_transaction_type;
  END IF;

  -- Lock existing stock row if exists
  SELECT * INTO v_current_stock
  FROM public.material_stock
  WHERE material_id = p_material_id
    AND district = p_district
    AND (
      (center_id IS NULL AND p_center_id IS NULL) OR
      (center_id = p_center_id)
    )
  FOR UPDATE;

  IF FOUND THEN
    v_new_qty := v_current_stock.quantity_available + p_quantity_change;
    IF v_new_qty < 0 THEN
      RAISE EXCEPTION 'Insufficient stock: Current stock is %, cannot adjust by % (would result in %)',
        v_current_stock.quantity_available, p_quantity_change, v_new_qty;
    END IF;

    UPDATE public.material_stock
    SET quantity_available = v_new_qty,
        last_updated_by = v_caller_id,
        updated_at = timezone('utc'::text, now())
    WHERE id = v_current_stock.id
    RETURNING id INTO v_stock_id;
  ELSE
    IF p_quantity_change < 0 THEN
      RAISE EXCEPTION 'Cannot adjust new stock location with a negative quantity (%): record does not exist yet.', p_quantity_change;
    END IF;

    v_new_qty := p_quantity_change;

    INSERT INTO public.material_stock (
      material_id, district, center_id, quantity_available, last_updated_by
    ) VALUES (
      p_material_id, p_district, p_center_id, v_new_qty, v_caller_id
    )
    RETURNING id INTO v_stock_id;
  END IF;

  -- Record transaction
  INSERT INTO public.material_transactions (
    material_id, from_district, from_center_id, to_district, to_center_id,
    quantity, transaction_type, linked_request_id, note, recorded_by
  ) VALUES (
    p_material_id, NULL, NULL, p_district, p_center_id,
    abs(p_quantity_change), p_transaction_type, NULL, p_note, v_caller_id
  )
  RETURNING id INTO v_tx_id;

  -- Record audit log
  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, NULL, 'material_stock_adjusted',
    jsonb_build_object('material_id', p_material_id, 'district', p_district, 'center_id', p_center_id, 'old_quantity', COALESCE(v_current_stock.quantity_available, 0)),
    jsonb_build_object('material_id', p_material_id, 'district', p_district, 'center_id', p_center_id, 'new_quantity', v_new_qty, 'delta', p_quantity_change, 'transaction_id', v_tx_id),
    COALESCE(p_note, format('Adjusted stock of %s in %s by %s to %s', v_mat.name, p_district, p_quantity_change, v_new_qty))
  );

  RETURN jsonb_build_object(
    'success', true,
    'stock_id', v_stock_id,
    'new_quantity', v_new_qty,
    'message', format('Stock of %s updated successfully. New quantity available: %s', v_mat.name, v_new_qty)
  );
END;
$$;

-- 6.2 RPC: Approve Material Request (State Admin Only)
CREATE OR REPLACE FUNCTION public.admin_approve_material_request(
  p_request_id UUID,
  p_admin_note TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_req public.material_requests%ROWTYPE;
BEGIN
  v_caller_id := (SELECT auth.uid());

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Unauthorized: Only an active State Administrator may approve material requests.';
  END IF;

  SELECT * INTO v_req FROM public.material_requests WHERE id = p_request_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Material request not found.';
  END IF;

  IF v_req.request_status != 'submitted' THEN
    RAISE EXCEPTION 'Only submitted requests can be approved. Current status: %', v_req.request_status;
  END IF;

  UPDATE public.material_requests
  SET request_status = 'approved',
      admin_note = COALESCE(p_admin_note, admin_note),
      updated_at = timezone('utc'::text, now())
  WHERE id = p_request_id;

  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, v_req.requester_id, 'material_request_approved',
    jsonb_build_object('request_id', p_request_id, 'old_status', v_req.request_status),
    jsonb_build_object('request_id', p_request_id, 'status', 'approved', 'admin_note', p_admin_note),
    format('Approved material request for %s units in %s', v_req.requested_quantity, v_req.district)
  );

  RETURN jsonb_build_object('success', true, 'message', 'Material request approved successfully.');
END;
$$;

-- 6.3 RPC: Reject Material Request (State Admin Only)
CREATE OR REPLACE FUNCTION public.admin_reject_material_request(
  p_request_id UUID,
  p_admin_note TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_req public.material_requests%ROWTYPE;
BEGIN
  v_caller_id := (SELECT auth.uid());

  IF NOT (public.is_state_admin() AND public.current_user_is_active()) THEN
    RAISE EXCEPTION 'Unauthorized: Only an active State Administrator may reject material requests.';
  END IF;

  IF p_admin_note IS NULL OR trim(p_admin_note) = '' THEN
    RAISE EXCEPTION 'Rejection note is mandatory when rejecting a material request.';
  END IF;

  SELECT * INTO v_req FROM public.material_requests WHERE id = p_request_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Material request not found.';
  END IF;

  IF v_req.request_status NOT IN ('submitted', 'approved') THEN
    RAISE EXCEPTION 'Cannot reject request in status: %', v_req.request_status;
  END IF;

  UPDATE public.material_requests
  SET request_status = 'rejected',
      admin_note = p_admin_note,
      updated_at = timezone('utc'::text, now())
  WHERE id = p_request_id;

  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, v_req.requester_id, 'material_request_rejected',
    jsonb_build_object('request_id', p_request_id, 'old_status', v_req.request_status),
    jsonb_build_object('request_id', p_request_id, 'status', 'rejected', 'admin_note', p_admin_note),
    format('Rejected material request: %s', p_admin_note)
  );

  RETURN jsonb_build_object('success', true, 'message', 'Material request rejected.');
END;
$$;

-- 6.4 RPC: Cancel Material Request (Requester or State Admin)
CREATE OR REPLACE FUNCTION public.user_cancel_material_request(
  p_request_id UUID,
  p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_req public.material_requests%ROWTYPE;
BEGIN
  v_caller_id := (SELECT auth.uid());

  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized.';
  END IF;

  SELECT * INTO v_req FROM public.material_requests WHERE id = p_request_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Material request not found.';
  END IF;

  IF NOT (public.is_state_admin() OR v_req.requester_id = v_caller_id) THEN
    RAISE EXCEPTION 'Unauthorized: You can only cancel your own material requests.';
  END IF;

  IF v_req.request_status NOT IN ('draft', 'submitted') THEN
    RAISE EXCEPTION 'Cannot cancel request once approved or in fulfillment.';
  END IF;

  UPDATE public.material_requests
  SET request_status = 'cancelled',
      admin_note = COALESCE(admin_note || E'\n', '') || format('Cancelled: %s', COALESCE(p_reason, 'Cancelled by requester')),
      updated_at = timezone('utc'::text, now())
  WHERE id = p_request_id;

  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, v_req.requester_id, 'material_request_cancelled',
    jsonb_build_object('request_id', p_request_id, 'old_status', v_req.request_status),
    jsonb_build_object('request_id', p_request_id, 'status', 'cancelled'),
    COALESCE(p_reason, 'Material request cancelled by coordinator')
  );

  RETURN jsonb_build_object('success', true, 'message', 'Material request cancelled.');
END;
$$;

-- 6.5 RPC: Dispatch Material (Atomic Stock Decrement at Source & Transaction Log)
CREATE OR REPLACE FUNCTION public.dispatch_material_stock(
  p_material_id UUID,
  p_from_district TEXT,
  p_from_center_id UUID,
  p_to_district TEXT,
  p_to_center_id UUID,
  p_quantity INTEGER,
  p_linked_request_id UUID DEFAULT NULL,
  p_note TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_caller_role TEXT;
  v_caller_dist TEXT;
  v_source_stock public.material_stock%ROWTYPE;
  v_req public.material_requests%ROWTYPE;
  v_tx_id UUID;
  v_total_dispatched INTEGER;
BEGIN
  v_caller_id := (SELECT auth.uid());
  v_caller_role := public.current_user_role();
  v_caller_dist := public.current_user_district();

  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized.';
  END IF;

  -- Permission check: State Admin can dispatch from any location; District Coordinator can dispatch only from their district
  IF NOT (
    public.is_state_admin() OR
    (v_caller_role = 'district_coordinator' AND p_from_district = v_caller_dist)
  ) THEN
    RAISE EXCEPTION 'Unauthorized: You do not have permission to dispatch materials from %.', p_from_district;
  END IF;

  IF p_quantity <= 0 THEN
    RAISE EXCEPTION 'Dispatch quantity must be greater than zero.';
  END IF;

  -- If linked to request, verify request is approved or partially fulfilled
  IF p_linked_request_id IS NOT NULL THEN
    SELECT * INTO v_req FROM public.material_requests WHERE id = p_linked_request_id;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Linked material request not found.';
    END IF;
    IF v_req.request_status NOT IN ('approved', 'partially_fulfilled') THEN
      RAISE EXCEPTION 'Cannot dispatch against request with status: % (must be approved)', v_req.request_status;
    END IF;
  END IF;

  -- Lock and verify source inventory
  SELECT * INTO v_source_stock
  FROM public.material_stock
  WHERE material_id = p_material_id
    AND district = p_from_district
    AND (
      (center_id IS NULL AND p_from_center_id IS NULL) OR
      (center_id = p_from_center_id)
    )
  FOR UPDATE;

  IF NOT FOUND OR v_source_stock.quantity_available < p_quantity THEN
    RAISE EXCEPTION 'Insufficient stock: Available quantity at % is %, requested to dispatch %.',
      p_from_district, COALESCE(v_source_stock.quantity_available, 0), p_quantity;
  END IF;

  -- Deduct inventory from source warehouse
  UPDATE public.material_stock
  SET quantity_available = quantity_available - p_quantity,
      last_updated_by = v_caller_id,
      updated_at = timezone('utc'::text, now())
  WHERE id = v_source_stock.id;

  -- Record dispatch transaction
  INSERT INTO public.material_transactions (
    material_id, from_district, from_center_id, to_district, to_center_id,
    quantity, transaction_type, linked_request_id, note, recorded_by
  ) VALUES (
    p_material_id, p_from_district, p_from_center_id, p_to_district, p_to_center_id,
    p_quantity, 'dispatched', p_linked_request_id, p_note, v_caller_id
  )
  RETURNING id INTO v_tx_id;

  -- Update request fulfillment progress if linked
  IF p_linked_request_id IS NOT NULL THEN
    SELECT COALESCE(SUM(quantity), 0) INTO v_total_dispatched
    FROM public.material_transactions
    WHERE linked_request_id = p_linked_request_id AND transaction_type = 'dispatched';

    IF v_total_dispatched >= v_req.requested_quantity THEN
      UPDATE public.material_requests
      SET request_status = 'fulfilled', updated_at = timezone('utc'::text, now())
      WHERE id = p_linked_request_id;
    ELSE
      UPDATE public.material_requests
      SET request_status = 'partially_fulfilled', updated_at = timezone('utc'::text, now())
      WHERE id = p_linked_request_id;
    END IF;
  END IF;

  -- Record audit log
  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, v_req.requester_id, 'material_dispatched',
    jsonb_build_object('source_stock_before', v_source_stock.quantity_available),
    jsonb_build_object('transaction_id', v_tx_id, 'quantity', p_quantity, 'from_district', p_from_district, 'to_district', p_to_district),
    format('Dispatched %s units from %s to %s', p_quantity, p_from_district, p_to_district)
  );

  RETURN jsonb_build_object(
    'success', true,
    'transaction_id', v_tx_id,
    'remaining_source_stock', v_source_stock.quantity_available - p_quantity,
    'message', format('Successfully dispatched %s units to %s.', p_quantity, p_to_district)
  );
END;
$$;

-- 6.6 RPC: Confirm Material Receipt (Atomic Target Increment & Received Transaction)
CREATE OR REPLACE FUNCTION public.confirm_material_receipt(
  p_dispatch_transaction_id UUID,
  p_note TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
DECLARE
  v_caller_id UUID;
  v_caller_role TEXT;
  v_caller_dist TEXT;
  v_caller_center UUID;
  v_dispatch public.material_transactions%ROWTYPE;
  v_rx_tx_id UUID;
  v_stock_id UUID;
  v_new_stock_qty INTEGER;
BEGIN
  v_caller_id := (SELECT auth.uid());
  v_caller_role := public.current_user_role();
  v_caller_dist := public.current_user_district();
  v_caller_center := public.current_user_center_id();

  IF v_caller_id IS NULL OR NOT public.current_user_is_active() THEN
    RAISE EXCEPTION 'Unauthorized.';
  END IF;

  SELECT * INTO v_dispatch
  FROM public.material_transactions
  WHERE id = p_dispatch_transaction_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Dispatch transaction not found.';
  END IF;

  IF v_dispatch.transaction_type != 'dispatched' THEN
    RAISE EXCEPTION 'Transaction is not a dispatch (type: %).', v_dispatch.transaction_type;
  END IF;

  -- Verify caller has authority to confirm receipt for target location
  IF NOT (
    public.is_state_admin() OR
    (v_dispatch.to_center_id IS NOT NULL AND v_caller_center = v_dispatch.to_center_id) OR
    (v_caller_role = 'district_coordinator' AND v_dispatch.to_district = v_caller_dist)
  ) THEN
    RAISE EXCEPTION 'Unauthorized: You are not authorized to confirm receipt for % / %.',
      v_dispatch.to_district, COALESCE(v_dispatch.to_center_id::text, 'District Warehouse');
  END IF;

  -- Ensure receipt hasn't already been confirmed for this dispatch
  IF EXISTS (
    SELECT 1 FROM public.material_transactions
    WHERE transaction_type = 'received'
      AND note LIKE format('%%Confirmed receipt of dispatch %s%%', p_dispatch_transaction_id)
  ) THEN
    RAISE EXCEPTION 'Receipt for this dispatch transaction has already been confirmed.';
  END IF;

  -- Atomically upsert inventory at target location
  INSERT INTO public.material_stock (
    material_id, district, center_id, quantity_available, last_updated_by
  ) VALUES (
    v_dispatch.material_id, v_dispatch.to_district, v_dispatch.to_center_id, v_dispatch.quantity, v_caller_id
  )
  ON CONFLICT (material_id, district, COALESCE(center_id, '00000000-0000-0000-0000-000000000000'::uuid))
  DO UPDATE SET
    quantity_available = material_stock.quantity_available + EXCLUDED.quantity_available,
    last_updated_by = EXCLUDED.last_updated_by,
    updated_at = timezone('utc'::text, now())
  RETURNING id, quantity_available INTO v_stock_id, v_new_stock_qty;

  -- Record receipt transaction
  INSERT INTO public.material_transactions (
    material_id, from_district, from_center_id, to_district, to_center_id,
    quantity, transaction_type, linked_request_id, note, recorded_by
  ) VALUES (
    v_dispatch.material_id, v_dispatch.from_district, v_dispatch.from_center_id,
    v_dispatch.to_district, v_dispatch.to_center_id, v_dispatch.quantity,
    'received', v_dispatch.linked_request_id,
    format('Confirmed receipt of dispatch %s. %s', p_dispatch_transaction_id, COALESCE(p_note, '')),
    v_caller_id
  )
  RETURNING id INTO v_rx_tx_id;

  -- Record audit log
  INSERT INTO public.admin_audit_log (
    actor_id, target_user_id, action_type, old_values, new_values, notes
  ) VALUES (
    v_caller_id, NULL, 'material_receipt_confirmed',
    jsonb_build_object('dispatch_transaction_id', p_dispatch_transaction_id),
    jsonb_build_object('receipt_transaction_id', v_rx_tx_id, 'new_quantity', v_new_stock_qty),
    format('Confirmed receipt of %s units in %s', v_dispatch.quantity, v_dispatch.to_district)
  );

  RETURN jsonb_build_object(
    'success', true,
    'transaction_id', v_rx_tx_id,
    'new_stock_quantity', v_new_stock_qty,
    'message', format('Receipt confirmed. New stock available at destination: %s units.', v_new_stock_qty)
  );
END;
$$;

-- ------------------------------------------------------------------------------
-- 7. Grant Permissions to Authenticated Users for RPC Functions
-- ------------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.admin_add_or_adjust_stock FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_add_or_adjust_stock TO authenticated;

REVOKE ALL ON FUNCTION public.admin_approve_material_request FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_approve_material_request TO authenticated;

REVOKE ALL ON FUNCTION public.admin_reject_material_request FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_reject_material_request TO authenticated;

REVOKE ALL ON FUNCTION public.user_cancel_material_request FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.user_cancel_material_request TO authenticated;

REVOKE ALL ON FUNCTION public.dispatch_material_stock FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dispatch_material_stock TO authenticated;

REVOKE ALL ON FUNCTION public.confirm_material_receipt FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.confirm_material_receipt TO authenticated;
