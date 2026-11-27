import { useCallback, useEffect, useMemo, useState } from 'react'
import { Button, Card, Col, DatePicker, Empty, Row, Segmented, Space, Spin, Table, Tag, Tooltip, Typography, message } from 'antd'
import type { ColumnsType } from 'antd/es/table'
import { ReloadOutlined } from '@ant-design/icons'
import ReactEChartsCore from 'echarts-for-react/lib/core'
import * as echarts from 'echarts/core'
import { BarChart, LineChart, PieChart } from 'echarts/charts'
import { GridComponent, LegendComponent, TooltipComponent } from 'echarts/components'
import { CanvasRenderer } from 'echarts/renderers'
import type { ComposeOption } from 'echarts/core'
import type { BarSeriesOption, LineSeriesOption, PieSeriesOption } from 'echarts/charts'
import type { GridComponentOption, LegendComponentOption, TooltipComponentOption } from 'echarts/components'
import dayjs, { type Dayjs } from 'dayjs'
import { useNavigate } from 'react-router-dom'
import { statsApi } from '../api'
import type { IncomeStructureVO, StatsOverviewVO, TechRankVO, TrendVO } from '../types'

// 按需注册，图表包从 1MB 降到三百多 KB
echarts.use([
  LineChart,
  PieChart,
  BarChart,
  GridComponent,
  TooltipComponent,
  LegendComponent,
  CanvasRenderer,
])

type ECOption = ComposeOption<
  | LineSeriesOption
  | PieSeriesOption
  | BarSeriesOption
  | GridComponentOption
  | TooltipComponentOption
  | LegendComponentOption
>

const { Text } = Typography

const num = (v?: number) => (v ?? 0).toLocaleString('zh-CN')
const money = (v?: number) =>
  `¥ ${(v ?? 0).toLocaleString('zh-CN', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`

/** 准时率配色：>=90 绿、>=70 橙、其余红；无样本显示 -- */
function rateTag(rate?: number | null) {
  if (rate === null || rate === undefined) return <Text type="secondary">--</Text>
  const color = rate >= 90 ? 'green' : rate >= 70 ? 'orange' : 'red'
  return (
    <Tag bordered={false} color={color}>
      {rate.toFixed(2)}%
    </Tag>
  )
}

const EMPTY_OVERVIEW: StatsOverviewVO = {
  todayOrders: 0,
  waitDispatch: 0,
  inProgress: 0,
  completedToday: 0,
  abnormalCheckins: 0,
  monthIncome: 0,
  monthFinished: 0,
  pendingRevisits: 0,
  pendingComplaints: 0,
}

