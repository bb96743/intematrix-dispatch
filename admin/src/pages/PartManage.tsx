import { useCallback, useEffect, useMemo, useState } from 'react'
import {
  Alert,
  Badge,
  Button,
  Card,
  Col,
  Descriptions,
  Divider,
  Drawer,
  Empty,
  Form,
  Input,
  InputNumber,
  Modal,
  Radio,
  Row,
  Segmented,
  Select,
  Space,
  Table,
  Tabs,
  Tag,
  Typography,
  message,
} from 'antd'
import type { ColumnsType } from 'antd/es/table'
import {
  AuditOutlined,
  EditOutlined,
  HistoryOutlined,
  MinusCircleOutlined,
  PlusOutlined,
  ReloadOutlined,
  SearchOutlined,
  ToolOutlined,
} from '@ant-design/icons'
import dayjs from 'dayjs'
import { partApi } from '../api'
import type { PartDocVO, PartStatsVO, PartVO, StockLogVO, Technician } from '../types'

const { Text } = Typography

const DOC_META: Record<string, { color: string; label: string; effect: string }> = {
  PICK: { color: 'blue', label: '领用', effect: '审核通过后仓库出库，库存减少' },
  WRITE_OFF: { color: 'purple', label: '核销', effect: '审核通过后归集到工单材料费，仓库总量不变' },
  RETURN: { color: 'green', label: '退库', effect: '审核通过后仓库入库，库存增加' },
}

const STATUS_META: Record<string, { badge: 'processing' | 'success' | 'error'; label: string }> = {
  PENDING: { badge: 'processing', label: '待审核' },
  APPROVED: { badge: 'success', label: '已通过' },
  REJECTED: { badge: 'error', label: '已驳回' },
}

const CATEGORIES = ['滤芯', '管件', '龙头', '其他']

interface DocFormValues {
  docType: 'PICK' | 'WRITE_OFF' | 'RETURN'
  technicianId: string
  orderId?: string
  remark?: string
  items: { partId?: string; qty?: number }[]
}

