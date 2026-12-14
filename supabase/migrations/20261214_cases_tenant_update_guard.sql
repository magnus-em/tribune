-- Narrow what a tenant can change on their own case (written 2026-12-14).
--
-- "Tenants can update own cases" (20260611_tenant_recovery_and_message_guard.sql)
-- lets a signed-in tenant update ANY column of their own case straight from the
-- browser with the anon key: status, current_letter_number, amounts, fee fields,
-- the statutory deadline. RLS policies can't restrict columns, so this adds a
-- BEFORE UPDATE trigger that rejects everything the tenant's own server actions
-- don't write.
--
-- Inventory of `.update()` on `cases` under the tenant's session (2026-12-14):
--   src/app/dashboard/case/[id]/actions.ts
--     reportRecovery()            deposit_returned_cents + status = 'resolved'
--     updateLetterContactDetail() landlord_email | forwarding_address, only while
--                                 current_letter_number = 0 and status is
--                                 intake_submitted / under_review
--   src/app/dashboard/new-case/actions.ts   inserts cases; updates profiles only.
-- approveAndSendLetter() writes cases through the service-role client, as do the
-- inbound webhook and the follow-up cron. Admin pages write as an admin.
--
-- Who the guard applies to: auth.uid() is the case's tenant and is_admin() is
-- false. Service-role requests and the SQL editor have no auth.uid(), and admins
-- pass is_admin(), so neither is affected.
--
-- Allowed for the tenant, mirroring those two actions:
--   * landlord_email, forwarding_address — only while no letter has gone out
--     (current_letter_number = 0) and status is intake_submitted/under_review.
--   * status — only to 'resolved'.
--   * deposit_returned_cents — only in the same update that sets 'resolved', and
--     only between 0 and deposit_amount_cents.
--   * updated_at (set by update_cases_updated_at anyway).
-- Any other column change raises insufficient_privilege (42501).
--
-- Additive: one function and one trigger; no data changes. Re-runnable.
-- Proven by scripts/check-schema-rebuild.sh (RLS smoke). Apply after restore.

create or replace function public.cases_tenant_update_guard()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  allowed constant text[] := array[
    'landlord_email', 'forwarding_address', 'deposit_returned_cents',
    'status', 'updated_at'
  ];
begin
  -- Not a tenant session on their own case (service role, SQL editor, admin):
  -- no restriction beyond RLS.
  if auth.uid() is null
     or auth.uid() is distinct from old.tenant_id
     or public.is_admin() then
    return new;
  end if;

  if (to_jsonb(new) - allowed) is distinct from (to_jsonb(old) - allowed) then
    raise exception 'tenants can only change their contact details or report a recovery on a case'
      using errcode = '42501';
  end if;

  if new.status is distinct from old.status and new.status::text <> 'resolved' then
    raise exception 'tenants can only change a case''s status to resolved'
      using errcode = '42501';
  end if;

  if new.deposit_returned_cents is distinct from old.deposit_returned_cents then
    if new.status::text <> 'resolved' or old.status::text = 'resolved' then
      raise exception 'the returned amount can only be set when reporting a recovery'
        using errcode = '42501';
    end if;
    if new.deposit_returned_cents is null
       or new.deposit_returned_cents < 0
       or new.deposit_returned_cents > new.deposit_amount_cents then
      raise exception 'the returned amount must be between 0 and the deposit'
        using errcode = '42501';
    end if;
  end if;

  if (new.landlord_email is distinct from old.landlord_email
      or new.forwarding_address is distinct from old.forwarding_address)
     and not (old.current_letter_number = 0
              and old.status::text in ('intake_submitted', 'under_review')) then
    raise exception 'contact details can only change before the first letter'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

drop trigger if exists cases_tenant_update_guard on public.cases;
create trigger cases_tenant_update_guard
  before update on public.cases
  for each row execute function public.cases_tenant_update_guard();
