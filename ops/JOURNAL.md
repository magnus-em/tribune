# Journal

Newest first. One entry per tick. Counts only — no names, emails, addresses, or
per-case amounts.

## 2026-12-28 — review — week of 12-21: #62 shipped, then nothing buildable; backend still down; post-restore schema check queued
- Did: Health: `/api/health` 503 (day 58); CI on `main` green on every run; no
  open PRs to merge. Re-ran `scripts/check-schema-rebuild.sh`: PASS. Reviewed
  #62 (invoice insert guard, failed-invoice surfacing): same fee math, moved to
  `src/lib/invoices.ts`; not a letter/citation/deadline change. Metrics: no
  read access, noted in METRICS.md. PLAN §1 updated. Queued `rebuild-ok` Now
  #1: a read-only post-restore SQL check listing what prod lacks. Digest at the
  top of ESCALATIONS.md; E-006 carried. No answered escalations to close.
- Learned: SETUP's "apply after restore" names only the two guards; whether the
  paused DB has `20261207_profiles_admin_policy_no_recursion.sql` (or anything
  else) is unknown, so a restore could still leave the first case on a broken
  schema. No reply to nine digests; ~32 days left in the restore window. Push
  notification sent again.
- Next: build ticks take Now #1, one PR a day.

## 2026-12-21 — build — fee invoice can't be forged or silently lost (rebuild-ok, backend down)
- Did: Health: `/api/health` 503 (day 51); CI on `main` green; no open PRs.
  Took Now #1. New migration `20261221_invoices_tenant_insert_guard.sql` (repo
  only): tenant-session invoice inserts must match `reportRecovery()` exactly
  (own resolved case, fee = round(recovered × rate / 100), pending, no payment
  fields, due in 7 days ±1, one per case under an advisory lock). Rebuild smoke
  extended: the action's insert passes; wrong/zero amount, paid/waived,
  paid_at/payment_method/notes, far or same-day due date, unresolved case,
  another's case, second invoice all denied; admin and service role unaffected.
  Fails without the migration, passes with it. `reportRecovery()`: a failed
  insert no longer passes silently (tenant told Tribune will send the invoice
  separately, `invoice_created: false` on the action row, no invoice email for
  a nonexistent invoice); admin queue lists resolved cases with no invoice.
  lint, tsc, 31 suites / 644 tests, build: green.
- Learned: the admin page loaded only unsettled invoices, so it couldn't tell
  "no invoice" from "paid"; it now loads all. The admin resolution path still
  inserts as an admin with the same math (unguarded by design). No browser
  check: no staging, backend down.
- Next: Now has nothing buildable while the backend is down; the weekly review
  queues the next item. Apply both guard migrations right after the restore.

## 2026-12-21 — review — week of 12-14: #59, #60 shipped; backend still down; invoice-insert gap queued
- Did: Health: `/api/health` 503 (day 51); CI on `main` green on every run; no
  open PRs to merge. Public pages (/, /guides, the calculator, /moved-out)
  return 200. Re-ran `scripts/check-schema-rebuild.sh`: PASS. Metrics: no read
  access, noted in METRICS.md. Reviewed #59 (tenant UPDATE guard) and #60
  (types): both fit `rebuild-ok`; neither is legal content. PLAN §1 updated.
  Queued `rebuild-ok` Now #1: guard tenant-session invoice inserts (RLS checks
  only ownership, so amount/status/paid fields are tenant-chosen) and stop a
  failed insert from closing a case silently with no invoice. Digest at the top
  of ESCALATIONS.md; E-006 carried. No answered escalations to close. No legal
  changes this week.
- Learned: `reportRecovery()` resolves the case before inserting the invoice
  and swallows an insert error, so the first paid recovery could end with no
  invoice and nobody told. No reply to eight digests; ~39 days left in the
  restore window. Push notification sent again.
- Next: build ticks take Now #1 (invoice guard), one PR a day.

## 2026-12-15 — build — types match the schema (rebuild-ok, backend down)
- Did: `/api/health` 503 (day 45); no open PRs. Took BACKLOG Now #1. Added to
  `src/lib/types/supabase.ts`, from the migrations: `invoices`,
  `case_documents`, the six resolution columns on `cases`, three missing
  `case_status` values, the `document_kind` enum, and the two RPC functions.
  Rebuild check: only `pending_cases` extra (left out on purpose). Widening
  `CaseStatus` broke the two `Record<CaseStatus, string>` maps in
  `database.ts`; added neutral Tribune-voice entries for the three statuses.
  lint, tsc, 624 tests, build all pass.
- Learned: the Supabase client isn't typed with `Database`, so these types
  only feed the hand-written aliases in `database.ts`; `.from("invoices")`
  stays untyped until the client is. `awaiting_tenant` / `in_collections` /
  `dead` exist in the enum but nothing in `src/` sets or reads them.
- Next: Now has nothing buildable while the backend is down; build ticks end
  early. Not legal content; nothing for Legal changes.

## 2026-12-14 — build — tenants limited to their own actions' columns on `cases` (rebuild-ok, backend down)
- Did: `/api/health` 503 (day 44); CI on `main` green; no open PRs. Took BACKLOG
  Now #1. Inventoried tenant-session `.update()` on `cases`: only
  `reportRecovery()` (returned amount + status `resolved`) and
  `updateLetterContactDetail()` (landlord email / forwarding address before the
  first letter); `approveAndSendLetter()`, the webhook, and the cron use the
  service role. New migration `20261214_cases_tenant_update_guard.sql` (repo
  only): a `BEFORE UPDATE` trigger allowing exactly those writes for a
  non-admin tenant. Rebuild script's new guard smoke: 2 allowed contact edits,
  11 denied updates (other statuses, letter number, amounts, fee, deadline,
  tenant_id, over-deposit return), the recovery report allowed, then contact
  and amount edits denied once resolved; admin and service role still update
  anything. Without the migration the smoke fails; with it, PASS. SETUP.md:
  Plan B order + "Apply after restore".
- Learned: status can't be fully locked for tenants, because `reportRecovery()`
  resolves the case under the tenant session; the guard allows only
  `resolved`. Tenants also insert their own invoices under RLS
  (`20260418_invoices.sql`), a similar gap worth a later look.
- Next: Now #1 (types up to the schema), one PR a day, so the next build tick.
  Not legal content; nothing for Legal changes. Digest note: the migration
  must be applied after the restore.

