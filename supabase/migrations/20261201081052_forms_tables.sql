-- Migration: forms_tables
-- Versioned forms: forms -> form_versions -> form_fields.
-- A published version is never edited; changes create a new version.
-- Submissions (a later migration) will reference form_versions.id.
-- RLS is enabled at the end; grants and policies come in the next migration.

-- 1) forms: the identity of a form inside a project
create table public.forms (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects (id) on delete restrict,
  name text not null,
  description text,
  is_active boolean not null default true,
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint forms_name_not_blank check (length(trim(name)) > 0),
  constraint forms_project_name_unique unique (project_id, name)
);

-- 2) form_versions: draft -> published -> archived
create table public.form_versions (
  id uuid primary key default gen_random_uuid(),
  form_id uuid not null references public.forms (id) on delete cascade,
  version_number integer not null,
  status text not null default 'draft',
  published_at timestamptz,
  published_by uuid references public.profiles (id) on delete set null,
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint form_versions_number_positive check (version_number > 0),
  constraint form_versions_status_valid
    check (status in ('draft', 'published', 'archived')),
  constraint form_versions_published_has_date
    check (status = 'draft' or published_at is not null),
  constraint form_versions_form_number_unique unique (form_id, version_number)
);

-- At most one published version and one draft per form (partial unique indexes).
create unique index form_versions_one_published_per_form
  on public.form_versions (form_id) where status = 'published';

create unique index form_versions_one_draft_per_form
  on public.form_versions (form_id) where status = 'draft';

-- 3) form_fields: the fields of one specific version
create table public.form_fields (
  id uuid primary key default gen_random_uuid(),
  form_version_id uuid not null references public.form_versions (id) on delete cascade,
  field_key text not null,
  label text not null,
  field_type text not null,
  description text,
  is_required boolean not null default false,
  default_value jsonb,
  options jsonb,
  validation jsonb not null default '{}'::jsonb,
  visibility_rule jsonb,
  section text,
  position integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint form_fields_key_format check (field_key ~ '^[a-z][a-z0-9_]*$'),
  constraint form_fields_label_not_blank check (length(trim(label)) > 0),
  constraint form_fields_type_valid check (field_type in (
    'text', 'textarea', 'number', 'date', 'dropdown', 'radio', 'checkbox',
    'email', 'phone', 'file', 'image', 'yes_no', 'multi_select'
  )),
  constraint form_fields_options_is_array
    check (options is null or jsonb_typeof(options) = 'array'),
  constraint form_fields_choice_needs_options check (
    field_type not in ('dropdown', 'radio', 'checkbox', 'multi_select')
    or (options is not null and options <> '[]'::jsonb)
  ),
  constraint form_fields_validation_is_object
    check (jsonb_typeof(validation) = 'object'),
  constraint form_fields_visibility_is_object
    check (visibility_rule is null or jsonb_typeof(visibility_rule) = 'object'),
  constraint form_fields_position_not_negative check (position >= 0),
  constraint form_fields_version_key_unique unique (form_version_id, field_key)
);

-- 4) Keep updated_at current.
create trigger forms_set_updated_at
  before update on public.forms
  for each row execute function public.set_updated_at();

create trigger form_versions_set_updated_at
  before update on public.form_versions
  for each row execute function public.set_updated_at();

create trigger form_fields_set_updated_at
  before update on public.form_fields
  for each row execute function public.set_updated_at();

-- 5) Lock every table until policies are written.
alter table public.forms enable row level security;
alter table public.form_versions enable row level security;
alter table public.form_fields enable row level security;