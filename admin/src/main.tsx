import React from 'react'
import ReactDOM from 'react-dom/client'
import { App as AntApp, ConfigProvider } from 'antd'
import zhCNLocale from 'antd/locale/zh_CN'
import dayjs from 'dayjs'
import 'dayjs/locale/zh-cn'
import App from './App'
import './index.css'

dayjs.locale('zh-cn')

// antd 的 locale 包是 CJS，Vite 互操作后可能多包一层 default，这里做一次兼容解包
const zhCN = ((zhCNLocale as unknown as { default?: typeof zhCNLocale }).default ?? zhCNLocale) as typeof zhCNLocale

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <ConfigProvider
      locale={zhCN}
      theme={{
        token: {
          colorPrimary: '#1f6feb',
          borderRadius: 6,
          fontFamily:
            '"Inter", "HarmonyOS Sans SC", "PingFang SC", "Microsoft YaHei", system-ui, sans-serif',
        },
        components: {
          Layout: { siderBg: '#111826', headerBg: '#ffffff' },
          Menu: {
            darkItemBg: '#111826',
            darkSubMenuItemBg: '#0d131e',
            darkItemSelectedBg: '#1f6feb',
          },
          Table: { headerBg: '#f7f9fc', headerColor: '#43506b' },
        },
      }}
    >
      <AntApp>
        <App />
      </AntApp>
    </ConfigProvider>
  </React.StrictMode>,
)
