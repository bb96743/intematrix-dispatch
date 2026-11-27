/** 与后端 VO 对应的类型定义。Long 一律以字符串传输，避免 JS 精度丢失 */

export interface ApiResponse<T> {
  code: number
  message: string
  data: T
}

export interface PageResult<T> {
  records: T[]
  total: number
  pageNo: number
  pageSize: number
}

export interface MenuNode {
  code: string
  name: string
  path: string
  icon?: string
  sort?: number
  children?: MenuNode[]
}

export interface LoginResult {
  token: string
  tokenType: string
  expiresIn: number
  userId: string
  username: string
  realName: string
  userType: string
  roles: string[]
  permissions: string[]
  menus: MenuNode[]
}

export interface OrderVO {
  id: string
  orderNo: string
  customerName: string
  customerPhone: string
  city: string
  district: string
  address: string
  lng: number
  lat: number
  productType: string
  serviceType: string
  requireTime?: string
  remark?: string
  status: string
  statusLabel: string
  allowedNext: string[]
  technicianId?: string
  technicianName?: string
  technicianPhone?: string
  dispatchCount: number
  doorFee: number
  materialFee: number
  totalFee: number
  checkinAbnormal: number
  evidenceOk: number
  createdAt: string
  dispatchedAt?: string
  acceptedAt?: string
  departedAt?: string
  arrivedAt?: string
  finishedAt?: string
  revisitedAt?: string
}

export interface StatusLog {
  id: string
  fromStatus?: string
  toStatus: string
  operatorName?: string
  client: string
  remark?: string
  createdAt: string
}

export interface Assignment {
  id: string
  assignType: string
  fromTechId?: string
  toTechId?: string
  score?: number
  reason?: string
  operatorName?: string
  createdAt: string
}

export interface RevisitVO {
  id: string
  orderId: string
  orderNo: string
  technicianId: string
  techNo?: string
  technicianName?: string
  customerName: string
  customerPhone: string
  city?: string
  district?: string
  address?: string
  productType?: string
  serviceType?: string
  orderStatus: string
  finishedAt?: string
  planDate: string
  status: 'PENDING' | 'DONE'
  score?: number
  content?: string
  handlerId?: string
  handlerName?: string
  handledAt?: string
  createdAt: string
  dueState: 'OVERDUE' | 'TODAY' | 'FUTURE' | 'DONE'
  dueLabel: string
  complaintId?: string
}

export interface RevisitSummaryVO {
  pending: number
  overdue: number
  today: number
  doneToday: number
}

export type ComplaintStatus = 'PENDING' | 'PROCESSING' | 'RESOLVED' | 'CLOSED'

export interface ComplaintVO {
  id: string
  complaintNo: string
  revisitId?: string
  orderId?: string
  orderNo?: string
  orderStatus?: string
  technicianId?: string
  techNo?: string
  technicianName?: string
  customerName?: string
  customerPhone?: string
  address?: string
  type: string
  content: string
  status: ComplaintStatus
  handleResult?: string
  handlerId?: string
  handlerName?: string
  handledAt?: string
  source: 'MANUAL' | 'REVISIT'
  createdAt: string
  updatedAt: string
}

export interface ComplaintLog {
  id: string
  complaintId: string
  fromStatus?: string
  toStatus: ComplaintStatus
  content: string
  operatorId?: string
  operatorName: string
  createdAt: string
}

export interface ComplaintDetailVO {
  complaint: ComplaintVO
  records: ComplaintLog[]
}

export interface CheckinVO {  id: string
  orderId: string
  technicianId: string
  checkinAt: string
  lng: number
  lat: number
  accuracyM?: number
  addressText?: string
  deviationM: number
  status: string
  statusLabel: string
  abnormalReason?: string
  photoUrl?: string
  deviceId?: string
  mockLocation: number
  auditStatus: string
  auditStatusLabel: string
  auditAt?: string
  auditRemark?: string
  auditByName?: string
  createdAt: string
  orderNo?: string
  customerName?: string
  customerPhone?: string
  address?: string
  city?: string
  district?: string
  orderStatus?: string
  technicianName?: string
  techNo?: string
  blocking: boolean
  tip?: string
}

export interface OrderPhoto {
  id: string
  orderId: string
  technicianId: string
  photoType: 'BEFORE' | 'AFTER' | 'SITE'
  url: string
  watermarkText: string
  shotAt?: string
  shotLng?: number
  shotLat?: number
  createdAt: string
}

export interface OrderSignature {
  id: string
  orderId: string
  customerName: string
  imageUrl: string
  signIp?: string
  deviceId?: string
  signedAt: string
}

export interface OrderCharge {
  id: string
  orderId: string
  technicianId: string
  doorFee: number
  materialFee: number
  totalFee: number
  payMethod: 'SCAN' | 'CASH'
  payStatus: 'UNPAID' | 'PAID'
  payNo?: string
  payChannel?: string
  cashReceiver?: string
  paidAt?: string
  remark?: string
}

