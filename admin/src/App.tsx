import { lazy, Suspense, type ReactNode } from 'react'
import { Spin } from 'antd'
import { HashRouter, Navigate, Route, Routes } from 'react-router-dom'
import AdminLayout from './layout/AdminLayout'
import Login from './pages/Login'
import OrderList from './pages/OrderList'
import CheckinAudit from './pages/CheckinAudit'
import DispatchBoard from './pages/DispatchBoard'
import PartManage from './pages/PartManage'
import SettlementManage from './pages/SettlementManage'
import CommissionRule from './pages/CommissionRule'
import RevisitManage from './pages/RevisitManage'
import ComplaintManage from './pages/ComplaintManage'
import TechnicianManage from './pages/TechnicianManage'
import SystemUsers from './pages/SystemUsers'
import SystemRoles from './pages/SystemRoles'
import SystemConfig from './pages/SystemConfig'
import { isLoggedIn } from './store/auth'

/** 看板依赖 echarts，单独分包，避免拖慢其他页面首屏 */
const StatsBoard = lazy(() => import('./pages/StatsBoard'))

function RequireAuth({ children }: { children: ReactNode }) {
  if (!isLoggedIn()) {
    return <Navigate to="/login" replace />
  }
  return <>{children}</>
}

export default function App() {
  return (
    <HashRouter>
      <Routes>
        <Route path="/login" element={<Login />} />
        <Route
          path="/"
          element={
            <RequireAuth>
              <AdminLayout />
            </RequireAuth>
          }
        >
          <Route index element={<Navigate to="/orders" replace />} />
          <Route path="orders" element={<OrderList />} />
          <Route path="dispatch" element={<DispatchBoard />} />
          <Route path="checkins" element={<CheckinAudit />} />
          <Route path="parts" element={<PartManage />} />
          <Route path="settlements" element={<SettlementManage />} />
          <Route path="settlement-rules" element={<CommissionRule />} />
          <Route path="revisits" element={<RevisitManage />} />
          <Route path="complaints" element={<ComplaintManage />} />
          <Route path="technicians" element={<TechnicianManage />} />
          <Route path="system/users" element={<SystemUsers />} />
          <Route path="system/roles" element={<SystemRoles />} />
          <Route path="system/configs" element={<SystemConfig />} />
          <Route
            path="stats"
            element={
              <Suspense
                fallback={
                  <div style={{ padding: 64, textAlign: 'center' }}>
                    <Spin />
                  </div>
                }
              >
                <StatsBoard />
              </Suspense>
            }
          />
        </Route>
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </HashRouter>
  )
}
