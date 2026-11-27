import { useEffect, useState } from 'react'
import {
  Alert,
  Badge,
  Descriptions,
  Drawer,
  Empty,
  Image,
  Row,
  Col,
  Space,
  Spin,
  Table,
  Tag,
  Timeline,
  Tooltip,
  Typography,
} from 'antd'
import { WarningOutlined } from '@ant-design/icons'
import dayjs from 'dayjs'
import { orderApi } from '../api'
import type { Assignment, EvidenceVO, OrderVO, StatusLog } from '../types'

const { Text } = Typography

export const ORDER_STATUS_META: Record<string, { color: string; label: string }> = {
  WAIT_DISPATCH: { color: 'orange', label: '待派工' },
  DISPATCHED: { color: 'blue', label: '已派工' },
  ACCEPTED: { color: 'cyan', label: '已接单' },
  ON_THE_WAY: { color: 'geekblue', label: '已出发' },
  IN_SERVICE: { color: 'processing', label: '服务中' },
  COMPLETED: { color: 'green', label: '已完工' },
  REVISITED: { color: 'purple', label: '已回访' },
  CANCELLED: { color: 'red', label: '已取消' },
}

export function OrderStatusTag({ status, label }: { status: string; label?: string }) {
  const meta = ORDER_STATUS_META[status] ?? { color: 'default', label: status }
  return (
    <Tag color={meta.color} bordered={false}>
      {label ?? meta.label}
    </Tag>
  )
}

interface Props {
  orderId?: string | null
  open: boolean
  onClose: () => void
}

/** 工单池、回访、投诉共用同一份详情，保证留证与时间轴展示一致。 */
export default function OrderDetailDrawer({ orderId, open, onClose }: Props) {
  const [detail, setDetail] = useState<OrderVO | null>(null)
  const [logs, setLogs] = useState<StatusLog[]>([])
  const [assignments, setAssignments] = useState<Assignment[]>([])
  const [evidence, setEvidence] = useState<EvidenceVO | null>(null)
  const [loading, setLoading] = useState(false)
  const [loadError, setLoadError] = useState<string | null>(null)

  useEffect(() => {
    if (!open || !orderId) return
    let active = true
    setDetail(null)
    setLogs([])
    setAssignments([])
    setEvidence(null)
    setLoadError(null)
    setLoading(true)
    Promise.all([orderApi.detail(orderId), orderApi.timeline(orderId), orderApi.evidence(orderId)])
      .then(([d, tl, ev]) => {
        if (!active) return
        setDetail(d)
        setLogs(tl.statusLogs)
        setAssignments(tl.assignments)
        setEvidence(ev)
      })
      .catch((e: Error) => {
        if (active) setLoadError(e.message)
      })
      .finally(() => {
        if (active) setLoading(false)
      })
    return () => {
      active = false
    }
  }, [open, orderId])

  return (
    <Drawer
      width={720}
      open={open}
      onClose={onClose}
      title={detail ? `工单 ${detail.orderNo}` : '工单详情'}
      destroyOnClose
    >
      <Spin spinning={loading}>
        {loadError ? <Alert type="error" showIcon message={loadError} /> : null}
        {detail ? (
          <>
            <Space size={8} style={{ marginBottom: 14 }}>
              <OrderStatusTag status={detail.status} label={detail.statusLabel} />
              {detail.checkinAbnormal ? (
                <Tag color="warning" bordered={false} icon={<WarningOutlined />}>
                  异常打卡
                </Tag>
              ) : null}
              {detail.dispatchCount > 0 ? <Tag bordered={false}>改派 {detail.dispatchCount} 次</Tag> : null}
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
              {detail.remark ? <Descriptions.Item label="备注" span={2}>{detail.remark}</Descriptions.Item> : null}
            </Descriptions>

            <div className="detail-section-title">到场打卡</div>
            {!evidence?.checkin ? (
              <Empty image={Empty.PRESENTED_IMAGE_SIMPLE} description="师傅尚未打卡" />
            ) : (
              <Row gutter={[12, 10]}>
                <Col span={6}><Text type="secondary">打卡时间</Text></Col>
                <Col span={18}>
                  <span className="mono">{dayjs(evidence.checkin.checkinAt).format('MM-DD HH:mm:ss')}</span>
                </Col>
                <Col span={6}><Text type="secondary">偏差 / 精度</Text></Col>
                <Col span={18}>
                  <span className="mono">
                    {Number(evidence.checkin.deviationM).toFixed(0)}m / ±
                    {evidence.checkin.accuracyM ? Number(evidence.checkin.accuracyM).toFixed(0) : '-'}m
                  </span>
                </Col>
                <Col span={6}><Text type="secondary">判定</Text></Col>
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
                <Alert
                  type={evidence.missing.length > 0 ? 'warning' : 'success'}
                  showIcon
                  style={{ marginBottom: 12 }}
                  message={evidence.missing.length > 0 ? '尚未满足完工条件' : '留证齐全'}
                  description={evidence.missing.join('；')}
                />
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
                          <div className="text-muted" style={{ fontSize: 12 }}>暂无</div>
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
                        <div className="text-muted" style={{ fontSize: 12 }}>暂无</div>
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
                color: l.client === 'ADMIN' ? 'blue' : l.client === 'APP' ? 'green' : 'gray',
                children: (
                  <div>
                    <Space size={6}>
                      <Text strong style={{ fontSize: 13 }}>
                        {ORDER_STATUS_META[l.toStatus]?.label ?? l.toStatus}
                      </Text>
                      <Tag bordered={false} style={{ fontSize: 11 }}>
                        {l.client === 'ADMIN' ? '后台' : l.client === 'APP' ? '师傅端' : '系统'}
                      </Tag>
                      <span className="text-muted mono" style={{ fontSize: 11 }}>
                        {dayjs(l.createdAt).format('MM-DD HH:mm:ss')}
                      </span>
                    </Space>
                    {l.remark ? <div className="timeline-remark">{l.remark}</div> : null}
                    {l.operatorName ? <div className="timeline-remark">操作人：{l.operatorName}</div> : null}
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
        ) : loading ? null : (
          <Empty description="工单详情不可用，请确认具有查看工单权限" />
        )}
      </Spin>
    </Drawer>
  )
}