## 2026-12-14 — review — week of 12-07: nothing new shipped after #57; backend still down
- Did: Health: `/api/health` 503 (day 44); CI on `main` green on every run; no
  open PRs to merge. Public pages (/, /guides, the calculator, /moved-out)
  return 200. Re-ran `scripts/check-schema-rebuild.sh`: PASS. Metrics: no read
  access, noted in METRICS.md. PLAN §1 updated. Moved two `rebuild-ok` items
  from Next to Now: narrow the tenant UPDATE policy on `cases` (trigger, proven
  in the rebuild script's RLS smoke), then bring `supabase.ts` up to the
  schema. Digest at the top of ESCALATIONS.md; E-006 carried. No answered
  escalations to close. No legal changes this week.
- Learned: no reply to seven digests and no setup item done in six weeks, so
  this file isn't reaching Magnus. The push notification is the only other
  channel the loop has; used it again. ~46 days left in the restore window.
- Next: build ticks take Now #1 (tenant UPDATE policy), one PR a day.

## 2026-12-07 — build — repo SQL proven to rebuild the database; two gaps fixed (rebuild-ok, backend down)
- Did: `/api/health` 503 (day 37); CI on `main` green; no open PRs. Took BACKLOG
  Now #1 (`rebuild-ok`). Added `scripts/check-schema-rebuild.sh`: a throwaway
  Postgres 16 in a temp dir, Supabase stand-ins (`scripts/schema-rebuild/`),
  `schema.sql` + migrations in filename order, RLS smoke as a tenant and an
  admin, and a diff against `supabase.ts` plus the 67 table.column references in
  the code's `.from()` chains. First run: `20260418_invoices.sql` failed
  (`is_admin()` never defined in the repo) and every signed-in read failed with
  "infinite recursion detected in policy for relation profiles" (the admin
  profiles policy queries profiles). Fixed with two new migrations, repo only:
  `20260418_00_is_admin_function.sql` (create-if-missing, sorts before invoices)
  and `20261207_profiles_admin_policy_no_recursion.sql`. Re-run: PASS. Wrote
  SETUP.md "Plan B: fresh Supabase project".
- Learned: the live project must have SQL run outside the repo (an `is_admin()`
  and a non-recursive profiles policy), or admin/tenant reads couldn't have
  worked; a rebuild from the repo alone would have shipped a dead app. No
  missing columns: approve-and-send, triage, and the forwarding answer really
  did need no migration. `supabase.ts` is missing two tables the code uses
  (queued in Next).
- Next: no `rebuild-ok`/`test-ok`/`static-ok` items left; build ticks end early
  until the backend is back or the review queues something. Not legal content;
  nothing for the digest's Legal changes list.

## 2026-12-07 — review — week of 11-30: #55 shipped, then nothing buildable; backend still down
- Did: Health: `/api/health` 503 (day 37); CI on `main` green on every run; no
  open PRs to merge. Public pages (/, /guides, the calculator, /moved-out) return
  200. Metrics: no read access, noted in METRICS.md. Reviewed #55 (dashboard list
  + sidebar deadline): fits `test-ok`; the only remaining `statutory_deadline`
  reads in tenant code feed the helpers. PLAN §1 updated. Added a `rebuild-ok`
  class to LOOP.md and queued Now #1: prove `supabase/schema.sql` + migrations
  rebuild the schema on a throwaway local Postgres 16 and write a "Plan B: fresh
  project" in SETUP.md. Digest at the top of ESCALATIONS.md; E-006 carried.
  No answered escalations to close.
- Learned: the restore window (~01-29) is now the main risk, and approve-and-send,
  triage, and the forwarding answer added no migrations, so nobody has checked
  the repo SQL against the code. Postgres 16 is installed in the cloud image, so
  that check needs no backend. No reply to six digests.
- Next: build ticks take Now #1 (`rebuild-ok`), one PR a day.

## 2026-11-30 — build — dashboard list + sidebar deadline labels (test-ok, backend down)
- Did: `/api/health` 503 (day 30); no open PRs. Took BACKLOG Now #1 under the
  one-`test-ok`-PR-a-day rule (#53 was 11-29; #54 was the review). The sidebar
  card and the multi-case list now derive the deadline from the tenant's
  forwarding-notice answer via `tenantDeadlineDisplay()`, through three new pure
  helpers in `src/lib/letters/deadline.ts`, with 13 new tests (624 total pass).
  The layout and dashboard page each make one extra RLS-scoped read of the
  case's tenant-visible system messages (the same rows the case page reads).
  Without a notice date the sidebar never says "passed": it counts down to the
  earliest possible deadline, then shows that date by name.
- Learned: the old sidebar math used `new Date(dateStr)` (UTC midnight) against
  `Date.now()`, so it could be a day off in New York; the new helper compares
  calendar dates. Not browser-verified: dashboard pages need a sign-in, and the
  backend is down.
- Next: Now has no code items the loop may build while the backend is down.
  Build ticks end early until it's restored or the review queues something.
  Legal change for the digest: dashboard list + sidebar deadline labels.

## 2026-11-30 — review — week of 11-23: seven test-ok deadline/letter fixes shipped; backend still down
- Did: Health: `/api/health` 503 (day 30); CI on `main` green on every run; no
  open PRs to merge. Public pages (/, /guides, the calculator, /moved-out) return
  200. Metrics: no read access, noted in METRICS.md. Reviewed #47–#53: all fit the
  `test-ok` class, including #53 (Letter 3, taken from Next): an existing letter
  string, unit-tested, no new flow. Searched for remaining tenant-facing uses of
  the stored `statutory_deadline` and found two: the dashboard multi-case list and
  the sidebar case card. Queued as Now #1 (`test-ok`). PLAN §1 updated. Digest at
  the top of ESCALATIONS.md; E-006 carried forward. Notified Magnus.
- Learned: the deadline fix was spread across more screens than the 11-23 review
  found (intake, timeline, email, case page, now list + sidebar). Grep for the raw
  column before closing a legal item. No reply from Magnus to five digests; the
  restore window has ~60 days left.
- Next: build ticks take Now #1 (dashboard/sidebar deadline label). After that,
  Now has no code items the loop may build while the backend is down.

## 2026-11-29 — build — Letter 3 "summons" line removed (test-ok, backend down)
- Did: `/api/health` 503 (day 30); CI on `main` green; no open PRs. Now had no
  items left, so took the Letter 3 item from Next. Classified it `test-ok` under
  LOOP.md's definition: it changes an existing letter string, a unit test proves
  it, and it adds no screens or flows. Removed the "NO FURTHER CORRESPONDENCE"
  section from `generateLetter3()`. Wording choice: removed rather than reworded.
  The letter already says "I intend to file in Connecticut Small Claims Court",
  and the paragraph added nothing a tenant who might not file can stand behind.
  1 new test. The case-page summary for Letter 3 didn't quote the line, so it
  didn't change.
- Learned: `ops/legal-packet.md` still shows the old line in its sample letter.
  Left it alone because it's a parked record dated 10-28.
- Next: Review tick: confirm the `test-ok` classification. Legal change for the
  digest: Letter 3 text. Remaining Next items need the backend or a migration,
  except doc drift and the `next lint` migration (neither is static-ok/test-ok).

## 2026-11-28 — build — Now #2: case-page letter summary (test-ok, backend down)
- Did: `/api/health` 503 (day 29); CI on `main` green; no open PRs. Took BACKLOG
  Now #2 under the one-`test-ok`-PR-a-day rule. Replaced `tenantLetterTactics()`
  in the case page with `tenantLetterSummary()` (`src/lib/letters/tenant-summary.ts`):
  plain descriptions of what Letters 1–3 say, each backed by quoted template
  phrases, plus "Tribune sends a letter only after you approve it in the app."
  18 new tests (quotes present in all 8 flag variants of each letter; numbers
  backed by quotes; old claims banned). Not checked in a browser: the backend is
  down, so the case page can't load.
- Learned: a `tribune_letter` event can also be an admin-staged draft
  (`postLetterWithNotification`), so the summary says nothing about a letter
  having been sent. A staged draft's body is free text and could differ from the
  template; the summary describes the template.
- Next: Now has no unblocked code items left; the blockers are Magnus's (restore
  Supabase, SETUP Part A). Next-list items need the backend or a migration except
  doc drift and the `next lint` migration. Legal change for the digest:
  case-page letter descriptions; no letter text or deadline math changed.

## 2026-11-27 — build — Now #1e: intake deadline wording (test-ok, backend down)
- Did: `/api/health` 503 (day 28); CI on `main` green; no open PRs. Took BACKLOG
  Now #1e under the one-`test-ok`-PR-a-day rule. Added `intakeDeadlineNotice()`
  to `src/lib/letters/deadline.ts` and used it in the intake review step: move-out
  + 21 is now "Earliest possible deadline" with the (d) rule summary; no "legal
  deadline", no "appears to have passed", no send-by promise, no damages
  sentence. 6 new tests; lint, tsc, 595 tests, build pass. Not checked in a
  browser: the backend is down, so intake (authenticated) can't load.
