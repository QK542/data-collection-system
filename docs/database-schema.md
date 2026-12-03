# Database schema

PostgreSQL on Supabase. The schema is defined **only** by the migration files in
`supabase/migrations/`. Never change the database by hand without a migration.

## Relationships

`──<` means one-to-many.

```
auth.users ──1:1── profiles ──< user_roles >── roles ──< role_permissions >── permissions

organizations ──< branches
organizations ──< projects ──< forms ──< form_versions ──< form_fields
projects ──< project_members >── profiles
form_versions ──< form_submissions ──< attachments
   (form_submissions also references projects, forms, and branches)

audit_logs   append-only, filled by triggers
```

## Conventions

- Names: `snake_case`; tables are plural.
- Primary keys: `uuid` (`gen_random_uuid()`), except `audit_logs.id` (`bigint identity`).
- Standard columns: `created_at`, `updated_at` (kept current by a trigger), and `created_by`/`added_by` where it matters.
- No hard deletes through the API: use `is_active` or a status instead.
- Answers to forms are stored as JSONB in `form_submissions.data`; the keys are `form_fields.field_key`.

## Tables

| Table | Purpose | Notes |
|---|---|---|
| `profiles` | One row per user, same id as `auth.users` | Created by a trigger; `is_active` disables an account |
| `roles` | The six roles | Seeded by migration |
| `permissions` | Things a user may do (`resource.action`) | Seeded by migration |
| `role_permissions` | Role to permission mapping | Many-to-many |
| `user_roles` | User to role mapping | A user may hold several roles |
| `organizations` | Organizations | Name is unique |
| `branches` | Offices, warehouses, sites of an organization | Name and code unique per organization |
| `projects` | Data collection projects | Belong to an organization; name unique per organization |
| `project_members` | Which user is assigned to which project | Drives who can see a project |
| `forms` | The identity of a form inside a project | Name unique per project |
| `form_versions` | `draft` / `published` / `archived` versions | One draft and one published version per form (partial unique indexes) |
| `form_fields` | Fields of one specific version | `field_key` unique per version; 13 field types |
| `form_submissions` | One record per entry; answers in `data` (JSONB) | Statuses: draft, submitted, approved, rejected |
| `attachments` | Metadata of files kept in Supabase Storage | Maximum 10 MB per file |
| `audit_logs` | Who changed what and when | Append-only |

## Roles and permissions

| Permission | Super Admin | Admin | Supervisor | Data Entry | Reviewer | Read-Only |
|---|:-:|:-:|:-:|:-:|:-:|:-:|
| users.view | ✓ | ✓ | | | | |
| users.manage | ✓ | ✓ | | | | |
| roles.assign | ✓ | | | | | |
| members.manage | ✓ | ✓ | | | | |
| organizations.manage | ✓ | ✓ | | | | |
| branches.manage | ✓ | ✓ | | | | |
| projects.view | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| projects.manage | ✓ | ✓ | | | | |
| forms.view | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| forms.manage | ✓ | ✓ | | | | |
| submissions.create | ✓ | ✓ | ✓ | ✓ | | |
| submissions.view_own | ✓ | | | ✓ | | |
| submissions.view_all | ✓ | ✓ | ✓ | | ✓ | ✓ |
| submissions.edit_any | ✓ | ✓ | ✓ | | | |
| submissions.delete | ✓ | ✓ | | | | |
| submissions.review | ✓ | ✓ | | | ✓ | |
| reports.view | ✓ | ✓ | ✓ | | ✓ | ✓ |
| reports.export | ✓ | ✓ | ✓ | | | |
| audit.view | ✓ | ✓ | | | | |
| settings.manage | ✓ | | | | | |

Permissions count per role: Super Admin 20, Admin 17, Supervisor 7, Data Entry 4, Reviewer 5, Read-Only 4.

## Access rules

