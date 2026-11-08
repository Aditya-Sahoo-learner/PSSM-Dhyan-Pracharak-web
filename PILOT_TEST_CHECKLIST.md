# PSSM Odisha Dhyan Pracharak - Pilot Test Checklist

This checklist contains structured end-to-end testing scenarios for the Core Team pilot of **PSSM Odisha Dhyan Pracharak**. Each scenario outlines the step-by-step actions, expected results, and success criteria for each persona.

---

## Testing Scenarios by Role

### Scenario 1: Public Visitor (No Sign-In Required)
**Persona:** General public, meditation seeker, or prospective volunteer visiting the website.

- [ ] **Step 1.1: Open Public Homepage / Landing**
  - **Action:** Open the app URL in a browser tab without signing in.
  - **Expected Result:** Landing page or login screen opens. Internal operational data (reports, centers, members, audit logs) is not visible.
- [ ] **Step 1.2: Navigate to "Join PSSM Odisha" Form**
  - **Action:** Click "New to PSSM? Join / Express Interest (ଯୋଗଦାନ)" or visit `/join`.
  - **Expected Result:** A clean public interest registration form opens with Odia / English guidance.
- [ ] **Step 1.3: Submit Public Interest Form**
  - **Action:** Fill in full name, 10-digit mobile number, district, interest type (e.g. "Volunteer / Seva"), preferred language, optional message, check the consent box, and tap Submit.
  - **Expected Result:** Success confirmation banner appears: "Thank you! Your expression of interest has been received." Form resets.
- [ ] **Step 1.4: Rate Limiting & Anti-Spam Check**
  - **Action:** Attempt to submit more than 5 requests rapidly from the same device/browser.
  - **Expected Result:** The anti-spam rate limiter responds with a polite cooldown message ("Too many submissions. Please wait before submitting again.").
- [ ] **Step 1.5: Access Security Verification**
  - **Action:** As a public visitor, try manually navigating to `/admin`, `/centers`, `/prachar`, or `/people`.
  - **Expected Result:** The visitor is immediately redirected to `/login` or `/restricted`. No internal operational data is exposed.

**Success Criteria:** Public visitors can register interest cleanly without sign-in, while internal operations remain completely invisible and inaccessible.

---

### Scenario 2: Unapproved User & Self-Registration Access Gate
**Persona:** A volunteer or outsider who registers or signs in with an email that is NOT yet registered in `coordinator_invitations`.

- [ ] **Step 2.1: Self-Registration Password Check (Min 8 Characters)**
  - **Action:** On the login screen, click "New coordinator? Create an account". Try registering with a short password (< 8 characters, e.g. "secret").
  - **Expected Result:** Validation blocks registration with error: *"Password must be at least 8 characters long."*
- [ ] **Step 2.2: Register With Uninvited Email & Password**
  - **Action:** Enter full name, uninvited email address (e.g. `test-uninvited@gmail.com`), and an 8+ character password. Click "Create Account".
  - **Expected Result:** Account is created, but the user is immediately routed to `/unapproved`.
- [ ] **Step 2.3: Verify Unapproved Access Screen & Support Contacts**
  - **Action:** Observe the screen message.
  - **Expected Result:** Friendly message: *"Access not yet approved — contact a PSSM Odisha State Admin"*.
  - **Verify:** No role, district, or center is assigned (`is_active = false`, `member_id` is null).
  - **Verify:** Configurable State Admin helpline phone number (`AppConstants.supportPhone`) and email (`AppConstants.supportEmail`) appear clearly.
- [ ] **Step 2.4: Direct Password Login for Unapproved User**
  - **Action:** Log out and log back in with `test-uninvited@gmail.com` and password.
  - **Expected Result:** Sign-in succeeds, but router guard immediately redirects back to `/unapproved`. No access to dashboard or district operational data.
- [ ] **Step 2.5: URL Tampering Prevention**
  - **Action:** Try to open `/`, `/centers`, `/prachar`, or `/admin` in the browser address bar.
  - **Expected Result:** The app router automatically redirects back to `/unapproved` or `/restricted`.
- [ ] **Step 2.6: Claim Invitation Workflow**
  - **Action:** Once a State Admin creates an invitation for this email, click "Check Approval Status" on the unapproved screen.
  - **Expected Result:** The database links the invitation via `claim_my_invitation()`, creates the active profile, assigns the permanent `PSSM-OD-XXXXXX` member ID, and takes the user to the Dashboard.

**Success Criteria:** Self-registration is strictly gated; uninvited email addresses receive zero data access, zero default roles, and are guided smoothly until approved.

---

### Scenario 3: Volunteer / Meditation Master
**Persona:** Approved active field volunteer or meditation master (`volunteerMaster` role).

- [ ] **Step 3.1: Log In via Email + Password (Primary Method)**
  - **Action:** On login screen, enter approved volunteer email and password. Use password visibility icon to verify password text. Tap **Sign In**.
  - **Expected Result:** Dashboard displays greeting, assigned district, volunteer badge, and quick operations.
- [ ] **Step 3.2: Secondary Sign-In (Magic Link Option)**
  - **Action:** Tap "Send magic link instead", enter email, and tap "Send Magic Sign-In Link".
  - **Expected Result:** Magic link is dispatched; tapping the link logs the user into their dashboard seamlessly.
