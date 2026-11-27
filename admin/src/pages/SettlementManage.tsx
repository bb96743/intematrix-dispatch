import { useCallback, useEffect, useMemo, useState } from 'react'
import {
  Alert,
  Badge,
  Button,
  Card,
  Col,
  DatePicker,
  Descriptions,
  Divider,
  Drawer,
  Empty,
  Input,
  InputNumber,
  Modal,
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
  AccountBookOutlined,
  CheckCircleOutlined,
  DownloadOutlined,
  ExclamationCircleOutlined,
  FileSearchOutlined,
  ReloadOutlined,
  ThunderboltOutlined,
} from '@ant-design/icons'
import dayjs from 'dayjs'
import { settleApi } from '../api'
import { hasPermission } from '../store/auth'
import type {
  DisputeStatus,
  PreviewVO,
  SettlementItemVO,
  SettlementStatus,
  SettlementVO,
} from '../types'

const { Text } = Typography

const STATUS_META: Record<SettlementStatus, { badge: 'processing' | 'success'; label: string }> = {
  DRAFT: { badge: 'processing', label: '草稿' },
  CONFIRMED: { badge: 'success', label: '已确认' },
}

const DISPUTE_META: Record<DisputeStatus, { color: string; label: string }> = {
  NONE: { color: 'default', label: '无申诉' },
  PENDING: { color: 'warning', label: '待处理' },
  ADJUSTED: { color: 'success', label: '已调整' },
  REJECTED: { color: 'default', label: '已驳回' },
}

const yuan = (v?: number | null) => `¥${Number(v ?? 0).toFixed(2)}`
const pct = (v?: number | null) => `${(Number(v ?? 0) * 100).toFixed(2)}%`

