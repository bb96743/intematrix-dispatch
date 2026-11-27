import { useCallback, useEffect, useMemo, useState } from 'react'
import {
  Alert,
  AutoComplete,
  Button,
  Card,
  Col,
  DatePicker,
  Form,
  Input,
  InputNumber,
  Modal,
  Popconfirm,
  Radio,
  Row,
  Select,
  Switch,
  Table,
  Tag,
  Typography,
  message,
} from 'antd'
import type { ColumnsType } from 'antd/es/table'
import { PlusOutlined, ReloadOutlined, SlidersOutlined } from '@ant-design/icons'
import dayjs, { type Dayjs } from 'dayjs'
import { dispatchApi, partApi, settleApi } from '../api'
import { hasPermission } from '../store/auth'
import type { RuleAmountMode, RuleCalcMode, RuleScope, RuleVO, Technician } from '../types'

const { Text } = Typography

const SCOPE_META: Record<RuleScope, { color: string; label: string }> = {
  TECH: { color: 'purple', label: '指定师傅' },
  CITY: { color: 'blue', label: '指定城市' },
  ALL: { color: 'default', label: '全部师傅' },
}

/** 服务项目 = 产品类型 + 服务类型，库里就这几种组合 */
const PROJECT_PRESETS = [
  '净水器安装',
  '净水器维修',
  '洗衣机安装',
  '热水器安装',
  '空调安装',
  '家电安装',
  '家电维修',
]

const CITY_PRESETS = ['武汉', '宜昌', '襄阳', '黄石', '十堰', '荆州']

interface RuleFormValues {
  ruleName: string
  scope: RuleScope
  scopeValue?: string
  calcMode: RuleCalcMode
  projectType?: string
  amountMode: RuleAmountMode
  ratePercent?: number
  fixedAmount?: number
  effectiveFrom: Dayjs
  effectiveTo?: Dayjs
  priority: number
  enabled: boolean
}