export interface EvidenceVO {
  orderId: string
  orderNo: string
  beforePhotos: OrderPhoto[]
  afterPhotos: OrderPhoto[]
  sitePhotos: OrderPhoto[]
  signature?: OrderSignature
  charge?: OrderCharge
  checkin?: CheckinVO
  completable: boolean
  missing: string[]
  photoCount: number
}

// ---------------------------------------------------------------- 派工台

export interface DispatchCandidate {
  technicianId: string
  techNo: string
  name: string
  phone: string
  city: string
  district: string
  currentOrders: number
  scoreValue: number
  totalScore: number
  regionScore: number
  skillScore: number
  loadScore: number
  ratingScore: number
  distanceScore: number
  distanceKm?: number
  reasons: string[]
}

export interface Technician {
  id: string
  userId?: string
  techNo: string
  name: string
  phone: string
  city: string
  district: string
  onDuty: number
  score: number
  currentOrders: number
  lastReportAt?: string
}

// ---------------------------------------------------------------- 配件

export interface PartVO {
  id: string
  partCode: string
  partName: string
  category: string
  unit: string
  price: number
  stock: number
  safetyStock: number
  lowStock: boolean
  stockValue: number
  onHand?: number
}

export interface PartDocItem {
  partId: string
  partCode?: string
  partName: string
  unit?: string
  qty: number
  price: number
  amount: number
  stock?: number
}

export interface PartDocVO {
  id: string
  docNo: string
  docType: 'PICK' | 'WRITE_OFF' | 'RETURN'
  docTypeLabel: string
  technicianId: string
  technicianName?: string
  techNo?: string
  orderId?: string
  orderNo?: string
  customerName?: string
  totalAmount: number
  status: 'PENDING' | 'APPROVED' | 'REJECTED'
  statusLabel: string
  remark?: string
  auditByName?: string
  auditAt?: string
  auditRemark?: string
  createdAt: string
  items: PartDocItem[]
}

export interface StockLogVO {
  id: string
  partId: string
  partCode?: string
  partName?: string
  unit?: string
  changeType: string
  changeTypeLabel: string
  changeQty: number
  beforeQty: number
  afterQty: number
  bizId?: string
  docNo?: string
  orderId?: string
  orderNo?: string
  remark?: string
  createdAt: string
}

export interface PartStatsVO {
  pickCount: number
  writeOffCount: number
  returnCount: number
  pendingCount: number
  monthAmount: number
  lowStockCount: number
  stockValue: number
}

// ---------------------------------------------------------------- 结算

/** DRAFT 可重算；CONFIRMED 金额锁死，只能走调整 */
export type SettlementStatus = 'DRAFT' | 'CONFIRMED'

/** NONE 未申诉；PENDING 待处理；ADJUSTED 已调整；REJECTED 已驳回 */
export type DisputeStatus = 'NONE' | 'PENDING' | 'ADJUSTED' | 'REJECTED'

export interface SettlementVO {
  id: string
  settleMonth: string
  technicianId: string
  techNo: string
  technicianName: string
  orderCount: number
  /** 计费基数合计（含材料费口径由 settlement.material_in_base 控制） */
  totalAmount: number
  commissionAmount: number
  disputeCount: number
  status: SettlementStatus
  generatedAt?: string
  updatedAt?: string
  /** 试算用：该月是否已有结算单，以及它的状态 */
  exists?: boolean
  existsStatus?: string
}

export interface SettlementItemVO {
  id: string
  settlementId: string
  /** 申诉列表用：所属结算月份 */
  settlementMonth?: string
  /** 所属结算单状态：CONFIRMED 表示金额已锁定 */
  settlementStatus?: SettlementStatus
  orderId: string
  orderNo?: string
  technicianId: string
  techNo?: string
  technicianName?: string
  projectType?: string
  finishedAt?: string
  ruleId?: string
  ruleName?: string
  baseAmount: number
  rate: number
  commissionAmount: number
  disputeFlag: number
  disputeReason?: string
  disputeStatus: DisputeStatus
  originalAmount?: number
  adjustedAmount?: number
  adjustRemark?: string
  adjustAt?: string
  createdAt?: string
}

export interface SettlementDetailVO {
  settlement: SettlementVO
  items: SettlementItemVO[]
}

/** 试算时被跳过的师傅及原因（低于门槛、无命中规则等） */
export interface PreviewSkipped {
  technicianId: string
  techNo: string
  technicianName: string
  commissionAmount: number
  reason: string
}

export interface PreviewVO {
  month: string
  technicians: SettlementVO[]
  skipped: PreviewSkipped[]
  orderCount: number
  totalAmount: number
  commissionAmount: number
}

