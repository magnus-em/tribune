# Magnus's Setup

Everything here needs a human: accounts, credentials, or decisions the agent may
not make. All of it is free. Check items off in place; the next tick picks up
whatever is done. **Never paste secret values into this file or any committed file.**

## Part A — minimum before the first real case (~20 min)

Without these, letters and notifications don't send in production.

- [ ] **Restore the Supabase project (do this first; nothing works without it).**
      Supabase → project `tribune` → **Restore project**. Found paused on
      2026-10-31: free projects pause after a week without traffic, and while
      paused nobody can sign in. The daily `/api/health` cron keeps it awake from
      now on and emails `ADMIN_EMAIL` if it goes down again. Then bring the
      database up to the code: SQL Editor → paste all of
      `supabase/checks/after_restore.sql` → Run. It only reads the catalog (no
      writes, no table rows). Each row is `ok` or `MISSING`; MISSING rows come
      first and name the repo file that adds them. Paste and run every file it
      names (whole file, in filename order), then run the check again until
      every row is `ok`. Expect at least the two guards
      (`20261214_cases_tenant_update_guard.sql`,
      `20261221_invoices_tenant_insert_guard.sql`; see "Apply after restore"
      under Plan B). If a MISSING row names `supabase/schema.sql`, don't run
      that file on the restored database; leave a line in ESCALATIONS.md.
- [ ] **Google sign-in:** Google Cloud console → APIs & Services → OAuth consent
      screen → publishing status **In production**. While it says "Testing",
      only the listed test users can sign in with Google. Email, profile, and
      openid scopes don't need Google's verification review.
- [ ] **Sign-up emails:** Supabase → Auth → SMTP settings → custom SMTP with
      Resend (host `smtp.resend.com`, port 465, user `resend`, password = the
      Resend API key, sender `hello@usetribune.org`). Supabase's built-in sender
      only delivers to your own team's addresses, so confirmation emails never
      reach a real tenant. Free on Resend's free tier.
- [ ] Run `vercel login` locally (the CLI token expired).
- [ ] Vercel → tribune → Settings → Environment Variables (Production):
  - `RESEND_API_KEY` (the key in `.env.local` works; it's verified)
  - `RESEND_FROM_EMAIL` = `hello@usetribune.org`
  - `NEXT_PUBLIC_SITE_URL` = `https://usetribune.org`
  - `NEXT_PUBLIC_TRIBUNE_PAYMENT_PHONE` (for the Venmo/Zelle invoice instructions)
  - `ADMIN_EMAIL` (where new-case and landlord-reply alerts go)
  - `CRON_SECRET` = any long random string (e.g. `openssl rand -hex 32`). Vercel
    sends it to the daily follow-up-notice cron; without it the cron refuses to run.
  - Then redeploy (Deployments → ⋯ → Redeploy).
- [ ] Resend → Inbound: confirm `reply.usetribune.org` forwards to
      `https://usetribune.org/api/webhooks/resend/inbound`. Copy the signing secret
      into Vercel as `RESEND_WEBHOOK_SECRET`. Add `SUPABASE_SERVICE_ROLE_KEY` (Supabase →
      Settings → API) so the webhook can log replies. Without these, landlord replies
      still reach the Cloudflare → Gmail route only if a catch-all exists, and won't
      be logged automatically.
- [ ] Supabase → Auth → URL Configuration: `https://usetribune.org/**` is in the
      redirect allowlist.
- [ ] Confirm `is_admin = true` on your prod profile (Supabase → Table editor → profiles).

## Plan B — fresh Supabase project (only if the restore fails)

Use this only if **Restore project** isn't offered or fails (Supabase may delete a
paused free project ~90 days after pausing; for `tribune` that's about
2027-01-29). The old project held only test data, so nothing real is lost. Free.
About 30 minutes. Checked on 2026-12-07 with `scripts/check-schema-rebuild.sh`,
which applies the same files, in the same order, to an empty local Postgres and
proves the code's tables, columns, and RLS work (re-run it after any SQL change).

1. supabase.com → **New project** (free tier). Save the database
   password in your password manager, not in the repo.
