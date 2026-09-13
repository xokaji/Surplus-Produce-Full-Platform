import {
  Layout,
  Menu,
  Typography,
  Avatar,
  Dropdown,
  Badge,
  Input,
  Space,
  Tooltip,
} from "antd";
import {
  DashboardOutlined,
  TeamOutlined,
  ShopOutlined,
  CarOutlined,
  PictureOutlined,
  LogoutOutlined,
  MessageOutlined,
  BellOutlined,
  UserOutlined,
  DownOutlined,
  EnvironmentOutlined,
  SearchOutlined,
  LineChartOutlined,
} from "@ant-design/icons";
import { useLocation, useNavigate, Outlet } from "react-router-dom";
import { useAuth } from "../auth/AuthContext";
import { useState } from "react";

const { Sider, Content } = Layout;

/* ── Route → Page title map ──────────────────────────── */
const PAGE_TITLES: Record<string, string> = {
  "/": "Dashboard",
  "/users": "Users",
  "/sellers": "Seller Stores",
  "/drivers": "Drivers",
  "/shop-banners": "Shop Banners",
  "/support-tickets": "Support Tickets",
  "/community-intelligence/demand": "Most Demanded Produce",
  "/community-intelligence/supply-gaps": "Supply Gaps",
  "/community-intelligence/areas": "Area Activity",
  "/community-intelligence/sellers": "Seller Activity",
  "/community-intelligence/delivery": "Delivery Activity",
};

function usePageTitle() {
  const location = useLocation();
  return PAGE_TITLES[location.pathname] ?? "Dashboard";
}

function useSelectedKey() {
  const location = useLocation();
  if (location.pathname === "/") return "dashboard";
  if (location.pathname.startsWith("/community-intelligence/")) {
    return location.pathname.split("/").pop() ?? "community-intelligence";
  }
  const firstPart = location.pathname.split("/").find((p) => p.length > 0);
  return firstPart ?? "dashboard";
}

/* ── Sidebar width constants ─────────────────────────── */
const SIDER_WIDTH = 220;
const SIDER_COLLAPSED = 72;