- [ ] **Step 3.3: Forgot Password Reset Flow**
  - **Action:** On password sign-in screen, tap "Forgot password?". Enter email address and request reset.
  - **Expected Result:** Confirmation banner appears; password reset email is dispatched via Supabase.
- [ ] **Step 3.2: Submit a Meditation Prachar Report**
  - **Action:** Navigate to Prachar -> "Submit Report". Enter event date, district, village, participant count (e.g. 35), duration, and seva notes. Submit report.
  - **Expected Result:** Report is submitted with status `pending_review`.
- [ ] **Step 3.3: View Centers and Events**
  - **Action:** Open Dhyana Kendras directory and Events list.
  - **Expected Result:** Can browse kendras and upcoming retreats. Read-only permissions for other districts; cannot delete or edit other workers' entries.
- [ ] **Step 3.4: Manage My Profile & ID Card**
  - **Action:** Open "My Profile" (`/profile`). View assigned Member ID (`PSSM-OD-XXXXXX`). Upload or change avatar photo. Open "My ID Card" (`/id-card`).
  - **Expected Result:** Digital ID card renders with photo, member ID, role badge, QR code, and PSSM Odisha seal.
- [ ] **Step 3.5: State Admin Boundary Check**
  - **Action:** Type `/admin` or `/admin/users` in the browser address bar.
  - **Expected Result:** Immediate redirection to `/restricted`. No administrative screens or user tables load.

**Success Criteria:** Volunteers can submit field reports and view their ID card, but cannot perform administrative functions.

---

### Scenario 4: Dhyana Kendra In-Charge
**Persona:** Coordinator responsible for a specific meditation center (`centerInCharge` role).

- [ ] **Step 4.1: Log In & Center Binding Verification**
  - **Action:** Log in as Center In-Charge. Check Profile and Dashboard.
  - **Expected Result:** Profile displays assigned district and assigned Dhyana Kendra name.
- [ ] **Step 4.2: Update Kendra Information**
  - **Action:** Open Kendra Directory, locate assigned Kendra, tap "Edit". Update weekly meditation timings or contact phone number. Save.
  - **Expected Result:** Updates save successfully.
- [ ] **Step 4.3: Kendra Boundary Check**
  - **Action:** Attempt to edit a Kendra in a different district or a different center in the same district.
  - **Expected Result:** Blocked with permission error or edit button is disabled.

**Success Criteria:** Kendra In-Charges can manage their own center details while maintaining boundary isolation.

---

### Scenario 5: District Coordinator
**Persona:** District-level coordinator overseeing all kendras, volunteers, and prachar in their assigned district (`districtCoordinator` role).

- [ ] **Step 5.1: Review District Prachar Reports**
  - **Action:** Open Prachar reports. Filter by assigned district (e.g. Cuttack).
  - **Expected Result:** District Coordinator can view and approve pending reports from volunteers in their district.
- [ ] **Step 5.2: Review District Public Applications**
  - **Action:** Open Admin -> Applications (`/admin/applications`).
  - **Expected Result:** Only applications submitted for their assigned district are visible. Can update review status (Contacted / Under Review / Enrolled) and add internal coordinator notes.
- [ ] **Step 5.3: Cross-District Isolation Check**
  - **Action:** Attempt to view or modify applications or reports from a different district.
  - **Expected Result:** RLS policies and UI filters block foreign district records.
- [ ] **Step 5.4: State Admin Protection Check**
  - **Action:** Try to access `/admin/users` (user management & coordinator invitations).
  - **Expected Result:** Access denied. Redirected to `/restricted`.

**Success Criteria:** District Coordinators have full operational oversight over their own district, but cannot view other districts or manage state-level roles.

---

### Scenario 6: State Administrator
**Persona:** Central executive managing statewide operations, roles, invitations, and approvals (`stateAdmin` role).

- [ ] **Step 6.1: Full Operational Oversight**
  - **Action:** Log in as State Admin.
  - **Expected Result:** Access to all 30 Odisha districts, statewide reports, kendras, events, and all admin tools.
- [ ] **Step 6.2: Invite a New Coordinator**
  - **Action:** Open `/admin/users` -> "Invite Coordinator". Enter full name, mobile number, email, select role (e.g. `districtCoordinator`), and assign district (e.g. `Sambalpur`). Send Invitation.
  - **Expected Result:** Invitation is created in `coordinator_invitations` table with status `pending`. Audit log entry is recorded in `admin_audit_logs`.
- [ ] **Step 6.3: Zero Admin Guard (Self-Protection)**
  - **Action:** Try to demote or deactivate the last remaining active State Administrator account.
  - **Expected Result:** The operation is blocked by the database with a clear error: *"At least one active State Administrator must always exist"*.
- [ ] **Step 6.4: Review All Public Interest Applications**
  - **Action:** Open `/admin/applications`. Filter across all districts or view statewide summary.
  - **Expected Result:** All submitted public registrations appear. Can search by name, filter by interest type or district, and update status.
- [ ] **Step 6.5: Phase 8 Feature Flag Check**
  - **Action:** Check navigation drawer, dashboard, and URL bar (`/materials`).
  - **Expected Result:** Materials section is hidden. Direct URL `/materials` redirects back to `/`. No material API calls run in the background.

**Success Criteria:** State Administrators can invite coordinators, review statewide public applications, and monitor audit logs, with zero risk of accidental lockout.

