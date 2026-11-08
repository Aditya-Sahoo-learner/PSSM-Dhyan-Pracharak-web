# PSSM Odisha Dhyan Pracharak - Core Team Pilot Launch Guide

Welcome to the Core Team Pilot of **PSSM Odisha Dhyan Pracharak**! This guide walks you through the initial bootstrap steps: provisioning your first State Admins, inviting district coordinators, adding the first Dhyana Kendras, submitting prachar reports with photos, reviewing public interest submissions, and installing the app on Android and iPhone.

---

> [!CAUTION]
> ### STRICT PRIVACY RULE FOR PILOT TESTING:
> **DO NOT enter real Aadhaar numbers, PAN cards, bank account details, medical histories, or passwords during testing.**
> All phone numbers, emails, addresses, and volunteer notes used during the test must be either test credentials or safe non-sensitive contact details. PSSM Odisha will never request Aadhaar or financial secrets in this application.

---

## Step 1: Provisioning the First 2 State Administrators

Because the system is strictly invitation-only, the very first two State Administrator accounts must be bootstrapped directly in Supabase before testing begins. Having two active State Admins guarantees redundancy and prevents accidental lockouts.

### In Supabase Dashboard (SQL Editor):
Run the following script, replacing the email addresses with your real core team admin emails:

```sql
-- Bootstrap First 2 State Administrators for PSSM Odisha Core Team Pilot

-- Admin 1:
INSERT INTO public.coordinator_invitations (
    email,
    full_name,
    phone_number,
    role,
    assigned_district,
    status
) VALUES (
    'admin1@pssm-odisha.org',  -- REPLACE with Admin 1 actual email
    'State Admin One',
    '+91 94370 00001',
    'state_admin',
    'State HQ',
    'pending'
) ON CONFLICT (email) DO UPDATE
SET role = 'state_admin', status = 'pending';

-- Admin 2 (Redundancy):
INSERT INTO public.coordinator_invitations (
    email,
    full_name,
    phone_number,
    role,
    assigned_district,
    status
) VALUES (
    'admin2@pssm-odisha.org',  -- REPLACE with Admin 2 actual email
    'State Admin Two',
    '+91 94370 00002',
    'state_admin',
    'State HQ',
    'pending'
) ON CONFLICT (email) DO UPDATE
SET role = 'state_admin', status = 'pending';
```

### Logging In:
1. Open the app in your browser: `https://your-domain.pages.dev/login`.
2. **Email & Password Login (Primary):**
   - If the admin was created in Supabase Auth with a password (or self-registered with that email): enter the email and password, then tap **Sign In**.
   - Tap the eye icon to verify or hide your password.
3. **Magic Link Login (Secondary):**
   - Alternatively, tap **Send magic link instead**, enter `admin1@pssm-odisha.org`, and tap **Send Magic Sign-In Link**.
   - Check your inbox and tap the secure link.
4. **Forgot Password:**
   - If you ever forget your password, tap **Forgot password?** on the sign-in screen to receive a secure password reset link via email.
5. The database automatically matches the pending invitation, creates your profile, assigns your permanent Member ID (`PSSM-OD-000001`), and opens the State Admin Dashboard!

---

## Step 2: Inviting a District Coordinator

Once logged in as State Admin:
1. Open the left menu (drawer) and tap **User Management** (`/admin/users`).
2. Tap the **Invite Coordinator** button.
3. Fill in the coordinator's details:
   - **Full Name:** e.g. *Shri Ramesh Mohapatra*
   - **Email:** `ramesh.coordinator@gmail.com`
   - **Phone Number:** `+91 98610 12345`
   - **Role:** Select `District Coordinator`
   - **Assigned District:** Select e.g. `Cuttack`
4. Tap **Send Invitation**.
5. The system records the invitation and an audit log entry.
6. The coordinator can now log in using that email address—either by registering with an email & password, signing in with an existing password, or using the magic link option—and will instantly receive access to the Cuttack district.

---

## Step 3: Adding the First Dhyana Kendras

