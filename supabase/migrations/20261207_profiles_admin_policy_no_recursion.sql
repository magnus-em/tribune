-- Profiles "Admins can read all profiles" without infinite recursion.
--
-- Found 2026-12-07 by scripts/check-schema-rebuild.sh. In schema.sql this
-- policy is a subquery on profiles inside a policy ON profiles, so Postgres
-- raises "infinite recursion detected in policy for relation profiles" on every
-- read of profiles by a signed-in user — and on every cases / case_messages /
-- case_actions / case_documents read, since their admin policies query
-- profiles too. A database rebuilt from the repo let nobody load anything.
--
-- The fix reads the admin flag through is_admin() (SECURITY DEFINER, see
-- 20260418_00_is_admin_function.sql), which doesn't re-enter RLS. Who can read
-- what is unchanged: a user reads their own profile; an admin reads all.
-- Policy-only change; no data is touched.
drop policy if exists "Admins can read all profiles" on profiles;
create policy "Admins can read all profiles"
  on profiles for select
  using (public.is_admin());
