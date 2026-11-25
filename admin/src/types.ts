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
