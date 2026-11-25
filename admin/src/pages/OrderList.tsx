import { useCallback, useEffect, useState } from 'react'
import {
  Alert,
  Badge,
  Button,
  Card,
  Col,
  Descriptions,
  Drawer,
  Empty,
  Image,
  Input,
  Row,
  Select,
  Space,
  Table,
  Tag,
  Timeline,
  Tooltip,
  Typography,
  message,
} from 'antd'
import type { ColumnsType } from 'antd/es/table'
import { ReloadOutlined, SearchOutlined, WarningOutlined } from '@ant-design/icons'
import dayjs from 'dayjs'
import { orderApi } from '../api'
import type { Assignment, EvidenceVO, OrderVO, StatusLog } from '../types'

const { Text } = Typography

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

function StatusTag({ status, label }: { status: string; label?: string }) {
  const meta = STATUS_META[status] ?? { color: 'default', label: status }
  return (
    <Tag color={meta.color} bordered={false}>
      {label ?? meta.label}
    </Tag>
  )
}

export default function OrderList() {
  const [rows, setRows] = useState<OrderVO[]>([])
  const [total, setTotal] = useState(0)
  const [loading, setLoading] = useState(false)
  const [pageNo, setPageNo] = useState(1)
  const [pageSize, setPageSize] = useState(10)
  const [status, setStatus] = useState<string[]>([])
  const [keyword, setKeyword] = useState('')

  const [detail, setDetail] = useState<OrderVO | null>(null)
  const [logs, setLogs] = useState<StatusLog[]>([])
  const [assignments, setAssignments] = useState<Assignment[]>([])
  const [evidence, setEvidence] = useState<EvidenceVO | null>(null)
  const [drawerOpen, setDrawerOpen] = useState(false)

  const load = useCallback(async () => {
    setLoading(true)
    try {
      const res = await orderApi.page({
        pageNo,
        pageSize,
        status: status.length ? status.join(',') : undefined,
        keyword: keyword.trim() || undefined,
      })
      setRows(res.records)
      setTotal(res.total)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setLoading(false)
    }
  }, [pageNo, pageSize, status, keyword])

  useEffect(() => {
    void load()
  }, [load])

  const openDetail = async (row: OrderVO) => {
    setDrawerOpen(true)
    setDetail(row)
    setLogs([])
    setAssignments([])
    setEvidence(null)
    try {
      const [tl, ev] = await Promise.all([orderApi.timeline(row.id), orderApi.evidence(row.id)])
      setLogs(tl.statusLogs)
      setAssignments(tl.assignments)
      setEvidence(ev)
    } catch (e) {
      message.error((e as Error).message)
    }
  }

  const columns: ColumnsType<OrderVO> = [
    {
      title: '工单号',
      dataIndex: 'orderNo',
      width: 152,
      render: (_, r) => (
        <Space size={4}>
          <a className="mono" onClick={() => openDetail(r)}>
            {r.orderNo}
          </a>
          {r.checkinAbnormal ? (
            <Tooltip title="存在异常打卡，需客服审核">
              <WarningOutlined style={{ color: '#fa8c16' }} />
            </Tooltip>
          ) : null}
        </Space>
      ),
    },
    {
      title: '状态',
      dataIndex: 'status',
      width: 96,
      render: (v: string, r) => <StatusTag status={v} label={r.statusLabel} />,
    },
    {
      title: '客户',
      dataIndex: 'customerName',
      width: 150,
      render: (_, r) => (
        <div>
          <div>{r.customerName}</div>
          <Text type="secondary" className="mono">
            {r.customerPhone}
          </Text>
        </div>
      ),
    },
    {
      title: '服务地址',
      dataIndex: 'address',
      ellipsis: true,
      render: (_, r) => (
        <span>
          <Text type="secondary">
            {r.city}·{r.district}
          </Text>{' '}
          {r.address}
        </span>
      ),
    },
    {
      title: '业务',
      width: 150,
      render: (_, r) => (
        <span>
          {r.productType}
          <Text type="secondary"> / {r.serviceType}</Text>
        </span>
      ),
    },
    {
      title: '师傅',
      dataIndex: 'technicianName',
      width: 110,
      render: (v: string) => v || <Text type="secondary">未指派</Text>,
    },
    {
      title: '金额',
      dataIndex: 'totalFee',
      width: 96,
      align: 'right',
      render: (v: number) => <span className="mono">¥{Number(v ?? 0).toFixed(2)}</span>,
    },
    {
      title: '创建时间',
      dataIndex: 'createdAt',
      width: 148,
      render: (v: string) => <span className="mono text-muted">{dayjs(v).format('MM-DD HH:mm')}</span>,
    },
    {
      title: '操作',
      width: 78,
      fixed: 'right',
      render: (_, r) => (
        <Button type="link" size="small" onClick={() => openDetail(r)}>
          详情
        </Button>
      ),
    },
  ]

  return (
    <Card className="page-card" bordered>
      <div className="page-toolbar">
        <Select
          mode="multiple"
          allowClear
          placeholder="按状态筛选"
          style={{ minWidth: 240 }}
          value={status}
          onChange={(v) => {
            setStatus(v)
            setPageNo(1)
          }}
          options={Object.entries(STATUS_META).map(([value, meta]) => ({ value, label: meta.label }))}
          maxTagCount="responsive"
        />
        <Input
          allowClear
          prefix={<SearchOutlined />}
          placeholder="工单号 / 客户 / 电话 / 地址"
          style={{ width: 280 }}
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

      <Table<OrderVO>
        rowKey="id"
        size="middle"
        loading={loading}
        columns={columns}
        dataSource={rows}
        scroll={{ x: 1180 }}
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
        width={720}
        open={drawerOpen}
        onClose={() => setDrawerOpen(false)}
        title={detail ? `工单 ${detail.orderNo}` : '工单详情'}
        destroyOnClose
      >
        {detail ? (
          <>
            <Space size={8} style={{ marginBottom: 14 }}>
              <StatusTag status={detail.status} label={detail.statusLabel} />
              {detail.checkinAbnormal ? (
                <Tag color="warning" bordered={false} icon={<WarningOutlined />}>
                  异常打卡
                </Tag>
              ) : null}
              {detail.dispatchCount > 0 ? (
                <Tag bordered={false}>改派 {detail.dispatchCount} 次</Tag>
              ) : null}
            </Space>

            <Descriptions column={2} size="small" bordered>
              <Descriptions.Item label="客户" span={2}>
                {detail.customerName} · <span className="mono">{detail.customerPhone}</span>
              </Descriptions.Item>
              <Descriptions.Item label="服务地址" span={2}>
                {detail.city}
                {detail.district}
                {detail.address}
              </Descriptions.Item>
              <Descriptions.Item label="坐标" span={2}>
                <span className="mono">
                  {detail.lng}, {detail.lat}
                </span>
              </Descriptions.Item>
              <Descriptions.Item label="业务类型">
                {detail.productType} / {detail.serviceType}
              </Descriptions.Item>
              <Descriptions.Item label="期望时间">
                {detail.requireTime ? dayjs(detail.requireTime).format('MM-DD HH:mm') : '不限'}
              </Descriptions.Item>
              <Descriptions.Item label="师傅">
                {detail.technicianName ?? '未指派'}
                {detail.technicianPhone ? (
                  <Text type="secondary" className="mono">
                    {' '}
                    {detail.technicianPhone}
                  </Text>
                ) : null}
              </Descriptions.Item>
              <Descriptions.Item label="费用">
                <span className="mono">
                  上门 ¥{Number(detail.doorFee).toFixed(2)} + 材料 ¥{Number(detail.materialFee).toFixed(2)} = ¥
                  {Number(detail.totalFee).toFixed(2)}
                </span>
              </Descriptions.Item>
              {detail.remark ? (
                <Descriptions.Item label="备注" span={2}>
                  {detail.remark}
                </Descriptions.Item>
              ) : null}
            </Descriptions>

            <div className="detail-section-title">到场打卡</div>
            {!evidence?.checkin ? (
              <Empty image={Empty.PRESENTED_IMAGE_SIMPLE} description="师傅尚未打卡" />
            ) : (
              <Row gutter={12}>
                <Col span={6}>
                  <Text type="secondary">打卡时间</Text>
                </Col>
                <Col span={18}>
                  <span className="mono">{dayjs(evidence.checkin.checkinAt).format('MM-DD HH:mm:ss')}</span>
                </Col>
                <Col span={6}>
                  <Text type="secondary">偏差 / 精度</Text>
                </Col>
                <Col span={18}>
                  <span className="mono">
                    {Number(evidence.checkin.deviationM).toFixed(0)}m / ±
                    {evidence.checkin.accuracyM ? Number(evidence.checkin.accuracyM).toFixed(0) : '-'}m
                  </span>
                </Col>
                <Col span={6}>
                  <Text type="secondary">判定</Text>
                </Col>
                <Col span={18}>
                  <Badge
                    status={evidence.checkin.status === 'ABNORMAL' ? 'warning' : 'success'}
                    text={`${evidence.checkin.statusLabel} · ${evidence.checkin.auditStatusLabel}`}
                  />
                  {evidence.checkin.abnormalReason ? (
                    <div className="abnormal-hint">{evidence.checkin.abnormalReason}</div>
                  ) : null}
                  {evidence.checkin.auditRemark ? (
                    <div className="timeline-remark">审核意见：{evidence.checkin.auditRemark}</div>
                  ) : null}
                </Col>
              </Row>
            )}

            <div className="detail-section-title">过程留证</div>
            {!evidence ? (
              <Empty image={Empty.PRESENTED_IMAGE_SIMPLE} description="加载中" />
            ) : (
              <>
                {evidence.missing.length > 0 ? (
                  <Alert
                    type="warning"
                    showIcon
                    style={{ marginBottom: 12 }}
                    message="尚未满足完工条件"
                    description={evidence.missing.join('；')}
                  />
                ) : (
                  <Alert
                    type="success"
                    showIcon
                    style={{ marginBottom: 12 }}
                    message={detail?.status === 'IN_SERVICE' ? '留证齐全，可提交完工' : '留证齐全'}
                  />
                )}
                <Image.PreviewGroup>
                  <Space align="start" wrap size={20}>
                    {[
                      { key: 'BEFORE', label: '安装前', items: evidence.beforePhotos },
                      { key: 'AFTER', label: '安装后', items: evidence.afterPhotos },
                      { key: 'SITE', label: '现场', items: evidence.sitePhotos },
                    ].map((group) => (
                      <div key={group.key}>
                        <div style={{ fontSize: 12, color: '#7b879d', marginBottom: 6 }}>
                          {group.label}（{group.items.length}）
                        </div>
                        {group.items.length === 0 ? (
                          <div className="text-muted" style={{ fontSize: 12 }}>
                            暂无
                          </div>
                        ) : (
                          <Space wrap size={8}>
                            {group.items.map((p) => (
                              <Tooltip key={p.id} title={p.watermarkText}>
                                <Image
                                  src={p.url}
                                  width={72}
                                  height={72}
                                  style={{ objectFit: 'cover', borderRadius: 6, border: '1px solid #e9eef5' }}
                                />
                              </Tooltip>
                            ))}
                          </Space>
                        )}
                      </div>
                    ))}
                    <div>
                      <div style={{ fontSize: 12, color: '#7b879d', marginBottom: 6 }}>客户签名</div>
                      {evidence.signature ? (
                        <Tooltip title={`签署人：${evidence.signature.customerName}`}>
                          <Image
                            src={evidence.signature.imageUrl}
                            width={150}
                            height={72}
                            style={{ objectFit: 'contain', background: '#fbfcfe', borderRadius: 6, border: '1px solid #e9eef5' }}
                          />
                        </Tooltip>
                      ) : (
                        <div className="text-muted" style={{ fontSize: 12 }}>
                          暂无
                        </div>
                      )}
                    </div>
                  </Space>
                </Image.PreviewGroup>

                <Descriptions column={2} size="small" bordered style={{ marginTop: 14 }}>
                  <Descriptions.Item label="上门费">
                    <span className="mono">¥{Number(evidence.charge?.doorFee ?? 0).toFixed(2)}</span>
                  </Descriptions.Item>
                  <Descriptions.Item label="材料费">
                    <span className="mono">¥{Number(evidence.charge?.materialFee ?? 0).toFixed(2)}</span>
                  </Descriptions.Item>
                  <Descriptions.Item label="合计">
                    <span className="mono">¥{Number(evidence.charge?.totalFee ?? 0).toFixed(2)}</span>
                  </Descriptions.Item>
                  <Descriptions.Item label="收款">
                    {evidence.charge ? (
                      <Space size={4}>
                        <Tag color={evidence.charge.payStatus === 'PAID' ? 'green' : 'orange'} bordered={false}>
                          {evidence.charge.payStatus === 'PAID' ? '已收款' : '待支付'}
                        </Tag>
                        <Text type="secondary">
                          {evidence.charge.payMethod === 'CASH'
                            ? `现金（${evidence.charge.cashReceiver ?? '-'}）`
                            : `扫码 · ${evidence.charge.payChannel ?? ''}`}
                        </Text>
                      </Space>
                    ) : (
                      <Text type="secondary">未登记</Text>
                    )}
                  </Descriptions.Item>
                  {evidence.signature ? (
                    <Descriptions.Item label="签署时间" span={2}>
                      <span className="mono">{dayjs(evidence.signature.signedAt).format('YYYY-MM-DD HH:mm:ss')}</span>
                    </Descriptions.Item>
                  ) : null}
                </Descriptions>
              </>
            )}

            <div className="detail-section-title">流转时间轴</div>
            <Timeline
              items={logs.map((l) => ({
                color:
                  l.client === 'ADMIN' ? 'blue' : l.client === 'APP' ? 'green' : 'gray',
                children: (
                  <div>
                    <Space size={6}>
                      <Text strong style={{ fontSize: 13 }}>
                        {STATUS_META[l.toStatus]?.label ?? l.toStatus}
                      </Text>
                      <Tag bordered={false} style={{ fontSize: 11 }}>
                        {l.client === 'ADMIN' ? '后台' : l.client === 'APP' ? '师傅端' : '系统'}
                      </Tag>
                      <span className="text-muted mono" style={{ fontSize: 11 }}>
                        {dayjs(l.createdAt).format('MM-DD HH:mm:ss')}
                      </span>
                    </Space>
                    {l.remark ? <div className="timeline-remark">{l.remark}</div> : null}
                    {l.operatorName ? (
                      <div className="timeline-remark">操作人：{l.operatorName}</div>
                    ) : null}
                  </div>
                ),
              }))}
            />

            {assignments.length > 0 ? (
              <>
                <div className="detail-section-title">派工记录</div>
                <Table<Assignment>
                  rowKey="id"
                  size="small"
                  pagination={false}
                  dataSource={assignments}
                  columns={[
                    { title: '类型', dataIndex: 'assignType', width: 92 },
                    { title: '师傅ID', dataIndex: 'toTechId', width: 100, className: 'mono' },
                    { title: '推荐分', dataIndex: 'score', width: 78 },
                    { title: '原因', dataIndex: 'reason', ellipsis: true },
                    {
                      title: '时间',
                      dataIndex: 'createdAt',
                      width: 128,
                      render: (v: string) => dayjs(v).format('MM-DD HH:mm'),
                    },
                  ]}
                />
              </>
            ) : null}
          </>
        ) : null}
      </Drawer>
    </Card>
  )
}
