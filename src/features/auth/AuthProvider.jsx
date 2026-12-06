import { useCallback, useEffect, useMemo, useState } from 'react'
import { supabase } from '../../lib/supabaseClient'
import { AuthContext } from './auth-context'

const NO_PERMISSIONS = []

export function AuthProvider({ children }) {
  const [session, setSession] = useState(null)
  const [initializing, setInitializing] = useState(true)
  const [access, setAccess] = useState({
    userId: null,
    profile: null,
    permissions: NO_PERMISSIONS,
    failed: false,
  })

  // 1) Keep the session in sync with Supabase Auth.
  useEffect(() => {
    supabase.auth.getSession().then(({ data }) => {
      setSession(data.session)
      setInitializing(false)
    })

    const { data } = supabase.auth.onAuthStateChange((_event, newSession) => {
      // Only store the session here. Calling other Supabase methods inside
      // this callback can deadlock.
      setSession(newSession)
    })

    return () => data.subscription.unsubscribe()
  }, [])

  const userId = session?.user?.id ?? null

  // 2) Load the profile and the permissions of the signed-in user.
  useEffect(() => {
    if (!userId) return undefined

    let cancelled = false

    async function loadAccess() {
      const [profileResult, permissionsResult] = await Promise.all([
        supabase
          .from('profiles')
          .select('id, full_name, email, is_active')
          .eq('id', userId)
          .maybeSingle(),
        supabase.rpc('my_permissions'),
      ])

      if (cancelled) return

      setAccess({
        userId,
        profile: profileResult.data ?? null,
        permissions: permissionsResult.data ?? NO_PERMISSIONS,
        failed: Boolean(profileResult.error || permissionsResult.error),
      })
    }

    loadAccess()

    return () => {
      cancelled = true
    }
  }, [userId])

  // The loaded access data belongs to one user. Ignore it if it is for someone else.
  const accessReady = userId === null || access.userId === userId
  const profile = userId && accessReady ? access.profile : null
  const permissions = userId && accessReady ? access.permissions : NO_PERMISSIONS
  const accessFailed = Boolean(userId && accessReady && access.failed)
  const loading = initializing || !accessReady

  const signIn = useCallback(async (email, password) => {
    const { error } = await supabase.auth.signInWithPassword({ email, password })
    return { error }
  }, [])

  const signOut = useCallback(async () => {
    // "local" ends only this browser's session, not the user's other devices.
    await supabase.auth.signOut({ scope: 'local' })
  }, [])

  const value = useMemo(
    () => ({
      session,
      user: session?.user ?? null,
      profile,
      permissions,
      loading,
      accessFailed,
      signIn,
      signOut,
      // For showing or hiding buttons only. Real protection is Row Level Security.
      hasPermission: (code) => permissions.includes(code),
    }),
    [session, profile, permissions, loading, accessFailed, signIn, signOut],
  )

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}