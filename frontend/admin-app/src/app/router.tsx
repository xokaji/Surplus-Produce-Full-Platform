import { Navigate, Route, Routes } from "react-router-dom";
import { RequireAuth } from "../auth/RequireAuth";
import { AdminLayout } from "../layout/AdminLayout";
import { LoginPage } from "../pages/LoginPage";
import { DashboardPage } from "../pages/DashboardPage";
import { UsersPage } from "../pages/UsersPage";
import { SellersPage } from "../pages/SellersPage";
import { DriversPage } from "../pages/DriversPage";
import { ShopBannersPage } from "../pages/ShopBannersPage";
import { SupportTicketsPage } from "../pages/SupportTicketsPage";
import { CommunityIntelligencePage } from "../pages/CommunityIntelligencePage";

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
        <Route
          path="community-intelligence"
          element={<Navigate to="/community-intelligence/demand" replace />}
        />
        <Route
          path="community-intelligence/demand"
          element={<CommunityIntelligencePage key="demand" section="demand" />}
        />
        <Route
          path="community-intelligence/supply-gaps"
          element={<CommunityIntelligencePage key="supply-gaps" section="supply-gaps" />}
        />
        <Route
          path="community-intelligence/areas"
          element={<CommunityIntelligencePage key="areas" section="areas" />}
        />
        <Route
          path="community-intelligence/sellers"
          element={<CommunityIntelligencePage key="sellers" section="sellers" />}
        />
        <Route
          path="community-intelligence/delivery"
          element={<CommunityIntelligencePage key="delivery" section="delivery" />}
        />
        <Route path="users" element={<UsersPage />} />
        <Route path="sellers" element={<SellersPage />} />
        <Route path="drivers" element={<DriversPage />} />
        <Route path="shop-banners" element={<ShopBannersPage />} />
        <Route path="support-tickets" element={<SupportTicketsPage />} />
      </Route>

      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  );
}
