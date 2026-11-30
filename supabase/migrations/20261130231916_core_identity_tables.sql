-- Migration: core_identity_tables
-- Creates the tables used for users and role-based access control (RBAC).
-- Row Level Security is enabled at the end; policies and grants come in a later migration.

-- 1) roles: the system roles (super_admin, administrator, ...)
create table public.roles (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name text not null,
  description text,
  created_at timestamptz not null default now(),
  constraint roles_code_format check (code ~ '^[a-z][a-z0-9_]*$')
);

-- 2) permissions: things a user may be allowed to do, e.g. 'submissions.approve'
create table public.permissions (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  description text,
  created_at timestamptz not null default now(),
  constraint permissions_code_format check (code ~ '^[a-z_]+\.[a-z_]+$')
);

-- 3) role_permissions: which role has which permission (many-to-many)
create table public.role_permissions (
  role_id uuid not null references public.roles (id) on delete cascade,
  permission_id uuid not null references public.permissions (id) on delete cascade,
  primary key (role_id, permission_id)
);

create index role_permissions_permission_id_idx
  on public.role_permissions (permission_id);

-- 4) profiles: one row per user account, same id as auth.users
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text,
  email text not null,
  phone text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_email_format check (position('@' in email) > 1)
);

-- 5) user_roles: which user has which role (many-to-many)
create table public.user_roles (
  user_id uuid not null references public.profiles (id) on delete cascade,
  role_id uuid not null references public.roles (id) on delete restrict,
  assigned_by uuid references public.profiles (id) on delete set null,
  assigned_at timestamptz not null default now(),
  primary key (user_id, role_id)
);

create index user_roles_role_id_idx
  on public.user_roles (role_id);

-- 6) Lock every table: with RLS on and no policy, the API can read nothing.
alter table public.roles enable row level security;
alter table public.permissions enable row level security;
alter table public.role_permissions enable row level security;
alter table public.profiles enable row level security;
alter table public.user_roles enable row level security;