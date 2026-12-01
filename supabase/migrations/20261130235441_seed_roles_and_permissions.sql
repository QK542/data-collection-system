-- Migration: seed_roles_and_permissions
-- Reference data for role-based access control. Safe to re-run (ON CONFLICT DO NOTHING).

-- 1) Roles
insert into public.roles (code, name, description) values
  ('super_admin',   'Super Admin',   'Full control of the system, including roles and settings'),
  ('administrator', 'Administrator', 'Manages users, projects, forms, and all records'),
  ('supervisor',    'Supervisor',    'Follows team work and corrects records'),
  ('data_entry',    'Data Entry',    'Enters and edits own records'),
  ('reviewer',      'Reviewer',      'Approves or rejects submitted records'),
  ('read_only',     'Read Only',     'Views records and reports only')
on conflict (code) do nothing;

-- 2) Permissions
insert into public.permissions (code, description) values
  ('users.view',           'View users'),
  ('users.manage',         'Create, edit, and deactivate users'),
  ('roles.assign',         'Assign roles to users'),
  ('members.manage',       'Assign users to projects'),
  ('projects.view',        'View projects'),
  ('projects.manage',      'Create and edit projects'),
  ('forms.view',           'View forms'),
  ('forms.manage',         'Build and edit forms'),
  ('submissions.create',   'Create submissions and save drafts'),
  ('submissions.view_own', 'View own submissions'),
  ('submissions.view_all', 'View all submissions in assigned projects'),
  ('submissions.edit_any', 'Edit submissions created by others'),
  ('submissions.delete',   'Delete submissions'),
  ('submissions.review',   'Approve or reject submissions'),
  ('reports.view',         'View reports and dashboards'),
  ('reports.export',       'Export data to Excel, CSV, and PDF'),
  ('audit.view',           'View the audit log'),
  ('settings.manage',      'Change system settings')
on conflict (code) do nothing;

-- 3a) Super Admin receives every permission.
insert into public.role_permissions (role_id, permission_id)
select r.id, p.id
from public.roles r
cross join public.permissions p
where r.code = 'super_admin'
on conflict do nothing;

-- 3b) All other roles: explicit list.
insert into public.role_permissions (role_id, permission_id)
select r.id, p.id
from (values
  ('administrator', 'users.view'),
  ('administrator', 'users.manage'),
  ('administrator', 'members.manage'),
  ('administrator', 'projects.view'),
  ('administrator', 'projects.manage'),
  ('administrator', 'forms.view'),
  ('administrator', 'forms.manage'),
  ('administrator', 'submissions.create'),
  ('administrator', 'submissions.view_all'),
  ('administrator', 'submissions.edit_any'),
  ('administrator', 'submissions.delete'),
  ('administrator', 'submissions.review'),
  ('administrator', 'reports.view'),
  ('administrator', 'reports.export'),
  ('administrator', 'audit.view'),

  ('supervisor', 'projects.view'),
  ('supervisor', 'forms.view'),
  ('supervisor', 'submissions.create'),
  ('supervisor', 'submissions.view_all'),
  ('supervisor', 'submissions.edit_any'),
  ('supervisor', 'reports.view'),
  ('supervisor', 'reports.export'),

  ('data_entry', 'projects.view'),
  ('data_entry', 'forms.view'),
  ('data_entry', 'submissions.create'),
  ('data_entry', 'submissions.view_own'),

  ('reviewer', 'projects.view'),
  ('reviewer', 'forms.view'),
  ('reviewer', 'submissions.view_all'),
  ('reviewer', 'submissions.review'),
  ('reviewer', 'reports.view'),

  ('read_only', 'projects.view'),
  ('read_only', 'forms.view'),
  ('read_only', 'submissions.view_all'),
  ('read_only', 'reports.view')
) as m (role_code, permission_code)
join public.roles r on r.code = m.role_code
join public.permissions p on p.code = m.permission_code
on conflict do nothing;