import { request } from './client'
import type {
  Assignment,
  CheckinVO,
  EvidenceVO,
  LoginResult,
  OrderVO,
  PageResult,
  StatusLog,
} from '../types'

// ---------------------------------------------------------------- 认证

export const authApi = {
  login: (username: string, password: string) =>
    request<LoginResult>({
      url: '/auth/admin/login',
      method: 'POST',
      data: { username, password },
    }),

  logout: () => request<void>({ url: '/auth/logout', method: 'POST' }),

  me: () =>
    request<{ userId: string; username: string; realName: string; permissions: string[] }>({
      url: '/auth/me',
    }),
}

// ---------------------------------------------------------------- 工单

export interface OrderQuery {
  pageNo?: number
  pageSize?: number
  status?: string
  city?: string
  district?: string
  keyword?: string
  technicianId?: string
  startDate?: string
  endDate?: string
}

export const orderApi = {
  page: (params: OrderQuery) => request<PageResult<OrderVO>>({ url: '/admin/orders', params }),

  detail: (id: string) => request<OrderVO>({ url: `/admin/orders/${id}` }),

  timeline: (id: string) =>
    request<{ statusLogs: StatusLog[]; assignments: Assignment[] }>({
      url: `/admin/orders/${id}/timeline`,
    }),

  /** 留证总览：照片、签名、收费、打卡，以及完工还缺什么 */
  evidence: (id: string) => request<EvidenceVO>({ url: `/admin/orders/${id}/evidence` }),
}

// ---------------------------------------------------------------- 打卡

export interface CheckinQuery {
  pageNo?: number
  pageSize?: number
  status?: string
  auditStatus?: string
  city?: string
  keyword?: string
  startDate?: string
  endDate?: string
}

export const checkinApi = {
  page: (params: CheckinQuery) => request<PageResult<CheckinVO>>({ url: '/admin/checkins', params }),

  audit: (id: string, pass: boolean, remark?: string) =>
    request<void>({
      url: `/admin/checkins/${id}/audit`,
      method: 'POST',
      data: { pass, remark },
    }),
}
