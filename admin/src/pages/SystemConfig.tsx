import { useCallback, useEffect, useMemo, useState } from 'react'
import { Alert, Button, Card, Input, Space, Table, Tag, Tooltip, Typography, message } from 'antd'
import type { ColumnsType } from 'antd/es/table'
import { ReloadOutlined, SaveOutlined } from '@ant-design/icons'
import dayjs from 'dayjs'
import { systemApi } from '../api'
import NoPermission from '../components/NoPermission'
import { hasPermission } from '../store/auth'
import type { ConfigItemVO } from '../types'

const { Text } = Typography

const GROUP_LABEL: Record<string, { text: string; color: string }> = {
  checkin: { text: '打卡', color: 'blue' },
  dispatch: { text: '派工', color: 'purple' },
  revisit: { text: '回访', color: 'cyan' },
  settlement: { text: '结算', color: 'gold' },
  photo: { text: '留证', color: 'green' },
}

const groupOf = (key: string) => key.split('.')[0]

export default function SystemConfig() {
  const canEdit = hasPermission('system:config')

  const [items, setItems] = useState<ConfigItemVO[]>([])
  const [edits, setEdits] = useState<Record<string, string>>({})
  const [loading, setLoading] = useState(false)
  const [saving, setSaving] = useState(false)
  const [keyword, setKeyword] = useState('')

  const load = useCallback(async () => {
    setLoading(true)
    try {
      const list = await systemApi.configs()
      setItems(list)
      setEdits(Object.fromEntries(list.map((c) => [c.configKey, c.configValue])))
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    void load()
  }, [load])

  const changed = useMemo(
    () => items.filter((c) => (edits[c.configKey] ?? '') !== c.configValue),
    [items, edits],
  )

  const rows = useMemo(() => {
    const kw = keyword.trim().toLowerCase()
    if (!kw) return items
    return items.filter(
      (c) =>
        c.configKey.toLowerCase().includes(kw) ||
        (c.remark ?? '').toLowerCase().includes(kw),
    )
  }, [items, keyword])

  const save = async () => {
    if (!changed.length) {
      message.info('没有修改需要保存')
      return
    }
    setSaving(true)
    try {
      await systemApi.saveConfigs(
        changed.map((c) => ({ configKey: c.configKey, configValue: edits[c.configKey] ?? '' })),
      )
      message.success(`已保存 ${changed.length} 项配置，新的阈值与权重对后续操作生效`)
      await load()
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setSaving(false)
    }
  }

  if (!canEdit) {
    return <NoPermission tip="系统配置需要「系统配置」权限，请联系超级管理员分配。" />
  }

  const columns: ColumnsType<ConfigItemVO> = [
    {
      title: '分组',
      dataIndex: 'configKey',
      width: 82,
      filters: Object.entries(GROUP_LABEL).map(([k, v]) => ({ text: v.text, value: k })),
      onFilter: (value, row) => groupOf(row.configKey) === value,
      render: (key: string) => {
        const g = GROUP_LABEL[groupOf(key)]
        return g ? (
          <Tag bordered={false} color={g.color}>
            {g.text}
          </Tag>
        ) : (
          <Tag bordered={false}>其他</Tag>
        )
      },
    },
    {
      title: '配置项',
      dataIndex: 'configKey',
      width: 230,
      render: (v: string) => (
        <Text style={{ fontFamily: 'ui-monospace, Consolas, monospace', fontSize: 12 }}>{v}</Text>
      ),
    },
    {
      title: '说明',
      dataIndex: 'remark',
      render: (v?: string) => <Text type="secondary">{v || '—'}</Text>,
    },
    {
      title: '配置值',
      dataIndex: 'configValue',
      width: 260,
      render: (_, row) => {
        const dirty = (edits[row.configKey] ?? '') !== row.configValue
        return (
          <Space size={6} style={{ width: '100%' }}>
            <Input
              size="small"
              value={edits[row.configKey] ?? ''}
              disabled={!canEdit}
              status={dirty ? 'warning' : undefined}
              style={{ width: 170, fontFamily: 'ui-monospace, Consolas, monospace' }}
              onChange={(e) => setEdits((prev) => ({ ...prev, [row.configKey]: e.target.value }))}
            />
            {dirty && (
              <Tooltip title="还原为保存前的值">
                <Button
                  type="link"
                  size="small"
                  onClick={() =>
                    setEdits((prev) => ({ ...prev, [row.configKey]: row.configValue }))
                  }
                >
                  还原
                </Button>
              </Tooltip>
            )}
          </Space>
        )
      },
    },
    {
      title: '最后更新',
      dataIndex: 'updatedAt',
      width: 150,
      render: (v?: string) => (
        <Text type="secondary">{v ? dayjs(v).format('YYYY-MM-DD HH:mm') : '—'}</Text>
      ),
    },
  ]

  return (
    <Card className="page-card" bordered>
      <div className="page-toolbar">
        <Input.Search
          allowClear
          placeholder="搜索配置项或说明"
          style={{ width: 260 }}
          onSearch={setKeyword}
          onChange={(e) => !e.target.value && setKeyword('')}
        />
        <Space>
          <Text type="secondary" style={{ fontSize: 12 }}>
            {changed.length ? `${changed.length} 项待保存` : '无改动'}
          </Text>
          <Button
            icon={<ReloadOutlined />}
            onClick={() => {
              void load()
              message.info('已恢复为服务器上的配置')
            }}
          >
            重新加载
          </Button>
          {canEdit && (
            <Button
              type="primary"
              icon={<SaveOutlined />}
              loading={saving}
              onClick={() => void save()}
            >
              保存修改
            </Button>
          )}
        </Space>
      </div>

      <Alert
        type="info"
        showIcon
        style={{ marginBottom: 12 }}
        message="阈值与权重都从这里调整，改完不用重启服务"
        description="数值型请直接填数字（如 500），开关型填 true / false，列表型用逗号分隔（如 BEFORE,AFTER）。配置在每次业务操作时读取，对已生成的工单与结算不追溯。"
      />

      <Table<ConfigItemVO>
        rowKey="configKey"
        size="middle"
        loading={loading}
        columns={columns}
        dataSource={rows}
        pagination={false}
        scroll={{ x: 960 }}
      />
    </Card>
  )
}
