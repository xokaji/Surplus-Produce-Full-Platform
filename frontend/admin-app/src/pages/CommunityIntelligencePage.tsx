import { Column } from '@ant-design/plots'
import {
  CarOutlined,
  DownloadOutlined,
  FilePdfOutlined,
  ReloadOutlined,
  ShopOutlined,
  ShoppingCartOutlined,
  TeamOutlined,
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
  Select,
  Space,
  Statistic,
  Table,
  Tag,
  Typography,
} from 'antd'
import { useEffect, useMemo, useState } from 'react'
import { getCommunityAnalytics } from '../api/analytics'
import type {
  CommunityAnalytics,
  ProductionRecommendation,
  SellerSurplus,
} from '../api/analytics'
import { useThemeMode } from '../app/theme'
import { useAuth } from '../auth/AuthContext'
import { exportCsv } from '../utils/exportCsv'

type DaysFilter = 7 | 30 | 90

type CommunitySection =
  | 'demand'
  | 'supply-gaps'
  | 'areas'
  | 'sellers'
  | 'delivery'

type SectionToolsProps = {
  value: string
  options: { label: string; value: string }[]
  onChange: (value: string) => void
  search: string
  onSearch: (value: string) => void
  onExport: () => void
  hasData: boolean
}

function SectionTools({
  value,
  options,
  onChange,
  search,
  onSearch,
  onExport,
  hasData,
}: SectionToolsProps) {
  return (
    <Space wrap>
      <Select
        value={value}
        options={options}
        onChange={onChange}
        style={{ minWidth: 180 }}
      />
      <Input.Search
        allowClear
        value={search}
        onChange={(event) => onSearch(event.target.value)}
        placeholder="Filter rows..."
        style={{ width: 200 }}
      />
      <Button
        icon={<DownloadOutlined />}
        disabled={!hasData}
        onClick={onExport}
      >
        Excel CSV
      </Button>
    </Space>
  )
}

function titleFor(section: CommunitySection) {
  switch (section) {
    case 'demand':
      return 'Most Demanded Produce'
    case 'supply-gaps':
      return 'Supply Gaps & Shortages'
    case 'areas':
      return 'Regional Area Activity'
    case 'sellers':
      return 'Seller Store Activity'
    case 'delivery':
      return 'Delivery & Fleet Activity'
  }
}

