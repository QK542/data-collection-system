-- Migration: admin_action_logging
-- Lets the admin Edge Function record WHO performed an administrative action
-- (create user, deactivate user, reset password) in audit_logs.
--
-- Only the service role can call it: browsers and signed-in users cannot.

create or replace function public.log_admin_action(
  p_actor_id uuid,
  p_action text,
  p_target_id uuid,
  p_details jsonb default '{}'::jsonb
)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.audit_logs (actor_id, action, table_name, record_id, new_data)
  values (
    p_actor_id,
    'INSERT',
    'admin_actions',
    p_target_id::text,
    jsonb_build_object('action', p_action) || coalesce(p_details, '{}'::jsonb)
  );
$$;

revoke all on function public.log_admin_action(uuid, text, uuid, jsonb)
  from public, anon, authenticated;
grant execute on function public.log_admin_action(uuid, text, uuid, jsonb)
  to service_role;