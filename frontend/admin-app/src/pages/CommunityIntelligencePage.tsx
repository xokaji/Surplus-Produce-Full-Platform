import {
  CarOutlined,
  DownloadOutlined,
  FilePdfOutlined,
  ReloadOutlined,
  ShopOutlined,
  ShoppingCartOutlined,
  TeamOutlined,
  WarningOutlined,
} from '@ant-design/icons'
import { useQuery } from '@tanstack/react-query'
import {
  Alert,
  Button,
  Card,
  Col,
  Empty,
  Input,
  Row,
  Segmented,
  Select,
  Skeleton,
  Space,
  Table,
  Tag,
  Typography,
} from 'antd'
import type { ColumnsType } from 'antd/es/table'
import type { EChartsCoreOption } from 'echarts/core'
import { useEffect, useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { getCommunityAnalytics } from '../api/analytics'
import type {
  AreaActivity,
  CommunityAnalytics,
  DeliveryActivity,
  DemandInsight,
  ProductionRecommendation,
  SellerActivity,
  SellerSurplus,
  SupplyGap,
} from '../api/analytics'
import { useAuth } from '../auth/AuthContext'
import { EChart, useChartThemeTokens, type ChartThemeTokens } from '../components/EChart'
import { exportCsv } from '../utils/exportCsv'

type DaysFilter = 7 | 30 | 90

type CommunitySection =
  | 'demand'
  | 'supply-gaps'
  | 'areas'
  | 'sellers'
  | 'delivery'

const SECTION_TABS: { label: string; value: CommunitySection; path: string }[] = [
  { label: 'Demand', value: 'demand', path: '/community-intelligence/demand' },
  { label: 'Supply Gaps & AI', value: 'supply-gaps', path: '/community-intelligence/supply-gaps' },
  { label: 'Areas', value: 'areas', path: '/community-intelligence/areas' },
  { label: 'Sellers', value: 'sellers', path: '/community-intelligence/sellers' },
  { label: 'Delivery', value: 'delivery', path: '/community-intelligence/delivery' },
]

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
    maximumFractionDigits: 0,
  })}`
}

function priorityColor(priority: string): string {
  switch (priority) {
    case 'Critical':
      return 'red'
    case 'High':
      return 'volcano'
    case 'Watch':
      return 'gold'
    case 'Balanced':
      return 'green'
    default:
      return 'default'
  }
}

function recommendationColor(recommendation: string): string {
  switch (recommendation) {
    case 'Reallocate Surplus':
      return 'green'
    case 'Urgent Restock':
      return 'red'
    case 'Onboard Store':
      return 'gold'
    default:
      return 'blue'
  }
}

type KpiItem = {
  key: string
  label: string
  value: string
  badge?: React.ReactNode
  valueColor?: string
  icon?: React.ReactNode
  iconBg?: string
  iconColor?: string
}

function buildSectionKpis(section: CommunitySection, data?: CommunityAnalytics): KpiItem[] {
  if (!data) return []

  if (section === 'demand') {
    return [
      {
        key: 'orders',
        label: 'Orders',
        value: data.totalOrders.toLocaleString(),
        icon: <ShoppingCartOutlined />,
        iconBg: 'rgba(2, 132, 199, 0.12)',
        iconColor: '#0284c7',
      },
      {
        key: 'buyers',
        label: 'Active Buyers',
        value: data.activeBuyers.toLocaleString(),
        icon: <TeamOutlined />,
        iconBg: 'rgba(22, 163, 74, 0.12)',
        iconColor: '#16a34a',
      },
      {
        key: 'stores',
        label: 'Active Stores',
        value: data.activeSellerStores.toLocaleString(),
        icon: <ShopOutlined />,
        iconBg: 'rgba(13, 148, 136, 0.12)',
        iconColor: '#0d9488',
      },
      {
        key: 'value',
        label: 'Order Value',
        value: formatCompactLkr(data.orderValue),
        iconBg: 'rgba(22, 101, 52, 0.12)',
        iconColor: '#166534',
      },
    ]
  }

  if (section === 'supply-gaps') {
    const gaps = data.supplyGaps
    const totalShortage = gaps.reduce((sum, g) => sum + g.gapScore, 0)
    const reallocatableCount = data.productionRecommendations.filter(
      (r) => r.recommendation === 'Reallocate Surplus',
    ).length
    const avgSellers =
      gaps.length > 0
        ? gaps.reduce((sum, g) => sum + g.sellerCount, 0) / gaps.length
        : 0

    return [
      {
        key: 'gaps',
        label: 'Active Gaps',
        value: String(gaps.length),
        badge:
          gaps.length > 0 ? (
            <Tag color="red" style={{ margin: 0, fontSize: 11 }}>
              Tracked
            </Tag>
          ) : undefined,
      },
      {
        key: 'deficit',
        label: 'Net Deficit',
        value: `${totalShortage.toFixed(1)} units`,
        valueColor: totalShortage > 0 ? '#dc2626' : undefined,
      },
      {
        key: 'reallocatable',
        label: 'Reallocatable',
        value: String(reallocatableCount),
        badge:
          reallocatableCount > 0 ? (
            <Tag color="green" style={{ margin: 0, fontSize: 11 }}>
              Surplus Match
            </Tag>
          ) : undefined,
      },
      {
        key: 'sellers-per-gap',
        label: 'Avg Sellers / Gap',
        value: avgSellers.toFixed(1),
      },
    ]
  }

  if (section === 'areas') {
    const areas = data.areaActivity
    const totalOrders = areas.reduce((s, r) => s + r.orderCount, 0)
    return [
      {
        key: 'areas',
        label: 'Active Areas',
        value: String(areas.length),
        icon: <TeamOutlined />,
        iconBg: 'rgba(22, 163, 74, 0.12)',
        iconColor: '#16a34a',
      },
      {
        key: 'orders',
        label: 'Orders',
        value: totalOrders.toLocaleString(),
        icon: <ShoppingCartOutlined />,
        iconBg: 'rgba(2, 132, 199, 0.12)',
        iconColor: '#0284c7',
      },
      {
        key: 'buyers',
        label: 'Unique Buyers',
        value: data.activeBuyers.toLocaleString(),
      },
      {
        key: 'stores',
        label: 'Active Stores',
        value: data.activeSellerStores.toLocaleString(),
        icon: <ShopOutlined />,
        iconBg: 'rgba(13, 148, 136, 0.12)',
        iconColor: '#0d9488',
      },
    ]
  }

  if (section === 'sellers') {
    const sellers = data.sellerActivity
    const totalListings = sellers.reduce((s, r) => s + r.listingCount, 0)
    const totalOrders = sellers.reduce((s, r) => s + r.orderCount, 0)
    const totalValue = sellers.reduce((s, r) => s + r.orderValue, 0)

    return [
      {
        key: 'stores',
        label: 'Approved Stores',
        value: String(sellers.length),
        icon: <ShopOutlined />,
        iconBg: 'rgba(22, 163, 74, 0.12)',
        iconColor: '#16a34a',
      },
      { key: 'listings', label: 'Listings', value: totalListings.toLocaleString() },
      { key: 'orders', label: 'Orders', value: totalOrders.toLocaleString() },
      { key: 'gmv', label: 'Store GMV', value: formatCompactLkr(totalValue) },
    ]
  }

  const delivery = data.deliveryActivity
  const totalDelivery = delivery.reduce((s, r) => s + r.deliveryOrders, 0)
  const totalDelivered = delivery.reduce((s, r) => s + r.deliveredOrders, 0)
  const weightedDistance =
    totalDelivery > 0
      ? delivery.reduce((s, r) => s + r.averageDistanceKm * r.deliveryOrders, 0) /
        totalDelivery
      : 0
  const totalFees = delivery.reduce((s, r) => s + r.deliveryFees, 0)
  const successRate = totalDelivery > 0 ? (totalDelivered / totalDelivery) * 100 : 0

  return [
    {
      key: 'delivery-orders',
      label: 'Delivery Orders',
      value: totalDelivery.toLocaleString(),
      icon: <CarOutlined />,
      iconBg: 'rgba(2, 132, 199, 0.12)',
      iconColor: '#0284c7',
    },
    {
      key: 'delivered',
      label: 'Delivered',
      value: totalDelivered.toLocaleString(),
      badge: (
        <Tag color={successRate >= 80 ? 'green' : 'gold'} style={{ margin: 0, fontSize: 11 }}>
          {successRate.toFixed(0)}%
        </Tag>
      ),
    },
    {
      key: 'distance',
      label: 'Weighted Avg Dist',
      value: `${weightedDistance.toFixed(2)} km`,
    },
    {
      key: 'fees',
      label: 'Delivery Fees',
      value: formatCompactLkr(totalFees),
    },
  ]
}

function SummaryCards({
  section,
  data,
  loading,
}: {
  section: CommunitySection
  data: CommunityAnalytics | undefined
  loading: boolean
}) {
  const items = useMemo(() => buildSectionKpis(section, data), [section, data])

  if (loading || !data) {
    return (
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        {Array.from({ length: 4 }).map((_, idx) => (
          <Col xs={24} sm={12} xl={6} key={idx}>
            <Card>
              <Skeleton active paragraph={{ rows: 1 }} />
            </Card>
          </Col>
        ))}
      </Row>
    )
  }

  return (
    <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
      {items.map((item) => (
        <Col xs={24} sm={12} xl={6} key={item.key}>
          <Card className="metric-card" styles={{ body: { padding: '16px 18px' } }}>
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                marginBottom: 8,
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
                {item.label}
              </Typography.Text>
              {item.icon && (
                <div
                  className="metric-icon-pill"
                  style={{
                    width: 30,
                    height: 30,
                    fontSize: 14,
                    background: item.iconBg,
                    color: item.iconColor,
                  }}
                >
                  {item.icon}
                </div>
              )}
            </div>
            <div
              style={{
                display: 'flex',
                alignItems: 'baseline',
                justifyContent: 'space-between',
                gap: 8,
              }}
            >
              <Typography.Title
                level={4}
                className="tabular-nums"
                style={{
                  margin: 0,
                  fontWeight: 800,
                  fontSize: 22,
                  color: item.valueColor ?? 'var(--color-text)',
                }}
              >
                {item.value}
              </Typography.Title>
              {item.badge}
            </div>
          </Card>
        </Col>
      ))}
    </Row>
  )
}

function buildBaseTooltip(tokens: ChartThemeTokens) {
  return {
    trigger: 'axis' as const,
    axisPointer: { type: 'shadow' as const },
    backgroundColor: tokens.tooltipBg,
    borderColor: tokens.tooltipBorder,
    borderWidth: 1,
    textStyle: { color: tokens.tooltipText, fontSize: 12 },
  }
}

function SectionVisualCharts({
  section,
  data,
  tokens,
}: {
  section: CommunitySection
  data: CommunityAnalytics
  tokens: ChartThemeTokens
}) {
  if (section === 'demand') {
    const topItems = [...data.topDemandedProduce].slice(0, 8).reverse()
    const categories = data.categoryTrends ?? []

    if (topItems.length === 0 && categories.length === 0) return null

    const demandBarOption: EChartsCoreOption = {
      tooltip: buildBaseTooltip(tokens),
      legend: {
        top: 0,
        right: 0,
        textStyle: { color: tokens.muted, fontSize: 12 },
        itemWidth: 10,
        itemHeight: 10,
      },
      grid: { top: 32, right: 20, bottom: 20, left: 10, containLabel: true },
      xAxis: {
        type: 'value',
        splitLine: { lineStyle: { color: tokens.border, type: 'dashed' } },
        axisLabel: { color: tokens.muted, fontSize: 11 },
      },
      yAxis: {
        type: 'category',
        data: topItems.map((i) => `${i.produceName} (${i.unit})`),
        axisLine: { lineStyle: { color: tokens.border } },
        axisLabel: { color: tokens.text, fontSize: 11.5 },
        axisTick: { show: false },
      },
      series: [
        {
          name: 'Ordered',
          type: 'bar',
          barMaxWidth: 12,
          itemStyle: { color: '#166534', borderRadius: [0, 4, 4, 0] },
          data: topItems.map((i) => Number(i.orderedQuantity ?? 0)),
        },
        {
          name: 'Stock',
          type: 'bar',
          barMaxWidth: 12,
          itemStyle: { color: '#0284c7', borderRadius: [0, 4, 4, 0] },
          data: topItems.map((i) => Number(i.availableQuantity ?? 0)),
        },
      ],
    }

    const growthOption: EChartsCoreOption = {
      tooltip: {
        ...buildBaseTooltip(tokens),
        valueFormatter: (val: unknown) => `${Number(val ?? 0).toFixed(1)}%`,
      },
      grid: { top: 20, right: 24, bottom: 24, left: 10, containLabel: true },
      xAxis: {
        type: 'value',
        splitLine: { lineStyle: { color: tokens.border, type: 'dashed' } },
        axisLabel: { color: tokens.muted, fontSize: 11, formatter: '{value}%' },
      },
      yAxis: {
        type: 'category',
        data: categories.map((c) => c.category),
        axisLine: { lineStyle: { color: tokens.border } },
        axisLabel: { color: tokens.text, fontSize: 12 },
        axisTick: { show: false },
      },
      series: [
        {
          name: 'Period Change',
          type: 'bar',
          barMaxWidth: 20,
          data: categories.map((c) => {
            const pct = Number(Number(c.changePercentage ?? 0).toFixed(1))
            return {
              value: pct,
              itemStyle: {
                color: pct > 0 ? '#16a34a' : pct < 0 ? '#dc2626' : '#94a3b8',
                borderRadius: pct >= 0 ? [0, 6, 6, 0] : [6, 0, 0, 6],
              },
            }
          }),
        },
      ],
    }

    return (
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24} lg={14}>
          <Card size="small" title="Demand vs Available Stock">
            {topItems.length > 0 ? (
              <EChart option={demandBarOption} height={260} />
            ) : (
              <Empty description="No demand data" />
            )}
          </Card>
        </Col>
        <Col xs={24} lg={10}>
          <Card size="small" title="Category Growth">
            {categories.length > 0 ? (
              <EChart option={growthOption} height={260} />
            ) : (
              <Empty description="No category trend data" />
            )}
          </Card>
        </Col>
      </Row>
    )
  }

  if (section === 'supply-gaps') {
    const gapItems = [...data.supplyGaps].slice(0, 8).reverse()
    if (gapItems.length === 0) return null

    const gapOption: EChartsCoreOption = {
      tooltip: buildBaseTooltip(tokens),
      legend: {
        top: 0,
        right: 0,
        textStyle: { color: tokens.muted, fontSize: 12 },
        itemWidth: 10,
        itemHeight: 10,
      },
      grid: { top: 32, right: 20, bottom: 20, left: 10, containLabel: true },
      xAxis: {
        type: 'value',
        splitLine: { lineStyle: { color: tokens.border, type: 'dashed' } },
        axisLabel: { color: tokens.muted, fontSize: 11 },
      },
      yAxis: {
        type: 'category',
        data: gapItems.map((g) => `${g.produceName} (${g.unit})`),
        axisLine: { lineStyle: { color: tokens.border } },
        axisLabel: { color: tokens.text, fontSize: 11.5 },
        axisTick: { show: false },
      },
      series: [
        {
          name: 'Available Stock',
          type: 'bar',
          stack: 'total',
          barMaxWidth: 18,
          itemStyle: { color: '#16a34a' },
          data: gapItems.map((g) => Number(g.availableQuantity ?? 0)),
        },
        {
          name: 'Shortage Gap',
          type: 'bar',
          stack: 'total',
          barMaxWidth: 18,
          itemStyle: { color: '#dc2626', borderRadius: [0, 5, 5, 0] },
          data: gapItems.map((g) => Number(g.gapScore ?? 0)),
        },
      ],
    }

    return (
      <Card size="small" title="Stock vs Net Shortage" style={{ marginBottom: 16 }}>
        <EChart option={gapOption} height={250} />
      </Card>
    )
  }

  if (section === 'areas') {
    const areas = [...data.areaActivity].slice(0, 8).reverse()
    if (areas.length === 0) return null

    const areaOption: EChartsCoreOption = {
      tooltip: buildBaseTooltip(tokens),
      legend: {
        top: 0,
        right: 0,
        textStyle: { color: tokens.muted, fontSize: 12 },
        itemWidth: 10,
        itemHeight: 10,
      },
      grid: { top: 32, right: 20, bottom: 20, left: 10, containLabel: true },
      xAxis: {
        type: 'value',
        minInterval: 1,
        splitLine: { lineStyle: { color: tokens.border, type: 'dashed' } },
        axisLabel: { color: tokens.muted, fontSize: 11 },
      },
      yAxis: {
        type: 'category',
        data: areas.map((a) => a.area),
        axisLine: { lineStyle: { color: tokens.border } },
        axisLabel: { color: tokens.text, fontSize: 11.5 },
        axisTick: { show: false },
      },
      series: [
        {
          name: 'Delivery',
          type: 'bar',
          stack: 'channel',
          barMaxWidth: 18,
          itemStyle: { color: '#0284c7' },
          data: areas.map((a) => a.deliveryOrders),
        },
        {
          name: 'Pickup',
          type: 'bar',
          stack: 'channel',
          barMaxWidth: 18,
          itemStyle: { color: '#7c3aed', borderRadius: [0, 5, 5, 0] },
          data: areas.map((a) => a.pickupOrders),
        },
      ],
    }

    return (
      <Card size="small" title="Channel Mix by Area" style={{ marginBottom: 16 }}>
        <EChart option={areaOption} height={240} />
      </Card>
    )
  }

  if (section === 'sellers') {
    const sellers = [...data.sellerActivity].slice(0, 8).reverse()
    if (sellers.length === 0) return null

    const sellerOption: EChartsCoreOption = {
      tooltip: buildBaseTooltip(tokens),
      legend: {
        top: 0,
        right: 0,
        textStyle: { color: tokens.muted, fontSize: 12 },
        itemWidth: 10,
        itemHeight: 10,
      },
      grid: { top: 32, right: 20, bottom: 20, left: 10, containLabel: true },
      xAxis: {
        type: 'value',
        splitLine: { lineStyle: { color: tokens.border, type: 'dashed' } },
        axisLabel: { color: tokens.muted, fontSize: 11 },
      },
      yAxis: {
        type: 'category',
        data: sellers.map((s) => s.storeName),
        axisLine: { lineStyle: { color: tokens.border } },
        axisLabel: { color: tokens.text, fontSize: 11.5 },
        axisTick: { show: false },
      },
      series: [
        {
          name: 'Sold Qty',
          type: 'bar',
          barMaxWidth: 12,
          itemStyle: { color: '#166534', borderRadius: [0, 4, 4, 0] },
          data: sellers.map((s) => Number(s.soldQuantity ?? 0)),
        },
        {
          name: 'Available Stock',
          type: 'bar',
          barMaxWidth: 12,
          itemStyle: { color: '#f59e0b', borderRadius: [0, 4, 4, 0] },
          data: sellers.map((s) => Number(s.availableStock ?? 0)),
        },
      ],
    }

    return (
      <Card size="small" title="Store Volume vs Stock" style={{ marginBottom: 16 }}>
        <EChart option={sellerOption} height={240} />
      </Card>
    )
  }

  const deliveryAreas = [...data.deliveryActivity].slice(0, 8).reverse()
  if (deliveryAreas.length === 0) return null

  const deliveryOption: EChartsCoreOption = {
    tooltip: buildBaseTooltip(tokens),
    legend: {
      top: 0,
      right: 0,
      textStyle: { color: tokens.muted, fontSize: 12 },
      itemWidth: 10,
      itemHeight: 10,
    },
    grid: { top: 32, right: 20, bottom: 20, left: 10, containLabel: true },
    xAxis: {
      type: 'value',
      minInterval: 1,
      splitLine: { lineStyle: { color: tokens.border, type: 'dashed' } },
      axisLabel: { color: tokens.muted, fontSize: 11 },
    },
    yAxis: {
      type: 'category',
      data: deliveryAreas.map((d) => d.area),
      axisLine: { lineStyle: { color: tokens.border } },
      axisLabel: { color: tokens.text, fontSize: 11.5 },
      axisTick: { show: false },
    },
    series: [
      {
        name: 'Delivered',
        type: 'bar',
        stack: 'fleet',
        barMaxWidth: 18,
        itemStyle: { color: '#16a34a' },
        data: deliveryAreas.map((d) => d.deliveredOrders),
      },
      {
        name: 'Searching',
        type: 'bar',
        stack: 'fleet',
        barMaxWidth: 18,
        itemStyle: { color: '#f59e0b' },
        data: deliveryAreas.map((d) => d.searchingDriverOrders),
      },
      {
        name: 'No Driver',
        type: 'bar',
        stack: 'fleet',
        barMaxWidth: 18,
        itemStyle: { color: '#dc2626', borderRadius: [0, 5, 5, 0] },
        data: deliveryAreas.map((d) => d.driverUnavailableOrders),
      },
    ],
  }

  return (
    <Card size="small" title="Fleet Fulfillment by Area" style={{ marginBottom: 16 }}>
      <EChart option={deliveryOption} height={240} />
    </Card>
  )
}

function tableTitleFor(section: CommunitySection): string {
  switch (section) {
    case 'demand':
      return 'Demanded Produce'
    case 'supply-gaps':
      return 'Supply Gaps'
    case 'areas':
      return 'Area Activity'
    case 'sellers':
      return 'Seller Stores'
    case 'delivery':
      return 'Delivery Breakdown'
  }
}

function CommunityTable({
  section,
  data,
  loading,
  search,
  sort,
  onSort,
  onSearch,
  days,
}: {
  section: CommunitySection
  data: CommunityAnalytics
  loading: boolean
  search: string
  sort: string
  onSort: (value: string) => void
  onSearch: (value: string) => void
  days: DaysFilter
}) {
  const result = useMemo(() => {
    const q = search.toLowerCase()
    if (section === 'demand') {
      const rows = data.topDemandedProduce.filter((row) =>
        `${row.produceName} ${row.category}`.toLowerCase().includes(q),
      )
      return [...rows].sort((a, b) =>
        sort === 'buyers'
          ? b.buyerCount - a.buyerCount
          : sort === 'orders'
            ? b.orderCount - a.orderCount
            : b.orderedQuantity - a.orderedQuantity,
      )
    }
    if (section === 'supply-gaps') {
      const rows = data.supplyGaps.filter((row) =>
        `${row.produceName} ${row.category}`.toLowerCase().includes(q),
      )
      return [...rows].sort((a, b) =>
        sort === 'stock'
          ? a.availableQuantity - b.availableQuantity
          : sort === 'buyers'
            ? b.affectedBuyerCount - a.affectedBuyerCount
            : b.gapScore - a.gapScore,
      )
    }
    if (section === 'areas') {
      const rows = data.areaActivity.filter((row) => row.area.toLowerCase().includes(q))
      return [...rows].sort((a, b) =>
        sort === 'buyers' ? b.buyerCount - a.buyerCount : b.orderCount - a.orderCount,
      )
    }
    if (section === 'sellers') {
      const rows = data.sellerActivity.filter((row) =>
        `${row.storeName} ${row.city} ${row.district}`.toLowerCase().includes(q),
      )
      return [...rows].sort((a, b) =>
        sort === 'listings'
          ? b.listingCount - a.listingCount
          : sort === 'stock'
            ? b.availableStock - a.availableStock
            : b.orderCount - a.orderCount,
      )
    }
    const rows = data.deliveryActivity.filter((row) => row.area.toLowerCase().includes(q))
    return [...rows].sort((a, b) =>
      sort === 'fees'
        ? b.deliveryFees - a.deliveryFees
        : sort === 'distance'
          ? b.averageDistanceKm - a.averageDistanceKm
          : b.deliveryOrders - a.deliveryOrders,
    )
  }, [data, search, section, sort])

  const sortOptions = useMemo(() => {
    switch (section) {
      case 'demand':
        return [
          { label: 'Highest qty', value: 'quantity' },
          { label: 'Most buyers', value: 'buyers' },
          { label: 'Most orders', value: 'orders' },
        ]
      case 'supply-gaps':
        return [
          { label: 'Largest gap', value: 'gap' },
          { label: 'Lowest stock', value: 'stock' },
          { label: 'Most buyers', value: 'buyers' },
        ]
      case 'areas':
        return [
          { label: 'Most orders', value: 'orders' },
          { label: 'Most buyers', value: 'buyers' },
        ]
      case 'sellers':
        return [
          { label: 'Most orders', value: 'orders' },
          { label: 'Most listings', value: 'listings' },
          { label: 'Most stock', value: 'stock' },
        ]
      case 'delivery':
        return [
          { label: 'Most deliveries', value: 'deliveries' },
          { label: 'Highest fees', value: 'fees' },
          { label: 'Longest distance', value: 'distance' },
        ]
    }
  }, [section])

  const columns = useMemo<ColumnsType<Record<string, unknown>>>(() => {
    if (section === 'demand') {
      const cols: ColumnsType<DemandInsight> = [
        { title: 'Produce', dataIndex: 'produceName', render: (v) => <strong>{v}</strong> },
        {
          title: 'Category',
          dataIndex: 'category',
          render: (value: string) => <Tag color="green">{value}</Tag>,
        },
        { title: 'Unit', dataIndex: 'unit' },
        { title: 'Ordered', dataIndex: 'orderedQuantity', align: 'right' },
        { title: 'Orders', dataIndex: 'orderCount', align: 'right' },
        { title: 'Buyers', dataIndex: 'buyerCount', align: 'right' },
        { title: 'Stock', dataIndex: 'availableQuantity', align: 'right' },
        {
          title: 'Avg Price',
          dataIndex: 'averagePrice',
          align: 'right',
          render: (value: number) => formatLkr(value),
        },
      ]
      return cols as unknown as ColumnsType<Record<string, unknown>>
    }

    if (section === 'supply-gaps') {
      const cols: ColumnsType<SupplyGap> = [
        { title: 'Produce', dataIndex: 'produceName', render: (v) => <strong>{v}</strong> },
        { title: 'Category', dataIndex: 'category' },
        { title: 'Stock', dataIndex: 'availableQuantity', align: 'right' },
        { title: 'Ordered', dataIndex: 'orderedQuantity', align: 'right' },
        {
          title: 'Shortage',
          dataIndex: 'gapScore',
          align: 'right',
          render: (value: number, row) => (
            <Typography.Text type="danger" strong>
              {Number(value).toFixed(1)} {row.unit}
            </Typography.Text>
          ),
        },
        { title: 'Sellers', dataIndex: 'sellerCount', align: 'right' },
        { title: 'Buyers', dataIndex: 'affectedBuyerCount', align: 'right' },
      ]
      return cols as unknown as ColumnsType<Record<string, unknown>>
    }

    if (section === 'areas') {
      const cols: ColumnsType<AreaActivity> = [
        { title: 'Area', dataIndex: 'area', render: (v) => <strong>{v}</strong> },
        { title: 'Orders', dataIndex: 'orderCount', align: 'right' },
        { title: 'Buyers', dataIndex: 'buyerCount', align: 'right' },
        { title: 'Stores', dataIndex: 'sellerStoreCount', align: 'right' },
        { title: 'Stock', dataIndex: 'availableStock', align: 'right' },
        { title: 'Delivery', dataIndex: 'deliveryOrders', align: 'right' },
        { title: 'Pickup', dataIndex: 'pickupOrders', align: 'right' },
        { title: 'Top Produce', dataIndex: 'topProduce' },
      ]
      return cols as unknown as ColumnsType<Record<string, unknown>>
    }

    if (section === 'sellers') {
      const cols: ColumnsType<SellerActivity> = [
        { title: 'Store', dataIndex: 'storeName', render: (v) => <strong>{v}</strong> },
        { title: 'City', dataIndex: 'city' },
        { title: 'District', dataIndex: 'district' },
        {
          title: 'Status',
          dataIndex: 'status',
          render: (value: string) => (
            <Tag
              color={
                value === 'Approved' ? 'green' : value === 'Pending' ? 'orange' : 'red'
              }
            >
              {value}
            </Tag>
          ),
        },
        { title: 'Listings', dataIndex: 'listingCount', align: 'right' },
        { title: 'Stock', dataIndex: 'availableStock', align: 'right' },
        { title: 'Orders', dataIndex: 'orderCount', align: 'right' },
        { title: 'Sold', dataIndex: 'soldQuantity', align: 'right' },
        {
          title: 'Order Value',
          dataIndex: 'orderValue',
          align: 'right',
          render: (value: number) => <strong>{formatLkr(value)}</strong>,
        },
      ]
      return cols as unknown as ColumnsType<Record<string, unknown>>
    }

    const cols: ColumnsType<DeliveryActivity> = [
      { title: 'Area', dataIndex: 'area', render: (v) => <strong>{v}</strong> },
      { title: 'Deliveries', dataIndex: 'deliveryOrders', align: 'right' },
      { title: 'Delivered', dataIndex: 'deliveredOrders', align: 'right' },
      { title: 'Searching', dataIndex: 'searchingDriverOrders', align: 'right' },
      {
        title: 'No Driver',
        dataIndex: 'driverUnavailableOrders',
        align: 'right',
        render: (v: number) => (
          <Tag color={v > 0 ? 'error' : 'default'} style={{ margin: 0 }}>
            {v}
          </Tag>
        ),
      },
      {
        title: 'Avg Distance',
        dataIndex: 'averageDistanceKm',
        align: 'right',
        render: (value: number) => `${Number(value).toFixed(2)} km`,
      },
      {
        title: 'Fees',
        dataIndex: 'deliveryFees',
        align: 'right',
        render: (value: number) => formatLkr(value),
      },
      {
        title: 'Problem Rate',
        dataIndex: 'deliveryProblemRate',
        align: 'right',
        render: (value: number) => `${(Number(value) * 100).toFixed(1)}%`,
      },
    ]
    return cols as unknown as ColumnsType<Record<string, unknown>>
  }, [section])

  return (
    <Card
      title={<Typography.Text strong>{tableTitleFor(section)}</Typography.Text>}
      extra={
        <Space wrap>
          <Select value={sort} options={sortOptions} onChange={onSort} style={{ minWidth: 150 }} />
          <Input.Search
            allowClear
            value={search}
            onChange={(event) => onSearch(event.target.value)}
            placeholder="Filter..."
            style={{ width: 170 }}
          />
          <Button
            icon={<DownloadOutlined />}
            disabled={result.length === 0}
            onClick={() =>
              exportCsv(
                `surplify-${section}-${days}days.csv`,
                result as unknown as Record<string, unknown>[],
              )
            }
          >
            CSV
          </Button>
        </Space>
      }
    >
      <Table<Record<string, unknown>>
        rowKey={(row) =>
          String(
            row.produceId ??
              row.storeId ??
              row.area ??
              `${row.produceName ?? ''}-${row.category ?? ''}`,
          )
        }
        size="small"
        dataSource={result as unknown as Record<string, unknown>[]}
        loading={loading}
        columns={columns}
        scroll={{ x: 'max-content' }}
        pagination={{
          pageSize: 10,
          showSizeChanger: true,
        }}
      />
    </Card>
  )
}

function EvidencePanel({
  section,
  data,
}: {
  section: CommunitySection
  data: CommunityAnalytics
}) {
  if (section === 'demand') {
    return (
      <Card title="Category Trends" style={{ marginTop: 16 }}>
        <Table
          size="small"
          rowKey="category"
          dataSource={data.categoryTrends}
          scroll={{ x: 'max-content' }}
          pagination={false}
          columns={[
            { title: 'Category', dataIndex: 'category', render: (v: string) => <strong>{v}</strong> },
            { title: 'Current', dataIndex: 'currentQuantity', align: 'right' },
            { title: 'Previous', dataIndex: 'previousQuantity', align: 'right' },
            { title: 'Change', dataIndex: 'changeQuantity', align: 'right' },
            {
              title: 'Change %',
              dataIndex: 'changePercentage',
              align: 'right',
              render: (value: number) => `${Number(value).toFixed(1)}%`,
            },
            {
              title: 'Trend',
              dataIndex: 'trend',
              render: (value: string) => (
                <Tag
                  color={
                    value === 'Increasing'
                      ? 'green'
                      : value === 'Decreasing'
                        ? 'red'
                        : 'default'
                  }
                >
                  {value}
                </Tag>
              ),
            },
          ]}
        />
      </Card>
    )
  }

  if (section === 'supply-gaps') {
    return (
      <Card
        title={
          <Space size={8}>
            <Typography.Text strong>Algorithmic Supply Signals</Typography.Text>
            <Tag color="blue" style={{ margin: 0 }}>
              Live Computed
            </Tag>
          </Space>
        }
        style={{ marginTop: 16 }}
      >
        <Table<ProductionRecommendation>
          size="small"
          rowKey={(row) => `${row.area}-${row.produceName}`}
          dataSource={data.productionRecommendations}
          scroll={{ x: 'max-content' }}
          pagination={{ pageSize: 10 }}
          columns={[
            { title: 'Area', dataIndex: 'area', render: (v: string) => <strong>{v}</strong> },
            { title: 'Produce', dataIndex: 'produceName' },
            {
              title: 'Ordered',
              dataIndex: 'orderedQuantity',
              align: 'right',
              render: (value: number, row) => `${value} ${row.unit}`,
            },
            {
              title: 'Stock',
              dataIndex: 'availableQuantity',
              align: 'right',
              render: (value: number, row) => `${value} ${row.unit}`,
            },
            {
              title: 'Shortage',
              dataIndex: 'shortageQuantity',
              align: 'right',
              render: (value: number, row) => (
                <Typography.Text type="danger" strong>
                  {Number(value).toFixed(1)} {row.unit}
                </Typography.Text>
              ),
            },
            { title: 'Buyers', dataIndex: 'affectedBuyerCount', align: 'right' },
            {
              title: 'Action',
              dataIndex: 'recommendation',
              render: (value: string) => (
                <Tag color={recommendationColor(value)} style={{ fontWeight: 600 }}>
                  {value}
                </Tag>
              ),
            },
            { title: 'Signal', dataIndex: 'reason' },
          ]}
        />
      </Card>
    )
  }

  if (section === 'areas') {
    return (
      <Card title="Area Risk Priorities" style={{ marginTop: 16 }}>
        <Table
          size="small"
          rowKey="area"
          dataSource={data.supportPriorities}
          scroll={{ x: 'max-content' }}
          pagination={{ pageSize: 10 }}
          columns={[
            { title: 'Area', dataIndex: 'area', render: (v: string) => <strong>{v}</strong> },
            {
              title: 'Risk',
              dataIndex: 'priority',
              render: (value: string) => <Tag color={priorityColor(value)}>{value}</Tag>,
            },
            { title: 'Shortage', dataIndex: 'shortageQuantity', align: 'right' },
            { title: 'Buyers', dataIndex: 'affectedBuyerCount', align: 'right' },
            { title: 'Stores', dataIndex: 'sellerCount', align: 'right' },
            { title: 'Delivery Issues', dataIndex: 'deliveryProblemCount', align: 'right' },
          ]}
        />
      </Card>
    )
  }

  if (section === 'sellers') {
    return (
      <Card title="At-Risk Surplus Stock" style={{ marginTop: 16 }}>
        <Table<SellerSurplus>
          size="small"
          rowKey={(row) => `${row.storeId}-${row.produceId}`}
          dataSource={data.sellerSurplus}
          scroll={{ x: 'max-content' }}
          pagination={{ pageSize: 10 }}
          columns={[
            { title: 'Store', dataIndex: 'storeName', render: (v: string) => <strong>{v}</strong> },
            { title: 'City', dataIndex: 'city' },
            { title: 'Produce', dataIndex: 'produceName' },
            {
              title: 'Available',
              dataIndex: 'availableQuantity',
              align: 'right',
              render: (value: number, row) => `${value} ${row.unit}`,
            },
            { title: 'Ordered', dataIndex: 'recentOrderedQuantity', align: 'right' },
            {
              title: 'Est. Surplus',
              dataIndex: 'estimatedSurplus',
              align: 'right',
              render: (value: number, row) => (
                <Typography.Text strong type={value > 10 ? 'warning' : undefined}>
                  {Number(value).toFixed(1)} {row.unit}
                </Typography.Text>
              ),
            },
            {
              title: 'Expiry',
              dataIndex: 'expiryDate',
              render: (value: string) => {
                const daysLeft = Math.ceil(
                  (Date.parse(value) - Date.now()) / (1000 * 60 * 60 * 24),
                )
                const label = new Date(value).toLocaleDateString()
                if (!Number.isNaN(daysLeft) && daysLeft <= 3) {
                  return (
                    <Tag color={daysLeft <= 1 ? 'red' : 'gold'} style={{ margin: 0 }}>
                      {label}
                    </Tag>
                  )
                }
                return label
              },
            },
          ]}
        />
      </Card>
    )
  }

  const bottleneckAreas = data.deliveryActivity.filter(
    (d) => d.searchingDriverOrders > 0 || d.driverUnavailableOrders > 0,
  )
  if (bottleneckAreas.length === 0) return null

  return (
    <Card
      title={
        <Space size={6}>
          <WarningOutlined style={{ color: '#d97706' }} />
          <Typography.Text strong>Dispatch Bottleneck Areas</Typography.Text>
        </Space>
      }
      style={{ marginTop: 16 }}
    >
      <Table<DeliveryActivity>
        size="small"
        rowKey="area"
        dataSource={bottleneckAreas}
        pagination={false}
        scroll={{ x: 'max-content' }}
        columns={[
          { title: 'Area', dataIndex: 'area', render: (v: string) => <strong>{v}</strong> },
          { title: 'Searching Driver', dataIndex: 'searchingDriverOrders', align: 'right' },
          { title: 'Driver Unavailable', dataIndex: 'driverUnavailableOrders', align: 'right' },
          {
            title: 'Failure Rate',
            dataIndex: 'deliveryProblemRate',
            align: 'right',
            render: (v: number) => (
              <Tag color={v >= 0.2 ? 'red' : 'gold'} style={{ margin: 0 }}>
                {(Number(v) * 100).toFixed(1)}%
              </Tag>
            ),
          },
        ]}
      />
    </Card>
  )
}

export function CommunityIntelligencePage({
  section,
}: {
  section: CommunitySection
}) {
  const { idToken } = useAuth()
  const navigate = useNavigate()
  const tokens = useChartThemeTokens()
  const [days, setDays] = useState<DaysFilter>(30)

  const defaultSort = useMemo(() => {
    switch (section) {
      case 'demand':
        return 'quantity'
      case 'supply-gaps':
        return 'gap'
      case 'areas':
        return 'orders'
      case 'sellers':
        return 'orders'
      case 'delivery':
        return 'deliveries'
    }
  }, [section])

  const [sort, setSort] = useState(defaultSort)
  const [search, setSearch] = useState('')

  useEffect(() => {
    setSort(defaultSort)
    setSearch('')
  }, [section, defaultSort])

  const analyticsQuery = useQuery({
    queryKey: ['community-analytics', days],
    queryFn: () => getCommunityAnalytics(idToken!, days),
    enabled: Boolean(idToken),
  })
  const data = analyticsQuery.data

  return (
    <div className="community-intelligence-page">
      {/* Header Toolbar */}
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 12,
          marginBottom: 14,
          flexWrap: 'wrap',
        }}
      >
        <Typography.Title
          level={3}
          style={{ margin: 0, fontWeight: 800, color: 'var(--color-text)' }}
        >
          Community &amp; AI Insights
        </Typography.Title>

        <Space wrap>
          <Segmented<DaysFilter>
            options={[
              { label: '7d', value: 7 },
              { label: '30d', value: 30 },
              { label: '90d', value: 90 },
            ]}
            value={days}
            onChange={(v) => setDays(v)}
          />
          <Button
            icon={<ReloadOutlined spin={analyticsQuery.isFetching} />}
            onClick={() => void analyticsQuery.refetch()}
          />
          <Button icon={<FilePdfOutlined />} onClick={() => globalThis.print()}>
            PDF
          </Button>
        </Space>
      </div>

      {/* Inline 5-Tab Switcher Synced with Deep Routes */}
      <div style={{ marginBottom: 18, overflowX: 'auto' }}>
        <Segmented<CommunitySection>
          value={section}
          onChange={(next) => {
            const match = SECTION_TABS.find((t) => t.value === next)
            if (match) navigate(match.path)
          }}
          options={SECTION_TABS.map((t) => ({ label: t.label, value: t.value }))}
        />
      </div>

      {analyticsQuery.isError && (
        <Alert
          type="error"
          showIcon
          message="Community analytics could not be loaded"
          description={
            analyticsQuery.error instanceof Error
              ? analyticsQuery.error.message
              : 'Check API connection and retry.'
          }
          action={
            <Button
              size="small"
              danger
              onClick={() => void analyticsQuery.refetch()}
            >
              Retry
            </Button>
          }
          style={{ marginBottom: 16 }}
        />
      )}

      <SummaryCards
        section={section}
        data={data}
        loading={analyticsQuery.isLoading}
      />

      {data && (
        <>
          <SectionVisualCharts
            key={`chart-${section}`}
            section={section}
            data={data}
            tokens={tokens}
          />
          <CommunityTable
            key={`table-${section}`}
            section={section}
            data={data}
            loading={analyticsQuery.isLoading}
            search={search}
            sort={sort}
            onSort={setSort}
            onSearch={setSearch}
            days={days}
          />
          <EvidencePanel key={`evidence-${section}`} section={section} data={data} />
        </>
      )}
    </div>
  )
}
