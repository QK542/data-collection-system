-- Migration: my_permissions
-- Returns the permission codes of the CURRENT user, using the same rules as
-- has_permission(): deactivated users receive nothing.
--
-- SECURITY INVOKER (the default) on purpose: it runs with the caller's own rights,
-- so row level security still applies and it cannot reveal anyone else's data.

create or replace function public.my_permissions()
returns setof text
language sql
stable
set search_path = ''
as $$
  select distinct perm.code
  from public.profiles p
  join public.user_roles ur on ur.user_id = p.id
  join public.role_permissions rp on rp.role_id = ur.role_id
  join public.permissions perm on perm.id = rp.permission_id
  where p.id = (select auth.uid())
    and p.is_active
  order by perm.code;
$$;

revoke all on function public.my_permissions() from public, anon;
grant execute on function public.my_permissions() to authenticated;