import axios, { AxiosError } from 'axios'
import { message } from 'antd'
import type { ApiResponse } from '../types'

export const TOKEN_KEY = 'dispatch_token'
export const PROFILE_KEY = 'dispatch_profile'

const client = axios.create({
  baseURL: '/api',
  timeout: 20000,
})

client.interceptors.request.use((config) => {
  const token = localStorage.getItem(TOKEN_KEY)
  if (token) {
    config.headers.Authorization = `Bearer ${token}`
  }
  return config
})

/** 统一拆包：业务码非 0 一律抛错，调用方只处理成功分支 */
client.interceptors.response.use(
  (response) => {
    const body = response.data as ApiResponse<unknown>
    if (body && typeof body.code === 'number' && body.code !== 0) {
      if (body.code === 2001 || body.code === 2002) {
        handleUnauthorized()
      }
      return Promise.reject(new Error(body.message || '请求失败'))
    }
    return response
  },
  (error: AxiosError<ApiResponse<unknown>>) => {
    const status = error.response?.status
    if (status === 401 || status === 403) {
      handleUnauthorized()
      return Promise.reject(new Error(error.response?.data?.message || '登录已失效，请重新登录'))
    }
    const msg = error.response?.data?.message || error.message || '网络异常，请稍后再试'
    return Promise.reject(new Error(msg))
  },
)

let redirecting = false
function handleUnauthorized() {
  if (redirecting) return
  redirecting = true
  localStorage.removeItem(TOKEN_KEY)
  localStorage.removeItem(PROFILE_KEY)
  message.warning('登录已失效，请重新登录')
  setTimeout(() => {
    window.location.hash = '#/login'
    redirecting = false
  }, 600)
}

/** 抛出统一格式的业务错误，页面用 try/catch 接 */
export async function request<T>(config: Parameters<typeof client.request>[0]): Promise<T> {
  const res = await client.request<ApiResponse<T>>(config)
  return res.data.data
}

export default client