2. **SQL Editor**, one file at a time, in this order (paste each whole file and
   run it; every one must finish without an error):
   1. `supabase/schema.sql`
   2. then every file in `supabase/migrations/` in filename order:
      `20260414_first_slice.sql`, `20260415_signature_photo_description.sql`,
      `20260416_fix_storage_rls.sql`, `20260417_contingency_15pct.sql`,
      `20260418_00_is_admin_function.sql`, `20260418_direct_correspondence.sql`,
      `20260418_invoices.sql`, `20260603_admin_update_case_messages.sql`,
      `20260603_declined_case_flow.sql`,
      `20260611_tenant_recovery_and_message_guard.sql`,
      `20261207_profiles_admin_policy_no_recursion.sql`,
      `20261214_cases_tenant_update_guard.sql`,
      `20261221_invoices_tenant_insert_guard.sql`.

   This creates the tables, enums, RLS policies, `next_invoice_number()`, and
   the private `case-documents` Storage bucket. It also creates an empty
   `pending_cases` table the app no longer uses; leave it.
3. **Auth → Providers:** enable **Email** (password sign-in) and **Google**.
   For Google, paste the existing OAuth client ID and secret (Google Cloud
   console → Credentials), and add the new project's callback URL that Supabase
   shows (`https://<new-ref>.supabase.co/auth/v1/callback`) to that OAuth
   client's **Authorized redirect URIs**.
4. **Auth → URL Configuration:** Site URL `https://usetribune.org`; redirect
   allowlist `https://usetribune.org/**`.
5. **Auth → SMTP:** the same Resend settings as Part A.
6. **Vercel → Environment Variables (Production)** — these three change; replace
   them with the new project's values (Supabase → Settings → API), then redeploy:
   - `NEXT_PUBLIC_SUPABASE_URL`
   - `NEXT_PUBLIC_SUPABASE_ANON_KEY`
   - `SUPABASE_SERVICE_ROLE_KEY`

   Everything else in Part A (`RESEND_*`, `ADMIN_EMAIL`, `CRON_SECRET`, …) stays.
   Update `.env.local` the same way for local runs.
7. Open https://usetribune.org/api/health and look for `{"ok":true,...}`.
8. Sign in once on https://usetribune.org/login, then Table editor → `profiles`
   → set `is_admin = true` on your row.

If the old project **is** restored instead, the two 2026-12-07 migrations are
optional there: `20260418_00_is_admin_function.sql` does nothing when
`is_admin()` already exists, and `20261207_profiles_admin_policy_no_recursion.sql`
only swaps one profiles read policy for an equivalent one.

**Apply after restore (not optional):** `20261214_cases_tenant_update_guard.sql`
(SQL Editor, paste the whole file, run). Until it runs, a signed-in tenant can
change any column of their own case from the browser (status, letter number,
amounts, fee). It adds a trigger that limits tenants to what their own actions
write; admins and the server's service role are unaffected.

Then `20261221_invoices_tenant_insert_guard.sql`, the same way. Until it runs, a
signed-in tenant can write their own fee invoice from the browser: any amount,
marked paid or waived, or several per case. It adds a trigger that accepts only
the invoice the recovery report creates (pending, the case's fee on the
recovered amount, due in 7 days, one per resolved case); admins and the
service role are unaffected.

## Part B — makes the loop safer and smarter (free, do when you can)

- [ ] **GitHub:** Settings → Branches → protect `main`: require the `check` status
      and a PR; allow squash merge; don't require reviews (the loop self-merges).
- [ ] **Staging:** create a second Supabase project (free tier). Put its URL, anon
      key, service role key, and DB URL in `.env.staging.local` (gitignored). The
      agent applies migrations and writes a seed script. Until this exists, schema
      migrations are 🔴 and UI can't be browser-tested without touching prod.
- [ ] **Read-only prod role:** run `ops/sql/readonly_role.sql` in the Supabase SQL
      editor (set the password first). Store the connection string as
      `SUPABASE_READONLY_DB_URL` in `.env.local`. Unlocks weekly metrics and the ops tick.
- [ ] **Sentry:** an auth token with read scopes → `SENTRY_AUTH_TOKEN`.
- [ ] **PostHog:** authorize the PostHog MCP (`/mcp` in a terminal session).
- [ ] **Cloud environment:** in Claude Code on the web, add the read-only DB URL and
      the staging values to the routine's environment, so cloud ticks can use them.
- [ ] **Google Search Console:** verify `usetribune.org` (DNS TXT on Cloudflare).
- [ ] Delete the orphaned E2E object `case-documents/f75ab011-…/*.pdf` in Storage.