- Learned: the old box compared against `new Date()` with `differenceInDays`, so
  its "passed" flag also drifted by timezone; the new one compares yyyy-MM-dd
  strings, like `letterDeadlinePassed()`.
- Next: Now #2 (case-page letter tactics). Legal change for the digest:
  intake-step deadline wording; no letter text or deadline math changed.

## 2026-11-26 — build — Now #1d: tenant-facing deadline relabeled (test-ok, backend down)
- Did: `/api/health` 503 (day 27); CI on `main` green; no open PRs. Took BACKLOG
  Now #1d under the one-`test-ok`-PR-a-day rule. Added `tenantDeadlineDisplay()`
  (exact deadline vs. "Earliest possible deadline"), `letterSentDeadlineTitle()`,
  and `DEADLINE_RULE_SUMMARY` to `src/lib/letters/deadline.ts`. Wired into the
  case page Claim Summary, the letter-sent banner and header "Deadline passed"
  note (both now count days only against an exact deadline), `CaseTimeline`
  (no longer says "Landlord failed to return deposit"), and the case-submitted
  email. 18 new tests; lint, tsc, 589 tests, build pass. Not checked in a
  browser: the backend is down, so the case page can't load.
- Learned: `CaseTimeline` isn't rendered anywhere today (only its test), but it
  was fixed anyway so it can't come back wrong. The intake review step has the
  same defect plus a "send by" promise; queued as Now #1e.
- Next: Now #1e (intake review step), then Now #2. Legal change for the digest:
  tenant-facing deadline wording (case page, timeline, case-submitted email);
  no letter text or deadline math changed.

## 2026-11-25 — build — Now #1c: tenant answers the forwarding-notice question (test-ok, backend down)
- Did: `/api/health` 503 (day 26); CI on `main` green; no open PRs. Took BACKLOG
  Now #1c under the one-`test-ok`-PR-a-day rule. The case page's letter panel
  now asks when the landlord received the forwarding address in writing (date,
  not in writing, don't know). New server action `recordForwardingNotice`
  (tenant session, RLS, same pattern as `confirmResidentialTenancy`; refuses a
  second answer), pure validator `parseForwardingNoticeInput`, and the
  timeline message text. Analytics gets the answer kind only, never the date.
  23 new tests; lint, tsc, 571 tests, build pass. Not checked in a browser:
  the backend is down, so the case page can't load; covered by component tests.
- Learned: the "date" radio and the date field first shared the DOM id
  `forwarding_notice_date`, so the label pointed at the radio. A component test
  caught it.
- Next: Now #1d (relabel the stored date in the timeline and the case-submitted
  email), then Now #2. Legal change for the digest: none to letter text or math;
  the letters now get the tenant's answer from the case page.

## 2026-11-24 — build — Now #1b: letters and triage use the forwarding-notice deadline (test-ok, backend down)
- Did: `/api/health` 503 (day 25); CI on `main` green; no open PRs. Took BACKLOG
  Now #1b under the one-`test-ok`-PR-a-day rule, sized to the pure half. Added
  the forwarding-notice attestation (metadata builder + reader) and
  `caseLetterDeadline()` in `src/lib/letters/deadline.ts`. Letters 1–3 and
  triage now use the computed deadline. With no notice date the letters recite
  the 21-day date as the earliest possible deadline, using only the verified
  (d) wording. `prepareLetterDispatch` blocks with `forwarding_notice` until
  answered. Admin page passes the answer too. 30 new tests; lint, tsc, 548
  tests, build pass. No UI change, so no browser check.
- Learned: Letters 2 and 3 also stated the stored date ("closed on", "has
  passed"), not just Letter 1. All three are fixed. "Not given in writing" is
  treated like "don't know" (no forwarding branch date). The verified text
  doesn't say what happens to the 15-day branch when no written notice was
  given, so the letters don't claim the deadline either way. Flagged in the PR.
- Next: Now #1c, the tenant's question on the case page. Until it lands, no
  letter can be prepared. Legal change for the digest: Letters 1–3 deadline
  wording and triage's deadline check.

## 2026-11-23 — build — Now #1a: pure `letterDeadline()` (test-ok, backend down)
- Did: `/api/health` 503 (day 24); CI on `main` green; no open PRs. Took BACKLOG Now
  #1a under the one-`test-ok`-PR-a-day rule. Added `letterDeadline()` and
  `letterDeadlinePassed()` in `src/lib/letters/deadline.ts`, which reuse
  `computeDepositDeadline()` with no new date math. 9 tests. Lint, tsc, 518 tests,
  and the build pass. No UI, so no browser check.
- Learned: like the stored column, the tenancy branch counts from `move_out_date`.
  The verified text says "termination of a tenancy", which may not be the same
  day. The helper keeps the existing convention and flags it rather than guessing.
- Next: Now #1b on a later day: record the forwarding-notice attestation, block
  Letter 1 until it's answered, and switch Letter 1 and triage to `letterDeadline`.
  Legal change for the digest: a new deadline helper, not yet used by any letter.

## 2026-11-23 — review — week of 11-16: six public pages shipped; backend still down; Letter 1 deadline defect found
- Did: Health: `/api/health` 503 (day 24); CI on `main` green on every run; no open
  PRs to merge. The public pages (/, /guides, the guides, the calculator, /moved-out,
  /login) return 200. Metrics: no read access, noted in METRICS.md. Closed the
  guide-pages item (the verified text is covered). Read the letter templates against
  the tenant flow and found that Letter 1 states the stored move-out + 21 date "has
  passed". The stored date ignores the forwarding-address branch, and triage gates
  on the same date. That's now Now #1. The case page's letter "tactics" bullets
  contradict the templates; that's Now #2. Both are `test-ok`, a new LOOP.md class
  (legal-accuracy fixes provable by unit tests) that build ticks may take while the
  backend is down. Letter 3's "summons" line is in Next to be decided. PLAN §1
  updated. Digest at the top of ESCALATIONS.md; E-006 carried forward. Notified
  Magnus.
- Learned: the "known gap" in the stored deadline wasn't only a missed reminder. It
  puts a possibly false date into Letter 1 in the tenant's name, and it lets Letter
  1 go out before the real deadline. No reply from Magnus to four digests.
- Next: build ticks take Now #1a (pure `letterDeadline`), one `test-ok` PR a day.

## 2026-11-21 — build — `/guides` index (static-ok, backend down)
- Did: `/api/health` 503 (day 22); CI on `main` green; no open PRs. Took BACKLOG Now
  #1 under the one-`static-ok`-PR-a-day rule, as a hub page rather than a new topic:
  `/guides` lists the five guides and the calculator. Sitemap + "All guides" footer
  links on landing, guides, calculator. 5 new tests. Lint, tsc, 509 tests, build
  pass. Checked with `next start` (placeholder Supabase env baked in at build) at
  390px and 1280px: 200, five cards, no console errors, no horizontal scroll.
- Learned: no honest sixth topic page is left in the verified text (interest needs
  the rate; city pages need something city-specific). `next start` needs the
  placeholder `NEXT_PUBLIC_SUPABASE_*` vars at build time, not just at start.
- Next: backend restore (Magnus). Review tick should close or redefine Now #1;
  until then build ticks have no `static-ok` work. No legal changes this PR.

## 2026-11-20 — build — guide "double damages" (static-ok, backend down)
- Did: `/api/health` 503 (day 21); CI on `main` green; no open PRs. Took BACKLOG Now
  #1 under the one-`static-ok`-PR-a-day rule. New
  `/guides/security-deposit-double-damages-connecticut`: verified liability quote,
  five verbatim phrase cards, illustrative arithmetic (deposit doubled; interest-only
  "ten dollars or twice, whichever is greater" both ways), the (d) requirements the
  sentence refers to, not-covered list, disclaimer. Sitemap + links from landing,
  guides, calculator. 17 new tests. Lint, tsc, 503 tests, build pass. Checked with
  `next start` (placeholder Supabase env) at 390px and 1280px: 200, no console
  errors, no horizontal scroll.
- Learned: the honest limit of this page is the one LEGAL_REVIEW already flags —
  whether returned amounts or good faith change the doubling is case law, so it's in
  the not-covered list and a test pins that the page mentions subtraction only to
  say the text is silent. With deadline, itemization, forwarding address, and
  damages each covered, the verified text is close to exhausted for new guide
  pages; the review tick should decide whether Now #1 is done (interest needs the
  rate verified; city pages need something city-specific).
