import { useCallback, useEffect, useState } from 'react'
import {
  Button,
  Card,
  Form,
  Input,
  Modal,
  Select,
  Space,
  Switch,
  Table,
  Tag,
  Typography,
  message,
} from 'antd'
import type { ColumnsType } from 'antd/es/table'
import { PlusOutlined, ReloadOutlined } from '@ant-design/icons'
import dayjs from 'dayjs'
import { systemApi } from '../api'
import NoPermission from '../components/NoPermission'
import { getProfile, hasPermission } from '../store/auth'
import type { AdminUserSavePayload, AdminUserVO, RoleVO } from '../types'

const { Text } = Typography

const fmt = (v?: string) => (v ? dayjs(v).format('YYYY-MM-DD HH:mm') : '—')

export default function SystemUsers() {
  const canEdit = hasPermission('system:user')
  const me = getProfile()

  const [rows, setRows] = useState<AdminUserVO[]>([])
  const [total, setTotal] = useState(0)
  const [loading, setLoading] = useState(false)
  const [pageNo, setPageNo] = useState(1)
  const [pageSize, setPageSize] = useState(10)

  const [keyword, setKeyword] = useState('')
  const [status, setStatus] = useState<number | undefined>()
  const [roleId, setRoleId] = useState<string | undefined>()
  const [roles, setRoles] = useState<RoleVO[]>([])

  const [open, setOpen] = useState(false)
  const [editing, setEditing] = useState<AdminUserVO | null>(null)
  const [submitting, setSubmitting] = useState(false)
  const [statusLoading, setStatusLoading] = useState<string | null>(null)
  const [form] = Form.useForm<AdminUserSavePayload>()

  const load = useCallback(async () => {
    setLoading(true)
    try {
      const res = await systemApi.users({
        pageNo,
        pageSize,
        keyword: keyword.trim() || undefined,
        status,
        roleId,
      })
      setRows(res.records)
      setTotal(res.total)
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setLoading(false)
    }
  }, [pageNo, pageSize, keyword, status, roleId])

  const loadRoles = useCallback(async () => {
    try {
      setRoles(await systemApi.roles())
    } catch {
      // 角色字典失败不影响列表，筛选与表单会退化为空下拉
    }
  }, [])

  useEffect(() => {
    void load()
  }, [load])

  useEffect(() => {
    void loadRoles()
  }, [loadRoles])

  const openCreate = () => {
    setEditing(null)
    form.resetFields()
    form.setFieldsValue({ status: 1, roleIds: [] })
    setOpen(true)
  }

  const openEdit = (row: AdminUserVO) => {
    setEditing(row)
    form.setFieldsValue({
      username: row.username,
      realName: row.realName,
      phone: row.phone,
      status: row.status,
      roleIds: row.roles.map((r) => r.roleId),
      password: undefined,
    })
    setOpen(true)
  }

  const submit = async () => {
    let values: AdminUserSavePayload
    try {
      values = await form.validateFields()
    } catch {
      return
    }
    setSubmitting(true)
    try {
      const payload: AdminUserSavePayload = {
        ...values,
        username: values.username?.trim(),
        password: values.password?.trim() || undefined,
      }
      if (editing) {
        await systemApi.updateUser(editing.id, payload)
        message.success('已保存')
      } else {
        await systemApi.createUser(payload)
        message.success(
          payload.password ? '账号已创建' : '账号已创建，初始密码为 Admin@123',
        )
      }
      setOpen(false)
      void load()
      void loadRoles()
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setSubmitting(false)
    }
  }

  const toggleStatus = async (row: AdminUserVO, checked: boolean) => {
    setStatusLoading(row.id)
    try {
      await systemApi.toggleUserStatus(row.id, checked ? 1 : 0)
      setRows((prev) => prev.map((r) => (r.id === row.id ? { ...r, status: checked ? 1 : 0 } : r)))
      message.success(`${row.username} 已${checked ? '启用' : '停用'}`)
    } catch (e) {
      message.error((e as Error).message)
      void load()
    } finally {
      setStatusLoading(null)
    }
  }

  const resetPassword = (row: AdminUserVO) => {
    Modal.confirm({
      title: `重置 ${row.realName}（${row.username}）的登录密码？`,
      content: '密码将重置为默认口令 Admin@123，请提醒本人登录后尽快修改。',
      okText: '确认重置',
      onOk: async () => {
        try {
          await systemApi.resetUserPassword(row.id)
          message.success('密码已重置为 Admin@123')
        } catch (e) {
          message.error((e as Error).message)
        }
      },
    })
  }

  if (!canEdit) {
    return <NoPermission tip="账号管理需要「账号管理」权限，请联系超级管理员分配。" />
  }

  const columns: ColumnsType<AdminUserVO> = [
    {
      title: '账号',
      dataIndex: 'username',
      width: 176,
      render: (v: string, r) => (
        <div>
          <Space size={4}>
            <span style={{ fontFamily: 'ui-monospace, Consolas, monospace' }}>{v}</span>
            {v === me?.username && (
              <Tag bordered={false} color="blue" style={{ marginInlineEnd: 0 }}>
                当前登录
              </Tag>
            )}
          </Space>
          <div>
            <Text type="secondary" style={{ fontSize: 11 }}>
              {r.realName}
            </Text>
          </div>
        </div>
      ),
    },
    {
      title: '角色',
      dataIndex: 'roles',
      width: 240,
      render: (_, r) =>
        r.roles?.length ? (
          <Space size={4} wrap>
            {r.roles.map((role) => (
              <Tag
                key={role.roleId}
                bordered={false}
                color={role.roleCode === 'SUPER_ADMIN' ? 'gold' : 'blue'}
              >
                {role.roleName}
              </Tag>
            ))}
          </Space>
        ) : (
          <Text type="secondary">未分配</Text>
        ),
    },
    {
      title: '手机号',
      dataIndex: 'phone',
      width: 128,
      render: (v?: string) => v || <Text type="secondary">—</Text>,
    },
    {
      title: '状态',
      dataIndex: 'status',
      width: 78,
      render: (v: number, r) => (
        <Switch
          size="small"
          checked={v === 1}
          disabled={!canEdit || r.username === me?.username}
          loading={statusLoading === r.id}
          onChange={(checked) => void toggleStatus(r, checked)}
        />
      ),
    },
    {
      title: '最后登录',
      dataIndex: 'lastLoginAt',
      width: 150,
      render: (v?: string) => <Text type="secondary">{fmt(v)}</Text>,
    },
    {
      title: '创建时间',
      dataIndex: 'createdAt',
      width: 150,
      render: (v?: string) => <Text type="secondary">{fmt(v)}</Text>,
    },
    {
      title: '操作',
      key: 'action',
      width: 146,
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
            placeholder="角色"
            style={{ width: 150 }}
            value={roleId}
            onChange={(v) => {
              setRoleId(v)
              setPageNo(1)
            }}
            options={roles.map((r) => ({ value: r.id, label: r.roleName }))}
          />
          <Select
            allowClear
            placeholder="账号状态"
            style={{ width: 116 }}
            value={status}
            onChange={(v) => {
              setStatus(v)
              setPageNo(1)
            }}
            options={[
              { value: 1, label: '启用' },
              { value: 0, label: '已停用' },
            ]}
          />
          <Input.Search
            allowClear
            placeholder="登录名 / 姓名 / 手机号"
            style={{ width: 220 }}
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
              void loadRoles()
            }}
          >
            刷新
          </Button>
          {canEdit && (
            <Button type="primary" icon={<PlusOutlined />} onClick={openCreate}>
              新增账号
            </Button>
          )}
        </Space>
      </div>

      <Table<AdminUserVO>
        rowKey="id"
        size="middle"
        loading={loading}
        columns={columns}
        dataSource={rows}
        scroll={{ x: 1060 }}
        pagination={{
          current: pageNo,
          pageSize,
          total: Number(total),
          showTotal: (t) => `共 ${t} 个账号`,
          onChange: (p, s) => {
            setPageNo(p)
            setPageSize(s)
          },
        }}
      />

      <Modal
        open={open}
        title={editing ? `编辑账号 · ${editing.username}` : '新增后台账号'}
        okText="保存"
        confirmLoading={submitting}
        onOk={() => void submit()}
        onCancel={() => setOpen(false)}
        width={560}
        destroyOnClose
      >
        <Form form={form} layout="vertical" style={{ marginTop: 8 }}>
          <Form.Item
            name="username"
            label="登录名"
            extra={editing ? '登录名创建后不可修改' : '3~32 位字母、数字或下划线，登录后台时使用'}
            rules={[
              { required: true, message: '请填写登录名' },
              { pattern: /^[A-Za-z0-9_]{3,32}$/, message: '3~32 位字母、数字或下划线' },
            ]}
          >
            <Input placeholder="如 kefu03" disabled={!!editing} maxLength={32} autoComplete="off" />
          </Form.Item>

          <Form.Item
            name="realName"
            label="姓名"
            rules={[{ required: true, message: '请填写姓名' }]}
          >
            <Input placeholder="真实姓名，用于工单与结算留痕" maxLength={64} />
          </Form.Item>

          <Form.Item
            name="phone"
            label="手机号"
            rules={[{ pattern: /^1[3-9]\d{9}$/, message: '手机号格式不正确' }]}
          >
            <Input placeholder="可选" maxLength={11} />
          </Form.Item>

          <Form.Item
            name="roleIds"
            label="角色"
            extra="角色决定可见菜单与可做的操作，可多选"
            rules={[{ required: true, message: '请至少选择一个角色' }]}
          >
            <Select
              mode="multiple"
              placeholder="选择角色"
              options={roles.map((r) => ({
                value: r.id,
                label: `${r.roleName}（${r.roleCode}）`,
              }))}
            />
          </Form.Item>

          <Space size={16} align="start" style={{ width: '100%' }}>
            {!editing && (
              <Form.Item
                name="password"
                label="初始密码"
                extra="留空为 Admin@123"
                style={{ width: 220 }}
                rules={[
                  { min: 8, max: 32, message: '长度需 8-32 位' },
                  {
                    pattern: /^(?=.*[A-Za-z])(?=.*\d).+$/,
                    message: '需同时包含字母和数字',
                  },
                ]}
              >
                <Input.Password placeholder="可选" maxLength={32} autoComplete="new-password" />
              </Form.Item>
            )}
            {editing && (
              <Form.Item
                name="status"
                label="账号状态"
                getValueProps={(v) => ({ checked: v === 1 })}
                normalize={(v) => (v ? 1 : 0)}
              >
                <Switch checkedChildren="启用" unCheckedChildren="停用" />
              </Form.Item>
            )}
          </Space>
        </Form>
      </Modal>
    </Card>
  )
}
