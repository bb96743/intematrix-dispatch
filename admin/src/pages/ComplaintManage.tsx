import { useCallback, useEffect, useState } from 'react'
import {
  Alert,
  Button,
  Card,
  Col,
  Descriptions,
  Drawer,
  Input,
  Modal,
  Row,
  Select,
  Space,
  Table,
  Tag,
  Timeline,
  Typography,
  message,
} from 'antd'
import type { ColumnsType } from 'antd/es/table'
import { PlusOutlined, ReloadOutlined, SearchOutlined } from '@ant-design/icons'
import dayjs from 'dayjs'
import { complaintApi } from '../api'
import OrderDetailDrawer, { ORDER_STATUS_META } from '../components/OrderDetailDrawer'
import { hasPermission } from '../store/auth'
import type { ComplaintDetailVO, ComplaintStatus, ComplaintVO } from '../types'

const { Text } = Typography

const STATUS_META: Record<ComplaintStatus, { color: string; label: string }> = {
  PENDING: { color: 'red', label: '待处理' },
  PROCESSING: { color: 'blue', label: '处理中' },
  RESOLVED: { color: 'green', label: '已解决' },
  CLOSED: { color: 'default', label: '已关闭' },
}

const NEXT: Record<ComplaintStatus, ComplaintStatus | null> = {
  PENDING: 'PROCESSING',
  PROCESSING: 'RESOLVED',
  RESOLVED: 'CLOSED',
  CLOSED: null,
}

const TYPES = ['服务质量', '服务态度', '收费争议', '时效', '其他']

const fmt = (v?: string) => (v ? dayjs(v).format('YYYY-MM-DD HH:mm') : '-')