export default function PartManage() {
  const [tab, setTab] = useState('ledger')
  const [stats, setStats] = useState<PartStatsVO | null>(null)

  // ---------------- 台账
  const [parts, setParts] = useState<PartVO[]>([])
  /** 下拉选择用的全量配件，与表格分页数据分开，避免污染台账分页 */
  const [allParts, setAllParts] = useState<PartVO[]>([])
  const [partTotal, setPartTotal] = useState(0)
  const [partLoading, setPartLoading] = useState(false)
  const [partPage, setPartPage] = useState(1)
  const [partSize, setPartSize] = useState(10)
  const [partKeyword, setPartKeyword] = useState('')
  const [category, setCategory] = useState<string | undefined>()
  const [lowOnly, setLowOnly] = useState(false)
  const [categories, setCategories] = useState<string[]>(CATEGORIES)

  const [partModal, setPartModal] = useState(false)
  const [editing, setEditing] = useState<PartVO | null>(null)
  const [partForm] = Form.useForm()
  const [partSaving, setPartSaving] = useState(false)

  const [logDrawer, setLogDrawer] = useState(false)
  const [logPart, setLogPart] = useState<PartVO | null>(null)
  const [logs, setLogs] = useState<StockLogVO[]>([])
  const [logLoading, setLogLoading] = useState(false)

  // ---------------- 三单
  const [docs, setDocs] = useState<PartDocVO[]>([])
  const [docTotal, setDocTotal] = useState(0)
  const [docLoading, setDocLoading] = useState(false)
  const [docPage, setDocPage] = useState(1)
  const [docSize, setDocSize] = useState(10)
  const [docType, setDocType] = useState('ALL')
  const [docStatus, setDocStatus] = useState<string | undefined>()
  const [docTechId, setDocTechId] = useState<string | undefined>()
  const [docKeyword, setDocKeyword] = useState('')
  const [techs, setTechs] = useState<Technician[]>([])

  const [createOpen, setCreateOpen] = useState(false)
  const [docForm] = Form.useForm<DocFormValues>()
  const [docSaving, setDocSaving] = useState(false)
  const [techOrders, setTechOrders] = useState<{ value: string; label: string }[]>([])

  const [detail, setDetail] = useState<PartDocVO | null>(null)
  const [detailOpen, setDetailOpen] = useState(false)
  const [auditTarget, setAuditTarget] = useState<PartDocVO | null>(null)
  const [auditPass, setAuditPass] = useState(true)
  const [auditRemark, setAuditRemark] = useState('')
  const [auditing, setAuditing] = useState(false)

  const docTypeWatch = Form.useWatch('docType', docForm)
  const techWatch = Form.useWatch('technicianId', docForm)
  const itemsWatch = Form.useWatch('items', docForm)

  const partMap = useMemo(() => new Map(allParts.map((p) => [p.id, p])), [allParts])

  // ================================================================ 数据加载

  const loadStats = useCallback(async () => {
    try {
      setStats(await partApi.stats())
    } catch (e) {
      message.error((e as Error).message)
    }
  }, [])

  const loadParts = useCallback(async () => {
    setPartLoading(true)
    try {
      const res = await partApi.page({
        pageNo: partPage,
        pageSize: partSize,
        keyword: partKeyword.trim() || undefined,
        category,
        lowStock: lowOnly || undefined,
      })
      setParts(res.records)
      setPartTotal(res.total)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setPartLoading(false)
    }
  }, [partPage, partSize, partKeyword, category, lowOnly])

  const loadAllParts = useCallback(async () => {
    try {
      const res = await partApi.page({ pageNo: 1, pageSize: 200 })
      setAllParts(res.records)
    } catch {
      // 下拉数据失败不阻塞主流程
    }
  }, [])

  const loadDocs = useCallback(async () => {
    setDocLoading(true)
    try {
      const res = await partApi.docs({
        pageNo: docPage,
        pageSize: docSize,
        docType: docType === 'ALL' ? undefined : docType,
        status: docStatus,
        technicianId: docTechId,
        keyword: docKeyword.trim() || undefined,
      })
      setDocs(res.records)
      setDocTotal(res.total)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setDocLoading(false)
    }
  }, [docPage, docSize, docType, docStatus, docTechId, docKeyword])

  const loadLogs = useCallback(async (partId?: string) => {
    setLogLoading(true)
    try {
      setLogs(await partApi.stockLogs(partId, 100))
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setLogLoading(false)
    }
  }, [])

  useEffect(() => {
    void loadParts()
  }, [loadParts])

  useEffect(() => {
    void loadDocs()
  }, [loadDocs])

  useEffect(() => {
    void loadStats()
    void loadAllParts()
    Promise.all([partApi.technicians(), partApi.categories()])
      .then(([t, c]) => {
        setTechs(t)
        if (c.length) setCategories(c)
      })
      .catch((e: Error) => message.error(e.message))
  }, [loadStats, loadAllParts])

  useEffect(() => {
    if (!techWatch) {
      setTechOrders([])
      return
    }
    partApi
      .techOrders(techWatch)
      .then((orders) =>
        setTechOrders(
          orders.map((o) => ({
            value: o.id,
            label: `${o.orderNo} · ${o.customerName} · ${o.productType}${o.serviceType}（${o.statusLabel}）`,
          })),
        ),
      )
      .catch(() => setTechOrders([]))
  }, [techWatch])

  // ================================================================ 台账操作

  const openPartModal = (row?: PartVO) => {
    setEditing(row ?? null)
    setPartModal(true)
    partForm.setFieldsValue(
      row
        ? {
            partCode: row.partCode,
            partName: row.partName,
            category: row.category,
            unit: row.unit,
            price: Number(row.price),
            safetyStock: row.safetyStock,
          }
        : { unit: '个', price: 0, stock: 0, safetyStock: 0, category: '滤芯' },
    )
  }

  const savePart = async () => {
    try {
      const values = await partForm.validateFields()
      setPartSaving(true)
      await partApi.save({ ...values, id: editing?.id })
      message.success(editing ? '配件已更新' : '配件已新增')
      setPartModal(false)
      void loadParts()
      void loadAllParts()
      void loadStats()
    } catch (e) {
      if (e instanceof Error) message.error(e.message)
    } finally {
      setPartSaving(false)
    }
  }

  const openLogs = (row?: PartVO) => {
    setLogPart(row ?? null)
    setLogDrawer(true)
    void loadLogs(row?.id)
  }

  // ================================================================ 三单操作

  const openCreate = () => {
    docForm.resetFields()
    docForm.setFieldsValue({ docType: 'PICK', items: [{ qty: 1 }] } as never)
    setCreateOpen(true)
  }

  const submitDoc = async () => {
    try {
      const values = await docForm.validateFields()
      const items = (values.items ?? [])
        .filter((it) => it.partId && it.qty)
        .map((it) => ({ partId: it.partId as string, qty: Number(it.qty) }))
      if (items.length === 0) {
        message.warning('请至少添加一条配件明细')
        return
      }
      setDocSaving(true)
      const doc = await partApi.createDoc({
        docType: values.docType,
        technicianId: values.technicianId,
        orderId: values.docType === 'WRITE_OFF' ? values.orderId : undefined,
        remark: values.remark,
        items,
      })
      message.success(`单据 ${doc.docNo} 已提交，待审核`)
      setCreateOpen(false)
      setDocStatus('PENDING')
      setDocPage(1)
      void loadDocs()
      void loadStats()
    } catch (e) {
      if (e instanceof Error) message.error(e.message)
    } finally {
      setDocSaving(false)
    }
  }

  const openAudit = (row: PartDocVO) => {
    setAuditTarget(row)
    setAuditPass(true)
    setAuditRemark('')
  }

  const submitAudit = async () => {
    if (!auditTarget) return
    if (!auditPass && !auditRemark.trim()) {
      message.warning('驳回必须填写原因，师傅端会直接看到')
      return
    }
    setAuditing(true)
    try {
      await partApi.auditDoc(auditTarget.id, auditPass, auditRemark.trim() || undefined)
      message.success(auditPass ? '已通过，库存与工单材料费已按单落账' : '已驳回，库存与金额未变动')
      setAuditTarget(null)
      void loadDocs()
      void loadParts()
      void loadAllParts()
      void loadStats()
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setAuditing(false)
    }
  }

  // ================================================================ 渲染：统计

  const statCards = [
    { label: '待审单据', value: stats?.pendingCount ?? 0, suffix: '单', color: '#d46b08' },
    {
      label: '本月三单金额',
      value: `¥${Number(stats?.monthAmount ?? 0).toFixed(2)}`,
      suffix: '',
      color: '#1f6feb',
    },
    { label: '低库存配件', value: stats?.lowStockCount ?? 0, suffix: '项', color: '#d4380d' },
    {
      label: '库存总额',
      value: `¥${Number(stats?.stockValue ?? 0).toFixed(0)}`,
      suffix: '',
      color: '#1c2434',
    },
    {
      label: '领用 / 核销 / 退库',
      value: `${stats?.pickCount ?? 0} / ${stats?.writeOffCount ?? 0} / ${stats?.returnCount ?? 0}`,
      suffix: '',
      color: '#43506b',
    },
  ]

  // ================================================================ 渲染：台账

  const partColumns: ColumnsType<PartVO> = [
    {
      title: '配件编码',
      dataIndex: 'partCode',
      width: 118,
      render: (v: string) => <span className="mono">{v}</span>,
    },
    { title: '名称', dataIndex: 'partName', ellipsis: true },
    {
      title: '分类',
      dataIndex: 'category',
      width: 84,
      render: (v: string) => <Tag bordered={false}>{v}</Tag>,
    },
    {
      title: '单价',
      dataIndex: 'price',
      width: 88,
      align: 'right',
      render: (v: number) => <span className="mono">¥{Number(v).toFixed(2)}</span>,
    },
    {
      title: '库存',
      dataIndex: 'stock',
      width: 96,
      align: 'right',
      render: (v: number, r) => (
        <span className={`stock-pill ${r.lowStock ? 'stock-pill--low' : 'stock-pill--ok'}`}>
          {v} {r.unit}
        </span>
      ),
    },
    {
      title: '安全库存',
      dataIndex: 'safetyStock',
      width: 88,
      align: 'right',
      render: (v: number) => <span className="mono text-muted">{v}</span>,
    },
    {
      title: '库存金额',
      dataIndex: 'stockValue',
      width: 100,
      align: 'right',
      render: (v: number) => <span className="mono text-muted">¥{Number(v).toFixed(0)}</span>,
    },
    {
      title: '状态',
      width: 88,
      render: (_, r) =>
        r.lowStock ? (
          <Tag color="error" bordered={false}>
            需补货
          </Tag>
        ) : (
          <Tag color="success" bordered={false}>
            正常
          </Tag>
        ),
    },
    {
      title: '操作',
      width: 130,
      fixed: 'right',
      render: (_, r) => (
        <Space size={0}>
          <Button type="link" size="small" icon={<EditOutlined />} onClick={() => openPartModal(r)}>
            编辑
          </Button>
          <Button type="link" size="small" icon={<HistoryOutlined />} onClick={() => openLogs(r)}>
            流水
          </Button>
        </Space>
      ),
    },
  ]

  const logColumns: ColumnsType<StockLogVO> = [
    {
      title: '时间',
      dataIndex: 'createdAt',
      width: 140,
      render: (v: string) => <span className="mono text-muted">{dayjs(v).format('MM-DD HH:mm')}</span>,
    },
    ...(logPart
      ? []
      : ([
          {
            title: '配件',
            width: 180,
            render: (_: unknown, r: StockLogVO) => (
              <span>
                {r.partName}
                <Text type="secondary" className="mono" style={{ fontSize: 11 }}>
                  {' '}
                  {r.partCode}
                </Text>
              </span>
            ),
          },
        ] as ColumnsType<StockLogVO>)),
    {
      title: '变动类型',
      dataIndex: 'changeTypeLabel',
      width: 104,
      render: (v: string, r) => {
        const color =
          r.changeType === 'PICK'
            ? 'blue'
            : r.changeType === 'RETURN'
              ? 'green'
              : r.changeType === 'WRITE_OFF'
                ? 'purple'
                : 'default'
        return (
          <Tag color={color} bordered={false}>
            {v}
          </Tag>
        )
      },
    },
    {
      title: '变动',
      dataIndex: 'changeQty',
      width: 76,
      align: 'right',
      render: (v: number) => (
        <span className="mono" style={{ color: v > 0 ? '#237804' : v < 0 ? '#d4380d' : '#8794a9' }}>
          {v > 0 ? `+${v}` : v}
        </span>
      ),
    },
    {
      title: '变动前 → 后',
      width: 116,
      align: 'right',
      render: (_, r) => (
        <span className="mono text-muted">
          {r.beforeQty} → {r.afterQty}
        </span>
      ),
    },
    {
      title: '关联单据',
      width: 150,
      render: (_, r) => (r.docNo ? <span className="mono">{r.docNo}</span> : <Text type="secondary">-</Text>),
    },
    {
      title: '关联工单',
      width: 148,
      render: (_, r) => (r.orderNo ? <span className="mono">{r.orderNo}</span> : <Text type="secondary">-</Text>),
    },
    { title: '备注', dataIndex: 'remark', ellipsis: true },
  ]

  // ================================================================ 渲染：三单

  const docColumns: ColumnsType<PartDocVO> = [
    {
      title: '单号',
      dataIndex: 'docNo',
      width: 148,
      render: (v: string, r) => (
        <a className="mono" onClick={() => { setDetail(r); setDetailOpen(true) }}>
          {v}
        </a>
      ),
    },
    {
      title: '类型',
      dataIndex: 'docType',
      width: 86,
      render: (v: string, r) => (
        <Tag color={DOC_META[v]?.color} bordered={false}>
          {r.docTypeLabel}
        </Tag>
      ),
    },
    {
      title: '师傅',
      width: 120,
      render: (_, r) =>
        r.technicianName ? (
          <span>
            {r.technicianName}
            <Text type="secondary" className="mono" style={{ fontSize: 11 }}>
              {' '}
              {r.techNo}
            </Text>
          </span>
        ) : (
          '-'
        ),
    },
    {
      title: '关联工单',
      width: 160,
      render: (_, r) =>
        r.orderNo ? (
          <span>
            <span className="mono">{r.orderNo}</span>
            <div className="timeline-remark">{r.customerName}</div>
          </span>
        ) : (
          <Text type="secondary">-</Text>
        ),
    },
    {
      title: '金额',
      dataIndex: 'totalAmount',
      width: 96,
      align: 'right',
      render: (v: number) => <span className="mono">¥{Number(v).toFixed(2)}</span>,
    },
    {
      title: '状态',
      dataIndex: 'status',
      width: 104,
      render: (v: string) => {
        const meta = STATUS_META[v] ?? STATUS_META.PENDING
        return <Badge status={meta.badge} text={meta.label} />
      },
    },
    {
      title: '创建时间',
      dataIndex: 'createdAt',
      width: 138,
      render: (v: string) => <span className="mono text-muted">{dayjs(v).format('MM-DD HH:mm')}</span>,
    },
    {
      title: '审核人',
      dataIndex: 'auditByName',
      width: 92,
      render: (v: string) => v || <Text type="secondary">-</Text>,
    },
    {
      title: '操作',
      width: 120,
      fixed: 'right',
      render: (_, r) => (
        <Space size={0}>
          <Button
            type="link"
            size="small"
            onClick={() => {
              setDetail(r)
              setDetailOpen(true)
            }}
          >
            详情
          </Button>
          {r.status === 'PENDING' ? (
            <Button type="link" size="small" icon={<AuditOutlined />} onClick={() => openAudit(r)}>
              审核
            </Button>
          ) : null}
        </Space>
      ),
    },
  ]

  const docItemsColumns: ColumnsType<PartDocVO['items'][number]> = [
    { title: '配件', dataIndex: 'partName', ellipsis: true },
    {
      title: '编码',
      dataIndex: 'partCode',
      width: 106,
      render: (v: string) => <span className="mono text-muted">{v ?? '-'}</span>,
    },
    {
      title: '数量',
      dataIndex: 'qty',
      width: 72,
      align: 'right',
      render: (v: number, r) => (
        <span className="mono">
          {v} {r.unit ?? ''}
        </span>
      ),
    },
    {
      title: '单价',
      dataIndex: 'price',
      width: 84,
      align: 'right',
      render: (v: number) => <span className="mono">¥{Number(v).toFixed(2)}</span>,
    },
    {
      title: '金额',
      dataIndex: 'amount',
      width: 90,
      align: 'right',
      render: (v: number) => <span className="mono">¥{Number(v).toFixed(2)}</span>,
    },
    {
      title: '当前库存',
      dataIndex: 'stock',
      width: 92,
      align: 'right',
      render: (v: number) => <span className="mono text-muted">{v ?? '-'}</span>,
    },
  ]

  const createTotal = useMemo(() => {
    const list = (itemsWatch ?? []) as { partId?: string; qty?: number }[]
    return list.reduce((sum, it) => {
      const p = it.partId ? partMap.get(it.partId) : undefined
      return sum + Number(p?.price ?? 0) * Number(it.qty ?? 0)
    }, 0)
  }, [itemsWatch, partMap])

  // ================================================================ 渲染

  return (
    <>
      <Row gutter={12} style={{ marginBottom: 14 }}>
        {statCards.map((s) => (
          <Col span={Math.floor(24 / statCards.length)} key={s.label}>
            <Card className="page-card" bordered bodyStyle={{ padding: '14px 16px' }}>
              <div className="part-stat">
                <span className="part-stat__value" style={{ color: s.color }}>
                  {s.value}
                </span>
                <span className="part-stat__label">{s.suffix || s.label}</span>
              </div>
              <div className="text-muted" style={{ fontSize: 12, marginTop: 2 }}>
                {s.label}
              </div>
            </Card>
          </Col>
        ))}
      </Row>

      <Card className="page-card" bordered bodyStyle={{ paddingTop: 8 }}>
        <Tabs
          activeKey={tab}
          onChange={setTab}
          items={[
            {
              key: 'ledger',
              label: (
                <span>
                  <ToolOutlined /> 配件台账
                </span>
              ),
              children: (
                <>
                  <div className="page-toolbar">
                    <Input
                      allowClear
                      prefix={<SearchOutlined />}
                      placeholder="编码 / 名称"
                      style={{ width: 220 }}
                      value={partKeyword}
                      onChange={(e) => setPartKeyword(e.target.value)}
                      onPressEnter={() => {
                        setPartPage(1)
                        void loadParts()
                      }}
                    />
                    <Select
                      allowClear
                      placeholder="分类"
                      style={{ width: 120 }}
                      value={category}
                      onChange={(v) => {
                        setCategory(v)
                        setPartPage(1)
                      }}
                      options={categories.map((c) => ({ value: c, label: c }))}
                    />
                    <Button
                      type={lowOnly ? 'primary' : 'default'}
                      danger={lowOnly}
                      onClick={() => {
                        setLowOnly((v) => !v)
                        setPartPage(1)
                      }}
                    >
                      只看低库存
                    </Button>
                    <Button
                      type="primary"
                      onClick={() => {
                        setPartPage(1)
                        void loadParts()
                      }}
                    >
                      查询
                    </Button>
                    <Button icon={<ReloadOutlined />} onClick={() => void loadParts()}>
                      刷新
                    </Button>
                    <div className="page-toolbar__spacer" />
                    <Button type="primary" icon={<PlusOutlined />} onClick={() => openPartModal()}>
                      新增配件
                    </Button>
                  </div>

                  <Table<PartVO>
                    rowKey="id"
                    size="middle"
                    loading={partLoading}
                    columns={partColumns}
                    dataSource={parts}
                    scroll={{ x: 1080 }}
                    rowClassName={(r) => (r.lowStock ? 'row-blocking' : '')}
                    pagination={{
                      current: partPage,
                      pageSize: partSize,
                      total: partTotal,
                      showSizeChanger: true,
                      showTotal: (t) => `共 ${t} 条`,
                      onChange: (p, s) => {
                        setPartPage(p)
                        setPartSize(s)
                      },
                    }}
                  />
                </>
              ),
            },
            {
              key: 'docs',
              label: '三单管理（领用 / 核销 / 退库）',
              children: (
                <>
                  <Alert
                    type="info"
                    showIcon
                    style={{ marginBottom: 12 }}
                    message="三单口径"
                    description="领用 = 仓库出库到师傅手上；核销 = 把料用到具体工单，金额进材料费；退库 = 未用完的料退回仓库。核销与退库都不得超过该师傅「已领未核销」数量，审核通过前不动任何库存。"
                  />
                  <div className="page-toolbar">
                    <Segmented
                      value={docType}
                      onChange={(v) => {
                        setDocType(String(v))
                        setDocPage(1)
                      }}
                      options={[
                        { value: 'ALL', label: '全部' },
                        { value: 'PICK', label: '领用' },
                        { value: 'WRITE_OFF', label: '核销' },
                        { value: 'RETURN', label: '退库' },
                      ]}
                    />
                    <Select
                      allowClear
                      placeholder="审核状态"
                      style={{ width: 128 }}
                      value={docStatus}
                      onChange={(v) => {
                        setDocStatus(v)
                        setDocPage(1)
                      }}
                      options={[
                        { value: 'PENDING', label: '待审核' },
                        { value: 'APPROVED', label: '已通过' },
                        { value: 'REJECTED', label: '已驳回' },
                      ]}
                    />
                    <Select
                      allowClear
                      showSearch
                      optionFilterProp="label"
                      placeholder="师傅"
                      style={{ width: 160 }}
                      value={docTechId}
                      onChange={(v) => {
                        setDocTechId(v)
                        setDocPage(1)
                      }}
                      options={techs.map((t) => ({
                        value: t.id,
                        label: `${t.name}（${t.techNo}）`,
                      }))}
                    />
                    <Input
                      allowClear
                      prefix={<SearchOutlined />}
                      placeholder="单号 / 师傅 / 工单号"
                      style={{ width: 220 }}
                      value={docKeyword}
                      onChange={(e) => setDocKeyword(e.target.value)}
                      onPressEnter={() => {
                        setDocPage(1)
                        void loadDocs()
                      }}
                    />
                    <Button
                      type="primary"
                      onClick={() => {
                        setDocPage(1)
                        void loadDocs()
                      }}
                    >
                      查询
                    </Button>
                    <Button icon={<ReloadOutlined />} onClick={() => void loadDocs()}>
                      刷新
                    </Button>
                    <div className="page-toolbar__spacer" />
                    <Button type="primary" icon={<PlusOutlined />} onClick={openCreate}>
                      新建单据
                    </Button>
                  </div>

                  <Table<PartDocVO>
                    rowKey="id"
                    size="middle"
                    loading={docLoading}
                    columns={docColumns}
                    dataSource={docs}
                    scroll={{ x: 1180 }}
                    pagination={{
                      current: docPage,
                      pageSize: docSize,
                      total: docTotal,
                      showSizeChanger: true,
                      showTotal: (t) => `共 ${t} 条`,
                      onChange: (p, s) => {
                        setDocPage(p)
                        setDocSize(s)
                      },
                    }}
                  />
                </>
              ),
            },
            {
              key: 'logs',
              label: (
                <span>
                  <HistoryOutlined /> 库存流水
                </span>
              ),
              children: (
                <>
                  <div className="page-toolbar">
                    <Select
                      allowClear
                      showSearch
                      optionFilterProp="label"
                      placeholder="按配件筛选"
                      style={{ width: 260 }}
                      value={logPart?.id}
                      onChange={(v) => {
                        const p = allParts.find((x) => x.id === v) ?? null
                        setLogPart(p)
                        void loadLogs(v)
                      }}
                      options={allParts.map((p) => ({
                        value: p.id,
                        label: `${p.partName}（${p.partCode}）`,
                      }))}
                    />
                    <Button icon={<ReloadOutlined />} onClick={() => void loadLogs(logPart?.id)}>
                      刷新
                    </Button>
                    <div className="page-toolbar__spacer" />
                    <Text type="secondary" style={{ fontSize: 12 }}>
                      期初 + 领用出库 + 退库入库 = 当前库存；核销只做成本归集，变动记为 0
                    </Text>
                  </div>
                  <Table<StockLogVO>
                    rowKey="id"
                    size="middle"
                    loading={logLoading}
                    columns={logColumns}
                    dataSource={logs}
                    scroll={{ x: 980 }}
                    pagination={{ pageSize: 12, showTotal: (t) => `共 ${t} 条` }}
                  />
                </>
              ),
            },
          ]}
        />
      </Card>

      {/* ------------------------------------------------ 配件新增/编辑 */}
      <Modal
        open={partModal}
        title={editing ? `编辑配件 ${editing.partCode}` : '新增配件'}
        onCancel={() => setPartModal(false)}
        onOk={() => void savePart()}
        confirmLoading={partSaving}
        destroyOnClose
        width={560}
      >
        <Form form={partForm} layout="vertical" style={{ marginTop: 12 }}>
          <Row gutter={12}>
            <Col span={12}>
              <Form.Item name="partCode" label="配件编码" rules={[{ required: true, message: '请填写编码' }]}>
                <Input placeholder="如 P-PP-10" disabled={Boolean(editing)} />
              </Form.Item>
            </Col>
            <Col span={12}>
              <Form.Item name="partName" label="配件名称" rules={[{ required: true, message: '请填写名称' }]}>
                <Input placeholder="如 PP 棉滤芯 10寸" />
              </Form.Item>
            </Col>
            <Col span={8}>
              <Form.Item name="category" label="分类" rules={[{ required: true, message: '请选择分类' }]}>
                <Select options={categories.map((c) => ({ value: c, label: c }))} />
              </Form.Item>
            </Col>
            <Col span={8}>
              <Form.Item name="unit" label="单位">
                <Input placeholder="个 / 米 / 套" />
              </Form.Item>
            </Col>
            <Col span={8}>
              <Form.Item name="price" label="单价（元）" rules={[{ required: true, message: '请填写单价' }]}>
                <InputNumber min={0} precision={2} style={{ width: '100%' }} />
              </Form.Item>
            </Col>
            {!editing ? (
              <Col span={12}>
                <Form.Item name="stock" label="期初库存" tooltip="仅新增时可填，之后库存只能通过单据变动">
                  <InputNumber min={0} style={{ width: '100%' }} />
                </Form.Item>
              </Col>
            ) : null}
            <Col span={12}>
              <Form.Item name="safetyStock" label="安全库存（低于则预警）">
                <InputNumber min={0} style={{ width: '100%' }} />
              </Form.Item>
            </Col>
          </Row>
          {editing ? (
            <Alert
              type="warning"
              showIcon
              message={`当前库存 ${editing.stock} ${editing.unit}，不允许在此直接改数`}
              description="库存必须通过领用 / 退库单据变动，保证台账与流水对得上；盘点差异请走调整单。"
            />
          ) : null}
        </Form>
      </Modal>

      {/* ------------------------------------------------ 库存流水抽屉 */}
      <Drawer
        open={logDrawer}
        width={860}
        title={logPart ? `${logPart.partName} · 库存流水` : '全部库存流水'}
        onClose={() => setLogDrawer(false)}
        destroyOnClose
      >
        {logPart ? (
          <Descriptions column={3} size="small" bordered style={{ marginBottom: 12 }}>
            <Descriptions.Item label="编码">
              <span className="mono">{logPart.partCode}</span>
            </Descriptions.Item>
            <Descriptions.Item label="当前库存">
              <span className="mono">
                {logPart.stock} {logPart.unit}
              </span>
            </Descriptions.Item>
            <Descriptions.Item label="安全库存">
              <span className="mono">{logPart.safetyStock}</span>
            </Descriptions.Item>
          </Descriptions>
        ) : null}
        <Table<StockLogVO>
          rowKey="id"
          size="small"
          loading={logLoading}
          columns={logColumns}
          dataSource={logs}
          pagination={{ pageSize: 12 }}
        />
      </Drawer>

      {/* ------------------------------------------------ 新建单据 */}
      <Modal
        open={createOpen}
        title="新建配件单据"
        width={720}
        onCancel={() => setCreateOpen(false)}
        onOk={() => void submitDoc()}
        confirmLoading={docSaving}
        okText="提交审核"
        destroyOnClose
      >
        <Form form={docForm} layout="vertical" style={{ marginTop: 12 }} initialValues={{ docType: 'PICK' }}>
          <Form.Item name="docType" label="单据类型" rules={[{ required: true }]}>
            <Radio.Group
              onChange={() => {
                docForm.setFieldValue('orderId', undefined)
              }}
            >
              <Radio.Button value="PICK">领用（仓库 → 师傅）</Radio.Button>
              <Radio.Button value="WRITE_OFF">核销（用到工单）</Radio.Button>
              <Radio.Button value="RETURN">退库（师傅 → 仓库）</Radio.Button>
            </Radio.Group>
          </Form.Item>

          <Alert
            type="info"
            showIcon
            style={{ marginBottom: 12 }}
            message={DOC_META[docTypeWatch ?? 'PICK']?.effect}
            description={
              docTypeWatch === 'WRITE_OFF'
                ? '核销必须选择该师傅名下的工单，审核通过后金额自动进入工单材料费。'
                : docTypeWatch === 'RETURN'
                  ? '退库数量不能超过该师傅已领未核销的数量。'
                  : '领用提交后需审核，通过才出库，避免先领后审造成库存对不上。'
            }
          />

          <Row gutter={12}>
            <Col span={12}>
              <Form.Item name="technicianId" label="师傅" rules={[{ required: true, message: '请选择师傅' }]}>
                <Select
                  showSearch
                  optionFilterProp="label"
                  placeholder="按姓名 / 工号搜索"
                  options={techs.map((t) => ({
                    value: t.id,
                    label: `${t.name}（${t.techNo} · ${t.city}${t.district}）`,
                  }))}
                />
              </Form.Item>
            </Col>
            {docTypeWatch === 'WRITE_OFF' ? (
              <Col span={12}>
                <Form.Item
                  name="orderId"
                  label="关联工单"
                  rules={[{ required: true, message: '核销必须关联工单' }]}
                >
                  <Select
                    showSearch
                    optionFilterProp="label"
                    placeholder={techWatch ? '该师傅名下的工单' : '请先选择师傅'}
                    disabled={!techWatch}
                    options={techOrders}
                    notFoundContent={<Text type="secondary">该师傅暂无工单</Text>}
                  />
                </Form.Item>
              </Col>
            ) : null}
          </Row>

          <Divider orientation="left" plain style={{ margin: '4px 0 12px' }}>
            配件明细
          </Divider>

          <Form.List name="items">
            {(fields, { add, remove }) => (
              <div className="doc-items-editor">
                {fields.map((field) => (
                  <Row gutter={8} key={field.key} align="middle">
                    <Col span={14}>
                      <Form.Item
                        name={[field.name, 'partId']}
                        rules={[{ required: true, message: '请选择配件' }]}
                        style={{ marginBottom: 8 }}
                      >
                        <Select
                          showSearch
                          optionFilterProp="label"
                          placeholder="选择配件"
                          options={allParts.map((p) => ({
                            value: p.id,
                            label: `${p.partName}（${p.partCode} · 库存 ${p.stock}${p.unit} · ¥${Number(p.price).toFixed(2)}）`,
                          }))}
                        />
                      </Form.Item>
                    </Col>
                    <Col span={5}>
                      <Form.Item
                        name={[field.name, 'qty']}
                        rules={[{ required: true, message: '数量' }]}
                        style={{ marginBottom: 8 }}
                      >
                        <InputNumber min={1} style={{ width: '100%' }} placeholder="数量" />
                      </Form.Item>
                    </Col>
                    <Col span={4}>
                      <Text type="secondary" style={{ fontSize: 12 }}>
                        ¥
                        {(
                          Number(partMap.get(itemsWatch?.[field.name]?.partId ?? '')?.price ?? 0) *
                          Number(itemsWatch?.[field.name]?.qty ?? 0)
                        ).toFixed(2)}
                      </Text>
                    </Col>
                    <Col span={1}>
                      <Button
                        type="text"
                        danger
                        icon={<MinusCircleOutlined />}
                        onClick={() => remove(field.name)}
                      />
                    </Col>
                  </Row>
                ))}
                <Space style={{ marginTop: 4 }}>
                  <Button type="dashed" icon={<PlusOutlined />} onClick={() => add({ qty: 1 })}>
                    添加配件
                  </Button>
                  <Text type="secondary">
                    合计：<span className="mono">¥{createTotal.toFixed(2)}</span>
                  </Text>
                </Space>
              </div>
            )}
          </Form.List>

          <Form.Item name="remark" label="备注" style={{ marginTop: 12 }}>
            <Input.TextArea rows={2} maxLength={120} showCount placeholder="例如：关山大道工单备 PP 棉" />
          </Form.Item>
        </Form>
      </Modal>

      {/* ------------------------------------------------ 单据详情 */}
      <Drawer
        open={detailOpen}
        width={720}
        title={detail ? `${detail.docTypeLabel} ${detail.docNo}` : '单据详情'}
        onClose={() => setDetailOpen(false)}
        destroyOnClose
      >
        {detail ? (
          <>
            <Space size={8} style={{ marginBottom: 12 }}>
              <Tag color={DOC_META[detail.docType]?.color} bordered={false}>
                {detail.docTypeLabel}
              </Tag>
              <Badge status={STATUS_META[detail.status]?.badge ?? 'processing'} text={detail.statusLabel} />
            </Space>

            <Descriptions column={2} size="small" bordered>
              <Descriptions.Item label="师傅">
                {detail.technicianName ?? '-'}
                {detail.techNo ? (
                  <Text type="secondary" className="mono">
                    {' '}
                    {detail.techNo}
                  </Text>
                ) : null}
              </Descriptions.Item>
              <Descriptions.Item label="金额">
                <span className="mono">¥{Number(detail.totalAmount).toFixed(2)}</span>
              </Descriptions.Item>
              <Descriptions.Item label="关联工单" span={2}>
                {detail.orderNo ? (
                  <span>
                    <span className="mono">{detail.orderNo}</span>
                    <Text type="secondary"> · {detail.customerName}</Text>
                  </span>
                ) : (
                  '-'
                )}
              </Descriptions.Item>
              <Descriptions.Item label="创建时间" span={2}>
                <span className="mono">{dayjs(detail.createdAt).format('YYYY-MM-DD HH:mm:ss')}</span>
              </Descriptions.Item>
              <Descriptions.Item label="备注" span={2}>
                {detail.remark || '-'}
              </Descriptions.Item>
            </Descriptions>

            <div className="detail-section-title">配件明细</div>
            <Table
              rowKey="partId"
              size="small"
              pagination={false}
              dataSource={detail.items}
              columns={docItemsColumns}
            />

            <div className="detail-section-title">审核信息</div>
            {detail.status === 'PENDING' ? (
              <Empty image={Empty.PRESENTED_IMAGE_SIMPLE} description="待审核，通过后才落库存与材料费" />
            ) : (
              <Descriptions column={1} size="small" bordered>
                <Descriptions.Item label="审核结论">{detail.statusLabel}</Descriptions.Item>
                <Descriptions.Item label="审核人">{detail.auditByName ?? '-'}</Descriptions.Item>
                <Descriptions.Item label="审核时间">
                  {detail.auditAt ? dayjs(detail.auditAt).format('YYYY-MM-DD HH:mm:ss') : '-'}
                </Descriptions.Item>
                <Descriptions.Item label="审核意见">{detail.auditRemark || '-'}</Descriptions.Item>
              </Descriptions>
            )}
          </>
        ) : null}
      </Drawer>

      {/* ------------------------------------------------ 审核 */}
      <Modal
        open={Boolean(auditTarget)}
        title={auditTarget ? `审核 ${auditTarget.docNo}` : '审核单据'}
        width={640}
        onCancel={() => setAuditTarget(null)}
        destroyOnClose
        footer={
          <Space>
            <Button onClick={() => setAuditTarget(null)}>取消</Button>
            <Button
              type="primary"
              danger={!auditPass}
              loading={auditing}
              onClick={() => void submitAudit()}
            >
              {auditPass ? '确认通过' : '确认驳回'}
            </Button>
          </Space>
        }
      >
        {auditTarget ? (
          <>
            <Descriptions column={2} size="small" bordered style={{ marginBottom: 12 }}>
              <Descriptions.Item label="类型">
                <Tag color={DOC_META[auditTarget.docType]?.color} bordered={false}>
                  {auditTarget.docTypeLabel}
                </Tag>
              </Descriptions.Item>
              <Descriptions.Item label="金额">
                <span className="mono">¥{Number(auditTarget.totalAmount).toFixed(2)}</span>
              </Descriptions.Item>
              <Descriptions.Item label="师傅">{auditTarget.technicianName ?? '-'}</Descriptions.Item>
              <Descriptions.Item label="关联工单">
                <span className="mono">{auditTarget.orderNo ?? '-'}</span>
              </Descriptions.Item>
            </Descriptions>

            <Table
              rowKey="partId"
              size="small"
              pagination={false}
              dataSource={auditTarget.items}
              columns={docItemsColumns}
              style={{ marginBottom: 12 }}
            />

            <Alert
              type="warning"
              showIcon
              style={{ marginBottom: 12 }}
              message={DOC_META[auditTarget.docType]?.effect}
              description={
                auditTarget.docType === 'WRITE_OFF'
                  ? '通过后该金额会累加到工单材料费；已收款的工单不再改金额。'
                  : auditTarget.docType === 'PICK'
                    ? '库存不足时系统会拒绝通过，并提示现有库存，不会出现负库存。'
                    : '退库数量不得超过该师傅已领未核销数量，否则拒绝通过。'
              }
            />

            <Form layout="vertical">
              <Form.Item label="审核结论">
                <Radio.Group value={auditPass} onChange={(e) => setAuditPass(e.target.value)}>
                  <Radio.Button value={true}>通过</Radio.Button>
                  <Radio.Button value={false}>驳回</Radio.Button>
                </Radio.Group>
              </Form.Item>
              <Form.Item
                label="审核意见"
                required={!auditPass}
                validateStatus={!auditPass && !auditRemark.trim() ? 'warning' : undefined}
                help={!auditPass && !auditRemark.trim() ? '驳回必须填写原因，师傅端会直接看到' : undefined}
              >
                <Input.TextArea
                  rows={3}
                  maxLength={200}
                  showCount
                  value={auditRemark}
                  onChange={(e) => setAuditRemark(e.target.value)}
                  placeholder={
                    auditPass ? '可填写核实情况，如：仓库已清点，数量无误' : '例如：数量与现场不符，请重新核对后再提交'
                  }
                />
              </Form.Item>
            </Form>
          </>
        ) : null}
      </Modal>
    </>
  )
}