function subtitleFor(section: CommunitySection) {
  if (section === 'areas') {
    return 'City/area marketplace reach, fulfillment mix, and community support priorities.'
  }
  if (section === 'demand') {
    return 'Rescued demand volume, buyer reach, live stock context, and average pricing from order records.'
  }
  if (section === 'supply-gaps') {
    return 'Commodities where recorded buyer demand exceeds currently available local surplus stock.'
  }
  if (section === 'sellers') {
    return 'Store reach, active catalog listings, stock depth, sales volume, and GMV order value.'
  }
  return 'Fulfillment demand, driver-search pressure, average route distance, and delivery fees.'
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
  if (section === 'areas') {
    const areas = data?.areaActivity ?? []
    const totalAreas = areas.length
    const totalOrders = areas.reduce((s, r) => s + r.orderCount, 0)
    const totalBuyers = data?.activeBuyers ?? areas.reduce((s, r) => s + r.buyerCount, 0)
    const totalStores = data?.activeSellerStores ?? areas.reduce((s, r) => s + r.sellerStoreCount, 0)

    return (
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24} sm={6}>
          <Card loading={loading} size="small">
            <Statistic title="Active Areas" value={totalAreas} prefix={<TeamOutlined />} />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading} size="small">
            <Statistic
              title="Total Orders"
              value={totalOrders}
              prefix={<ShoppingCartOutlined />}
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading} size="small">
            <Statistic
              title="Unique Active Buyers"
              value={totalBuyers}
              prefix={<TeamOutlined />}
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading} size="small">
            <Statistic
              title="Active Seller Stores"
              value={totalStores}
              prefix={<ShopOutlined />}
            />
          </Card>
        </Col>
      </Row>
    )
  }

  if (section === 'sellers') {
    const sellers = data?.sellerActivity ?? []
    const totalStores = sellers.length
    const totalListings = sellers.reduce((s, r) => s + r.listingCount, 0)
    const totalOrders = sellers.reduce((s, r) => s + r.orderCount, 0)
    const totalValue = sellers.reduce((s, r) => s + r.orderValue, 0)

    return (
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24} sm={6}>
          <Card loading={loading} size="small">
            <Statistic
              title="Seller Stores"
              value={totalStores}
              prefix={<ShopOutlined />}
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading} size="small">
            <Statistic title="Total Listings" value={totalListings} />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading} size="small">
            <Statistic
              title="Total Orders"
              value={totalOrders}
              prefix={<ShoppingCartOutlined />}
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading} size="small">
            <Statistic
              title="Total Order Value"
              value={totalValue}
              precision={2}
              prefix="LKR "
            />
          </Card>
        </Col>
      </Row>
    )
  }

  if (section === 'delivery') {
    const delivery = data?.deliveryActivity ?? []
    const totalDelivery = delivery.reduce((s, r) => s + r.deliveryOrders, 0)
    const totalDelivered = delivery.reduce((s, r) => s + r.deliveredOrders, 0)
    const avgDist =
      delivery.length > 0
        ? delivery.reduce((s, r) => s + r.averageDistanceKm, 0) / delivery.length
        : 0
    const totalFees = delivery.reduce((s, r) => s + r.deliveryFees, 0)

    return (
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24} sm={6}>
          <Card loading={loading} size="small">
            <Statistic
              title="Delivery Orders"
              value={totalDelivery}
              prefix={<CarOutlined />}
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading} size="small">
            <Statistic title="Delivered" value={totalDelivered} />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading} size="small">
            <Statistic
              title="Avg Route Distance"
              value={avgDist}
              precision={2}
              suffix=" km"
            />
          </Card>
        </Col>
        <Col xs={24} sm={6}>
          <Card loading={loading} size="small">
            <Statistic
              title="Total Delivery Fees"
              value={totalFees}
              precision={2}
              prefix="LKR "
            />
          </Card>
        </Col>
      </Row>
    )
  }

  if (section === 'supply-gaps') {
    const gaps = data?.supplyGaps ?? []
    const totalGaps = gaps.length
    const totalShortage = gaps.reduce((s, r) => s + r.gapScore, 0)
    const totalAffected = gaps.reduce((s, r) => s + r.affectedBuyerCount, 0)

    return (
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24} sm={8}>
          <Card loading={loading} size="small">
            <Statistic title="Identified Supply Gaps" value={totalGaps} />
          </Card>
        </Col>
        <Col xs={24} sm={8}>
          <Card loading={loading} size="small">
            <Statistic
              title="Cumulative Shortage Units"
              value={Number(totalShortage).toFixed(1)}
              valueStyle={{ color: totalShortage > 0 ? '#dc2626' : undefined }}
            />
          </Card>
        </Col>
        <Col xs={24} sm={8}>
          <Card loading={loading} size="small">
            <Statistic
              title="Affected Buyers"
              value={totalAffected}
              prefix={<TeamOutlined />}
            />
          </Card>
        </Col>
      </Row>
    )
  }

  return (
    <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
      <Col xs={24} sm={8}>
        <Card loading={loading} size="small">
          <Statistic
            title="Period Orders"
            value={data?.totalOrders ?? 0}
            prefix={<ShoppingCartOutlined />}
          />
        </Card>
      </Col>
      <Col xs={24} sm={8}>
        <Card loading={loading} size="small">
          <Statistic
            title="Active Buyers"
            value={data?.activeBuyers ?? 0}
            prefix={<TeamOutlined />}
          />
        </Card>
      </Col>
      <Col xs={24} sm={8}>
        <Card loading={loading} size="small">
          <Statistic
            title="Period Order Value"
            value={data?.orderValue ?? 0}
            precision={2}
            prefix="LKR "
          />
        </Card>
      </Col>
    </Row>
  )
}

