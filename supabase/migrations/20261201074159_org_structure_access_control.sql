-- Migration: org_structure_access_control
-- 1) New permissions for managing organizations and branches.
-- 2) is_project_member(): "am I assigned to this project?"
-- 3) Column-level grants for signed-in users (anon receives nothing).
-- 4) Row Level Security policies for the four organization-structure tables.

-- 1) New permissions --------------------------------------------------------
insert into public.permissions (code, description) values
  ('organizations.manage', 'Create and edit organizations'),
  ('branches.manage',      'Create and edit branches')
on conflict (code) do nothing;

insert into public.role_permissions (role_id, permission_id)
select r.id, p.id
from public.roles r
cross join public.permissions p
where r.code in ('super_admin', 'administrator')
  and p.code in ('organizations.manage', 'branches.manage')
on conflict do nothing;

-- 2) Membership check -------------------------------------------------------
-- SECURITY DEFINER so it can read project_members regardless of that table's policies.
-- Deactivated users are never considered members.
create or replace function public.is_project_member(p_project_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.project_members pm
    join public.profiles p on p.id = pm.user_id
    where pm.project_id = p_project_id
      and pm.user_id = (select auth.uid())
      and p.is_active
  );
$$;

revoke all on function public.is_project_member(uuid) from public, anon;
grant execute on function public.is_project_member(uuid) to authenticated;

-- 3) Grants (column-level: clients cannot write id, timestamps, or parent keys) --
grant select on public.organizations to authenticated;
grant insert (name) on public.organizations to authenticated;
grant update (name, is_active) on public.organizations to authenticated;

grant select on public.branches to authenticated;
grant insert (organization_id, name, code, city, address, phone)
  on public.branches to authenticated;
grant update (name, code, city, address, phone, is_active)
  on public.branches to authenticated;

grant select on public.projects to authenticated;
grant insert (organization_id, name, description, created_by)
  on public.projects to authenticated;
grant update (name, description, is_active)
  on public.projects to authenticated;

grant select, delete on public.project_members to authenticated;
grant insert (project_id, user_id, added_by)
  on public.project_members to authenticated;

-- 4) Policies: organizations -----------------------------------------------
create policy "organizations: read with projects.view"
  on public.organizations for select to authenticated
  using (public.has_permission('projects.view'));

create policy "organizations: insert with organizations.manage"
  on public.organizations for insert to authenticated
  with check (public.has_permission('organizations.manage'));

create policy "organizations: update with organizations.manage"
  on public.organizations for update to authenticated
  using (public.has_permission('organizations.manage'))
  with check (public.has_permission('organizations.manage'));

-- 5) Policies: branches -----------------------------------------------------
create policy "branches: read with projects.view"
  on public.branches for select to authenticated
  using (public.has_permission('projects.view'));

create policy "branches: insert with branches.manage"
  on public.branches for insert to authenticated
  with check (public.has_permission('branches.manage'));

create policy "branches: update with branches.manage"
  on public.branches for update to authenticated
  using (public.has_permission('branches.manage'))
  with check (public.has_permission('branches.manage'));

-- 6) Policies: projects (members see their own projects; managers see all) ---
create policy "projects: read assigned or with projects.manage"
  on public.projects for select to authenticated
  using (
    public.has_permission('projects.view')
    and (
      public.is_project_member(id)
      or public.has_permission('projects.manage')
    )
  );

create policy "projects: insert with projects.manage"
  on public.projects for insert to authenticated
  with check (
    public.has_permission('projects.manage')
    and created_by = (select auth.uid())
  );

create policy "projects: update with projects.manage"
  on public.projects for update to authenticated
  using (public.has_permission('projects.manage'))
  with check (public.has_permission('projects.manage'));

-- 7) Policies: project_members ---------------------------------------------
create policy "project_members: read own or with members.manage"
  on public.project_members for select to authenticated
  using (
    user_id = (select auth.uid())
    or public.has_permission('members.manage')
  );

create policy "project_members: add with members.manage"
  on public.project_members for insert to authenticated
  with check (
    public.has_permission('members.manage')
    and added_by = (select auth.uid())
  );

create policy "project_members: remove with members.manage"
  on public.project_members for delete to authenticated
  using (public.has_permission('members.manage'));