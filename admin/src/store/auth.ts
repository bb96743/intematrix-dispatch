import { PROFILE_KEY, TOKEN_KEY } from '../api/client'
import type { LoginResult } from '../types'

export function saveSession(result: LoginResult) {
  localStorage.setItem(TOKEN_KEY, result.token)
  localStorage.setItem(PROFILE_KEY, JSON.stringify(result))
}

export function clearSession() {
  localStorage.removeItem(TOKEN_KEY)
  localStorage.removeItem(PROFILE_KEY)
}

export function getProfile(): LoginResult | null {
  const raw = localStorage.getItem(PROFILE_KEY)
  if (!raw) return null
  try {
    return JSON.parse(raw) as LoginResult
  } catch {
    return null
  }
}

export function isLoggedIn() {
  return Boolean(localStorage.getItem(TOKEN_KEY))
}

/** 权限判断：按钮级控制用，后端仍会二次校验 */
export function hasPermission(code: string) {
  const profile = getProfile()
  return Boolean(profile?.permissions?.includes(code))
}