function SectionVisualCharts({
  section,
  data,
  chartTheme,
}: {
  section: CommunitySection
  data: CommunityAnalytics
  chartTheme: 'classic' | 'classicDark'
}) {
  if (section === 'demand') {
    const topItems = data.topDemandedProduce.slice(0, 8)
    const supplyVsDemandRows = topItems.flatMap((item) => [
      {
        produce: item.produceName,
        metric: 'Rescued Demand (Ordered)',
        quantity: Number(item.orderedQuantity ?? 0),
      },
      {
        produce: item.produceName,
        metric: 'Available Supply',
        quantity: Number(item.availableQuantity ?? 0),
      },
    ])

    const categoryRows = (data.categoryTrends ?? []).flatMap((cat) => [
      {
        category: cat.category,
        period: 'Current Period',
        quantity: Number(cat.currentQuantity ?? 0),
      },
      {
        category: cat.category,
        period: 'Previous Period',
        quantity: Number(cat.previousQuantity ?? 0),
      },
    ])

    if (supplyVsDemandRows.length === 0 && categoryRows.length === 0) return null

    return (
      <Row gutter={[16, 16]} style={{ marginBottom: 16 }}>
        <Col xs={24} lg={14}>
          <Card
            size="small"
            title="Top Commodities: Rescued Demand vs Available Supply"
          >
            {supplyVsDemandRows.length > 0 ? (
              <Column
                data={supplyVsDemandRows}
                xField="produce"
                yField="quantity"
                colorField="metric"
                group
                height={250}
                theme={chartTheme}
                scale={{ color: { range: ['#166534', '#0284c7'] } }}
                legend={{ color: { position: 'top' } }}
              />
            ) : (
              <Empty description="No commodity demand data yet" />
            )}
          </Card>
        </Col>
        <Col xs={24} lg={10}>
          <Card size="small" title="Category Period-over-Period Demand">
            {categoryRows.length > 0 ? (
              <Column
                data={categoryRows}
                xField="category"
                yField="quantity"
                colorField="period"
                group
                height={250}
                theme={chartTheme}
                scale={{ color: { range: ['#16a34a', '#94a3b8'] } }}
                legend={{ color: { position: 'top' } }}
              />
            ) : (
              <Empty description="No category trend data yet" />
            )}
          </Card>
        </Col>
      </Row>
    )
  }

  if (section === 'supply-gaps') {
    const gapItems = data.supplyGaps.slice(0, 8)
    const gapChartRows = gapItems.flatMap((g) => [
      {
        produce: g.produceName,
        type: 'Ordered Demand',
        quantity: Number(g.orderedQuantity ?? 0),
      },
      {
        produce: g.produceName,
        type: 'Available Stock',
        quantity: Number(g.availableQuantity ?? 0),
      },
      {
        produce: g.produceName,
        type: 'Net Shortage Gap',
        quantity: Number(g.gapScore ?? 0),
      },
    ])

    if (gapChartRows.length === 0) return null

    return (
      <Card
        size="small"
        title="Shortage & Supply Gap Distribution"
        style={{ marginBottom: 16 }}
      >
        <Column
          data={gapChartRows}
          xField="produce"
          yField="quantity"
          colorField="type"
          group
          height={250}
          theme={chartTheme}
          scale={{ color: { range: ['#0284c7', '#16a34a', '#dc2626'] } }}
          legend={{ color: { position: 'top' } }}
        />
      </Card>
    )
  }

  if (section === 'areas') {
    const areaRows = data.areaActivity.slice(0, 8).flatMap((a) => [
      { area: a.area, channel: 'Delivery Orders', count: a.deliveryOrders },
      { area: a.area, channel: 'Pickup Orders', count: a.pickupOrders },
    ])
    if (areaRows.length === 0) return null

    return (
      <Card
        size="small"
        title="Fulfillment Channel Volume by City / Area"
        style={{ marginBottom: 16 }}
      >
        <Column
          data={areaRows}
          xField="area"
          yField="count"
          colorField="channel"
          group
          height={240}
          theme={chartTheme}
          scale={{ color: { range: ['#0284c7', '#7c3aed'] } }}
          legend={{ color: { position: 'top' } }}
        />
      </Card>
    )
  }

  if (section === 'sellers') {
    const sellerRows = data.sellerActivity.slice(0, 8).flatMap((s) => [
      {
        store: s.storeName,
        metric: 'Sold Quantity',
        qty: Number(s.soldQuantity ?? 0),
      },
      {
        store: s.storeName,
        metric: 'Available Stock',
        qty: Number(s.availableStock ?? 0),
      },
    ])
    if (sellerRows.length === 0) return null

    return (
      <Card
        size="small"
        title="Top Stores: Sold Volume vs Remaining Surplus Stock"
        style={{ marginBottom: 16 }}
      >
        <Column
          data={sellerRows}
          xField="store"
          yField="qty"
          colorField="metric"
          group
          height={240}
          theme={chartTheme}
          scale={{ color: { range: ['#166534', '#f59e0b'] } }}
          legend={{ color: { position: 'top' } }}
        />
      </Card>
    )
  }

  const deliveryRows = data.deliveryActivity.slice(0, 8).flatMap((d) => [
    { area: d.area, status: 'Delivered', count: d.deliveredOrders },
    { area: d.area, status: 'Searching Driver', count: d.searchingDriverOrders },
    { area: d.area, status: 'Driver Unavailable', count: d.driverUnavailableOrders },
  ])
  if (deliveryRows.length === 0) return null

  return (
    <Card
      size="small"
      title="Regional Delivery Dispatch & Driver Availability"
      style={{ marginBottom: 16 }}
    >
      <Column
        data={deliveryRows}
        xField="area"
        yField="count"
        colorField="status"
        group
        height={240}
        theme={chartTheme}
        scale={{ color: { range: ['#16a34a', '#f59e0b', '#dc2626'] } }}
        legend={{ color: { position: 'top' } }}
      />
    </Card>
  )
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
    if (section === 'demand') {
      const rows = data.topDemandedProduce.filter((row) =>
        `${row.produceName} ${row.category}`
          .toLowerCase()
          .includes(search.toLowerCase()),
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
        `${row.produceName} ${row.category}`
          .toLowerCase()
          .includes(search.toLowerCase()),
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
      const rows = data.areaActivity.filter((row) =>
        row.area.toLowerCase().includes(search.toLowerCase()),
      )
      return [...rows].sort((a, b) =>
        sort === 'buyers'
          ? b.buyerCount - a.buyerCount
          : b.orderCount - a.orderCount,
      )
    }
    if (section === 'sellers') {
      const rows = data.sellerActivity.filter((row) =>
        `${row.storeName} ${row.city} ${row.district}`
          .toLowerCase()
          .includes(search.toLowerCase()),
      )
      return [...rows].sort((a, b) =>
        sort === 'listings'
          ? b.listingCount - a.listingCount
          : sort === 'stock'
            ? b.availableStock - a.availableStock
            : b.orderCount - a.orderCount,
      )
    }
    const rows = data.deliveryActivity.filter((row) =>
      row.area.toLowerCase().includes(search.toLowerCase()),
    )
    return [...rows].sort((a, b) =>
      sort === 'fees'
        ? b.deliveryFees - a.deliveryFees
        : sort === 'distance'
          ? b.averageDistanceKm - a.averageDistanceKm
          : b.deliveryOrders - a.deliveryOrders,
    )
  }, [data, search, section, sort])

  const options =
    section === 'demand'
      ? [
          { label: 'Highest quantity', value: 'quantity' },
          { label: 'Most buyers', value: 'buyers' },
          { label: 'Most orders', value: 'orders' },
        ]
      : section === 'supply-gaps'
        ? [
            { label: 'Largest gap', value: 'gap' },
            { label: 'Lowest stock', value: 'stock' },
            { label: 'Most affected buyers', value: 'buyers' },
          ]
        : section === 'areas'
          ? [
              { label: 'Most orders', value: 'orders' },
              { label: 'Most buyers', value: 'buyers' },
            ]
          : section === 'sellers'
            ? [
                { label: 'Most orders', value: 'orders' },
                { label: 'Most listings', value: 'listings' },
                { label: 'Most stock', value: 'stock' },
              ]
            : [
                { label: 'Most deliveries', value: 'deliveries' },
                { label: 'Highest fees', value: 'fees' },
                { label: 'Longest distance', value: 'distance' },
              ]

  const exportRows = () =>
    exportCsv(
      `surplify-${section}-${days}days.csv`,
      result as unknown as Record<string, unknown>[],
    )

  let columns
  if (section === 'demand') {
    columns = [
      { title: 'Produce', dataIndex: 'produceName' },
      {
        title: 'Category',
        dataIndex: 'category',
        render: (value: string) => <Tag color="green">{value}</Tag>,
      },
      { title: 'Unit', dataIndex: 'unit' },
      { title: 'Ordered Qty', dataIndex: 'orderedQuantity' },
      { title: 'Orders', dataIndex: 'orderCount' },
      { title: 'Buyers', dataIndex: 'buyerCount' },
      { title: 'Available Stock', dataIndex: 'availableQuantity' },
      {
        title: 'Avg Price',
        dataIndex: 'averagePrice',
        render: (value: number) => `LKR ${Number(value).toFixed(2)}`,
      },
    ]
  } else if (section === 'supply-gaps') {
    columns = [
      { title: 'Produce', dataIndex: 'produceName' },
      { title: 'Category', dataIndex: 'category' },
      { title: 'Unit', dataIndex: 'unit' },
      { title: 'Available Stock', dataIndex: 'availableQuantity' },
      { title: 'Ordered Qty', dataIndex: 'orderedQuantity' },
      {
        title: 'Shortage',
        dataIndex: 'gapScore',
        render: (value: number, row: { unit: string }) => (
          <Typography.Text type="danger" strong>
            {Number(value).toFixed(1)} {row.unit}
          </Typography.Text>
        ),
      },
      { title: 'Sellers', dataIndex: 'sellerCount' },
      { title: 'Affected Buyers', dataIndex: 'affectedBuyerCount' },
    ]
  } else if (section === 'areas') {
    columns = [
      { title: 'City / Area', dataIndex: 'area' },
      { title: 'Orders', dataIndex: 'orderCount' },
      { title: 'Buyers', dataIndex: 'buyerCount' },
      { title: 'Seller Stores', dataIndex: 'sellerStoreCount' },
      { title: 'Available Stock', dataIndex: 'availableStock' },
      { title: 'Completed', dataIndex: 'completedOrders' },
      { title: 'Delivery', dataIndex: 'deliveryOrders' },
      { title: 'Pickup', dataIndex: 'pickupOrders' },
      { title: 'Top Produce', dataIndex: 'topProduce' },
    ]
  } else if (section === 'sellers') {
    columns = [
      { title: 'Store', dataIndex: 'storeName' },
      { title: 'City', dataIndex: 'city' },
      { title: 'District', dataIndex: 'district' },
      {
        title: 'Status',
        dataIndex: 'status',
        render: (value: string) => (
          <Tag
            color={
              value === 'Approved'
                ? 'green'
                : value === 'Pending'
                  ? 'orange'
                  : 'red'
            }
          >
            {value}
          </Tag>
        ),
      },
      { title: 'Listings', dataIndex: 'listingCount' },
      { title: 'Available Stock', dataIndex: 'availableStock' },
      { title: 'Orders', dataIndex: 'orderCount' },
      { title: 'Sold Qty', dataIndex: 'soldQuantity' },
      {
        title: 'Order Value',
        dataIndex: 'orderValue',
        render: (value: number) => `LKR ${Number(value).toFixed(2)}`,
      },
    ]
  } else {
    columns = [
      { title: 'City / Area', dataIndex: 'area' },
      { title: 'Delivery Orders', dataIndex: 'deliveryOrders' },
      { title: 'Pickup Orders', dataIndex: 'pickupOrders' },
      { title: 'Delivered', dataIndex: 'deliveredOrders' },
      { title: 'Searching Driver', dataIndex: 'searchingDriverOrders' },
      { title: 'Driver Unavailable', dataIndex: 'driverUnavailableOrders' },
      {
        title: 'Avg Distance',
        dataIndex: 'averageDistanceKm',
        render: (value: number) => `${Number(value).toFixed(2)} km`,
      },
      {
        title: 'Delivery Fees',
        dataIndex: 'deliveryFees',
        render: (value: number) => `LKR ${Number(value).toFixed(2)}`,
      },
      {
        title: 'Problem Rate',
        dataIndex: 'deliveryProblemRate',
        render: (value: number) => `${(Number(value) * 100).toFixed(1)}%`,
      },
    ]
  }

  return (
    <Card
      title={
        <div>
          <Typography.Text strong>{titleFor(section)}</Typography.Text>
          <br />
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>
            {subtitleFor(section)}
          </Typography.Text>
        </div>
      }
      extra={
        <SectionTools
          value={sort}
          options={options}
          onChange={onSort}
          search={search}
          onSearch={onSearch}
          onExport={exportRows}
          hasData={result.length > 0}
        />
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
        dataSource={result as unknown as Record<string, unknown>[]}
        loading={loading}
        columns={columns as never}
        scroll={{ x: 'max-content' }}
        pagination={{
          pageSize: 10,
          showSizeChanger: true,
          showTotal: (total, range) => `Showing ${range[0]}-${range[1]} of ${total}`,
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
      <Card title="Category Demand Trends" style={{ marginTop: 16 }}>
        <Table
          rowKey="category"
          dataSource={data.categoryTrends}
          scroll={{ x: 'max-content' }}
          pagination={false}
          columns={[
            { title: 'Category', dataIndex: 'category' },
            { title: 'Current Qty', dataIndex: 'currentQuantity' },
            { title: 'Previous Qty', dataIndex: 'previousQuantity' },
            { title: 'Change', dataIndex: 'changeQuantity' },
            {
              title: 'Change %',
              dataIndex: 'changePercentage',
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
      <Card title="AI & Community Production Recommendations" style={{ marginTop: 16 }}>
        <Table<ProductionRecommendation>
          rowKey={(row) => `${row.area}-${row.produceName}`}
          dataSource={data.productionRecommendations}
          scroll={{ x: 'max-content' }}
          pagination={{ pageSize: 10 }}
          columns={[
            { title: 'Area', dataIndex: 'area' },
            { title: 'Produce', dataIndex: 'produceName' },
            {
              title: 'Ordered',
              dataIndex: 'orderedQuantity',
              render: (value: number, row: ProductionRecommendation) =>
                `${value} ${row.unit}`,
            },
            {
              title: 'Available',
              dataIndex: 'availableQuantity',
              render: (value: number, row: ProductionRecommendation) =>
                `${value} ${row.unit}`,
            },
            {
              title: 'Shortage',
              dataIndex: 'shortageQuantity',
              render: (value: number, row: ProductionRecommendation) =>
                `${Number(value).toFixed(1)} ${row.unit}`,
            },
            { title: 'Affected Buyers', dataIndex: 'affectedBuyerCount' },
            { title: 'Recommendation', dataIndex: 'recommendation' },
            { title: 'Reason', dataIndex: 'reason' },
          ]}
        />
      </Card>
    )
  }

  if (section === 'areas') {
    return (
      <Card title="Community Support Priorities" style={{ marginTop: 16 }}>
        <Table
          rowKey="area"
          dataSource={data.supportPriorities}
          scroll={{ x: 'max-content' }}
          pagination={{ pageSize: 10 }}
          columns={[
            { title: 'Area', dataIndex: 'area' },
            {
              title: 'Priority',
              dataIndex: 'priority',
              render: (value: string) => (
                <Tag color={value === 'High' ? 'red' : 'gold'}>{value}</Tag>
              ),
            },
            { title: 'Shortage', dataIndex: 'shortageQuantity' },
            { title: 'Affected Buyers', dataIndex: 'affectedBuyerCount' },
            { title: 'Sellers', dataIndex: 'sellerCount' },
            { title: 'Delivery Problems', dataIndex: 'deliveryProblemCount' },
          ]}
        />
      </Card>
    )
  }

  if (section === 'sellers') {
    return (
      <Card title="Estimated Surplus / At-Risk Stock" style={{ marginTop: 16 }}>
        <Typography.Paragraph type="secondary" style={{ marginBottom: 12 }}>
          Estimated surplus equals current available stock minus recent ordered quantity. Highlighted items may benefit from near-expiry promotional outreach.
        </Typography.Paragraph>
        <Table<SellerSurplus>
          rowKey={(row) => `${row.storeId}-${row.produceId}`}
          dataSource={data.sellerSurplus}
          scroll={{ x: 'max-content' }}
          pagination={{ pageSize: 10 }}
          columns={[
            { title: 'Store', dataIndex: 'storeName' },
            { title: 'City', dataIndex: 'city' },
            { title: 'Produce', dataIndex: 'produceName' },
            { title: 'Category', dataIndex: 'category' },
            {
              title: 'Available',
              dataIndex: 'availableQuantity',
              render: (value: number, row: SellerSurplus) =>
                `${value} ${row.unit}`,
            },
            { title: 'Recent Ordered', dataIndex: 'recentOrderedQuantity' },
            {
              title: 'Est. Surplus',
              dataIndex: 'estimatedSurplus',
              render: (value: number, row: SellerSurplus) => (
                <Typography.Text strong type={value > 10 ? 'warning' : undefined}>
                  {Number(value).toFixed(1)} {row.unit}
                </Typography.Text>
              ),
            },
            {
              title: 'Expiry',
              dataIndex: 'expiryDate',
              render: (value: string) => new Date(value).toLocaleDateString(),
            },
          ]}
        />
      </Card>
    )
  }

  return null
}

export function CommunityIntelligencePage({
  section,
}: {
  section: CommunitySection
}) {
  const { idToken } = useAuth()
  const { mode } = useThemeMode()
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
  const chartTheme = mode === 'dark' ? 'classicDark' : 'classic'

  return (
    <div className="community-intelligence-page">
      <div
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          gap: 16,
          marginBottom: 20,
          flexWrap: 'wrap',
        }}
      >
        <div>
          <Typography.Title
            level={3}
            style={{ margin: 0, fontWeight: 800, color: 'var(--color-text)' }}
          >
            {titleFor(section)}
          </Typography.Title>
          <Typography.Text style={{ color: 'var(--color-text-muted)', fontSize: 13 }}>
            Community Intelligence & Supply-Demand Analytics
          </Typography.Text>
        </div>
        <Space wrap>
          <Select
            value={days}
            options={[
              { label: '7 days', value: 7 },
              { label: '30 days', value: 30 },
              { label: '90 days', value: 90 },
            ]}
            onChange={setDays}
          />
          <Button
            icon={<ReloadOutlined spin={analyticsQuery.isFetching} />}
            onClick={() => void analyticsQuery.refetch()}
          />
          <Button icon={<FilePdfOutlined />} onClick={() => globalThis.print()}>
            PDF Report
          </Button>
        </Space>
      </div>

      {analyticsQuery.isError && (
        <Alert
          type="error"
          showIcon
          message="Community analytics could not be loaded."
          description={
            analyticsQuery.error instanceof Error
              ? analyticsQuery.error.message
              : 'Check the API connection and try again.'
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
            chartTheme={chartTheme}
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