- Row Level Security is enabled on every table. The `anon` role has no grants at all.
- Signed-in users receive column-level grants only: clients cannot write ids, timestamps, parent keys, or statuses.
- A user sees a project only if they hold `projects.view` and are a member, or hold `projects.manage`.
- Drafts are private to their creator, even from administrators.
- Published and archived form versions are visible to anyone who can see the form; drafts only to `forms.manage`.
- Fields can be changed only while their version is a draft. Nobody can change `form_versions.status` through the API.
- Approved submissions cannot be edited through the API.
- Changing a submission status (submit, approve, reject) and publishing a form version will be done by dedicated functions.
- `audit_logs` is readable only with `audit.view`, and nobody can update or delete it.

## Functions and triggers

| Name | Kind | Role |
|---|---|---|
| `has_permission(code)` | helper, security definer | Does the current user hold this permission? Deactivated users hold none |
| `is_project_member(id)` | helper, security definer | Is the current user assigned to this project? |
| `can_view_project(id)`, `can_view_form(id)`, `can_view_form_version(id)`, `is_draft_version(id)` | helpers, security definer | Reusable visibility checks used by policies |
| `can_edit_submission(id)` | helper, security definer | The single edit rule for submissions and attachments |
| `set_updated_at()` | trigger | Keeps `updated_at` current |
| `handle_new_user()` | trigger on `auth.users`, security definer | Creates the profile row |
| `set_submission_context()` | trigger, security definer | Fills `form_id` and `project_id`; requires a published version and an active form and project |
| `audit_row_change()` | trigger, security definer | Writes to `audit_logs`; skips draft submissions |
| `prevent_audit_changes()` | trigger | Rejects update, delete, and truncate on `audit_logs` |
| `rls_auto_enable()` | event trigger function, security definer, **managed by Supabase** | Enables RLS on tables created in `public`. Comes from the project setting "Enable RLS on new tables automatically"; it is not defined by our migrations |

The 10 `security definer` functions written by us use an empty `search_path` and fully
qualified names, and cannot be called by `anon`. The platform's `rls_auto_enable()` is the
11th `security definer` function in `public`.

Rebuilding the database from the migrations alone does not recreate `rls_auto_enable()`.
Nothing depends on it, because every migration enables RLS explicitly.

## Migrations (in order)

1. `core_identity_tables`
2. `identity_functions_and_triggers`
3. `seed_roles_and_permissions`
4. `identity_access_control`
5. `org_structure_tables`
6. `org_structure_access_control`
7. `forms_tables`
8. `forms_access_control`
9. `submissions_tables`
10. `submissions_access_control`
11. `audit_logs`
12. `review_indexes`

## Sanity check

Run in the SQL Editor after any schema change and compare with the expected values.

```sql
select
  (select count(*) from pg_tables where schemaname = 'public') as tables_count,
  (select count(*) from pg_policies where schemaname = 'public') as policies_count,
  (select count(*) from public.roles) as roles_count,
  (select count(*) from public.permissions) as permissions_count,
  (select count(*) from public.role_permissions) as role_permissions_count,
  (select count(*) from pg_proc
     where pronamespace = 'public'::regnamespace and prosecdef) as definer_functions;
```

Expected: `15`, `38`, `6`, `20`, `57`, `11`. Update this document when a number changes on purpose.

## Known gaps (tracked)

| Gap | Planned for |
|---|---|
| Helper functions live in `public` and are callable by signed-in users | Security review (move to a private schema) |
| A submission can reference a branch of another organization | Data validation |
| Storage policies and file type restrictions | Security review |
| Functions to publish a form and to submit / approve / reject a submission | Form builder and data management |
| Account deactivation and email sync for profiles | Authentication |
| Behaviour of signed-in users per role is not yet tested | Authentication, then the testing plan |
| Attachments are not audited | Security review |
| Audit log retention | Maintenance |
| GIN index for searching inside `data` | Data management |

## How to change the schema

1. `npx supabase migration new <name>`
2. Write the SQL in the new file. Never edit a migration that was already applied.
3. `npx supabase db push --dry-run --remote`, then `npx supabase db push --remote`.
4. Commit the migration immediately.

With Supabase CLI 3.4.0, always add `--remote`; otherwise commands target a local database.