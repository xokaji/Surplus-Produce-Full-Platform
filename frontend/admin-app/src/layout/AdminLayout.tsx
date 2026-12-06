import {
  AlertOutlined,
  AppstoreOutlined,
  BankOutlined,
  BellOutlined,
  BulbFilled,
  BulbOutlined,
  CarOutlined,
  CheckCircleOutlined,
  DashboardOutlined,
  DollarCircleOutlined,
  DownOutlined,
  ExclamationCircleOutlined,
  LineChartOutlined,
  LogoutOutlined,
  MenuOutlined,
  MessageOutlined,
  PictureOutlined,
  RightOutlined,
  SearchOutlined,
  ShopOutlined,
  ShoppingCartOutlined,
  StarOutlined,
  TeamOutlined,
  UserOutlined,
} from '@ant-design/icons'
import { useQuery } from '@tanstack/react-query'
import {
  Avatar,
  Badge,
  Button,
  Drawer,
  Dropdown,
  Grid,
  Input,
  Layout,
  List,
  Menu,
  Modal,
  Popover,
  Space,
  Tag,
  Tooltip,
  Typography,
} from 'antd'
import type { MenuProps } from 'antd'
import { useEffect, useMemo, useState } from 'react'
import { Outlet, useLocation, useNavigate } from 'react-router-dom'
import { getDashboardSummary } from '../api/admin'
import { useThemeMode } from '../app/theme'
import surplifyLogo from '../assets/logo.png'
import { useAuth } from '../auth/AuthContext'
import { ErrorBoundary } from '../components/ErrorBoundary'

const { Sider, Content } = Layout
const { useBreakpoint } = Grid

const PAGE_TITLES: Record<string, string> = {
  '/': 'Executive Dashboard',
  '/orders': 'Orders & Disputes Console',
  '/produce': 'Produce Catalog & Rescue Inventory',
  '/reviews': 'Ratings & Reviews Moderation',
  '/sellers': 'Seller Stores & KYC',
  '/drivers': 'Driver Fleet & KYC',
  '/users': 'Users & Access Control',
  '/delivery-tariff': 'Delivery Fee & Logistics Tariff Policy',
  '/finance': 'Finance, Payouts & Online Refunds',
  '/shop-banners': 'Shop Banners & Promotions',
  '/support-tickets': 'Support Desk & Triage',
  '/community-intelligence/demand': 'Community Intelligence - Most Demanded Produce',
  '/community-intelligence/supply-gaps': 'Community Intelligence - Supply Gaps',
  '/community-intelligence/areas': 'Community Intelligence - Area Activity',
  '/community-intelligence/sellers': 'Community Intelligence - Seller Activity',
  '/community-intelligence/delivery': 'Community Intelligence - Delivery Activity',
}

type QuickJumpItem = {
  key: string
  title: string
  subtitle: string
  category: string
  path: string
  keywords: string
}

