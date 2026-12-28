# Singh Classes — Production Readiness Audit

Audit date: 2026-12-29  
Scope: current `index.html`, configured Supabase projects, and Supabase security advisor output.  
Status: read-only inspection; no production database or deployment changes made.

## Verified findings

1. **Frontend is not connected to Supabase.** The current single-file app has no `createClient` initialization. The UI itself says attendance preview is local and fee ledger requires a Supabase link.
2. **Admin authentication is bypassable.** `doLogin()` opens the admin panel whenever the selected role is admin or the username is `ADMIN`; it does not verify a server-issued session or an authorization claim.
3. **Parent/student login is a demo flow.** Parent role opens its portal without verifying identity or a parent-child link. Student login accepts the entered username and displays a local profile.
4. **OTP is not delivered.** `sendDualOtps()` generates random codes in browser JavaScript and displays them in a toast. This is not mobile or email verification.
5. **User state is browser-local.** Bookmarks, doubts, attendance and test counters use `localStorage`; they are not shared or durable across devices.
6. **Project/database mismatch needs an explicit migration decision.** The Supabase project named `singh-classes-production` is active but currently has no public tables. A second older project has 28 listed public tables, RLS enabled, and the listed table summaries show zero rows. Do not silently point the live app at either project or copy schemas without a confirmed target and backup.
7. **Security advisor findings on the older project:** two SECURITY DEFINER views (`public.site_updates`, `public.store_offer_catalog`), leaked-password protection disabled, and one RLS-enabled table without policies in the private schema (`singh_access_private.student_signup_attempts`).

## Safe implementation order

- Keep the live deployment and both databases unchanged while building on this audit branch.
- Confirm the intended production Supabase project and preserve/export any data before schema changes.
- Implement Supabase Auth first; create server-controlled role assignments (never trust a role selected in the browser or editable user metadata).
- Enforce student/parent/teacher/owner authorization with RLS and verified account links.
- Replace browser-generated OTP with Supabase Auth-supported verification and a configured delivery provider; do not display OTPs in the client.
- Move attendance, fees, tests, content entitlements and progress to database-backed operations with row ownership checks.
- Review the two SECURITY DEFINER views and leaked-password setting before exposing data.
- Add tests for unauthenticated, student, parent, teacher and owner access; verify build and deployment only after tests pass.

## Non-goals for this audit

- No production deployment.
- No destructive SQL, schema migration, data copy, credential rotation, or changes to existing RLS policies.
- No claim that demo screens are working production features.


## Implemented on the audit branch / new production project

- Created a new core schema with 10 public tables, all with RLS enabled.
- Added Supabase email/password Auth, pending-by-default profiles, and server-side admission request creation from signup metadata.
- Removed browser-generated OTP and the username `ADMIN` login shortcut from the staged frontend.
- Added role-gated Owner/Admin routing, student record creation/listing, admission request review, attendance entry, fee payment records, and course creation/listing.
- Added scoped student/parent read policies for linked student records, attendance and fee records.
- Admission approval is performed by a SECURITY DEFINER RPC that explicitly checks the caller's profile role is owner/admin; anon/public execute is revoked.
- Supabase advisor check: no performance or health warnings. One security warning remains because the guarded admission-review RPC is executable by authenticated users; this is intentional but still requires security review and tests.
- A GitHub Actions workflow was added to check inline JavaScript syntax and the PWA manifest. A successful run has not yet been observed.
- These changes remain on the audit branch and a draft PR; they are not live in GitHub Pages.

## Remaining before production

- Bootstrap the first verified owner account and test sign-in/approval.
- Verify email confirmation and password reset configuration.
- Run CI and browser end-to-end tests against student, parent, teacher and owner accounts.
- Finish parent account linking and complete fee/attendance/student dashboards.
- Build the remaining modules: tests/results, full course content and media, live/recorded classes, book orders/payments, notifications, reporting, audit logs and backup/restore.
- Confirm which deployment URL is authoritative before merging or deploying.
