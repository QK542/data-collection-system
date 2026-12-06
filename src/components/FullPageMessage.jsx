import { LoaderCircle } from 'lucide-react'

// A centered card for full-page states: loading, errors, disabled account.
export function FullPageMessage({ title, children, busy = false, actionLabel, onAction }) {
  return (
    <main className="flex min-h-screen items-center justify-center p-6">
      <div
        role={busy ? 'status' : undefined}
        className="w-full max-w-md rounded-xl border border-slate-200 bg-white p-6 text-center shadow-sm"
      >
        {busy && (
          <LoaderCircle
            className="mx-auto mb-3 size-8 animate-spin text-slate-500"
            aria-hidden="true"
          />
        )}
        <h1 className="text-lg font-bold">{title}</h1>
        {children && <p className="mt-2 text-slate-600">{children}</p>}
        {actionLabel && (
          <button
            type="button"
            onClick={onAction}
            className="mt-4 rounded-lg bg-slate-900 px-4 py-2 font-medium text-white hover:bg-slate-700"
          >
            {actionLabel}
          </button>
        )}
      </div>
    </main>
  )
}