const QUICK_JUMP_ITEMS: QuickJumpItem[] = [
  {
    key: 'dashboard',
    title: 'Executive Dashboard',
    subtitle: 'GMV, sustainability impact (kg rescued / CO₂e), trends & inventory health',
    category: 'Overview',
    path: '/',
    keywords: 'home overview metrics kpi revenue gmv co2 rescued chart',
  },
  {
    key: 'orders-all',
    title: 'Orders & Disputes Console',
    subtitle: 'Inspect marketplace orders, COD status, delivery tracking & disputes',
    category: 'Operations',
    path: '/orders',
    keywords: 'orders delivery pickup cod checkout transactions',
  },
  {
    key: 'orders-disputed',
    title: 'Disputed Orders (Requires Admin Review)',
    subtitle: 'Resolve post-pickup cancellations, re-broadcast driver or refund stock',
    category: 'Operations',
    path: '/orders?tab=disputed',
    keywords: 'dispute review problem issue cancel restock driver',
  },
  {
    key: 'orders-no-driver',
    title: 'Driver-Unavailable Orders',
    subtitle: 'Delivery orders where no nearby driver accepted within broadcast window',
    category: 'Operations',
    path: '/orders?tab=driver-unavailable',
    keywords: 'driver unavailable searching broadcast dispatch',
  },
  {
    key: 'produce-catalog',
    title: 'Produce Catalog & Near-Expiry Deals',
    subtitle: 'View all published, near-expiry (-20%/-50%), draft, out-of-stock & expired items',
    category: 'Operations',
    path: '/produce',
    keywords: 'produce products listings inventory expiry discount organic vegetables fruits',
  },
  {
    key: 'reviews',
    title: 'Ratings & Reviews Moderation',
    subtitle: 'Audit buyer product reviews and remove abusive or invalid ratings',
    category: 'Operations',
    path: '/reviews',
    keywords: 'reviews ratings stars comments moderation feedback',
  },
  {
    key: 'sellers-all',
    title: 'Seller Stores & KYC Approvals',
    subtitle: 'Review store applications, business registration & food safety agreements',
    category: 'Governance & KYC',
    path: '/sellers',
    keywords: 'sellers stores farmers shops kyc approve reject',
  },
  {
    key: 'sellers-pending',
    title: 'Pending Seller Store Applications',
    subtitle: 'Stores awaiting administrator KYC verification',
    category: 'Governance & KYC',
    path: '/sellers?status=Pending',
    keywords: 'pending sellers stores approval queue',
  },
  {
    key: 'drivers-all',
    title: 'Driver Fleet & NIC KYC Inspection',
    subtitle: 'Verify driver NIC front/back scans, vehicle photos, license & status',
    category: 'Governance & KYC',
    path: '/drivers',
    keywords: 'drivers fleet delivery kyc nic license vehicle approve suspend',
  },
  {
    key: 'drivers-pending',
    title: 'Pending Driver KYC Applications',
    subtitle: 'Drivers awaiting NIC & license verification',
    category: 'Governance & KYC',
    path: '/drivers?status=Pending',
    keywords: 'pending drivers kyc nic approval',
  },
  {
    key: 'users',
    title: 'Users & Access Governance',
    subtitle: 'Manage buyer, seller & driver accounts, profile status and suspensions',
    category: 'Governance & KYC',
    path: '/users',
    keywords: 'users accounts suspend activate buyers',
  },
  {
    key: 'delivery-tariff',
    title: 'Delivery Fee & Logistics Tariff Policy',
    subtitle: 'Configure base fee, per-km distance rate, floor/cap & 5 km geofence simulator',
    category: 'Governance & KYC',
    path: '/delivery-tariff',
    keywords: 'delivery fee tariff policy logistics per km rate base fee floor cap driver payout',
  },
  {
    key: 'finance',
    title: 'Finance, Payouts & Online Refunds',
    subtitle: 'Approve Seller & Driver PayHere wallet payouts, online refunds & ledger audit',
    category: 'Governance & KYC',
    path: '/finance',
    keywords: 'finance wallet payout bank transfer payhere refund ledger cod settlement',
  },
  {
    key: 'shop-banners',
    title: 'Shop Banners & Campaigns',
    subtitle: 'Manage promotional banners displayed on the mobile marketplace home tab',
    category: 'Engagement & Support',
    path: '/shop-banners',
    keywords: 'banners promotions marketing carousel images',
  },
  {
    key: 'support-tickets',
    title: 'Support Desk & Ticket Triage',
    subtitle: 'Respond to buyer, seller and driver support tickets & order issues',
    category: 'Engagement & Support',
    path: '/support-tickets',
    keywords: 'support tickets helpdesk issues bugs urgent reply',
  },
  {
    key: 'ci-demand',
    title: 'Community Intelligence - Most Demanded Produce',
    subtitle: 'Demand volume, buyer reach and category demand trends',
    category: 'Overview',
    path: '/community-intelligence/demand',
    keywords: 'analytics demand intelligence forecast popular produce',
  },
  {
    key: 'ci-gaps',
    title: 'Community Intelligence - Supply Gaps & Shortages',
    subtitle: 'Identify high-demand items with low local supply & production recommendations',
    category: 'Overview',
    path: '/community-intelligence/supply-gaps',
    keywords: 'supply gaps shortage recommendations surplus',
  },
  {
    key: 'ci-areas',
    title: 'Community Intelligence - Area Activity',
    subtitle: 'Regional order volume, buyer density and community support priorities',
    category: 'Overview',
    path: '/community-intelligence/areas',
    keywords: 'areas cities districts regional activity',
  },
]

