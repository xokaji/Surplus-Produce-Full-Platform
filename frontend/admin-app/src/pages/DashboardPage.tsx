import { Pie } from '@ant-design/plots'
import {
  Card,
  Col,
  Row,
  Segmented,
  Space,
  Table,
  Tag,
  Typography,
} from 'antd'
import { useQuery } from '@tanstack/react-query'
import { useMemo, useState } from 'react'
import { useAuth } from '../auth/AuthContext'
import { getAllUsers } from '../api/admin'
import { getAllProduce } from '../api/produce'
import { getStores } from '../api/seller'
import type { ApiUser, SellerStore } from '../api/types'
import {
  TeamOutlined,
  StopOutlined,
  AppstoreOutlined,
  CheckCircleOutlined,
  ClockCircleOutlined,
  CloseCircleOutlined,
  ShopOutlined,
  RiseOutlined,
} from '@ant-design/icons'

type StoreStatusFilter = 'all' | 0 | 1 | 2
type DaysFilter = 7 | 30 | 90
type PlotLike = {
  on: (event: string, handler: (evt: unknown) => void) => void
}

/* ── Metric Card Component ───────────────────────────── */
interface MetricCardProps {
  label: string
  value: number | string
  icon: React.ReactNode
  iconBg: string
  iconColor: string
  accent?: string
  delay?: number
}

function MetricCard({ label, value, icon, iconBg, iconColor, delay = 0 }: MetricCardProps) {
  return (
    <Card
      className="metric-card animate-fadeInUp"
      style={{
        animationDelay: `${delay}ms`,
        background: '#ffffff',
      }}
    >
      <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between' }}>
        <div>
          <Typography.Text
            style={{ color: '#606C62', fontSize: 12, fontWeight: 500, textTransform: 'uppercase', letterSpacing: '0.06em' }}
          >
            {label}
          </Typography.Text>
          <Typography.Title
            level={2}
            style={{
              margin: '6px 0 0',
              fontFamily: "'Plus Jakarta Sans', sans-serif",
              fontSize: 32,
              fontWeight: 800,
              color: '#1C281F',
              lineHeight: 1,
            }}
          >
            {value}
          </Typography.Title>
        </div>
        <div
          className="metric-icon-pill"
          style={{ background: iconBg, color: iconColor }}
        >
          {icon}
        </div>
      </div>
    </Card>
  )
}

/* ── Farmer Activity Stat Pill ───────────────────────── */
interface FarmerStatProps {
  label: string
  value: number
  accentColor: string
  icon: React.ReactNode
}

function FarmerStatPill({ label, value, accentColor, icon }: FarmerStatProps) {
  return (
    <div
      className="farmer-stat-card"
      style={{ borderLeft: `4px solid ${accentColor}` }}
    >
      <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
        <span style={{ color: accentColor, fontSize: 18 }}>{icon}</span>
        <Typography.Text style={{ color: '#606C62', fontSize: 12, fontWeight: 500 }}>
          {label}
        </Typography.Text>
      </div>
      <Typography.Title
        level={3}
        style={{
          margin: 0,
          fontFamily: "'Plus Jakarta Sans', sans-serif",
          fontWeight: 800,
          fontSize: 28,
          color: '#1C281F',
        }}
      >
        {value}
      </Typography.Title>
    </div>
  )
}

