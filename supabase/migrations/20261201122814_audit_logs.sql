-- Migration: audit_logs
-- Append-only audit trail filled automatically by triggers.
-- Draft submissions are never logged (drafts are private to their creator).

-- 1) The table -------------------------------------------------------------------
create table public.audit_logs (
  id bigint generated always as identity primary key,
  occurred_at timestamptz not null default now(),
  -- No foreign key on purpose: history must survive user deletion.
  actor_id uuid,
  action text not null,
  table_name text not null,
  record_id text,
  old_data jsonb,
  new_data jsonb,
  constraint audit_logs_action_valid
    check (action in ('INSERT', 'UPDATE', 'DELETE'))
);

create index audit_logs_occurred_at_idx
  on public.audit_logs (occurred_at desc);

create index audit_logs_table_idx
  on public.audit_logs (table_name, occurred_at desc);

create index audit_logs_actor_idx
  on public.audit_logs (actor_id, occurred_at desc);

-- 2) Access: read-only, and only for users who hold audit.view -----------------
alter table public.audit_logs enable row level security;

grant select on public.audit_logs to authenticated;

create policy "audit_logs: read with audit.view"
  on public.audit_logs for select to authenticated
  using (public.has_permission('audit.view'));

-- 3) Append-only guard ------------------------------------------------------------
create or replace function public.prevent_audit_changes()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'audit_logs is append-only';
end;
$$;

revoke all on function public.prevent_audit_changes()
  from public, anon, authenticated;

create trigger audit_logs_no_update_delete
  before update or delete on public.audit_logs
  for each row execute function public.prevent_audit_changes();

create trigger audit_logs_no_truncate
  before truncate on public.audit_logs
  for each statement execute function public.prevent_audit_changes();

-- 4) The logging function ----------------------------------------------------------
-- SECURITY DEFINER: it must be able to insert into audit_logs, which no client can.
create or replace function public.audit_row_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old jsonb;
  v_new jsonb;
  v_old_changed jsonb;
  v_new_changed jsonb;
  v_id text;
begin
  -- Drafts are private: do not log them at all.
  if tg_table_name = 'form_submissions' then
    if tg_op = 'INSERT' then
      if new.status = 'draft' then
        return null;
      end if;
    elsif tg_op = 'UPDATE' then
      if old.status = 'draft' and new.status = 'draft' then
        return null;
      end if;
    else
      if old.status = 'draft' then
        return null;
      end if;
    end if;
  end if;

  if tg_op = 'INSERT' then
    v_new := to_jsonb(new);
    v_id := v_new ->> 'id';
  elsif tg_op = 'DELETE' then
    v_old := to_jsonb(old);
    v_id := v_old ->> 'id';
  else
    v_old := to_jsonb(old);
    v_new := to_jsonb(new);
    v_id := v_new ->> 'id';

    -- Keep only the columns that really changed (ignore updated_at).
    select coalesce(jsonb_object_agg(n.key, n.value), '{}'::jsonb)
      into v_new_changed
    from jsonb_each(v_new) n
    where n.key <> 'updated_at'
      and (v_old -> n.key) is distinct from n.value;

    if v_new_changed = '{}'::jsonb then
      return null; -- nothing but updated_at changed
    end if;

    select coalesce(jsonb_object_agg(o.key, o.value), '{}'::jsonb)
      into v_old_changed
    from jsonb_each(v_old) o
    where o.key <> 'updated_at'
      and (v_new -> o.key) is distinct from o.value;

    v_old := v_old_changed;
    v_new := v_new_changed;
  end if;

  insert into public.audit_logs
    (actor_id, action, table_name, record_id, old_data, new_data)
  values
    ((select auth.uid()), tg_op, tg_table_name, v_id, v_old, v_new);

  return null;
end;
$$;

revoke all on function public.audit_row_change()
  from public, anon, authenticated;

-- 5) Attach the logger to the tables we audit --------------------------------------
create trigger audit_profiles
  after insert or update or delete on public.profiles
  for each row execute function public.audit_row_change();

create trigger audit_user_roles
  after insert or update or delete on public.user_roles
  for each row execute function public.audit_row_change();

create trigger audit_organizations
  after insert or update or delete on public.organizations
  for each row execute function public.audit_row_change();

create trigger audit_branches
  after insert or update or delete on public.branches
  for each row execute function public.audit_row_change();

create trigger audit_projects
  after insert or update or delete on public.projects
  for each row execute function public.audit_row_change();

create trigger audit_project_members
  after insert or update or delete on public.project_members
  for each row execute function public.audit_row_change();

create trigger audit_forms
  after insert or update or delete on public.forms
  for each row execute function public.audit_row_change();

create trigger audit_form_versions
  after insert or update or delete on public.form_versions
  for each row execute function public.audit_row_change();

create trigger audit_form_submissions
  after insert or update or delete on public.form_submissions
  for each row execute function public.audit_row_change();