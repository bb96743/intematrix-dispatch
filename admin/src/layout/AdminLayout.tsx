import { useMemo } from 'react'
import { Outlet, useLocation, useNavigate } from 'react-router-dom'
import { Avatar, Dropdown, Layout, Menu, Tag, message } from 'antd'
import {
  AccountBookOutlined,
  BarChartOutlined,
  CheckCircleOutlined,
  DeploymentUnitOutlined,
  FileTextOutlined,
  LogoutOutlined,
  PhoneOutlined,
  SettingOutlined,
  TeamOutlined,
  ToolOutlined,
  UserOutlined,
  WarningOutlined,
} from '@ant-design/icons'
import { authApi } from '../api'
import { clearSession, getProfile, hasPermission } from '../store/auth'

const { Sider, Header, Content } = Layout

interface NavItem {
  key: string
  icon: React.ReactNode
  label: string
  /** 需要的权限码，不填表示登录即可见 */
  perm?: string
  /** 尚未开发的模块，先占位不跳转 */
  todo?: boolean
}

const NAV: NavItem[] = [
  { key: '/orders', icon: <FileTextOutlined />, label: '工单池', perm: 'order:view' },
  { key: '/dispatch', icon: <DeploymentUnitOutlined />, label: '派工台', perm: 'order:assign', todo: true },
  { key: '/checkins', icon: <CheckCircleOutlined />, label: '打卡与留证', perm: 'order:view' },
  { key: '/technicians', icon: <TeamOutlined />, label: '师傅管理', perm: 'tech:view', todo: true },
  { key: '/parts', icon: <ToolOutlined />, label: '配件管理', perm: 'part:view', todo: true },
  { key: '/settlements', icon: <AccountBookOutlined />, label: '结算管理', perm: 'settle:view', todo: true },
  { key: '/revisits', icon: <PhoneOutlined />, label: '回访管理', todo: true },
  { key: '/complaints', icon: <WarningOutlined />, label: '投诉管理', todo: true },
  { key: '/stats', icon: <BarChartOutlined />, label: '统计看板', todo: true },
  { key: '/system', icon: <SettingOutlined />, label: '系统管理', todo: true },
]

export default function AdminLayout() {
  const navigate = useNavigate()
  const location = useLocation()
  const profile = getProfile()

  const items = useMemo(
    () =>
      NAV.filter((item) => !item.perm || hasPermission(item.perm)).map((item) => ({
        key: item.key,
        icon: item.icon,
        label: (
          <span>
            {item.label}
            {item.todo && (
              <Tag bordered={false} color="default" style={{ marginLeft: 8, fontSize: 10, lineHeight: '16px' }}>
                待开发
              </Tag>
            )}
          </span>
        ),
        disabled: item.todo,
      })),
    [],
  )

  const currentTitle = NAV.find((n) => location.pathname.startsWith(n.key))?.label ?? '工作台'

  const onLogout = async () => {
    try {
      await authApi.logout()
    } catch {
      // 后端不可达也要允许本地退出
    }
    clearSession()
    message.success('已退出登录')
    navigate('/login', { replace: true })
  }

  return (
    <Layout style={{ minHeight: '100vh' }}>
      <Sider width={208} className="app-sider">
        <div className="app-brand">
          <div className="app-brand__mark">维</div>
          <div className="app-brand__text">
            <span className="app-brand__title">上门维修派工</span>
            <span className="app-brand__sub">Dispatch Console</span>
          </div>
        </div>
        <Menu
          theme="dark"
          mode="inline"
          selectedKeys={[location.pathname]}
          items={items}
          onClick={({ key }) => navigate(key)}
          style={{ background: 'transparent', borderInlineEnd: 'none', paddingTop: 4 }}
        />
      </Sider>
      <Layout>
        <Header className="app-header" style={{ height: 56, lineHeight: '56px', padding: '0 24px' }}>
          <span className="app-header__title">{currentTitle}</span>
          <div className="app-header__user">
            <Tag bordered={false} color="blue">
              {profile?.roles?.[0] ?? '后台用户'}
            </Tag>
            <Avatar size={26} style={{ background: '#1f6feb' }} icon={<UserOutlined />} />
            <span>{profile?.realName ?? profile?.username ?? '未登录'}</span>
            <Dropdown
              menu={{
                items: [{ key: 'logout', icon: <LogoutOutlined />, label: '退出登录' }],
                onClick: ({ key }) => key === 'logout' && onLogout(),
              }}
            >
              <a style={{ fontSize: 12 }}>账号</a>
            </Dropdown>
          </div>
        </Header>
        <Content className="app-content">
          <Outlet />
        </Content>
      </Layout>
    </Layout>
  )
}