export default function ComplaintManage() {
  const canHandle = hasPermission('complaint:handle')
  const canViewOrder = hasPermission('order:view')

  const [rows, setRows] = useState<ComplaintVO[]>([])
  const [total, setTotal] = useState(0)
  const [loading, setLoading] = useState(false)
  const [pageNo, setPageNo] = useState(1)
  const [pageSize, setPageSize] = useState(10)
  const [status, setStatus] = useState<string | undefined>()
  const [type, setType] = useState<string | undefined>()
  const [keyword, setKeyword] = useState('')
  const [summary, setSummary] = useState<Record<string, number>>({})

  const [detailData, setDetailData] = useState<ComplaintDetailVO | null>(null)
  const [detailOpen, setDetailOpen] = useState(false)
  const [detailLoading, setDetailLoading] = useState(false)
  const [orderId, setOrderId] = useState<string | null>(null)
  const [orderOpen, setOrderOpen] = useState(false)

  const [handleTarget, setHandleTarget] = useState<ComplaintVO | null>(null)
  const [note, setNote] = useState('')
  const [handling, setHandling] = useState(false)
  const [createOpen, setCreateOpen] = useState(false)
  const [createOrderNo, setCreateOrderNo] = useState('')
  const [createType, setCreateType] = useState('服务质量')
  const [createContent, setCreateContent] = useState('')
  const [creating, setCreating] = useState(false)

  const load = useCallback(async () => {
    setLoading(true)
    try {
      const res = await complaintApi.page({
        pageNo,
        pageSize,
        status,
        type,
        keyword: keyword.trim() || undefined,
      })
      setRows(res.records)
      setTotal(res.total)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setLoading(false)
    }
  }, [pageNo, pageSize, status, type, keyword])

  const loadSummary = useCallback(async () => {
    try {
      setSummary(await complaintApi.summary())
    } catch {
      // 汇总失败不阻塞列表
    }
  }, [])

  useEffect(() => {
    void load()
  }, [load])

  useEffect(() => {
    void loadSummary()
  }, [loadSummary])

  const refresh = () => {
    void load()
    void loadSummary()
  }

  const openDetail = async (id: string) => {
    setDetailOpen(true)
    setDetailLoading(true)
    setDetailData(null)
    try {
      setDetailData(await complaintApi.detail(id))
    } catch (e) {
      message.error((e as Error).message)
      setDetailOpen(false)
    } finally {
      setDetailLoading(false)
    }
  }

  const submitHandle = async () => {
    if (!handleTarget) return
    const next = NEXT[handleTarget.status]
    if (!next) return
    if (next === 'RESOLVED' && !note.trim()) {
      message.warning('请填写处理结果后再标记已解决')
      return
    }
    setHandling(true)
    try {
      const updated = await complaintApi.handle(handleTarget.id, next, note.trim() || undefined)
      message.success(`已更新为「${STATUS_META[next].label}」`)
      setHandleTarget(null)
      refresh()
      if (detailOpen) setDetailData(updated)
    } catch (e) {
      message.error((e as Error).message)
      refresh()
    } finally {
      setHandling(false)
    }
  }

  const create = async () => {
    if (!createOrderNo.trim()) {
      message.warning('请填写关联工单号')
      return
    }
    if (!createContent.trim()) {
      message.warning('请填写投诉内容')
      return
    }
    setCreating(true)
    try {
      const res = await complaintApi.create({
        orderNo: createOrderNo.trim(),
        type: createType,
        content: createContent.trim(),
      })
      message.success(`已登记投诉 ${res.complaintNo}`)
      setCreateOpen(false)
      refresh()
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setCreating(false)
    }
  }

  const columns: ColumnsType<ComplaintVO> = [
    {
      title: '投诉号 / 时间',
      dataIndex: 'complaintNo',
      width: 190,
      render: (v: string, r) => (
        <div>
          <a className="mono" onClick={() => void openDetail(r.id)}>
            {v}
          </a>
          <div className="text-muted mono" style={{ fontSize: 11 }}>
            {fmt(r.createdAt)}
          </div>
        </div>
      ),
    },
    {
      title: '状态',
      dataIndex: 'status',
      width: 92,
      render: (v: ComplaintStatus) => (
        <Tag color={STATUS_META[v].color} bordered={false}>
          {STATUS_META[v].label}
        </Tag>
      ),
    },
    {
      title: '类型 / 来源',
      width: 130,
      render: (_, r) => (
        <Space size={4} wrap>
          <Tag bordered={false}>{r.type}</Tag>
          <Text type="secondary" style={{ fontSize: 11 }}>
            {r.source === 'REVISIT' ? '回访转入' : '人工登记'}
          </Text>
        </Space>
      ),
    },
    {
      title: '投诉内容',
      dataIndex: 'content',
      ellipsis: true,
    },
    {
      title: '客户',
      width: 150,
      render: (_, r) => (
        <div>
          <div>{r.customerName ?? '-'}</div>
          <Text type="secondary" className="mono">
            {r.customerPhone ?? '-'}
          </Text>
        </div>
      ),
    },
    {
      title: '关联工单',
      dataIndex: 'orderNo',
      width: 160,
      render: (v: string, r) =>
        v ? (
          <a
            className="mono"
            onClick={() => {
              setOrderId(r.orderId ?? null)
              setOrderOpen(true)
            }}
          >
            {v}
          </a>
        ) : (
          <Text type="secondary">未关联</Text>
        ),
    },
    {
      title: '师傅',
      dataIndex: 'technicianName',
      width: 100,
      render: (v: string) => v || <Text type="secondary">-</Text>,
    },
    {
      title: '操作',
      width: 130,
      fixed: 'right',
      render: (_, r) => (
        <Space size={0}>
          <Button type="link" size="small" onClick={() => void openDetail(r.id)}>
            详情
          </Button>
          {canHandle && NEXT[r.status] ? (
            <Button type="link" size="small" onClick={() => openHandle(r)}>
              {r.status === 'PENDING' ? '受理' : r.status === 'PROCESSING' ? '解决' : '关闭'}
            </Button>
          ) : null}
        </Space>
      ),
    },
  ]

  const openHandle = (r: ComplaintVO) => {
    setHandleTarget(r)
    setNote(r.status === 'RESOLVED' ? '处理完成，关闭投诉' : '')
  }

  return (
    <Card className="page-card" bordered>
      <Row gutter={12} style={{ marginBottom: 16 }}>
        {(['PENDING', 'PROCESSING', 'RESOLVED', 'CLOSED'] as ComplaintStatus[]).map((key) => (
          <Col flex="1" key={key}>
            <div
              className="part-stat"
              style={{ borderTop: `3px solid ${key === 'PENDING' ? '#cf1322' : key === 'PROCESSING' ? '#1f6feb' : key === 'RESOLVED' ? '#389e0d' : '#8c8c8c'}` }}
            >
              <div className="part-stat__value">{summary[key.toLowerCase()] ?? 0}</div>
              <div className="part-stat__label">{STATUS_META[key].label}</div>
            </div>
          </Col>
        ))}
      </Row>

      <div className="page-toolbar">
        <Select
          allowClear
          placeholder="投诉状态"
          style={{ width: 130 }}
          value={status}
          onChange={(v) => {
            setStatus(v)
            setPageNo(1)
          }}
          options={Object.entries(STATUS_META).map(([value, meta]) => ({ value, label: meta.label }))}
        />
        <Select
          allowClear
          placeholder="投诉类型"
          style={{ width: 130 }}
          value={type}
          onChange={(v) => {
            setType(v)
            setPageNo(1)
          }}
          options={TYPES.map((v) => ({ value: v, label: v }))}
        />
        <Input
          allowClear
          prefix={<SearchOutlined />}
          placeholder="投诉号 / 工单号 / 客户 / 师傅"
          style={{ width: 270 }}
          value={keyword}
          onChange={(e) => setKeyword(e.target.value)}
          onPressEnter={() => {
            setPageNo(1)
            void load()
          }}
        />
        <Button type="primary" onClick={() => { setPageNo(1); void load() }}>
          查询
        </Button>
        <Button icon={<ReloadOutlined />} onClick={refresh}>
          刷新
        </Button>
        <div className="page-toolbar__spacer" />
        {canHandle ? (
          <Button
            type="primary"
            icon={<PlusOutlined />}
            onClick={() => {
              setCreateOrderNo('')
              setCreateType('服务质量')
              setCreateContent('')
              setCreateOpen(true)
            }}
          >
            登记投诉
          </Button>
        ) : null}
        <Text type="secondary" style={{ fontSize: 12 }}>
          共 {total} 条
        </Text>
      </div>

      <div className="page-hint">
        投诉按「待处理 → 处理中 → 已解决 → 已关闭」逐级处理；每次操作都会写入处理记录，关闭后不可再次变更。
      </div>

      <Table<ComplaintVO>
        rowKey="id"
        size="middle"
        loading={loading}
        columns={columns}
        dataSource={rows}
        scroll={{ x: 1280 }}
        pagination={{
          current: pageNo,
          pageSize,
          total,
          showSizeChanger: true,
          showTotal: (t) => `共 ${t} 条`,
          onChange: (p, s) => {
            setPageNo(p)
            setPageSize(s)
          },
        }}
      />

      <Drawer
        width={680}
        open={detailOpen}
        onClose={() => setDetailOpen(false)}
        title={detailData ? `投诉 ${detailData.complaint.complaintNo}` : '投诉详情'}
        loading={detailLoading}
        extra={
          detailData && canHandle && NEXT[detailData.complaint.status] ? (
            <Button type="primary" onClick={() => openHandle(detailData.complaint)}>
              {detailData.complaint.status === 'PENDING'
                ? '受理投诉'
                : detailData.complaint.status === 'PROCESSING'
                  ? '标记已解决'
                  : '关闭投诉'}
            </Button>
          ) : null
        }
      >
        {detailData ? (
          <>
            <Space size={8} style={{ marginBottom: 14 }}>
              <Tag color={STATUS_META[detailData.complaint.status].color} bordered={false}>
                {STATUS_META[detailData.complaint.status].label}
              </Tag>
              <Tag bordered={false}>{detailData.complaint.type}</Tag>
              <Text type="secondary">
                {detailData.complaint.source === 'REVISIT' ? '回访转入' : '人工登记'}
              </Text>
            </Space>

            <Descriptions column={2} size="small" bordered>
              <Descriptions.Item label="客户">
                {detailData.complaint.customerName ?? '-'} · {detailData.complaint.customerPhone ?? '-'}
              </Descriptions.Item>
              <Descriptions.Item label="负责师傅">
                {detailData.complaint.technicianName ?? '-'} {detailData.complaint.techNo ?? ''}
              </Descriptions.Item>
              <Descriptions.Item label="关联工单" span={2}>
                {detailData.complaint.orderNo ? (
                  <Space>
                    <a
                      className="mono"
                      onClick={() => {
                        setOrderId(detailData.complaint.orderId ?? null)
                        setOrderOpen(true)
                      }}
                    >
                      {detailData.complaint.orderNo}
                    </a>
                    <Tag bordered={false}>
                      {ORDER_STATUS_META[detailData.complaint.orderStatus ?? '']?.label ?? detailData.complaint.orderStatus ?? '-'}
                    </Tag>
                  </Space>
                ) : (
                  '未关联'
                )}
              </Descriptions.Item>
              <Descriptions.Item label="投诉内容" span={2}>
                {detailData.complaint.content}
              </Descriptions.Item>
              {detailData.complaint.handleResult ? (
                <Descriptions.Item label="处理结果" span={2}>
                  {detailData.complaint.handleResult}
                </Descriptions.Item>
              ) : null}
              <Descriptions.Item label="当前处理人">
                {detailData.complaint.handlerName ?? '-'}
              </Descriptions.Item>
              <Descriptions.Item label="解决时间">
                <span className="mono">{fmt(detailData.complaint.handledAt)}</span>
              </Descriptions.Item>
            </Descriptions>

            <div className="detail-section-title">处理记录（{detailData.records.length}）</div>
            <Timeline
              items={detailData.records.map((r) => ({
                color: r.toStatus === 'CLOSED' ? 'gray' : r.toStatus === 'RESOLVED' ? 'green' : 'blue',
                children: (
                  <div>
                    <Space size={6}>
                      <Text strong style={{ fontSize: 13 }}>
                        {r.fromStatus ? `${STATUS_META[r.fromStatus as ComplaintStatus]?.label ?? r.fromStatus} → ` : '新建 '}
                        {STATUS_META[r.toStatus]?.label ?? r.toStatus}
                      </Text>
                      <span className="text-muted mono" style={{ fontSize: 11 }}>
                        {dayjs(r.createdAt).format('MM-DD HH:mm:ss')}
                      </span>
                    </Space>
                    <div className="timeline-remark">{r.content}</div>
                    <div className="timeline-remark">操作人：{r.operatorName}</div>
                  </div>
                ),
              }))}
            />
          </>
        ) : null}
      </Drawer>

      <Modal
        title={handleTarget ? `${STATUS_META[NEXT[handleTarget.status] ?? 'PENDING'].label} · ${handleTarget.complaintNo}` : '处理投诉'}
        open={!!handleTarget}
        onOk={submitHandle}
        onCancel={() => setHandleTarget(null)}
        okText="确认提交"
        confirmLoading={handling}
        width={560}
      >
        {handleTarget ? (
          <>
            <Alert
              type={NEXT[handleTarget.status] === 'RESOLVED' ? 'success' : 'info'}
              showIcon
              style={{ marginBottom: 14 }}
              message="本次操作会写入处理记录，且不能回退到上一状态"
            />
            <div style={{ marginBottom: 8 }}>
              {NEXT[handleTarget.status] === 'RESOLVED' ? '处理结果（必填）' : '处理说明（选填）'}
            </div>
            <Input.TextArea
              rows={4}
              maxLength={500}
              showCount
              value={note}
              onChange={(e) => setNote(e.target.value)}
              placeholder={
                NEXT[handleTarget.status] === 'RESOLVED'
                  ? '例如：已安排师傅上门返工，客户确认解决'
                  : '例如：已联系客户核实情况'
              }
            />
          </>
        ) : null}
      </Modal>

      <Modal
        title="登记投诉"
        open={createOpen}
        onOk={create}
        onCancel={() => setCreateOpen(false)}
        okText="登记"
        confirmLoading={creating}
        width={560}
      >
        <div style={{ marginBottom: 8 }}>关联工单号（必填）</div>
        <Input
          style={{ marginBottom: 14 }}
          value={createOrderNo}
          onChange={(e) => setCreateOrderNo(e.target.value)}
          placeholder="例如：WO20261125001"
        />
        <div style={{ marginBottom: 8 }}>投诉类型</div>
        <Select
          style={{ width: '100%', marginBottom: 14 }}
          value={createType}
          onChange={setCreateType}
          options={TYPES.map((v) => ({ value: v, label: v }))}
        />
        <div style={{ marginBottom: 8 }}>投诉内容（必填）</div>
        <Input.TextArea
          rows={4}
          maxLength={500}
          showCount
          value={createContent}
          onChange={(e) => setCreateContent(e.target.value)}
          placeholder="请描述客户反映的问题"
        />
      </Modal>

      {canViewOrder ? (
        <OrderDetailDrawer orderId={orderId} open={orderOpen} onClose={() => setOrderOpen(false)} />
      ) : null}
    </Card>
  )
}
