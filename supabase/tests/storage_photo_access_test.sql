-- ==============================================================================
-- PSSM ODISHA COORDINATOR HUB - STORAGE RLS SECURITY VERIFICATION TEST SUITE
-- ==============================================================================
-- File: supabase/tests/storage_photo_access_test.sql
--
-- What this test script does:
-- Verifies the Row Level Security (RLS) policy `storage_read_prachar_photos` on
-- the private 'prachar-photos' storage bucket across all operational user roles:
-- 1. State Admin (statewide access)
-- 2. Report Author (own report photos)
-- 3. District Coordinator (assigned district only)
-- 4. Other District Coordinator (denied across district boundaries)
-- 5. Center In-charge (assigned Kendra only)
-- 6. Other Center In-charge (denied across different Kendras)
-- 7. Other Volunteer in the same district (strictly denied non-author photos)
-- 8. Inactive user (strictly denied)
-- 9. Anonymous / unauthenticated caller (strictly denied)
--
-- How it works:
-- 1. Creates valid authenticated users in `auth.users` (respecting foreign keys).
-- 2. Configures role and district in `public.profiles`.
-- 3. Creates test centers, prachar reports, and mock storage objects.
-- 4. Switches session identity (`SET LOCAL ROLE` and `request.jwt.claims`) for each test.
-- 5. Executes real SELECT queries against `storage.objects` under each user's context.
-- 6. Asserts expected count (1, 2, or 0) for each role.
-- 7. Automatically rolls back (ROLLBACK) so NO test data is saved in production.
--
-- How to run:
-- Copy and paste this entire script into the Supabase Dashboard SQL Editor and click Run.
-- ==============================================================================

BEGIN;

DO $$
DECLARE
  -- Test user IDs (valid UUIDs)
  v_admin_id UUID := gen_random_uuid();
  v_cuttack_dc_id UUID := gen_random_uuid();
  v_puri_dc_id UUID := gen_random_uuid();
  v_cuttack_incharge_id UUID := gen_random_uuid();
  v_khordha_incharge_id UUID := gen_random_uuid();
  v_author_vol_id UUID := gen_random_uuid();
  v_other_cuttack_vol_id UUID := gen_random_uuid();
  v_inactive_user_id UUID := gen_random_uuid();

  -- Test Center IDs
  v_center_cuttack_id UUID := gen_random_uuid();
  v_center_khordha_id UUID := gen_random_uuid();

  -- Test Report IDs
  v_report_cuttack_id UUID := gen_random_uuid();
  v_report_puri_id UUID := gen_random_uuid();

  -- Storage Object Paths
  v_path_cuttack TEXT;
  v_path_puri TEXT;

  -- Test assertion counter
  v_observed_count INT;
