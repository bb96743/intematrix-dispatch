import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { App as AntApp, Button, Form, Input } from 'antd'
import { LockOutlined, UserOutlined } from '@ant-design/icons'
import { authApi } from '../api'
import { saveSession } from '../store/auth'

interface FormValues {
  username: string
  password: string
}

export default function Login() {
  const navigate = useNavigate()
  const { message } = AntApp.useApp()
  const [loading, setLoading] = useState(false)

  const onFinish = async (values: FormValues) => {
    setLoading(true)
    try {
      const result = await authApi.login(values.username.trim(), values.password)
      saveSession(result)
      message.success(`欢迎回来，${result.realName || result.username}`)
      navigate('/orders', { replace: true })
    } catch (e) {
      message.error((e as Error).message)
    } finally {
      setLoading(false)
    }
  }

  return (
    <div className="login-page">
      <aside className="login-aside">
        <div>
          <span className="login-aside__badge">上门维修派工系统 · 管理后台</span>
          <h1>
            派工有据，到场可查
            <br />
            每一单都能回溯
          </h1>
          <p>
            客服在后台建单派单，师傅在 App 接单出发、到场打卡、拍照留证、客户签名。
            定位偏差由服务端核算，异常自动转人工审核，全程时间轴留痕。
          </p>
          <div className="login-flow">
            <div className="login-flow__item">
              <span className="login-flow__dot">1</span>建单 → 智能推荐师傅 → 指派/改派留痕
            </div>
            <div className="login-flow__item">
              <span className="login-flow__dot">2</span>到场打卡 → 地理围栏校验 → 异常人工放行
            </div>
            <div className="login-flow__item">
              <span className="login-flow__dot">3</span>前后照片 + 客户签名 + 收费登记 → 完工
            </div>
          </div>
        </div>
        <div className="login-aside__foot">© 2026 上门维修派工系统 · 演示环境</div>
      </aside>

      <main className="login-main">
        <div className="login-form">
          <h2>登录管理后台</h2>
          <p className="login-form__sub">请使用客服 / 调度 / 财务账号登录</p>
          <Form<FormValues> layout="vertical" onFinish={onFinish} initialValues={{ username: 'admin', password: 'Admin@123' }}>
            <Form.Item name="username" label="账号" rules={[{ required: true, message: '请输入账号' }]}>
              <Input prefix={<UserOutlined />} placeholder="请输入账号" size="large" autoComplete="username" />
            </Form.Item>
            <Form.Item name="password" label="密码" rules={[{ required: true, message: '请输入密码' }]}>
              <Input.Password prefix={<LockOutlined />} placeholder="请输入密码" size="large" autoComplete="current-password" />
            </Form.Item>
            <Button type="primary" htmlType="submit" size="large" block loading={loading} style={{ marginTop: 6 }}>
              登录
            </Button>
          </Form>
          <div className="login-form__accounts">
            演示账号：<code>admin / Admin@123</code>（超级管理员）
            <br />
            客服 <code>kefu01 / Kefu@123</code> · 财务 <code>caiwu01 / Caiwu@123</code>
          </div>
        </div>
      </main>
    </div>
  )
}