export default function SettlementManage() {
  // 试算要 settle:generate、调整要 settle:dispute，只读账号不该看到对应入口
  const canGenerate = hasPermission('settle:generate')
  const canDispute = hasPermission('settle:dispute')
  const canExport = hasPermission('settle:export')

  const [month, setMonth] = useState(dayjs().format('YYYY-MM'))
  const [status, setStatus] = useState<string | undefined>()

  // ------------------------------------------------ 结算单列表
  const [rows, setRows] = useState<SettlementVO[]>([])
  const [total, setTotal] = useState(0)
  const [loading, setLoading] = useState(false)
  const [page, setPage] = useState(1)
  const [size, setSize] = useState(10)

  // ------------------------------------------------ 试算 / 生成
  const [preview, setPreview] = useState<PreviewVO | null>(null)
  const [previewOpen, setPreviewOpen] = useState(false)
  /** view = 只看数字；generate = 顺手确认生成 */
  const [previewMode, setPreviewMode] = useState<'view' | 'generate'>('view')
  const [previewLoading, setPreviewLoading] = useState(false)
  const [generating, setGenerating] = useState(false)

  // ------------------------------------------------ 明细
  const [detail, setDetail] = useState<{ settlement: SettlementVO; items: SettlementItemVO[] } | null>(null)
  const [detailOpen, setDetailOpen] = useState(false)
  const [detailLoading, setDetailLoading] = useState(false)

  // ------------------------------------------------ 申诉
  const [tab, setTab] = useState('sheets')
  const [disputes, setDisputes] = useState<SettlementItemVO[]>([])
  const [disputeStatus, setDisputeStatus] = useState<DisputeStatus | 'ALL'>('PENDING')
  const [disputeLoading, setDisputeLoading] = useState(false)

  // ------------------------------------------------ 确认 / 调整
  const [confirmTarget, setConfirmTarget] = useState<SettlementVO | null>(null)
  const [confirming, setConfirming] = useState(false)
  const [adjustTarget, setAdjustTarget] = useState<SettlementItemVO | null>(null)
  const [adjustAmount, setAdjustAmount] = useState<number>(0)
  const [adjustRemark, setAdjustRemark] = useState('')
  const [adjusting, setAdjusting] = useState(false)
  const [rejectTarget, setRejectTarget] = useState<SettlementItemVO | null>(null)
  const [rejectReason, setRejectReason] = useState('')
  const [rejecting, setRejecting] = useState(false)
  const [exporting, setExporting] = useState(false)

  // ================================================================ 数据加载

  const loadList = useCallback(async () => {
    setLoading(true)
    try {
      const res = await settleApi.page({ pageNo: page, pageSize: size, month, status })
      setRows(res.records)
      setTotal(res.total)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setLoading(false)
    }
  }, [page, size, month, status])

  /** 试算纯读接口，换月份时顺手刷一次，用于顶部口径卡片 */
  const loadPreview = useCallback(
    async (silent = false) => {
      if (!canGenerate) return
      if (!silent) setPreviewLoading(true)
      try {
        setPreview(await settleApi.preview(month))
      } catch (e) {
        if (!silent) message.error((e as Error).message)
      } finally {
        if (!silent) setPreviewLoading(false)
      }
    },
    [month, canGenerate],
  )

  const loadDisputes = useCallback(async () => {
    setDisputeLoading(true)
    try {
      const rowsData = await settleApi.disputes(month, disputeStatus === 'ALL' ? 'ALL' : disputeStatus)
      setDisputes(rowsData)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setDisputeLoading(false)
    }
  }, [month, disputeStatus])

  useEffect(() => {
    void loadList()
  }, [loadList])

  useEffect(() => {
    void loadPreview(true)
  }, [loadPreview])

  /** 生成、确认、调整之后所有口径都会变，统一刷一遍 */
  const refreshAll = useCallback(() => {
    void loadList()
    void loadPreview(true)
    if (tab === 'disputes') void loadDisputes()
  }, [loadList, loadPreview, loadDisputes, tab])

  // ================================================================ 试算 / 生成

  const openPreview = (mode: 'view' | 'generate') => {
    setPreviewMode(mode)
    setPreviewOpen(true)
    void loadPreview()
  }

  const submitGenerate = async () => {
    setGenerating(true)
    try {
      const res = await settleApi.generate({ month })
      const skipped = res.skipped ?? []
      if (res.generated.length > 0) {
        message.success(`已生成 ${res.generated.length} 张结算单（${month}）`)
      } else {
        message.info('本月没有需要生成的结算单')
      }
      if (skipped.length > 0) {
        message.warning(`${skipped.length} 位师傅被跳过，例如 ${skipped[0].technicianName}：${skipped[0].reason}`)
      }
      setPreviewOpen(false)
      refreshAll()
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setGenerating(false)
    }
  }

  // ================================================================ 明细

  const openDetail = async (row: SettlementVO) => {
    setDetailOpen(true)
    setDetailLoading(true)
    setDetail(null)
    try {
      setDetail(await settleApi.detail(row.id))
    } catch (e) {
      message.error((e as Error).message)
      setDetailOpen(false)
    } finally {
      setDetailLoading(false)
    }
  }

  const reloadDetail = async (id: string) => {
    try {
      setDetail(await settleApi.detail(id))
    } catch (e) {
      message.error((e as Error).message)
    }
  }

  // ================================================================ 确认

  /** 确认前先拉一次最新明细：列表可能是几分钟前的快照，申诉数变了要立刻看到 */
  const openConfirm = async (s: SettlementVO) => {
    setConfirmTarget(s)
    try {
      const d = await settleApi.detail(s.id)
      setConfirmTarget(d.settlement)
    } catch {
      // 拉取失败就用列表数据，真正的拦截在后端
    }
  }

  const submitConfirm = async () => {
    if (!confirmTarget) return
    setConfirming(true)
    try {
      await settleApi.confirm(confirmTarget.id)
      message.success(`${confirmTarget.technicianName} ${confirmTarget.settleMonth} 的结算单已确认，金额已锁定`)
      setConfirmTarget(null)
      refreshAll()
      if (detailOpen && detail) void reloadDetail(detail.settlement.id)
    } catch (e) {
      message.error((e as Error).message)
      // 被申诉拦住时刷新弹窗，把「还有 N 条未处理」直接摆出来，不用再点一次
      void openConfirm(confirmTarget)
      void loadList()
    } finally {
      setConfirming(false)
    }
  }

  // ================================================================ 调整

  const openAdjust = (item: SettlementItemVO) => {
    setAdjustTarget(item)
    setAdjustAmount(Number(item.commissionAmount))
    setAdjustRemark('')
  }

  const submitAdjust = async () => {
    if (!adjustTarget) return
    if (!Number.isFinite(adjustAmount) || adjustAmount < 0) {
      message.warning('调整金额不能为负数')
      return
    }
    if (!adjustRemark.trim()) {
      message.warning('请填写调整原因，财务对账时要能追溯')
      return
    }
    setAdjusting(true)
    try {
      const res = await settleApi.adjust(adjustTarget.id, {
        amount: Number(adjustAmount.toFixed(2)),
        remark: adjustRemark.trim(),
      })
      message.success(
        res.settlementStatus === 'DRAFT' && adjustTarget.settlementStatus === 'CONFIRMED'
          ? '已调整：结算单已退回「待确认」，需重新确认后才重新锁账'
          : '已调整，结算单合计已自动重算',
      )
      setAdjustTarget(null)
      refreshAll()
      if (detailOpen && detail) void reloadDetail(detail.settlement.id)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setAdjusting(false)
    }
  }

  // ================================================================ 驳回申诉

  const openReject = (item: SettlementItemVO) => {
    setRejectTarget(item)
    setRejectReason('')
  }

  const submitReject = async () => {
    if (!rejectTarget) return
    if (!rejectReason.trim()) {
      message.warning('请填写驳回理由，师傅端会看到这段话')
      return
    }
    setRejecting(true)
    try {
      await settleApi.rejectDispute(rejectTarget.id, rejectReason.trim())
      message.success('已驳回该申诉，提成金额保持不变')
      setRejectTarget(null)
      refreshAll()
      if (detailOpen && detail) void reloadDetail(detail.settlement.id)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setRejecting(false)
    }
  }

  // ================================================================ 导出

  const doExport = async () => {
    setExporting(true)
    try {
      const name = await settleApi.exportExcel(month)
      message.success(`已导出 ${name}`)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setExporting(false)
    }
  }

  // ================================================================ 顶部口径

  const statCards = useMemo(() => {
    if (canGenerate && preview) {
      return [
        {
          // 这张卡来自试算（按规则重算），不含手工调整，和下方列表的应发提成可能不一致
          label: '试算提成（未含调整）',
          value: yuan(preview.commissionAmount),
          color: '#1f6feb',
        },
        { label: '试算基数合计', value: yuan(preview.totalAmount), color: '#1c2434' },
        { label: '参与工单', value: `${preview.orderCount} 张`, color: '#43506b' },
        {
          label: '达门槛师傅',
          value: `${preview.technicians.length} 人`,
          color: '#0f7b4f',
        },
        {
          label: '被跳过',
          value: `${preview.skipped.length} 人`,
          color: preview.skipped.length > 0 ? '#d46b08' : '#8794a9',
        },
      ]
    }
    // 只有查看权限时退化为「库里现有结算单」的口径，不臆造金额
    return [
      { label: '本月结算单', value: `${total} 张`, color: '#1f6feb' },
      {
        label: '待确认',
        value: `${rows.filter((r) => r.status === 'DRAFT').length} 张`,
        color: '#d46b08',
      },
      {
        label: '已确认',
        value: `${rows.filter((r) => r.status === 'CONFIRMED').length} 张`,
        color: '#0f7b4f',
      },
      { label: '算钱口径', value: '需生成权限', color: '#8794a9' },
    ]
  }, [canGenerate, preview, total, rows])

  // ================================================================ 表格列

  const columns: ColumnsType<SettlementVO> = [
    {
      title: '月份',
      dataIndex: 'settleMonth',
      width: 96,
      render: (v: string) => <span className="mono">{v}</span>,
    },
    {
      title: '师傅',
      width: 132,
      render: (_, r) => (
        <span>
          {r.technicianName}
          <Text type="secondary" className="mono" style={{ fontSize: 11 }}>
            {' '}
            {r.techNo}
          </Text>
        </span>
      ),
    },
    {
      title: '工单数',
      dataIndex: 'orderCount',
      width: 80,
      align: 'right',
      render: (v: number) => <span className="mono">{v}</span>,
    },
    {
      title: '计费基数',
      dataIndex: 'totalAmount',
      width: 112,
      align: 'right',
      render: (v: number) => <span className="mono text-muted">{yuan(v)}</span>,
    },
    {
      title: '应发提成',
      dataIndex: 'commissionAmount',
      width: 112,
      align: 'right',
      render: (v: number) => (
        <span className="mono" style={{ fontWeight: 600, color: '#1c2434' }}>
          {yuan(v)}
        </span>
      ),
    },
    {
      title: '申诉',
      dataIndex: 'disputeCount',
      width: 84,
      align: 'center',
      render: (v: number) =>
        v > 0 ? (
          <Tag color="warning" bordered={false}>
            {v} 条
          </Tag>
        ) : (
          <Text type="secondary">-</Text>
        ),
    },
    {
      title: '状态',
      dataIndex: 'status',
      width: 96,
      render: (v: SettlementStatus) => {
        const meta = STATUS_META[v] ?? STATUS_META.DRAFT
        return <Badge status={meta.badge} text={meta.label} />
      },
    },
    {
      title: '生成时间',
      dataIndex: 'generatedAt',
      width: 132,
      render: (v?: string) => (
        <span className="mono text-muted">{v ? dayjs(v).format('MM-DD HH:mm') : '-'}</span>
      ),
    },
    {
      title: '操作',
      width: 130,
      fixed: 'right',
      render: (_, r) => (
        <Space size={0}>
          <Button type="link" size="small" icon={<FileSearchOutlined />} onClick={() => void openDetail(r)}>
            明细
          </Button>
          {r.status === 'DRAFT' && canGenerate ? (
            <Button type="link" size="small" onClick={() => void openConfirm(r)}>
              确认
            </Button>
          ) : null}
        </Space>
      ),
    },
  ]

  const itemColumns: ColumnsType<SettlementItemVO> = [
    {
      title: '工单号',
      dataIndex: 'orderNo',
      width: 140,
      render: (v: string) => <span className="mono">{v ?? '-'}</span>,
    },
    {
      title: '服务项目',
      dataIndex: 'projectType',
      width: 110,
      render: (v: string) => (v ? <Tag bordered={false}>{v}</Tag> : <Text type="secondary">-</Text>),
    },
    {
      title: '完工时间',
      dataIndex: 'finishedAt',
      width: 108,
      render: (v?: string) => (
        <span className="mono text-muted">{v ? dayjs(v).format('MM-DD HH:mm') : '-'}</span>
      ),
    },
    {
      title: '计费基数',
      dataIndex: 'baseAmount',
      width: 100,
      align: 'right',
      render: (v: number) => <span className="mono text-muted">{yuan(v)}</span>,
    },
    {
      title: '命中规则',
      width: 178,
      render: (_, r) =>
        r.ruleName ? (
          <span>
            {r.ruleName}
            <Text type="secondary" className="mono" style={{ fontSize: 11 }}>
              {' '}
              {Number(r.rate ?? 0) > 0 ? pct(r.rate) : '固定额'}
            </Text>
          </span>
        ) : (
          <Text type="secondary">未命中规则</Text>
        ),
    },
    {
      title: '提成',
      width: 104,
      align: 'right',
      render: (_, r) => (
        <span className="mono" style={{ fontWeight: 600 }}>
          {yuan(r.commissionAmount)}
        </span>
      ),
    },
    {
      title: '申诉 / 调整',
      width: 168,
      render: (_, r) => {
        const meta = DISPUTE_META[r.disputeStatus] ?? DISPUTE_META.NONE
        return (
          <div>
            <Tag color={meta.color} bordered={false}>
              {meta.label}
            </Tag>
            {r.originalAmount != null && r.adjustedAmount != null ? (
              <div className="timeline-remark">
                原 {yuan(r.originalAmount)} → 调 {yuan(r.adjustedAmount)}
              </div>
            ) : null}
            {r.disputeReason ? <div className="timeline-remark">{r.disputeReason}</div> : null}
            {r.disputeStatus === 'REJECTED' && r.adjustRemark ? (
              <div className="timeline-remark">驳回理由：{r.adjustRemark}</div>
            ) : null}
          </div>
        )
      },
    },
    ...(canDispute
      ? [
          {
            title: '操作',
            width: 120,
            fixed: 'right' as const,
            render: (_: unknown, r: SettlementItemVO) => (
              <Space size={0}>
                <Button type="link" size="small" onClick={() => openAdjust(r)}>
                  调整
                </Button>
                {r.disputeStatus === 'PENDING' ? (
                  <Button type="link" size="small" danger onClick={() => openReject(r)}>
                    驳回
                  </Button>
                ) : null}
              </Space>
            ),
          },
        ]
      : []),
  ]

  const disputeColumns: ColumnsType<SettlementItemVO> = [
    {
      title: '工单号',
      dataIndex: 'orderNo',
      width: 140,
      render: (v: string) => <span className="mono">{v ?? '-'}</span>,
    },
    {
      title: '师傅',
      width: 132,
      render: (_, r) => (
        <span>
          {r.technicianName ?? '-'}
          <Text type="secondary" className="mono" style={{ fontSize: 11 }}>
            {' '}
            {r.techNo}
          </Text>
        </span>
      ),
    },
    {
      title: '月份',
      dataIndex: 'settlementMonth',
      width: 92,
      render: (v: string) => <span className="mono">{v ?? '-'}</span>,
    },
    {
      title: '基数 / 当前提成',
      width: 152,
      align: 'right',
      render: (_, r) => (
        <span className="mono">
          {yuan(r.baseAmount)} / {yuan(r.commissionAmount)}
        </span>
      ),
    },
    {
      title: '申诉理由',
      dataIndex: 'disputeReason',
      ellipsis: true,
      render: (v: string) => v || <Text type="secondary">-</Text>,
    },
    {
      title: '状态',
      dataIndex: 'disputeStatus',
      width: 96,
      render: (v: DisputeStatus) => {
        const meta = DISPUTE_META[v] ?? DISPUTE_META.NONE
        return (
          <Tag color={meta.color} bordered={false}>
            {meta.label}
          </Tag>
        )
      },
    },
    ...(canDispute
      ? [
          {
            title: '操作',
            width: 120,
            fixed: 'right' as const,
            render: (_: unknown, r: SettlementItemVO) => (
              <Space size={0}>
                <Button type="link" size="small" onClick={() => openAdjust(r)}>
                  处理
                </Button>
                {r.disputeStatus === 'PENDING' ? (
                  <Button type="link" size="small" danger onClick={() => openReject(r)}>
                    驳回
                  </Button>
                ) : null}
              </Space>
            ),
          },
        ]
      : []),
  ]

  // ================================================================ 渲染

  return (
    <>
      <Row gutter={12} style={{ marginBottom: 14 }}>
        {statCards.map((s) => (
          <Col flex="1" key={s.label}>
            <Card className="page-card" bordered bodyStyle={{ padding: '14px 16px' }}>
              <div className="part-stat">
                <span className="part-stat__value" style={{ color: s.color }}>
                  {s.value}
                </span>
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
          onChange={(k) => {
            setTab(k)
            if (k === 'disputes') void loadDisputes()
          }}
          items={[
            {
              key: 'sheets',
              label: (
                <span>
                  <AccountBookOutlined /> 结算单
                </span>
              ),
              children: (
                <>
                  <div className="page-toolbar">
                    <DatePicker
                      picker="month"
                      allowClear={false}
                      value={dayjs(month)}
                      onChange={(d) => {
                        if (d) {
                          setMonth(d.format('YYYY-MM'))
                          setPage(1)
                        }
                      }}
                      style={{ width: 132 }}
                    />
                    <Select
                      allowClear
                      placeholder="状态"
                      style={{ width: 120 }}
                      value={status}
                      onChange={(v) => {
                        setStatus(v)
                        setPage(1)
                      }}
                      options={[
                        { value: 'DRAFT', label: '草稿' },
                        { value: 'CONFIRMED', label: '已确认' },
                      ]}
                    />
                    <Button
                      type="primary"
                      onClick={() => {
                        setPage(1)
                        void loadList()
                      }}
                    >
                      查询
                    </Button>
                    <Button icon={<ReloadOutlined />} onClick={() => void loadList()}>
                      刷新
                    </Button>
                    <div className="page-toolbar__spacer" />
                    {canGenerate ? (
                      <>
                        <Button
                          icon={<ThunderboltOutlined />}
                          loading={previewLoading}
                          onClick={() => openPreview('view')}
                        >
                          试算
                        </Button>
                        <Button type="primary" icon={<AccountBookOutlined />} onClick={() => openPreview('generate')}>
                          生成结算单
                        </Button>
                      </>
                    ) : null}
                    {canExport ? (
                      <Button icon={<DownloadOutlined />} loading={exporting} onClick={() => void doExport()}>
                        导出 Excel
                      </Button>
                    ) : null}
                  </div>

                  <Table<SettlementVO>
                    rowKey="id"
                    size="middle"
                    loading={loading}
                    columns={columns}
                    dataSource={rows}
                    scroll={{ x: 1080 }}
                    rowClassName={(r) => (r.disputeCount > 0 ? 'row-blocking' : '')}
                    pagination={{
                      current: page,
                      pageSize: size,
                      total,
                      showSizeChanger: true,
                      showTotal: (t) => `共 ${t} 条`,
                      onChange: (p, s) => {
                        setPage(p)
                        setSize(s)
                      },
                    }}
                  />
                </>
              ),
            },
            {
              key: 'disputes',
              label: (
                <span>
                  <ExclamationCircleOutlined /> 申诉处理
                </span>
              ),
              children: (
                <>
                  <Alert
                    type="info"
                    showIcon
                    style={{ marginBottom: 12 }}
                    message="申诉口径"
                    description="师傅在 App 对某张工单的提成提出异议后进入这里。处理即调整金额，结算单合计自动重算；只要还有待处理申诉，该结算单不允许确认。"
                  />
                  <div className="page-toolbar">
                    <DatePicker
                      picker="month"
                      allowClear={false}
                      value={dayjs(month)}
                      onChange={(d) => {
                        if (d) setMonth(d.format('YYYY-MM'))
                      }}
                      style={{ width: 132 }}
                    />
                    <Segmented
                      value={disputeStatus}
                      onChange={(v) => setDisputeStatus(v as DisputeStatus | 'ALL')}
                      options={[
                        { value: 'PENDING', label: '待处理' },
                        { value: 'ADJUSTED', label: '已调整' },
                        { value: 'REJECTED', label: '已驳回' },
                        { value: 'ALL', label: '全部' },
                      ]}
                    />
                    <Button icon={<ReloadOutlined />} onClick={() => void loadDisputes()}>
                      刷新
                    </Button>
                    <div className="page-toolbar__spacer" />
                    <Text type="secondary" style={{ fontSize: 12 }}>
                      处理完所有待处理申诉，才能确认该师傅当月的结算单
                    </Text>
                  </div>
                  <Table<SettlementItemVO>
                    rowKey="id"
                    size="middle"
                    loading={disputeLoading}
                    columns={disputeColumns}
                    dataSource={disputes}
                    scroll={{ x: 1000 }}
                    pagination={{ pageSize: 10, showTotal: (t) => `共 ${t} 条` }}
                  />
                </>
              ),
            },
          ]}
        />
      </Card>

      {/* ------------------------------------------------ 试算 / 生成 */}
      <Modal
        open={previewOpen}
        title={`${month} 结算试算`}
        width={900}
        onCancel={() => setPreviewOpen(false)}
        confirmLoading={generating}
        footer={
          <Space>
            <Button onClick={() => setPreviewOpen(false)}>关闭</Button>
            {previewMode === 'view' ? (
              <Button type="primary" onClick={() => setPreviewMode('generate')}>
                下一步：生成
              </Button>
            ) : (
              <Button type="primary" loading={generating} onClick={() => void submitGenerate()}>
                确认生成
              </Button>
            )}
          </Space>
        }
      >
        {previewLoading ? (
          <div style={{ padding: '40px 0', textAlign: 'center' }}>
            <Text type="secondary">正在按规则试算…</Text>
          </div>
        ) : preview ? (
          <>
            <Row gutter={12} style={{ marginBottom: 14 }}>
              {[
                { label: '参与工单', value: `${preview.orderCount} 张` },
                { label: '计费基数', value: yuan(preview.totalAmount) },
                { label: '应发提成', value: yuan(preview.commissionAmount) },
                { label: '达门槛师傅', value: `${preview.technicians.length} 人` },
              ].map((s) => (
                <Col span={6} key={s.label}>
                  <div style={{ background: '#f7f9fc', borderRadius: 6, padding: '10px 12px' }}>
                    <div className="mono" style={{ fontSize: 18, fontWeight: 600, color: '#1c2434' }}>
                      {s.value}
                    </div>
                    <div className="text-muted" style={{ fontSize: 12 }}>
                      {s.label}
                    </div>
                  </div>
                </Col>
              ))}
            </Row>

            {previewMode === 'generate' ? (
              <Alert
                type="warning"
                showIcon
                style={{ marginBottom: 12 }}
                message="生成会落库，且影响当月所有人的提成"
                description="草稿状态（DRAFT）的结算单会被整单重算替换；已确认（CONFIRMED）的会跳过不动。确认无误再点「确认生成」。"
              />
            ) : (
              <Alert
                type="info"
                showIcon
                style={{ marginBottom: 12 }}
                message="试算按当前规则重算，不含手工调整"
                description="已有草稿单可能被调整过，真实金额以列表为准；点「下一步：生成」会整单覆盖这些调整。"
              />
            )}

            <Table<SettlementVO>
              rowKey="technicianId"
              size="small"
              pagination={false}
              dataSource={preview.technicians}
              scroll={{ y: 280 }}
              columns={[
                {
                  title: '师傅',
                  render: (_, r) => (
                    <span>
                      {r.technicianName}
                      <Text type="secondary" className="mono" style={{ fontSize: 11 }}>
                        {' '}
                        {r.techNo}
                      </Text>
                    </span>
                  ),
                },
                { title: '工单数', dataIndex: 'orderCount', width: 80, align: 'right' },
                {
                  title: '计费基数',
                  dataIndex: 'totalAmount',
                  width: 110,
                  align: 'right',
                  render: (v: number) => <span className="mono text-muted">{yuan(v)}</span>,
                },
                {
                  title: '应发提成',
                  dataIndex: 'commissionAmount',
                  width: 110,
                  align: 'right',
                  render: (v: number) => (
                    <span className="mono" style={{ fontWeight: 600 }}>
                      {yuan(v)}
                    </span>
                  ),
                },
                {
                  title: '已有结算单',
                  width: 120,
                  render: (_, r) =>
                    r.exists ? (
                      <Text type="secondary">
                        {STATUS_META[(r.existsStatus as SettlementStatus) ?? 'DRAFT']?.label ?? r.existsStatus}
                      </Text>
                    ) : (
                      <Text type="secondary">-</Text>
                    ),
                },
              ]}
            />

            {preview.skipped.length > 0 ? (
              <>
                <Divider orientation="left" plain style={{ margin: '14px 0 10px' }}>
                  被跳过（{preview.skipped.length}）
                </Divider>
                <Alert
                  type="info"
                  showIcon
                  message="以下师傅本次不生成结算单"
                  description={
                    <div>
                      {preview.skipped.map((s) => (
                        <div key={s.technicianId} style={{ fontSize: 12.5, lineHeight: 1.9 }}>
                          · {s.technicianName}（{s.techNo}）：{s.reason}
                        </div>
                      ))}
                    </div>
                  }
                />
              </>
            ) : null}
          </>
        ) : (
          <Empty image={Empty.PRESENTED_IMAGE_SIMPLE} description="暂无试算结果" />
        )}
      </Modal>

      {/* ------------------------------------------------ 结算单明细 */}
      <Drawer
        open={detailOpen}
        width={920}
        title={detail ? `${detail.settlement.technicianName} · ${detail.settlement.settleMonth} 结算明细` : '结算明细'}
        onClose={() => setDetailOpen(false)}
        destroyOnClose
        extra={
          detail && detail.settlement.status === 'DRAFT' && canGenerate ? (
            <Button
              type="primary"
              icon={<CheckCircleOutlined />}
              onClick={() => void openConfirm(detail.settlement)}
            >
              确认结算
            </Button>
          ) : null
        }
      >
        {detailLoading || !detail ? (
          <div style={{ padding: '40px 0', textAlign: 'center' }}>
            <Text type="secondary">加载中…</Text>
          </div>
        ) : (
          <>
            <Descriptions column={3} size="small" bordered style={{ marginBottom: 12 }}>
              <Descriptions.Item label="师傅">
                {detail.settlement.technicianName}
                <Text type="secondary" className="mono">
                  {' '}
                  {detail.settlement.techNo}
                </Text>
              </Descriptions.Item>
              <Descriptions.Item label="状态">
                <Badge
                  status={STATUS_META[detail.settlement.status]?.badge ?? 'processing'}
                  text={STATUS_META[detail.settlement.status]?.label ?? detail.settlement.status}
                />
              </Descriptions.Item>
              <Descriptions.Item label="工单数">
                <span className="mono">{detail.settlement.orderCount}</span>
              </Descriptions.Item>
              <Descriptions.Item label="计费基数">
                <span className="mono">{yuan(detail.settlement.totalAmount)}</span>
              </Descriptions.Item>
              <Descriptions.Item label="应发提成">
                <span className="mono" style={{ fontWeight: 600 }}>
                  {yuan(detail.settlement.commissionAmount)}
                </span>
              </Descriptions.Item>
              <Descriptions.Item label="申诉">
                {detail.settlement.disputeCount > 0 ? (
                  <Tag color="warning" bordered={false}>
                    {detail.settlement.disputeCount} 条待处理
                  </Tag>
                ) : (
                  <Text type="secondary">无</Text>
                )}
              </Descriptions.Item>
              <Descriptions.Item label="生成时间" span={3}>
                <span className="mono">
                  {detail.settlement.generatedAt
                    ? dayjs(detail.settlement.generatedAt).format('YYYY-MM-DD HH:mm:ss')
                    : '-'}
                </span>
              </Descriptions.Item>
            </Descriptions>

            {detail.settlement.status === 'DRAFT' ? (
              <Alert
                type="info"
                showIcon
                style={{ marginBottom: 12 }}
                message="草稿可重算"
                description="再次点「生成结算单」会用最新规则和最新完工单整单重算，手工调整会被覆盖；要保住调整结果，先确认结算单。"
              />
            ) : (
              <Alert
                type="success"
                showIcon
                style={{ marginBottom: 12 }}
                message="金额已锁定"
                description="已确认的结算单不再参与重算；要改金额只能逐条调整明细，调整后会自动退回「待确认」，需要重新确认才会重新锁账。"
              />
            )}

            <Table<SettlementItemVO>
              rowKey="id"
              size="small"
              pagination={false}
              dataSource={detail.items}
              columns={itemColumns}
              scroll={{ x: 900 }}
            />
          </>
        )}
      </Drawer>

      {/* ------------------------------------------------ 确认 */}
      <Modal
        open={Boolean(confirmTarget)}
        title={confirmTarget ? `确认 ${confirmTarget.technicianName} 的 ${confirmTarget.settleMonth} 结算单` : '确认结算'}
        onCancel={() => setConfirmTarget(null)}
        onOk={() => void submitConfirm()}
        confirmLoading={confirming}
        okText="确认并锁定金额"
        okButtonProps={{ disabled: (confirmTarget?.disputeCount ?? 0) > 0 }}
        width={560}
      >
        {confirmTarget ? (
          <>
            <Descriptions column={2} size="small" bordered style={{ marginBottom: 12 }}>
              <Descriptions.Item label="工单数">
                <span className="mono">{confirmTarget.orderCount}</span>
              </Descriptions.Item>
              <Descriptions.Item label="计费基数">
                <span className="mono">{yuan(confirmTarget.totalAmount)}</span>
              </Descriptions.Item>
              <Descriptions.Item label="应发提成" span={2}>
                <span className="mono" style={{ fontWeight: 600, fontSize: 16 }}>
                  {yuan(confirmTarget.commissionAmount)}
                </span>
              </Descriptions.Item>
            </Descriptions>
            {confirmTarget.disputeCount > 0 ? (
              <Alert
                type="error"
                showIcon
                message={`还有 ${confirmTarget.disputeCount} 条申诉未处理`}
                description="请先到「申诉处理」页处理完，再确认结算单。"
              />
            ) : (
              <Alert
                type="warning"
                showIcon
                message="确认后金额锁定"
                description="确认后该月不再参与重算，只能逐条调整明细；调整会把结算单退回待确认，需要重新确认。"
              />
            )}
          </>
        ) : null}
      </Modal>

      {/* ------------------------------------------------ 调整 */}
      <Modal
        open={Boolean(adjustTarget)}
        title={adjustTarget ? `调整提成 · ${adjustTarget.orderNo ?? ''}` : '调整提成'}
        onCancel={() => setAdjustTarget(null)}
        onOk={() => void submitAdjust()}
        confirmLoading={adjusting}
        okText="保存调整"
        width={560}
        destroyOnClose
      >
        {adjustTarget ? (
          <>
            <Descriptions
              column={2}
              size="small"
              bordered
              style={{ marginBottom: 12 }}
              labelStyle={{ width: 84, whiteSpace: 'nowrap' }}
            >
              <Descriptions.Item label="师傅">
                {adjustTarget.technicianName ?? '-'}
                <Text type="secondary" className="mono">
                  {' '}
                  {adjustTarget.techNo}
                </Text>
              </Descriptions.Item>
              <Descriptions.Item label="服务项目">{adjustTarget.projectType ?? '-'}</Descriptions.Item>
              <Descriptions.Item label="计费基数">
                <span className="mono">{yuan(adjustTarget.baseAmount)}</span>
              </Descriptions.Item>
              <Descriptions.Item label="当前提成">
                <span className="mono">{yuan(adjustTarget.commissionAmount)}</span>
              </Descriptions.Item>
              {adjustTarget.disputeReason ? (
                <Descriptions.Item label="申诉理由" span={2}>
                  {adjustTarget.disputeReason}
                </Descriptions.Item>
              ) : null}
            </Descriptions>
            <div style={{ marginBottom: 12 }}>
              <div className="text-muted" style={{ fontSize: 12, marginBottom: 4 }}>
                调整后提成（元）
              </div>
              <InputNumber
                min={0}
                precision={2}
                style={{ width: '100%' }}
                value={adjustAmount}
                onChange={(v) => setAdjustAmount(Number(v ?? 0))}
              />
            </div>
            <div>
              <div
                style={{
                  display: 'flex',
                  justifyContent: 'space-between',
                  fontSize: 12,
                  marginBottom: 4,
                }}
              >
                <span className="text-muted">调整原因（必填）</span>
                <span className="mono text-muted">{adjustRemark.length} / 200</span>
              </div>
              <Input.TextArea
                rows={3}
                maxLength={200}
                value={adjustRemark}
                onChange={(e) => setAdjustRemark(e.target.value)}
                placeholder="例如：核实客户另付打孔费 15 元，按 100 元基数重算"
                style={{ resize: 'none' }}
              />
            </div>
            {adjustTarget.settlementStatus === 'CONFIRMED' ||
            detail?.settlement.status === 'CONFIRMED' ? (
              <Alert
                type="warning"
                showIcon
                style={{ marginTop: 12 }}
                message="该结算单已确认，金额已锁定"
                description="保存后结算单会退回「待确认」，需要重新确认才会重新锁账；调整人、原因与时间都会留在明细上。"
              />
            ) : null}
          </>
        ) : null}
      </Modal>

      {/* ------------------------------------------------ 驳回申诉 */}
      <Modal
        open={Boolean(rejectTarget)}
        title={rejectTarget ? `驳回申诉 · ${rejectTarget.orderNo ?? ''}` : '驳回申诉'}
        onCancel={() => setRejectTarget(null)}
        onOk={() => void submitReject()}
        confirmLoading={rejecting}
        okText="确认驳回"
        okButtonProps={{ danger: true }}
        width={560}
        destroyOnClose
      >
        {rejectTarget ? (
          <>
            <Descriptions
              column={2}
              size="small"
              bordered
              style={{ marginBottom: 12 }}
              labelStyle={{ width: 84, whiteSpace: 'nowrap' }}
            >
              <Descriptions.Item label="师傅">
                {rejectTarget.technicianName ?? '-'}
                <Text type="secondary" className="mono">
                  {' '}
                  {rejectTarget.techNo}
                </Text>
              </Descriptions.Item>
              <Descriptions.Item label="当前提成">
                <span className="mono">{yuan(rejectTarget.commissionAmount)}</span>
              </Descriptions.Item>
              <Descriptions.Item label="申诉理由" span={2}>
                {rejectTarget.disputeReason ?? '-'}
              </Descriptions.Item>
            </Descriptions>
            <div>
              <div
                style={{ display: 'flex', justifyContent: 'space-between', fontSize: 12, marginBottom: 4 }}
              >
                <span className="text-muted">驳回理由（必填，师傅端可见）</span>
                <span className="mono text-muted">{rejectReason.length} / 200</span>
              </div>
              <Input.TextArea
                rows={3}
                maxLength={200}
                value={rejectReason}
                onChange={(e) => setRejectReason(e.target.value)}
                placeholder="例如：工单金额与收费登记一致，未查到客户另付记录"
                style={{ resize: 'none' }}
              />
            </div>
            <Alert
              type="info"
              showIcon
              style={{ marginTop: 12 }}
              message="驳回只改状态，不动金额"
              description="师傅端会看到「已驳回 + 这段理由」；如果核实后确实要改金额，请用「处理 / 调整」。"
            />
          </>
        ) : null}
      </Modal>
    </>
  )
}
