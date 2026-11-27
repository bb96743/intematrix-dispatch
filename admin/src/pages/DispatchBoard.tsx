import { useCallback, useEffect, useMemo, useState } from 'react'
import {
  Alert,
  Badge,
  Button,
  Card,
  Descriptions,
  Divider,
  Empty,
  Input,
  Segmented,
  Select,
  Space,
  Spin,
  Tag,
  Timeline,
  Tooltip,
  Typography,
  message,
} from 'antd'
import {
  AimOutlined,
  CheckCircleOutlined,
  PhoneOutlined,
  ReloadOutlined,
  SearchOutlined,
  SendOutlined,
  SwapOutlined,
  ThunderboltOutlined,
} from '@ant-design/icons'
import dayjs from 'dayjs'
import { dispatchApi, orderApi } from '../api'
import type { Assignment, DispatchCandidate, OrderVO, StatusLog, Technician } from '../types'

const { Text, Paragraph } = Typography

const STATUS_META: Record<string, { color: string; label: string }> = {
  WAIT_DISPATCH: { color: 'orange', label: '待派工' },
  DISPATCHED: { color: 'blue', label: '已派工' },
  ACCEPTED: { color: 'cyan', label: '已接单' },
  ON_THE_WAY: { color: 'geekblue', label: '已出发' },
  IN_SERVICE: { color: 'processing', label: '服务中' },
  COMPLETED: { color: 'green', label: '已完工' },
  REVISITED: { color: 'purple', label: '已回访' },
  CANCELLED: { color: 'red', label: '已取消' },
}

const QUEUE_TABS = [
  { value: 'WAIT_DISPATCH', label: '待派工' },
  { value: 'DISPATCHED', label: '已派待接' },
  { value: 'ACCEPTED', label: '已接单（可改派）' },
]

/** 推荐分项权重，与后端 sys_config 默认值一致，仅用于展示排序 */
const SCORE_PARTS: { key: keyof DispatchCandidate; label: string; weight: string }[] = [
  { key: 'regionScore', label: '区域', weight: '30%' },
  { key: 'skillScore', label: '技能', weight: '25%' },
  { key: 'loadScore', label: '负载', weight: '20%' },
  { key: 'ratingScore', label: '评分', weight: '15%' },
  { key: 'distanceScore', label: '距离', weight: '10%' },
]

function StatusTag({ status, label }: { status: string; label?: string }) {
  const meta = STATUS_META[status] ?? { color: 'default', label: status }
  return (
    <Tag color={meta.color} bordered={false}>
      {label ?? meta.label}
    </Tag>
  )
}

