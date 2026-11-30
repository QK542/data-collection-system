import { createClient } from '@supabase/supabase-js'

// Values come from .env.local (see .env.example). Only VITE_ variables reach the browser.
const supabaseUrl = import.meta.env.VITE_SUPABASE_URL
const supabasePublishableKey = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY

// Fail fast with a clear message instead of a confusing network error later.
if (!supabaseUrl || !supabasePublishableKey) {
  throw new Error(
    'Missing Supabase environment variables. Check your .env.local file.'
  )
}

// One shared client for the whole app. It uses the publishable key only.
export const supabase = createClient(supabaseUrl, supabasePublishableKey)