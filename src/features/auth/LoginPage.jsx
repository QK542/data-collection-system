import { useState } from 'react'
import { useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { z } from 'zod'
import { Navigate, useLocation } from 'react-router'
import { LoaderCircle, LogIn } from 'lucide-react'
import { useAuth } from './useAuth'

const loginSchema = z.object({
  email: z
    .string()
    .trim()
    .min(1, 'البريد الإلكتروني مطلوب')
    .email('صيغة البريد الإلكتروني غير صحيحة'),
  password: z.string().min(1, 'كلمة المرور مطلوبة'),
})

export function LoginPage() {
  const { session, signIn } = useAuth()
  const location = useLocation()
  const [serverError, setServerError] = useState('')

  const {
    register,
    handleSubmit,
    formState: { errors, isSubmitting },
  } = useForm({
    resolver: zodResolver(loginSchema),
    defaultValues: { email: '', password: '' },
  })

  // After signing in: the page the user wanted, or the home page.
  const redirectTo = location.state?.from?.pathname ?? '/'

  // Already signed in: skip the login page.
  if (session) {
    return <Navigate to={redirectTo} replace />
  }

  async function onSubmit(values) {
    setServerError('')
    const { error } = await signIn(values.email, values.password)
    if (error) {
      // One generic message: never reveal whether the email exists.
      setServerError('البريد الإلكتروني أو كلمة المرور غير صحيحة.')
    }
    // On success the session changes and this page redirects by itself.
  }

  return (
    <main className="flex min-h-screen items-center justify-center p-6">
      <div className="w-full max-w-sm rounded-xl border border-slate-200 bg-white p-6 shadow-sm">
        <h1 className="text-center text-xl font-bold">نظام جمع البيانات</h1>
        <p className="mt-1 text-center text-sm text-slate-500">سجّل الدخول للمتابعة</p>

        <form onSubmit={handleSubmit(onSubmit)} noValidate className="mt-6 space-y-4">
          <div>
            <label htmlFor="email" className="mb-1 block text-sm font-medium">
              البريد الإلكتروني
            </label>
            <input
              id="email"
              type="email"
              dir="ltr"
              autoComplete="username"
              aria-invalid={errors.email ? 'true' : 'false'}
              aria-describedby={errors.email ? 'email-error' : undefined}
              className="w-full rounded-lg border border-slate-300 px-3 py-2 text-start focus:border-slate-900 focus:ring-2 focus:ring-slate-900/20 focus:outline-none"
              {...register('email')}
            />
            {errors.email && (
              <p id="email-error" role="alert" className="mt-1 text-sm text-red-600">
                {errors.email.message}
              </p>
            )}
          </div>

          <div>
            <label htmlFor="password" className="mb-1 block text-sm font-medium">
              كلمة المرور
            </label>
            <input
              id="password"
              type="password"
              dir="ltr"
              autoComplete="current-password"
              aria-invalid={errors.password ? 'true' : 'false'}
              aria-describedby={errors.password ? 'password-error' : undefined}
              className="w-full rounded-lg border border-slate-300 px-3 py-2 text-start focus:border-slate-900 focus:ring-2 focus:ring-slate-900/20 focus:outline-none"
              {...register('password')}
            />
            {errors.password && (
              <p id="password-error" role="alert" className="mt-1 text-sm text-red-600">
                {errors.password.message}
              </p>
            )}
          </div>

          {serverError && (
            <p role="alert" className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">
              {serverError}
            </p>
          )}

          <button
            type="submit"
            disabled={isSubmitting}
            className="flex w-full items-center justify-center gap-2 rounded-lg bg-slate-900 px-4 py-2 font-medium text-white hover:bg-slate-700 disabled:cursor-not-allowed disabled:opacity-60"
          >
            {isSubmitting ? (
              <LoaderCircle className="size-4 animate-spin" aria-hidden="true" />
            ) : (
              <LogIn className="size-4 rtl:-scale-x-100" aria-hidden="true" />
            )}
            <span>تسجيل الدخول</span>
          </button>
        </form>

        <p className="mt-4 text-center text-xs text-slate-500">
          نسيت كلمة المرور؟ تواصل مع مدير النظام.
        </p>
      </div>
    </main>
  )
}