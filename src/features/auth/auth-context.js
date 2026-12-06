import { createContext } from 'react'

// The shared auth state. Components read it through the useAuth() hook.
export const AuthContext = createContext(null)