BEGIN
  RAISE NOTICE '=============================================================';
  RAISE NOTICE 'STARTING STORAGE RLS ROLE ACCESS VERIFICATION SUITE';
  RAISE NOTICE '=============================================================';

  -- ---------------------------------------------------------------------------
  -- SETUP STEP 1: Insert test users into auth.users (satisfies foreign key)
  -- ---------------------------------------------------------------------------
  INSERT INTO auth.users (id, instance_id, aud, role, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
  VALUES
    (v_admin_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test_admin@pssmo.org', 'fake_hash', now(), '{"provider":"email"}', '{"full_name":"Test State Admin"}', now(), now()),
    (v_cuttack_dc_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test_dc_cuttack@pssmo.org', 'fake_hash', now(), '{"provider":"email"}', '{"full_name":"Test Cuttack DC"}', now(), now()),
    (v_puri_dc_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test_dc_puri@pssmo.org', 'fake_hash', now(), '{"provider":"email"}', '{"full_name":"Test Puri DC"}', now(), now()),
    (v_cuttack_incharge_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test_incharge_cuttack@pssmo.org', 'fake_hash', now(), '{"provider":"email"}', '{"full_name":"Test Cuttack Incharge"}', now(), now()),
    (v_khordha_incharge_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test_incharge_khordha@pssmo.org', 'fake_hash', now(), '{"provider":"email"}', '{"full_name":"Test Khordha Incharge"}', now(), now()),
    (v_author_vol_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test_author_vol@pssmo.org', 'fake_hash', now(), '{"provider":"email"}', '{"full_name":"Test Author Volunteer"}', now(), now()),
    (v_other_cuttack_vol_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test_other_vol@pssmo.org', 'fake_hash', now(), '{"provider":"email"}', '{"full_name":"Test Other Cuttack Vol"}', now(), now()),
    (v_inactive_user_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'test_inactive@pssmo.org', 'fake_hash', now(), '{"provider":"email"}', '{"full_name":"Test Inactive User"}', now(), now());

  -- ---------------------------------------------------------------------------
  -- SETUP STEP 2: Configure test centers in public.centers
  -- ---------------------------------------------------------------------------
  INSERT INTO public.centers (id, name, district, center_type, status)
  VALUES
    (v_center_cuttack_id, 'Mahanadi Maitreya Kendra', 'Cuttack', 'Pyramid Kendra', 'active'),
    (v_center_khordha_id, 'Maha Pyramid Kendra', 'Khordha (Bhubaneswar)', 'Pyramid Kendra', 'active');

  -- ---------------------------------------------------------------------------
  -- SETUP STEP 3: Configure profile roles, districts, and centers in public.profiles
  -- (Trigger on_auth_user_created automatically inserted base profiles)
  -- ---------------------------------------------------------------------------
  UPDATE public.profiles SET role = 'state_admin', assigned_district = NULL, assigned_center_id = NULL, is_active = true WHERE id = v_admin_id;
  UPDATE public.profiles SET role = 'district_coordinator', assigned_district = 'Cuttack', assigned_center_id = NULL, is_active = true WHERE id = v_cuttack_dc_id;
  UPDATE public.profiles SET role = 'district_coordinator', assigned_district = 'Puri', assigned_center_id = NULL, is_active = true WHERE id = v_puri_dc_id;
  UPDATE public.profiles SET role = 'center_incharge', assigned_district = 'Cuttack', assigned_center_id = v_center_cuttack_id, is_active = true WHERE id = v_cuttack_incharge_id;
  UPDATE public.profiles SET role = 'center_incharge', assigned_district = 'Khordha (Bhubaneswar)', assigned_center_id = v_center_khordha_id, is_active = true WHERE id = v_khordha_incharge_id;
  UPDATE public.profiles SET role = 'master_volunteer', assigned_district = 'Cuttack', assigned_center_id = NULL, is_active = true WHERE id = v_author_vol_id;
  UPDATE public.profiles SET role = 'master_volunteer', assigned_district = 'Cuttack', assigned_center_id = NULL, is_active = true WHERE id = v_other_cuttack_vol_id;
  UPDATE public.profiles SET role = 'master_volunteer', assigned_district = 'Cuttack', assigned_center_id = NULL, is_active = false WHERE id = v_inactive_user_id;

  -- ---------------------------------------------------------------------------
  -- SETUP STEP 4: Create test prachar reports
  -- Report A: Cuttack district, linked to Kendra, authored by v_author_vol_id
  -- Report B: Puri district, no center, authored by v_admin_id
  -- ---------------------------------------------------------------------------
  INSERT INTO public.prachar_reports (id, author_id, district, center_id, location_name, activity_date, status)
  VALUES
    (v_report_cuttack_id, v_author_vol_id, 'Cuttack', v_center_cuttack_id, 'Athagarh High School', CURRENT_DATE, 'submitted'),
    (v_report_puri_id, v_admin_id, 'Puri', NULL, 'Puri Beach Camp', CURRENT_DATE, 'submitted');

  -- ---------------------------------------------------------------------------
  -- SETUP STEP 5: Insert test storage objects in private bucket 'prachar-photos'
  -- ---------------------------------------------------------------------------
  v_path_cuttack := v_author_vol_id::text || '/' || v_report_cuttack_id::text || '/photo_banner.jpg';
  v_path_puri := v_admin_id::text || '/' || v_report_puri_id::text || '/photo_session.jpg';

  INSERT INTO storage.objects (id, bucket_id, name, owner)
  VALUES
    (gen_random_uuid(), 'prachar-photos', v_path_cuttack, v_author_vol_id),
    (gen_random_uuid(), 'prachar-photos', v_path_puri, v_admin_id);

  RAISE NOTICE 'Test fixtures initialized successfully.';
  RAISE NOTICE '-------------------------------------------------------------';

  -- ===========================================================================
  -- TEST SCENARIO 1: State Admin
  -- Expected: Must see ALL photos across all 30 districts (count = 2).
  -- ===========================================================================
  PERFORM set_config('role', 'authenticated', true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_admin_id::text, 'role', 'authenticated')::text, true);
  PERFORM set_config('request.jwt.claim.sub', v_admin_id::text, true);
  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);

  SELECT COUNT(*) INTO v_observed_count
  FROM storage.objects
  WHERE bucket_id = 'prachar-photos';

  IF v_observed_count != 2 THEN
    RAISE EXCEPTION 'TEST 1 FAILED [State Admin]: Expected 2 photos, observed %', v_observed_count;
  END IF;
  RAISE NOTICE '✓ TEST 1 PASSED: State Admin sees all photos statewide (count = 2).';

  -- ===========================================================================
  -- TEST SCENARIO 2: Report Author (Master / Volunteer)
  -- Expected: Must see ONLY their own report photos (count = 1).
  -- ===========================================================================
  PERFORM set_config('role', 'authenticated', true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_author_vol_id::text, 'role', 'authenticated')::text, true);
  PERFORM set_config('request.jwt.claim.sub', v_author_vol_id::text, true);
  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);

  SELECT COUNT(*) INTO v_observed_count
  FROM storage.objects
  WHERE bucket_id = 'prachar-photos';

  IF v_observed_count != 1 THEN
    RAISE EXCEPTION 'TEST 2 FAILED [Report Author]: Expected 1 photo (own), observed %', v_observed_count;
  END IF;
  RAISE NOTICE '✓ TEST 2 PASSED: Report Author sees only their own report photos (count = 1).';

  -- ===========================================================================
  -- TEST SCENARIO 3: District Coordinator for Cuttack
  -- Expected: Must see Cuttack report photo, NOT Puri photo (count = 1).
  -- ===========================================================================
  PERFORM set_config('role', 'authenticated', true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_cuttack_dc_id::text, 'role', 'authenticated')::text, true);
  PERFORM set_config('request.jwt.claim.sub', v_cuttack_dc_id::text, true);
  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);

  SELECT COUNT(*) INTO v_observed_count
  FROM storage.objects
  WHERE bucket_id = 'prachar-photos';

  IF v_observed_count != 1 THEN
    RAISE EXCEPTION 'TEST 3 FAILED [Cuttack DC]: Expected 1 photo (Cuttack), observed %', v_observed_count;
  END IF;
  RAISE NOTICE '✓ TEST 3 PASSED: District Coordinator sees photos in their assigned district (count = 1).';

  -- ===========================================================================
  -- TEST SCENARIO 4: District Coordinator for Puri
  -- Expected: Must see Puri report photo, NOT Cuttack photo (count = 1).
  -- ===========================================================================
  PERFORM set_config('role', 'authenticated', true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_puri_dc_id::text, 'role', 'authenticated')::text, true);
  PERFORM set_config('request.jwt.claim.sub', v_puri_dc_id::text, true);
  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);

  SELECT COUNT(*) INTO v_observed_count
  FROM storage.objects
  WHERE bucket_id = 'prachar-photos';

  IF v_observed_count != 1 THEN
    RAISE EXCEPTION 'TEST 4 FAILED [Puri DC]: Expected 1 photo (Puri), observed %', v_observed_count;
  END IF;
  RAISE NOTICE '✓ TEST 4 PASSED: Puri DC sees only Puri photos, blocked from Cuttack (count = 1).';

  -- ===========================================================================
  -- TEST SCENARIO 5: Center In-charge for Cuttack Kendra
  -- Expected: Must see Cuttack report photo linked to their Kendra (count = 1).
  -- ===========================================================================
  PERFORM set_config('role', 'authenticated', true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_cuttack_incharge_id::text, 'role', 'authenticated')::text, true);
  PERFORM set_config('request.jwt.claim.sub', v_cuttack_incharge_id::text, true);
  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);

  SELECT COUNT(*) INTO v_observed_count
  FROM storage.objects
  WHERE bucket_id = 'prachar-photos';

  IF v_observed_count != 1 THEN
    RAISE EXCEPTION 'TEST 5 FAILED [Cuttack Incharge]: Expected 1 photo (assigned Kendra), observed %', v_observed_count;
  END IF;
  RAISE NOTICE '✓ TEST 5 PASSED: Center In-charge sees photos linked to their assigned Kendra (count = 1).';

  -- ===========================================================================
  -- TEST SCENARIO 6: Center In-charge for a DIFFERENT Kendra (Khordha)
  -- Expected: Must see ZERO photos (count = 0).
  -- ===========================================================================
  PERFORM set_config('role', 'authenticated', true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_khordha_incharge_id::text, 'role', 'authenticated')::text, true);
  PERFORM set_config('request.jwt.claim.sub', v_khordha_incharge_id::text, true);
  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);

  SELECT COUNT(*) INTO v_observed_count
  FROM storage.objects
  WHERE bucket_id = 'prachar-photos';

  IF v_observed_count != 0 THEN
    RAISE EXCEPTION 'TEST 6 FAILED [Khordha Incharge]: Expected 0 photos, observed %', v_observed_count;
  END IF;
  RAISE NOTICE '✓ TEST 6 PASSED: Center In-charge blocked from photos of other centers (count = 0).';

  -- ===========================================================================
  -- TEST SCENARIO 7: Another Volunteer in Cuttack (Same district, NOT the author)
  -- Expected: Must see ZERO photos (count = 0).
  -- This specifically verifies resolution of the security vulnerability.
  -- ===========================================================================
  PERFORM set_config('role', 'authenticated', true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_other_cuttack_vol_id::text, 'role', 'authenticated')::text, true);
  PERFORM set_config('request.jwt.claim.sub', v_other_cuttack_vol_id::text, true);
  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);

  SELECT COUNT(*) INTO v_observed_count
  FROM storage.objects
  WHERE bucket_id = 'prachar-photos';

  IF v_observed_count != 0 THEN
    RAISE EXCEPTION 'TEST 7 FAILED [Other Volunteer]: Expected 0 photos, observed %', v_observed_count;
  END IF;
  RAISE NOTICE '✓ TEST 7 PASSED: Non-author volunteer in same district is strictly DENIED (count = 0).';

  -- ===========================================================================
  -- TEST SCENARIO 8: Inactive User
  -- Expected: Must see ZERO photos (count = 0).
  -- ===========================================================================
  PERFORM set_config('role', 'authenticated', true);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_inactive_user_id::text, 'role', 'authenticated')::text, true);
  PERFORM set_config('request.jwt.claim.sub', v_inactive_user_id::text, true);
  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);

  SELECT COUNT(*) INTO v_observed_count
  FROM storage.objects
  WHERE bucket_id = 'prachar-photos';

  IF v_observed_count != 0 THEN
    RAISE EXCEPTION 'TEST 8 FAILED [Inactive User]: Expected 0 photos, observed %', v_observed_count;
  END IF;
  RAISE NOTICE '✓ TEST 8 PASSED: Inactive account is strictly DENIED (count = 0).';

  -- ===========================================================================
  -- TEST SCENARIO 9: Anonymous / Public Access (role = 'anon')
  -- Expected: Must see ZERO photos (count = 0).
  -- ===========================================================================
  PERFORM set_config('role', 'anon', true);
  PERFORM set_config('request.jwt.claims', '{"role": "anon"}', true);
  PERFORM set_config('request.jwt.claim.sub', '', true);
  PERFORM set_config('request.jwt.claim.role', 'anon', true);

  SELECT COUNT(*) INTO v_observed_count
  FROM storage.objects
  WHERE bucket_id = 'prachar-photos';

  IF v_observed_count != 0 THEN
    RAISE EXCEPTION 'TEST 9 FAILED [Anonymous]: Expected 0 photos, observed %', v_observed_count;
  END IF;
  RAISE NOTICE '✓ TEST 9 PASSED: Anonymous caller is strictly DENIED (count = 0).';

  RAISE NOTICE '-------------------------------------------------------------';
  RAISE NOTICE 'ALL 9 STORAGE RLS SECURITY ASSERTIONS PASSED SUCCESSFULLY!';
  RAISE NOTICE '=============================================================';
END $$;

-- Clean rollback: leaves ZERO synthetic records or users in production database
ROLLBACK;

