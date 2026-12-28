# Backlog

The build tick takes the top unblocked item in **Now**. Since 2026-10-30 everything
is 🟢 (do it, merge on green) unless marked 🔴 (spends money or contacts people).
See `ops/CHARTER.md`. ⚖️ marks legal content: the charter's legal rules apply, and
the item goes in the digest's "Legal changes" list. `blocked:` means don't start it;
the reason says what unblocks it. Keep items PR-sized. Split anything bigger before
starting.

**Priority: the first paid recovery.** Zero cash. No attorney. Anything that doesn't
move a real case toward a paid invoice waits.

## Now

**Until the first real case has run end to end, add no tenant-flow features.** The
flow from intake to letter to recovery is built. What's missing is tenants. Build
what brings them in or makes the site trustworthy to them. On 10-31 the Supabase project was
found paused, so nobody could sign in, and the loop hadn't noticed (see LOOP.md,
health check).

**Review 2026-12-28: the blocker still isn't code** (unchanged since 11-02). In order, what stands
between today and the first paid recovery:
- blocked: Magnus — restore the Supabase project (SETUP Part A, first item).
  `/api/health` 503 since 2026-10-31 (day 58 on 12-28). Supabase's restore window
  for a paused free project is about 90 days (~2027-01-29, ~32 days left).
- blocked: Magnus — rest of SETUP Part A (Google OAuth "In production", Resend
  SMTP in Supabase, Vercel env vars incl. `CRON_SECRET` and
  `SUPABASE_SERVICE_ROLE_KEY`). Without them sign-up emails, letters, and
  notifications don't send.
- 🔴 Magnus posts `ops/outreach/posts.md`, after the two items above (see digest).