1. From the Dashboard or bottom menu, tap **Dhyana Kendras** (`/centers`).
2. Tap the floating **+ Add Kendra** button (`/centers/new`).
3. Fill in the center details:
   - **Center Name:** e.g. *Pyramid Dhyana Kendra - CDA Sector 9*
   - **District:** `Cuttack`
   - **Address / Village / Town:** `Sector 9, CDA, Cuttack`
   - **In-Charge Name:** *Shri Ramesh Mohapatra*
   - **Contact Phone:** `+91 98610 12345`
   - **Pyramid Dimensions:** e.g. `16ft x 16ft`
   - **Capacity:** `40`
   - **Regular Meditation Timings:** `Daily 6:00 AM - 7:30 AM & 6:00 PM - 7:30 PM`
4. Tap **Save Kendra**. The center is immediately visible to coordinators in Cuttack and State Admins.

---

## Step 4: Testing Prachar Reports & Profile Photos

### Submitting a Prachar Activity Report:
1. Tap **Prachar** in the bottom navigation (`/prachar`).
2. Tap the **+ Submit Report** button (`/prachar/new`).
3. Fill in:
   - **Event Date:** Select today's date
   - **District & Village / Town:** e.g. *Cuttack / Salepur*
   - **Activity Type:** Meditation Introductory Class / Full Moon Dhyana
   - **Participant Count:** e.g. *45*
   - **New Meditators Introduced:** e.g. *20*
   - **Summary / Notes:** *Conducted 1-hour Anapanasati dhyana session followed by flute meditation and vegetarian awareness talk.*
4. Tap **Submit Report**. It enters the coordinator review queue with status `pending_review`.

### Testing Profile Photo Upload:
1. Tap **My Profile** (`/profile`).
2. Tap the camera icon on the avatar placeholder.
3. Select an image (JPEG, PNG, or WebP up to 5 MB).
4. The built-in secure image system automatically compresses and resizes the photo (max 1280px, ~80% quality) and securely saves it to the private `profile-photos` storage bucket under your user ID.
5. Tap **View My ID Card** (`/id-card`) to verify that your new photo appears with your permanent Member ID and PSSM QR code.

---

## Step 5: Reviewing Public Interest Applications

1. In a separate private/incognito window, visit `/join`.
2. Fill out a public interest registration:
   - **Full Name:** *Pooja Sahoo*
   - **Mobile Number:** `+91 97780 11223`
   - **District:** `Cuttack`
   - **Interest Type:** *Meditation learner*
   - **Preferred Language:** *Odia*
   - Check the consent box and tap **Submit**.
3. Switch back to your State Admin or District Coordinator window and open **Admin -> Applications** (`/admin/applications`).
4. You will see Pooja's application.
5. Tap **Review / Update Status**, mark as *Contacted*, add a coordinator note (*"Called meditator and shared timings for CDA Sector 9 Kendra"*), and save.

---

## Step 6: Installing the App (PWA)

**PSSM Odisha Dhyan Pracharak** is built as a Progressive Web App (PWA). It does not require downloading from Google Play Store or Apple App Store.

### On Android (Google Chrome):
1. Open Chrome and navigate to the app URL.
2. An **"Add to Home Screen"** or **"Install App"** banner will appear at the bottom.
3. Tap **Install**. If the banner does not appear, tap the three dots menu (top right) and select **Install app** or **Add to Home screen**.
4. The PSSM Odisha Dhyan Pracharak icon with the peaceful saffron pyramid will appear on your phone's home screen.
5. It opens fullscreen just like a native app with fast offline loading!

### On iPhone / iPad (Apple Safari):
1. Open Apple Safari and navigate to the app URL.
2. Tap the **Share** button (the square with an arrow pointing upward at the bottom of the screen).
3. Scroll down and tap **Add to Home Screen** (`+`).
4. Confirm the title **Dhyan Pracharak** and tap **Add** (top right).
5. The app icon will now appear on your iPhone home screen.

---

## Help & Escalation
If you encounter any unexpected issues or have feedback, please fill out `PILOT_FEEDBACK_TEMPLATE.md` and send it to the Core Team Technical Lead.

