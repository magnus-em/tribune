-- Stop a tenant from forging their own fee invoice (written 2026-12-21).
--
-- "Tenants can create invoices for their own cases" (20260418_invoices.sql) only
-- checks that the case is the tenant's. So a signed-in tenant could insert, with
-- the anon key from the browser, an invoice with any amount_cents, already
-- 'paid' or 'waived', with paid_at/payment fields filled in, any due date, or
-- several invoices for one case (reportRecovery()'s one-per-case check is
-- app-side and racy).
--
-- The only tenant-session insert is reportRecovery()
-- (src/app/dashboard/case/[id]/actions.ts), which runs right after it sets the
-- case to 'resolved' with deposit_returned_cents = (deposit − withheld) +
-- recovered, and inserts exactly:
--   case_id, invoice_number (next_invoice_number()), status = 'pending',
--   due_date = today + PAYMENT_DUE_DAYS (7, src/lib/constants.ts),
--   amount_cents = Math.round(recovered × contingency_pct / 100)
-- (recoveryFeeCents() in src/lib/invoices.ts).
--
-- Who the guard applies to: a request with an auth.uid() that is not an admin.
-- Service-role requests and the SQL editor have no auth.uid(), and admins pass
-- is_admin(), so neither is affected (the admin resolution path inserts as an
-- admin).
--
-- For a tenant, the insert must match that action, or it raises
-- insufficient_privilege (42501):
--   * the case is the tenant's own and is 'resolved';
--   * the recovered amount (deposit_returned − (deposit − withheld)) is between
--     1 cent and the amount withheld, as reportRecovery() validates;
--   * amount_cents = round(recovered × contingency_pct / 100), half-up, the
--     same as Math.round for these positive values. The rate is the one stored
--     on the case; this changes no rate and no existing row;
--   * status 'pending'; paid_at, payment_method, payment_reference, notes and
--     stripe_payment_intent_id all null;
--   * due_date within one day of current_date + 7 (the app formats the date on
--     the server, the database uses its own clock; one day covers the
--     midnight/time-zone boundary);
--   * no other invoice exists for the case. A per-case advisory lock serialises
--     concurrent inserts, so a double-click can't create two.
--   * created_at is set to now() (not taken from the request).
--
-- Additive: one function and one trigger; no data changes. Re-runnable.
-- Proven by scripts/check-schema-rebuild.sh. Apply after restore.

create or replace function public.invoices_tenant_insert_guard()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  c public.cases%rowtype;
  recovered integer;
  expected_fee integer;
  due_days constant integer := 7; -- PAYMENT_DUE_DAYS in src/lib/constants.ts
begin
  -- Not a tenant session (service role, SQL editor, admin): RLS only.
  if auth.uid() is null or public.is_admin() then
    return new;
  end if;

  -- Serialise inserts per case so the "no other invoice" check holds under
  -- concurrent requests.
  perform pg_advisory_xact_lock(hashtextextended('invoices:' || new.case_id::text, 0));

  select * into c from public.cases where id = new.case_id;
  if not found or c.tenant_id is distinct from auth.uid() then
    raise exception 'tenants can only create an invoice for their own case'
      using errcode = '42501';
  end if;

  if c.status::text <> 'resolved' then
    raise exception 'an invoice can only be created once the case is resolved'
      using errcode = '42501';
  end if;

  if exists (select 1 from public.invoices where case_id = new.case_id) then
    raise exception 'this case already has an invoice'
      using errcode = '42501';
  end if;

  recovered := c.deposit_returned_cents - (c.deposit_amount_cents - c.amount_withheld_cents);
  if recovered is null or recovered <= 0 or recovered > c.amount_withheld_cents then
    raise exception 'the case has no valid recovered amount to invoice'
      using errcode = '42501';
  end if;

  expected_fee := round(recovered::numeric * coalesce(c.contingency_pct, 15) / 100)::integer;
  if new.amount_cents is distinct from expected_fee then
    raise exception 'the invoice amount must be the case''s contingency fee on the recovered amount'
      using errcode = '42501';
  end if;

  if new.status is distinct from 'pending'
     or new.paid_at is not null
     or new.payment_method is not null
     or new.payment_reference is not null
     or new.notes is not null
     or new.stripe_payment_intent_id is not null then
    raise exception 'a new invoice must be pending with no payment details'
      using errcode = '42501';
  end if;

  if new.due_date is null
     or new.due_date < current_date + (due_days - 1)
     or new.due_date > current_date + (due_days + 1) then
    raise exception 'the invoice due date must be % days from today', due_days
      using errcode = '42501';
  end if;

  new.created_at := now();
  return new;
end;
$$;

drop trigger if exists invoices_tenant_insert_guard on public.invoices;
create trigger invoices_tenant_insert_guard
  before insert on public.invoices
  for each row execute function public.invoices_tenant_insert_guard();