Every tenant-facing screen states the deadline from the tenant's
forwarding-notice answer (#47–#55); the repo SQL rebuilds the database
(`scripts/check-schema-rebuild.sh`, re-run 12-28: PASS); tenants can change
only their own actions' columns on `cases` (#59); the types match the schema (#60);
tenants can create only the invoice their recovery report makes (#62); one
read-only check tells Magnus which repo migrations the restored database lacks
(`supabase/checks/after_restore.sql`).

1. Guide pages: **done for now.** Five guides, the calculator, and the `/guides`
   index cover the verified § 47a-21(d) text. An interest guide waits on a
   verified interest rate. City pages wait on something city-specific to say.
   Don't add more topic pages from the same text.

## Spec — tenant approve-and-send

- **Where:** the tenant case page. When Letter N is due, show the letter
  generated server-side from the template and the case data, a required checkbox
  ("I've read this letter, it's accurate, and I authorize Tribune to send it to
  my landlord in my name"), and an **Approve & send** button.
- **When due:** Letter 1 once intake is complete, the lease is uploaded, and
  `triageCase()` says `accept`. Letters 2 and 3 come later via the follow-up cron.
- **Server action `approveAndSendLetter(caseId, letterNumber)`:**
  1. Under the tenant's session: load the case (RLS proves ownership). Check the
     status allows it, `letterNumber === current_letter_number + 1`, a landlord
     email exists, `DISPATCH_PAUSED` isn't `true`, and there's been no dispatch on
     this case in the last 5 days.
  2. Regenerate the letter server-side. Never accept letter text from the client.
  3. Scoped privileged write (service-role client, used only in this function):
     insert the `tribune_letter` message, send it through the existing
     landlord-letter wrapper and reply-to, record the dispatch metadata, set status
     `awaiting_landlord`, increment `current_letter_number`, add a `case_actions`
     audit row noting tenant approval and time, and add a tenant-visible system
     message ("You approved Letter N; Tribune sent it").
  4. Send an FYI email to `ADMIN_EMAIL`.
- **No migration.** Approval is recorded in `case_actions` and `case_messages`.
- **Kill switch:** the `DISPATCH_PAUSED` env var stops every automated dispatch.
- **Tests:** eligibility rules, the server-side regeneration (client text
  ignored), the kill switch, the rate limit.

## Next

- Doc drift: ARCHITECTURE.md and SPEC.md vs. the code.
- Migrate `next lint` → ESLint CLI.
- ⚖️ Store the forwarding-address date in a column and correct the stored
  `statutory_deadline` (after Now #1, which fixes the letter without a migration).
  Needs an additive migration — blocked: cloud ticks can't apply migrations. Write
  it, and an interactive session applies it.
- Weekly metrics — blocked: read-only role (SETUP Part B).
- Staging + Playwright E2E — blocked: staging project (SETUP Part B).

## Later

- Referral program (roommates share a landlord)
- "Remind me" pre-move-out capture (needs a table; see the migration note above)
- 🔴 Stripe payment links (per-transaction fees) — after Venmo/Zelle proves to be
  a real problem
- 🔴 Certified mail for landlords without email (costs money per letter)
- Recovery verification; small-claims packet (⚖️); landlord memory; reply
  classification (🔴 if it needs a paid API)

## Done

- 2026-12-28 — `rebuild-ok` Post-restore schema check.
  `supabase/checks/after_restore.sql`: one read-only SELECT over the system
  catalogs (no writes, no table rows, no PII), 130 rows, each `ok`/`MISSING`
  with the repo file that adds it: every table and column in `supabase.ts` and
  the code's `.from()` chains, every enum value, the six functions
  (`is_admin` also checked SECURITY DEFINER), five triggers (incl. both
  guards), and the profiles admin policy going through `is_admin()`. Generated
  by `scripts/schema-rebuild/after-restore.mjs`; each row's file is learned by
  running the probe after every file of the rebuild.
  `scripts/check-schema-rebuild.sh` now proves it: current (fails if stale;
  `--write-after-restore` regenerates), all ok on the full rebuild in a
  read-only session, and on a second rebuild without the two guard migrations
  exactly their 4 rows MISSING, naming the right files (also checked by hand:
  leaving out `20261207` flags only the policy row). SETUP Part A first item
  now says: paste it, run it, apply every file it names, rerun until all ok.

- 2026-12-21 — `rebuild-ok` The fee invoice can't be forged or silently lost.
  New `20261221_invoices_tenant_insert_guard.sql` (repo only, not applied
  anywhere): a `BEFORE INSERT` trigger on `invoices` that, for a non-admin
  `auth.uid()`, accepts only `reportRecovery()`'s insert: own `resolved` case,
  recovered amount 1¢..withheld, `amount_cents` = round(recovered ×
  `contingency_pct` / 100), `pending`, no payment fields/notes, due today + 7
  (±1 day), no other invoice (per-case advisory lock). Raises 42501 otherwise.
  Admins and service role unaffected. `scripts/check-schema-rebuild.sh` proves
  it (fails without the migration). `reportRecovery()` now records
  `invoice_created` on its `resolution_reported` row, skips the invoice email
  when the insert fails, and tells the tenant "Tribune will send your fee
  invoice separately"; the admin exception queue gained "Resolved with no
  invoice" (now loads settled invoices too). Fee/due-date math moved to
  `src/lib/invoices.ts`, with a test that the migration's numbers match.
  SETUP.md: Plan B order + "Apply after restore". Not ⚖️: rate and math unchanged.

- 2026-12-21 — Review: queued the invoice-insert guard as `rebuild-ok` Now #1.

- 2026-12-15 — `rebuild-ok` `src/lib/types/supabase.ts` matches the schema:
  added `invoices`, `case_documents` (incl. `description`), the six resolution
  columns on `cases`, `case_status` values `awaiting_tenant` / `in_collections`
  / `dead`, the `document_kind` enum (7 values), and the `is_admin()` /
  `next_invoice_number()` functions, by hand from the migrations.
  `scripts/check-schema-rebuild.sh` now reports only `pending_cases` as extra.
  `STATUS_LABELS` / `STATUS_DESCRIPTIONS` gained entries for the three statuses
  (required by `Record<CaseStatus, …>`; no code sets them).

- 2026-12-14 — `rebuild-ok` Tenants can no longer change any column of their
  own case. New `20261214_cases_tenant_update_guard.sql` (repo only, not
  applied anywhere): a `BEFORE UPDATE` trigger that, when `auth.uid()` is the
  case's tenant and not an admin, allows only what the tenant's own actions
  write: `landlord_email`/`forwarding_address` while letter 0 and
  `intake_submitted`/`under_review` (`updateLetterContactDetail`), and
  `status = 'resolved'` with `deposit_returned_cents` in 0..deposit
  (`reportRecovery`). Everything else raises 42501. Service role and admins
  unaffected. `scripts/check-schema-rebuild.sh` proves it (fails without the
  migration). SETUP.md: Plan B order + "Apply after restore".

- 2026-12-07 — `rebuild-ok` The repo SQL rebuilds the database.
  `scripts/check-schema-rebuild.sh` starts a throwaway local Postgres 16, loads
  Supabase stand-ins, applies `supabase/schema.sql` + every migration in
  filename order, runs RLS smoke queries as a tenant and an admin, and diffs the
  result against `src/lib/types/supabase.ts` and the tables/columns the code
  names in `.from()` chains. It found two gaps, both fixed in new migrations
  (repo only, not applied anywhere): `is_admin()` was never defined, so
  `20260418_invoices.sql` failed (`20260418_00_is_admin_function.sql`, create-if-
  missing); and the profiles admin read policy recursed into itself, so every
  signed-in read failed (`20261207_profiles_admin_policy_no_recursion.sql`).
  SETUP.md "Plan B: fresh Supabase project" lists the exact order and settings.

- 2026-11-30 — ⚖️ `test-ok` Dashboard multi-case list and sidebar case card use
  `tenantDeadlineDisplay()` (the tenant's forwarding-notice answer), not the
  stored move-out + 21. New pure helpers in `src/lib/letters/deadline.ts`:
  `sidebarDeadlineBadge()` (exact: "Nd until deadline" / "Deadline today" /
  "Deadline passed"; no notice date: "Nd until earliest possible deadline", and
  once that date is behind, "Earliest possible deadline: <date>", never
  "passed"), `caseListDeadlineCell()` (label "Deadline" or "Earliest possible
  deadline"; red overdue styling only for an exact, passed deadline on an open
  case), and `forwardingNoticeAnswersByCase()`. Dates compared as yyyy-MM-dd.
  Admin views keep the stored date.

- 2026-11-23 → 11-29 — Now #1a–e and Now #2 (#47–#52), see entries below.

- 2026-11-29 — ⚖️ Letter 3 (taken as `test-ok`: an existing letter string,
  proven by unit tests): removed the "NO FURTHER CORRESPONDENCE" section ("I
  will not write again. The next document you receive from this matter will be a
  summons."). The tenant signs the letter and Tribune doesn't file, so it was a
  promise the letter can't back. The letter keeps its own "I intend to file in
  Connecticut Small Claims Court". New test bans "summons", "will not write
  again", "no further correspondence", and "next document you receive" in
  Letter 3.
- 2026-11-28 — ⚖️ Now #2 (`test-ok`): the case page's letter bullets
  ("Tribune's play") are replaced by "What this letter says", from new
  `src/lib/letters/tenant-summary.ts`. Each bullet carries the exact template
  phrases it relies on; tests check every phrase appears in every variant of that
  letter and every number in a bullet comes from those phrases. Gone: the
  "14-day" and "7-day" windows (letters say 10 and 7 business days), "silence
  converts into the next round automatically", "the deadline they already
  missed", "fee shifting", "the public record", and "the court summons". Adds:
  Tribune sends a letter only after the tenant approves it in the app.
- 2026-11-27 — ⚖️ Now #1e (`test-ok`): the intake review step
  (`src/app/dashboard/new-case/_steps.tsx`) no longer calls move-out + 21
  "Your landlord's legal deadline", no longer says it "appears to have passed",
  drops the "Tribune aims to send the first demand letter by <date>" promise and
  the double-damages sentence. New pure `intakeDeadlineNotice()` in
  `src/lib/letters/deadline.ts` labels it "Earliest possible deadline" with
  `DEADLINE_RULE_SUMMARY`; when that date is before today it says the actual
  deadline may be later. 6 new tests.

- 2026-11-26 — ⚖️ Now #1d (`test-ok`): the tenant no longer sees move-out + 21
  as "the deadline" unless the forwarding-notice answer makes it so. New pure
  `tenantDeadlineDisplay()` (built on `caseLetterDeadline()`, so it matches
  the letters), `letterSentDeadlineTitle()`, and `DEADLINE_RULE_SUMMARY` in
  `src/lib/letters/deadline.ts`. Used by the case page's Claim Summary and
  letter-sent banner, `CaseTimeline`, and the case-submitted email (now
  "Earliest your landlord's deadline could be", with the (d) rule; dropped
  "aims to send a demand letter before this date").

- 2026-11-25 — ⚖️ Now #1c (`test-ok`): the tenant answers the forwarding-notice
  question on the case page. `approvalPanelState` maps the `forwarding_notice`
  block to a `needs` state; `LetterApprovalStep` shows three choices (a date,
  "I didn't give it in writing", "I don't know") and a date field. Server action
  `recordForwardingNotice` validates with `parseForwardingNoticeInput` (real
  date, not in the future) and writes the system message with
  `forwardingNoticeAttestationMetadata()` under the tenant session. Refuses
  if an answer is already on record. No new deadline math.
- 2026-11-24 — ⚖️ Now #1b (`test-ok`): the tenant's forwarding-notice answer
  (`date` / `not_given` / `unknown`) is stored as a system message
  (`dispatch_metadata.attestation = "forwarding_notice"`) and read by
  `forwardingNoticeAnswer()`. `caseLetterDeadline()` = `letterDeadline()`,
  never earlier than the stored column. Letters 1–3 state that date; with no
  notice date they recite the 21-day date as the earliest possible deadline and
  both branches with "whichever is later", and don't call it passed. Triage's
  `deadline_passed` uses it (`unknown` → review with no answer).
  `prepareLetterDispatch` blocks every letter with `forwarding_notice` until
  answered. 30 new tests. The tenant can't answer yet: slice c.
- 2026-11-23 — ⚖️ Now #1a (`test-ok`): pure `letterDeadline(caseRow,
  forwardingNoticeDate | null)` in `src/lib/letters/deadline.ts` maps a case onto
  `computeDepositDeadline()` (later of move-out + 21 and notice + 15; null date →
  move-out + 21 flagged `forwarding_unknown`). `letterDeadlinePassed()` returns
  true/false, or null when only the earliest possible date has passed, so a letter
  can't call an unknown deadline passed. 9 tests (the BACKLOG 6/1 → 6/30 example,
  early notice, crossover, unknown, invalid dates). Nothing calls it yet; Letter 1
  and triage switch in slice b.
- 2026-11-23 — Review: the guide-pages item is closed (five guides, the calculator,
  and the index cover the verified (d) text). Letter 1's deadline defect and the
  case-page tactics bullets are queued as `test-ok` Now #1–2; Letter 3's
  "summons" line is in Next. LOOP.md now allows `test-ok` items while the backend
  is down.
- 2026-11-21 — `/guides` index (`static-ok`): one page listing all five guides and
  the deadline calculator, each with a one-line note on which part of § 47a-21(d)
  it reads (no legal claims of its own; list lives in `src/lib/guides.ts`). In
  the sitemap; "All guides" linked from the landing, every guide, and the
  calculator footers. 5 tests, incl. every guide route under `src/app/guides` is
  listed and every link is a real sitemap page. Taken instead of a sixth topic
  page: the verified (d) text is now covered by deadline, forwarding address,
  itemization, and damages pages; interest needs the rate verified, and no
  city-specific text is verified. Review tick: decide whether Now #1 is done.
- 2026-11-20 — ⚖️ Guide `/guides/security-deposit-double-damages-connecticut`
  (`static-ok`): for the "security deposit double damages CT" search. Quotes the
  verified § 47a-21(d) liability sentence; five phrase cards, each a verbatim
  fragment (tested). Illustrative arithmetic, labeled as made up: $1,400 deposit →
  $2,800; interest-only violation with $3 / $8 interest → $10 / $16 ("whichever is
  greater", both branches tested). Says the figure is measured against the deposit
  paid, not the amount kept, and that the verified text is silent on subtracting
  amounts returned (the case-law question LEGAL_REVIEW flags). Not covered:
  liability in a given case, amounts returned/good faith, how a court computes an
  award, court procedure and filing limits, interest rate, day counting, other
  subsections, case law. In the sitemap; linked from the landing, all four guides,
  and the calculator. 17 tests.
- 2026-11-19 — ⚖️ Guide `/guides/security-deposit-forwarding-address-connecticut`
  (`static-ok`): for the "security deposit forwarding address CT" search. Quotes the
  verified § 47a-21(d) deadline and damages text; cards restate the four phrases
  that involve the forwarding address (both clocks, "whichever is later", "at such
  forwarding address"). Two worked examples (tenancy ends 5/31/2026; notice 5/25 →
  6/21, notice 6/15 → 6/30) computed by `computeDepositDeadline()` and tested, plus
  the crossover date (6/6). Says an earlier notice never moves the deadline earlier
  than 21 days. Not covered: what counts as written notification, delivery method,
  proof of receipt, no/changed forwarding address, compliance, day counting,
  interest rate, other subsections, case law. In the sitemap; linked from the
  landing, all three guides, and the calculator. 15 tests.
- 2026-11-18 — ⚖️ Guide `/guides/itemized-statement-of-damages-connecticut`
  (`static-ok`): for the "itemized list of damages CT" search. Quotes the verified
  § 47a-21(d) itemization fragment, deadline, and damages text; cards restate each
  statute phrase the statement turns on ("a written statement", "itemizing the
  nature and amount of such damages", "together with", "at such forwarding
  address", the deadline). Says the verified text doesn't say how detailed a
  statement must be or which charges count. Not covered: compliance, detail, wear
  and tear/cleaning/painting, receipts/estimates/photos, interest rate, day
  counting, other subsections, case law. In the sitemap; linked from the landing
  and both guide footers. 13 tests (incl. every card phrase is a substring of the
  verified text; no charge or attachment claims outside the not-covered list).
- 2026-11-17 — ⚖️ Guide `/guides/landlord-kept-security-deposit-connecticut`
  (`static-ok`): for the "landlord kept my security deposit CT" search. Quotes the
  verified § 47a-21(d) deadline and damages text, then sets four situations (nothing
  arrived; part with no statement; part with a list of deductions; full deposit
  without interest) against the statute's words without saying whether any landlord
  complied. Lists what it doesn't cover (compliance, interest rate, itemization
  detail, day counting, other subsections, case law). In the sitemap; linked from the
  main guide and landing footers. 13 tests.
- 2026-11-16 — ⚖️ Landing "What they can't charge" section (`static-ok`): removed
  the unverified claims that wear and tear is "never deductible", the "Not
  deductible" stamps, "Most deduction lists don't hold up", and "Potentially void
  under § 47a-21". The section is now "What they have to itemize": it restates the
  verified § 47a-21(d) itemization requirement, says the statute text doesn't list
  which charges count as damages, and each example line shows what an itemized
  statement would state. The rule box quotes the (d) text verbatim
  (`STATUTE_ITEMIZATION_QUOTE` in `src/lib/statute.ts`, tested as a substring of
  the verified deadline quote). Nav and hero links renamed. Two new landing tests.
- 2026-11-16 — Invoice late-payment notice checked (review): the 1.5%/month interest
  and credit-reporting terms in `src/lib/email/templates/invoice.ts` match the
  service agreement shown at intake (`src/app/dashboard/new-case/_steps.tsx`,
  `KEY_CLAUSE_TEXT` and the agreement body). No change. Whether those terms are
  enforceable against a consumer in CT hasn't been reviewed (no attorney, by
  founder decision); flagged in the 11-16 digest.
- 2026-11-10 — ⚖️ Deposit deadline calculator at `/tools/deposit-deadline`
  (`static-ok`): tenancy end date in, § 47a-21(d) deadline out. Pure
  `computeDepositDeadline()` in `src/lib/deadline-calculator.ts`: tenancy end +
  21, optional landlord-received forwarding-address date + 15, the later wins.
  With no forwarding date the page labels the 21-day date the *earliest possible*
  deadline and gives the date after which a forwarding notice would move it later.
  Calendar days only; the page says it doesn't adjust for weekends/holidays, say
  how a court counts days, decide compliance, or compute interest. Quotes the
  verified deadline text; runs in the browser, stores nothing. In the sitemap;
  linked from the guide, landing, and /moved-out. 18 tests (lib + page).
- 2026-11-09 — ⚖️ Landing-page voice and accuracy (`static-ok`): Tribune is the
  actor throughout `/`, `/login`, `LandlordIntroStep`, `RecoveryStep`, and the
  lease-missing notice. Dropped the "4–8 weeks", "under $75", "$250–400/hr",
  "3–6 hrs", "thousands of notices", and "specialists" claims; the attorney figure
  in the calculator is labeled as an example. Law cards restate only § 47a-21(d)
  (both deadline branches, itemization, accrued interest, twice the deposit
  paid, forwarding address); dropped the unverified escrow/annual-statement and
  burden-of-proof cards and the "§ 1–5" labels. New landing test guards voice,
  figures, and the legal statements.
- 2026-11-01 — Email-template tests: one table-driven suite over all six
  templates (case update, declined, submitted, invoice, follow-up
  available/reminder, landlord letter) checks the not-a-law-firm disclaimer,
  Tribune voice (no we/us/our/I/the team/the admin/Magnus), HTML escaping, and
  no stray contact details. Found and fixed: templates interpolated names,
  addresses, and messages unescaped (a tenant's name could inject markup into
  the landlord email); now a shared `escapeHtml` in `src/lib/email/escape.ts`
  and case ids are URL-encoded. Voice fixes: invoice "so we can match it" and
  the admin dispatch notice "We'll notify you". Letter text is unchanged
  (escaped plain text renders the same).
- 2026-11-01 — Build fix: Google Fonts self-hosted. `next build` on main failed
  (#19's push) because `next/font/google` got a bad response from Google at build
  time; the code was fine. The five Google families (latin subset, SIL OFL) now
  live in `src/app/fonts/` and load via `next/font/local`. The build no longer
  needs the network (verified with the proxy blocked).
- 2026-10-31 — Residential confirm for older cases: when triage blocks only on
  a missing residential answer (lease on file), the approval panel asks the
  tenant to tick "I rented this property as my home…" and confirm.
  `confirmResidentialTenancy()` runs under the tenant session, refuses when an
  answer is already on record (so a "no" can't be overwritten), and writes the
  same intake marker. New `needs: "residential"` state; the lease is asked for
  first.
- 2026-10-31 — Residential-vs-commercial question at intake ("Did you rent this
  property as your home?"). "No" stops the intake with a residential-only
  message; the server schema requires "yes". `createCase` records the answer as
  a tenant-visible system message (`dispatch_metadata.attestation =
  "residential_tenancy"`; a `case_actions` row would need a new enum value,
  which means a migration). `triageCase` now reads it: yes → pass, no →
  decline, no answer → review. The check is no longer informational, so
  approve-and-send needs the answer before a letter can go out.
- 2026-10-31 — ⚖️ Landlord-reply handling on the tenant page: when the case is
  `landlord_responded`, a "Your landlord replied" panel shows the latest reply
  and the options (report a recovery; review the next letter; or, with no letter
  left, Tribune reviews within the SLA). Copy says the choice is the tenant's and
  is information, not advice. New pure `replyFollowUpOffer()`: after a reply
  since the last letter, Letter 2 or 3 can be offered without the business-day
  wait; the 5-day cooldown, kill switch, triage, recovery stop, and tenant
  approval all still apply, and the letter uses the existing "your response did
  not resolve the matter" wording. The cron path (`followUpOffer`,
  `awaiting_landlord` only) is unchanged. The cooldown block now says when the
  letter becomes available. Letter templates unchanged.
- 2026-10-31 — Follow-up, slice 4 of 4 — one reminder nudge: the daily cron
  emails the tenant once more if Letter 2 or 3 is still waiting for approval 5
  calendar days after the "ready" notice (`follow_up_reminder` marker, never more
  than one per letter; none after approval or once the case leaves
  `awaiting_landlord`). Copy makes no deadline or urgency claims. Statutory-
  deadline nudges are deliberately out: the stored deadline ignores the
  forwarding-address branch, so they wait on that ⚖️ item.
- 2026-10-31 — Follow-up, slice 3 of 4 — daily cron `/api/cron/follow-up-notices`
  (Vercel Cron, `vercel.json`, 14:00 UTC). Pure `planFollowUpNotices()` /
  `followUpNoticeDecision()` in `src/lib/letters/follow-up-notice.ts`: notifies the
  tenant once per letter when `followUpOffer()` says Letter 2 or 3 is due. Writes a
  tenant-visible system message (the dedupe marker, `dispatch_metadata.notice`)
  and emails the tenant. Never contacts a landlord, sends no letter. Stopped by
  `DISPATCH_PAUSED`; refuses every request until `CRON_SECRET` is set (SETUP Part A).
  Also: `sendEmail` no longer logs the recipient when Resend is unconfigured.
- 2026-10-31 — Follow-up, slice 2 of 4 — tenant UI: `nextLetterToOffer()` picks
  the letter the case page asks about (1 in setup, 2 or 3 while
  `awaiting_landlord`). The approval panel shows Letter N for approval, or
  "Letter N becomes available on …" while the schedule's wait runs (new
  `availableOn` on the blocked plan, `waiting` panel state). Approve & send
  posts the right letter number. Server rules unchanged.
- 2026-10-31 — ⚖️ Follow-up schedule, slice 1 of 4: pure `followUpOffer()` in
  `src/lib/letters/follow-up.ts` (Letter 2 at 10 business days after Letter 1,
  Letter 3 at 7 after Letter 2; only while `awaiting_landlord`, no landlord reply
  since the last letter, no recovery reported). `prepareLetterDispatch` now
  accepts Letters 2 and 3 when the schedule offers them and fills in the earlier
  letters' send dates. Letter templates unchanged. No UI yet.
- 2026-10-31 — ⚖️ CT deposit law guide at `/guides/connecticut-security-deposit-law`:
  quotes § 47a-21(d) verbatim (deadline and damages, from `src/lib/statute.ts`),
  plain restatements of both deadline branches, delivery options (A)/(B), the
  damages rule and its interest-only exception, a "not covered here" list
  (interest rate, itemization detail, other subsections, case law), sources, and
  the disclaimer. In the sitemap; linked from the landing and /moved-out footers.
- 2026-10-31 — SEO foundation: `sitemap.ts` (/, /moved-out), `robots.ts`
  (disallows admin, dashboard, api, auth, login, demo), `metadataBase`, Open
  Graph and Twitter metadata, a canonical on /moved-out, `FAQPage` JSON-LD from
  the /moved-out FAQ, and site-wide `Organization`/`ProfessionalService` JSON-LD.
  Deliberately not `LegalService`: schema.org defines it as advice and
  representation. Root description no longer says "unless we recover".

- 2026-10-31 — Admin exception queue on `/admin`: pure `buildExceptionQueue()`
  in `src/lib/exceptions.ts` (25 tests) sorts cases into new intakes, landlord
  replies with no later Tribune letter/update, stored statutory deadline within
  3 days, and overdue invoices (past due, `overdue`, or `collections`). Read-only.

- 2026-10-31 — ⚖️ Summer-cohort page `/moved-out`: quotes § 47a-21(d) verbatim
  from `src/lib/statute.ts` (a test checks the quotes against
  LEGAL_REVIEW_47a-21.md), what to gather, how Tribune works, FAQ, the
  disclaimer at the top and bottom, CTAs to intake. Plus `ops/outreach/posts.md`:
  3 drafts (Yale lists, r/newhaven, Facebook groups) with venue rules to check.
  Magnus posts them; the agent doesn't.

- 2026-10-31 — ⚖️ Approve-and-send slice 2 (tenant UI): the tenant case page shows
  the server-generated Letter 1, the `APPROVAL_STATEMENT` checkbox, and
  **Approve & send**; when the landlord email or forwarding address is missing the
  tenant adds it in place (`updateLetterContactDetail`); a missing lease points to
  the upload. Review-banner and `STATUS_DESCRIPTIONS` copy now say nothing is sent
  without the tenant's approval. Not browser-verified (no staging).

- 2026-10-31 — ⚖️ Approve-and-send slice 1 (server side): `prepareLetterDispatch()`
  in `src/lib/letters/approve-and-send.ts` (eligibility, kill switch, 5-day rate
  limit, server-side regeneration; 40 tests), plus `getLetterForApproval` and
  `approveAndSendLetter` server actions. No UI yet, so nothing calls them.

- 2026-10-31 — Timeline deadline label: "(30 days)" → "(21 days)" from `STATUTE_DAYS`,
  with a test.
- 2026-10-30 — Full autonomy granted; build tick every 2 hours.
- 2026-10-30 — Letter defects fixed: follow-ups no longer state false facts (#4).
- 2026-10-30 — Triage function: `triageCase()` in `src/lib/triage.ts` with 31 tests,
  verdict shown on the admin case page (display only) (#5).
- 2026-10-30 — Re-planned around founder decisions (no attorney, $0, revenue first).
- 2026-10-28 — Plan + charter approved; stale tests rewritten around legal
  invariants; CI added; SLA copy made deliverable; ops/ files; setup checklist.
