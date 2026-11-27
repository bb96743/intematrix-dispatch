import { useState } from 'react'
import { Form, Input, Modal, message } from 'antd'
import { authApi } from '../api'

interface Props {
  open: boolean
  onCancel: () => void
  /** 改密成功后当前 token 已失效，由调用方清会话并跳登录页 */
  onSuccess: () => void
}

interface FormValues {
  oldPassword: string
  newPassword: string
  confirmPassword: string
}

export default function ChangePasswordModal({ open, onCancel, onSuccess }: Props) {
  const [form] = Form.useForm<FormValues>()
  const [saving, setSaving] = useState(false)

  const submit = async () => {
    const values = await form.validateFields()
    setSaving(true)
    try {
      await authApi.changePassword(values.oldPassword, values.newPassword)
      message.success('密码已修改，请用新密码重新登录')
      form.resetFields()
      onSuccess()
    } catch (e) {
      // 原密码错误、弱口令等由后端返回具体文案
      message.error((e as Error).message || '修改失败')
    } finally {
      setSaving(false)
    }
  }

  return (
    <Modal
      title="修改密码"
      open={open}
      onCancel={() => {
        form.resetFields()
        onCancel()
      }}
      onOk={submit}
      okText="确认修改"
      cancelText="取消"
      confirmLoading={saving}
      destroyOnClose
      maskClosable={false}
      width={420}
    >
      <Form form={form} layout="vertical" requiredMark={false} style={{ marginTop: 12 }}>
        <Form.Item
          name="oldPassword"
          label="原密码"
          rules={[{ required: true, message: '请输入原密码' }]}
        >
          <Input.Password autoComplete="current-password" placeholder="当前登录密码" />
        </Form.Item>
        <Form.Item
          name="newPassword"
          label="新密码"
          rules={[
            { required: true, message: '请输入新密码' },
            { min: 8, max: 32, message: '长度需 8-32 位' },
            {
              pattern: /^(?=.*[A-Za-z])(?=.*\d).+$/,
              message: '需同时包含字母和数字',
            },
          ]}
        >
          <Input.Password autoComplete="new-password" placeholder="8-32 位，需含字母和数字" />
        </Form.Item>
        <Form.Item
          name="confirmPassword"
          label="确认新密码"
          dependencies={['newPassword']}
          rules={[
            { required: true, message: '请再输入一次新密码' },
            ({ getFieldValue }) => ({
              validator: (_, value) =>
                !value || getFieldValue('newPassword') === value
                  ? Promise.resolve()
                  : Promise.reject(new Error('两次输入的新密码不一致')),
            }),
          ]}
        >
          <Input.Password autoComplete="new-password" placeholder="再输入一次新密码" />
        </Form.Item>
      </Form>
      <div style={{ fontSize: 12, color: '#8a94a6' }}>修改成功后当前登录失效，需用新密码重新登录。</div>
    </Modal>
  )
}