function usePageTitle() {
  const location = useLocation()
  return PAGE_TITLES[location.pathname] ?? 'Executive Dashboard'
}

function useSelectedKey() {
  const location = useLocation()
  if (location.pathname === '/') return 'dashboard'
  if (location.pathname.startsWith('/community-intelligence/')) {
    return `ci-${location.pathname.split('/').pop() ?? 'demand'}`
  }
  const firstPart = location.pathname.split('/').find((p) => p.length > 0)
  return firstPart ?? 'dashboard'
}

const SIDER_WIDTH = 248
const SIDER_COLLAPSED = 76

function NavCountBadge({
  count,
  color = '#f59e0b',
}: {
  count?: number
  color?: string
}) {
  if (!count || count <= 0) return null
  return (
    <Badge
      count={count}
      size="small"
      style={{
        backgroundColor: color,
        color: '#fff',
        fontWeight: 700,
        boxShadow: 'none',
      }}
    />
  )
}

export function AdminLayout() {
  const navigate = useNavigate()
  const location = useLocation()
  const screens = useBreakpoint()
  const isDesktop = screens.lg !== false
  const selectedKey = useSelectedKey()
  const pageTitle = usePageTitle()
  const { signOut, user, idToken } = useAuth()
  const { mode, toggleMode } = useThemeMode()

  const [collapsed, setCollapsed] = useState(false)
  const [mobileDrawerOpen, setMobileDrawerOpen] = useState(false)
  const [commandModalOpen, setCommandModalOpen] = useState(false)
  const [commandQuery, setCommandQuery] = useState('')
  const [triagePopoverOpen, setTriagePopoverOpen] = useState(false)
  const [isLoggingOut, setIsLoggingOut] = useState(false)

  // Close mobile drawer on route change
  useEffect(() => {
    setMobileDrawerOpen(false)
  }, [location.pathname, location.search])

  // Global Ctrl+K / Cmd+K shortcut for Quick-Jump Command Search
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault()
        setCommandModalOpen((prev) => !prev)
      }
    }
    globalThis.addEventListener('keydown', onKeyDown)
    return () => globalThis.removeEventListener('keydown', onKeyDown)
  }, [])

  // Live summary query for sidebar badges & Operations Triage Popover
  const summaryQuery = useQuery({
    queryKey: ['dashboard-summary', 30],
    queryFn: () => getDashboardSummary(idToken!, 30),
    enabled: Boolean(idToken),
    refetchInterval: 60_000,
  })

  const summary = summaryQuery.data

  const orderAttentionCount =
    (summary?.disputedOrders ?? 0) + (summary?.driverUnavailableOrders ?? 0)
  const pendingSellersCount = summary?.pendingStores ?? 0
  const pendingDriversCount = summary?.pendingDrivers ?? 0
  const openTicketsCount = summary?.openSupportTickets ?? 0
  const urgentTicketsCount = summary?.urgentSupportTickets ?? 0

  const totalTriageBadgeCount =
    (summary?.disputedOrders ?? 0) +
    (summary?.driverUnavailableOrders ?? 0) +
    pendingSellersCount +
    pendingDriversCount +
    urgentTicketsCount

  const handleSignOut = async () => {
    setIsLoggingOut(true)
    try {
      await signOut()
      navigate('/login', { replace: true })
    } finally {
      setIsLoggingOut(false)
    }
  }

  const avatarMenuItems: MenuProps['items'] = [
    {
      key: 'email',
      label: (
        <div style={{ padding: '4px 0' }}>
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>
            Signed in as Administrator
          </Typography.Text>
          <br />
          <Typography.Text strong style={{ fontSize: 13 }}>
            {user?.email ?? 'Admin'}
          </Typography.Text>
        </div>
      ),
      disabled: true,
    },
    { type: 'divider' },
    {
      key: 'theme',
      icon: mode === 'dark' ? <BulbFilled style={{ color: '#fbbf24' }} /> : <BulbOutlined />,
      label: mode === 'dark' ? 'Switch to Light Mode' : 'Switch to Dark Mode',
      onClick: toggleMode,
    },
    { type: 'divider' },
    {
      key: 'logout',
      icon: <LogoutOutlined style={{ color: '#dc2626' }} />,
      label: <Typography.Text style={{ color: '#dc2626' }}>Sign Out</Typography.Text>,
      onClick: handleSignOut,
    },
  ]

  const renderMenuLabel = (text: string, badge?: React.ReactNode) => (
    <div
      style={{
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'space-between',
        width: '100%',
        paddingRight: 4,
      }}
    >
      <span style={{ overflow: 'hidden', textOverflow: 'ellipsis' }}>{text}</span>
      {!collapsed && badge}
    </div>
  )

  const menuItems: MenuProps['items'] = [
    {
      type: 'group',
      label: collapsed && isDesktop ? null : 'Overview',
      children: [
        {
          key: 'dashboard',
          icon: <DashboardOutlined />,
          label: 'Executive Dashboard',
          onClick: () => navigate('/'),
        },
        {
          key: 'community-intelligence',
          icon: <LineChartOutlined />,
          label: 'Community & AI',
          children: [
            {
              key: 'ci-demand',
              label: 'Most Demanded',
              onClick: () => navigate('/community-intelligence/demand'),
            },
            {
              key: 'ci-supply-gaps',
              label: 'Supply Gaps',
              onClick: () => navigate('/community-intelligence/supply-gaps'),
            },
            {
              key: 'ci-areas',
              label: 'Area Activity',
              onClick: () => navigate('/community-intelligence/areas'),
            },
            {
              key: 'ci-sellers',
              label: 'Seller Activity',
              onClick: () => navigate('/community-intelligence/sellers'),
            },
            {
              key: 'ci-delivery',
              label: 'Delivery Activity',
              onClick: () => navigate('/community-intelligence/delivery'),
            },
          ],
        },
      ],
    },
    {
      type: 'group',
      label: collapsed && isDesktop ? null : 'Marketplace Operations',
      children: [
        {
          key: 'orders',
          icon: <ShoppingCartOutlined />,
          label: renderMenuLabel(
            'Orders & Disputes',
            <NavCountBadge
              count={orderAttentionCount}
              color={(summary?.disputedOrders ?? 0) > 0 ? '#dc2626' : '#f59e0b'}
            />,
          ),
          onClick: () => navigate('/orders'),
        },
        {
          key: 'produce',
          icon: <AppstoreOutlined />,
          label: 'Produce Catalog',
          onClick: () => navigate('/produce'),
        },
        {
          key: 'reviews',
          icon: <StarOutlined />,
          label: 'Ratings & Reviews',
          onClick: () => navigate('/reviews'),
        },
      ],
    },
    {
      type: 'group',
      label: collapsed && isDesktop ? null : 'Governance & KYC',
      children: [
        {
          key: 'sellers',
          icon: <ShopOutlined />,
          label: renderMenuLabel(
            'Seller Stores',
            <NavCountBadge count={pendingSellersCount} color="#f59e0b" />,
          ),
          onClick: () => navigate('/sellers'),
        },
        {
          key: 'drivers',
          icon: <CarOutlined />,
          label: renderMenuLabel(
            'Driver Fleet',
            <NavCountBadge count={pendingDriversCount} color="#f59e0b" />,
          ),
          onClick: () => navigate('/drivers'),
        },
        {
          key: 'users',
          icon: <TeamOutlined />,
          label: 'Users & Access',
          onClick: () => navigate('/users'),
        },
        {
          key: 'delivery-tariff',
          icon: <DollarCircleOutlined />,
          label: 'Delivery Tariff Policy',
          onClick: () => navigate('/delivery-tariff'),
        },
        {
          key: 'finance',
          icon: <BankOutlined />,
          label: 'Finance & Payouts',
          onClick: () => navigate('/finance'),
        },
      ],
    },
    {
      type: 'group',
      label: collapsed && isDesktop ? null : 'Engagement & Support',
      children: [
        {
          key: 'shop-banners',
          icon: <PictureOutlined />,
          label: 'Shop Banners',
          onClick: () => navigate('/shop-banners'),
        },
        {
          key: 'support-tickets',
          icon: <MessageOutlined />,
          label: renderMenuLabel(
            'Support Desk',
            <NavCountBadge
              count={openTicketsCount}
              color={urgentTicketsCount > 0 ? '#dc2626' : '#0284c7'}
            />,
          ),
          onClick: () => navigate('/support-tickets'),
        },
      ],
    },
  ]

  const filteredQuickJumpItems = useMemo(() => {
    const q = commandQuery.trim().toLowerCase()
    if (!q) return QUICK_JUMP_ITEMS
    return QUICK_JUMP_ITEMS.filter((item) =>
      `${item.title} ${item.subtitle} ${item.category} ${item.keywords}`
        .toLowerCase()
        .includes(q),
    )
  }, [commandQuery])

  const triageItems = useMemo(
    () => [
      {
        key: 'disputed-orders',
        title: 'Disputed Orders',
        count: summary?.disputedOrders ?? 0,
        color: 'red',
        icon: <AlertOutlined style={{ color: '#dc2626' }} />,
        path: '/orders?tab=disputed',
      },
      {
        key: 'driver-unavailable',
        title: 'Driver-Unavailable Orders',
        count: summary?.driverUnavailableOrders ?? 0,
        color: 'orange',
        icon: <CarOutlined style={{ color: '#d97706' }} />,
        path: '/orders?tab=driver-unavailable',
      },
      {
        key: 'pending-sellers',
        title: 'Pending Seller KYC',
        count: pendingSellersCount,
        color: 'gold',
        icon: <ShopOutlined style={{ color: '#d97706' }} />,
        path: '/sellers?status=Pending',
      },
      {
        key: 'pending-drivers',
        title: 'Pending Driver KYC',
        count: pendingDriversCount,
        color: 'gold',
        icon: <CarOutlined style={{ color: '#0284c7' }} />,
        path: '/drivers?status=Pending',
      },
      {
        key: 'urgent-tickets',
        title: urgentTicketsCount > 0 ? 'Urgent Support Tickets' : 'Open Support Tickets',
        count: openTicketsCount,
        color: urgentTicketsCount > 0 ? 'red' : 'blue',
        icon: <ExclamationCircleOutlined style={{ color: '#dc2626' }} />,
        path: urgentTicketsCount > 0 ? '/support-tickets?priority=Urgent' : '/support-tickets?status=Open',
      },
    ],
    [
      summary?.disputedOrders,
      summary?.driverUnavailableOrders,
      pendingSellersCount,
      pendingDriversCount,
      urgentTicketsCount,
      openTicketsCount,
    ],
  )

  const triagePopoverContent = (
    <div style={{ width: 310 }}>
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          paddingBottom: 10,
          borderBottom: '1px solid var(--color-border)',
          marginBottom: 6,
        }}
      >
        <Typography.Text strong style={{ fontSize: 14 }}>
          Notifications
        </Typography.Text>
        {totalTriageBadgeCount === 0 ? (
          <Tag color="success" icon={<CheckCircleOutlined />} style={{ margin: 0 }}>
            All Clear
          </Tag>
        ) : (
          <Tag color="warning" style={{ margin: 0 }}>
            {totalTriageBadgeCount} Pending
          </Tag>
        )}
      </div>

      <List
        size="small"
        split={false}
        dataSource={triageItems}
        renderItem={(item) => (
          <List.Item
            style={{
              cursor: 'pointer',
              padding: '8px 10px',
              borderRadius: 8,
              transition: 'background 0.15s ease',
            }}
            onClick={() => {
              setTriagePopoverOpen(false)
              navigate(item.path)
            }}
          >
            <div
              style={{
                width: '100%',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 10,
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: 10, minWidth: 0 }}>
                <div
                  style={{
                    width: 32,
                    height: 32,
                    borderRadius: 8,
                    background: 'var(--color-bg-subtle)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    flexShrink: 0,
                  }}
                >
                  {item.icon}
                </div>
                <Typography.Text strong ellipsis style={{ fontSize: 13 }}>
                  {item.title}
                </Typography.Text>
              </div>
              <Space size={6} style={{ flexShrink: 0 }}>
                <Tag color={item.count > 0 ? item.color : 'default'} style={{ marginRight: 0 }}>
                  {item.count}
                </Tag>
                <RightOutlined style={{ color: 'var(--color-text-muted)', fontSize: 11 }} />
              </Space>
            </div>
          </List.Item>
        )}
      />
    </div>
  )

  const sidebarContent = (isCollapsedView: boolean) => (
    <div style={{ display: 'flex', flexDirection: 'column', height: '100%' }}>
      {/* Brand Header */}
      <div
        onClick={() => navigate('/')}
        style={{
          padding: isCollapsedView ? '18px 8px 14px' : '18px 16px 14px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: isCollapsedView ? 'center' : 'flex-start',
          gap: isCollapsedView ? 0 : 10,
          borderBottom: '1px solid rgba(255,255,255,0.08)',
          flexShrink: 0,
          cursor: 'pointer',
        }}
      >
        <div
          style={{
            width: 36,
            height: 36,
            borderRadius: 10,
            background: '#ffffff',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            flexShrink: 0,
            padding: 3,
            boxShadow: '0 2px 8px rgba(0,0,0,0.18)',
          }}
        >
          <img
            src={surplifyLogo}
            alt="Surplify"
            style={{ width: '100%', height: '100%', objectFit: 'contain' }}
          />
        </div>
        {!isCollapsedView && (
          <div style={{ overflow: 'hidden' }}>
            <Typography.Text
              style={{
                color: '#ffffff',
                fontFamily: "'Outfit', 'Inter', sans-serif",
                fontWeight: 800,
                fontSize: 17,
                letterSpacing: '-0.01em',
                display: 'block',
                lineHeight: 1.15,
              }}
            >
              Surplify
            </Typography.Text>
            <Typography.Text
              style={{
                color: 'rgba(255,255,255,0.55)',
                fontSize: 11,
                fontWeight: 600,
                letterSpacing: '0.04em',
                textTransform: 'uppercase',
              }}
            >
              Admin Console
            </Typography.Text>
          </div>
        )}
      </div>

      {/* Navigation Menu */}
      <div style={{ flex: 1, overflowY: 'auto', overflowX: 'hidden', padding: '6px 0' }}>
        <Menu
          theme="dark"
          mode="inline"
          selectedKeys={[selectedKey]}
          defaultOpenKeys={
            location.pathname.startsWith('/community-intelligence')
              ? ['community-intelligence']
              : []
          }
          items={menuItems}
          style={{
            background: 'transparent',
            border: 'none',
          }}
        />
      </div>

      {/* Pinned Sign Out Footer */}
      <div
        style={{
          padding: isCollapsedView ? '12px 8px' : '12px 14px',
          borderTop: '1px solid rgba(255,255,255,0.08)',
          flexShrink: 0,
        }}
      >
        <Tooltip title={isCollapsedView ? 'Sign Out' : ''} placement="right">
          <button
            type="button"
            onClick={handleSignOut}
            style={{
              width: '100%',
              background: 'transparent',
              border: 'none',
              display: 'flex',
              alignItems: 'center',
              justifyContent: isCollapsedView ? 'center' : 'flex-start',
              gap: isCollapsedView ? 0 : 10,
              padding: '10px 12px',
              borderRadius: 10,
              cursor: 'pointer',
              color: 'rgba(255,255,255,0.68)',
              transition: 'all 0.18s ease',
            }}
          >
            <LogoutOutlined style={{ fontSize: 16 }} />
            {!isCollapsedView && (
              <Typography.Text
                style={{
                  color: 'inherit',
                  fontSize: 13,
                  fontWeight: 600,
                  whiteSpace: 'nowrap',
                }}
              >
                Sign Out
              </Typography.Text>
            )}
          </button>
        </Tooltip>
      </div>
    </div>
  )

  return (
    <Layout style={{ minHeight: '100vh', background: 'var(--color-bg-layout)' }}>
      {/* Desktop Fixed Sidebar */}
      {isDesktop ? (
        <Sider
          className="admin-sidebar"
          width={SIDER_WIDTH}
          collapsedWidth={SIDER_COLLAPSED}
          collapsible
          collapsed={collapsed}
          onCollapse={(value) => setCollapsed(value)}
          theme="dark"
          style={{
            position: 'fixed',
            top: 0,
            left: 0,
            height: '100vh',
            zIndex: 100,
            overflow: 'hidden',
            background: 'var(--color-primary-dark)',
            boxShadow: '2px 0 12px rgba(0,0,0,0.12)',
          }}
        >
          {sidebarContent(collapsed)}
        </Sider>
      ) : (
        <Drawer
          placement="left"
          width={260}
          open={mobileDrawerOpen}
          onClose={() => setMobileDrawerOpen(false)}
          closable={false}
          styles={{
            body: {
              padding: 0,
              background: 'var(--color-primary-dark)',
              height: '100%',
            },
          }}
        >
          <div className="admin-sidebar" style={{ position: 'relative', height: '100%' }}>
            {sidebarContent(false)}
          </div>
        </Drawer>
      )}

      {/* Main Content Layout */}
      <Layout
        style={{
          marginLeft: isDesktop ? (collapsed ? SIDER_COLLAPSED : SIDER_WIDTH) : 0,
          minHeight: '100vh',
          background: 'var(--color-bg-layout)',
          transition: 'margin-left 0.2s ease',
        }}
      >
        {/* Sticky Top Header */}
        <header
          className="admin-topbar"
          style={{
            height: 64,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            padding: isDesktop ? '0 24px' : '0 14px',
            gap: 12,
          }}
        >
          {/* Left: Hamburger (mobile) + Page Title */}
          <Space size={10} align="center" style={{ minWidth: 0 }}>
            {!isDesktop && (
              <Button
                type="text"
                icon={<MenuOutlined />}
                onClick={() => setMobileDrawerOpen(true)}
                aria-label="Open navigation menu"
              />
            )}
            <Typography.Title
              level={4}
              style={{
                margin: 0,
                fontWeight: 700,
                fontSize: isDesktop ? 18 : 15,
                color: 'var(--color-text)',
                whiteSpace: 'nowrap',
                overflow: 'hidden',
                textOverflow: 'ellipsis',
              }}
            >
              {pageTitle}
            </Typography.Title>
          </Space>

          {/* Center: Working Quick-Jump Command Bar (Ctrl+K) */}
          <div
            style={{
              flex: isDesktop ? '0 1 360px' : '0 0 auto',
              maxWidth: 360,
            }}
          >
            {isDesktop ? (
              <button
                type="button"
                onClick={() => setCommandModalOpen(true)}
                style={{
                  width: '100%',
                  height: 38,
                  padding: '0 12px',
                  borderRadius: 9,
                  border: '1px solid var(--color-border)',
                  background: 'var(--color-bg-subtle)',
                  color: 'var(--color-text-muted)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  cursor: 'pointer',
                  fontSize: 13,
                }}
              >
                <Space size={8}>
                  <SearchOutlined />
                  <span>Search...</span>
                </Space>
                <Tag
                  style={{
                    margin: 0,
                    fontSize: 11,
                    lineHeight: '18px',
                    borderRadius: 5,
                  }}
                >
                  Ctrl K
                </Tag>
              </button>
            ) : (
              <Button
                icon={<SearchOutlined />}
                onClick={() => setCommandModalOpen(true)}
                aria-label="Quick search"
              />
            )}
          </div>

          {/* Right: Theme Toggle + Live Triage Bell + Admin Profile */}
          <Space size={10} align="center">
            <Tooltip title={mode === 'dark' ? 'Switch to Light Mode' : 'Switch to Dark Mode'}>
              <button
                type="button"
                className="admin-header-icon-btn"
                onClick={toggleMode}
                aria-label="Toggle color theme"
              >
                {mode === 'dark' ? (
                  <BulbFilled style={{ fontSize: 16, color: '#fbbf24' }} />
                ) : (
                  <BulbOutlined style={{ fontSize: 16 }} />
                )}
              </button>
            </Tooltip>

            <Popover
              content={triagePopoverContent}
              trigger="click"
              placement="bottomRight"
              open={triagePopoverOpen}
              onOpenChange={setTriagePopoverOpen}
            >
              <Badge count={totalTriageBadgeCount} overflowCount={99} size="small">
                <button
                  type="button"
                  className="admin-header-icon-btn"
                  aria-label="Operations triage notifications"
                >
                  <BellOutlined style={{ fontSize: 16 }} />
                </button>
              </Badge>
            </Popover>

            <Dropdown
              menu={{ items: avatarMenuItems }}
              trigger={['click']}
              placement="bottomRight"
            >
              <div className="admin-avatar-btn" role="button" tabIndex={0}>
                <Avatar
                  size={30}
                  style={{
                    background: '#166534',
                    color: '#fff',
                    fontSize: 13,
                    fontWeight: 700,
                  }}
                  icon={<UserOutlined />}
                >
                  {user?.email?.[0]?.toUpperCase()}
                </Avatar>
                {isDesktop && (
                  <Typography.Text
                    style={{
                      color: 'var(--color-text)',
                      fontSize: 13,
                      fontWeight: 600,
                      maxWidth: 145,
                      overflow: 'hidden',
                      textOverflow: 'ellipsis',
                      whiteSpace: 'nowrap',
                    }}
                  >
                    {user?.email ?? 'Admin'}
                  </Typography.Text>
                )}
                <DownOutlined style={{ color: 'var(--color-text-muted)', fontSize: 10 }} />
              </div>
            </Dropdown>
          </Space>
        </header>

        {/* Page Content wrapped in ErrorBoundary */}
        <Content
          style={{
            padding: isDesktop ? 24 : 14,
            minHeight: 'calc(100vh - 64px)',
          }}
        >
          <ErrorBoundary>
            <Outlet />
          </ErrorBoundary>
        </Content>
      </Layout>

      {/* Quick-Jump Command Search Modal (Ctrl+K) */}
      <Modal
        title="Quick Search"
        open={commandModalOpen}
        onCancel={() => {
          setCommandModalOpen(false)
          setCommandQuery('')
        }}
        footer={null}
        width={480}
        destroyOnClose
      >
        <Input
          autoFocus
          size="large"
          allowClear
          prefix={<SearchOutlined style={{ color: 'var(--color-text-muted)' }} />}
          placeholder="Search pages or queues..."
          value={commandQuery}
          onChange={(e) => setCommandQuery(e.target.value)}
          style={{ marginBottom: 12 }}
        />

        <List
          size="small"
          split={false}
          style={{ maxHeight: 360, overflowY: 'auto' }}
          dataSource={filteredQuickJumpItems}
          locale={{ emptyText: 'No matching results' }}
          renderItem={(item) => (
            <List.Item
              style={{
                cursor: 'pointer',
                padding: '9px 12px',
                borderRadius: 8,
                transition: 'background 0.15s ease',
              }}
              onClick={() => {
                setCommandModalOpen(false)
                setCommandQuery('')
                navigate(item.path)
              }}
            >
              <div
                style={{
                  width: '100%',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  gap: 12,
                }}
              >
                <Typography.Text strong style={{ fontSize: 13.5 }}>
                  {item.title}
                </Typography.Text>
                <Space size={8} style={{ flexShrink: 0 }}>
                  <Tag
                    style={{
                      margin: 0,
                      fontSize: 11,
                      borderRadius: 6,
                      background: 'var(--color-bg-subtle)',
                      borderColor: 'var(--color-border)',
                      color: 'var(--color-text-muted)',
                    }}
                  >
                    {item.category}
                  </Tag>
                  <RightOutlined style={{ color: 'var(--color-text-muted)', fontSize: 11 }} />
                </Space>
              </div>
            </List.Item>
          )}
        />
      </Modal>

      {/* Sign-out overlay */}
      {isLoggingOut && (
        <div
          style={{
            position: 'fixed',
            inset: 0,
            background: 'rgba(15, 23, 42, 0.55)',
            backdropFilter: 'blur(12px)',
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            zIndex: 9999,
          }}
        >
          <Typography.Title level={4} style={{ color: '#ffffff', margin: 0 }}>
            Securing your session...
          </Typography.Title>
          <Typography.Text style={{ color: 'rgba(255,255,255,0.75)', marginTop: 6 }}>
            Clearing cached data and signing out of Surplify Admin
          </Typography.Text>
        </div>
      )}
    </Layout>
  )
}