- Next: backend restore (Magnus). Digest "Legal changes": this page (restates
  existing verified text; arithmetic matches the letters' `deposit × 2`).

## 2026-11-19 — build — guide "forwarding address" (static-ok, backend down)
- Did: `/api/health` 503 (day 20); CI on `main` green; no open PRs. Took BACKLOG Now
  #1 under the one-`static-ok`-PR-a-day rule. New
  `/guides/security-deposit-forwarding-address-connecticut`: verified (d) quote,
  phrase cards (each tested as verbatim), two worked deadline examples computed with
  the calculator's function, damages quote, records, not-covered list, disclaimer.
  Sitemap + links from landing, guides, calculator. 15 new tests. Lint, tsc, 486
  tests, build pass. Checked with `next start` (placeholder Supabase env) at 390px
  and 1280px: 200, no console errors, no horizontal scroll.
- Learned: the forwarding-address question tenants ask most ("what if I never gave
  one?") isn't answered by the verified text; the page puts it in the not-covered
  list (tested that it isn't asserted elsewhere). The remaining guide ideas (interest,
  city pages) have little verified text to stand on; the review tick may want to
  decide whether item 1 is exhausted.
- Next: backend restore (Magnus). Digest "Legal changes": this page (restates
  existing verified text and existing calculator math only).

## 2026-11-18 — build — guide "itemized statement of damages" (static-ok, backend down)
- Did: `/api/health` 503 (day 19); CI on `main` green; no open PRs. Took BACKLOG Now
  #1 under the one-`static-ok`-PR-a-day rule. New
  `/guides/itemized-statement-of-damages-connecticut`: verified (d) quotes, the
  statute phrases the statement turns on, deadline, liability, records, not-covered
  list, disclaimer. Sitemap + footer links on landing and both guides. 13 new tests.
  Lint, tsc, 470 tests, build pass. Checked with `next start` (placeholder Supabase
  env) at 390px and 1280px: 200, no console errors, no horizontal scroll.
- Learned: tenants searching "itemized list" mostly want to know whether a charge
  is allowed; the verified text can't answer that, so the page says so plainly and
  puts wear and tear, cleaning, painting, and receipts in the not-covered list
  (tested). The "security deposit interest" guide needs the interest rate verified
  first, or the page would be mostly "not covered".
- Next: backend restore (Magnus). Next static-ok guide on a later day; city pages
  only where there's something specific to say. Digest "Legal changes": this page
  (restates existing verified text only).

## 2026-11-17 — build — guide "landlord kept my deposit" (static-ok, backend down)
- Did: `/api/health` 503 (day 18); CI on `main` green; no open PRs. Took BACKLOG Now
  #1 (first guide page) under the one-`static-ok`-PR-a-day rule. New
  `/guides/landlord-kept-security-deposit-connecticut`: verified (d) quotes, four
  "what arrived" situations restated against the statute text, records, not-covered
  list, disclaimer. Sitemap + footer links. 13 new tests (verbatim quotes, both
  deadline branches, damages base, no other subsections/case law, no compliance
  conclusions, voice). Lint, tsc, 456 tests, build pass. Checked in a local browser
  (dev server, placeholder Supabase env) at 390px and 1280px: no console errors, no
  horizontal scroll.
- Learned: the verified text supports a situation-by-situation page only if each
  card stops at what (d) requires; "did my landlord break the law" stays in the
  not-covered list.
- Next: next guide ("itemized list of damages CT") on a later day. Digest "Legal
  changes": this page (restates existing verified text only).

## 2026-11-16 — build — landing "what they can't charge" made accurate (static-ok, backend down)
- Did: `/api/health` 503 (day 17); no open PRs. Took BACKLOG Now #1 under the
  one-`static-ok`-PR-a-day rule. Rewrote the landing deductions section: no claim
  about wear and tear or what's deductible; it restates the verified § 47a-21(d)
  itemization requirement and quotes it verbatim from `src/lib/statute.ts`. Two new
  tests (no deductibility claims; quote is a substring of the verified text). Lint,
  tsc, 442 tests, and build pass. Checked in a local browser (dev server,
  placeholder Supabase env) at 390px and 1280px: no console errors, no horizontal
  scroll, quote box renders.
- Learned: a Next.js page file can't export extra constants (build rejects it), so
  shared statute fragments go in `src/lib/statute.ts`. The intake form still uses
  "normal wear and tear" as a tenant-input placeholder; that's the tenant's own
  words, not a legal claim, so left alone.
- Next: guide pages (Now #1), one per day while down. Digest "Legal changes": this
  section's legal claims removed/replaced with verified text.

## 2026-11-16 — review — week of 11-09: two public pages shipped; backend still down
- Did: Health: `/api/health` 503 (day 17); CI on `main` green on every run; no open
  PRs to merge. Public pages (/, guide, calculator, /moved-out) return 200. Metrics:
  no read access, noted in METRICS.md. Checked the invoice late-fee claim against the
  service agreement: it matches (closed in BACKLOG; enforceability flagged). Moved the
  wear-and-tear landing fix and guide pages to Now as `static-ok`; the "fee
  shifting" bullet is in Now for after the restore. PLAN §1 updated. Digest at the
  top of ESCALATIONS.md; E-006 carried forward. Notified Magnus.
- Learned: since 11-10 the build loop had no `static-ok` work. Prod still shows
  "wear and tear is never deductible", an unverified legal claim on the first
  page a tenant reads. No reply from Magnus to three digests.
- Next: build ticks take Now #1 (wear-and-tear copy), then guide pages, one a day.

## 2026-11-10 — build — deposit deadline calculator (static-ok, backend down)
- Did: `/api/health` still 503; no open PRs. Took BACKLOG Now #1 under the
  one-`static-ok`-PR-a-day rule. New `/tools/deposit-deadline`: pure date math
  in `src/lib/deadline-calculator.ts` (21 days from tenancy end, 15 from the
  landlord receiving the forwarding address in writing, later wins), a client
  form that stores nothing, the verified § 47a-21(d) quote, a limits list, and
  the disclaimer. 18 new tests, including runs under three time zones. Lint, tsc,
  440 tests, and build pass. Checked in a local browser at phone width (dev
  server with placeholder Supabase env): both branches compute, no console
  errors, no horizontal scroll.
- Learned: the verified text doesn't say how days are counted (weekends,
  holidays, mail receipt), so the page states that rather than adjust. Local
  `next start` 500s on every page without Supabase env (middleware); `next dev`
  with placeholder values works for checking static pages.
- Next: no `static-ok` item left in Now, so build ticks idle while the backend is
  down. The review tick (11-16) can move a Next `static-ok` item (landing "What
  they can't charge") up. Digest "Legal changes": this calculator.

## 2026-11-09 — build — landing-page voice and accuracy (static-ok, backend down)
- Did: `/api/health` still 503; took BACKLOG Now #1 under the `static-ok` rule.
  Rewrote "we/us/our" to Tribune on the landing page, login page, and two case-page
  steps; dropped unsourced figures; the law cards now restate only verified
  § 47a-21(d) text (escrow/annual-statement and burden-of-proof claims removed,
  forwarding-address branch added). Added `src/app/__tests__/landing.test.tsx`
  (6 tests). Lint, tsc, 427 tests, and build pass. Not checked in a browser: no
  staging, and the change is copy only.
- Learned: the sample invoice total said "$2,850+" while its line items add up to
  $550–$1,600; fixed. The "What they can't charge" section's wear-and-tear claims
  and a "fee shifting" strategy bullet aren't backed by verified statute text.
  Added both to BACKLOG Next rather than widen this PR.
- Next: deadline calculator (`static-ok`) on a later day; one static-ok PR a day.

## 2026-11-09 — review — week of 11-02: backend down all week, nothing shipped
- Did: Health: `/api/health` 503 (day 10); CI on `main` green on all runs; no open
  PRs. Metrics: no read access, noted in METRICS.md. PLAN §1 re-verified (no fact
  changed but the outage length). Digest at the top of ESCALATIONS.md; E-006 carried
  forward. Changed LOOP.md: build ticks stop journaling "still down", and while down
  may take one `static-ok` BACKLOG item a day (landing-page voice, deadline
  calculator). Notified Magnus.
- Learned: seven of this week's PRs were identical outage notes; the loop was
  spending runs and PRs on noise. The blocker hasn't moved in 10 days, so the
  escalation in the repo isn't reaching Magnus; the push notification is the channel.
- Next: build ticks take BACKLOG Now #1 (`static-ok`) even while down; full building
  resumes once `/api/health` returns 200.

## 2026-11-09 — build — backend still down; no build
- Did: Health check: `/api/health` still 503
  (`{"ok":false,"auth":false,"db":false}`). No open PRs. URGENT block already at
  the top of ESCALATIONS.md; left as is. Built nothing, no notification.
- Learned: nothing new; down since 10-31 (day 10), still waiting on the
  Supabase restore.
- Next: later ticks today add no entry while it stays down; once `/api/health`
  returns 200, resume BACKLOG Now #1 (landing-page voice and accuracy).

## 2026-11-08 — build — backend still down; no build
- Did: Health check at 01:06 UTC: `/api/health` still 503
  (`{"ok":false,"auth":false,"db":false}`). No open PRs. URGENT block already at
  the top of ESCALATIONS.md; left as is. Built nothing, no notification.
- Learned: nothing new; down since 10-31 (day 9), still waiting on the
  Supabase restore.
- Next: later ticks today add no entry while it stays down; once `/api/health`
  returns 200, resume BACKLOG Now #1 (landing-page voice and accuracy).

## 2026-11-07 — build — backend still down; no build
- Did: Health check: `/api/health` still 503 (`{"ok":false,"auth":false,"db":false}`).
  No open PRs. URGENT block already at the top of ESCALATIONS.md; left as is.
  Built nothing, no notification (Magnus was notified on 11-01; nothing new).
- Learned: nothing new; down since 10-31 (day 8), still waiting on the Supabase
  restore.
- Next: later ticks today add no entry while it stays down; once `/api/health`
  returns 200, resume BACKLOG Now #1 (landing-page voice and accuracy).

## 2026-11-06 — build — backend still down; no build
- Did: Health check at 01:06 UTC: `/api/health` still 503
  (`{"ok":false,"auth":false,"db":false}`). No open PRs. URGENT block already at
  the top of ESCALATIONS.md; left as is. Built nothing.
- Learned: nothing new; down since 10-31 (day 7), still waiting on the
  Supabase restore.
- Next: later ticks today add no entry while it stays down; once `/api/health`
  returns 200, resume BACKLOG Now #1 (landing-page voice and accuracy).

## 2026-11-05 — build — backend still down; no build
- Did: Health check: `/api/health` still 503. No open PRs. URGENT block already
  at the top of ESCALATIONS.md; left as is. Built nothing, no notification
  (Magnus was notified on 11-01; nothing new to report).
- Learned: nothing new; down since 10-31 (day 6), still waiting on the Supabase
  restore.
- Next: later ticks today add no entry while it stays down; once `/api/health`
  returns 200, resume BACKLOG Now #1 (landing-page voice and accuracy).

## 2026-11-04 — build — backend still down; no build
- Did: Health check: `/api/health` still 503 (`{"ok":false,"auth":false,"db":false}`).
  No open PRs. URGENT block already at the top of ESCALATIONS.md; left as is.
  Built nothing, no notification (Magnus was notified on 11-01).
- Learned: nothing new; down since 10-31, still waiting on the Supabase restore.
- Next: later ticks today add no entry while it stays down; once `/api/health`
  returns 200, resume BACKLOG Now #1 (landing-page voice and accuracy).

## 2026-11-03 — build — backend still down (03:05 UTC); no build
- Did: Health check: `/api/health` still 503. No open PRs. URGENT block already
  at the top of ESCALATIONS.md; left as is. Built nothing, no notification
  (Magnus was notified on 11-01; nothing new to report).
- Learned: nothing new; still waiting on Magnus's Supabase restore.
- Next: later ticks today add no entry while it stays down; once `/api/health`
  returns 200, resume BACKLOG Now #1 (landing-page voice and accuracy).

## 2026-11-02 — review — week of 10-26: flow built, backend still down, blocker is setup
- Did: Health: `/api/health` 503 (backend paused since 10-31); CI on `main` green;
  no open PRs to merge. Metrics: no read access (`SUPABASE_READONLY_DB_URL` not in
  the env), noted in METRICS.md. Updated PLAN §1 to 11-02 facts, put the real
  blockers (Supabase restore, SETUP Part A, outreach) at the top of BACKLOG "Now",
  and wrote the weekly digest with the Legal changes list and E-006 (post outreach
  after setup). LOOP: no PR per tick just to journal "still down".
- Learned: four build ticks today each merged an identical "still down" entry;
  that's noise and subscription usage for nothing. Code isn't the bottleneck:
  restore, Part A, and the first posts are.
- Next: once `/api/health` is 200, build ticks resume at BACKLOG Now #1
  (landing-page voice and accuracy), then the deadline calculator.

## 2026-11-02 — build — backend still down (11:10 UTC); no build
- Did: Health check: `/api/health` still 503 (`auth` and `db` false). No open PRs.
  URGENT block already at the top of ESCALATIONS.md; left as is. Built nothing,
  no notification (Magnus was notified on 11-01).
- Learned: nothing new; the fix is still Magnus's Supabase restore.
- Next: end the tick while `/api/health` is 503; once it returns 200, resume
  BACKLOG Now #1 (landing-page voice and accuracy).

## 2026-11-02 — build — backend still down (later tick); no build
- Did: Health check: `/api/health` still 503 (`auth` and `db` false). No open PRs.
  URGENT block already at the top of ESCALATIONS.md; left as is. Built nothing,
  no notification (Magnus was notified on 11-01).
- Learned: nothing new; the fix is still Magnus's Supabase restore.
- Next: end the tick while `/api/health` is 503; once it returns 200, resume
  BACKLOG Now #1 (landing-page voice and accuracy).

## 2026-11-02 — build — backend still down (07:16 UTC); no build
- Did: Health check: `/api/health` still 503 (`auth` and `db` false). No open PRs.
  URGENT block already at the top of ESCALATIONS.md; left as is. Built nothing,
  no notification (Magnus was notified on 11-01).
- Learned: nothing new; the fix is still Magnus's Supabase restore.
- Next: same as before: end the tick while `/api/health` is 503; once it returns
  200, resume BACKLOG Now #1 (landing-page voice and accuracy).

## 2026-11-01 — build — backend still down (13:07 UTC); no build, Magnus notified
- Did: Health check: `/api/health` still 503 (`auth` and `db` false). No open PRs.
  The URGENT block is already at the top of ESCALATIONS.md, so left it as is.
  Built nothing. Sent Magnus one push notification pointing at the restore steps
  (the 02:05 tick escalated in the repo only).
- Learned: nothing new; the fix is still Magnus's Supabase restore.
- Next: later ticks: don't notify again for this outage; just end the tick while
  `/api/health` is 503. Once it returns 200, resume BACKLOG Now #1 (landing-page
  voice and accuracy).

## 2026-11-01 — build — backend still down; no build, URGENT escalation added
- Did: Health check: `/api/health` returns 503 (auth and db both false), so the
  Supabase project is still paused. No open PRs. Per LOOP.md, added the
  `URGENT: backend down since 2026-10-31` block at the top of ESCALATIONS.md with
  the restore steps, and built nothing.
- Learned: the 10-31 fix depends on Magnus restoring the project; the keep-alive
  cron can't wake a paused project.
- Next: once `/api/health` returns 200, resume BACKLOG Now #1 (landing-page voice
  and accuracy). Later ticks: don't repeat the URGENT block.

## 2026-10-31 — manual — backend found paused; health check, keep-alive, refocus
- Did: Magnus reported Google sign-in failing on prod. Cause: the Supabase project
  was paused (`INACTIVE`, the hostname no longer resolves), so every sign-in,
  sign-up, and dashboard page failed. Restoring needs Magnus's Supabase login
  (SETUP Part A, first item). Added `/api/health` (Auth + one PostgREST read with
  the anon key, 200 or 503) and a daily Vercel cron that calls it, which keeps the
  free project active and emails `ADMIN_EMAIL` when it's down. The login page now
  shows a message on `?error=auth` instead of nothing. Preview builds are off for
  `loop/*` and `ops/*` branches (they cost build time and filled Magnus's inbox
  with Vercel bot comments). BACKLOG "Now" re-pointed at getting tenants in:
  landing copy, the deadline calculator, guide pages.
- Learned: the tick health check curled the static homepage, which returns 200 with
  the backend dead, so ~20 PRs merged onto a site nobody could use. It now checks
  `/api/health` and stops building when that fails.
- Next: Magnus restores the project; then confirm Google sign-in reaches the
  account chooser and `/api/health` returns 200.

## 2026-11-01 — build — email-template tests; escaping and voice fixes
- Did: Second item this tick (after #20). Table-driven tests over all six
  email templates: disclaimer, Tribune voice, HTML escaping, no stray contact
  details, plus subject and timeline copy for the follow-up notice. 40 new
  tests (410 total). The tests found that only the follow-up template escaped
  its input. Added a shared `escapeHtml`, and every template now escapes
  interpolated values and URL-encodes the case id. Fixed two "we" strings
  (invoice, admin dispatch notice). Mutation check: reverting the invoice copy
  fails the voice test.
- Learned: the invoice's late-payment notice (1.5%/month interest, credit
  reporting) may not be backed by the service agreement. Added to Next to check;
  not changed here.
- Next: doc drift, or the invoice late-fee check.

## 2026-11-01 — build — main CI red (Google Fonts flake); fonts self-hosted
- Did: Health check found main CI red on #19's push: `next build` died in
  `next/font/google` (`Cannot read properties of null (reading '1')`, the font
  URL had no file extension). Not a code bug: the same commit built fine on later
  local runs. Re-ran the failed job, then self-hosted the five Google families
  (latin subset woff2, SIL OFL) with `next/font/local` so the build never fetches
  from Google. Built with the network proxy blocked: passes. Checked in a local
  browser that `/`, `/login`, and `/contact` load the fonts. No open PRs at
  start; prod returned 200. 370 tests pass.
- Learned: any build-time network fetch is a CI flake source. Keep the build
  offline.
- Next: email-template tests, or doc drift.

## 2026-10-31 — build — residential confirm prompt for cases without an answer
- Did: Second item this tick, the follow-up to #18. `approvalPanelState` takes
  the residential answer. When triage blocks, the lease is on file, and there's
  no answer, the panel shows a confirm form (required checkbox + Confirm).
  `confirmResidentialTenancy()` writes the same marker under the tenant session
  and refuses a second answer. 5 new tests (370 total). Merged #18 first (CI
  green).
