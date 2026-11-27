import { useCallback, useEffect, useMemo, useState } from 'react'
import {
  AutoComplete,
  Button,
  Card,
  Col,
  Form,
  Input,
  Modal,
  Row,
  Select,
  Space,
  Switch,
  Table,
  Tag,
  Tooltip,
  Typography,
  message,
} from 'antd'
import type { ColumnsType } from 'antd/es/table'
import { PlusOutlined, ReloadOutlined } from '@ant-design/icons'
import { techApi } from '../api'
import { hasPermission } from '../store/auth'
import type { TechnicianOptionsVO, TechnicianRowVO, TechnicianSavePayload } from '../types'

const { Text } = Typography

const SETTLE_LABEL: Record<string, string> = {
  MONTHLY: '月结',
  WEEKLY: '周结',
  PER_ORDER: '单结',
}

const SKILL_LEVEL_LABEL = ['', '入门', '一般', '熟练', '精通', '专家']

const EMPTY_OPTIONS: TechnicianOptionsVO = { skills: [], cities: [], settleModes: [] }

export default function TechnicianManage() {
  const canEdit = hasPermission('tech:edit')

  const [rows, setRows] = useState<TechnicianRowVO[]>([])
  const [total, setTotal] = useState(0)
  const [loading, setLoading] = useState(false)
  const [pageNo, setPageNo] = useState(1)
  const [pageSize, setPageSize] = useState(10)

  const [city, setCity] = useState<string | undefined>()
  const [onDuty, setOnDuty] = useState<number | undefined>()
  const [accountStatus, setAccountStatus] = useState<number | undefined>()
  const [skillCode, setSkillCode] = useState<string | undefined>()
  const [keyword, setKeyword] = useState('')
  const [options, setOptions] = useState<TechnicianOptionsVO>(EMPTY_OPTIONS)

  const [open, setOpen] = useState(false)
  const [editing, setEditing] = useState<TechnicianRowVO | null>(null)
  const [submitting, setSubmitting] = useState(false)
  const [dutyLoading, setDutyLoading] = useState<string | null>(null)
  const [form] = Form.useForm<TechnicianSavePayload & { skillCodes?: string[] }>()
  const watchedCity = Form.useWatch('city', form)

  const load = useCallback(async () => {
    setLoading(true)
    try {
      const res = await techApi.page({
        pageNo,
        pageSize,
        city,
        onDuty,
        accountStatus,
        skillCode,
        keyword: keyword.trim() || undefined,
      })
      setRows(res.records)
      setTotal(res.total)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setLoading(false)
    }
  }, [pageNo, pageSize, city, onDuty, accountStatus, skillCode, keyword])

  const loadOptions = useCallback(async () => {
    try {
      setOptions(await techApi.options())
    } catch {
      // 字典失败不阻塞列表，表单会退化成纯文本输入
    }
  }, [])

  useEffect(() => {
    void load()
  }, [load])

  useEffect(() => {
    void loadOptions()
  }, [loadOptions])

  const districtOptions = useMemo(() => {
    const hit = options.cities.find((c) => c.city === watchedCity)
    return (hit?.districts ?? []).map((d) => ({ value: d }))
  }, [options.cities, watchedCity])

  const openCreate = () => {
    setEditing(null)
    form.resetFields()
    form.setFieldsValue({ onDuty: 1, settleMode: 'MONTHLY', skillCodes: [], accountStatus: 1 })
    setOpen(true)
  }

  const openEdit = (row: TechnicianRowVO) => {
    setEditing(row)
    form.setFieldsValue({
      techNo: row.techNo,
      name: row.name,
      phone: row.phone,
      city: row.city,
      district: row.district,
      onDuty: row.onDuty,
      settleMode: row.settleMode || 'MONTHLY',
      skillCodes: row.skills.map((s) => s.skillCode),
      accountStatus: row.accountStatus ?? 1,
      password: undefined,
    })
    setOpen(true)
  }

  const submit = async () => {
    let values: TechnicianSavePayload
    try {
      values = await form.validateFields()
    } catch {
      return
    }
    setSubmitting(true)
    try {
      const payload: TechnicianSavePayload = {
        ...values,
        techNo: values.techNo?.trim() || undefined,
        password: values.password?.trim() || undefined,
      }
      if (editing) {
        await techApi.update(editing.id, payload)
        message.success('已保存')
      } else {
        const created = await techApi.create(payload)
        message.success(`已新增 ${created.name}（${created.techNo}），师傅端账号同步创建`)
      }
      setOpen(false)
      void load()
      void loadOptions()
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setSubmitting(false)
    }
  }

  const toggleDuty = async (row: TechnicianRowVO, checked: boolean) => {
    setDutyLoading(row.id)
    try {
      await techApi.toggleDuty(row.id, checked ? 1 : 0)
      setRows((prev) => prev.map((r) => (r.id === row.id ? { ...r, onDuty: checked ? 1 : 0 } : r)))
      message.success(`${row.name} 已${checked ? '上班' : '休息'}`)
    } catch (e) {
      message.error((e as Error).message)
      void load()
    } finally {
      setDutyLoading(null)
    }
  }

  const resetPassword = (row: TechnicianRowVO) => {
    Modal.confirm({
      title: `重置 ${row.name}（${row.techNo}）的登录密码？`,
      content: '密码将重置为默认口令 Tech@123，请提醒师傅登录后尽快修改。已登录的设备在 token 过期前仍可用。',
      okText: '确认重置',
      onOk: async () => {
        try {
          await techApi.resetPassword(row.id)
          message.success('密码已重置为 Tech@123')
        } catch (e) {
          message.error((e as Error).message)
        }
      },
    })
  }

  const columns: ColumnsType<TechnicianRowVO> = [
    {
      title: '工号',
      dataIndex: 'techNo',
      width: 84,
      render: (v: string) => <span style={{ fontFamily: 'ui-monospace, Consolas, monospace' }}>{v}</span>,
    },
    {
      title: '师傅',
      dataIndex: 'name',
      width: 126,
      render: (_, r) => (
        <div>
          <div>{r.name}</div>
          <Text type="secondary" style={{ fontSize: 11 }}>
            {r.phone}
          </Text>
        </div>
      ),
    },
    {
      title: '城市 / 区域',
      dataIndex: 'city',
      width: 140,
      render: (_, r) => (
        <span>
          {r.city}
          <Text type="secondary" style={{ fontSize: 11, marginLeft: 4 }}>
            {r.district}
          </Text>
        </span>
      ),
    },
    {
      title: '技能',
      dataIndex: 'skills',
      render: (_, r) => {
        if (!r.skills.length) {
          return <Text type="secondary">未登记</Text>
        }
        const shown = r.skills.slice(0, 2)
        const rest = r.skills.length - shown.length
        return (
          <Space size={4} wrap>
            {shown.map((s) => (
              <Tooltip key={s.skillCode} title={`熟练度：${SKILL_LEVEL_LABEL[s.level ?? 3] ?? s.level}`}>
                <Tag bordered={false}>{s.skillName}</Tag>
              </Tooltip>
            ))}
            {rest > 0 && (
              <Tooltip title={r.skills.map((s) => s.skillName).join('、')}>
                <Tag bordered={false} color="blue">
                  +{rest}
                </Tag>
              </Tooltip>
            )}
          </Space>
        )
      },
    },
    {
      title: '在手',
      dataIndex: 'currentOrders',
      width: 64,
      align: 'right',
      sorter: (a, b) => a.currentOrders - b.currentOrders,
      render: (v: number) => (
        <span style={{ fontFamily: 'ui-monospace, Consolas, monospace', color: v >= 4 ? '#cf1322' : undefined }}>
          {v}
        </span>
      ),
    },
    {
      title: '评分',
      dataIndex: 'score',
      width: 68,
      align: 'right',
      sorter: (a, b) => Number(a.score) - Number(b.score),
      render: (v: number) => (
        <span style={{ color: Number(v) >= 4.5 ? '#389e0d' : undefined }}>{Number(v ?? 0).toFixed(2)}</span>
      ),
    },
    {
      title: '结算',
      dataIndex: 'settleMode',
      width: 70,
      render: (v: string) => SETTLE_LABEL[v] ?? v,
    },
    {
      title: '在岗',
      dataIndex: 'onDuty',
      width: 76,
      render: (v: number, r) => (
        <Switch
          size="small"
          checked={v === 1}
          disabled={!canEdit}
          loading={dutyLoading === r.id}
          onChange={(checked) => void toggleDuty(r, checked)}
        />
      ),
    },
    {
      title: '账号',
      dataIndex: 'accountStatus',
      width: 78,
      render: (v: number | null | undefined) =>
        v === null || v === undefined ? (
          <Text type="secondary">未绑定</Text>
        ) : v === 1 ? (
          <Tag bordered={false} color="green">
            启用
          </Tag>
        ) : (
          <Tag bordered={false} color="red">
            已停用
          </Tag>
        ),
    },
    {
      title: '操作',
      key: 'action',
      width: 152,
      render: (_, r) => (
        <Space size={2}>
          <Button type="link" size="small" disabled={!canEdit} onClick={() => openEdit(r)}>
            编辑
          </Button>
          <Button type="link" size="small" disabled={!canEdit} onClick={() => resetPassword(r)}>
            重置密码
          </Button>
        </Space>
      ),
    },
  ]

  return (
    <Card className="page-card" bordered>
      <div className="page-toolbar">
        <Space size={8} wrap>
          <Select
            allowClear
            placeholder="城市"
            style={{ width: 110 }}
            value={city}
            onChange={(v) => {
              setCity(v)
              setPageNo(1)
            }}
            options={options.cities.map((c) => ({ value: c.city, label: c.city }))}
          />
          <Select
            allowClear
            placeholder="在岗状态"
            style={{ width: 116 }}
            value={onDuty}
            onChange={(v) => {
              setOnDuty(v)
              setPageNo(1)
            }}
            options={[
              { value: 1, label: '在岗' },
              { value: 0, label: '休息' },
            ]}
          />
          <Select
            allowClear
            placeholder="账号状态"
            style={{ width: 116 }}
            value={accountStatus}
            onChange={(v) => {
              setAccountStatus(v)
              setPageNo(1)
            }}
            options={[
              { value: 1, label: '启用' },
              { value: 0, label: '已停用' },
            ]}
          />
          <Select
            allowClear
            placeholder="技能"
            style={{ width: 132 }}
            value={skillCode}
            onChange={(v) => {
              setSkillCode(v)
              setPageNo(1)
            }}
            options={options.skills.map((s) => ({ value: s.skillCode, label: s.skillName }))}
          />
          <Input.Search
            allowClear
            placeholder="姓名 / 工号 / 手机号"
            style={{ width: 200 }}
            onSearch={(v) => {
              setKeyword(v)
              setPageNo(1)
            }}
          />
        </Space>
        <Space>
          <Button
            icon={<ReloadOutlined />}
            onClick={() => {
              void load()
              void loadOptions()
            }}
          >
            刷新
          </Button>
          {canEdit && (
            <Button type="primary" icon={<PlusOutlined />} onClick={openCreate}>
              新增师傅
            </Button>
          )}
        </Space>
      </div>

      <Table<TechnicianRowVO>
        rowKey="id"
        size="middle"
        loading={loading}
        columns={columns}
        dataSource={rows}
        scroll={{ x: 1120 }}
        pagination={{
          current: pageNo,
          pageSize,
          total: Number(total),
          showTotal: (t) => `共 ${t} 人`,
          onChange: (p, s) => {
            setPageNo(p)
            setPageSize(s)
          },
        }}
      />

      <Modal
        open={open}
        title={editing ? `编辑师傅 · ${editing.techNo}` : '新增师傅'}
        okText="保存"
        confirmLoading={submitting}
        onOk={() => void submit()}
        onCancel={() => setOpen(false)}
        width={640}
        destroyOnClose
      >
        <Form form={form} layout="vertical" style={{ marginTop: 8 }}>
          <Row gutter={12}>
            <Col span={12}>
              <Form.Item
                name="techNo"
                label="工号（登录名）"
                extra={editing ? '工号创建后不可修改' : '留空自动生成 T0xx'}
                rules={[
                  {
                    validator: (_, v) =>
                      !v || /^[A-Za-z0-9-]{2,20}$/.test(v)
                        ? Promise.resolve()
                        : Promise.reject(new Error('只能是 2~20 位字母、数字或短横线')),
                  },
                ]}
              >
                <Input placeholder="留空自动生成" disabled={!!editing} maxLength={20} />
              </Form.Item>
            </Col>
            <Col span={12}>
              <Form.Item name="name" label="姓名" rules={[{ required: true, message: '请填写姓名' }]}>
                <Input placeholder="师傅姓名" maxLength={64} />
              </Form.Item>
            </Col>
            <Col span={12}>
              <Form.Item
                name="phone"
                label="手机号"
                rules={[
                  { required: true, message: '请填写手机号' },
                  { pattern: /^1[3-9]\d{9}$/, message: '手机号格式不正确' },
                ]}
              >
                <Input placeholder="11 位手机号" maxLength={11} />
              </Form.Item>
            </Col>
            <Col span={12}>
              <Form.Item name="city" label="城市" rules={[{ required: true, message: '请选择或填写城市' }]}>
                <AutoComplete
                  options={options.cities.map((c) => ({ value: c.city }))}
                  placeholder="武汉 / 长沙 / 南昌…"
                  filterOption={(input, option) => String(option?.value ?? '').includes(input)}
                />
              </Form.Item>
            </Col>
            <Col span={12}>
              <Form.Item name="district" label="常驻区域" rules={[{ required: true, message: '请填写区域' }]}>
                <AutoComplete options={districtOptions} placeholder="如 洪山区" />
              </Form.Item>
            </Col>
            <Col span={12}>
              <Form.Item name="settleMode" label="结算方式">
                <Select
                  options={options.settleModes.map((m) => ({ value: m, label: SETTLE_LABEL[m] ?? m }))}
                />
              </Form.Item>
            </Col>
            <Col span={24}>
              <Form.Item name="skillCodes" label="技能" extra="派工会优先匹配具备对应技能的师傅">
                <Select
                  mode="multiple"
                  allowClear
                  placeholder="选择技能"
                  options={options.skills.map((s) => ({ value: s.skillCode, label: s.skillName }))}
                />
              </Form.Item>
            </Col>
            <Col span={8}>
              <Form.Item
                name="onDuty"
                label="在岗状态"
                getValueProps={(v) => ({ checked: v === 1 })}
                normalize={(v) => (v ? 1 : 0)}
              >
                <Switch checkedChildren="在岗" unCheckedChildren="休息" />
              </Form.Item>
            </Col>
            <Col span={8}>
              <Form.Item
                name="accountStatus"
                label="账号状态"
                extra={editing ? '' : '新增默认启用'}
                getValueProps={(v) => ({ checked: v === 1 })}
                normalize={(v) => (v ? 1 : 0)}
              >
                <Switch checkedChildren="启用" unCheckedChildren="停用" disabled={!editing} />
              </Form.Item>
            </Col>
            {!editing && (
              <Col span={8}>
                <Form.Item name="password" label="初始密码" extra="留空为 Tech@123">
                  <Input.Password placeholder="可选" maxLength={32} />
                </Form.Item>
              </Col>
            )}
          </Row>
        </Form>
      </Modal>
    </Card>
  )
}
