import { AuthProvider } from './features/auth/AuthProvider'
import { useAuth } from './features/auth/useAuth'

// TEMPORARY: shows the auth state to verify the provider. Replaced in step 5.6.
function AuthStatus() {
  const { loading, session, accessFailed } = useAuth()

  let text = 'غير مسجّل الدخول'
  if (loading) text = 'جارٍ التحميل...'
  else if (accessFailed) text = 'تعذّر تحميل الصلاحيات'
  else if (session) text = 'مسجّل الدخول'

  return (
    <main className="mx-auto flex min-h-screen max-w-xl items-center justify-center p-6">
      <p className="text-lg font-medium">{text}</p>
    </main>
  )
}

function App() {
  return (
    <AuthProvider>
      <AuthStatus />
    </AuthProvider>
  )
}

export default App