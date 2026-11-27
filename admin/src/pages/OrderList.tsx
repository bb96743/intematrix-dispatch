import { useCallback, useEffect, useState } from 'react'
import { Button, Card, Input, Select, Space, Table, Tooltip, Typography, message } from 'antd'
import type { ColumnsType } from 'antd/es/table'
import { ReloadOutlined, SearchOutlined, WarningOutlined } from '@ant-design/icons'
import dayjs from 'dayjs'
import { orderApi } from '../api'
import OrderDetailDrawer, { ORDER_STATUS_META, OrderStatusTag } from '../components/OrderDetailDrawer'
import type { OrderVO } from '../types'

const { Text } = Typography

export default function OrderList() {
  const [rows, setRows] = useState<OrderVO[]>([])
  const [total, setTotal] = useState(0)
  const [loading, setLoading] = useState(false)
  const [pageNo, setPageNo] = useState(1)
  const [pageSize, setPageSize] = useState(10)
  const [status, setStatus] = useState<string[]>([])
  const [keyword, setKeyword] = useState('')
  const [detailId, setDetailId] = useState<string | null>(null)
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

  const columns: ColumnsType<OrderVO> = [
    {
      title: '工单号',
      dataIndex: 'orderNo',
      width: 152,
      render: (_, r) => (
        <Space size={4}>
          <a
            className="mono"
            onClick={() => {
              setDetailId(r.id)
              setDrawerOpen(true)
            }}
          >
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
      render: (v: string, r) => <OrderStatusTag status={v} label={r.statusLabel} />,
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
        <Button
          type="link"
          size="small"
          onClick={() => {
            setDetailId(r.id)
            setDrawerOpen(true)
          }}
        >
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
          options={Object.entries(ORDER_STATUS_META).map(([value, meta]) => ({ value, label: meta.label }))}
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

      <OrderDetailDrawer orderId={detailId} open={drawerOpen} onClose={() => setDrawerOpen(false)} />
    </Card>
  )
}
