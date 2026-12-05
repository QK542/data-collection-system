import { ArrowLeft, ShieldCheck } from 'lucide-react'

// TEMPORARY page: verifies Tailwind, the Arabic font, and RTL. Replaced in step 5.5.
function App() {
  return (
    <main className="mx-auto flex min-h-screen max-w-xl flex-col justify-center gap-6 p-6">
      <div className="flex items-center gap-3">
        <ShieldCheck className="size-8 text-emerald-600" aria-hidden="true" />
        <h1 className="text-2xl font-bold">نظام جمع البيانات</h1>
      </div>

      <p className="text-slate-600">
        هذه صفحة اختبار مؤقتة للتأكد من أن الخط العربي والاتجاه من اليمين إلى
        اليسار وأدوات التنسيق تعمل.
      </p>

      <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-sm">
        <p className="text-start">هذا السطر يبدأ من جهة البداية (start).</p>
        <p className="mt-2 text-end">وهذا السطر يحاذي جهة النهاية (end).</p>
        <p dir="ltr" className="mt-2 text-start font-mono">
          Latin text: 0123456789
        </p>
      </div>

      <button
        type="button"
        className="inline-flex w-fit items-center gap-2 rounded-lg bg-slate-900 px-4 py-2 font-medium text-white hover:bg-slate-700"
      >
        <span>متابعة</span>
        <ArrowLeft className="size-4" aria-hidden="true" />
      </button>
    </main>
  )
}

export default App