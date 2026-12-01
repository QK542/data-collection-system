-- Migration: submissions_access_control
-- 1) set_submission_context(): also reject inactive forms/projects.
-- 2) can_edit_submission(): single source of truth for "may I edit this submission?".
-- 3) Column-level grants (anon receives nothing).
-- 4) Policies for form_submissions and attachments.
--
-- Rules in short:
--   * Drafts are visible only to their creator.
--   * Status changes (submit / approve / reject) happen through functions in a later phase.
--   * Approved submissions cannot be edited through the API.

-- 1) Replace the insert trigger function (adds the is_active checks) -----------
create or replace function public.set_submission_context()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_form_id uuid;
  v_project_id uuid;
  v_status text;
  v_active boolean;
begin
  select v.form_id, f.project_id, v.status, (f.is_active and p.is_active)
    into v_form_id, v_project_id, v_status, v_active
  from public.form_versions v
  join public.forms f on f.id = v.form_id
  join public.projects p on p.id = f.project_id
  where v.id = new.form_version_id;

  if v_form_id is null then
    raise exception 'Unknown form version';
  end if;

  if v_status <> 'published' then
    raise exception 'Submissions can only be created for a published form version';
  end if;

  if not v_active then
    raise exception 'The form or its project is not active';
  end if;

  new.form_id := v_form_id;
  new.project_id := v_project_id;
  return new;
end;
$$;

-- 2) Edit rule ----------------------------------------------------------------
-- Creator: own submission while draft or rejected.
-- Others with submissions.edit_any: submitted or rejected submissions.
-- Approved submissions are frozen.
create or replace function public.can_edit_submission(p_submission_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.form_submissions s
    where s.id = p_submission_id
      and public.can_view_project(s.project_id)
      and (
        (
          s.created_by = (select auth.uid())
          and s.status in ('draft', 'rejected')
          and public.has_permission('submissions.create')
        )
        or (
          s.status in ('submitted', 'rejected')
          and public.has_permission('submissions.edit_any')
        )
      )
  );
$$;

revoke all on function public.can_edit_submission(uuid) from public, anon;
grant execute on function public.can_edit_submission(uuid) to authenticated;

-- 3) Grants -------------------------------------------------------------------
grant select on public.form_submissions, public.attachments to authenticated;

-- Clients may write only these columns. form_id/project_id are set by a trigger;
-- status, submitted_at, reviewed_* change only through functions.
grant insert (form_version_id, branch_id, data, created_by)
  on public.form_submissions to authenticated;
grant update (data, branch_id)
  on public.form_submissions to authenticated;
grant delete on public.form_submissions to authenticated;

grant insert (
  submission_id, field_key, storage_path, file_name, mime_type, size_bytes, uploaded_by
) on public.attachments to authenticated;
grant delete on public.attachments to authenticated;

-- 4) Policies: form_submissions -------------------------------------------------
create policy "form_submissions: read own, or others' non-drafts with view_all"
  on public.form_submissions for select to authenticated
  using (
    public.can_view_project(project_id)
    and (
      (
        created_by = (select auth.uid())
        and (
          public.has_permission('submissions.view_own')
          or public.has_permission('submissions.view_all')
        )
      )
      or (
        status <> 'draft'
        and public.has_permission('submissions.view_all')
      )
    )
  );

create policy "form_submissions: create with submissions.create"
  on public.form_submissions for insert to authenticated
  with check (
    public.has_permission('submissions.create')
    and public.can_view_form_version(form_version_id)
    and created_by = (select auth.uid())
  );

create policy "form_submissions: edit when allowed"
  on public.form_submissions for update to authenticated
  using (public.can_edit_submission(id))
  with check (public.can_edit_submission(id));

create policy "form_submissions: delete own drafts or with submissions.delete"
  on public.form_submissions for delete to authenticated
  using (
    public.can_view_project(project_id)
    and (
      (created_by = (select auth.uid()) and status = 'draft')
      or (status <> 'draft' and public.has_permission('submissions.delete'))
    )
  );

-- 5) Policies: attachments --------------------------------------------------------
-- The subquery runs with the caller's rights, so it respects the submission's
-- own read policy: whoever cannot see a submission cannot see its attachments.
create policy "attachments: read when the submission is visible"
  on public.attachments for select to authenticated
  using (
    exists (
      select 1
      from public.form_submissions s
      where s.id = attachments.submission_id
    )
  );

create policy "attachments: add when the submission is editable"
  on public.attachments for insert to authenticated
  with check (
    public.can_edit_submission(submission_id)
    and uploaded_by = (select auth.uid())
  );

create policy "attachments: remove when the submission is editable"
  on public.attachments for delete to authenticated
  using (public.can_edit_submission(submission_id));