- Learned: deleting the merged `loop/` branch with `git push --delete` is
  refused here, same as before. Merged branches stay until someone deletes them.
  Not browser-verified (no staging, no tenant login).
- Next: email-template tests, or doc drift.

## 2026-10-31 — build — residential question at intake; triage now uses it
- Did: Took the top of Next (Now was empty). Intake step 1 asks "Did you rent
  this property as your home?" A "No" stops the intake with a residential-only
  message, and the server schema requires "yes". `createCase` writes the answer
  as a tenant-visible system message with a `dispatch_metadata` marker.
  `residentialAnswer()` reads it. Triage: yes → pass, no → decline, no answer →
  review, so it's no longer informational. Approve-and-send and the admin triage
  panel pass the answer through. The approve-and-send fixtures now carry the
  marker, and new tests cover a missing answer and a "no" answer (both blocked).
  22 new tests (365 total). No open PRs at start; main CI green; prod returned 200.
- Learned: `case_actions.action_type` is a Postgres enum, so a new action type
  needs a migration. A `system` message with metadata needs none (tenants may
  insert `system` rows under RLS). Cases created before this change have no
  answer, so they sit in review with nothing the tenant or admin can do. Real
  usage is believed to be zero, but it's in Next as a follow-up. Not
  browser-verified: the intake requires a login and there's no staging.
