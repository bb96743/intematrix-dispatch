import { Result } from 'antd'

/** 直接输入地址访问无权限模块时的兜底，避免页面里报一堆接口错误 */
export default function NoPermission({ tip }: { tip?: string }) {
  return (
    <Result
      status="403"
      title="没有访问权限"
      subTitle={tip ?? '当前账号没有该模块的权限，请联系管理员在「系统管理 · 角色权限」中分配。'}
    />
  )
}
