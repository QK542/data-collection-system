-- Migration: identity_access_control
-- 1) has_permission(): the single place that answers "may the current user do X?"
-- 2) Table privileges (GRANT) for signed-in users. The anon role receives nothing.
-- 3) Row Level Security policies for the identity tables.

-- 1) Permission check -------------------------------------------------------
-- SECURITY DEFINER avoids infinite recursion: the function reads profiles and
-- user_roles, whose own policies call this function.
-- Deactivated users (is_active = false) have no permissions.
create or replace function public.has_permission(permission_code text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    join public.user_roles ur on ur.user_id = p.id
    join public.role_permissions rp on rp.role_id = ur.role_id
    join public.permissions perm on perm.id = rp.permission_id
    where p.id = (select auth.uid())
      and p.is_active
      and perm.code = permission_code
  );
$$;

revoke all on function public.has_permission(text) from public, anon;
grant execute on function public.has_permission(text) to authenticated;

-- 2) Table privileges -------------------------------------------------------
-- Reference data: read only.
grant select on public.roles, public.permissions, public.role_permissions
  to authenticated;

-- profiles: read, and update ONLY these two columns.
grant select on public.profiles to authenticated;
grant update (full_name, phone) on public.profiles to authenticated;

-- user_roles: read, assign, revoke (no update).
grant select, insert, delete on public.user_roles to authenticated;

-- 3) Policies: reference data ----------------------------------------------
-- Public information (it is in the open-source repository), but signed-in users only.
create policy "roles: readable by signed-in users"
  on public.roles for select to authenticated
  using (true);

create policy "permissions: readable by signed-in users"
  on public.permissions for select to authenticated
  using (true);

create policy "role_permissions: readable by signed-in users"
  on public.role_permissions for select to authenticated
  using (true);

-- 4) Policies: profiles ------------------------------------------------------
create policy "profiles: read own or with users.view"
  on public.profiles for select to authenticated
  using (
    id = (select auth.uid())
    or public.has_permission('users.view')
  );

create policy "profiles: update own or with users.manage"
  on public.profiles for update to authenticated
  using (
    id = (select auth.uid())
    or public.has_permission('users.manage')
  )
  with check (
    id = (select auth.uid())
    or public.has_permission('users.manage')
  );

-- 5) Policies: user_roles ----------------------------------------------------
create policy "user_roles: read own or with users.view or roles.assign"
  on public.user_roles for select to authenticated
  using (
    user_id = (select auth.uid())
    or public.has_permission('users.view')
    or public.has_permission('roles.assign')
  );

create policy "user_roles: assign with roles.assign"
  on public.user_roles for insert to authenticated
  with check (
    public.has_permission('roles.assign')
    and assigned_by = (select auth.uid())
  );

create policy "user_roles: revoke with roles.assign"
  on public.user_roles for delete to authenticated
  using (public.has_permission('roles.assign'));