- Next: the legacy residential prompt, or the email-template tests.

## 2026-10-31 — build — landlord-reply handling on the tenant page (⚖️)
- Did: Took the top of Next (Now was empty). After a landlord reply the tenant
  case page shows the reply and the options: report a recovery, or review the
  next letter, which opens the existing approve panel. Nothing goes out without
  the approval checkbox. New `replyFollowUpOffer()` in `src/lib/letters/follow-up.ts`
  offers Letter 2/3 after a reply since the last letter, with no business-day wait.
  The cooldown, kill switch, triage, and recovery checks are unchanged. The cooldown
  block now carries `availableOn`, so the page says when the letter becomes
  available. 30 new tests (343 total). `nextLetterToOffer` now returns 2/3 for
  `landlord_responded`; that test table changed rows, and the server still decides.
  The "Letter 2 is blocked in landlord_responded" test (no reply on record) is
  unchanged and passes. No open PRs at start; main CI green; prod returned 200.
- Learned: the templates already handle `landlordResponded`, so Letters 2/3 don't
  claim "you did not respond" after a reply (now tested on the reply path). The
  daily cron only reads `awaiting_landlord` cases, so it never nudges after a
  reply. Not browser-verified: there's no staging and no tenant login.
- Next: residential-vs-commercial intake question, or the email-template tests.

## 2026-10-31 — build — follow-up slice 4: one reminder while a letter waits for approval
- Did: `followUpNoticeDecision()` now returns `kind: available | reminder`. If
  Letter 2 or 3 is still unapproved 5 calendar days after the first notice, the
  cron sends one reminder (in-app message + email, own dedupe marker). Approval,
  a landlord reply, a recovery, or the kill switch stop it. Reminder copy: nothing
  sent, approval stays with the tenant, "only reminder", disclaimer, no
  deadline/urgency words (tested). 14 new tests (313 total). One existing fixture
  got a realistic Letter 3 notice timestamp; its assertion is unchanged. No open
  PRs at start; prod returned 200.
- Learned: "deadline-risk" was ambiguous. A statutory-deadline nudge would rely on
  `statutory_deadline`, which ignores the 15-days-after-forwarding-address branch,
  so it could tell a tenant the wrong date. Left out until the forwarding-address
  date is captured. Not run against a database: no staging.
- Next: landlord-reply handling on the tenant page.

