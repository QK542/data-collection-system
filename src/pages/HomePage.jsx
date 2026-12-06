import { LogOut } from 'lucide-react'
import { useAuth } from '../features/auth/useAuth'

// TEMPORARY home page: shows who is signed in and what they are allowed to do.
export function HomePage() {
  const { profile, permissions, signOut } = useAuth()

  return (
    <main className="mx-auto max-w-2xl p-6">
      <header className="flex items-center justify-between gap-4">
        <div>
          <h1 className="text-xl font-bold">مرحباً {profile.full_name ?? 'بك'}</h1>
          <p dir="ltr" className="text-start text-sm text-slate-500">
            {profile.email}
          </p>
        </div>
        <button
          type="button"
          onClick={signOut}
          className="inline-flex items-center gap-2 rounded-lg border border-slate-300 bg-white px-3 py-2 text-sm font-medium hover:bg-slate-100"
        >
          <LogOut className="size-4 rtl:-scale-x-100" aria-hidden="true" />
          <span>تسجيل الخروج</span>
        </button>
      </header>

      <section className="mt-6 rounded-xl border border-slate-200 bg-white p-4 shadow-sm">
        <h2 className="font-bold">صلاحياتك ({permissions.length})</h2>
        <ul dir="ltr" className="mt-3 grid gap-1 text-start text-sm text-slate-700 sm:grid-cols-2">
          {permissions.map((code) => (
            <li key={code} className="font-mono">
              {code}
            </li>
          ))}
        </ul>
      </section>
    </main>
  )
}