export default function StatsBoard() {
  const navigate = useNavigate()

  const [overview, setOverview] = useState<StatsOverviewVO>(EMPTY_OVERVIEW)
  const [trend, setTrend] = useState<TrendVO | null>(null)
  const [rank, setRank] = useState<TechRankVO[]>([])
  const [income, setIncome] = useState<IncomeStructureVO | null>(null)

  const [month, setMonth] = useState<Dayjs>(dayjs())
  const [days, setDays] = useState(30)
  const [loading, setLoading] = useState(false)
  const [heavyLoading, setHeavyLoading] = useState(false)

  const loadOverview = useCallback(async () => {
    try {
      setOverview(await statsApi.overview())
    } catch (e) {
      message.error((e as Error).message)
    }
  }, [])

  const loadTrend = useCallback(async (span: number) => {
    try {
      setTrend(await statsApi.trend(span))
    } catch (e) {
      message.error((e as Error).message)
    }
  }, [])

  const loadRankAndIncome = useCallback(async (m: Dayjs) => {
    setHeavyLoading(true)
    try {
      const monthText = m.format('YYYY-MM')
      const [rankRows, incomeVo] = await Promise.all([statsApi.rank(monthText), statsApi.income(monthText)])
      setRank(rankRows)
      setIncome(incomeVo)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setHeavyLoading(false)
    }
  }, [])

  const refresh = useCallback(async () => {
    setLoading(true)
    await Promise.all([loadOverview(), loadTrend(days), loadRankAndIncome(month)])
    setLoading(false)
  }, [days, month, loadOverview, loadTrend, loadRankAndIncome])

  useEffect(() => {
    void loadOverview()
  }, [loadOverview])

  useEffect(() => {
    void loadTrend(days)
  }, [days, loadTrend])

  useEffect(() => {
    void loadRankAndIncome(month)
  }, [month, loadRankAndIncome])

  const trendOption = useMemo<ECOption>(
    () => ({
      grid: { left: 44, right: 18, top: 34, bottom: 34 },
      tooltip: { trigger: 'axis' },
      legend: { data: ['新建', '完成'], right: 8, top: 0, itemWidth: 12, itemHeight: 8, textStyle: { color: '#5b6779' } },
      xAxis: {
        type: 'category',
        boundaryGap: false,
        data: (trend?.points ?? []).map((p) => p.date.slice(5)),
        axisLine: { lineStyle: { color: '#dfe4ee' } },
        axisTick: { show: false },
        axisLabel: { color: '#7b879d', fontSize: 11 },
      },
      yAxis: {
        type: 'value',
        min: 0,
        minInterval: 1,
        splitLine: { lineStyle: { color: '#eef1f6' } },
        axisLabel: { color: '#7b879d', fontSize: 11 },
      },
      series: [
        {
          name: '新建',
          type: 'line',
          // 单调插值：日计数是整数，普通平滑曲线会在 0/1 之间过冲画到负值
          smooth: 0.3,
          smoothMonotone: 'x',
          symbol: 'circle',
          symbolSize: 5,
          data: (trend?.points ?? []).map((p) => p.created),
          itemStyle: { color: '#1f6feb' },
          areaStyle: { color: 'rgba(31, 111, 235, 0.08)' },
        },
        {
          name: '完成',
          type: 'line',
          smooth: 0.3,
          smoothMonotone: 'x',
          symbol: 'circle',
          symbolSize: 5,
          data: (trend?.points ?? []).map((p) => p.finished),
          itemStyle: { color: '#389e0d' },
          areaStyle: { color: 'rgba(56, 158, 13, 0.08)' },
        },
      ],
    }),
    [trend],
  )

  const incomePieOption = useMemo<ECOption>(() => {
    const door = income?.doorFee ?? 0
    const material = income?.materialFee ?? 0
    return {
      tooltip: { trigger: 'item', valueFormatter: (v) => money(Number(v)) },
      legend: { bottom: 0, itemWidth: 10, itemHeight: 8, textStyle: { color: '#5b6779', fontSize: 12 } },
      series: [
        {
          type: 'pie',
          radius: ['52%', '72%'],
          center: ['50%', '44%'],
          avoidLabelOverlap: true,
          itemStyle: { borderColor: '#fff', borderWidth: 2 },
          label: { formatter: '{d}%', color: '#5b6779', fontSize: 11 },
          data: [
            { name: '上门费', value: door, itemStyle: { color: '#1f6feb' } },
            { name: '材料费', value: material, itemStyle: { color: '#d46b08' } },
          ],
        },
      ],
    }
  }, [income])

  const cityOption = useMemo<ECOption>(() => {
    const cities = [...(income?.cities ?? [])].reverse()
    return {
      grid: { left: 64, right: 74, top: 8, bottom: 22 },
      tooltip: {
        trigger: 'axis',
        axisPointer: { type: 'shadow' },
        formatter: (params: unknown) => {
          const item = (params as { name: string; value: number }[])[0]
          const city = income?.cities.find((c) => c.city === item.name)
          return `${item.name}<br/>营收 ${money(item.value)}<br/>完成 ${city?.orderCount ?? 0} 单`
        },
      },
      xAxis: {
        type: 'value',
        splitLine: { lineStyle: { color: '#eef1f6' } },
        axisLabel: { color: '#7b879d', fontSize: 11 },
      },
      yAxis: {
        type: 'category',
        data: cities.map((c) => c.city),
        axisLine: { lineStyle: { color: '#dfe4ee' } },
        axisTick: { show: false },
        axisLabel: { color: '#5b6779', fontSize: 12 },
      },
      series: [
        {
          type: 'bar',
          data: cities.map((c) => c.amount),
          barMaxWidth: 16,
          itemStyle: { color: '#5b8ff9', borderRadius: [0, 4, 4, 0] },
          label: { show: true, position: 'right', formatter: (p) => money(Number(p.value)), color: '#7b879d', fontSize: 11 },
        },
      ],
    }
  }, [income])

  const rankColumns: ColumnsType<TechRankVO> = [
    {
      title: '#',
      dataIndex: 'rank',
      width: 44,
      align: 'center',
      render: (v: number) => (
        <Tag bordered={false} color={v === 1 ? 'gold' : v <= 3 ? 'blue' : 'default'}>
          {v}
        </Tag>
      ),
    },
    {
      title: '师傅',
      dataIndex: 'name',
      render: (_, r) => (
        <Space size={6}>
          <span>{r.name}</span>
          <Text type="secondary" style={{ fontSize: 12 }}>
            {r.techNo}
          </Text>
        </Space>
      ),
    },
    { title: '城市', dataIndex: 'city', width: 70 },
    {
      title: '完成单量',
      dataIndex: 'finishedCount',
      width: 84,
      align: 'right',
      sorter: (a, b) => a.finishedCount - b.finishedCount,
      render: (v: number) => <span style={{ fontFamily: 'ui-monospace, Consolas, monospace' }}>{num(v)}</span>,
    },
    {
      title: '准时率',
      dataIndex: 'onTimeRate',
      width: 92,
      align: 'center',
      render: (v: number | null | undefined, r) => (
        <Tooltip title={r.onTimeBase > 0 ? `${r.onTimeCount}/${r.onTimeBase} 单在期望时间前到场` : '没有可比的期望时间样本'}>
          {rateTag(v)}
        </Tooltip>
      ),
    },
    {
      title: '评分',
      dataIndex: 'score',
      width: 68,
      align: 'right',
      render: (v: number) => <span style={{ color: v >= 4.5 ? '#389e0d' : undefined }}>{Number(v ?? 0).toFixed(2)}</span>,
    },
    {
      title: '营收',
      dataIndex: 'income',
      width: 104,
      align: 'right',
      sorter: (a, b) => a.income - b.income,
      render: (v: number) => <span style={{ fontFamily: 'ui-monospace, Consolas, monospace' }}>{money(v)}</span>,
    },
  ]

  const tiles = [
    { label: '今日新增', value: num(overview.todayOrders), hint: '今日创建工单', color: '#1f6feb', to: '/orders' },
    { label: '待派单', value: num(overview.waitDispatch), hint: '等待指派师傅', color: '#d46b08', to: '/dispatch' },
    { label: '进行中', value: num(overview.inProgress), hint: '已派至服务中', color: '#0958d9', to: '/orders' },
    { label: '今日完成', value: num(overview.completedToday), hint: '今日完工单量', color: '#389e0d', to: '/orders' },
    {
      label: '异常打卡',
      value: num(overview.abnormalCheckins),
      hint: '待审核',
      color: overview.abnormalCheckins > 0 ? '#cf1322' : '#389e0d',
      to: '/checkins',
    },
    { label: '本月已收款', value: money(overview.monthIncome), hint: `${num(overview.monthFinished)} 单已完成`, color: '#1c2434', to: '/settlements' },
  ]

  return (
    <Spin spinning={loading}>
      <Space direction="vertical" size={16} style={{ width: '100%' }}>
        <Card className="page-card" bordered styles={{ body: { padding: 14 } }}>
          <Row gutter={[12, 12]}>
            {tiles.map((tile) => (
              <Col xs={12} md={8} xl={4} key={tile.label}>
                <div className="stat-tile" onClick={() => navigate(tile.to)} role="button" tabIndex={0}>
                  <div className="stat-tile__label">{tile.label}</div>
                  <div className="stat-tile__value" style={{ color: tile.color }}>
                    {tile.value}
                  </div>
                  <div className="stat-tile__hint">{tile.hint}</div>
                </div>
              </Col>
            ))}
          </Row>
          <div className="stat-footnote">
            <span>
              待回访 <b>{num(overview.pendingRevisits)}</b> 单
            </span>
            <span>
              待处理投诉 <b>{num(overview.pendingComplaints)}</b> 条
            </span>
            <span className="stat-footnote__tip">
              口径：本月已收款按收款时间落月统计；营收含上门费 + 材料费，不含未付款工单。
            </span>
            <Button size="small" icon={<ReloadOutlined />} onClick={() => void refresh()}>
              刷新
            </Button>
          </div>
        </Card>

        <Card
          className="page-card"
          bordered
          title="工单量趋势"
          extra={
            <Space size={12}>
              <Text type="secondary" style={{ fontSize: 12 }}>
                新建 {num(trend?.createdTotal ?? 0)} · 完成 {num(trend?.finishedTotal ?? 0)}
              </Text>
              <Segmented
                size="small"
                value={days}
                options={[
                  { label: '近 7 天', value: 7 },
                  { label: '近 14 天', value: 14 },
                  { label: '近 30 天', value: 30 },
                ]}
                onChange={(v) => setDays(v as number)}
              />
            </Space>
          }
        >
          <ReactEChartsCore echarts={echarts} option={trendOption} style={{ height: 288 }} notMerge />
        </Card>

        <Row gutter={[16, 16]}>
          <Col xs={24} xl={14}>
            <Card
              className="page-card"
              bordered
              title="师傅排行"
              extra={
                <Space size={10}>
                  <Text type="secondary" style={{ fontSize: 12 }}>
                    按完成单量排序
                  </Text>
                  <DatePicker
                    picker="month"
                    size="small"
                    allowClear={false}
                    value={month}
                    onChange={(v) => v && setMonth(v)}
                    disabledDate={(d) => d.isAfter(dayjs(), 'month')}
                  />
                </Space>
              }
            >
              <Spin spinning={heavyLoading}>
                <Table<TechRankVO>
                  rowKey="technicianId"
                  size="small"
                  columns={rankColumns}
                  dataSource={rank}
                  pagination={false}
                  scroll={{ x: 560 }}
                  locale={{ emptyText: <Empty image={Empty.PRESENTED_IMAGE_SIMPLE} description="该月暂无完工单" /> }}
                />
              </Spin>
            </Card>
          </Col>

          <Col xs={24} xl={10}>
            <Card
              className="page-card"
              bordered
              title="收入结构"
              extra={
                <Text type="secondary" style={{ fontSize: 12 }}>
                  {month.format('YYYY 年 M 月')}
                </Text>
              }
            >
              <Spin spinning={heavyLoading}>
                <Row gutter={8} className="income-summary">
                  <Col span={8}>
                    <div className="stat-tile__label">营收合计</div>
                    <div className="income-summary__value">{money(income?.totalAmount)}</div>
                  </Col>
                  <Col span={8}>
                    <div className="stat-tile__label">完成单量</div>
                    <div className="income-summary__value">{num(income?.orderCount)}</div>
                  </Col>
                  <Col span={8}>
                    <div className="stat-tile__label">单均金额</div>
                    <div className="income-summary__value">{money(income?.avgAmount)}</div>
                  </Col>
                </Row>
                {(income?.doorFee ?? 0) + (income?.materialFee ?? 0) === 0 ? (
                  <div className="income-empty">
                    <Empty image={Empty.PRESENTED_IMAGE_SIMPLE} description="本月暂无已完成工单" />
                  </div>
                ) : (
                  <ReactEChartsCore echarts={echarts} option={incomePieOption} style={{ height: 208 }} notMerge />
                )}
                <div className="income-city">
                  <Text type="secondary" style={{ fontSize: 12 }}>
                    城市分布（营收）
                  </Text>
                  {(income?.cities.length ?? 0) === 0 ? (
                    <Empty image={Empty.PRESENTED_IMAGE_SIMPLE} description="暂无数据" />
                  ) : (
                    <ReactEChartsCore
                      echarts={echarts}
                      option={cityOption}
                      style={{ height: Math.max(120, (income?.cities.length ?? 1) * 34 + 30) }}
                      notMerge
                    />
                  )}
                </div>
              </Spin>
            </Card>
          </Col>
        </Row>
      </Space>
    </Spin>
  )
}
