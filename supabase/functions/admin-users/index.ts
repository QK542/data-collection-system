import { withSupabase } from 'npm:@supabase/server@1'

// Admin operations that need the Supabase Auth Admin API.
// The secret key never appears in this code: the platform builds ctx.supabaseAdmin.

const MIN_PASSWORD_LENGTH = 10
const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/

type RequestBody = {
  action?: string
  email?: unknown
  password?: unknown
  full_name?: unknown
}

function fail(message: string, status: number) {
  return Response.json({ error: message }, { status })
}

export default {
  fetch: withSupabase({ auth: 'user' }, async (req, ctx) => {
    if (req.method !== 'POST') {
      return fail('Method not allowed', 405)
    }

    // 1) Authorization. has_permission() runs with the CALLER's identity.
    const { data: allowed, error: permissionError } = await ctx.supabase.rpc(
      'has_permission',
      { permission_code: 'users.manage' },
    )
    if (permissionError) {
      return fail('Could not check permissions', 500)
    }
    if (allowed !== true) {
      return fail('Forbidden', 403)
    }

    // 2) Read and validate the input. Never trust the browser.
    let body: RequestBody
    try {
      body = await req.json()
    } catch {
      return fail('Invalid JSON', 400)
    }

    if (body.action !== 'create_user') {
      return fail('Unknown action', 400)
    }

    const email = String(body.email ?? '').trim().toLowerCase()
    const password = String(body.password ?? '')
    const fullName = String(body.full_name ?? '').trim()

    if (!EMAIL_PATTERN.test(email)) {
      return fail('Invalid email', 400)
    }
    if (password.length < MIN_PASSWORD_LENGTH) {
      return fail(`Password must be at least ${MIN_PASSWORD_LENGTH} characters`, 400)
    }
    if (fullName.length < 2 || fullName.length > 100) {
      return fail('Full name must be between 2 and 100 characters', 400)
    }

    // 3) Create the account. A database trigger creates the matching profile row.
    const { data, error } = await ctx.supabaseAdmin.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      user_metadata: { full_name: fullName },
    })

    if (error || !data.user) {
      if (error?.code === 'email_exists') {
        return fail('This email is already registered', 409)
      }
      console.error('createUser failed:', error?.code, error?.message)
      return fail('Could not create the user', 400)
    }

    // 4) Record WHO did it. No audit record means no action: undo the creation.
    const { error: logError } = await ctx.supabaseAdmin.rpc('log_admin_action', {
      p_actor_id: ctx.userClaims?.id ?? null,
      p_action: 'create_user',
      p_target_id: data.user.id,
      p_details: {},
    })

    if (logError) {
      console.error('log_admin_action failed:', logError.message)
      await ctx.supabaseAdmin.auth.admin.deleteUser(data.user.id)
      return fail('Could not record the action, so it was cancelled', 500)
    }

    return Response.json({ id: data.user.id }, { status: 201 })
  }),
}