import { useCallback, useEffect, useMemo, useState } from 'react'
import {
  Alert,
  Button,
  Card,
  Col,
  Empty,
  Form,
  Input,
  List,
  Modal,
  Row,
  Space,
  Tag,
  Tree,
  Typography,
  message,
} from 'antd'
import type { DataNode } from 'antd/es/tree'
import { PlusOutlined } from '@ant-design/icons'
import { systemApi } from '../api'
import NoPermission from '../components/NoPermission'
import { hasPermission } from '../store/auth'
import type { PermissionNodeVO, RoleSavePayload, RoleVO } from '../types'

const { Text } = Typography

const TYPE_TAG: Record<string, { color: string; text: string }> = {
  DIR: { color: 'default', text: '目录' },
  MENU: { color: 'blue', text: '菜单' },
  BUTTON: { color: 'cyan', text: '按钮' },
}

/** 拍平取全部权限 id，全选与超管展示用 */
function flattenIds(nodes: PermissionNodeVO[]): string[] {
  const out: string[] = []
  const walk = (list: PermissionNodeVO[]) => {
    list.forEach((n) => {
      out.push(n.id)
      if (n.children?.length) walk(n.children)
    })
  }
  walk(nodes)
  return out
}

/** 取所有含子节点的 id，树数据是异步拉取的，defaultExpandAll 不会生效 */
function collectParentIds(nodes: PermissionNodeVO[]): string[] {
  const out: string[] = []
  nodes.forEach((n) => {
    if (n.children?.length) {
      out.push(n.id)
      out.push(...collectParentIds(n.children))
    }
  })
  return out
}

function toTreeData(nodes: PermissionNodeVO[]): DataNode[] {
  return nodes.map((node) => ({
    key: node.id,
    selectable: false,
    title: (
      <Space size={6}>
        <span style={{ fontWeight: node.permType === 'BUTTON' ? 400 : 500 }}>{node.permName}</span>
        <Tag bordered={false} color={TYPE_TAG[node.permType]?.color}>
          {TYPE_TAG[node.permType]?.text ?? node.permType}
        </Tag>
        {node.permType === 'BUTTON' ? (
          <Text type="secondary" style={{ fontSize: 11, fontFamily: 'ui-monospace, Consolas, monospace' }}>
            {node.permCode}
          </Text>
        ) : (
          node.path && (
            <Text type="secondary" style={{ fontSize: 11 }}>
              {node.path}
            </Text>
          )
        )}
      </Space>
    ),
    children: node.children?.length ? toTreeData(node.children) : undefined,
  }))
}

