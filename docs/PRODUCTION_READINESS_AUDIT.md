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
- A GitHub Actions validation run for the staged frontend completed successfully (run #8). Later schema/documentation-only commits have not yet produced a new PR workflow run.
- These changes remain on the audit branch and a draft PR; they are not live in GitHub Pages.

## Remaining before production

- Bootstrap the first verified owner account and test sign-in/approval.
- Verify email confirmation and password reset configuration.
- Run CI and browser end-to-end tests against student, parent, teacher and owner accounts.
- Finish parent account linking and complete fee/attendance/student dashboards.
- Added database foundations for course enrollments, assessments/questions/attempts/responses, live-session scheduling, learning progress, coupons, individual student discounts, book catalogue/orders, and owner-readable audit events. All 22 public tables currently have RLS enabled. These are database foundations; the corresponding complete user-facing workflows are not yet implemented or browser-tested.
- Still build the full course content/media workflows, recorded-video delivery, notifications, reporting dashboards, automated backups/restore, payment-provider integration, and complete student/parent/teacher experiences.
- Confirm which deployment URL is authoritative before merging or deploying.
\n\n## 2026-12-29 implementation update\n\n- Supabase project `edgilxpkxutlkvlbsyzi` now has 22 public tables; every table has RLS enabled. No student or business data was seeded.\n- Academic foundation added: enrollments, assessments, questions, attempts, responses, live sessions and learning progress. Commerce foundation added: coupons, individual discounts, book catalogue and book orders. Audit events capture changes to students, courses, fees, book orders and live sessions.\n- Performance policy warnings introduced by the new tables were consolidated/optimized. Current advisor output has one remaining warning: the authenticated SECURITY DEFINER admission-review RPC, guarded by an explicit owner/admin check.\n- A reproducible migration file for the added modules is tracked at `supabase/migrations/20261229000000_academic_commerce_audit.sql`. The initial core schema migrations still need to be checked into the repository for a fully reproducible clean install.\n- No merge or production deployment has occurred. The app is not yet complete.\n

## Verified update — 2026-12-29 (follow-up)

- The new Supabase project currently has 22 public base tables and all 22 have row-level security enabled. It has 0 auth users and 0 profiles; the first Owner account has not been provisioned.
- The audit branch contains a draft PR (#1), 20 commits ahead of `main`, with no production merge or deployment.
- Added and applied `20261229010000_index_foreign_key_columns.sql` to cover the 15 foreign-key columns identified by the advisor. Advisor output now reports these as unused indexes because the project has no application traffic/data yet; this is expected at this stage and should be re-evaluated after real workloads.
- Security advisor still reports one warning for `public.review_admission_request(uuid,text)`, a SECURITY DEFINER RPC executable by authenticated users. Its function body performs an explicit owner/admin role check, and anon/public execution is revoked. Keep this warning visible until negative authorization tests prove a normal student cannot approve/reject admissions.
- Latest frontend validation workflow run #23 was queued at the time of this update; do not describe it as passed until GitHub reports a completed successful conclusion.
- Remaining blockers are unchanged: verified Owner bootstrap, email/password reset configuration, browser end-to-end authorization tests, complete parent linking and dashboards, full learning/test/live/video/commerce workflows, backups, and confirmation of the authoritative hosting target.
- Existing legacy Supabase project and live deployment remain untouched. No migration of existing student/business records has occurred.


## Verified owner-authentication work — 2026-12-29

- Added and applied `20261229020000_secure_initial_owner_claim.sql`.
- The one-time `public.claim_initial_owner()` RPC only accepts the exact pre-designated Owner email after Supabase records email confirmation; it serializes first-claim attempts, refuses if an Owner already exists, and only changes that account from pending to owner.
- Function privilege check confirms anon cannot execute it; authenticated users can call it, but the function independently enforces the exact verified email and one-time condition. Supabase's security advisor therefore reports this as an authenticated SECURITY DEFINER warning, in addition to the pre-existing guarded admission-review RPC warning. These warnings are disclosed, not suppressed.
- Frontend login routing now attempts the one-time claim for a pending, email-confirmed account and refreshes its profile after success. It does not grant Owner based on browser input or user-editable metadata.
- Added a password-reset email request action. Delivery configuration and the final reset-password completion experience still require end-to-end verification; do not treat password reset as production-verified.
- No auth user currently exists for the designated Owner email, so the first Owner claim has not yet occurred.
- GitHub Actions run #29 for the frontend update was still in progress at the time of this note. Check its final status before treating the frontend validation as passed.


## Password recovery completion — 2026-12-29

- Added a password recovery screen for the Supabase PASSWORD_RECOVERY auth event.
- Users who open a valid recovery link can enter and confirm a new password; the client calls auth.updateUser({ password }), then signs out so the user signs in again with the new password.
- Added client-side minimum-length and confirmation matching checks. These are usability checks; Supabase remains responsible for enforcing server-side password policy.
- This flow is implemented but not yet verified against a delivered email because SMTP/email-confirmation and redirect allow-list settings have not been inspected and no test account exists.
- Latest changes are still on the audit branch and are not live.

## Migration reproducibility blocker

- The live development Supabase project reports 14 applied migrations, but only the final 3 migration SQL files are present in this branch.
- The original 11 foundational migration SQL bodies are not recoverable from the migration history listing alone. Do not invent replacement migrations or mark them as applied.
- Before merge, reconstruct a clean-install baseline from a verified schema export, compare it against the live schema (tables, constraints, functions, triggers, policies, grants, indexes), and test it on a disposable database/project. No production data exists in the new project, but schema parity still must be proven.
- Current Supabase security advisor still reports 2 authenticated SECURITY DEFINER function warnings (claim_initial_owner, review_admission_request). They require negative authorization tests; do not suppress the warnings.
- The latest GitHub Actions syntax/manifest check is not a browser E2E test. Parent account linking, student test-taking/results, real live/video delivery, order/payment flow, notification delivery, analytics, and backup/restore remain incomplete.


## COMMAND 1 follow-up — 2026-12-29

- Exact migration inventory from Supabase is **15 applied migrations** (not 14): 10 core/security/admission migrations, 2 academic/commerce additions, 1 FK-index migration, 1 initial Owner-claim migration, and 1 client-grant hardening migration.
- Git branch currently tracks only 4 migration SQL files. Path-specific Git history confirms only six migration-path commits, corresponding to the later scoped policy correction, academic/commerce, indexes, Owner claim, and client-grant hardening. The earliest core-schema/admission migration bodies were never committed to this repository branch; their exact original SQL cannot be recovered from the migration ledger.
- Applied `20261228210119_harden_public_schema_client_grants.sql` to the live project and committed the matching file. It revokes all anon table/sequence privileges, removes authenticated TRUNCATE/REFERENCES/TRIGGER and sequence privileges, revokes broad client EXECUTE on public functions, then grants authenticated EXECUTE only to the guarded Owner-claim and admission-review RPCs. Default privileges for postgres are tightened too.
- Post-change verification: all 22 public tables still have RLS enabled; anon table privileges are false; authenticated TRUNCATE is false; anon cannot execute public functions; only the two guarded RPCs are executable by authenticated users. Direct SQL negative tests confirmed anon SELECT on profiles and authenticated TRUNCATE on profiles fail with permission denied.
- Supabase issue scan after hardening reports 2 remaining SECURITY DEFINER warnings, exactly for the two intentionally exposed guarded RPCs. Their internal authorization checks still need authenticated-role negative tests using real test identities; do not suppress the warnings. It also reports 25 unused indexes because the project has no data/workload yet; reassess after traffic.
- GitHub Actions validation for the security commit passed: PR workflow run #42 and push workflow run #41 both completed successfully. These are frontend syntax/manifest checks, not a database clean-install test or browser E2E suite.
- **Migration parity remains a blocker.** The project has 15 applied migrations but only 4 tracked SQL files. A clean-install baseline has not been generated or tested. Do not merge/deploy until the missing initial schema is reconstructed from a verified full catalog export (including all columns, constraints, indexes, RLS policies, functions, triggers, grants and default privileges) and validated on a disposable database.
- No disposable Supabase branch/project was created because Supabase branch creation may incur charges and no cost confirmation was obtained. No production deployment or merge occurred.

- Additional RPC negative test without an authenticated identity: `review_admission_request` rejected with `not_authorized`; `claim_initial_owner` returned `false` and did not grant a role. These are useful no-identity checks only; they do not replace tests with real student/parent/teacher identities and a verified Owner.