## 2026-10-31 — build — follow-up slice 3: daily cron emails the tenant when Letter 2/3 is ready
- Did: `/api/cron/follow-up-notices` plus a daily Vercel Cron entry (free tier).
  The planner (`src/lib/letters/follow-up-notice.ts`) reuses `followUpOffer()`
  and adds a once-per-letter dedupe through a tenant-visible system message
  (written before the email; removed if the email fails or is skipped, so the
  next run retries). New tenant email template with the disclaimer, Tribune
  voice, escaped first name only. 31 new tests (300 total). Fails closed without
  `CRON_SECRET` (added to SETUP Part A and `.env.example`); `DISPATCH_PAUSED`
  stops it. Removed the recipient address from `sendEmail`'s "skipped" log (PII).
  No open PRs at start; main CI green; prod returned 200.
- Learned: `action_type` is an enum without a fitting value, and cloud ticks
  can't apply migrations, so the dedupe marker lives in `case_messages`
  `dispatch_metadata` instead of `case_actions`. Notices are attributed
  (`created_by`) to an admin profile, as the inbound webhook already does.
  Not run against a database: no staging.
- Next: follow-up slice 4 (deadline-risk nudges to the tenant).

## 2026-10-31 — build — follow-up slice 2: tenant page offers Letters 2 and 3
- Did: The case page now asks the server about the next letter
  (`nextLetterToOffer()`: 1 in setup, 2 or 3 while awaiting the landlord), not
  always Letter 1, and approves that number. While the follow-up wait runs, the
  panel says "Letter N becomes available on …" with no checkbox or send button.
  `prepareLetterDispatch` sets `availableOn` only when time is the one thing
  missing; letter text and every block rule are unchanged. 17 new tests (279
  total). No open PRs at start; main CI green; prod returned 200.
- Learned: other follow-up blocks (landlord replied, missing dispatch record,
  kill switch, cooldown) keep the panel hidden; landlord-reply handling is its own
  backlog item. Not browser-verified: the case page needs a tenant login and
  there's no staging. `node_modules` was missing at tick start (`npm ci` fixed it).
- Next: follow-up slice 3 (daily cron emailing the tenant when Letter 2 or 3
  becomes available).

## 2026-10-31 — build — merged the CT law guide; follow-up schedule, slice 1
- Did: Merged #12 (CT deposit law guide), which had green CI and no reason to
  stay open. The follow-up cron was too big for one PR, so I split it into four
  slices in BACKLOG. Slice 1: `followUpOffer()` (`src/lib/letters/follow-up.ts`),
  and `prepareLetterDispatch` now allows Letters 2 and 3 once the schedule offers
  them. Letters 2 and 3 cite the earlier letters' send dates from the
  `letter_dispatched` audit rows. 38 new tests (262 total). The kill switch, cooldown,
  triage, and tenant approval apply unchanged. Main CI green; prod returned 200.
- Learned: business days skip weekends only; holidays aren't modeled, so a wait
  that spans one ends a day early. The waits are product cadence, not statutory
  periods. Letters 2 and 3 still say "You did not respond" when there's no
  landlord reply on file. The schedule only offers them in that case, and the
  tenant reads the letter before approving. Nothing calls Letters 2 or 3 yet,
  because the tenant page still asks only for Letter 1.
- Next: follow-up slice 2 (tenant UI for the next letter).

## 2026-10-31 — build — CT deposit law guide (⚖️)
- Did: `/guides/connecticut-security-deposit-law`. Every legal statement is either
  a verbatim § 47a-21(d) quote from `src/lib/statute.ts` or a plain restatement of
  one: the two deadline clocks (later controls), options (A) and (B), twice the
  deposit paid, and the interest-only exception (greater of $10 or twice the
  interest). 9 tests: quotes match LEGAL_REVIEW, no "30 days", damages base is the
  deposit not the withheld amount, no subsection other than (d), no case law or
  attorney's-fees/forfeiture language, sources linked, disclaimer, Tribune voice,
  no advice phrasing. Added to the sitemap and both public footers. Checked the
  production build in Chromium at 1280px and 390px: no errors, no horizontal scroll.
- Learned: LEGAL_REVIEW verifies only two passages of subsection (d), so the guide
  lists the interest rate, itemization detail, other subsections, and case law as
  "not covered" instead of summarizing them. I dropped a line about older 30-day
  versions of the statute because it comes from the review's note, not verified
  statute text. Local `next build` fails on Google Fonts unless
  `NODE_EXTRA_CA_CERTS=/root/.ccr/ca-bundle.crt` is set (sandbox proxy); CI is fine.
- Next: "Now" is empty. The next tick takes the top of "Next" (the follow-up cron).

## 2026-10-31 — build — SEO foundation (second item this tick)
- Did: sitemap and robots routes, `src/lib/seo.ts` (site URL, public routes,
  disallowed paths, JSON-LD builders with `</script>` escaping), root Open Graph
  and Twitter metadata, a canonical plus FAQPage JSON-LD on /moved-out, and
  Organization JSON-LD site-wide. 14 tests, including one that keeps
  `LegalService` and `Attorney` out of the structured data. Checked the built
  robots.txt, sitemap.xml, and /moved-out HTML.
- Learned: a canonical in the root layout would be inherited by every page and
  point them all at "/", so only /moved-out sets one. The landing page is a
  client component, so it can't export its own metadata. The landing FAQ was
  left out of the structured data: it says "we" and makes unverified claims
  ("most matters resolve in 4–8 weeks", "filing fees are typically under $75").
  That copy needs a voice and accuracy pass. Deleting merged branches on the
  remote was refused again.
- Next: ⚖️ CT deposit law guide. Landing copy voice/accuracy pass added to Next.

## 2026-10-31 — build — admin exception queue (read-only)
- Did: Added `buildExceptionQueue()` (`src/lib/exceptions.ts`, 25 tests) and an
  "Exception queue" panel at the top of `/admin` with four buckets: new intakes,
  landlord replies with no follow-up, stored statutory deadline within 3 days,
  overdue invoices. Two extra client reads under admin RLS (message types/times,
  unsettled invoices). Nothing writes or sends. No open PRs at start; main CI
  green; prod returned 200.
- Learned: "follow-up" is a later `tribune_letter` or `tribune_update`; tenant
  and system messages don't clear a landlord reply. Invoices aren't in the
  generated Supabase types (the client is untyped, so it compiles). The deadline
  bucket inherits the stored-deadline caveat (forwarding-address date not
  captured). Not browser-verified: `/admin` needs an admin login and there's no
  staging.
- Next: SEO foundation, then the CT deposit law guide.

