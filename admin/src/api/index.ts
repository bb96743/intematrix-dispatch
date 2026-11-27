import client, { request } from './client'
import type {
  AdminUserSavePayload,
  AdminUserVO,
  Assignment,
  CheckinVO,
  ConfigItemVO,
  ComplaintDetailVO,
  ComplaintVO,
  DispatchCandidate,
  EvidenceVO,
  GeneratePayload,
  GenerateResultVO,
  IncomeStructureVO,
  LoginResult,
  OrderVO,
  PageResult,
  PartDocVO,
  PartStatsVO,
  PartVO,
  PermissionNodeVO,
  PreviewVO,
  RevisitSummaryVO,
  RevisitVO,
  RoleSavePayload,
  RoleVO,
  RuleSavePayload,
  RuleVO,
  SettlementDetailVO,
  SettlementItemVO,
  SettlementVO,
  StatsOverviewVO,
  StatusLog,
  StockLogVO,
  TechRankVO,
  Technician,
  TechnicianOptionsVO,
  TechnicianRowVO,
  TechnicianSavePayload,
  TrendVO,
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

  /** 修改自己的密码，成功后当前 token 立即失效 */
  changePassword: (oldPassword: string, newPassword: string) =>
    request<void>({
      url: '/auth/password',
      method: 'POST',
      data: { oldPassword, newPassword },
    }),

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

// ---------------------------------------------------------------- 回访与投诉

export interface RevisitQuery {
  pageNo?: number
  pageSize?: number
  status?: string
  technicianId?: string
  keyword?: string
  due?: string
  startDate?: string
  endDate?: string
}

export interface ComplaintQuery {
  pageNo?: number
  pageSize?: number
  status?: string
  type?: string
  technicianId?: string
  keyword?: string
  startDate?: string
  endDate?: string
}

export const revisitApi = {
  page: (params: RevisitQuery) => request<PageResult<RevisitVO>>({ url: '/admin/revisits', params }),
  summary: () => request<RevisitSummaryVO>({ url: '/admin/revisits/summary' }),
  submit: (id: string, data: { score: number; content: string }) =>
    request<void>({ url: `/admin/revisits/${id}/submit`, method: 'POST', data }),
  toComplaint: (id: string, data: { type: string; content: string }) =>
    request<ComplaintVO>({ url: `/admin/revisits/${id}/to-complaint`, method: 'POST', data }),
  backfill: () => request<{ created: number }>({ url: '/admin/revisits/backfill', method: 'POST' }),
}

export const complaintApi = {
  page: (params: ComplaintQuery) => request<PageResult<ComplaintVO>>({ url: '/admin/complaints', params }),
  summary: () => request<Record<string, number>>({ url: '/admin/complaints/summary' }),
  detail: (id: string) => request<ComplaintDetailVO>({ url: `/admin/complaints/${id}` }),
  create: (data: { orderNo: string; type: string; content: string }) =>
    request<ComplaintVO>({ url: '/admin/complaints', method: 'POST', data }),
  handle: (id: string, targetStatus: string, note?: string) =>
    request<ComplaintDetailVO>({
      url: `/admin/complaints/${id}/handle`,
      method: 'POST',
      data: { targetStatus, note },
    }),
}

// ---------------------------------------------------------------- 结算

export interface SettlementQuery {
  pageNo?: number
  pageSize?: number
  month?: string
  technicianId?: string
  status?: string
}

export interface AdjustPayload {
  amount: number
  remark?: string
}

export const settleApi = {
  page: (params: SettlementQuery) =>
    request<PageResult<SettlementVO>>({ url: '/admin/settlements', params }),

  detail: (id: string) => request<SettlementDetailVO>({ url: `/admin/settlements/${id}` }),

  /** 试算：只读，不落库。可反复调用，用来核对生成本月要发多少钱 */
  preview: (month: string) =>
    request<PreviewVO>({ url: '/admin/settlements/preview', method: 'POST', params: { month } }),

  /** 生成：已有 DRAFT 会整单重算（version+1），已 CONFIRMED 的跳过 */
  generate: (data: GeneratePayload) =>
    request<GenerateResultVO>({ url: '/admin/settlements/generate', method: 'POST', data }),

  confirm: (id: string) =>
    request<SettlementVO>({ url: `/admin/settlements/${id}/confirm`, method: 'POST' }),

  /** 调整单条明细金额；结算单头合计会自动重算 */
  adjust: (itemId: string, data: AdjustPayload) =>
    request<SettlementItemVO>({
      url: `/admin/settlement-items/${itemId}/adjust`,
      method: 'POST',
      data,
    }),

  /** 驳回申诉：金额不动，只留理由；师傅端会看到「已驳回 + 原因」 */
  rejectDispute: (itemId: string, reason: string) =>
    request<SettlementItemVO>({
      url: `/admin/settlement-items/${itemId}/reject`,
      method: 'POST',
      data: { reason },
    }),

  /** 申诉列表：status 不传默认只看待处理，传 ALL 看全部 */
  disputes: (month?: string, status?: string) =>
    request<SettlementItemVO[]>({ url: '/admin/settlement-disputes', params: { month, status } }),

  rules: () => request<RuleVO[]>({ url: '/admin/commission-rules' }),

  saveRule: (data: RuleSavePayload) =>
    request<RuleVO>({ url: '/admin/commission-rules', method: 'POST', data }),

  toggleRule: (id: string, enabled: boolean) =>
    request<RuleVO>({
      url: `/admin/commission-rules/${id}/toggle`,
      method: 'POST',
      params: { enabled: enabled ? 1 : 0 },
    }),

  /** 导出 Excel：二进制下载，不走统一 JSON 拆包 */
  exportExcel: async (month: string) => {
    const res = await client.get('/admin/settlements/export', {
      params: { month },
      responseType: 'blob',
    })
    const disposition = String(res.headers['content-disposition'] ?? '')
    const matched = /filename\*=UTF-8''([^;]+)/i.exec(disposition)
    const filename = matched ? decodeURIComponent(matched[1]) : `结算单_${month}.xlsx`
    const url = URL.createObjectURL(res.data as Blob)
    const a = document.createElement('a')
    a.href = url
    a.download = filename
    a.click()
    URL.revokeObjectURL(url)
    return filename
  },
}

// ---------------------------------------------------------------- 统计看板

export const statsApi = {
  overview: () => request<StatsOverviewVO>({ url: '/admin/stats/overview' }),

  /** 近 N 天工单量趋势，缺失日期后端已补零 */
  trend: (days = 30) => request<TrendVO>({ url: '/admin/stats/order-trend', params: { days } }),

  /** 师傅排行；month 不传默认本月 */
  rank: (month?: string, top = 10) =>
    request<TechRankVO[]>({ url: '/admin/stats/technician-rank', params: { month, top } }),

  /** 收入结构：费用构成 + 城市分布 */
  income: (month?: string) =>
    request<IncomeStructureVO>({ url: '/admin/stats/income-structure', params: { month } }),
}

// ---------------------------------------------------------------- 师傅管理

export const techApi = {
  page: (params: {
    pageNo?: number
    pageSize?: number
    city?: string
    district?: string
    onDuty?: number
    accountStatus?: number
    skillCode?: string
    keyword?: string
  }) => request<PageResult<TechnicianRowVO>>({ url: '/admin/technicians', params }),

  /** 技能字典 + 城市区域 + 结算方式 */
  options: () => request<TechnicianOptionsVO>({ url: '/admin/technicians/options' }),

  detail: (id: string) => request<TechnicianRowVO>({ url: `/admin/technicians/${id}` }),

  /** 新增：不传 techNo 时后端按 T+序号自动生成，同时创建师傅端账号 */
  create: (data: TechnicianSavePayload) =>
    request<TechnicianRowVO>({ url: '/admin/technicians', method: 'POST', data }),

  update: (id: string, data: TechnicianSavePayload) =>
    request<TechnicianRowVO>({ url: `/admin/technicians/${id}`, method: 'PUT', data }),

  toggleDuty: (id: string, onDuty: number) =>
    request<TechnicianRowVO>({
      url: `/admin/technicians/${id}/duty`,
      method: 'POST',
      params: { onDuty },
    }),

  /** 不传密码则重置为 Tech@123 */
  resetPassword: (id: string, password?: string) =>
    request<void>({
      url: `/admin/technicians/${id}/reset-password`,
      method: 'POST',
      data: password ? { password } : {},
    }),
}

// ---------------------------------------------------------------- 系统管理

export const systemApi = {
  users: (params: {
    pageNo?: number
    pageSize?: number
    keyword?: string
    status?: number
    roleId?: string
  }) => request<PageResult<AdminUserVO>>({ url: '/admin/users', params }),

  createUser: (data: AdminUserSavePayload) =>
    request<AdminUserVO>({ url: '/admin/users', method: 'POST', data }),

  updateUser: (id: string, data: AdminUserSavePayload) =>
    request<AdminUserVO>({ url: `/admin/users/${id}`, method: 'PUT', data }),

  toggleUserStatus: (id: string, status: number) =>
    request<AdminUserVO>({
      url: `/admin/users/${id}/status`,
      method: 'POST',
      params: { status },
    }),

  /** 不传密码则重置为 Admin@123 */
  resetUserPassword: (id: string, password?: string) =>
    request<void>({
      url: `/admin/users/${id}/reset-password`,
      method: 'POST',
      data: password ? { password } : {},
    }),

  roles: () => request<RoleVO[]>({ url: '/admin/roles' }),

  createRole: (data: RoleSavePayload) =>
    request<RoleVO>({ url: '/admin/roles', method: 'POST', data }),

  updateRole: (id: string, data: RoleSavePayload) =>
    request<RoleVO>({ url: `/admin/roles/${id}`, method: 'PUT', data }),

  deleteRole: (id: string) => request<void>({ url: `/admin/roles/${id}`, method: 'DELETE' }),

  rolePermissions: (id: string) => request<string[]>({ url: `/admin/roles/${id}/permissions` }),

  saveRolePermissions: (id: string, permissionIds: string[]) =>
    request<void>({
      url: `/admin/roles/${id}/permissions`,
      method: 'PUT',
      data: { permissionIds },
    }),

  permissionTree: () => request<PermissionNodeVO[]>({ url: '/admin/permissions/tree' }),

  configs: () => request<ConfigItemVO[]>({ url: '/admin/configs' }),

  saveConfigs: (items: { configKey: string; configValue: string }[]) =>
    request<void>({ url: '/admin/configs', method: 'PUT', data: items }),
}
