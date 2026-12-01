-- Migration: forms_access_control
-- Who can see forms, who can build them, and why published versions stay frozen.
-- Publishing (draft -> published) will be a dedicated function in a later migration,
-- so no client can change form_versions.status directly.

-- 1) Helper functions -------------------------------------------------------
-- SECURITY DEFINER with an empty search_path. They only return booleans about the
-- CALLER (auth.uid()), so they reveal nothing about other users or other rows.

create or replace function public.can_view_project(p_project_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.has_permission('projects.view')
    and (
      public.is_project_member(p_project_id)
      or public.has_permission('projects.manage')
    );
$$;

create or replace function public.can_view_form(p_form_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.forms f
    where f.id = p_form_id
      and public.has_permission('forms.view')
      and public.can_view_project(f.project_id)
  );
$$;

-- Drafts are visible only to form managers; published and archived versions
-- are visible to everyone who can see the form (archived ones are needed to
-- display old submissions).
create or replace function public.can_view_form_version(p_version_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.form_versions v
    where v.id = p_version_id
      and public.can_view_form(v.form_id)
      and (v.status <> 'draft' or public.has_permission('forms.manage'))
  );
$$;

create or replace function public.is_draft_version(p_version_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.form_versions v
    where v.id = p_version_id
      and v.status = 'draft'
  );
$$;

revoke all on function public.can_view_project(uuid) from public, anon;
revoke all on function public.can_view_form(uuid) from public, anon;
revoke all on function public.can_view_form_version(uuid) from public, anon;
revoke all on function public.is_draft_version(uuid) from public, anon;

grant execute on function public.can_view_project(uuid) to authenticated;
grant execute on function public.can_view_form(uuid) to authenticated;
grant execute on function public.can_view_form_version(uuid) to authenticated;
grant execute on function public.is_draft_version(uuid) to authenticated;

-- 2) Grants (column-level; anon receives nothing) --------------------------
grant select on public.forms, public.form_versions, public.form_fields
  to authenticated;

-- forms: id, timestamps, and project_id (after creation) are not client-writable.
grant insert (project_id, name, description, created_by)
  on public.forms to authenticated;
grant update (name, description, is_active)
  on public.forms to authenticated;

-- form_versions: no UPDATE grant at all. Status changes go through a function later.
grant insert (form_id, version_number, created_by)
  on public.form_versions to authenticated;
grant delete on public.form_versions to authenticated;

-- form_fields: editable only while the version is a draft (enforced by policies).
grant insert (
  form_version_id, field_key, label, field_type, description, is_required,
  default_value, options, validation, visibility_rule, section, position
) on public.form_fields to authenticated;

grant update (
  field_key, label, field_type, description, is_required,
  default_value, options, validation, visibility_rule, section, position
) on public.form_fields to authenticated;

grant delete on public.form_fields to authenticated;

-- 3) Policies: forms --------------------------------------------------------
create policy "forms: read when visible"
  on public.forms for select to authenticated
  using (public.can_view_form(id));

create policy "forms: insert with forms.manage"
  on public.forms for insert to authenticated
  with check (
    public.has_permission('forms.manage')
    and public.can_view_project(project_id)
    and created_by = (select auth.uid())
  );

create policy "forms: update with forms.manage"
  on public.forms for update to authenticated
  using (
    public.has_permission('forms.manage')
    and public.can_view_form(id)
  )
  with check (
    public.has_permission('forms.manage')
    and public.can_view_form(id)
  );

-- 4) Policies: form_versions -----------------------------------------------
create policy "form_versions: read when visible"
  on public.form_versions for select to authenticated
  using (public.can_view_form_version(id));

create policy "form_versions: create draft with forms.manage"
  on public.form_versions for insert to authenticated
  with check (
    public.has_permission('forms.manage')
    and public.can_view_form(form_id)
    and created_by = (select auth.uid())
  );

create policy "form_versions: delete drafts only"
  on public.form_versions for delete to authenticated
  using (
    status = 'draft'
    and public.has_permission('forms.manage')
    and public.can_view_form(form_id)
  );

-- 5) Policies: form_fields (drafts only) -----------------------------------
create policy "form_fields: read when version visible"
  on public.form_fields for select to authenticated
  using (public.can_view_form_version(form_version_id));

create policy "form_fields: insert into drafts"
  on public.form_fields for insert to authenticated
  with check (
    public.has_permission('forms.manage')
    and public.is_draft_version(form_version_id)
    and public.can_view_form_version(form_version_id)
  );

create policy "form_fields: update in drafts"
  on public.form_fields for update to authenticated
  using (
    public.has_permission('forms.manage')
    and public.is_draft_version(form_version_id)
    and public.can_view_form_version(form_version_id)
  )
  with check (
    public.has_permission('forms.manage')
    and public.is_draft_version(form_version_id)
    and public.can_view_form_version(form_version_id)
  );

create policy "form_fields: delete from drafts"
  on public.form_fields for delete to authenticated
  using (
    public.has_permission('forms.manage')
    and public.is_draft_version(form_version_id)
    and public.can_view_form_version(form_version_id)
  );