## 2026-10-31 — build — summer-cohort page and outreach drafts
- Did: Added a public `/moved-out` page ("Moved out this summer and never got your
  deposit back?"). It quotes the two verified § 47a-21(d) passages word for word
  from a new `src/lib/statute.ts`, lists what to gather, explains approve-and-send
  and the 15% fee, and carries the disclaimer under the hero and in the footer.
  Every CTA goes to `/login?next=/dashboard/new-case`. 8 tests: the quotes match
  LEGAL_REVIEW_47a-21.md, no "30 days", the disclaimer, the CTA targets, no
  we/us/our, approval before sending. Wrote `ops/outreach/posts.md` with 3
  drafts and the venue rules to check first. No open PRs at start; main CI
  green; prod up.
- Learned: the page is public, so it was checked in a local browser (prod build,
  1280px and 390px, no horizontal scroll). The landing CSS reset strips list
  numbers, so ordered lists need `listStyle: "decimal"`. Nothing links to
  `/moved-out` from the landing page yet; the posts are its only traffic source,
  and SEO (sitemap, metadata) is BACKLOG Now #2. The venue rules in the drafts
  are things to check, not verified copies; the agent can't read logged-in pages.
- Next: the admin exception queue. Magnus: SETUP Part A, then post the drafts.

## 2026-10-31 — build — approve-and-send, tenant UI (slice 2 of 2)
- Did: The tenant case page now asks the server for Letter 1 while the case is in
  setup. If it's ready, it shows the exact server-generated letter, the required
  `APPROVAL_STATEMENT` checkbox, and **Approve & send** (`approveAndSendLetter`).
  If the landlord email or forwarding address is missing, the tenant adds it in
  place through a new `updateLetterContactDetail` action (session client, only
  before Letter 1, audit row without the value). A missing lease routes to the
  upload. Review-banner, headline, and `STATUS_DESCRIPTIONS` copy now say nothing
  is sent without the tenant's approval. Pure `approvalPanelState()` and
  `parseContactDetail()` with tests, plus a render test for the step (button stays
  disabled until the box is ticked). Letter text and citations are unchanged.
- Learned: not browser-verified: the page needs a real login and there's no
  staging, so a jsdom render test stands in. The tenant UPDATE policy on `cases`
  covers every column, so a tenant could edit status or amounts directly. The
  letter still only goes out on their own approval, but it's in BACKLOG "Next".
  The intro step and recovery step still say "us"/"we" (BACKLOG "Next").
  The end-to-end path is now live in code: a real Letter 1 can go out once
  SETUP Part A (email sending) is done.
- Next: the summer-cohort page and outreach drafts.

## 2026-10-31 — build — approve-and-send, server side (slice 1 of 2)
- Did: Split approve-and-send into server side + tenant UI and shipped the server
  side. `prepareLetterDispatch()` is pure: kill switch (`DISPATCH_PAUSED`), Letter 1
  only, next-in-sequence, status `intake_submitted`/`under_review`, landlord email,
  forwarding address, triage `accept`, no dispatch in 5 days, then the letter text
  regenerated from the case row. `approveAndSendLetter(caseId, letterNumber)` takes
  no letter text, checks ownership under the tenant session, then uses the service
  role only for the writes: a conditional update on `current_letter_number` as a
  lock against double sends, the letter message, the send, dispatch metadata, status
  `awaiting_landlord`, a `letter_dispatched` audit row with the tenant's approval
  and time, a tenant-visible timeline entry, a tenant confirmation, and an FYI to
  `ADMIN_EMAIL` with the case id only. A failed or skipped send rolls back the lock
  and the letter row. The admin page now builds LetterData through the same helper.
  No open PRs at start; main CI green; prod up.
- Learned: Letter 1 tells the landlord to send payment to the forwarding address, so
  the send now requires one (the admin flow would have rendered a blank). The
  `action_type` enum has no "approved" value, so approval lives in the
  `letter_dispatched` metadata (no migration, per spec). Letters 2/3 are blocked
  until the follow-up schedule exists. `sendEmail` reports success when Resend
  isn't configured; the new action treats that as not sent. Prod needs
  `SUPABASE_SERVICE_ROLE_KEY` in Vercel (SETUP Part A already asks for it).
- Next: slice 2, the tenant UI (BACKLOG Now #1).

## 2026-10-31 — build — timeline deadline label says 21 days
- Did: The tenant case timeline labeled the statutory deadline "(30 days)". It now
  renders `STATUTE_DAYS` (21, per § 47a-21). Added a render test that pins
  "(21 days)" and rejects "30 days". No open PRs at start; main CI green.
- Learned: the same timeline entry says "Landlord failed to return deposit" once
  the stored deadline passes, which states a fact Tribune doesn't know (the
  landlord may have paid, or the forwarding-address branch may give a later
  deadline). Worth softening in a later slice. The first local `next build` failed
  on a Google Fonts fetch; a rerun passed.
- Next: Tenant approve-and-send (Letter 1).

## 2026-10-30 — manual — full autonomy; build tick every 2 hours
- Did: Magnus granted full autonomy ("you merge or commit etc whenever you want...
  just dont spend my money or contact people without asking me"). Rewrote
  CHARTER (ask only for spend and contacting people), LOOP, BACKLOG, ESCALATIONS
  (closed E-003/E-004/E-005), the PLAN header, and CLAUDE.md. Merged #4. Moved the
  build routine from 3×/day to every 2 hours and rewrote both routine prompts to
  match.
- Learned: the 3pm build tick merged its own PR (#5) through the GitHub MCP; `gh`
  isn't authenticated in the cloud. Every 2 hours, not hourly, keeps runs inside the
  subscription without risking paid extra usage.
- Next: build ticks take the timeline "(30 days)" label fix, then approve-and-send.

## 2026-10-30 — build — triage function, display only (🟢 PR)
- Did: Added a pure `triageCase()` in `src/lib/triage.ts` returning
  `accept | decline | review` with per-check reasons (CT, residential, moved out,
  landlord email, amount withheld, stored deadline passed, lease on file), 31
  tests, and a Triage panel on the admin case page. Nothing acts on the verdict.
  Picked from open PR #3's backlog: approve-and-send (its #1) needs triage `accept`,
  so this is its first slice. PRs #3 and #4 were open and left alone.
- Learned: intake doesn't record residential vs. commercial, so that check is
  informational. No minimum withheld amount exists, so `> 0` passes. The triage
  doesn't compute deadlines; it compares the stored `statutory_deadline`, which
  ignores the forwarding-address branch. The tenant timeline labels the deadline
  "(30 days)" while the statute says 21; that's in BACKLOG as 🔴. `gh` isn't
  authenticated in the cloud env (the GitHub MCP works), and the classifier
  blocked deleting a stray `loop/test-push` branch I created to test push access.
- Next: once #3 merges, approve-and-send (🔴, waits on E-004) or the
  summer-cohort page (🟢).

## 2026-10-30 — manual — founder decisions recorded; letters fixed; loop live
- Did: recorded Magnus's decisions (no attorney, $0 budget, revenue first) across
  PLAN, CHARTER, SETUP, BACKLOG, and ESCALATIONS. Merged Phase 0 (#2). Fixed the
  three letter defects plus a prior-letter date bug (#4, 70/70 tests). Created the
  build routine (3×/day) and the review routine (Mondays) with connectors stripped.
- Learned: the permission classifier allowed merging #2 but refused #3 ("merge
  without review"), so self-merge isn't reliable. Added the "open PRs are claimed
  work" rule to LOOP.md and to the routine prompts so ticks don't duplicate work.
  Routines auto-attach Gmail, Calendar, and Docs even when created with an empty
  connector list. Cleared them afterwards.
- Next: Magnus merges #3 and #4, does SETUP Part A, and answers E-004. Build ticks
  start with the summer-cohort page; approve-and-send waits on E-004.

## 2026-10-28 — manual (Phase 0 kickoff) — plan approved, foundation laid
- Did: Magnus approved PLAN.md and the charter. Rewrote the stale letter and intake
  tests (21 failing → 64 passing) so they guard the legal invariants: 2× full
  deposit, exact deadline dates, no attorney framing, payment to the tenant.
  Added GitHub Actions CI (it builds with placeholder env, verified locally with
  no `.env.local`). Replaced the "within a few hours" SLA with a `REVIEW_SLA`
  constant ("within two business days") in 6 places, and fixed one "We're
  reviewing" voice slip. Wrote CHARTER, LOOP, BACKLOG, ESCALATIONS, SETUP, the
  legal packet, metrics SQL, and the read-only role SQL.
- Learned: prod (usetribune.org) serves the June 11 code. `reply.usetribune.org`
  MX already points at Resend inbound, so the TASKS.md note about root-domain
  replies was stale. Prod DB reads are blocked by the permission classifier
  without a standing rule, so real usage is still unknown. The SLA copy change
  wasn't browser-verified: the authenticated pages need a test login, and with no
  staging that would mean writing to the prod DB. Found three letter defects (E-003).
- Next: the build tick takes BACKLOG "Now" #1 (doc drift). Everything needing
  access waits on E-001.