export default function SystemRoles() {
  const canEdit = hasPermission('system:role')

  const [roles, setRoles] = useState<RoleVO[]>([])
  const [selectedId, setSelectedId] = useState<string>()
  const [tree, setTree] = useState<PermissionNodeVO[]>([])
  const [checked, setChecked] = useState<string[]>([])
  const [loadingPerm, setLoadingPerm] = useState(false)
  const [saving, setSaving] = useState(false)

  const [open, setOpen] = useState(false)
  const [editing, setEditing] = useState<RoleVO | null>(null)
  const [submitting, setSubmitting] = useState(false)
  const [form] = Form.useForm<RoleSavePayload>()

  const selected = roles.find((r) => r.id === selectedId)
  const readOnly = !canEdit || selected?.roleCode === 'SUPER_ADMIN'
  const allIds = useMemo(() => flattenIds(tree), [tree])
  const parentIds = useMemo(() => collectParentIds(tree), [tree])
  const treeData = useMemo(() => toTreeData(tree), [tree])
  const [expanded, setExpanded] = useState<string[]>([])

  useEffect(() => {
    setExpanded(parentIds)
  }, [parentIds])

  const loadRoles = useCallback(async () => {
    try {
      const list = await systemApi.roles()
      setRoles(list)
      setSelectedId((prev) => (prev && list.some((r) => r.id === prev) ? prev : list[0]?.id))
    } catch (e) {
      message.error((e as Error).message)
    }
  }, [])

  const loadTree = useCallback(async () => {
    try {
      setTree(await systemApi.permissionTree())
    } catch (e) {
      message.error((e as Error).message)
    }
  }, [])

  const loadPermissions = useCallback(async (role: RoleVO) => {
    setLoadingPerm(true)
    try {
      if (role.roleCode === 'SUPER_ADMIN') {
        // 超管不落 sys_role_permission 明细，界面直接按全量展示
        setChecked(allIds)
      } else {
        const ids = await systemApi.rolePermissions(role.id)
        setChecked(ids)
      }
    } catch (e) {
      message.error((e as Error).message)
      setChecked([])
    } finally {
      setLoadingPerm(false)
    }
  }, [allIds])

  useEffect(() => {
    void loadRoles()
    void loadTree()
  }, [loadRoles, loadTree])

  useEffect(() => {
    if (!selected) return
    void loadPermissions(selected)
  }, [selected?.id, selected?.roleCode, loadPermissions, selected])

  const save = async () => {
    if (!selected) return
    setSaving(true)
    try {
      await systemApi.saveRolePermissions(selected.id, checked)
      message.success(`已保存「${selected.roleName}」的权限，已登录账号即时生效`)
      await loadRoles()
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setSaving(false)
    }
  }

  const openCreate = () => {
    setEditing(null)
    form.resetFields()
    setOpen(true)
  }

  const openEdit = (role: RoleVO) => {
    setEditing(role)
    form.setFieldsValue({ roleCode: role.roleCode, roleName: role.roleName, remark: role.remark })
    setOpen(true)
  }

  const submitRole = async () => {
    let values: RoleSavePayload
    try {
      values = await form.validateFields()
    } catch {
      return
    }
    setSubmitting(true)
    try {
      if (editing) {
        await systemApi.updateRole(editing.id, values)
        message.success('角色已更新')
      } else {
        const created = await systemApi.createRole(values)
        message.success(`已新增角色 ${created.roleName}，请继续分配权限`)
        setSelectedId(created.id)
      }
      setOpen(false)
      await loadRoles()
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setSubmitting(false)
    }
  }

  const deleteRole = (role: RoleVO) => {
    Modal.confirm({
      title: `删除角色「${role.roleName}」？`,
      content:
        role.userCount > 0
          ? `该角色下还有 ${role.userCount} 个账号，需先调整这些账号的角色后才能删除。`
          : '删除后该角色的权限配置一并清除，操作不可撤销。',
      okText: '确认删除',
      okButtonProps: { danger: true, disabled: role.userCount > 0 },
      onOk: async () => {
        try {
          await systemApi.deleteRole(role.id)
          message.success('角色已删除')
          setSelectedId(undefined)
          await loadRoles()
        } catch (e) {
          message.error((e as Error).message)
        }
      },
    })
  }

  if (!canEdit) {
    return <NoPermission tip="角色权限需要「角色权限」权限，请联系超级管理员分配。" />
  }

  return (
    <Row gutter={16}>
      <Col xs={24} lg={8} xl={7}>
        <Card
          className="page-card"
          bordered
          title="角色"
          extra={
            canEdit && (
              <Button size="small" type="primary" icon={<PlusOutlined />} onClick={openCreate}>
                新增
              </Button>
            )
          }
          styles={{ body: { padding: 8 } }}
        >
          <List
            size="small"
            dataSource={roles}
            split={false}
            renderItem={(role) => {
              const active = role.id === selectedId
              return (
                <List.Item
                  className={`role-item${active ? ' role-item--active' : ''}`}
                  onClick={() => setSelectedId(role.id)}
                >
                  <div style={{ width: '100%' }}>
                    <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
                      <Space size={6}>
                        <span style={{ fontWeight: 600 }}>{role.roleName}</span>
                        {role.roleCode === 'SUPER_ADMIN' && (
                          <Tag bordered={false} color="gold" style={{ marginInlineEnd: 0 }}>
                            内置
                          </Tag>
                        )}
                      </Space>
                      {canEdit && role.roleCode !== 'SUPER_ADMIN' && (
                        <Space size={0}>
                          <Button
                            type="link"
                            size="small"
                            onClick={(e) => {
                              e.stopPropagation()
                              openEdit(role)
                            }}
                          >
                            编辑
                          </Button>
                          <Button
                            type="link"
                            size="small"
                            danger
                            onClick={(e) => {
                              e.stopPropagation()
                              deleteRole(role)
                            }}
                          >
                            删除
                          </Button>
                        </Space>
                      )}
                    </div>
                    <div>
                      <Text type="secondary" style={{ fontSize: 11, fontFamily: 'ui-monospace, Consolas, monospace' }}>
                        {role.roleCode}
                      </Text>
                    </div>
                    <div>
                      <Text type="secondary" style={{ fontSize: 11 }}>
                        {role.userCount} 个账号 · {role.permCount} 项权限
                      </Text>
                    </div>
                  </div>
                </List.Item>
              )
            }}
          />
        </Card>
      </Col>

      <Col xs={24} lg={16} xl={17}>
        <Card
          className="page-card"
          bordered
          title={
            selected ? (
              <Space size={8}>
                <span>{selected.roleName}</span>
                <Text type="secondary" style={{ fontSize: 12, fontWeight: 400 }}>
                  {selected.roleCode}
                </Text>
              </Space>
            ) : (
              '权限配置'
            )
          }
          extra={
            selected && (
              <Space size={8}>
                <Text type="secondary" style={{ fontSize: 12 }}>
                  已选 {checked.length} 项
                </Text>
                <Button size="small" disabled={readOnly} onClick={() => setChecked([])}>
                  清空
                </Button>
                <Button size="small" disabled={readOnly} onClick={() => setChecked(allIds)}>
                  全选
                </Button>
                <Button size="small" type="primary" disabled={readOnly} loading={saving} onClick={() => void save()}>
                  保存
                </Button>
              </Space>
            )
          }
        >
          {!selected ? (
            <Empty description="请选择左侧角色" />
          ) : (
            <>
              {selected.roleCode === 'SUPER_ADMIN' ? (
                <Alert
                  type="info"
                  showIcon
                  style={{ marginBottom: 12 }}
                  message="超级管理员默认拥有全部权限"
                  description="为保证系统始终有人可维护，超级管理员不支持裁剪权限；如需限制范围，请新建角色并分配给账号。"
                />
              ) : (
                <Alert
                  type="warning"
                  showIcon
                  style={{ marginBottom: 12 }}
                  message="菜单与按钮独立勾选"
                  description="勾选「菜单」才会在侧边栏显示入口；勾选「按钮」才允许对应操作。只勾菜单不勾按钮，可以进页面但做不了操作。"
                />
              )}
              <div style={{ maxHeight: 'calc(100vh - 330px)', overflow: 'auto', paddingRight: 4 }}>
                <Tree
                  checkable
                  checkStrictly
                  selectable={false}
                  expandedKeys={expanded}
                  onExpand={(keys) => setExpanded(keys.map(String))}
                  disabled={readOnly}
                  treeData={treeData}
                  checkedKeys={checked}
                  onCheck={(keys) => {
                    const list = Array.isArray(keys) ? keys : keys.checked
                    setChecked((list as string[]).map(String))
                  }}
                />
              </div>
              {loadingPerm && (
                <Text type="secondary" style={{ fontSize: 12 }}>
                  正在加载该角色的权限…
                </Text>
              )}
            </>
          )}
        </Card>
      </Col>

      <Modal
        open={open}
        title={editing ? `编辑角色 · ${editing.roleCode}` : '新增角色'}
        okText="保存"
        confirmLoading={submitting}
        onOk={() => void submitRole()}
        onCancel={() => setOpen(false)}
        width={480}
        destroyOnClose
      >
        <Form form={form} layout="vertical" style={{ marginTop: 8 }}>
          <Form.Item
            name="roleCode"
            label="角色编码"
            extra={editing ? '角色编码创建后不可修改' : '大写字母开头，如 QC_AUDIT；用于代码与审计识别'}
            rules={[
              { required: true, message: '请填写角色编码' },
              {
                pattern: /^[A-Z][A-Z0-9_]{2,31}$/,
                message: '大写字母开头，3~32 位大写字母、数字或下划线',
              },
            ]}
          >
            <Input placeholder="如 QC_AUDIT" disabled={!!editing} maxLength={32} />
          </Form.Item>
          <Form.Item
            name="roleName"
            label="角色名称"
            rules={[{ required: true, message: '请填写角色名称' }]}
          >
            <Input placeholder="如 质检专员" maxLength={64} />
          </Form.Item>
          <Form.Item name="remark" label="备注">
            <Input.TextArea rows={2} placeholder="这个角色负责什么" maxLength={255} showCount />
          </Form.Item>
        </Form>
      </Modal>
    </Row>
  )
}
