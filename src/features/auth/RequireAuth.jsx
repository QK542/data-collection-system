import { Navigate, Outlet, useLocation } from 'react-router'
import { FullPageMessage } from '../../components/FullPageMessage'
import { useAuth } from './useAuth'

// Wraps the pages that need a signed-in, active user.
export function RequireAuth() {
  const { session, profile, loading, accessFailed, signOut } = useAuth()
  const location = useLocation()

  if (loading) {
    return <FullPageMessage busy title="جارٍ التحميل..." />
  }

  if (!session) {
    // Remember the page the user asked for, so we can return to it after login.
    return <Navigate to="/login" replace state={{ from: location }} />
  }

  if (accessFailed || !profile) {
    return (
      <FullPageMessage
        title="تعذّر تحميل بيانات حسابك"
        actionLabel="تسجيل الخروج"
        onAction={signOut}
      >
        حدثت مشكلة أثناء قراءة بيانات حسابك. حاول مرة أخرى، وإن استمرت المشكلة
        فتواصل مع مدير النظام.
      </FullPageMessage>
    )
  }

  if (!profile.is_active) {
    return (
      <FullPageMessage
        title="تم تعطيل حسابك"
        actionLabel="تسجيل الخروج"
        onAction={signOut}
      >
        لا تستطيع استخدام النظام حالياً. تواصل مع مدير النظام.
      </FullPageMessage>
    )
  }

  return <Outlet />
}