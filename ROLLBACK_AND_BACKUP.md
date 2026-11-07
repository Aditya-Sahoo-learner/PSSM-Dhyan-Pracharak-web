# PSSM Odisha Dhyan Pracharak - Database Backup, Rollback & User Deactivation Guide

This operational guide provides step-by-step instructions for:
1. Exporting and backing up the PostgreSQL database before the pilot begins.
2. Restoring or rolling back if needed.
3. Deactivating a user safely through the UI or directly via SQL.

---

## 1. Database Backup & Export Guide

Before inviting external core team testers, take a complete backup of the Supabase database.

### Method A: Supabase Dashboard Point-in-Time Backup (Recommended)
1. Log in to the [Supabase Dashboard](https://supabase.com/dashboard).
2. Select your **PSSM Odisha** project.
3. In the left navigation, go to **Settings** (gear icon) -> **Database**.
4. Scroll down to **Backups**.
5. Supabase automatically takes daily backups.
6. To manually trigger or download a backup:
   - On the Free Tier: You can export your data via `pg_dump` (Method B below).
   - On Pro Tier: Click **Download** next to the most recent backup snapshot.

---

### Method B: Complete Schema & Data Dump via CLI (`pg_dump`)
If you have PostgreSQL client tools installed on your computer, you can take a complete SQL snapshot in one command.

```bash
# Obtain your database connection string from:
# Supabase Dashboard -> Settings -> Database -> Connection string -> URI

# Export entire database (schema + data + RLS policies):
pg_dump "postgres://postgres.[YOUR-PROJECT-REF]:[YOUR-PASSWORD]@aws-0-[REGION].pooler.supabase.com:6543/postgres" \
  --schema=public \
  --clean \
  --if-exists \
  --no-owner \
  --no-privileges \
  -F p \
  -f pssm_odisha_pilot_backup_$(date +%Y%m%d_%H%M%S).sql
```

### Method C: Export Specific Tables via SQL Editor
If you only need CSV or SQL exports of specific operational tables:
In the Supabase **SQL Editor**, run:

```sql
-- Quick check of record counts across all operational tables:
SELECT 'profiles' AS table_name, count(*) AS count FROM public.profiles
UNION ALL
SELECT 'coordinator_invitations', count(*) FROM public.coordinator_invitations
UNION ALL
SELECT 'centers', count(*) FROM public.centers
UNION ALL
SELECT 'prachar_reports', count(*) FROM public.prachar_reports
UNION ALL
SELECT 'events', count(*) FROM public.events
UNION ALL
SELECT 'public_interest_applications', count(*) FROM public.public_interest_applications
UNION ALL
SELECT 'admin_audit_logs', count(*) FROM public.admin_audit_logs;
```

You can also use the Supabase **Table Editor** to click **Export** -> **Download as CSV** for each table.

---

## 2. Safe Database Rollback Procedure

If a breaking issue occurs during the pilot and you need to restore the database to its pre-pilot state:

### Restoring via `psql`:
```bash
# CAUTION: This will restore tables to the backup state.
psql "postgres://postgres.[YOUR-PROJECT-REF]:[YOUR-PASSWORD]@aws-0-[REGION].pooler.supabase.com:6543/postgres" \
  -f pssm_odisha_pilot_backup_YYYYMMDD_HHMMSS.sql
```

### Emergency Truncate of Test Data (Leaving Schema Intact):
If you only want to clean out pilot test data while keeping the schema, functions, triggers, and the 2 initial State Admin accounts intact:

```sql
-- Clean out test prachar reports, events, and public registrations
TRUNCATE TABLE public.prachar_reports CASCADE;
TRUNCATE TABLE public.events CASCADE;
TRUNCATE TABLE public.public_interest_applications CASCADE;
TRUNCATE TABLE public.admin_audit_logs CASCADE;

-- Clean out test centers (optional)
-- TRUNCATE TABLE public.centers CASCADE;

-- Retain State Admin profiles and delete test volunteer profiles:
DELETE FROM public.profiles WHERE role != 'state_admin';
DELETE FROM public.coordinator_invitations WHERE role != 'state_admin';
```

---

## 3. How to Deactivate a User

If a coordinator leaves their role, loses their device, or is revoked by State Administration, they must be deactivated immediately so they cannot access district operational data.

### Option A: Via the State Admin UI (Recommended)
1. Log in as an active **State Administrator**.
2. Open the navigation drawer and go to **User Management** (`/admin/users`).
3. Find the user in the list or search by name / email.
4. Tap the **Edit User** (pencil) icon.
5. Toggle the **Active Status** switch to `Inactive`.
6. Select an administrative reason from the dropdown or enter an audit note (e.g. *"Transferred out of district"* or *"Role concluded"*).
7. Tap **Save Changes**.
8. **Result:**
   - The user's `is_active` flag is immediately set to `false` in the database.
   - An immutable audit trail entry is recorded in `admin_audit_logs`.
   - The next time the user's browser refreshes or performs an action, the RLS policies and router guard block them and redirect them to `/unapproved`.
   - *Self-Protection Guard:* A State Admin cannot deactivate themselves if that would leave zero active State Administrators.

---

### Option B: Immediate Emergency Deactivation via SQL
If the UI is inaccessible or you need an instant database-level block:

```sql
-- 1. Deactivate the user's profile:
UPDATE public.profiles
SET
    is_active = FALSE,
    updated_at = NOW()
WHERE email = 'user-to-deactivate@example.com';

-- 2. Revoke any pending invitations for this email:
UPDATE public.coordinator_invitations
SET
    status = 'revoked',
    updated_at = NOW()
WHERE LOWER(email) = LOWER('user-to-deactivate@example.com');

-- 3. Invalidate active sessions in Supabase Auth (forces immediate logout):
-- Delete user session from auth.sessions (requires Postgres superuser / service role in SQL Editor):
DELETE FROM auth.sessions
WHERE user_id IN (
    SELECT id FROM auth.users WHERE email = 'user-to-deactivate@example.com'
);
```

---

## 4. Verification After Deactivation
To verify that the user is completely locked out:
1. Check that `SELECT is_active FROM public.profiles WHERE email = 'user-to-deactivate@example.com';` returns `false`.
2. Try opening the app in a private tab with that email: it will show *"Access not yet approved — contact a PSSM Odisha State Admin"*.
3. Any direct API calls using the user's JWT will fail all Supabase RLS security policies.

