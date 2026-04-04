import { Layout, Menu, Space, Switch, Typography, theme } from 'antd'
import {
  DashboardOutlined,
  TeamOutlined,
  ShopOutlined,
  CarOutlined,
  StarOutlined,
  PictureOutlined,
  LogoutOutlined,
  BulbOutlined,
  MoonOutlined,
  MessageOutlined,
} from '@ant-design/icons'
import { useState } from 'react'
import { Outlet, useLocation, useNavigate } from 'react-router-dom'
import { useAuth } from '../auth/AuthContext'
import { useThemeMode } from '../app/theme'

const { Header, Sider, Content } = Layout

function useSelectedKey() {
  const location = useLocation()
  if (location.pathname === '/') return 'dashboard'
  const firstPart = location.pathname
    .split('/')
    .find((part) => part.length > 0)
  return firstPart ?? 'dashboard'
}

export function AdminLayout() {
  const [collapsed, setCollapsed] = useState(false)
  const navigate = useNavigate()
  const selectedKey = useSelectedKey()
  const { signOut, user } = useAuth()
  const { mode, toggleMode } = useThemeMode()
  const {
    token: { colorBgLayout, colorBgContainer, colorText, colorTextLightSolid },
  } = theme.useToken()

  return (
    <Layout style={{ minHeight: '100%', background: colorBgLayout }}>
      <Sider
        collapsible
        theme="dark"
        onCollapse={(value) => setCollapsed(value)}
      >
        <div style={{ padding: 16 }}>
          {collapsed ? (
            <div
              style={{
                display: 'grid',
                placeItems: 'center',
                color: colorTextLightSolid,
                fontSize: 20,
              }}
              aria-label="Surplifly"
            >
              <ShopOutlined />
            </div>
          ) : (
            <Typography.Text
              strong
              style={{
                color: colorTextLightSolid,
                margin: 0,
                display: 'block',
                whiteSpace: 'nowrap',
                overflow: 'hidden',
                textOverflow: 'ellipsis',
                fontSize: 15,
                letterSpacing: 0.2,
              }}
            >
              Surplifly
            </Typography.Text>
          )}
        </div>
        <Menu
          theme="dark"
          mode="inline"
          selectedKeys={[selectedKey]}
          items={[
            {
              key: 'dashboard',
              icon: <DashboardOutlined />,
              label: 'Dashboard',
              onClick: () => navigate('/'),
            },
            {
              key: 'users',
              icon: <TeamOutlined />,
              label: 'Users',
              onClick: () => navigate('/users'),
            },
            {
              key: 'sellers',
              icon: <ShopOutlined />,
              label: 'Seller Stores',
              onClick: () => navigate('/sellers'),
            },
            {
              key: 'drivers',
              icon: <CarOutlined />,
              label: 'Drivers',
              onClick: () => navigate('/drivers'),
            },
            {
              key: 'reviews',
              icon: <StarOutlined />,
              label: 'Reviews',
              onClick: () => navigate('/reviews'),
            },
            {
              key: 'shop-banners',
              icon: <PictureOutlined />,
              label: 'Shop Banners',
              onClick: () => navigate('/shop-banners'),
            },
            {
              key: 'support-tickets',
              icon: <MessageOutlined />,
              label: 'Support Tickets',
              onClick: () => navigate('/support-tickets'),
            },
          ]}
        />
      </Sider>

      <Layout>
        <Header
          style={{
            background: colorBgContainer,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            padding: '0 16px',
          }}
        >
          <Typography.Text style={{ color: colorText }}>
            Signed in as {user?.email ?? 'unknown'}
          </Typography.Text>

          <Space size={16}>
            <Switch
              checked={mode === 'dark'}
              onChange={() => toggleMode()}
              checkedChildren={<MoonOutlined />}
              unCheckedChildren={<BulbOutlined />}
              aria-label="Toggle dark mode"
            />

            <Typography.Link
              onClick={async () => {
                await signOut()
                navigate('/login')
              }}
            >
              <LogoutOutlined /> Logout
            </Typography.Link>
          </Space>
        </Header>
        <Content style={{ padding: 16 }}>
          <Outlet />
        </Content>
      </Layout>
    </Layout>
  )
}