/* ── Dashboard Page ──────────────────────────────────── */
export function DashboardPage() {
  const { idToken } = useAuth()
  if (!idToken) throw new Error('Missing auth token')
  const [windowDays, setWindowDays] = useState<DaysFilter>(30)
  const [storeStatusFilter, setStoreStatusFilter] = useState<StoreStatusFilter>('all')

  const usersQuery = useQuery({
    queryKey: ['users'],
    queryFn: () => getAllUsers(idToken),
  })

  const produceQuery = useQuery({
    queryKey: ['produce'],
    queryFn: () => getAllProduce(idToken),
  })

  const storesQuery = useQuery({
    queryKey: ['stores'],
    queryFn: () => getStores(idToken),
  })

  const users   = usersQuery.data ?? []
  const produce = produceQuery.data ?? []
  const stores  = storesQuery.data ?? []

  /* ── Date window ─────────────────────────────────── */
  const windowStart = useMemo(() => {
    const now   = new Date()
    const start = new Date(now)
    start.setHours(0, 0, 0, 0)
    start.setDate(start.getDate() - (windowDays - 1))
    return start
  }, [windowDays])

  const isInWindow = (isoDate: string) => {
    const t = Date.parse(isoDate)
    if (Number.isNaN(t)) return false
    return t >= windowStart.getTime()
  }

  const usersInWindow   = useMemo(() => users.filter((u) => isInWindow(u.createdAt)),   [users, windowStart])
  const produceInWindow = useMemo(() => produce.filter((p) => isInWindow(p.createdAt)), [produce, windowStart])
  const storesInWindow  = useMemo(() => stores.filter((s) => isInWindow(s.createdAt)),  [stores, windowStart])

  /* ── Metrics ─────────────────────────────────────── */
  const suspendedUsers   = usersInWindow.filter((u) => u.isSuspended).length
  const publishedProduce = produceInWindow.filter((p) => p.visibilityStatus === 1).length
  const pendingStores    = storesInWindow.filter((s) => s.status === 0).length
  const approvedStores   = storesInWindow.filter((s) => s.status === 1).length
  const rejectedStores   = storesInWindow.filter((s) => s.status === 2).length

  /* ── Store pie data ──────────────────────────────── */
  const storePieData = useMemo(
    () => [
      { label: 'Pending',  value: pendingStores,  status: 0, color: '#D27D2D' },
      { label: 'Approved', value: approvedStores, status: 1, color: '#4E805B' },
      { label: 'Rejected', value: rejectedStores, status: 2, color: '#C0392B' },
    ],
    [pendingStores, approvedStores, rejectedStores],
  )

  /* ── Surplus stock donut (replaces Category Bar) ─── */
  const surplusStockData = useMemo(() => {
    const published    = produceInWindow.filter((p) => p.visibilityStatus === 1).length
    const draft        = produceInWindow.filter((p) => p.visibilityStatus === 0).length
    const outOfStock   = produceInWindow.filter((p) => p.visibilityStatus === 2).length
    const unpublished  = produceInWindow.filter((p) => p.visibilityStatus === 3).length
    return [
      { label: 'Published',   value: published,   color: '#4E805B' },
      { label: 'Draft',       value: draft,       color: '#D27D2D' },
      { label: 'Out of Stock',value: outOfStock,  color: '#C0392B' },
      { label: 'Unpublished', value: unpublished, color: '#8E9B90' },
    ]
  }, [produceInWindow])

  /* ── Latest users table ──────────────────────────── */
  const latestUsers = useMemo(() => {
    const sorted = [...usersInWindow]
    sorted.sort((a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime())
    return sorted.slice(0, 5)
  }, [usersInWindow])

  /* ── Store table ─────────────────────────────────── */
  const filteredStoreRows = useMemo(() => {
    const list =
      storeStatusFilter === 'all'
        ? storesInWindow
        : storesInWindow.filter((s) => s.status === storeStatusFilter)
    return list
      .sort((a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime())
      .slice(0, 5)
  }, [storesInWindow, storeStatusFilter])

  const storeStatusTitle = (() => {
    if (storeStatusFilter === 'all') return 'Latest Seller Stores'
    if (storeStatusFilter === 0)     return 'Pending Seller Stores'
    if (storeStatusFilter === 1)     return 'Approved Seller Stores'
    return 'Rejected Seller Stores'
  })()

  return (
    <div>
      {/* ── Header row ─────────────────────────────── */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          marginBottom: 20,
        }}
      >
        <div>
          <Typography.Title
            level={3}
            style={{
              margin: 0,
              fontFamily: "'Plus Jakarta Sans', sans-serif",
              fontWeight: 800,
              color: '#1C281F',
            }}
          >
            Platform Overview
          </Typography.Title>
          <Typography.Text style={{ color: '#606C62', fontSize: 13 }}>
            Real-time metrics for your surplus produce platform
          </Typography.Text>
        </div>

        <Space align="center">
          <Typography.Text style={{ color: '#606C62', fontSize: 13 }}>
            Activity window
          </Typography.Text>
          <Segmented<DaysFilter>
            options={[
              { label: '7 days',  value: 7  },
              { label: '30 days', value: 30 },
              { label: '90 days', value: 90 },
            ]}
            value={windowDays}
            onChange={(v) => setWindowDays(v)}
            style={{ borderRadius: 8 }}
          />
        </Space>
      </div>

      {/* ── Metric cards ───────────────────────────── */}
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24} sm={12} lg={8}>
          <MetricCard
            label="Total Users"
            value={usersInWindow.length}
            icon={<TeamOutlined />}
            iconBg="rgba(30,77,43,0.1)"
            iconColor="#1E4D2B"
            delay={0}
          />
        </Col>
        <Col xs={24} sm={12} lg={8}>
          <MetricCard
            label="Suspended Users"
            value={suspendedUsers}
            icon={<StopOutlined />}
            iconBg="rgba(192,57,43,0.1)"
            iconColor="#C0392B"
            delay={60}
          />
        </Col>
        <Col xs={24} sm={12} lg={8}>
          <MetricCard
            label="Produce Listings"
            value={produceInWindow.length}
            icon={<AppstoreOutlined />}
            iconBg="rgba(78,128,91,0.1)"
            iconColor="#4E805B"
            delay={120}
          />
        </Col>
        <Col xs={24} sm={12} lg={8}>
          <MetricCard
            label="Published Produce"
            value={publishedProduce}
            icon={<RiseOutlined />}
            iconBg="rgba(210,125,45,0.1)"
            iconColor="#D27D2D"
            delay={180}
          />
        </Col>
        <Col xs={24} sm={12} lg={8}>
          <MetricCard
            label="Pending Stores"
            value={pendingStores}
            icon={<ClockCircleOutlined />}
            iconBg="rgba(210,125,45,0.1)"
            iconColor="#D27D2D"
            delay={240}
          />
        </Col>
        <Col xs={24} sm={12} lg={8}>
          <MetricCard
            label="Stores (Approved / Rejected)"
            value={`${approvedStores} / ${rejectedStores}`}
            icon={<CheckCircleOutlined />}
            iconBg="rgba(78,128,91,0.1)"
            iconColor="#4E805B"
            delay={300}
          />
        </Col>
      </Row>

      {/* ── Charts row ─────────────────────────────── */}
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        {/* Store Status Pie */}
        <Col xs={24} lg={12}>
          <Card
            title={
              <Typography.Text strong style={{ color: '#1C281F', fontFamily: "'Plus Jakarta Sans', sans-serif" }}>
                Seller Store Status
              </Typography.Text>
            }
            extra={
              storeStatusFilter !== 'all' && (
                <Typography.Link
                  style={{ fontSize: 12, color: '#4E805B' }}
                  onClick={() => setStoreStatusFilter('all')}
                >
                  Clear filter
                </Typography.Link>
              )
            }
            styles={{ body: { paddingTop: 12 } }}
          >
            <Pie
              data={storePieData}
              angleField="value"
              colorField="label"
              radius={0.88}
              innerRadius={0.58}
              legend={{ color: { position: 'bottom', itemMarker: 'circle' } }}
              label={{ text: 'value', style: { fontWeight: 600 } }}
              tooltip={{ title: 'label' }}
              scale={{ color: { range: storePieData.map((d) => d.color) } }}
              state={{ active: { lineWidth: 1, stroke: '#fff' } }}
              interactions={[{ type: 'element-active' }]}
              animation={{ appear: { animation: 'wave-in', duration: 600 } }}
              onReady={(plot: PlotLike) => {
                plot.on('element:click', (evt: unknown) => {
                  const status = (evt as { data?: { data?: { status?: unknown } } })?.data?.data?.status
                  if (status !== 0 && status !== 1 && status !== 2) return
                  setStoreStatusFilter((prev) => (prev === status ? 'all' : status))
                })
              }}
            />
            <Typography.Text type="secondary" style={{ fontSize: 12 }}>
              Click a slice to filter the store table below.
            </Typography.Text>
          </Card>
        </Col>

        {/* ── NEW: Surplus Stock Levels Donut ──────── */}
        <Col xs={24} lg={12}>
          <Card
            title={
              <Typography.Text strong style={{ color: '#1C281F', fontFamily: "'Plus Jakarta Sans', sans-serif" }}>
                Surplus Stock Levels
              </Typography.Text>
            }
            styles={{ body: { paddingTop: 12 } }}
          >
            <Pie
              data={surplusStockData}
              angleField="value"
              colorField="label"
              radius={0.88}
              innerRadius={0.58}
              legend={{ color: { position: 'bottom', itemMarker: 'circle' } }}
              label={{ text: 'value', style: { fontWeight: 600 } }}
              tooltip={{ title: 'label' }}
              scale={{ color: { range: surplusStockData.map((d) => d.color) } }}
              state={{ active: { lineWidth: 1, stroke: '#fff' } }}
              interactions={[{ type: 'element-active' }]}
              animation={{ appear: { animation: 'wave-in', duration: 700 } }}
            />
            <Typography.Text type="secondary" style={{ fontSize: 12 }}>
              Distribution of produce listings by visibility status.
            </Typography.Text>
          </Card>
        </Col>
      </Row>

      {/* ── NEW: Farmer Activity Panel ─────────────── */}
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24}>
          <Card
            title={
              <Typography.Text strong style={{ color: '#1C281F', fontFamily: "'Plus Jakarta Sans', sans-serif" }}>
                Farmer Activity
              </Typography.Text>
            }
            styles={{ body: { paddingTop: 16 } }}
          >
            <Row gutter={[12, 12]}>
              <Col xs={24} sm={12} md={6}>
                <FarmerStatPill
                  label="Total Stores"
                  value={storesInWindow.length}
                  accentColor="#1E4D2B"
                  icon={<ShopOutlined />}
                />
              </Col>
              <Col xs={24} sm={12} md={6}>
                <FarmerStatPill
                  label="Pending Approval"
                  value={pendingStores}
                  accentColor="#D27D2D"
                  icon={<ClockCircleOutlined />}
                />
              </Col>
              <Col xs={24} sm={12} md={6}>
                <FarmerStatPill
                  label="Approved Stores"
                  value={approvedStores}
                  accentColor="#4E805B"
                  icon={<CheckCircleOutlined />}
                />
              </Col>
              <Col xs={24} sm={12} md={6}>
                <FarmerStatPill
                  label="Rejected Stores"
                  value={rejectedStores}
                  accentColor="#C0392B"
                  icon={<CloseCircleOutlined />}
                />
              </Col>
            </Row>
          </Card>
        </Col>
      </Row>

      {/* ── Tables row ─────────────────────────────── */}
      <Row gutter={[16, 16]}>
        {/* Latest Users */}
        <Col xs={24} lg={12}>
          <Card
            title={
              <Typography.Text strong style={{ color: '#1C281F', fontFamily: "'Plus Jakarta Sans', sans-serif" }}>
                Latest Users
              </Typography.Text>
            }
            styles={{ body: { paddingTop: 8 } }}
          >
            <Table<ApiUser>
              rowKey={(u) => u.id}
              size="small"
              pagination={false}
              dataSource={latestUsers}
              columns={[
                { title: 'Name',  dataIndex: 'name' },
                { title: 'Email', dataIndex: 'email', ellipsis: true },
                {
                  title: 'Status',
                  render: (_, u) =>
                    u.isSuspended ? (
                      <Tag color="error">Suspended</Tag>
                    ) : (
                      <Tag color="success">Active</Tag>
                    ),
                },
                {
                  title: 'Joined',
                  dataIndex: 'createdAt',
                  render: (v) => new Date(v).toLocaleDateString(),
                },
              ]}
            />
          </Card>
        </Col>

        {/* Store table (filterable by pie click) */}
        <Col xs={24} lg={12}>
          <Card
            title={
              <Typography.Text strong style={{ color: '#1C281F', fontFamily: "'Plus Jakarta Sans', sans-serif" }}>
                {storeStatusTitle}
              </Typography.Text>
            }
            styles={{ body: { paddingTop: 8 } }}
          >
            <Table<SellerStore>
              rowKey={(s) => s.id}
              size="small"
              pagination={false}
              dataSource={filteredStoreRows}
              columns={[
                { title: 'Store',  dataIndex: 'storeName' },
                { title: 'Owner',  dataIndex: 'ownerFullName' },
                { title: 'City',   dataIndex: 'city' },
                {
                  title: 'Status',
                  dataIndex: 'status',
                  render: (v: number) => {
                    if (v === 0) return <Tag color="warning">Pending</Tag>
                    if (v === 1) return <Tag color="success">Approved</Tag>
                    if (v === 2) return <Tag color="error">Rejected</Tag>
                    return <Tag>Unknown</Tag>
                  },
                },
                {
                  title: 'Created',
                  dataIndex: 'createdAt',
                  render: (v) => new Date(v).toLocaleDateString(),
                },
              ]}
            />
          </Card>
        </Col>
      </Row>
    </div>
  )
}
