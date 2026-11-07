-- ==============================================================================
-- PSSM ODISHA DHYAN PRACHARAK - PRE-PILOT PART A
-- ==============================================================================
-- Migration: 20261107050000_pre_pilot_part_a.sql
--
-- What this migration does:
-- 1. Adds unique immutable Member ID (`member_id`) with format 'PSSM-OD-000001'.
-- 2. Creates atomic database sequence `public.member_id_seq` starting at 1.
-- 3. Attaches automatic trigger `trigger_assign_member_id`:
--    - Assigns Member ID only when a profile is approved/active (`is_active = true`).
--    - Unapproved users receive no Member ID (`NULL`).
--    - Blocks any change or deletion of Member ID once assigned (even from State Admin).
-- 4. Adds personal profile fields:
--    - `address` TEXT (optional address / village / city)
--    - `preferred_language` TEXT NOT NULL DEFAULT 'odia' (CHECK IN 'odia', 'hindi', 'english')
--    - `bio` TEXT (optional short bio / seva interest)
--    - `photo_path` TEXT (profile photo path, storage comes in Part B)
-- 5. Updates `guard_profile_updates()` trigger so users can only update their own
--    personal fields (name, phone, address, language, bio) and CANNOT modify member_id,
--    role, district, center, or active status.
-- 6. Safe deterministic backfill of Member IDs for existing approved profiles.
-- 7. Provides secure RPC `update_my_profile` for atomic self-updates.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. Profile Schema Extensions
-- ------------------------------------------------------------------------------

-- Add columns to public.profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS member_id TEXT,
  ADD COLUMN IF NOT EXISTS address TEXT,
  ADD COLUMN IF NOT EXISTS preferred_language TEXT NOT NULL DEFAULT 'odia',
  ADD COLUMN IF NOT EXISTS bio TEXT,
  ADD COLUMN IF NOT EXISTS photo_path TEXT;

-- Language constraint
ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS profiles_preferred_language_check;
ALTER TABLE public.profiles ADD CONSTRAINT profiles_preferred_language_check
  CHECK (preferred_language IN ('odia', 'hindi', 'english'));

-- Unique index for Member ID (sparse for non-null active members)
CREATE UNIQUE INDEX IF NOT EXISTS idx_profiles_member_id
  ON public.profiles(member_id) WHERE member_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_profiles_lang ON public.profiles(preferred_language);

-- ------------------------------------------------------------------------------
-- 2. Member ID Sequence
-- ------------------------------------------------------------------------------
CREATE SEQUENCE IF NOT EXISTS public.member_id_seq START WITH 1 INCREMENT BY 1;

-- ------------------------------------------------------------------------------
-- 3. Automatic Member ID Assignment Trigger & Immutability Enforcement
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_member_id_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  -- INSERT OPERATION
  IF TG_OP = 'INSERT' THEN
    IF NEW.is_active = true THEN
      NEW.member_id := 'PSSM-OD-' || lpad(nextval('public.member_id_seq')::text, 6, '0');
    ELSE
      -- Unapproved users get NO member ID
      NEW.member_id := NULL;
    END IF;
    RETURN NEW;
  END IF;

  -- UPDATE OPERATION
  -- Rule 1: Member ID is strictly immutable once assigned. Even State Admin cannot change it.
  IF OLD.member_id IS NOT NULL AND NEW.member_id IS DISTINCT FROM OLD.member_id THEN
    RAISE EXCEPTION 'Access denied: Member ID % is immutable and cannot be modified or cleared.', OLD.member_id;
  END IF;

  -- Rule 2: If profile becomes approved (active) and had no member_id, generate next sequence:
  IF (OLD.member_id IS NULL OR OLD.member_id = '') AND NEW.is_active = true THEN
    NEW.member_id := 'PSSM-OD-' || lpad(nextval('public.member_id_seq')::text, 6, '0');
  END IF;

  -- Rule 3: If profile remains unapproved/inactive, member_id must remain NULL
  IF NEW.is_active = false AND (OLD.member_id IS NULL OR OLD.member_id = '') THEN
    NEW.member_id := NULL;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_assign_member_id ON public.profiles;
CREATE TRIGGER trigger_assign_member_id
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_member_id_assignment();

-- ------------------------------------------------------------------------------
-- 4. Strengthen Profile Updates Guard
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.guard_profile_updates()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, pg_temp
AS $$
BEGIN
  -- 1. Universal Immutability: Member ID cannot be modified by ANY user once set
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
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trigger_guard_profile_updates ON public.profiles;
CREATE TRIGGER trigger_guard_profile_updates
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_profile_updates();

-- ------------------------------------------------------------------------------
-- 5. Backfill Existing Approved Profiles Safely
-- ------------------------------------------------------------------------------
DO $$
DECLARE
  v_rec RECORD;
BEGIN
  FOR v_rec IN (
    SELECT id
    FROM public.profiles
    WHERE is_active = true AND (member_id IS NULL OR member_id = '')
    ORDER BY created_at ASC
  ) LOOP
    UPDATE public.profiles
    SET member_id = 'PSSM-OD-' || lpad(nextval('public.member_id_seq')::text, 6, '0')
    WHERE id = v_rec.id;
  END LOOP;
END $$;

-- ------------------------------------------------------------------------------
-- 6. Secure Self-Update RPC: `update_my_profile`
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.update_my_profile(
  p_full_name TEXT,
  p_phone TEXT DEFAULT NULL,
  p_address TEXT DEFAULT NULL,
  p_preferred_language TEXT DEFAULT 'odia',
  p_bio TEXT DEFAULT NULL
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

  UPDATE public.profiles
  SET full_name = v_clean_name,
      phone = NULLIF(trim(p_phone), ''),
      address = NULLIF(trim(p_address), ''),
      preferred_language = v_clean_lang,
      bio = NULLIF(trim(p_bio), ''),
      updated_at = timezone('utc'::text, now())
  WHERE id = v_caller_id;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'Profile updated successfully.'
  );
END;
$$;

REVOKE ALL ON FUNCTION public.update_my_profile FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_my_profile TO authenticated;

