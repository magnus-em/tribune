-- is_admin(): true when the signed-in user's profile has is_admin = true.
--
-- Written 2026-12-07 by the schema-rebuild check (scripts/check-schema-rebuild.sh).
-- 20260418_invoices.sql calls is_admin() in its policy, but no file in the repo
-- ever defined it, so a fresh database failed at that migration. The live
-- project must have it from SQL run outside the repo. This file is dated
-- 20260418_00 so it sorts before 20260418_invoices.sql.
--
-- Additive and safe on a database that already has it: it creates the function
-- only if public.is_admin() doesn't exist, and never replaces an existing one.
--
-- SECURITY DEFINER so it reads profiles as the owner, without re-entering the
-- profiles RLS policies (which is what lets profiles' own admin policy use it).
do $do$
begin
  if to_regprocedure('public.is_admin()') is null then
    execute $f$
      create function public.is_admin()
      returns boolean
      language sql
      stable
      security definer
      set search_path = public
      as $body$
        select exists (
          select 1 from public.profiles
          where id = auth.uid() and is_admin = true
        )
      $body$
    $f$;
  end if;
end
$do$;
