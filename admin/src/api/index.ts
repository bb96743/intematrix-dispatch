import { request } from './client'
import type {
  Assignment,
  CheckinVO,
  DispatchCandidate,
  EvidenceVO,
  LoginResult,
  OrderVO,
  PageResult,
  PartDocVO,
  PartStatsVO,
  PartVO,
  StatusLog,
  StockLogVO,
  Technician,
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

// ---------------------------------------------------------------- 派工台

export interface AssignPayload {
  technicianId: string
  assignType?: 'AUTO' | 'MANUAL'
  score?: number
  reason?: string
}

export const dispatchApi = {
  /** 待派工队列（status 支持逗号分隔多状态） */
  queue: (params: { status: string; keyword?: string; pageSize?: number }) =>
    request<PageResult<OrderVO>>({ url: '/admin/orders', params }),

  recommend: (orderId: string) =>
    request<DispatchCandidate[]>({ url: '/admin/dispatch/recommend', params: { orderId } }),

  technicians: (city?: string) =>
    request<Technician[]>({ url: '/admin/dispatch/technicians', params: { city } }),

  assign: (orderId: string, payload: AssignPayload) =>
    request<void>({ url: `/admin/dispatch/${orderId}/assign`, method: 'POST', data: payload }),

  reassign: (orderId: string, payload: AssignPayload) =>
    request<void>({ url: `/admin/dispatch/${orderId}/reassign`, method: 'POST', data: payload }),
}

// ---------------------------------------------------------------- 配件

export interface PartQueryParams {
  pageNo?: number
  pageSize?: number
  keyword?: string
  category?: string
  lowStock?: boolean
}

export interface PartDocQueryParams {
  pageNo?: number
  pageSize?: number
  docType?: string
  status?: string
  technicianId?: string
  keyword?: string
}

export interface PartDocItemPayload {
  partId: string
  qty: number
}

export interface PartDocCreatePayload {
  docType: 'PICK' | 'WRITE_OFF' | 'RETURN'
  technicianId: string
  orderId?: string
  remark?: string
  items: PartDocItemPayload[]
}

export const partApi = {
  page: (params: PartQueryParams) => request<PageResult<PartVO>>({ url: '/admin/parts', params }),

  categories: () => request<string[]>({ url: '/admin/parts/categories' }),

  save: (data: Partial<PartVO> & { id?: string }) =>
    request<PartVO>({ url: '/admin/parts', method: 'POST', data }),

  stockLogs: (partId?: string, limit = 100) =>
    request<StockLogVO[]>({
      url: partId ? `/admin/parts/${partId}/stock-logs` : '/admin/part-stock-logs',
      params: { limit },
    }),

  docs: (params: PartDocQueryParams) =>
    request<PageResult<PartDocVO>>({ url: '/admin/part-docs', params }),

  doc: (id: string) => request<PartDocVO>({ url: `/admin/part-docs/${id}` }),

  createDoc: (data: PartDocCreatePayload) =>
    request<PartDocVO>({ url: '/admin/part-docs', method: 'POST', data }),

  auditDoc: (id: string, pass: boolean, remark?: string) =>
    request<PartDocVO>({
      url: `/admin/part-docs/${id}/audit`,
      method: 'POST',
      data: { pass, remark },
    }),

  stats: () => request<PartStatsVO>({ url: '/admin/part-stats' }),

  technicians: (keyword?: string) =>
    request<Technician[]>({ url: '/admin/part-technicians', params: { keyword } }),

  techOrders: (technicianId: string) =>
    request<OrderVO[]>({ url: '/admin/part-tech-orders', params: { technicianId } }),
}
