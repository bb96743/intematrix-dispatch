import { useCallback, useEffect, useState } from 'react'
import {
  Alert,
  Button,
  Card,
  Col,
  DatePicker,
  Input,
  Modal,
  Popconfirm,
  Rate,
  Row,
  Select,
  Space,
  Table,
  Tag,
  Tooltip,
  Typography,
  message,
} from 'antd'
import type { ColumnsType } from 'antd/es/table'
import { ReloadOutlined, SearchOutlined, SyncOutlined } from '@ant-design/icons'
import dayjs, { Dayjs } from 'dayjs'
import { revisitApi } from '../api'
import OrderDetailDrawer from '../components/OrderDetailDrawer'
import { hasPermission } from '../store/auth'
import type { RevisitSummaryVO, RevisitVO } from '../types'

const { Text } = Typography

const DUE_COLOR: Record<string, string> = {
  OVERDUE: 'red',
  TODAY: 'orange',
  FUTURE: 'blue',
  DONE: 'green',
}

const COMPLAINT_TYPES = ['服务质量', '服务态度', '收费争议', '时效', '其他']

export default function RevisitManage() {
  const canHandle = hasPermission('revisit:handle')
  const canComplaint = canHandle && hasPermission('complaint:handle')

  const [rows, setRows] = useState<RevisitVO[]>([])
  const [total, setTotal] = useState(0)
  const [loading, setLoading] = useState(false)
  const [pageNo, setPageNo] = useState(1)
  const [pageSize, setPageSize] = useState(10)
  const [status, setStatus] = useState<string | undefined>()
  const [due, setDue] = useState<string | undefined>()
  const [range, setRange] = useState<[Dayjs | null, Dayjs | null] | null>(null)
  const [keyword, setKeyword] = useState('')
  const [summary, setSummary] = useState<RevisitSummaryVO>({ pending: 0, overdue: 0, today: 0, doneToday: 0 })

  const [submitTarget, setSubmitTarget] = useState<RevisitVO | null>(null)
  const [score, setScore] = useState(0)
  const [content, setContent] = useState('')
  const [submitting, setSubmitting] = useState(false)
  const [complaintTarget, setComplaintTarget] = useState<RevisitVO | null>(null)
  const [complaintType, setComplaintType] = useState('服务质量')
  const [complaintContent, setComplaintContent] = useState('')
  const [complaining, setComplaining] = useState(false)
  const [detailId, setDetailId] = useState<string | null>(null)
  const [detailOpen, setDetailOpen] = useState(false)
  const [backfilling, setBackfilling] = useState(false)

  const load = useCallback(async () => {
    setLoading(true)
    try {
      const res = await revisitApi.page({
        pageNo,
        pageSize,
        status,
        due,
        keyword: keyword.trim() || undefined,
        startDate: range?.[0] ? range[0].format('YYYY-MM-DD') : undefined,
        endDate: range?.[1] ? range[1].format('YYYY-MM-DD') : undefined,
      })
      setRows(res.records)
      setTotal(res.total)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setLoading(false)
    }
  }, [pageNo, pageSize, status, due, keyword, range])

  const loadSummary = useCallback(async () => {
    try {
      setSummary(await revisitApi.summary())
    } catch {
      // 列表已给出明确错误，汇总静默降级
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

  const submit = async () => {
    if (!submitTarget) return
    if (!score) {
      message.warning('请给客户评分')
      return
    }
    if (!content.trim()) {
      message.warning('请填写回访记录')
      return
    }
    setSubmitting(true)
    try {
      await revisitApi.submit(submitTarget.id, { score, content: content.trim() })
      message.success('回访完成，工单已更新为「已回访」')
      setSubmitTarget(null)
      refresh()
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setSubmitting(false)
    }
  }

  const toComplaint = async () => {
    if (!complaintTarget) return
    if (!complaintContent.trim()) {
      message.warning('请填写投诉内容')
      return
    }
    setComplaining(true)
    try {
      const res = await revisitApi.toComplaint(complaintTarget.id, {
        type: complaintType,
        content: complaintContent.trim(),
      })
      message.success(`已转投诉 ${res.complaintNo}`)
      setComplaintTarget(null)
      refresh()
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setComplaining(false)
    }
  }

  const backfill = async () => {
    setBackfilling(true)
    try {
      const res = await revisitApi.backfill()
      if (res.created > 0) {
        message.success(`已补建 ${res.created} 条回访任务`)
        refresh()
      } else {
        message.info('没有缺失的回访任务')
      }
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setBackfilling(false)
    }
  }

  const columns: ColumnsType<RevisitVO> = [
    {
      title: '计划回访',
      dataIndex: 'planDate',
      width: 142,
      render: (v: string, r) => (
        <Space direction="vertical" size={2}>
          <span className="mono">{dayjs(v).format('MM-DD HH:mm')}</span>
          <Tag color={DUE_COLOR[r.dueState]} bordered={false} style={{ width: 'fit-content' }}>
            {r.dueLabel}
          </Tag>
        </Space>
      ),
    },
    {
      title: '工单 / 客户',
      width: 210,
      render: (_, r) => (
        <div>
          <a
            className="mono"
            onClick={() => {
              setDetailId(r.orderId)
              setDetailOpen(true)
            }}
          >
            {r.orderNo}
          </a>
          <div className="text-muted" style={{ fontSize: 12 }}>
            {r.customerName} · {r.customerPhone}
          </div>
        </div>
      ),
    },
    {
      title: '师傅',
      width: 120,
      render: (_, r) => (
        <Space size={4}>
          <span>{r.technicianName ?? '-'}</span>
          {r.techNo ? <Text type="secondary" className="mono">{r.techNo}</Text> : null}
        </Space>
      ),
    },
    {
      title: '服务项目',
      width: 140,
      render: (_, r) => `${r.productType ?? ''} / ${r.serviceType ?? ''}`,
    },
    {
      title: '评分',
      dataIndex: 'score',
      width: 150,
      render: (v: number, r) =>
        r.status === 'DONE' ? (
          <Rate disabled value={v} style={{ fontSize: 14 }} />
        ) : (
          <Text type="secondary">待回访</Text>
        ),
    },
    {
      title: '回访记录',
      dataIndex: 'content',
      ellipsis: true,
      render: (v: string) => v || <Text type="secondary">-</Text>,
    },
    {
      title: '操作',
      width: 170,
      fixed: 'right',
      render: (_, r) => (
        <Space size={0}>
          {r.status === 'PENDING' && canHandle ? (
            <Button
              type="link"
              size="small"
              onClick={() => {
                setSubmitTarget(r)
                setScore(0)
                setContent('')
              }}
            >
              录入回访
            </Button>
          ) : null}
          {r.status === 'DONE' && !r.complaintId && canComplaint ? (
            <Button
              type="link"
              size="small"
              onClick={() => {
                setComplaintTarget(r)
                setComplaintType('服务质量')
                setComplaintContent(r.content ?? '')
              }}
            >
              转投诉
            </Button>
          ) : null}
          {r.complaintId ? (
            <Tooltip title="该回访已转投诉">
              <Tag color="red" bordered={false}>
                已转投诉
              </Tag>
            </Tooltip>
          ) : null}
          <Button
            type="link"
            size="small"
            onClick={() => {
              setDetailId(r.orderId)
              setDetailOpen(true)
            }}
          >
            工单
          </Button>
        </Space>
      ),
    },
  ]

  return (
    <Card className="page-card" bordered>
      <Row gutter={12} style={{ marginBottom: 16 }}>
        {[
          { label: '待回访', value: summary.pending, color: '#1f6feb' },
          { label: '已逾期', value: summary.overdue, color: '#cf1322' },
          { label: '今日到期', value: summary.today, color: '#d46b08' },
          { label: '今日已完成', value: summary.doneToday, color: '#389e0d' },
        ].map((item) => (
          <Col flex="1" key={item.label}>
            <div className="part-stat">
              <div className="part-stat__value" style={{ color: item.color }}>
                {item.value}
              </div>
              <div className="part-stat__label">{item.label}</div>
            </div>
          </Col>
        ))}
      </Row>

      <div className="page-toolbar">
        <Select
          allowClear
          placeholder="回访状态"
          style={{ width: 130 }}
          value={status}
          onChange={(v) => {
            setStatus(v)
            setPageNo(1)
          }}
          options={[
            { value: 'PENDING', label: '待回访' },
            { value: 'DONE', label: '已回访' },
          ]}
        />
        <Select
          allowClear
          placeholder="到期情况"
          style={{ width: 130 }}
          value={due}
          onChange={(v) => {
            setDue(v)
            setPageNo(1)
          }}
          options={[
            { value: 'OVERDUE', label: '已逾期' },
            { value: 'TODAY', label: '今日到期' },
          ]}
        />
        <DatePicker.RangePicker
          value={range}
          onChange={(v) => {
            setRange(v)
            setPageNo(1)
          }}
        />
        <Input
          allowClear
          prefix={<SearchOutlined />}
          placeholder="工单号 / 客户 / 电话 / 师傅"
          style={{ width: 250 }}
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
          <Popconfirm
            title="补建缺失任务"
            description="扫描所有已完工但没有回访任务的工单，按实际完工日补建 T+1 任务。"
            onConfirm={backfill}
          >
            <Button icon={<SyncOutlined />} loading={backfilling}>
              补建任务
            </Button>
          </Popconfirm>
        ) : null}
        <Text type="secondary" style={{ fontSize: 12 }}>
          共 {total} 条
        </Text>
      </div>

      <div className="page-hint">
        T+1 按实际完工日计算；提交回访后工单才会从「已完工」变为「已回访」。评分不超过 3 星时，建议核实后转投诉。
      </div>

      <Table<RevisitVO>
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

      <Modal
        title={submitTarget ? `录入回访 · ${submitTarget.orderNo}` : '录入回访'}
        open={!!submitTarget}
        onOk={submit}
        onCancel={() => setSubmitTarget(null)}
        okText="提交回访"
        confirmLoading={submitting}
        width={560}
      >
        {submitTarget ? (
          <>
            <Alert
              type={score > 0 && score <= 3 ? 'warning' : 'info'}
              showIcon
              style={{ marginBottom: 14 }}
              message={score > 0 && score <= 3 ? '低分回访：请记录具体问题，提交后可转投诉' : '回访结果会同步更新工单状态'}
            />
            <div className="text-muted" style={{ marginBottom: 8 }}>
              {submitTarget.customerName} · {submitTarget.productType} / {submitTarget.serviceType} ·{' '}
              {submitTarget.technicianName ?? '未指派'}
            </div>
            <div style={{ marginBottom: 8 }}>客户评分</div>
            <Rate value={score} onChange={setScore} style={{ fontSize: 24, marginBottom: 18 }} />
            <div style={{ marginBottom: 8 }}>回访记录（必填）</div>
            <Input.TextArea
              rows={4}
              maxLength={500}
              showCount
              value={content}
              onChange={(e) => setContent(e.target.value)}
              placeholder="例如：客户反馈安装规范、讲解清楚，无遗留问题"
            />
          </>
        ) : null}
      </Modal>

      <Modal
        title={complaintTarget ? `回访转投诉 · ${complaintTarget.orderNo}` : '回访转投诉'}
        open={!!complaintTarget}
        onOk={toComplaint}
        onCancel={() => setComplaintTarget(null)}
        okText="确认转投诉"
        confirmLoading={complaining}
        width={560}
      >
        {complaintTarget ? (
          <>
            <Alert
              type="warning"
              showIcon
              style={{ marginBottom: 14 }}
              message="将生成一条待处理投诉，可在「投诉管理」中继续跟进。"
            />
            <div style={{ marginBottom: 8 }}>投诉类型</div>
            <Select
              style={{ width: '100%', marginBottom: 14 }}
              value={complaintType}
              onChange={setComplaintType}
              options={COMPLAINT_TYPES.map((v) => ({ value: v, label: v }))}
            />
            <div style={{ marginBottom: 8 }}>投诉内容（必填）</div>
            <Input.TextArea
              rows={4}
              maxLength={500}
              showCount
              value={complaintContent}
              onChange={(e) => setComplaintContent(e.target.value)}
            />
          </>
        ) : null}
      </Modal>

      <OrderDetailDrawer orderId={detailId} open={detailOpen} onClose={() => setDetailOpen(false)} />
    </Card>
  )
}
