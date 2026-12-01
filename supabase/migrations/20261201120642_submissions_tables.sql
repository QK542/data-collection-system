-- Migration: submissions_tables
-- Submissions (answers stored as JSONB) and attachment metadata.
-- RLS is enabled at the end; grants and policies come in the next migration.

-- 1) form_submissions: one row per record entered by a user
create table public.form_submissions (
  id uuid primary key default gen_random_uuid(),
  form_version_id uuid not null references public.form_versions (id) on delete restrict,
  -- form_id and project_id are filled by a trigger from the version (never by clients).
  form_id uuid not null references public.forms (id) on delete restrict,
  project_id uuid not null references public.projects (id) on delete restrict,
  branch_id uuid references public.branches (id) on delete restrict,
  data jsonb not null default '{}'::jsonb,
  status text not null default 'draft',
  created_by uuid references public.profiles (id) on delete set null,
  submitted_at timestamptz,
  reviewed_by uuid references public.profiles (id) on delete set null,
  reviewed_at timestamptz,
  review_notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint form_submissions_data_is_object
    check (jsonb_typeof(data) = 'object'),
  constraint form_submissions_status_valid
    check (status in ('draft', 'submitted', 'approved', 'rejected')),
  constraint form_submissions_submitted_has_date
    check (status = 'draft' or submitted_at is not null),
  constraint form_submissions_reviewed_has_date
    check (status not in ('approved', 'rejected') or reviewed_at is not null)
);

create index form_submissions_project_status_idx
  on public.form_submissions (project_id, status, created_at desc);

create index form_submissions_created_by_idx
  on public.form_submissions (created_by, created_at desc);

create index form_submissions_form_id_idx
  on public.form_submissions (form_id, created_at desc);

-- 2) attachments: metadata of files stored in Supabase Storage
create table public.attachments (
  id uuid primary key default gen_random_uuid(),
  submission_id uuid not null references public.form_submissions (id) on delete cascade,
  field_key text not null,
  storage_path text not null unique,
  file_name text not null,
  mime_type text not null,
  size_bytes bigint not null,
  uploaded_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  constraint attachments_field_key_format
    check (field_key ~ '^[a-z][a-z0-9_]*$'),
  constraint attachments_file_name_not_blank
    check (length(trim(file_name)) > 0),
  constraint attachments_size_valid
    check (size_bytes > 0 and size_bytes <= 10485760)
);

create index attachments_submission_id_idx
  on public.attachments (submission_id);

-- 3) Trigger: fill form_id and project_id from the version, and accept
--    new submissions only for a PUBLISHED version.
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
begin
  select v.form_id, f.project_id, v.status
    into v_form_id, v_project_id, v_status
  from public.form_versions v
  join public.forms f on f.id = v.form_id
  where v.id = new.form_version_id;

  if v_form_id is null then
    raise exception 'Unknown form version';
  end if;

  if v_status <> 'published' then
    raise exception 'Submissions can only be created for a published form version';
  end if;

  new.form_id := v_form_id;
  new.project_id := v_project_id;
  return new;
end;
$$;

revoke all on function public.set_submission_context()
  from public, anon, authenticated;

create trigger form_submissions_set_context
  before insert on public.form_submissions
  for each row execute function public.set_submission_context();

create trigger form_submissions_set_updated_at
  before update on public.form_submissions
  for each row execute function public.set_updated_at();

-- 4) Lock both tables until policies are written.
alter table public.form_submissions enable row level security;
alter table public.attachments enable row level security;