export default function CommissionRule() {
  const canEdit = hasPermission('settle:generate')

  const [rules, setRules] = useState<RuleVO[]>([])
  const [loading, setLoading] = useState(false)
  const [techs, setTechs] = useState<Technician[]>([])
  const [techFallback, setTechFallback] = useState(false)

  const [open, setOpen] = useState(false)
  const [saving, setSaving] = useState(false)
  const [togglingId, setTogglingId] = useState<string | null>(null)
  const [form] = Form.useForm<RuleFormValues>()

  const scope = Form.useWatch('scope', form)
  const calcMode = Form.useWatch('calcMode', form)
  const amountMode = Form.useWatch('amountMode', form)

  const load = useCallback(async () => {
    setLoading(true)
    try {
      setRules(await settleApi.rules())
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    void load()
  }, [load])

  /**
   * 规则页只依赖 settle:view，而师傅列表挂在 order:assign / part:view 上，
   * 两个都试一遍；都拿不到就退化成手填师傅 ID，不因为权限把整页卡死。
   */
  useEffect(() => {
    let alive = true
    const pick = async () => {
      try {
        const list = await partApi.technicians()
        if (alive) setTechs(list)
        return
      } catch {
        // 继续试下一个
      }
      try {
        const list = await dispatchApi.technicians()
        if (alive) setTechs(list)
        return
      } catch {
        // 都不可用
      }
      if (alive) setTechFallback(true)
    }
    void pick()
    return () => {
      alive = false
    }
  }, [])

  const projectOptions = useMemo(() => {
    const set = new Set<string>(PROJECT_PRESETS)
    rules.forEach((r) => {
      if (r.projectType) set.add(r.projectType)
    })
    return Array.from(set).map((p) => ({ value: p }))
  }, [rules])

  const openCreate = () => {
    form.resetFields()
    form.setFieldsValue({
      scope: 'ALL',
      calcMode: 'PER_ORDER',
      amountMode: 'RATE',
      ratePercent: 20,
      priority: 0,
      enabled: true,
      effectiveFrom: dayjs(),
    } as never)
    setOpen(true)
  }

  const submit = async () => {
    try {
      const v = await form.validateFields()
      if (v.scope !== 'ALL' && !v.scopeValue) {
        message.warning(v.scope === 'TECH' ? '请选择适用的师傅' : '请填写适用城市')
        return
      }
      if (v.calcMode === 'PER_ITEM' && !v.projectType?.trim()) {
        message.warning('按项目计费必须填写服务项目，例如「净水器安装」')
        return
      }
      if (v.amountMode === 'RATE' && !v.ratePercent) {
        message.warning('请填写提成比例')
        return
      }
      if (v.amountMode === 'FIXED' && (v.fixedAmount === undefined || v.fixedAmount === null)) {
        message.warning('请填写固定提成金额')
        return
      }

      setSaving(true)
      await settleApi.saveRule({
        ruleName: v.ruleName.trim(),
        scope: v.scope,
        scopeValue: v.scope === 'ALL' ? undefined : String(v.scopeValue),
        calcMode: v.calcMode,
        projectType: v.calcMode === 'PER_ITEM' ? v.projectType?.trim() : undefined,
        amountMode: v.amountMode,
        rate: v.amountMode === 'RATE' ? Number((Number(v.ratePercent) / 100).toFixed(4)) : undefined,
        fixedAmount: v.amountMode === 'FIXED' ? Number(v.fixedAmount) : undefined,
        effectiveFrom: v.effectiveFrom.format('YYYY-MM-DD'),
        effectiveTo: v.effectiveTo ? v.effectiveTo.format('YYYY-MM-DD') : undefined,
        priority: Number(v.priority ?? 0),
        enabled: v.enabled ? 1 : 0,
      })
      message.success('规则已新增，下个月生成结算单时按新规则计算')
      setOpen(false)
      void load()
    } catch (e) {
      if (e instanceof Error) message.error(e.message)
    } finally {
      setSaving(false)
    }
  }

  const toggle = async (row: RuleVO) => {
    setTogglingId(row.id)
    try {
      const next = row.enabled === 1 ? false : true
      await settleApi.toggleRule(row.id, next)
      message.success(next ? '规则已启用' : '规则已停用，之后的结算不再命中它')
      void load()
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setTogglingId(null)
    }
  }

  const columns: ColumnsType<RuleVO> = [
    {
      title: '规则名称',
      dataIndex: 'ruleName',
      width: 200,
      render: (v: string, r) => (
        <span>
          {v}
          {r.enabled === 0 ? (
            <Tag bordered={false} style={{ marginLeft: 6, fontSize: 10 }}>
              停用
            </Tag>
          ) : null}
        </span>
      ),
    },
    {
      title: '适用范围',
      width: 176,
      render: (_, r) => (
        <span>
          <Tag color={SCOPE_META[r.scope]?.color} bordered={false}>
            {SCOPE_META[r.scope]?.label ?? r.scope}
          </Tag>
          {r.scope !== 'ALL' ? <span style={{ fontSize: 12.5 }}>{r.scopeLabel ?? r.scopeValue}</span> : null}
        </span>
      ),
    },
    {
      title: '计算方式',
      width: 168,
      render: (_, r) =>
        r.calcMode === 'PER_ITEM' ? (
          <span>
            按项目
            <div className="timeline-remark">{r.projectType}</div>
          </span>
        ) : (
          <span>按单整单</span>
        ),
    },
    {
      title: '提成标准',
      width: 130,
      align: 'right',
      render: (_, r) => (
        <span className="mono" style={{ fontWeight: 600 }}>
          {r.amountMode === 'FIXED' ? `¥${Number(r.fixedAmount ?? 0).toFixed(2)}` : `${(Number(r.rate ?? 0) * 100).toFixed(2)}%`}
        </span>
      ),
    },
    {
      title: '生效期',
      width: 190,
      render: (_, r) => (
        <span className="mono text-muted" style={{ fontSize: 12 }}>
          {r.effectiveFrom}
          {r.effectiveTo ? ` ~ ${r.effectiveTo}` : ' 起长期'}
        </span>
      ),
    },
    {
      title: '优先级',
      dataIndex: 'priority',
      width: 80,
      align: 'right',
      render: (v: number) => <span className="mono">{v}</span>,
    },
    {
      title: '状态',
      width: 110,
      render: (_, r) =>
        r.enabled === 0 ? (
          <Tag bordered={false}>已停用</Tag>
        ) : r.effective ? (
          <Tag color="success" bordered={false}>
            生效中
          </Tag>
        ) : (
          <Tag color="warning" bordered={false}>
            未在有效期
          </Tag>
        ),
    },
    ...(canEdit
      ? [
          {
            title: '操作',
            width: 96,
            fixed: 'right' as const,
            render: (_: unknown, r: RuleVO) => (
              <Popconfirm
                title={r.enabled === 1 ? '停用这条规则？' : '启用这条规则？'}
                description={
                  r.enabled === 1
                    ? '停用后，之后的结算不再命中它；已生成的结算单不受影响。'
                    : '启用后，下次生成结算单就会命中它。'
                }
                okText={r.enabled === 1 ? '停用' : '启用'}
                cancelText="取消"
                onConfirm={() => void toggle(r)}
              >
                <Button type="link" size="small" loading={togglingId === r.id}>
                  {r.enabled === 1 ? '停用' : '启用'}
                </Button>
              </Popconfirm>
            ),
          },
        ]
      : []),
  ]

  return (
    <>
      <Card className="page-card" bordered style={{ marginBottom: 14 }}>
        <Alert
          type="info"
          showIcon
          message="提成规则怎么命中"
          description={
            <div style={{ fontSize: 12.5, lineHeight: 1.9 }}>
              1. 先按范围逐级找：<b>指定师傅</b> → <b>指定城市</b> → <b>全部师傅</b>，某一级没有可用规则才落到下一级，所以师傅的专属规则一定压过全局规则。
              <br />
              2. 同一级内，先找「按项目」且项目名完全匹配的规则，没有才用「按单整单」。
              <br />
              3. 同级同类型有多条时，按 <b>优先级降序 → 生效日期最新</b> 取第一条，只取一条不叠加。
            </div>
          }
        />
      </Card>

      <Card className="page-card" bordered>
        <div className="page-toolbar">
          <Button icon={<ReloadOutlined />} onClick={() => void load()}>
            刷新
          </Button>
          <Text type="secondary" style={{ fontSize: 12 }}>
            共 {rules.length} 条规则，生效中 {rules.filter((r) => r.enabled === 1 && r.effective).length} 条
          </Text>
          <div className="page-toolbar__spacer" />
          {canEdit ? (
            <Button type="primary" icon={<PlusOutlined />} onClick={openCreate}>
              新增规则
            </Button>
          ) : null}
        </div>

        <Table<RuleVO>
          rowKey="id"
          size="middle"
          loading={loading}
          columns={columns}
          dataSource={rules}
          scroll={{ x: 1120 }}
          rowClassName={(r) => (r.enabled === 1 && r.effective ? '' : 'text-muted')}
          pagination={false}
        />
      </Card>

      <Modal
        open={open}
        title={
          <span>
            <SlidersOutlined /> 新增提成规则
          </span>
        }
        width={680}
        onCancel={() => setOpen(false)}
        onOk={() => void submit()}
        confirmLoading={saving}
        okText="保存"
        destroyOnClose
        styles={{ body: { maxHeight: 'calc(100vh - 220px)', overflowY: 'auto' } }}
      >
        <Form form={form} layout="vertical" style={{ marginTop: 12 }}>
          <Form.Item
            name="ruleName"
            label="规则名称"
            rules={[{ required: true, message: '请填写规则名称' }]}
          >
            <Input placeholder="如：净水器安装 30% / 武汉基础按单 20%" maxLength={64} />
          </Form.Item>

          <Row gutter={12}>
            <Col span={12}>
              <Form.Item name="scope" label="适用范围" rules={[{ required: true }]}>
                <Radio.Group
                  onChange={() => form.setFieldValue('scopeValue', undefined)}
                  options={[
                    { value: 'ALL', label: '全部师傅' },
                    { value: 'CITY', label: '指定城市' },
                    { value: 'TECH', label: '指定师傅' },
                  ]}
                />
              </Form.Item>
            </Col>
            <Col span={12}>
              {scope === 'CITY' ? (
                <Form.Item
                  name="scopeValue"
                  label="适用城市"
                  rules={[{ required: true, message: '请填写城市' }]}
                  tooltip="与工单上的城市字段一致，库里是「武汉」这种不带「市」的写法"
                >
                  <AutoComplete
                    options={CITY_PRESETS.map((c) => ({ value: c }))}
                    placeholder="如：武汉"
                    filterOption={(input, option) =>
                      String(option?.value ?? '').includes(input)
                    }
                  />
                </Form.Item>
              ) : null}
              {scope === 'TECH' ? (
                <Form.Item
                  name="scopeValue"
                  label="适用师傅"
                  rules={[{ required: true, message: '请选择师傅' }]}
                  tooltip="专属规则优先于全局规则，不论计算方式"
                >
                  {techFallback || techs.length === 0 ? (
                    <Input placeholder="师傅 ID，如 3001" />
                  ) : (
                    <Select
                      showSearch
                      optionFilterProp="label"
                      placeholder="按姓名 / 工号搜索"
                      options={techs.map((t) => ({
                        value: t.id,
                        label: `${t.name}（${t.techNo}）`,
                      }))}
                    />
                  )}
                </Form.Item>
              ) : null}
            </Col>
          </Row>

          <Row gutter={12}>
            <Col span={12}>
              <Form.Item name="calcMode" label="计算方式" rules={[{ required: true }]}>
                <Radio.Group
                  options={[
                    { value: 'PER_ORDER', label: '按单整单' },
                    { value: 'PER_ITEM', label: '按服务项目' },
                  ]}
                />
              </Form.Item>
            </Col>
            <Col span={12}>
              {calcMode === 'PER_ITEM' ? (
                <Form.Item
                  name="projectType"
                  label="服务项目"
                  rules={[{ required: true, message: '请填写服务项目' }]}
                  tooltip="取工单的「产品类型 + 服务类型」拼接，如 净水器 + 安装 = 净水器安装"
                >
                  <AutoComplete
                    options={projectOptions}
                    placeholder="如：净水器安装"
                    filterOption={(input, option) =>
                      String(option?.value ?? '').includes(input)
                    }
                  />
                </Form.Item>
              ) : null}
            </Col>
          </Row>

          <Row gutter={12}>
            <Col span={12}>
              <Form.Item name="amountMode" label="金额方式" rules={[{ required: true }]}>
                <Radio.Group
                  options={[
                    { value: 'RATE', label: '按比例' },
                    { value: 'FIXED', label: '固定金额' },
                  ]}
                />
              </Form.Item>
            </Col>
            <Col span={12}>
              {amountMode === 'RATE' ? (
                <Form.Item
                  name="ratePercent"
                  label="提成比例"
                  rules={[{ required: true, message: '请填写比例' }]}
                  tooltip="按工单合计（含材料费）计费；口径开关见 settlement.material_in_base"
                >
                  <InputNumber min={0} max={100} precision={2} addonAfter="%" style={{ width: '100%' }} />
                </Form.Item>
              ) : (
                <Form.Item
                  name="fixedAmount"
                  label="固定提成（元/单）"
                  rules={[{ required: true, message: '请填写金额' }]}
                >
                  <InputNumber min={0} precision={2} addonAfter="元" style={{ width: '100%' }} />
                </Form.Item>
              )}
            </Col>
          </Row>

          <Row gutter={12}>
            <Col span={12}>
              <Form.Item
                name="effectiveFrom"
                label="生效日期"
                rules={[{ required: true, message: '请选择生效日期' }]}
              >
                <DatePicker style={{ width: '100%' }} />
              </Form.Item>
            </Col>
            <Col span={12}>
              <Form.Item name="effectiveTo" label="失效日期" tooltip="不填表示长期有效">
                <DatePicker style={{ width: '100%' }} />
              </Form.Item>
            </Col>
          </Row>

          <Row gutter={12}>
            <Col span={12}>
              <Form.Item
                name="priority"
                label="优先级"
                tooltip="同范围同类型多条规则时，数字大的先命中"
              >
                <InputNumber min={0} max={999} style={{ width: '100%' }} />
              </Form.Item>
            </Col>
            <Col span={12}>
              <Form.Item name="enabled" label="立即启用" valuePropName="checked">
                <Switch />
              </Form.Item>
            </Col>
          </Row>

          <Alert
            type="warning"
            showIcon
            message="规则只增不改"
            description="规则影响所有人的提成，为免误改，这里只支持新增与启停。要改口径请新建一条并停用旧的，历史结算单按生成时的规则留档。"
          />
        </Form>
      </Modal>
    </>
  )
}