export default function DispatchBoard() {
  const [queueType, setQueueType] = useState('WAIT_DISPATCH')
  const [keyword, setKeyword] = useState('')
  const [orders, setOrders] = useState<OrderVO[]>([])
  const [queueLoading, setQueueLoading] = useState(false)

  const [selected, setSelected] = useState<OrderVO | null>(null)
  const [candidates, setCandidates] = useState<DispatchCandidate[]>([])
  const [recommendLoading, setRecommendLoading] = useState(false)
  const [techs, setTechs] = useState<Technician[]>([])
  const [manualTechId, setManualTechId] = useState<string | undefined>()
  const [reason, setReason] = useState('')
  const [submitting, setSubmitting] = useState(false)

  const [logs, setLogs] = useState<StatusLog[]>([])
  const [assignments, setAssignments] = useState<Assignment[]>([])

  const loadQueue = useCallback(async () => {
    setQueueLoading(true)
    try {
      const res = await dispatchApi.queue({
        status: queueType,
        keyword: keyword.trim() || undefined,
        pageSize: 50,
      })
      setOrders(res.records)
      // 队列刷新后同步选中项状态，避免派完还停在旧数据上
      setSelected((prev) => (prev ? res.records.find((o) => o.id === prev.id) ?? prev : null))
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setQueueLoading(false)
    }
  }, [queueType, keyword])

  useEffect(() => {
    void loadQueue()
  }, [loadQueue])

  useEffect(() => {
    dispatchApi
      .technicians()
      .then(setTechs)
      .catch((e: Error) => message.error(e.message))
  }, [])

  const loadDetail = useCallback(async (order: OrderVO) => {
    setSelected(order)
    setManualTechId(order.technicianId)
    setReason('')
    setCandidates([])
    setLogs([])
    setAssignments([])
    try {
      const tl = await orderApi.timeline(order.id)
      setLogs(tl.statusLogs)
      setAssignments(tl.assignments)
    } catch (e) {
      message.error((e as Error).message)
    }
    if (order.status !== 'ACCEPTED') {
      void loadRecommend(order)
    }
  }, [])

  const loadRecommend = async (order?: OrderVO | null) => {
    const target = order ?? selected
    if (!target) return
    setRecommendLoading(true)
    try {
      const list = await dispatchApi.recommend(target.id)
      setCandidates(list)
      if (list.length === 0) {
        message.warning('没有匹配该工单技能的在岗师傅，请检查技能配置或手工指派')
      }
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setRecommendLoading(false)
    }
  }

  const afterAssign = async (tip: string) => {
    message.success(tip)
    const id = selected?.id
    await loadQueue()
    if (id) {
      const fresh = await orderApi.detail(id)
      setSelected(fresh)
      const tl = await orderApi.timeline(id)
      setLogs(tl.statusLogs)
      setAssignments(tl.assignments)
      setCandidates([])
      setReason('')
    }
  }

  const doAssign = async (c: DispatchCandidate) => {
    if (!selected) return
    setSubmitting(true)
    try {
      await dispatchApi.assign(selected.id, {
        technicianId: c.technicianId,
        assignType: 'AUTO',
        score: c.totalScore,
      })
      await afterAssign(`已派给 ${c.name}（${c.totalScore} 分）`)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setSubmitting(false)
    }
  }

  const doManual = async () => {
    if (!selected) return
    if (!manualTechId) {
      message.warning('请选择师傅')
      return
    }
    const isReassign = selected.status === 'DISPATCHED' || selected.status === 'ACCEPTED'
    if (isReassign && !reason.trim()) {
      message.warning('改派必须填写原因，工单详情会留痕')
      return
    }
    setSubmitting(true)
    try {
      if (isReassign) {
        await dispatchApi.reassign(selected.id, { technicianId: manualTechId, reason: reason.trim() })
        await afterAssign('已改派，原师傅与原因已记入派工时间轴')
      } else {
        await dispatchApi.assign(selected.id, { technicianId: manualTechId, assignType: 'MANUAL' })
        await afterAssign('已手动指派')
      }
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setSubmitting(false)
    }
  }

  const techOptions = useMemo(() => {
    const byCity = new Map<string, Technician[]>()
    for (const t of techs) {
      const list = byCity.get(t.city) ?? []
      list.push(t)
      byCity.set(t.city, list)
    }
    return [...byCity.entries()].map(([city, list]) => ({
      label: city,
      options: list.map((t) => ({
        value: t.id,
        label: `${t.name}（${t.techNo} · ${t.district} · 在手 ${t.currentOrders} 单）`,
      })),
    }))
  }, [techs])

  const timelineItems = useMemo(() => {
    type Row = { time: string; node: React.ReactNode }
    const rows: Row[] = []
    for (const l of logs) {
      rows.push({
        time: l.createdAt,
        node: (
          <div>
            <Space size={6} wrap>
              <Text strong style={{ fontSize: 13 }}>
                {STATUS_META[l.toStatus]?.label ?? l.toStatus}
              </Text>
              <Tag bordered={false} style={{ fontSize: 11 }}>
                {l.client === 'ADMIN' ? '后台' : l.client === 'APP' ? '师傅端' : '系统'}
              </Tag>
              <span className="mono text-muted" style={{ fontSize: 11 }}>
                {dayjs(l.createdAt).format('MM-DD HH:mm:ss')}
              </span>
            </Space>
            {l.remark ? <div className="timeline-remark">{l.remark}</div> : null}
            {l.operatorName ? <div className="timeline-remark">操作人：{l.operatorName}</div> : null}
          </div>
        ),
      })
    }
    for (const a of assignments) {
      const typeLabel =
        a.assignType === 'AUTO' ? '智能派单' : a.assignType === 'MANUAL' ? '手动指派' : '改派'
      rows.push({
        time: a.createdAt,
        node: (
          <div>
            <Space size={6} wrap>
              <Tag color={a.assignType === 'REASSIGN' ? 'purple' : 'geekblue'} bordered={false}>
                {typeLabel}
              </Tag>
              <span className="mono text-muted" style={{ fontSize: 11 }}>
                {dayjs(a.createdAt).format('MM-DD HH:mm:ss')}
              </span>
              {a.score ? <Text type="secondary">推荐分 {a.score}</Text> : null}
            </Space>
            <div className="timeline-remark">
              指派给：{techs.find((t) => t.id === a.toTechId)?.name ?? a.toTechId ?? '-'}
              {a.fromTechId ? `（原 ${techs.find((t) => t.id === a.fromTechId)?.name ?? a.fromTechId}）` : ''}
            </div>
            {a.reason ? <div className="timeline-remark">原因：{a.reason}</div> : null}
          </div>
        ),
      })
    }
    return rows
      .sort((a, b) => dayjs(a.time).valueOf() - dayjs(b.time).valueOf())
      .map((r, i) => ({ key: String(i), color: 'blue', children: r.node }))
  }, [logs, assignments, techs])

  const isReassign = selected?.status === 'DISPATCHED' || selected?.status === 'ACCEPTED'
  const canAssign = selected?.status === 'WAIT_DISPATCH'

  return (
    <>
      <Alert
        type="info"
        showIcon
        style={{ marginBottom: 14 }}
        message="派工台：选单 → 看推荐 → 一键派出去"
        description="推荐分 = 区域 30% + 技能 25% + 负载 20% + 评分 15% + 距离 10%，权重可在系统配置里改。技能不匹配的师傅不会出现在推荐里；改派必须填原因，时间轴与工单详情都能查。"
      />

      <div className="dispatch-layout">
        {/* ------------------------------------------------ 左：待派队列 */}
        <Card className="page-card dispatch-queue-card" bordered bodyStyle={{ padding: 14 }}>
          <div className="dispatch-queue__head">
            <Segmented
              block
              size="small"
              value={queueType}
              onChange={(v) => {
                setQueueType(String(v))
                setSelected(null)
                setCandidates([])
              }}
              options={QUEUE_TABS}
            />
            <Input
              allowClear
              size="small"
              prefix={<SearchOutlined />}
              placeholder="工单号 / 客户 / 地址"
              style={{ marginTop: 10 }}
              value={keyword}
              onChange={(e) => setKeyword(e.target.value)}
              onPressEnter={() => void loadQueue()}
            />
          </div>

          <Spin spinning={queueLoading}>
            <div className="dispatch-queue">
              {orders.length === 0 ? (
                <Empty
                  image={Empty.PRESENTED_IMAGE_SIMPLE}
                  description={queueType === 'WAIT_DISPATCH' ? '没有待派工单，队列已清空' : '暂无工单'}
                />
              ) : (
                orders.map((o) => (
                  <div
                    key={o.id}
                    className={`queue-item${selected?.id === o.id ? ' queue-item--active' : ''}`}
                    onClick={() => void loadDetail(o)}
                  >
                    <div className="queue-item__row">
                      <span className="mono queue-item__no">{o.orderNo}</span>
                      <StatusTag status={o.status} label={o.statusLabel} />
                    </div>
                    <div className="queue-item__title">
                      {o.productType} · {o.serviceType}
                      {o.technicianName ? (
                        <Text type="secondary" style={{ fontSize: 12 }}>
                          {' '}
                          / {o.technicianName}
                        </Text>
                      ) : null}
                    </div>
                    <div className="queue-item__meta">
                      <span>
                        {o.city}
                        {o.district}
                      </span>
                      <span>{o.customerName}</span>
                    </div>
                    <div className="queue-item__foot">
                      <span className="text-muted">
                        {o.requireTime ? `期望 ${dayjs(o.requireTime).format('MM-DD HH:mm')}` : '时间不限'}
                      </span>
                      {o.dispatchCount > 0 ? (
                        <Tag bordered={false} color="default" style={{ fontSize: 10 }}>
                          改派 {o.dispatchCount} 次
                        </Tag>
                      ) : null}
                    </div>
                  </div>
                ))
              )}
            </div>
          </Spin>

          <div className="dispatch-queue__foot">
            <Text type="secondary" style={{ fontSize: 12 }}>
              共 {orders.length} 单
            </Text>
            <Button size="small" type="text" icon={<ReloadOutlined />} onClick={() => void loadQueue()}>
              刷新
            </Button>
          </div>
        </Card>

        {/* ------------------------------------------------ 右：工单 + 推荐 */}
        <div className="dispatch-main">
          {!selected ? (
            <Card className="page-card" bordered>
              <Empty
                image={Empty.PRESENTED_IMAGE_SIMPLE}
                description="从左侧队列选一条工单，即可看到系统推荐的师傅"
              />
            </Card>
          ) : (
            <>
              <Card className="page-card" bordered>
                <div className="dispatch-order__head">
                  <div>
                    <Space size={8} wrap>
                      <span className="mono" style={{ fontSize: 15, fontWeight: 600 }}>
                        {selected.orderNo}
                      </span>
                      <StatusTag status={selected.status} label={selected.statusLabel} />
                      {selected.checkinAbnormal ? (
                        <Tag color="warning" bordered={false}>
                          异常打卡
                        </Tag>
                      ) : null}
                    </Space>
                    <div className="dispatch-order__title">
                      {selected.productType} · {selected.serviceType}
                      <Text type="secondary">
                        {' '}
                        · {selected.customerName} {selected.customerPhone}
                      </Text>
                    </div>
                  </div>
                  <Space>
                    {selected.status !== 'ACCEPTED' ? (
                      <Button
                        type="primary"
                        ghost
                        icon={<ThunderboltOutlined />}
                        loading={recommendLoading}
                        onClick={() => void loadRecommend()}
                      >
                        智能推荐
                      </Button>
                    ) : null}
                    <Button
                      icon={<ReloadOutlined />}
                      onClick={() => selected && void loadDetail(selected)}
                    >
                      刷新
                    </Button>
                  </Space>
                </div>

                <Descriptions column={3} size="small" style={{ marginTop: 12 }}>
                  <Descriptions.Item label="服务地址" span={2}>
                    {selected.city}
                    {selected.district}
                    {selected.address}
                  </Descriptions.Item>
                  <Descriptions.Item label="期望时间">
                    {selected.requireTime ? dayjs(selected.requireTime).format('YYYY-MM-DD HH:mm') : '不限'}
                  </Descriptions.Item>
                  <Descriptions.Item label="当前师傅">
                    {selected.technicianName ?? '未指派'}
                    {selected.technicianPhone ? (
                      <Text type="secondary" className="mono">
                        {' '}
                        {selected.technicianPhone}
                      </Text>
                    ) : null}
                  </Descriptions.Item>
                  <Descriptions.Item label="上门费">
                    <span className="mono">¥{Number(selected.doorFee ?? 0).toFixed(2)}</span>
                  </Descriptions.Item>
                  <Descriptions.Item label="改派次数">{selected.dispatchCount ?? 0}</Descriptions.Item>
                  {selected.remark ? (
                    <Descriptions.Item label="备注" span={3}>
                      {selected.remark}
                    </Descriptions.Item>
                  ) : null}
                </Descriptions>
              </Card>

              <Card
                className="page-card"
                bordered
                style={{ marginTop: 14 }}
                title={
                  <Space size={6}>
                    <AimOutlined style={{ color: '#1f6feb' }} />
                    <span>推荐师傅 Top3</span>
                    <Text type="secondary" style={{ fontSize: 12, fontWeight: 400 }}>
                      按综合得分排序，技能不匹配的不参与推荐
                    </Text>
                  </Space>
                }
              >
                {recommendLoading ? (
                  <div style={{ padding: 30, textAlign: 'center' }}>
                    <Spin />
                  </div>
                ) : selected.status === 'ACCEPTED' ? (
                  <Empty
                    image={Empty.PRESENTED_IMAGE_SIMPLE}
                    description="师傅已接单，如需换人请用下方改派（会记入派工时间轴）"
                  />
                ) : candidates.length === 0 ? (
                  <Empty
                    image={Empty.PRESENTED_IMAGE_SIMPLE}
                    description="点右上角「智能推荐」生成候选，或直接在下方手动指派"
                  />
                ) : (
                  <div className="candidate-grid">
                    {candidates.map((c, idx) => (
                      <div key={c.technicianId} className={`candidate${idx === 0 ? ' candidate--best' : ''}`}>
                        <div className="candidate__head">
                          <div>
                            <div className="candidate__name">
                              {idx === 0 ? <Badge color="#fa8c16" /> : null}
                              {c.name}
                              <Text type="secondary" className="mono" style={{ fontSize: 11, marginLeft: 6 }}>
                                {c.techNo}
                              </Text>
                            </div>
                            <div className="candidate__meta">
                              {c.city}·{c.district} · 在手 {c.currentOrders} 单
                              {c.distanceKm != null ? ` · ${c.distanceKm} km` : ''}
                            </div>
                          </div>
                          <Tooltip title="综合得分（各分项加权）">
                            <div className="candidate__score">
                              {Number(c.totalScore).toFixed(1)}
                              <span>分</span>
                            </div>
                          </Tooltip>
                        </div>

                        <div className="candidate__bars">
                          {SCORE_PARTS.map((p) => {
                            const v = Number(c[p.key] ?? 0)
                            return (
                              <div key={String(p.key)} className="score-bar">
                                <span className="score-bar__label">
                                  {p.label}
                                  <em>{p.weight}</em>
                                </span>
                                <div className="score-bar__track">
                                  <div className="score-bar__fill" style={{ width: `${Math.max(2, v)}%` }} />
                                </div>
                                <span className="score-bar__value">{v.toFixed(0)}</span>
                              </div>
                            )
                          })}
                        </div>

                        <div className="candidate__reasons">
                          {c.reasons?.map((r) => (
                            <Tag key={r} bordered={false}>
                              {r}
                            </Tag>
                          ))}
                        </div>

                        <div className="candidate__actions">
                          <span className="text-muted" style={{ fontSize: 12 }}>
                            <PhoneOutlined /> {c.phone}
                          </span>
                          <Button
                            type="primary"
                            size="small"
                            icon={<SendOutlined />}
                            loading={submitting}
                            disabled={!canAssign}
                            onClick={() => void doAssign(c)}
                          >
                            {canAssign ? '派给 TA' : '仅待派工可派'}
                          </Button>
                        </div>
                      </div>
                    ))}
                  </div>
                )}
              </Card>

              <Card
                className="page-card"
                bordered
                style={{ marginTop: 14 }}
                title={
                  <Space size={6}>
                    {isReassign ? <SwapOutlined style={{ color: '#722ed1' }} /> : <CheckCircleOutlined style={{ color: '#1f6feb' }} />}
                    <span>{isReassign ? '改派（必填原因）' : '手动指派'}</span>
                  </Space>
                }
              >
                <Space.Compact style={{ width: '100%', maxWidth: 640 }}>
                  <Select
                    showSearch
                    style={{ flex: 1 }}
                    placeholder="按城市分组选在岗师傅"
                    value={manualTechId}
                    onChange={setManualTechId}
                    options={techOptions}
                    optionFilterProp="label"
                    allowClear
                  />
                  <Button
                    type="primary"
                    icon={isReassign ? <SwapOutlined /> : <SendOutlined />}
                    loading={submitting}
                    onClick={() => void doManual()}
                    disabled={!canAssign && !isReassign}
                  >
                    {isReassign ? '确认改派' : '指派'}
                  </Button>
                </Space.Compact>

                {isReassign ? (
                  <Input.TextArea
                    style={{ marginTop: 10, maxWidth: 640 }}
                    rows={2}
                    maxLength={120}
                    showCount
                    placeholder="改派原因（必填），例如：原师傅临时请假，转派同区师傅"
                    value={reason}
                    onChange={(e) => setReason(e.target.value)}
                  />
                ) : (
                  <Paragraph type="secondary" style={{ fontSize: 12, marginTop: 8, marginBottom: 0 }}>
                    手动指派不校验推荐分，但会校验在岗与技能；派错人时改派留痕，责任可追溯。
                  </Paragraph>
                )}
              </Card>

              <Card
                className="page-card"
                bordered
                style={{ marginTop: 14 }}
                title="派工时间轴"
                extra={
                  <Text type="secondary" style={{ fontSize: 12 }}>
                    状态流转与每次派单 / 改派全部留痕
                  </Text>
                }
              >
                {timelineItems.length === 0 ? (
                  <Empty image={Empty.PRESENTED_IMAGE_SIMPLE} description="暂无记录" />
                ) : (
                  <Timeline items={timelineItems} />
                )}
                <Divider style={{ margin: '8px 0 0' }} />
              </Card>
            </>
          )}
        </div>
      </div>
    </>
  )
}
