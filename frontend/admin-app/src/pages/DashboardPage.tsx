import { Area, Column, Pie } from '@ant-design/plots'
import {
  AlertOutlined,
  AppstoreOutlined,
  ArrowDownOutlined,
  ArrowRightOutlined,
  ArrowUpOutlined,
  CarOutlined,
  CheckCircleOutlined,
  DollarCircleOutlined,
  EnvironmentOutlined,
  ExclamationCircleOutlined,
  ReloadOutlined,
  ShopOutlined,
  ShoppingCartOutlined,
} from '@ant-design/icons'
import { useQuery } from '@tanstack/react-query'
import {
  Alert,
  Button,
  Card,
  Col,
  Empty,
  Row,
  Segmented,
  Skeleton,
  Space,
  Table,
  Tag,
  Typography,
} from 'antd'
import { useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { getDashboardSummary } from '../api/admin'
import { getAdminOrders } from '../api/orders'
import type { AdminOrder } from '../api/types'
import { useThemeMode } from '../app/theme'
import { useAuth } from '../auth/AuthContext'

type DaysFilter = 7 | 14 | 30 | 90
type TrendMetric = 'revenue' | 'orders' | 'rescued'

function formatLkr(value: number): string {
  return `LKR ${Number(value || 0).toLocaleString('en-LK', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  })}`
}

function formatCompactLkr(value: number): string {
  if (value >= 1_000_000) {
    return `LKR ${(value / 1_000_000).toFixed(2)}M`
  }
  if (value >= 100_000) {
    return `LKR ${(value / 1_000).toFixed(1)}K`
  }
  return `LKR ${Number(value || 0).toLocaleString('en-LK', {
    minimumFractionDigits: 0,
    maximumFractionDigits: 0,
  })}`
}

function computeDeltaPercent(current: number, previous: number): number | null {
  if (previous <= 0) {
    return current > 0 ? 100 : null
  }
  return ((current - previous) / previous) * 100
}

function DeltaPill({ current, previous }: { current: number; previous: number }) {
  const delta = computeDeltaPercent(current, previous)
  if (delta === null) {
    return <Tag style={{ margin: 0, fontSize: 11 }}>No prior baseline</Tag>
  }
  const isPositive = delta >= 0
  return (
    <Tag
      color={isPositive ? 'success' : 'error'}
      icon={isPositive ? <ArrowUpOutlined /> : <ArrowDownOutlined />}
      style={{ margin: 0, fontSize: 11, fontWeight: 600 }}
    >
      {isPositive ? '+' : ''}
      {delta.toFixed(1)}% vs prev period
    </Tag>
  )
}

interface ExecutiveKpiCardProps {
  title: string
  value: string
  subtitle: React.ReactNode
  badge?: React.ReactNode
  icon: React.ReactNode
  iconBg: string
  iconColor: string
  highlightBorder?: string
  onClick?: () => void
}

function ExecutiveKpiCard({
  title,
  value,
  subtitle,
  badge,
  icon,
  iconBg,
  iconColor,
  highlightBorder,
  onClick,
}: ExecutiveKpiCardProps) {
  return (
    <Card
      className="metric-card animate-fadeInUp"
      hoverable={Boolean(onClick)}
      onClick={onClick}
      style={
        highlightBorder
          ? {
              borderTop: `3px solid ${highlightBorder}`,
            }
          : undefined
      }
      styles={{ body: { padding: '18px 20px' } }}
    >
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', gap: 12 }}>
        <div style={{ minWidth: 0, flex: 1 }}>
          <Typography.Text
            style={{
              color: 'var(--color-text-muted)',
              fontSize: 11,
              fontWeight: 700,
              textTransform: 'uppercase',
              letterSpacing: '0.06em',
              display: 'block',
            }}
          >
            {title}
          </Typography.Text>
          <Typography.Title
            level={3}
            className="tabular-nums"
            style={{
              margin: '6px 0 8px',
              fontWeight: 800,
              fontSize: 25,
              color: 'var(--color-text)',
              lineHeight: 1.15,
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

      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: 6,
          marginTop: 4,
        }}
      >
        <div style={{ fontSize: 12, color: 'var(--color-text-muted)' }}>{subtitle}</div>
        {badge}
      </div>
    </Card>
  )
}

export function DashboardPage() {
  const { idToken } = useAuth()
  const navigate = useNavigate()
  const { mode } = useThemeMode()
  const [windowDays, setWindowDays] = useState<DaysFilter>(30)
  const [trendMetric, setTrendMetric] = useState<TrendMetric>('revenue')

  const summaryQuery = useQuery({
    queryKey: ['dashboard-summary', windowDays],
    queryFn: () => getDashboardSummary(idToken!, windowDays),
    enabled: Boolean(idToken),
  })

  const recentOrdersQuery = useQuery({
    queryKey: ['admin-orders', 'recent-dashboard'],
    queryFn: () => getAdminOrders(idToken!),
    enabled: Boolean(idToken),
  })

  const summary = summaryQuery.data
  const recentOrders = useMemo(
    () => (recentOrdersQuery.data ?? []).slice(0, 6),
    [recentOrdersQuery.data],
  )

  const handleRefreshAll = () => {
    void summaryQuery.refetch()
    void recentOrdersQuery.refetch()
  }

  const completionRate = useMemo(() => {
    if (!summary || summary.periodOrders <= 0) return 0
    return (summary.periodCompletedOrders / summary.periodOrders) * 100
  }, [summary])

  const needsAttentionCount = useMemo(() => {
    if (!summary) return 0
    return (
      summary.pendingStores +
      summary.pendingDrivers +
      summary.disputedOrders +
      summary.urgentSupportTickets
    )
  }, [summary])

  const inventoryBreakdown = useMemo(() => {
    if (!summary) return []
    const regularPublished = Math.max(
      0,
      summary.publishedListings - summary.nearExpiryListings,
    )
    return [
      {
        category: 'Published Active',
        count: regularPublished,
        color: '#16a34a',
      },
      {
        category: 'Near-Expiry Rescue',
        count: summary.nearExpiryListings,
        color: '#f59e0b',
      },
      {
        category: 'Out of Stock',
        count: summary.outOfStockListings,
        color: '#dc2626',
      },
      {
        category: 'Draft',
        count: summary.draftListings,
        color: '#0284c7',
      },
      {
        category: 'Expired',
        count: summary.expiredListings,
        color: '#9333ea',
      },
      {
        category: 'Unpublished',
        count: summary.unpublishedListings,
        color: '#64748b',
      },
    ]
  }, [summary])

  const totalInventoryListings = useMemo(
    () => inventoryBreakdown.reduce((acc, item) => acc + item.count, 0),
    [inventoryBreakdown],
  )

  const nonZeroInventoryBreakdown = useMemo(
    () => inventoryBreakdown.filter((item) => item.count > 0),
    [inventoryBreakdown],
  )

  const trendChartData = useMemo(() => {
    const points = summary?.dailyTrends ?? []
    return points.map((pt) => {
      const shortDate = pt.date.length >= 10 ? pt.date.slice(5) : pt.date
      if (trendMetric === 'revenue') {
        return {
          date: shortDate,
          value: Number(pt.revenueLkr ?? 0),
          metric: 'Revenue (LKR)',
        }
      }
      if (trendMetric === 'rescued') {
        return {
          date: shortDate,
          value: Number(Number(pt.rescuedKg ?? 0).toFixed(2)),
          metric: 'Food Rescued (kg)',
        }
      }
      return {
        date: shortDate,
        value: Number(pt.orders ?? 0),
        metric: 'Orders',
      }
    })
  }, [summary?.dailyTrends, trendMetric])

  const ordersComparisonData = useMemo(() => {
    const points = summary?.dailyTrends ?? []
    return points.flatMap((pt) => {
      const shortDate = pt.date.length >= 10 ? pt.date.slice(5) : pt.date
      return [
        { date: shortDate, type: 'Total Orders', count: pt.orders },
        { date: shortDate, type: 'Completed', count: pt.completedOrders },
      ]
    })
  }, [summary?.dailyTrends])

  const chartTheme = mode === 'dark' ? 'classicDark' : 'classic'

  return (
    <div>
      {/* Header Toolbar */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: 12,
          marginBottom: 20,
        }}
      >
        <div>
          <Typography.Title
            level={3}
            style={{
              margin: 0,
              fontWeight: 800,
              color: 'var(--color-text)',
            }}
          >
            Executive Command Center
          </Typography.Title>
          <Typography.Text style={{ color: 'var(--color-text-muted)', fontSize: 13 }}>
            Real-time marketplace GMV, food-waste rescue impact, live inventory health & KYC governance
          </Typography.Text>
        </div>

        <Space wrap>
          <Segmented<DaysFilter>
            options={[
              { label: '7d', value: 7 },
              { label: '14d', value: 14 },
              { label: '30d', value: 30 },
              { label: '90d', value: 90 },
            ]}
            value={windowDays}
            onChange={(v) => setWindowDays(v)}
          />
          <Button
            icon={<ReloadOutlined spin={summaryQuery.isFetching || recentOrdersQuery.isFetching} />}
            onClick={handleRefreshAll}
          >
            Refresh
          </Button>
        </Space>
      </div>

      {summaryQuery.isError && (
        <Alert
          type="error"
          showIcon
          style={{ marginBottom: 16 }}
          message="Failed to load executive dashboard summary"
          description={
            summaryQuery.error instanceof Error
              ? summaryQuery.error.message
              : 'Check your network connection or backend service availability.'
          }
          action={
            <Button size="small" danger onClick={() => void summaryQuery.refetch()}>
              Retry
            </Button>
          }
        />
      )}

      {/* Top Row: 6 Executive KPI Cards */}
      {summaryQuery.isLoading || !summary ? (
        <Row gutter={[16, 16]} style={{ marginBottom: 18 }}>
          {Array.from({ length: 6 }).map((_, idx) => (
            <Col xs={24} sm={12} xl={8} key={idx}>
              <Card>
                <Skeleton active paragraph={{ rows: 2 }} />
              </Card>
            </Col>
          ))}
        </Row>
      ) : (
        <Row gutter={[16, 16]} style={{ marginBottom: 18 }}>
          <Col xs={24} sm={12} xl={8}>
            <ExecutiveKpiCard
              title={`${windowDays}-Day Gross Merchandise Value`}
              value={formatCompactLkr(summary.periodGmvLkr)}
              subtitle={`All-time GMV: ${formatLkr(summary.totalGmvLkr)}`}
              badge={
                <DeltaPill
                  current={summary.periodGmvLkr}
                  previous={summary.previousPeriodGmvLkr}
                />
              }
              icon={<DollarCircleOutlined />}
              iconBg="rgba(22, 101, 52, 0.12)"
              iconColor="#166534"
              onClick={() => navigate('/orders')}
            />
          </Col>

          <Col xs={24} sm={12} xl={8}>
            <ExecutiveKpiCard
              title={`${windowDays}-Day Marketplace Orders`}
              value={summary.periodOrders.toLocaleString()}
              subtitle={`${completionRate.toFixed(1)}% completion (${summary.periodCompletedOrders} completed • ${summary.totalOrdersAllTime} all-time)`}
              badge={
                <DeltaPill
                  current={summary.periodOrders}
                  previous={summary.previousPeriodOrders}
                />
              }
              icon={<ShoppingCartOutlined />}
              iconBg="rgba(2, 132, 199, 0.12)"
              iconColor="#0284c7"
              onClick={() => navigate('/orders')}
            />
          </Col>

          <Col xs={24} sm={12} xl={8}>
            <ExecutiveKpiCard
              title="Food Rescued & Climate Impact"
              value={`${summary.rescuedProduceKg.toFixed(1)} kg`}
              subtitle={
                <span>
                  <strong>{summary.estimatedCo2SavedKg.toFixed(1)} kg CO₂e</strong> saved •{' '}
                  {formatCompactLkr(summary.buyerDiscountSavingsLkr)} buyer savings
                </span>
              }
              badge={<Tag color="green" style={{ margin: 0 }}>Sustainability KPI</Tag>}
              icon={<EnvironmentOutlined />}
              iconBg="rgba(22, 163, 74, 0.16)"
              iconColor="#15803d"
              highlightBorder="#16a34a"
              onClick={() => navigate('/community-intelligence/demand')}
            />
          </Col>

          <Col xs={24} sm={12} xl={8}>
            <ExecutiveKpiCard
              title="Approved Stores & Online Fleet"
              value={`${summary.totalApprovedStores} Stores • ${summary.onlineDrivers} Online`}
              subtitle={`${summary.totalUsers} users (${summary.suspendedUsers} suspended) • ${summary.totalApprovedDrivers} approved drivers`}
              icon={<ShopOutlined />}
              iconBg="rgba(13, 148, 136, 0.12)"
              iconColor="#0d9488"
              onClick={() => navigate('/sellers')}
            />
          </Col>

          <Col xs={24} sm={12} xl={8}>
            <ExecutiveKpiCard
              title="True Live Inventory"
              value={`${summary.publishedListings} Active`}
              subtitle={`${summary.nearExpiryListings} near-expiry rescue deals • ${summary.outOfStockListings} out of stock`}
              badge={
                summary.nearExpiryListings > 0 ? (
                  <Tag color="warning" style={{ margin: 0 }}>
                    {summary.nearExpiryListings} Rescue Deals
                  </Tag>
                ) : undefined
              }
              icon={<AppstoreOutlined />}
              iconBg="rgba(217, 119, 6, 0.12)"
              iconColor="#d97706"
              onClick={() => navigate('/produce')}
            />
          </Col>

          <Col xs={24} sm={12} xl={8}>
            <ExecutiveKpiCard
              title="Needs-Attention Triage Queue"
              value={String(needsAttentionCount)}
              subtitle={`${summary.disputedOrders} disputes • ${summary.pendingStores + summary.pendingDrivers} KYC • ${summary.urgentSupportTickets} urgent tickets`}
              badge={
                needsAttentionCount > 0 ? (
                  <Tag color="error" style={{ margin: 0 }}>
                    Action Needed
                  </Tag>
                ) : (
                  <Tag color="success" style={{ margin: 0 }}>
                    Queue Clear
                  </Tag>
                )
              }
              icon={<AlertOutlined />}
              iconBg={
                needsAttentionCount > 0
                  ? 'rgba(220, 38, 38, 0.12)'
                  : 'rgba(22, 163, 74, 0.12)'
              }
              iconColor={needsAttentionCount > 0 ? '#dc2626' : '#16a34a'}
              highlightBorder={needsAttentionCount > 0 ? '#dc2626' : undefined}
              onClick={() =>
                navigate(
                  summary.disputedOrders > 0
                    ? '/orders?tab=disputed'
                    : summary.pendingStores > 0
                      ? '/sellers?status=Pending'
                      : '/support-tickets',
                )
              }
            />
          </Col>
        </Row>
      )}

      {/* Middle Row: Primary Interactive Charts */}
      <Row gutter={[16, 16]} style={{ marginBottom: 18 }}>
        {/* Left: Period Trend Chart */}
        <Col xs={24} lg={15}>
          <Card
            title={
              <div>
                <Typography.Text strong style={{ fontSize: 15 }}>
                  {windowDays}-Day Marketplace Performance Trend
                </Typography.Text>
                <br />
                <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                  Daily GMV revenue, order throughput & rescued surplus produce weight
                </Typography.Text>
              </div>
            }
            extra={
              <Segmented<TrendMetric>
                size="small"
                value={trendMetric}
                onChange={setTrendMetric}
                options={[
                  { label: 'Revenue (LKR)', value: 'revenue' },
                  { label: 'Orders', value: 'orders' },
                  { label: 'Rescued (kg)', value: 'rescued' },
                ]}
              />
            }
          >
            {summaryQuery.isLoading ? (
              <Skeleton active paragraph={{ rows: 7 }} />
            ) : trendChartData.length === 0 ? (
              <Empty description="No daily trend records available for this window" />
            ) : trendMetric === 'orders' ? (
              <Column
                data={ordersComparisonData}
                xField="date"
                yField="count"
                colorField="type"
                group
                height={290}
                theme={chartTheme}
                scale={{ color: { range: ['#0284c7', '#16a34a'] } }}
                legend={{ color: { position: 'top' } }}
              />
            ) : (
              <Area
                data={trendChartData}
                xField="date"
                yField="value"
                height={290}
                theme={chartTheme}
                style={{
                  fill:
                    trendMetric === 'rescued'
                      ? 'linear-gradient(-90deg, rgba(22,163,74,0.04) 0%, rgba(22,163,74,0.38) 100%)'
                      : 'linear-gradient(-90deg, rgba(22,101,52,0.04) 0%, rgba(22,101,52,0.38) 100%)',
                }}
                line={{
                  style: {
                    stroke: trendMetric === 'rescued' ? '#16a34a' : '#166534',
                    strokeWidth: 2.5,
                  },
                }}
              />
            )}
          </Card>
        </Col>

        {/* Right: True Inventory Health Breakdown */}
        <Col xs={24} lg={9}>
          <Card
            title={
              <div>
                <Typography.Text strong style={{ fontSize: 15 }}>
                  True Inventory Health Breakdown
                </Typography.Text>
                <br />
                <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                  All {totalInventoryListings} catalog listings across visibility & expiry states
                </Typography.Text>
              </div>
            }
            extra={
              <Button type="link" size="small" onClick={() => navigate('/produce')}>
                Inspect Catalog
              </Button>
            }
          >
            {summaryQuery.isLoading ? (
              <Skeleton active paragraph={{ rows: 7 }} />
            ) : nonZeroInventoryBreakdown.length === 0 ? (
              <Empty description="No produce listings in catalog yet" />
            ) : (
              <>
                <Pie
                  data={nonZeroInventoryBreakdown}
                  angleField="count"
                  colorField="category"
                  radius={0.86}
                  innerRadius={0.58}
                  height={220}
                  theme={chartTheme}
                  scale={{
                    color: {
                      range: nonZeroInventoryBreakdown.map((d) => d.color),
                    },
                  }}
                  legend={{ color: { position: 'bottom', itemMarker: 'circle' } }}
                  label={{
                    text: 'count',
                    style: { fontWeight: 700 },
                  }}
                />
                <Row gutter={[8, 8]} style={{ marginTop: 8 }}>
                  {inventoryBreakdown.map((bucket) => (
                    <Col span={12} key={bucket.category}>
                      <div
                        style={{
                          display: 'flex',
                          justifyContent: 'space-between',
                          alignItems: 'center',
                          padding: '4px 8px',
                          borderRadius: 6,
                          background: 'var(--color-bg-subtle)',
                          fontSize: 12,
                        }}
                      >
                        <Space size={6}>
                          <span
                            style={{
                              width: 8,
                              height: 8,
                              borderRadius: '50%',
                              background: bucket.color,
                              display: 'inline-block',
                            }}
                          />
                          <span>{bucket.category}</span>
                        </Space>
                        <strong className="tabular-nums">{bucket.count}</strong>
                      </div>
                    </Col>
                  ))}
                </Row>
              </>
            )}
          </Card>
        </Col>
      </Row>

      {/* Actionable Governance Triage Strip */}
      {summary && (
        <Card
          title={
            <Space>
              <CheckCircleOutlined style={{ color: '#16a34a' }} />
              <Typography.Text strong>Actionable Governance & Operations Triage</Typography.Text>
            </Space>
          }
          style={{ marginBottom: 18 }}
        >
          <Row gutter={[12, 12]}>
            <Col xs={24} sm={12} lg={6}>
              <div
                className="farmer-stat-card"
                style={{
                  borderLeft: '4px solid #dc2626',
                  cursor: 'pointer',
                }}
                onClick={() => navigate('/orders?tab=disputed')}
              >
                <Space style={{ justifyContent: 'space-between', width: '100%' }}>
                  <Space size={6}>
                    <AlertOutlined style={{ color: '#dc2626' }} />
                    <Typography.Text strong style={{ fontSize: 13 }}>
                      Order Disputes
                    </Typography.Text>
                  </Space>
                  <ArrowRightOutlined style={{ fontSize: 12, color: 'var(--color-text-muted)' }} />
                </Space>
                <Typography.Title level={3} className="tabular-nums" style={{ margin: '4px 0 0' }}>
                  {summary.disputedOrders}
                </Typography.Title>
                <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                  +{summary.driverUnavailableOrders} orders missing driver
                </Typography.Text>
              </div>
            </Col>

            <Col xs={24} sm={12} lg={6}>
              <div
                className="farmer-stat-card"
                style={{
                  borderLeft: '4px solid #d97706',
                  cursor: 'pointer',
                }}
                onClick={() => navigate('/sellers?status=Pending')}
              >
                <Space style={{ justifyContent: 'space-between', width: '100%' }}>
                  <Space size={6}>
                    <ShopOutlined style={{ color: '#d97706' }} />
                    <Typography.Text strong style={{ fontSize: 13 }}>
                      Seller Store KYC
                    </Typography.Text>
                  </Space>
                  <ArrowRightOutlined style={{ fontSize: 12, color: 'var(--color-text-muted)' }} />
                </Space>
                <Typography.Title level={3} className="tabular-nums" style={{ margin: '4px 0 0' }}>
                  {summary.pendingStores}
                </Typography.Title>
                <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                  {summary.totalApprovedStores} approved • {summary.rejectedStores} rejected
                </Typography.Text>
              </div>
            </Col>

            <Col xs={24} sm={12} lg={6}>
              <div
                className="farmer-stat-card"
                style={{
                  borderLeft: '4px solid #0284c7',
                  cursor: 'pointer',
                }}
                onClick={() => navigate('/drivers?status=Pending')}
              >
                <Space style={{ justifyContent: 'space-between', width: '100%' }}>
                  <Space size={6}>
                    <CarOutlined style={{ color: '#0284c7' }} />
                    <Typography.Text strong style={{ fontSize: 13 }}>
                      Driver NIC KYC
                    </Typography.Text>
                  </Space>
                  <ArrowRightOutlined style={{ fontSize: 12, color: 'var(--color-text-muted)' }} />
                </Space>
                <Typography.Title level={3} className="tabular-nums" style={{ margin: '4px 0 0' }}>
                  {summary.pendingDrivers}
                </Typography.Title>
                <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                  {summary.onlineDrivers} online of {summary.totalApprovedDrivers} approved
                </Typography.Text>
              </div>
            </Col>

            <Col xs={24} sm={12} lg={6}>
              <div
                className="farmer-stat-card"
                style={{
                  borderLeft: '4px solid #7c3aed',
                  cursor: 'pointer',
                }}
                onClick={() => navigate('/support-tickets')}
              >
                <Space style={{ justifyContent: 'space-between', width: '100%' }}>
                  <Space size={6}>
                    <ExclamationCircleOutlined style={{ color: '#7c3aed' }} />
                    <Typography.Text strong style={{ fontSize: 13 }}>
                      Support Desk
                    </Typography.Text>
                  </Space>
                  <ArrowRightOutlined style={{ fontSize: 12, color: 'var(--color-text-muted)' }} />
                </Space>
                <Typography.Title level={3} className="tabular-nums" style={{ margin: '4px 0 0' }}>
                  {summary.openSupportTickets}
                </Typography.Title>
                <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                  {summary.urgentSupportTickets} marked Urgent priority
                </Typography.Text>
              </div>
            </Col>
          </Row>
        </Card>
      )}

      {/* Bottom Row: Latest Marketplace Orders */}
      <Card
        title={<Typography.Text strong>Recent Marketplace Orders</Typography.Text>}
        extra={
          <Button type="link" size="small" onClick={() => navigate('/orders')}>
            Open Orders & Disputes Console
          </Button>
        }
      >
        <Table<AdminOrder>
          rowKey={(o) => o.id}
          size="small"
          loading={recentOrdersQuery.isLoading}
          dataSource={recentOrders}
          pagination={false}
          scroll={{ x: 'max-content' }}
          rowClassName="clickable-row"
          onRow={(o) => ({
            onClick: () => navigate(`/orders?search=${o.id}`),
          })}
          locale={{ emptyText: 'No orders recorded yet.' }}
          columns={[
            {
              title: 'Order ID',
              dataIndex: 'id',
              render: (id: string) => (
                <Typography.Text code style={{ fontSize: 12 }}>
                  #{id.slice(0, 8)}
                </Typography.Text>
              ),
            },
            {
              title: 'Buyer',
              dataIndex: 'buyerName',
              render: (v: string) => v || 'Buyer',
            },
            {
              title: 'Seller Store',
              dataIndex: 'sellerStoreName',
              render: (v: string) => v || '-',
            },
            {
              title: 'Fulfillment',
              dataIndex: 'fulfillmentType',
              render: (v: string) => (
                <Tag color={v === 'Delivery' ? 'blue' : 'purple'}>{v}</Tag>
              ),
            },
            {
              title: 'Total',
              dataIndex: 'totalAmount',
              render: (v: number) => (
                <Typography.Text strong className="tabular-nums">
                  {formatLkr(v)}
                </Typography.Text>
              ),
            },
            {
              title: 'Status',
              render: (_, o) => (
                <Space size={4}>
                  <Tag
                    color={
                      o.status === 'Completed' || o.status === 'Delivered' || o.status === 'PickedUp'
                        ? 'success'
                        : o.status === 'Cancelled' || o.status === 'Rejected'
                          ? 'error'
                          : 'processing'
                    }
                  >
                    {o.status}
                  </Tag>
                  {o.requiresAdminReview && <Tag color="error">Disputed</Tag>}
                </Space>
              ),
            },
            {
              title: 'Created',
              dataIndex: 'createdAt',
              render: (v: string) => new Date(v).toLocaleString(),
            },
          ]}
        />
      </Card>
    </div>
  )
}
