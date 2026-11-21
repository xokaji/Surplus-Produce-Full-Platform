import {
  AppstoreOutlined,
  ArrowDownOutlined,
  ArrowUpOutlined,
  DollarCircleOutlined,
  EnvironmentOutlined,
  ReloadOutlined,
  RightOutlined,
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
import type { EChartsCoreOption } from 'echarts/core'
import { useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { getDashboardSummary } from '../api/admin'
import { getAdminOrders } from '../api/orders'
import type { AdminOrder } from '../api/types'
import { useAuth } from '../auth/AuthContext'
import { EChart, useChartThemeTokens } from '../components/EChart'

type DaysFilter = 7 | 14 | 30 | 90
type TrendMetric = 'revenue' | 'orders' | 'rescued'

function formatLkr(value: number): string {
  return `LKR ${Number(value || 0).toLocaleString('en-LK', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  })}`
}

function formatCompactLkr(value: number): string {
  if (value >= 1_000_000) return `LKR ${(value / 1_000_000).toFixed(2)}M`
  if (value >= 100_000) return `LKR ${(value / 1_000).toFixed(1)}K`
  return `LKR ${Number(value || 0).toLocaleString('en-LK', {
    minimumFractionDigits: 0,
    maximumFractionDigits: 0,
  })}`
}

function formatShortDate(isoDate: string): string {
  const parsed = Date.parse(isoDate)
  if (Number.isNaN(parsed)) {
    return isoDate.length >= 10 ? isoDate.slice(5) : isoDate
  }
  return new Intl.DateTimeFormat('en-US', {
    month: 'short',
    day: 'numeric',
  }).format(parsed)
}

function DeltaPill({ current, previous }: { current: number; previous: number }) {
  if (previous <= 0) {
    return (
      <Tag style={{ margin: 0, fontSize: 11 }}>
        {current > 0 ? 'New' : '—'}
      </Tag>
    )
  }
  const delta = ((current - previous) / previous) * 100
  const isPositive = delta >= 0
  return (
    <Tag
      color={isPositive ? 'success' : 'error'}
      icon={isPositive ? <ArrowUpOutlined /> : <ArrowDownOutlined />}
      style={{ margin: 0, fontSize: 11, fontWeight: 600 }}
    >
      {isPositive ? '+' : ''}
      {delta.toFixed(1)}%
    </Tag>
  )
}

interface KpiMetricCardProps {
  title: string
  value: string
  badge?: React.ReactNode
  icon: React.ReactNode
  iconBg: string
  iconColor: string
  highlightColor?: string
  onClick?: () => void
}

function KpiMetricCard({
  title,
  value,
  badge,
  icon,
  iconBg,
  iconColor,
  highlightColor,
  onClick,
}: KpiMetricCardProps) {
  return (
    <Card
      className="metric-card animate-fadeInUp"
      hoverable={Boolean(onClick)}
      onClick={onClick}
      style={highlightColor ? { borderTop: `3px solid ${highlightColor}` } : undefined}
      styles={{ body: { padding: '18px 20px' } }}
    >
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          marginBottom: 10,
        }}
      >
        <Typography.Text
          style={{
            color: 'var(--color-text-muted)',
            fontSize: 11,
            fontWeight: 700,
            textTransform: 'uppercase',
            letterSpacing: '0.06em',
          }}
        >
          {title}
        </Typography.Text>
        <div
          className="metric-icon-pill"
          style={{ width: 34, height: 34, fontSize: 16, background: iconBg, color: iconColor }}
        >
          {icon}
        </div>
      </div>

      <div
        style={{
          display: 'flex',
          alignItems: 'baseline',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: 8,
        }}
      >
        <Typography.Title
          level={3}
          className="tabular-nums"
          style={{
            margin: 0,
            fontWeight: 800,
            fontSize: 24,
            color: 'var(--color-text)',
            lineHeight: 1.15,
          }}
        >
          {value}
        </Typography.Title>
        {badge}
      </div>
    </Card>
  )
}

