URGENT: backend down since 2026-10-31

`/api/health` still returns 503 (`{"ok":false,"auth":false,"db":false}`) as of
2026-12-28 (day 58). The restore window ends around 2027-01-29 (~32 days left). Nobody can sign in or start a case, so the build
loop has stopped shipping tenant features until this is fixed. Only Magnus can
restore it (free):

1. supabase.com → project `tribune` → **Restore project** (it was paused for
   inactivity on the free tier).
2. Wait for it to come up, then open https://usetribune.org/api/health and
   check for `{"ok":true,...}`.
3. Try Google sign-in on https://usetribune.org/login.

The daily health cron keeps it awake after that. Rest of SETUP.md Part A
(Google OAuth publishing status, Resend SMTP) is also needed before a tenant
can sign up.

---

# Escalations

Since 2026-10-30 the agent asks Magnus about only two things: **spending money**
and **contacting people** (`ops/CHARTER.md`). Each ask comes with a
recommendation. Answer inline under **Answer:**; a word is enough. The next tick
applies it. Unanswered asks never default to yes.

Things only Magnus can physically do (logins, accounts, dashboards) live in
`ops/SETUP.md`. They're to-dos, not permission requests.

---

## Digest — week of 2026-12-21 (review, 2026-12-28)

**The one thing, ninth week running:** the backend has been down 58 days.
Nobody can sign in or start a case. Restoring it is free and takes minutes
(steps in the URGENT block above). About **32 days are left (~2027-01-29)**;
after that it's SETUP.md "Plan B" (new free project, re-enter every Supabase
key in Vercel), which costs you more time, not less.

**Shipped (#62; CI green on `main` for every run, nothing reverted, no open
PRs).** One PR, merged 12-21 just after last week's digest: a tenant can no
longer write their own fee invoice (any amount, marked paid, or several per
case) from the browser; only the invoice their recovery report creates. If
that invoice fails to save, the tenant is told Tribune will send it separately
and the admin queue shows the case, instead of it closing silently with no
invoice. Proven on a throwaway local Postgres (re-run today: PASS). Needs
applying after the restore, with #59 (SETUP.md "Apply after restore").
Nothing shipped 12-22 → 12-28.

**Legal changes:** none to letters, citations, or deadline/damages math. For
completeness: #62 moved the 15% fee calculation into one tested function
(same math: recovered × rate, rounded to the cent) and the database now checks
it on tenant inserts. The fee and its rounding didn't change.

**Numbers:** none. No read access, and with the backend paused there is nothing
to count.