export interface GenerateResultVO {
  month: string
  generated: SettlementVO[]
  skipped: PreviewSkipped[]
}

export interface GeneratePayload {
  month: string
  /** 不传表示整月全部师傅 */
  technicianIds?: string[]
}

export type RuleScope = 'ALL' | 'CITY' | 'TECH'
export type RuleCalcMode = 'PER_ORDER' | 'PER_ITEM'
export type RuleAmountMode = 'RATE' | 'FIXED'

export interface RuleVO {
  id: string
  ruleName: string
  scope: RuleScope
  scopeValue?: string
  /** 后端翻译好的范围展示名：师傅姓名 / 城市名 / 全部师傅 */
  scopeLabel?: string
  calcMode: RuleCalcMode
  /** PER_ITEM 时的服务项目，等于 product_type + service_type 拼接 */
  projectType?: string
  amountMode: RuleAmountMode
  rate?: number
  fixedAmount?: number
  effectiveFrom: string
  effectiveTo?: string
  priority: number
  enabled: number
  /** 启用且在生效期内 */
  effective: boolean
  createdAt?: string
  updatedAt?: string
}

export interface RuleSavePayload {
  ruleName: string
  scope: RuleScope
  scopeValue?: string
  calcMode: RuleCalcMode
  projectType?: string
  amountMode: RuleAmountMode
  rate?: number
  fixedAmount?: number
  effectiveFrom: string
  effectiveTo?: string
  priority?: number
  enabled?: number
}

// ---------------------------------------------------------------- 统计看板

export interface StatsOverviewVO {
  todayOrders: number
  waitDispatch: number
  inProgress: number
  completedToday: number
  abnormalCheckins: number
  monthIncome: number
  monthFinished: number
  pendingRevisits: number
  pendingComplaints: number
}

export interface TrendPointVO {
  date: string
  created: number
  finished: number
}

export interface TrendVO {
  points: TrendPointVO[]
  createdTotal: number
  finishedTotal: number
  days: number
}

export interface TechRankVO {
  rank: number
  technicianId: string
  techNo: string
  name: string
  city: string
  finishedCount: number
  /** 无准时样本时后端返回 null（字段可能缺失） */
  onTimeRate?: number | null
  onTimeCount: number
  onTimeBase: number
  score: number
  income: number
}

export interface CityIncomeVO {
  city: string
  orderCount: number
  amount: number
}

export interface IncomeStructureVO {
  doorFee: number
  materialFee: number
  totalAmount: number
  orderCount: number
  avgAmount: number
  cities: CityIncomeVO[]
}

// ---------------------------------------------------------------- 师傅管理

export interface SkillItemVO {
  skillCode: string
  skillName: string
  level?: number | null
}

export interface TechnicianRowVO {
  id: string
  userId?: string
  techNo: string
  name: string
  phone: string
  city: string
  district: string
  onDuty: number
  score: number
  currentOrders: number
  settleMode: string
  /** 1 启用 0 停用，null 表示未绑定账号 */
  accountStatus?: number | null
  lastReportAt?: string
  skills: SkillItemVO[]
}

export interface CityOptionVO {
  city: string
  districts: string[]
}

export interface TechnicianOptionsVO {
  skills: SkillItemVO[]
  cities: CityOptionVO[]
  settleModes: string[]
}

export interface TechnicianSavePayload {
  techNo?: string
  name: string
  phone: string
  city: string
  district: string
  onDuty?: number
  settleMode?: string
  skillCodes?: string[]
  password?: string
  accountStatus?: number
}

// ---------------------------------------------------------------- 系统管理

export interface AdminUserRoleVO {
  userId: string
  roleId: string
  roleCode: string
  roleName: string
}

export interface AdminUserVO {
  id: string
  username: string
  realName: string
  phone?: string
  userType: string
  /** 1 启用 0 停用 */
  status: number
  lastLoginAt?: string
  createdAt?: string
  roles: AdminUserRoleVO[]
}

export interface AdminUserSavePayload {
  username?: string
  realName: string
  phone?: string
  password?: string
  status?: number
  roleIds: string[]
}

export interface RoleVO {
  id: string
  roleCode: string
  roleName: string
  remark?: string
  userCount: number
  permCount: number
}

export interface RoleSavePayload {
  roleCode?: string
  roleName: string
  remark?: string
}

export interface PermissionNodeVO {
  id: string
  parentId: string
  permCode: string
  permName: string
  /** DIR 目录 / MENU 菜单 / BUTTON 按钮 */
  permType: 'DIR' | 'MENU' | 'BUTTON'
  path?: string
  icon?: string
  sort: number
  children?: PermissionNodeVO[]
}

export interface ConfigItemVO {
  id: string
  configKey: string
  configValue: string
  remark?: string
  updatedAt?: string
}
