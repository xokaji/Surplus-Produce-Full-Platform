import { Layout, Menu, Typography } from 'antd'
import {
  DashboardOutlined,
  TeamOutlined,
  ShopOutlined,
  InboxOutlined,
  StarOutlined,
  LogoutOutlined,
} from '@ant-design/icons'
import { Outlet, useLocation, useNavigate } from 'react-router-dom'
import { useAuth } from '../auth/AuthContext'

const { Header, Sider, Content } = Layout

function useSelectedKey() {
  const location = useLocation()
  if (location.pathname === '/') return 'dashboard'
  const parts = location.pathname.split('/').filter(Boolean)
  return parts[0] ?? 'dashboard'
}

export function AdminLayout() {
  const navigate = useNavigate()
  const selectedKey = useSelectedKey()
  const { signOut, user } = useAuth()

  return (
    <Layout style={{ minHeight: '100%' }}>
      <Sider collapsible>
        <div style={{ padding: 16 }}>
          <Typography.Title level={5} style={{ color: 'white', margin: 0 }}>
            Surplus Admin
          </Typography.Title>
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
              key: 'produce',
              icon: <InboxOutlined />,
              label: 'Produce',
              onClick: () => navigate('/produce'),
            },
            {
              key: 'sellers',
              icon: <ShopOutlined />,
              label: 'Seller Stores',
              onClick: () => navigate('/sellers'),
            },
            {
              key: 'reviews',
              icon: <StarOutlined />,
              label: 'Reviews',
              onClick: () => navigate('/reviews'),
            },
          ]}
        />
      </Sider>

      <Layout>
        <Header
          style={{
            background: 'white',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            padding: '0 16px',
          }}
        >
          <Typography.Text>
            Signed in as {user?.email ?? 'unknown'}
          </Typography.Text>
          <Typography.Link
            onClick={async () => {
              await signOut()
              navigate('/login')
            }}
          >
            <LogoutOutlined /> Logout
          </Typography.Link>
        </Header>
        <Content style={{ padding: 16 }}>
          <Outlet />
        </Content>
      </Layout>
    </Layout>
  )
}