export function AdminLayout() {
  const navigate = useNavigate();
  const selectedKey = useSelectedKey();
  const pageTitle = usePageTitle();
  const { signOut, user } = useAuth();
  const [collapsed, setCollapsed] = useState(false);
  const [isLoggingOut, setIsLoggingOut] = useState(false);

  const handleSignOut = async () => {
    setIsLoggingOut(true);
    setTimeout(async () => {
      await signOut();
      navigate("/login");
    }, 1500);
  };

  /* ── Avatar dropdown items ───────────────────────── */
  const avatarMenuItems = [
    {
      key: "email",
      label: (
        <div style={{ padding: "4px 0" }}>
          <Typography.Text style={{ color: "#606C62", fontSize: 12 }}>
            Signed in as
          </Typography.Text>
          <br />
          <Typography.Text strong style={{ color: "#1C281F", fontSize: 13 }}>
            {user?.email ?? "Admin"}
          </Typography.Text>
        </div>
      ),
      disabled: true,
    },
    { type: "divider" as const },
    {
      key: "logout",
      icon: <LogoutOutlined style={{ color: "#C0392B" }} />,
      label: (
        <Typography.Text style={{ color: "#C0392B" }}>Sign Out</Typography.Text>
      ),
      onClick: handleSignOut,
    },
  ];

  /* ── Nav items (Reviews removed) ─────────────────── */
  const menuItems = [
    {
      key: "dashboard",
      icon: <DashboardOutlined />,
      label: "Dashboard",
      onClick: () => navigate("/"),
    },
    {
      key: "users",
      icon: <TeamOutlined />,
      label: "Users",
      onClick: () => navigate("/users"),
    },
    {
      key: "sellers",
      icon: <ShopOutlined />,
      label: "Seller Stores",
      onClick: () => navigate("/sellers"),
    },
    {
      key: "drivers",
      icon: <CarOutlined />,
      label: "Drivers",
      onClick: () => navigate("/drivers"),
    },
    {
      key: "shop-banners",
      icon: <PictureOutlined />,
      label: "Shop Banners",
      onClick: () => navigate("/shop-banners"),
    },
    {
      key: "support-tickets",
      icon: <MessageOutlined />,
      label: "Support Tickets",
      onClick: () => navigate("/support-tickets"),
    },
    {
      key: "community-intelligence",
      icon: <LineChartOutlined />,
      label: "Community",
      children: [
        {
          key: "demand",
          label: "Most Demanded ",
          onClick: () => navigate("/community-intelligence/demand"),
        },
        {
          key: "supply-gaps",
          label: "Supply Gaps",
          onClick: () => navigate("/community-intelligence/supply-gaps"),
        },
        {
          key: "areas",
          label: "Area Activity",
          onClick: () => navigate("/community-intelligence/areas"),
        },
        {
          key: "sellers",
          label: "Seller Activity",
          onClick: () => navigate("/community-intelligence/sellers"),
        },
        {
          key: "delivery",
          label: "Delivery Activity",
          onClick: () => navigate("/community-intelligence/delivery"),
        },
      ],
    },
  ];

  return (
    <Layout style={{ minHeight: "100%", background: "#F8F9FA" }}>
      {/* ══ Fixed Sidebar ════════════════════════════════════════ */}
      <Sider
        className="admin-sidebar"
        width={SIDER_WIDTH}
        collapsedWidth={SIDER_COLLAPSED}
        collapsible
        collapsed={collapsed}
        onCollapse={(value) => setCollapsed(value)}
        theme="dark"
        style={{
          position: "fixed",
          top: 0,
          left: 0,
          height: "100vh",
          zIndex: 100,
          overflow: "hidden",
          display: "flex",
          flexDirection: "column",
          background: "#1E4D2B",
          boxShadow: "2px 0 12px rgba(0,0,0,0.12)",
        }}
      >
        {/* Inner wrapper to enable flex column layout */}
        <div
          style={{ display: "flex", flexDirection: "column", height: "100%" }}
        >
          <div
            style={{
              padding: collapsed ? "20px 8px 12px" : "20px 16px 12px",
              display: "flex",
              alignItems: "center",
              justifyContent: collapsed ? "center" : "flex-start",
              gap: collapsed ? 0 : 10,
              borderBottom: "1px solid rgba(255,255,255,0.08)",
              flexShrink: 0,
            }}
          >
            <div
              style={{
                width: 34,
                height: 34,
                borderRadius: 9,
                background: "rgba(255,255,255,0.14)",
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
                flexShrink: 0,
                border: "1px solid rgba(255,255,255,0.18)",
              }}
            >
              <EnvironmentOutlined style={{ color: "#D27D2D", fontSize: 16 }} />
            </div>
            {!collapsed && (
              <Typography.Text
                style={{
                  color: "#ffffff",
                  fontFamily: "'Plus Jakarta Sans', sans-serif",
                  fontWeight: 700,
                  fontSize: 17,
                  letterSpacing: "0.01em",
                  whiteSpace: "nowrap",
                  overflow: "hidden",
                  textOverflow: "ellipsis",
                }}
              >
                Surplify
              </Typography.Text>
            )}
          </div>

          {/* Section label */}
          {!collapsed && (
            <div
              style={{
                padding: "16px 20px 6px",
                flexShrink: 0,
              }}
            >
              <Typography.Text
                style={{
                  color: "rgba(255,255,255,0.35)",
                  fontSize: 10,
                  fontWeight: 600,
                  letterSpacing: "0.1em",
                  textTransform: "uppercase",
                }}
              >
                Management
              </Typography.Text>
            </div>
          )}

          {/* Nav menu — takes all remaining space */}
          <div style={{ flex: 1, overflowY: "auto", overflowX: "hidden" }}>
            <Menu
              theme="dark"
              mode="inline"
              selectedKeys={[selectedKey]}
              items={menuItems}
              style={{
                background: "transparent",
                border: "none",
                padding: "0 8px",
              }}
            />
          </div>

          {/* Logout button — pinned at bottom */}
          <div
            style={{
              padding: collapsed ? "12px 8px" : "12px 16px",
              borderTop: "1px solid rgba(255,255,255,0.08)",
              flexShrink: 0,
            }}
          >
            <Tooltip title={collapsed ? "Sign Out" : ""} placement="right">
              <div
                onClick={handleSignOut}
                style={{
                  display: "flex",
                  alignItems: "center",
                  justifyContent: collapsed ? "center" : "flex-start",
                  gap: collapsed ? 0 : 10,
                  padding: "10px 12px",
                  borderRadius: 10,
                  cursor: "pointer",
                  color: "rgba(255,255,255,0.60)",
                  transition: "all 0.18s ease",
                  userSelect: "none",
                }}
                onMouseEnter={(e) => {
                  (e.currentTarget as HTMLDivElement).style.background =
                    "rgba(192, 57, 43, 0.2)";
                  (e.currentTarget as HTMLDivElement).style.color = "#ff7875";
                }}
                onMouseLeave={(e) => {
                  (e.currentTarget as HTMLDivElement).style.background =
                    "transparent";
                  (e.currentTarget as HTMLDivElement).style.color =
                    "rgba(255,255,255,0.60)";
                }}
              >
                <LogoutOutlined style={{ fontSize: 16 }} />
                {!collapsed && (
                  <Typography.Text
                    style={{
                      color: "inherit",
                      fontSize: 14,
                      fontWeight: 500,
                      whiteSpace: "nowrap",
                    }}
                  >
                    Sign Out
                  </Typography.Text>
                )}
              </div>
            </Tooltip>
          </div>
        </div>
      </Sider>

      {/* ══ Main area — offset by sidebar width ══════════════════ */}
      <Layout
        style={{
          marginLeft: collapsed ? SIDER_COLLAPSED : SIDER_WIDTH,
          minHeight: "100vh",
          background: "#F8F9FA",
          transition: "margin-left 0.2s ease",
        }}
      >
        {/* ── Top Bar ───────────────────────────────────────────── */}
        <div
          className="admin-topbar"
          style={{
            height: 64,
            background: "#ffffff",
            borderBottom: "1px solid #E2E8E4",
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            padding: "0 24px",
            position: "sticky",
            top: 0,
            zIndex: 99,
            boxShadow: "0 1px 0 #E2E8E4",
          }}
        >
          {/* Left: page title */}
          <Typography.Title
            level={4}
            style={{
              margin: 0,
              fontFamily: "'Plus Jakarta Sans', sans-serif",
              fontWeight: 700,
              fontSize: 18,
              color: "#1C281F",
            }}
          >
            {pageTitle}
          </Typography.Title>

          {/* Center: search bar */}
          <div style={{ flex: "0 0 320px", maxWidth: 320 }}>
            <Input
              className="topbar-search"
              placeholder="Search anything…"
              prefix={<SearchOutlined style={{ color: "#B5BEB7" }} />}
              style={{
                borderRadius: 8,
                background: "#F8F9FA",
                borderColor: "#E2E8E4",
                height: 38,
              }}
            />
          </div>

          {/* Right: Notifications + Avatar */}
          <Space size={12}>
            {/* Notification Bell */}
            <Tooltip title="Notifications">
              <Badge count={0} showZero={false}>
                <div
                  style={{
                    width: 38,
                    height: 38,
                    borderRadius: 9,
                    border: "1px solid #E2E8E4",
                    background: "#fff",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    cursor: "pointer",
                    transition: "background 0.15s ease, box-shadow 0.15s ease",
                  }}
                  onMouseEnter={(e) => {
                    (e.currentTarget as HTMLDivElement).style.background =
                      "#F8F9FA";
                    (e.currentTarget as HTMLDivElement).style.boxShadow =
                      "0 1px 4px rgba(28,40,31,0.08)";
                  }}
                  onMouseLeave={(e) => {
                    (e.currentTarget as HTMLDivElement).style.background =
                      "#fff";
                    (e.currentTarget as HTMLDivElement).style.boxShadow =
                      "none";
                  }}
                >
                  <BellOutlined style={{ fontSize: 16, color: "#606C62" }} />
                </div>
              </Badge>
            </Tooltip>

            {/* Admin avatar dropdown */}
            <Dropdown
              menu={{ items: avatarMenuItems }}
              trigger={["click"]}
              placement="bottomRight"
            >
              <div className="admin-avatar-btn">
                <Avatar
                  size={30}
                  style={{
                    background: "#1E4D2B",
                    color: "#fff",
                    fontSize: 13,
                    fontWeight: 600,
                  }}
                  icon={<UserOutlined />}
                >
                  {user?.email?.[0]?.toUpperCase()}
                </Avatar>
                <Typography.Text
                  style={{
                    color: "#1C281F",
                    fontSize: 13,
                    fontWeight: 500,
                    maxWidth: 140,
                    overflow: "hidden",
                    textOverflow: "ellipsis",
                    whiteSpace: "nowrap",
                  }}
                >
                  {user?.email ?? "Admin"}
                </Typography.Text>
                <DownOutlined style={{ color: "#B5BEB7", fontSize: 10 }} />
              </div>
            </Dropdown>
          </Space>
        </div>

        {/* ── Page content ──────────────────────────────────────── */}
        <Content
          style={{
            padding: "24px",
            minHeight: "calc(100vh - 64px)",
          }}
        >
          <Outlet />
        </Content>
      </Layout>

      {/* ── Logout blur overlay ─────────────────────────────────── */}
      {isLoggingOut && (
        <div
          style={{
            position: "fixed",
            inset: 0,
            background: "rgba(28, 40, 31, 0.4)",
            backdropFilter: "blur(16px)",
            WebkitBackdropFilter: "blur(16px)",
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            justifyContent: "center",
            zIndex: 9999,
            animation: "fadeIn 0.3s ease-out forwards",
          }}
        >
          <div style={{ textAlign: "center" }}>
            <EnvironmentOutlined
              style={{
                fontSize: 48,
                color: "#D27D2D",
                animation: "pulseGreen 2s infinite",
                marginBottom: 16,
              }}
            />
            <Typography.Title
              level={4}
              style={{
                color: "#ffffff",
                margin: 0,
                fontFamily: "'Plus Jakarta Sans', sans-serif",
                fontWeight: 700,
              }}
            >
              Securing your session...
            </Typography.Title>
            <Typography.Text
              style={{
                color: "rgba(255, 255, 255, 0.7)",
                fontSize: 14,
                marginTop: 8,
                display: "block",
              }}
            >
              Safely signing you out of Surplify
            </Typography.Text>
          </div>
        </div>
      )}
    </Layout>
  );
}
