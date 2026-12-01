-- Migration: org_structure_tables
-- Organizations, branches, projects, and project membership.
-- RLS is enabled at the end; grants and policies come in the next migration.

-- 1) organizations
create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint organizations_name_not_blank check (length(trim(name)) > 0),
  constraint organizations_name_unique unique (name)
);

-- 2) branches (offices, warehouses, sites) belonging to an organization
create table public.branches (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete restrict,
  name text not null,
  code text,
  city text,
  address text,
  phone text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint branches_name_not_blank check (length(trim(name)) > 0),
  constraint branches_org_name_unique unique (organization_id, name),
  constraint branches_org_code_unique unique (organization_id, code)
);

-- 3) projects: each data collection project belongs to an organization
create table public.projects (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations (id) on delete restrict,
  name text not null,
  description text,
  is_active boolean not null default true,
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint projects_name_not_blank check (length(trim(name)) > 0),
  constraint projects_org_name_unique unique (organization_id, name)
);

-- 4) project_members: which user is assigned to which project (many-to-many)
create table public.project_members (
  project_id uuid not null references public.projects (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  added_by uuid references public.profiles (id) on delete set null,
  added_at timestamptz not null default now(),
  primary key (project_id, user_id)
);

-- "Which projects does this user belong to?" starts from user_id.
create index project_members_user_id_idx
  on public.project_members (user_id);

-- 5) Keep updated_at current (reuses the function from an earlier migration).
create trigger organizations_set_updated_at
  before update on public.organizations
  for each row execute function public.set_updated_at();

create trigger branches_set_updated_at
  before update on public.branches
  for each row execute function public.set_updated_at();

create trigger projects_set_updated_at
  before update on public.projects
  for each row execute function public.set_updated_at();

-- 6) Lock every table until policies are written.
alter table public.organizations enable row level security;
alter table public.branches enable row level security;
alter table public.projects enable row level security;
alter table public.project_members enable row level security;