import { Navigate, Route, Routes } from 'react-router-dom'
import { RequireAuth } from '../auth/RequireAuth'
import { AdminLayout } from '../layout/AdminLayout'
import { LoginPage } from '../pages/LoginPage'
import { DashboardPage } from '../pages/DashboardPage'
import { UsersPage } from '../pages/UsersPage'
import { SellersPage } from '../pages/SellersPage'
import { ReviewsPage } from '../pages/ReviewsPage'
import { DriversPage } from '../pages/DriversPage'
import { ShopBannersPage } from '../pages/ShopBannersPage'
import { SupportTicketsPage } from '../pages/SupportTicketsPage'

export function AppRouter() {
  return (
    <Routes>
      <Route path="/login" element={<LoginPage />} />

      <Route
        path="/"
        element={
          <RequireAuth>
            <AdminLayout />
          </RequireAuth>
        }
      >
        <Route index element={<DashboardPage />} />
        <Route path="users" element={<UsersPage />} />
        <Route path="sellers" element={<SellersPage />} />
        <Route path="drivers" element={<DriversPage />} />
        <Route path="reviews" element={<ReviewsPage />} />
        <Route path="shop-banners" element={<ShopBannersPage />} />
        <Route path="support-tickets" element={<SupportTicketsPage />} />
      </Route>

      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  )
}
