import { useCallback, useEffect, useState } from 'react'
import {
  Alert,
  Badge,
  Button,
  Card,
  Descriptions,
  Form,
  Input,
  Modal,
  Radio,
  Segmented,
  Select,
  Space,
  Table,
  Tag,
  Typography,
  message,
} from 'antd'
import type { ColumnsType } from 'antd/es/table'
import { AuditOutlined, ReloadOutlined, SearchOutlined } from '@ant-design/icons'
import dayjs from 'dayjs'
import { checkinApi } from '../api'
import type { CheckinVO } from '../types'

const { Text } = Typography

const AUDIT_META: Record<string, { status: 'success' | 'processing' | 'warning' | 'error' | 'default'; label: string }> = {
  NONE: { status: 'default', label: '无需审核' },
  PENDING: { status: 'processing', label: '待审核' },
  PASS: { status: 'success', label: '已通过' },
  REJECT: { status: 'error', label: '已驳回' },
}

export default function CheckinAudit() {
  const [rows, setRows] = useState<CheckinVO[]>([])
  const [total, setTotal] = useState(0)
  const [loading, setLoading] = useState(false)
  const [pageNo, setPageNo] = useState(1)
  const [pageSize, setPageSize] = useState(10)
  const [auditFilter, setAuditFilter] = useState<string>('PENDING')
  const [statusFilter, setStatusFilter] = useState<string | undefined>('ABNORMAL')
  const [keyword, setKeyword] = useState('')

  const [current, setCurrent] = useState<CheckinVO | null>(null)
  const [submitting, setSubmitting] = useState(false)
  const [form] = Form.useForm<{ pass: boolean; remark?: string }>()
  const pass = Form.useWatch('pass', form)

  const load = useCallback(async () => {
    setLoading(true)
    try {
      const res = await checkinApi.page({
        pageNo,
        pageSize,
        auditStatus: auditFilter === 'ALL' ? undefined : auditFilter,
        status: statusFilter,
        keyword: keyword.trim() || undefined,
      })
      setRows(res.records)
      setTotal(res.total)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setLoading(false)
    }
  }, [pageNo, pageSize, auditFilter, statusFilter, keyword])

  useEffect(() => {
    void load()
  }, [load])

  const openAudit = (row: CheckinVO) => {
    setCurrent(row)
    form.setFieldsValue({ pass: true, remark: '' })
  }

  const submitAudit = async () => {
    if (!current) return
    try {
      const values = await form.validateFields()
      setSubmitting(true)
      await checkinApi.audit(current.id, values.pass, values.remark?.trim() || undefined)
      message.success(values.pass ? '已放行，师傅可以开始服务' : '已驳回，师傅需重新打卡')
      setCurrent(null)
      void load()
    } catch (e) {
      if (e instanceof Error) message.error(e.message)
    } finally {
      setSubmitting(false)
    }
  }

  const columns: ColumnsType<CheckinVO> = [
    {
      title: '工单号',
      dataIndex: 'orderNo',
      width: 150,
      render: (v: string) => <span className="mono">{v}</span>,
    },
    {
      title: '师傅',
      dataIndex: 'technicianName',
      width: 132,
      render: (v: string, r) => (
        <div>
          <div>{v}</div>
          <Text type="secondary" className="mono" style={{ fontSize: 11 }}>
            {r.techNo}
          </Text>
        </div>
      ),
    },
    {
      title: '客户 / 地址',
      ellipsis: true,
      render: (_, r) => (
        <span>
          {r.customerName}
          <Text type="secondary">
            {' '}
            · {r.city}
            {r.district}
          </Text>
        </span>
      ),
    },
    {
      title: '打卡时间',
      dataIndex: 'checkinAt',
      width: 140,
      render: (v: string) => <span className="mono text-muted">{dayjs(v).format('MM-DD HH:mm:ss')}</span>,
    },
    {
      title: '偏差',
      dataIndex: 'deviationM',
      width: 96,
      align: 'right',
      sorter: (a, b) => Number(a.deviationM) - Number(b.deviationM),
      render: (v: number) => {
        const n = Number(v ?? 0)
        return (
          <span className="mono" style={{ color: n > 500 ? '#d4380d' : n > 200 ? '#d46b08' : '#389e0d' }}>
            {n.toFixed(0)} m
          </span>
        )
      },
    },
    {
      title: '精度',
      dataIndex: 'accuracyM',
      width: 84,
      align: 'right',
      render: (v: number) => <span className="mono text-muted">{v ? `±${Number(v).toFixed(0)}m` : '-'}</span>,
    },
    {
      title: '判定',
      dataIndex: 'status',
      width: 96,
      render: (v: string, r) => (
        <Space direction="vertical" size={2}>
          <Tag color={v === 'ABNORMAL' ? 'warning' : 'success'} bordered={false}>
            {r.statusLabel}
          </Tag>
          {r.mockLocation ? (
            <Tag color="error" bordered={false} style={{ fontSize: 10 }}>
              模拟定位
            </Tag>
          ) : null}
        </Space>
      ),
    },
    {
      title: '审核状态',
      dataIndex: 'auditStatus',
      width: 116,
      render: (v: string) => {
        const meta = AUDIT_META[v] ?? AUDIT_META.NONE
        return <Badge status={meta.status} text={meta.label} />
      },
    },
    {
      title: '异常原因',
      dataIndex: 'abnormalReason',
      ellipsis: true,
      render: (v: string) => v || <Text type="secondary">-</Text>,
    },
    {
      title: '操作',
      width: 96,
      fixed: 'right',
      render: (_, r) =>
        r.auditStatus === 'PENDING' ? (
          <Button type="primary" size="small" icon={<AuditOutlined />} onClick={() => openAudit(r)}>
            审核
          </Button>
        ) : (
          <Button type="link" size="small" onClick={() => openAudit(r)}>
            查看
          </Button>
        ),
    },
  ]

  return (
    <Card className="page-card" bordered>
      <Alert
        type="info"
        showIcon
        style={{ marginBottom: 16 }}
        message="异常打卡会拦住「开始服务」"
        description="师傅打卡时，服务端按工单地址核算偏差（默认 500 米）、定位精度（默认 ±100 米）并检测模拟定位。任一不达标即转人工审核，通过后才能开工。驳回需填写原因，师傅端会直接看到。"
      />

      <div className="page-toolbar">
        <Segmented
          value={auditFilter}
          onChange={(v) => {
            setAuditFilter(String(v))
            setPageNo(1)
          }}
          options={[
            { value: 'PENDING', label: '待审核' },
            { value: 'PASS', label: '已通过' },
            { value: 'REJECT', label: '已驳回' },
            { value: 'ALL', label: '全部' },
          ]}
        />
        <Select
          allowClear
          placeholder="打卡判定"
          style={{ width: 130 }}
          value={statusFilter}
          onChange={(v) => {
            setStatusFilter(v)
            setPageNo(1)
          }}
          options={[
            { value: 'ABNORMAL', label: '仅异常' },
            { value: 'NORMAL', label: '仅正常' },
          ]}
        />
        <Input
          allowClear
          prefix={<SearchOutlined />}
          placeholder="工单号 / 客户 / 师傅"
          style={{ width: 250 }}
          value={keyword}
          onChange={(e) => setKeyword(e.target.value)}
          onPressEnter={() => {
            setPageNo(1)
            void load()
          }}
        />
        <Button
          type="primary"
          onClick={() => {
            setPageNo(1)
            void load()
          }}
        >
          查询
        </Button>
        <Button icon={<ReloadOutlined />} onClick={() => void load()}>
          刷新
        </Button>
        <div className="page-toolbar__spacer" />
        <Text type="secondary" style={{ fontSize: 12 }}>
          共 {total} 条
        </Text>
      </div>

      <Table<CheckinVO>
        rowKey="id"
        size="middle"
        loading={loading}
        columns={columns}
        dataSource={rows}
        scroll={{ x: 1240 }}
        rowClassName={(r) => (r.blocking ? 'row-blocking' : '')}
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
        open={Boolean(current)}
        title="异常打卡审核"
        width={600}
        onCancel={() => setCurrent(null)}
        destroyOnClose
        footer={
          <Space>
            <Button onClick={() => setCurrent(null)}>取消</Button>
            <Button
              type="primary"
              loading={submitting}
              onClick={() => void submitAudit()}
              danger={pass === false}
            >
              {pass === false ? '确认驳回' : '确认放行'}
            </Button>
          </Space>
        }
      >
        {current ? (
          <>
            <Descriptions column={2} size="small" bordered style={{ marginBottom: 14 }}>
              <Descriptions.Item label="工单号" span={2}>
                <span className="mono">{current.orderNo}</span>
              </Descriptions.Item>
              <Descriptions.Item label="师傅">{current.technicianName}</Descriptions.Item>
              <Descriptions.Item label="打卡时间">
                {dayjs(current.checkinAt).format('MM-DD HH:mm:ss')}
              </Descriptions.Item>
              <Descriptions.Item label="偏差">
                <span
                  className="mono"
                  style={{ color: Number(current.deviationM) > 500 ? '#d4380d' : '#389e0d', fontWeight: 600 }}
                >
                  {Number(current.deviationM).toFixed(0)} 米
                </span>
              </Descriptions.Item>
              <Descriptions.Item label="定位精度">
                {current.accuracyM ? `±${Number(current.accuracyM).toFixed(0)} 米` : '-'}
              </Descriptions.Item>
              <Descriptions.Item label="上报坐标" span={2}>
                <span className="mono">
                  {current.lng}, {current.lat}
                </span>
              </Descriptions.Item>
              <Descriptions.Item label="服务地址" span={2}>
                {current.city}
                {current.district}
                {current.address}
              </Descriptions.Item>
            </Descriptions>

            <Alert
              type="warning"
              showIcon
              message="异常原因"
              description={current.abnormalReason || '无'}
              style={{ marginBottom: 16 }}
            />

            {current.auditStatus === 'PENDING' ? (
              <Form form={form} layout="vertical" initialValues={{ pass: true }}>
                <Form.Item name="pass" label="审核结论">
                  <Radio.Group>
                    <Radio.Button value={true}>放行（确认师傅已到场）</Radio.Button>
                    <Radio.Button value={false}>驳回（要求重新打卡）</Radio.Button>
                  </Radio.Group>
                </Form.Item>
                <Form.Item
                  name="remark"
                  label="审核意见"
                  rules={[
                    {
                      validator: (_, value) =>
                        form.getFieldValue('pass') === false && !value
                          ? Promise.reject(new Error('驳回时必须填写原因，师傅端会直接看到'))
                          : Promise.resolve(),
                    },
                  ]}
                >
                  <Input.TextArea
                    rows={3}
                    maxLength={200}
                    showCount
                    placeholder={pass === false ? '例如：定位与工单地址相差 3 公里，请到现场后重新打卡' : '可填写核实情况，如：电话核实师傅已在小区东门'}
                  />
                </Form.Item>
              </Form>
            ) : (
              <Descriptions column={1} size="small" bordered>
                <Descriptions.Item label="审核结论">{current.auditStatusLabel}</Descriptions.Item>
                <Descriptions.Item label="审核人">{current.auditByName ?? '-'}</Descriptions.Item>
                <Descriptions.Item label="审核时间">
                  {current.auditAt ? dayjs(current.auditAt).format('YYYY-MM-DD HH:mm:ss') : '-'}
                </Descriptions.Item>
                <Descriptions.Item label="审核意见">{current.auditRemark || '-'}</Descriptions.Item>
              </Descriptions>
            )}
          </>
        ) : null}
      </Modal>
    </Card>
  )
}