**What blocks the first paid recovery, in order:** (1) restore Supabase; (2) the
rest of SETUP Part A (~20 min); (3) tenants, via E-006. Unchanged since 11-02.
Queued this week (BACKLOG Now #1): nobody knows which of the repo's database
changes the paused database already has. The loop will write one read-only
check you paste into the SQL Editor right after restoring; it lists anything
missing and which file adds it, so the first real case doesn't hit a gap. No
reply to the last nine digests. If this file isn't reaching you, write one
line here saying what would.

**Ask (contacting people), open since 11-02:**
- **E-006: post the summer-mover outreach** (`ops/outreach/posts.md`).
  Recommendation: **yes, right after (1) and (2)**, not before. Free.
  **Answer:**

---

## Digest — week of 2026-12-14 (review, 2026-12-21)

**The one thing, eighth week running:** the backend has been down 51 days.
Nobody can sign in or start a case. Restoring it is free and takes minutes
(steps in the URGENT block above). About **39 days are left (~2027-01-29)**.
After that, the fallback is SETUP.md "Plan B" (new free project + re-entering
every Supabase key in Vercel), which is more of your time, not less.

**Shipped (#59, #60; CI green on `main` for every run, nothing reverted, no
open PRs).** Two small database PRs, both proven on a throwaway local Postgres
and applied nowhere:
- #59 Tenants can no longer edit their own case's status, amounts, fee, or
  deadline directly; only what their own buttons do (add the landlord's email or
  forwarding address before the first letter, report a recovery). Needs applying
  after the restore (SETUP.md "Apply after restore").
- #60 The code's database types now match the schema. No behavior change.
Nothing shipped 12-16 → 12-21; build ticks had nothing they're allowed to build.

**Legal changes:** none. #59 is SQL, #60 is types plus three status labels no
code uses yet; no letter, citation, or deadline/damages math changed.

**Numbers:** none. No read access, and with the backend paused there is nothing
to count.

**What blocks the first paid recovery, in order:** (1) restore Supabase; (2) the
rest of SETUP Part A (~20 min); (3) tenants, via E-006. Unchanged since 11-02.
Queued this week as insurance (BACKLOG Now #1): a tenant can currently write
their own fee invoice (any amount, or marked paid) straight to the database,
and if the invoice fails to save, the case still closes with no invoice and
nobody is told. Both would hit the first paid recovery directly. The fix is
provable locally, like #59. No reply to the last eight digests. If this file
isn't reaching you, write one line here saying what would.

**Ask (contacting people), open since 11-02:**
- **E-006: post the summer-mover outreach** (`ops/outreach/posts.md`).
  Recommendation: **yes, right after (1) and (2)**, not before. Free.
  *(Carried to the 2026-12-28 digest; answer there.)*

---

## Digest — week of 2026-12-07 (review, 2026-12-14)

**The one thing, seventh week running:** the backend has been down 44 days.
Nobody can sign in or start a case. Restoring it is free and takes minutes
(steps in the URGENT block above). About **46 days are left (~2027-01-29)**.
If the window lapses, the repo can now rebuild the database on a fresh free
project (SETUP.md "Plan B"), but that needs you to create the project and
re-enter the keys in Vercel, which is more work than clicking Restore.

**Shipped (#57; CI green on `main` for every run, nothing reverted, no open
PRs).** One PR, merged 12-07 just after last week's digest: a script that
builds the whole database from the repo's SQL on a throwaway local Postgres and
checks it against the code. It found two gaps that would have broken a fresh
project (a missing `is_admin()` function and a sign-in policy that looped on
itself). Both are fixed in new repo migrations, not applied anywhere. Re-ran
it today: still passes. Nothing shipped 12-08 → 12-14; build ticks had nothing
they're allowed to build and ended early.

**Legal changes:** none. #57 is database SQL only; no letter, citation, or
deadline/damages math changed.

**Numbers:** none. No read access, and with the backend paused there is nothing
to count.

**What blocks the first paid recovery, in order:** (1) restore Supabase; (2) the
rest of SETUP Part A (~20 min); (3) tenants, via E-006. Unchanged since 11-02.
Meanwhile the loop is queuing two small database fixes it can prove locally
(BACKLOG Now): stop tenants from editing their case's status and amounts
directly, and bring the code's database types up to date. Neither is a
blocker; they just mean less to fix after the restore. No reply to the last
seven digests. If this file isn't a good way to reach you, write one line here
saying what is.

**Ask (contacting people), open since 11-02:**
- **E-006: post the summer-mover outreach** (`ops/outreach/posts.md`).
  Recommendation: **yes, right after (1) and (2)**, not before. Free.
  *(Carried to the 2026-12-21 digest; answer there.)*

---

## Digest — week of 2026-11-30 (review, 2026-12-07)

**The one thing, sixth week running:** the backend has been down 37 days. Nobody
can sign in or start a case. Restoring it is free and takes minutes (steps in the
URGENT block above). About **53 days are left (~2027-01-29)** before Supabase may
delete the paused database. It held only test data, so if the window lapses you'd
create a fresh free project instead; the loop is now checking that the repo can
rebuild the schema for that case (below).

**Shipped (#55; CI green on `main` for every run, nothing reverted, no open
PRs).** One PR: the dashboard case list and sidebar now show the same deadline
the letters use. That was the last known deadline fix. Nothing else shipped
12-01 → 12-07: there was nothing the loop is allowed to build while the backend
is down, so build ticks ended early instead of making busywork.

**Legal changes** (merged this week):
- #55 Dashboard case list and sidebar card: the deadline comes from the tenant's
  forwarding-address answer, not stored move-out + 21. Without a forwarding date
  they never say "Deadline passed"; they show the earliest possible deadline.
  Also fixed a possible one-day-off error in the sidebar countdown (UTC vs. New
  York dates).

**Numbers:** none. No read access, and with the backend paused there is nothing
to count.

**What blocks the first paid recovery, in order:** (1) restore Supabase; (2) the
rest of SETUP Part A (~20 min); (3) tenants, via E-006. Code is ready for a first
case. New this week: BACKLOG Now #1 proves `supabase/` can rebuild the database
on an empty Postgres and writes a "Plan B: fresh project" in SETUP.md, in case
the restore window lapses. It touches no live system. No reply to the last six
digests. If this file isn't a good way to reach you, write one line here saying
what is.

**Ask (contacting people), open since 11-02:**
- **E-006: post the summer-mover outreach** (`ops/outreach/posts.md`).
  Recommendation: **yes, right after (1) and (2)**, not before. Free.
  *(Carried to the 2026-12-14 digest; answer there.)*

---

## Digest — week of 2026-11-23 (review, 2026-11-30)

**The one thing, fifth week running:** the backend has been down 30 days. Nobody
can sign in or start a case. Restoring it is free and takes minutes (steps in the
URGENT block above). Supabase keeps a paused free project restorable for about 90
days, so roughly **60 days are left (~2027-01-29)**. After that the database may be
gone. If you can't or won't restore it, say so under **Answer:** and the loop
will plan around it.

**Shipped (#47–#53; CI green on `main` for every run, nothing reverted, no open
PRs).** Seven small PRs, one a day, all making the letters and tenant screens
state the deadline correctly before the first real letter goes out. The tenant now
answers one question on the case page ("when did your landlord get your
forwarding address in writing?"), and the letters use the right deadline from it.

**Legal changes** (merged this week):
- #47 New `letterDeadline()`: the later of move-out + 21 days and forwarding
  address + 15 days, reusing the calculator's math. Not wired in yet at merge.
- #48 Letters 1–3 and triage use that date instead of the stored move-out + 21.
  Without a forwarding date, letters call move-out + 21 the *earliest possible*
  deadline. A letter can't be prepared until the tenant answers the question.
- #49 The tenant answers the forwarding-address question on the case page (date /
  not in writing / don't know). "Not in writing" is treated like "don't know":
  the statute text doesn't say, so the letters claim nothing either way.
- #50 Case page, letter-sent banner, timeline, and case-submitted email show the
  exact deadline only when known, otherwise "Earliest possible deadline".
- #51 Intake review step: no more "Your landlord's legal deadline", "appears to
  have passed", send-by promise, or double-damages sentence.
- #52 Case page describes what each letter says, quoting the templates. Removed
  wrong claims ("14-day window", "fee shifting", "the public record", "court
  summons").
- #53 Letter 3: removed "I will not write again. The next document you receive
  will be a summons." Tribune doesn't file and the tenant may not, so the letter
  couldn't back it. It still says the tenant intends to file in small claims.
- **Found this review, not yet fixed:** the dashboard case list and the sidebar
  card still show move-out + 21 as "Deadline" / "Deadline passed". Queued as
  BACKLOG Now #1 (`test-ok`).

**Numbers:** none. No read access, and with the backend paused there is nothing
to count.

**What blocks the first paid recovery, in order:** (1) restore Supabase; (2) the
rest of SETUP Part A (~20 min); (3) tenants, via E-006. The letters are now
ready for a first real case once these are done. No answer to the last five
digests. If this file isn't a good way to reach you, write one line here saying
what is.

**Ask (contacting people), open since 11-02:**
- **E-006: post the summer-mover outreach** (`ops/outreach/posts.md`).
  Recommendation: **yes, right after (1) and (2)**, not before. Free.
  *(Carried to the 2026-12-07 digest; answer there.)*

---

## Digest — week of 2026-11-16 (review, 2026-11-23)

**The one thing, fourth week running:** the backend has been down 24 days. Nobody
can sign in or start a case. Restoring it is free and takes minutes (steps in the
URGENT block above). The restore window runs to about late January. If the
dashboard says it can't be restored, or you've decided not to restore it, write
that under **Answer:** below and the loop will plan around it.

**Shipped (#40–#45; CI green on `main` for every run, nothing reverted, no open PRs).**
Six public pages, all live (200): the corrected landing section, four guides
(landlord kept the deposit; itemized statement; forwarding address; double
damages), and a `/guides` index. That covers what the verified statute text
supports, so the guide work is done for now.

**Legal changes** (merged this week):
- #40 Landing: removed "wear and tear is never deductible", the "Not deductible"
  stamps, and "potentially void". The section now quotes the verified § 47a-21(d)
  itemization text.
- #41 New guide, landlord kept the deposit: verified (d) quotes; four situations
  set against the text, with no conclusion about compliance.
- #42 New guide, itemized statement: verified (d) quotes. It says the text doesn't
  define how detailed a statement must be or which charges count.
- #43 New guide, forwarding address: both deadline branches, with worked dates
  from the calculator's own function.
- #44 New guide, double damages: the liability sentence and example arithmetic
  (deposit × 2, interest-only "$10 or twice"). Whether amounts returned reduce the
  doubling is listed as not covered.
- #45 `/guides` index: links only, no new legal claims.
- **Found this review, not yet fixed:** Letter 1 tells the landlord "That deadline
  was <date>, and it has passed." The date is move-out + 21 days and ignores the
  forwarding-address branch, so for some tenants the date is wrong and may not have
  passed yet. No letter has gone out (backend down), and the fix needs no
  migration. It's now BACKLOG Now #1. The case page's description of the letters
  is also wrong in places ("14-day window", "fee shifting", "court summons"). That's
  Now #2.

**Numbers:** none. There's no read access, and with the backend paused there's
nothing to count.

**What blocks the first paid recovery, in order:** (1) restore Supabase; (2) the
rest of SETUP Part A (~20 min); (3) tenants, via E-006. Meanwhile the loop fixes
the two letter items above, one PR a day, so the first letter is right when
sign-in works.

**Ask (contacting people), open since 11-02:**
- **E-006: post the summer-mover outreach** (`ops/outreach/posts.md`).
  Recommendation: **yes, right after (1) and (2)**, not before. Free.
  *(Carried to the 2026-11-30 digest; answer there.)*

---

## Digest — week of 2026-11-09 (review, 2026-11-16)

**The one thing, third week running:** the backend has been down 17 days. Nobody
can sign in or start a case. Restoring it is free and takes minutes (steps in the
URGENT block above). Supabase keeps a paused free project restorable for about 90
days, so roughly until late January. Check the dashboard, though. If it says it
can't be restored, write that under **Answer:** below.

**Shipped (#37, #38; CI green on `main` for every run, nothing reverted).**
- #37: the landing and login pages now say "Tribune" instead of "we". Unsourced
  figures are gone, and the law cards say only what the verified statute says.
- #38: a free deposit-deadline calculator at `/tools/deposit-deadline`. It's live,
  and so are the landing page, the guide, and `/moved-out` (all return 200).
- Since 11-10 the loop has had nothing it was allowed to build while the backend
  is down. This review queues two public-page items for it (below).

**Legal changes** (merged this week):
- #37 Landing law cards restate only verified § 47a-21(d) text and now include the
  forwarding-address branch. The escrow/annual-statement and burden-of-proof claims
  are removed.
- #38 The new calculator computes the later of tenancy end + 21 days and
  forwarding-address receipt + 15 days, in calendar days. It says it doesn't adjust
  for weekends or holidays.
- Flagged, not changed: the landing page still says wear and tear is "never
  deductible under Connecticut law". The verified statute text doesn't say that.
  It's now BACKLOG Now #1, so the build loop fixes it next.
- Flagged, not changed: the service agreement and invoice charge 1.5%/month on late
  fees and allow credit reporting. The invoice matches the agreement. Nobody has
  checked whether those terms hold up against a consumer in CT.
- Known gap, unchanged: the stored case deadline ignores the forwarding-address
  branch (needs a migration).

**Numbers:** none. There's no read access, and with the backend paused there's
nothing to count.

**What blocks the first paid recovery, in order:** (1) restore Supabase; (2) the
rest of SETUP Part A (~20 min); (3) tenants, via E-006. None of it is code.

**Ask (contacting people), open since 11-02:**
- **E-006: post the summer-mover outreach** (`ops/outreach/posts.md`).
  Recommendation: **yes, right after (1) and (2)**, not before. Free.
  *(Carried to the 2026-11-23 digest; answer there.)*

---

## Digest — week of 2026-11-02 (review, 2026-11-09)

**The one thing, again:** the backend has been down for 10 days (since 10-31). Nothing
else matters until it's back. Restoring is free and takes a few minutes: steps in the
URGENT block above. Supabase lets you restore a paused free project from the dashboard
for a limited window (90 days by its own docs, so about late January, but check the
dashboard). If it says the project can't be restored, write that under **Answer:**
below and the next tick will plan a fresh free project.

**Shipped (#29–#35, CI green on every run, nothing reverted).** No product code.
All seven PRs were daily "backend still down" journal entries. That was noise, so
LOOP.md now says build ticks don't journal "still down" at all; the weekly review
records the outage.

**One loop change (this PR).** While the backend is down, a build tick may now take
one public-page item a day (BACKLOG items marked `static-ok`): the landing-page voice
and accuracy fix, then the deposit-deadline calculator. They need no backend, and
they're the first thing a tenant reads once sign-in works. Tenant-flow work stays
paused.

**Legal changes** (merged this week): none. No letter, citation, or deadline or
damages math changed. The known gap is unchanged: the stored deadline is move-out + 21
days and ignores the "15 days after the forwarding address" branch (BACKLOG Next,
needs a migration).

**Numbers:** none. No read access (`SUPABASE_READONLY_DB_URL` isn't in the cloud
environment), and with the backend paused there was no usage to count.

**What blocks the first paid recovery, in order:** (1) restore Supabase; (2) the rest
of SETUP Part A (~20 min: Google sign-in to "In production", Resend SMTP in Supabase,
Vercel env vars); (3) tenants, via E-006. None of it is code.

**Ask (contacting people), still open from last week:**
- **E-006 — Post the summer-mover outreach** (`ops/outreach/posts.md`).
  Recommendation: **yes, right after (1) and (2)**, not before, so people who click
  can sign up. Free.
  *(Carried to the 2026-11-16 digest; answer there.)*

---

## Digest — week of 2026-10-26 (review, 2026-11-02)

**The one thing:** the site's backend has been down since 10-31 (Supabase project
paused), so nobody can sign in or start a case. Restoring it is free and takes a
few minutes; steps are in the URGENT block above. If Supabase says the project
can't be restored from the dashboard, add a line saying so here; the next tick
will plan a fresh free project instead.

**Shipped (#2–#27, all CI green, nothing reverted; the last five are outage journal entries).** The whole case flow is now
built: intake asks if the tenancy is residential; auto-triage; the tenant reads
and approves each letter in the app before Tribune sends it (Letters 1–3);
a daily cron tells the tenant when Letter 2 or 3 is ready, with one reminder; a
"your landlord replied" panel; an admin exception queue. Growth side: the
`/moved-out` page for summer movers, a CT deposit-law guide, sitemap and search
metadata, and outreach drafts. Safety: email templates now escape tenant input,
fonts no longer break the build, and a `/api/health` check plus daily keep-alive.
Since 10-31 the loop has built nothing, by design, because of the outage.

**Legal changes** (merged this week):
- #4 Letters 2 and 3 no longer claim "no response" / "no itemization" or promise "no further demand".
- #6 Tenant timeline labels the statutory deadline 21 days (was 30).
- #7, #8 Letters are regenerated server-side from the fixed templates at approval; tenant ticks an authorization statement; Letter 1 requires a forwarding address. Template text unchanged.
- #9 `/moved-out` quotes § 47a-21(d) verbatim; a test checks it against LEGAL_REVIEW_47a-21.md.
- #12 CT law guide quotes § 47a-21(d) verbatim and restates the two deadline branches and the damages rule.
- #13 Follow-up timing: Letter 2 offered 10 business days after Letter 1, Letter 3 7 business days after Letter 2. This is Tribune's schedule, not a statutory period.
- #17 After a landlord reply, Letter 2/3 can be offered without that wait (existing "did not resolve the matter" wording; cooldown and approval still apply).
- #18, #19 Triage requires a "yes, residential" answer; "no" declines the case.
- #21 Email templates HTML-escape interpolated values; letter wording unchanged.
- Known gap, not changed: the stored deadline is move-out + 21 days and ignores the
  "15 days after forwarding address" branch. Fixing it needs a migration (BACKLOG Next).

**Numbers:** none. There's no read-only database access in the cloud environment
(SETUP Part B), and with the backend paused there was no usage to count.

**What blocks the first paid recovery:** not code. (1) Restore Supabase. (2) The
rest of SETUP Part A (~20 min: Google sign-in to "In production", Resend SMTP in
Supabase, Vercel env vars). (3) Tenants: nobody has been invited yet.

**Ask (contacting people):**
- **E-006 — Post the summer-mover outreach** (`ops/outreach/posts.md`: Yale lists,
  r/newhaven, Facebook groups). Recommendation: **yes, but only after (1) and (2)**,
  so people who click can actually sign up. Every week of delay ages that cohort's
  claims. Posting is free.
  *(Carried to the 2026-11-09 digest; answer there.)*

---

## Digest — 2026-10-30 (evening)

Magnus granted full autonomy: the agent commits and merges whenever it wants, and
asks only before spending money or contacting people. The charter, loop, and
routine prompts now say so. The build tick runs every 2 hours.

Shipped today: the triage function (#5, merged by the 3pm build tick on its own),
the letter fixes (#4), and the re-plan and autonomy charter (#3).

Legal changes: #4 changed Letters 2 and 3 so they no longer state false facts
(the "no response" and "no itemization" claims and the "no further demand"
promise). Citations and damages math are unchanged.

Closed:
- **E-002 (attorney)** — declined by Magnus 2026-10-30.
- **E-003 (letter defects)** — fixed in #4.
- **E-004 (loosen the charter)** and **E-005 (self-merge)** — superseded by full
  autonomy, 2026-10-30.

Open: none that need an answer.

The one to-do that still matters: **`ops/SETUP.md` Part A (~20 min, free).** Prod
may not be able to send email until it's done, so letters, notifications, and
invoices all wait on it.
