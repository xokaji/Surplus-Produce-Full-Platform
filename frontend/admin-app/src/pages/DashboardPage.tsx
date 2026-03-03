import { Pie, Column } from '@ant-design/plots'
import { Button, Card, Col, Row, Segmented, Space, Statistic, Table, Tag, Typography } from 'antd'
import { useQuery } from '@tanstack/react-query'
import { useMemo, useState } from 'react'
import { useAuth } from '../auth/AuthContext'
import { getAllUsers } from '../api/admin'
import { getAllProduce } from '../api/produce'
import { getStores } from '../api/seller'
import type { ApiUser, Produce, SellerStore } from '../api/types'

type StoreStatusFilter = 'all' | 0 | 1 | 2
type CategoryFilter = 'all' | 0 | 1 | 2 | 3
type DaysFilter = 7 | 30 | 90
type PlotLike = {
  on: (event: string, handler: (evt: unknown) => void) => void
}

export function DashboardPage() {
  const { idToken } = useAuth()
  if (!idToken) throw new Error('Missing auth token')
  const [windowDays, setWindowDays] = useState<DaysFilter>(30)
  const [storeStatusFilter, setStoreStatusFilter] = useState<StoreStatusFilter>('all')
  const [categoryFilter, setCategoryFilter] = useState<CategoryFilter>('all')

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

  const users = usersQuery.data ?? []
  const produce = produceQuery.data ?? []
  const stores = storesQuery.data ?? []

  const windowStart = useMemo(() => {
    const now = new Date()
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

  const usersInWindow = useMemo(() => users.filter((u) => isInWindow(u.createdAt)), [users, windowStart])
  const produceInWindow = useMemo(
    () => produce.filter((p) => isInWindow(p.createdAt)),
    [produce, windowStart],
  )
  const storesInWindow = useMemo(
    () => stores.filter((s) => isInWindow(s.createdAt)),
    [stores, windowStart],
  )

  const suspendedUsers = usersInWindow.filter((u) => u.isSuspended).length
  const publishedProduce = produceInWindow.filter((p) => p.visibilityStatus === 1).length
  const pendingStores = storesInWindow.filter((s) => s.status === 0).length
  const approvedStores = storesInWindow.filter((s) => s.status === 1).length
  const rejectedStores = storesInWindow.filter((s) => s.status === 2).length

  const storePieData = useMemo(
    () => [
      { label: 'Pending', value: pendingStores, status: 0, color: '#F59E0B' },
      { label: 'Approved', value: approvedStores, status: 1, color: '#10B981' },
      { label: 'Rejected', value: rejectedStores, status: 2, color: '#EF4444' },
    ],
    [pendingStores, approvedStores, rejectedStores],
  )

  const produceCategoryData = useMemo(() => {
    const counts = {
      vegetables: 0,
      fruits: 0,
      dairy: 0,
      bakery: 0,
    }
    for (const item of produceInWindow) {
      if (item.category === 0) counts.vegetables += 1
      else if (item.category === 1) counts.fruits += 1
      else if (item.category === 2) counts.dairy += 1
      else if (item.category === 3) counts.bakery += 1
    }
    return [
      { label: 'Vegetables', value: counts.vegetables, category: 0, color: '#22C55E' },
      { label: 'Fruits', value: counts.fruits, category: 1, color: '#F97316' },
      { label: 'Dairy', value: counts.dairy, category: 2, color: '#3B82F6' },
      { label: 'Bakery', value: counts.bakery, category: 3, color: '#A855F7' },
    ]
  }, [produceInWindow])

  const latestUsers = useMemo(
    () => {
      const sorted = [...usersInWindow]
      sorted.sort((a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime())
      return sorted.slice(0, 5)
    },
    [usersInWindow],
  )

  const filteredStoreRows = useMemo(
    () => {
      const list =
        storeStatusFilter === 'all'
          ? storesInWindow
          : storesInWindow.filter((s) => s.status === storeStatusFilter)
      return list
        .sort(
          (a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime(),
        )
        .slice(0, 5)
    },
    [storesInWindow, storeStatusFilter],
  )

  const filteredExpiringSoon = useMemo(
    () => {
      const list =
        categoryFilter === 'all'
          ? produceInWindow
          : produceInWindow.filter((p) => p.category === categoryFilter)
      return [...list]
        .sort(
          (a, b) =>
            new Date(a.expiryDate).getTime() - new Date(b.expiryDate).getTime(),
        )
        .slice(0, 5)
    },
    [produceInWindow, categoryFilter],
  )

  const storeStatusTitle = (() => {
    if (storeStatusFilter === 'all') return 'Latest seller stores'
    if (storeStatusFilter === 0) return 'Pending seller stores'
    if (storeStatusFilter === 1) return 'Approved seller stores'
    return 'Rejected seller stores'
  })()

  const categoryTitle = (() => {
    if (categoryFilter === 'all') return 'Produce expiring soon'
    const categoryLabel = produceCategoryData.find((x) => x.category === categoryFilter)?.label ?? ''
    return `Produce expiring soon (${categoryLabel})`
  })()

  return (
    <div>
      <Typography.Title level={3} style={{ marginTop: 0 }}>
        Dashboard
      </Typography.Title>
      <Space style={{ marginBottom: 12 }} align="center">
        <Typography.Text type="secondary">Activity window</Typography.Text>
        <Segmented<DaysFilter>
          options={[
            { label: '7 days', value: 7 },
            { label: '30 days', value: 30 },
            { label: '90 days', value: 90 },
          ]}
          value={windowDays}
          onChange={(v) => setWindowDays(v)}
        />
      </Space>

      <Row gutter={[16, 16]}>
        <Col xs={24} md={8}>
          <Card>
            <Statistic title="Users (window)" value={usersInWindow.length} />
          </Card>
        </Col>
        <Col xs={24} md={8}>
          <Card>
            <Statistic title="Suspended users" value={suspendedUsers} />
          </Card>
        </Col>
        <Col xs={24} md={8}>
          <Card>
            <Statistic title="Produce (window)" value={produceInWindow.length} />
          </Card>
        </Col>
        <Col xs={24} md={8}>
          <Card>
            <Statistic title="Published produce" value={publishedProduce} />
          </Card>
        </Col>
        <Col xs={24} md={8}>
          <Card>
            <Statistic title="Seller stores (Pending)" value={pendingStores} />
          </Card>
        </Col>
        <Col xs={24} md={8}>
          <Card>
            <Statistic
              title="Stores (Approved / Rejected)"
              value={`${approvedStores} / ${rejectedStores}`}
            />
          </Card>
        </Col>
      </Row>

      <Row gutter={[16, 16]} style={{ marginTop: 16 }}>
        <Col xs={24} lg={12}>
          <Card
            title="Seller store status (Pie)"
            extra={
              storeStatusFilter === 'all' ? null : (
                <Button type="link" size="small" onClick={() => setStoreStatusFilter('all')}>
                  Clear filter
                </Button>
              )
            }
            styles={{ body: { paddingTop: 12 } }}
          >
            <Pie
              data={storePieData}
              angleField="value"
              colorField="label"
              radius={0.88}
              innerRadius={0.56}
              legend={{ color: { position: 'bottom', itemMarker: 'circle' } }}
              label={{ text: 'value', style: { fontWeight: 600 } }}
              tooltip={{ title: 'label' }}
              scale={{ color: { range: storePieData.map((d) => d.color) } }}
              state={{
                active: { lineWidth: 1, stroke: '#fff' },
              }}
              interactions={[{ type: 'element-active' }]}
              animation={{ appear: { animation: 'wave-in', duration: 600 } }}
              onReady={(plot: PlotLike) => {
                plot.on('element:click', (evt: unknown) => {
                  const status = (evt as { data?: { data?: { status?: unknown } } })?.data?.data?.status
                  if (status !== 0 && status !== 1 && status !== 2) return
                  setStoreStatusFilter((prev) =>
                    prev === status ? 'all' : status,
                  )
                })
              }}
            />
            <Typography.Text type="secondary">
              Click a slice to filter the store table.
            </Typography.Text>
          </Card>
        </Col>

        <Col xs={24} lg={12}>
          <Card
            title="Produce by category (Bar)"
            extra={
              categoryFilter === 'all' ? null : (
                <Button type="link" size="small" onClick={() => setCategoryFilter('all')}>
                  Clear filter
                </Button>
              )
            }
            styles={{ body: { paddingTop: 12 } }}
          >
            <Column
              data={produceCategoryData}
              xField="label"
              yField="value"
              colorField="label"
              axis={{
                y: {
                  title: 'Products',
                },
                x: {
                  title: 'Category',
                },
              }}
              legend={{ color: { position: 'bottom' } }}
              scale={{ color: { range: produceCategoryData.map((d) => d.color) } }}
              label={{ text: 'value', style: { fill: '#0F172A', fontWeight: 600 } }}
              state={{
                active: { stroke: '#0F172A', lineWidth: 1 },
              }}
              interactions={[{ type: 'element-active' }]}
              animation={{ appear: { animation: 'grow-in-y', duration: 600 } }}
              onReady={(plot: PlotLike) => {
                plot.on('element:click', (evt: unknown) => {
                  const category = (evt as { data?: { data?: { category?: unknown } } })?.data?.data?.category
                  if (category !== 0 && category !== 1 && category !== 2 && category !== 3) return
                  setCategoryFilter((prev) =>
                    prev === category ? 'all' : category,
                  )
                })
              }}
            />
            <Typography.Text type="secondary">
              Click a bar to filter the expiring-produce table.
            </Typography.Text>
          </Card>
        </Col>

        <Col xs={24} lg={12}>
          <Card title="Latest users" styles={{ body: { paddingTop: 8 } }}>
            <Table<ApiUser>
              rowKey={(u) => u.id}
              size="small"
              pagination={false}
              dataSource={latestUsers}
              columns={[
                { title: 'Name', dataIndex: 'name' },
                { title: 'Email', dataIndex: 'email' },
                {
                  title: 'Status',
                  render: (_, u) =>
                    u.isSuspended ? (
                      <Tag color="red">Suspended</Tag>
                    ) : (
                      <Tag color="green">Active</Tag>
                    ),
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

        <Col xs={24} lg={12}>
          <Card title={storeStatusTitle} styles={{ body: { paddingTop: 8 } }}>
            <Table<SellerStore>
              rowKey={(s) => s.id}
              size="small"
              pagination={false}
              dataSource={filteredStoreRows}
              columns={[
                { title: 'Store', dataIndex: 'storeName' },
                { title: 'Owner', dataIndex: 'ownerFullName' },
                { title: 'City', dataIndex: 'city' },
                {
                  title: 'Status',
                  dataIndex: 'status',
                  render: (v: number) => {
                    if (v === 0) return <Tag color="gold">Pending</Tag>
                    if (v === 1) return <Tag color="green">Approved</Tag>
                    if (v === 2) return <Tag color="red">Rejected</Tag>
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

        <Col xs={24}>
          <Card title={categoryTitle} styles={{ body: { paddingTop: 8 } }}>
            <Table<Produce>
              rowKey={(p) => p.id}
              size="small"
              pagination={false}
              dataSource={filteredExpiringSoon}
              columns={[
                { title: 'Title', dataIndex: 'title' },
                {
                  title: 'Category',
                  dataIndex: 'category',
                  render: (v: number) => {
                    if (v === 0) return 'Vegetables'
                    if (v === 1) return 'Fruits'
                    if (v === 2) return 'Dairy'
                    if (v === 3) return 'Bakery'
                    return 'Unknown'
                  },
                },
                { title: 'Price', dataIndex: 'price' },
                { title: 'Stock', dataIndex: 'stockQuantity' },
                {
                  title: 'Expiry',
                  dataIndex: 'expiryDate',
                  render: (v) => new Date(v).toLocaleDateString(),
                },
                {
                  title: 'Visibility',
                  dataIndex: 'visibilityStatus',
                  render: (v) => {
                    if (v === 1) return <Tag color="green">Published</Tag>
                    if (v === 0) return <Tag>Draft</Tag>
                    if (v === 2) return <Tag color="orange">OutOfStock</Tag>
                    if (v === 3) return <Tag color="red">Unpublished</Tag>
                    return <Tag>Unknown</Tag>
                  },
                },
              ]}
            />
          </Card>
        </Col>
      </Row>
    </div>
  )
}