export function DashboardPage() {
  const { idToken } = useAuth()
  const navigate = useNavigate()
  const tokens = useChartThemeTokens()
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
      summary.disputedOrders +
      summary.pendingStores +
      summary.pendingDrivers +
      summary.urgentSupportTickets
    )
  }, [summary])

  const inventoryBreakdown = useMemo(() => {
    if (!summary) return []
    const regularPublished = Math.max(0, summary.publishedListings - summary.nearExpiryListings)
    return [
      { name: 'Active', value: regularPublished, color: '#16a34a' },
      { name: 'Near-Expiry', value: summary.nearExpiryListings, color: '#f59e0b' },
      { name: 'Out of Stock', value: summary.outOfStockListings, color: '#dc2626' },
      { name: 'Draft', value: summary.draftListings, color: '#0284c7' },
      { name: 'Expired', value: summary.expiredListings, color: '#9333ea' },
      { name: 'Unpublished', value: summary.unpublishedListings, color: '#64748b' },
    ]
  }, [summary])

  const totalInventoryListings = useMemo(
    () => inventoryBreakdown.reduce((acc, item) => acc + item.value, 0),
    [inventoryBreakdown],
  )

  const nonZeroInventoryBreakdown = useMemo(
    () => inventoryBreakdown.filter((item) => item.value > 0),
    [inventoryBreakdown],
  )

  const trendOption = useMemo<EChartsCoreOption>(() => {
    const points = summary?.dailyTrends ?? []
    const labels = points.map((pt) => formatShortDate(pt.date))

    const commonTooltip = {
      trigger: 'axis' as const,
      backgroundColor: tokens.tooltipBg,
      borderColor: tokens.tooltipBorder,
      borderWidth: 1,
      textStyle: { color: tokens.tooltipText, fontSize: 12 },
      axisPointer: {
        type: trendMetric === 'orders' ? ('shadow' as const) : ('line' as const),
      },
    }

    const commonGrid = { top: 28, right: 16, bottom: 26, left: 48, containLabel: false }

    if (trendMetric === 'orders') {
      return {
        grid: { ...commonGrid, top: 36 },
        tooltip: commonTooltip,
        legend: {
          top: 0,
          right: 4,
          textStyle: { color: tokens.muted, fontSize: 12 },
          itemWidth: 10,
          itemHeight: 10,
        },
        xAxis: {
          type: 'category',
          data: labels,
          axisLine: { lineStyle: { color: tokens.border } },
          axisLabel: { color: tokens.muted, fontSize: 11 },
          axisTick: { show: false },
        },
        yAxis: {
          type: 'value',
          minInterval: 1,
          splitLine: { lineStyle: { color: tokens.border, type: 'dashed' } },
          axisLabel: { color: tokens.muted, fontSize: 11 },
        },
        series: [
          {
            name: 'Total Orders',
            type: 'bar',
            barMaxWidth: 16,
            itemStyle: { color: '#0284c7', borderRadius: [5, 5, 0, 0] },
            data: points.map((p) => p.orders),
          },
          {
            name: 'Completed',
            type: 'bar',
            barMaxWidth: 16,
            itemStyle: { color: '#16a34a', borderRadius: [5, 5, 0, 0] },
            data: points.map((p) => p.completedOrders),
          },
        ],
      }
    }

    const isRevenue = trendMetric === 'revenue'
    const strokeColor = isRevenue ? '#166534' : '#16a34a'
    const activeStroke = tokens.isDark ? '#22c55e' : strokeColor
    const values = points.map((p) =>
      isRevenue ? Number(p.revenueLkr ?? 0) : Number(Number(p.rescuedKg ?? 0).toFixed(2)),
    )

    return {
      grid: commonGrid,
      tooltip: {
        ...commonTooltip,
        valueFormatter: (val: unknown) =>
          isRevenue
            ? `LKR ${Number(val ?? 0).toLocaleString('en-LK')}`
            : `${Number(val ?? 0).toFixed(1)} kg`,
      },
      xAxis: {
        type: 'category',
        boundaryGap: false,
        data: labels,
        axisLine: { lineStyle: { color: tokens.border } },
        axisLabel: { color: tokens.muted, fontSize: 11 },
        axisTick: { show: false },
      },
      yAxis: {
        type: 'value',
        splitLine: { lineStyle: { color: tokens.border, type: 'dashed' } },
        axisLabel: {
          color: tokens.muted,
          fontSize: 11,
          formatter: (val: number) =>
            isRevenue && val >= 1000 ? `${(val / 1000).toFixed(0)}k` : String(val),
        },
      },
      series: [
        {
          name: isRevenue ? 'Revenue' : 'Rescued kg',
          type: 'line',
          smooth: 0.35,
          showSymbol: false,
          symbolSize: 7,
          lineStyle: { color: activeStroke, width: 2.5 },
          itemStyle: { color: activeStroke },
          areaStyle: {
            color: {
              type: 'linear',
              x: 0,
              y: 0,
              x2: 0,
              y2: 1,
              colorStops: [
                {
                  offset: 0,
                  color: tokens.isDark ? 'rgba(34, 197, 94, 0.36)' : 'rgba(22, 163, 74, 0.28)',
                },
                {
                  offset: 1,
                  color: tokens.isDark ? 'rgba(34, 197, 94, 0.02)' : 'rgba(22, 163, 74, 0.01)',
                },
              ],
            },
          },
          data: values,
        },
      ],
    }
  }, [summary?.dailyTrends, trendMetric, tokens])

  const catalogDonutOption = useMemo<EChartsCoreOption>(() => {
    return {
      tooltip: {
        trigger: 'item',
        backgroundColor: tokens.tooltipBg,
        borderColor: tokens.tooltipBorder,
        borderWidth: 1,
        textStyle: { color: tokens.tooltipText, fontSize: 12 },
        formatter: '{b}: <strong>{c}</strong> ({d}%)',
      },
      title: {
        text: String(totalInventoryListings),
        subtext: 'Listings',
        left: 'center',
        top: '37%',
        itemGap: 2,
        textStyle: {
          fontSize: 22,
          fontWeight: 800,
          color: tokens.text,
          fontFamily: 'Outfit, Inter, sans-serif',
        },
        subtextStyle: {
          fontSize: 11,
          fontWeight: 600,
          color: tokens.muted,
          fontFamily: 'Inter, sans-serif',
        },
      },
      series: [
        {
          name: 'Catalog Health',
          type: 'pie',
          radius: ['62%', '84%'],
          center: ['50%', '50%'],
          padAngle: 3,
          itemStyle: {
            borderRadius: 6,
            borderColor: tokens.surface,
            borderWidth: 2,
          },
          label: { show: false },
          emphasis: {
            scale: true,
            scaleSize: 4,
          },
          data: nonZeroInventoryBreakdown.map((d) => ({
            name: d.name,
            value: d.value,
            itemStyle: { color: d.color },
          })),
        },
      ],
    }
  }, [nonZeroInventoryBreakdown, totalInventoryListings, tokens])

  const actionQueueItems = useMemo(() => {
    if (!summary) return []
    return [
      {
        key: 'disputes',
        label: 'Order Disputes',
        count: summary.disputedOrders,
        dotColor: '#dc2626',
        tagColor: summary.disputedOrders > 0 ? 'error' : 'default',
        path: '/orders?tab=disputed',
      },
      {
        key: 'seller-kyc',
        label: 'Seller Store KYC',
        count: summary.pendingStores,
        dotColor: '#d97706',
        tagColor: summary.pendingStores > 0 ? 'warning' : 'default',
        path: '/sellers?status=Pending',
      },
      {
        key: 'driver-kyc',
        label: 'Driver NIC KYC',
        count: summary.pendingDrivers,
        dotColor: '#0284c7',
        tagColor: summary.pendingDrivers > 0 ? 'processing' : 'default',
        path: '/drivers?status=Pending',
      },
      {
        key: 'support',
        label: 'Support Desk',
        count: summary.openSupportTickets,
        dotColor: '#7c3aed',
        tagColor: summary.urgentSupportTickets > 0 ? 'error' : summary.openSupportTickets > 0 ? 'purple' : 'default',
        path: '/support-tickets',
      },
    ]
  }, [summary])

  return (
    <div>
      {/* Crisp Header Toolbar */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: 12,
          marginBottom: 18,
        }}
      >
        <Space size={10} align="center">
          <Typography.Title
            level={3}
            style={{ margin: 0, fontWeight: 800, color: 'var(--color-text)' }}
          >
            Executive Dashboard
          </Typography.Title>
          <Tag
            color="green"
            style={{
              margin: 0,
              borderRadius: 999,
              fontWeight: 600,
              fontSize: 11,
              paddingInline: 9,
            }}
          >
            Live
          </Tag>
        </Space>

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
          message="Failed to load executive dashboard"
          description={
            summaryQuery.error instanceof Error
              ? summaryQuery.error.message
              : 'Check network or backend connectivity.'
          }
          action={
            <Button size="small" danger onClick={() => void summaryQuery.refetch()}>
              Retry
            </Button>
          }
        />
      )}

      {/* Top Row: 4 Streamlined KPI Cards */}
      {summaryQuery.isLoading || !summary ? (
        <Row gutter={[16, 16]} style={{ marginBottom: 18 }}>
          {Array.from({ length: 4 }).map((_, idx) => (
            <Col xs={24} sm={12} xl={6} key={idx}>
              <Card>
                <Skeleton active paragraph={{ rows: 1 }} />
              </Card>
            </Col>
          ))}
        </Row>
      ) : (
        <Row gutter={[16, 16]} style={{ marginBottom: 18 }}>
          <Col xs={24} sm={12} xl={6}>
            <KpiMetricCard
              title={`${windowDays}d GMV Revenue`}
              value={formatCompactLkr(summary.periodGmvLkr)}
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

          <Col xs={24} sm={12} xl={6}>
            <KpiMetricCard
              title={`${windowDays}d Orders`}
              value={summary.periodOrders.toLocaleString()}
              badge={
                <Tag color="blue" style={{ margin: 0, fontSize: 11, fontWeight: 600 }}>
                  {completionRate.toFixed(1)}% completed
                </Tag>
              }
              icon={<ShoppingCartOutlined />}
              iconBg="rgba(2, 132, 199, 0.12)"
              iconColor="#0284c7"
              onClick={() => navigate('/orders')}
            />
          </Col>

          <Col xs={24} sm={12} xl={6}>
            <KpiMetricCard
              title={`${windowDays}d Produce Rescued`}
              value={`${summary.rescuedProduceKg.toFixed(1)} kg`}
              badge={
                <Tag color="green" style={{ margin: 0, fontSize: 11, fontWeight: 600 }}>
                  {summary.estimatedCo2SavedKg.toFixed(1)} kg CO₂e
                </Tag>
              }
              icon={<EnvironmentOutlined />}
              iconBg="rgba(22, 163, 74, 0.15)"
              iconColor="#15803d"
              highlightColor="#16a34a"
              onClick={() => navigate('/community-intelligence/demand')}
            />
          </Col>

          <Col xs={24} sm={12} xl={6}>
            <KpiMetricCard
              title="Active Network"
              value={`${summary.totalApprovedStores} Stores`}
              badge={
                <Tag color="cyan" style={{ margin: 0, fontSize: 11, fontWeight: 600 }}>
                  {summary.onlineDrivers} Online Drivers
                </Tag>
              }
              icon={<ShopOutlined />}
              iconBg="rgba(13, 148, 136, 0.12)"
              iconColor="#0d9488"
              onClick={() => navigate('/sellers')}
            />
          </Col>
        </Row>
      )}

      {/* Middle Row: Apache ECharts Analytics */}
      <Row gutter={[16, 16]} style={{ marginBottom: 18 }}>
        <Col xs={24} lg={16}>
          <Card
            title={<Typography.Text strong>Performance Trend</Typography.Text>}
            extra={
              <Segmented<TrendMetric>
                size="small"
                value={trendMetric}
                onChange={setTrendMetric}
                options={[
                  { label: 'Revenue', value: 'revenue' },
                  { label: 'Orders', value: 'orders' },
                  { label: 'Rescued kg', value: 'rescued' },
                ]}
              />
            }
          >
            {summaryQuery.isLoading ? (
              <Skeleton active paragraph={{ rows: 7 }} />
            ) : (summary?.dailyTrends ?? []).length === 0 ? (
              <Empty description="No trend data" />
            ) : (
              <EChart option={trendOption} height={275} />
            )}
          </Card>
        </Col>

        <Col xs={24} lg={8}>
          <Card
            title={
              <Space size={6}>
                <AppstoreOutlined style={{ color: 'var(--color-primary)' }} />
                <Typography.Text strong>Catalog Health</Typography.Text>
              </Space>
            }
            extra={
              <Button type="link" size="small" onClick={() => navigate('/produce')}>
                Open Catalog
              </Button>
            }
          >
            {summaryQuery.isLoading ? (
              <Skeleton active paragraph={{ rows: 7 }} />
            ) : nonZeroInventoryBreakdown.length === 0 ? (
              <Empty description="No catalog listings" />
            ) : (
              <>
                <EChart option={catalogDonutOption} height={192} />
                <Row gutter={[8, 8]} style={{ marginTop: 8 }}>
                  {inventoryBreakdown.map((bucket) => (
                    <Col span={12} key={bucket.name}>
                      <div
                        style={{
                          display: 'flex',
                          justifyContent: 'space-between',
                          alignItems: 'center',
                          padding: '5px 9px',
                          borderRadius: 7,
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
                          <span>{bucket.name}</span>
                        </Space>
                        <strong className="tabular-nums">{bucket.value}</strong>
                      </div>
                    </Col>
                  ))}
                </Row>
              </>
            )}
          </Card>
        </Col>
      </Row>

      {/* Bottom Row: Compact Action Queue + Recent Orders */}
      <Row gutter={[16, 16]}>
        <Col xs={24} lg={8}>
          <Card
            title={<Typography.Text strong>Action Queue</Typography.Text>}
            extra={
              <Tag color={needsAttentionCount > 0 ? 'warning' : 'success'} style={{ margin: 0 }}>
                {needsAttentionCount > 0 ? `${needsAttentionCount} Pending` : 'All Clear'}
              </Tag>
            }
          >
            {summaryQuery.isLoading || !summary ? (
              <Skeleton active paragraph={{ rows: 4 }} />
            ) : (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
                {actionQueueItems.map((item) => (
                  <div
                    key={item.key}
                    className="farmer-stat-card"
                    style={{
                      padding: '10px 12px',
                      cursor: 'pointer',
                      flexDirection: 'row',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                    }}
                    onClick={() => navigate(item.path)}
                  >
                    <Space size={10}>
                      <span
                        style={{
                          width: 8,
                          height: 8,
                          borderRadius: '50%',
                          background: item.dotColor,
                          display: 'inline-block',
                        }}
                      />
                      <Typography.Text strong style={{ fontSize: 13 }}>
                        {item.label}
                      </Typography.Text>
                    </Space>
                    <Space size={6}>
                      <Tag color={item.tagColor} style={{ margin: 0 }}>
                        {item.count}
                      </Tag>
                      <RightOutlined style={{ fontSize: 11, color: 'var(--color-text-muted)' }} />
                    </Space>
                  </div>
                ))}
              </div>
            )}
          </Card>
        </Col>

        <Col xs={24} lg={16}>
          <Card
            title={<Typography.Text strong>Recent Orders</Typography.Text>}
            extra={
              <Button type="link" size="small" onClick={() => navigate('/orders')}>
                All Orders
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
              locale={{ emptyText: 'No orders recorded' }}
              columns={[
                {
                  title: 'Order',
                  dataIndex: 'id',
                  render: (id: string) => (
                    <Typography.Text code style={{ fontSize: 12 }}>
                      #{id.slice(0, 8)}
                    </Typography.Text>
                  ),
                },
                {
                  title: 'Store',
                  dataIndex: 'sellerStoreName',
                  render: (v: string) => v || '—',
                },
                {
                  title: 'Channel',
                  dataIndex: 'fulfillmentType',
                  render: (v: string) => (
                    <Tag color={v === 'Delivery' ? 'blue' : 'purple'}>{v}</Tag>
                  ),
                },
                {
                  title: 'Total',
                  dataIndex: 'totalAmount',
                  align: 'right',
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
              ]}
            />
          </Card>
        </Col>
      </Row>
    </div>
  )
}
