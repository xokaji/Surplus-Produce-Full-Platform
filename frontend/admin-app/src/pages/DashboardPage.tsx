import { Card, Col, Row, Statistic, Table, Tag, Typography } from 'antd'
import { useQuery } from '@tanstack/react-query'
import { useMemo } from 'react'
import { useAuth } from '../auth/AuthContext'
import { getAllUsers } from '../api/admin'
import { getAllProduce } from '../api/produce'
import { getStores } from '../api/seller'
import type { ApiUser, Produce, SellerStore } from '../api/types'

export function DashboardPage() {
  const { idToken } = useAuth()
  if (!idToken) throw new Error('Missing auth token')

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

  const suspendedUsers = users.filter((u) => u.isSuspended).length
  const publishedProduce = produce.filter((p) => p.visibilityStatus === 1).length
  const pendingStores = stores.filter((s) => s.status === 0).length
  const approvedStores = stores.filter((s) => s.status === 1).length
  const rejectedStores = stores.filter((s) => s.status === 2).length

  const latestUsers = useMemo(
    () =>
      [...users]
        .sort(
          (a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime(),
        )
        .slice(0, 5),
    [users],
  )

  const pendingStoreRows = useMemo(
    () =>
      stores
        .filter((s) => s.status === 0)
        .sort(
          (a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime(),
        )
        .slice(0, 5),
    [stores],
  )

  const expiringSoon = useMemo(
    () =>
      [...produce]
        .sort(
          (a, b) =>
            new Date(a.expiryDate).getTime() - new Date(b.expiryDate).getTime(),
        )
        .slice(0, 5),
    [produce],
  )

  return (
    <div>
      <Typography.Title level={3} style={{ marginTop: 0 }}>
        Dashboard
      </Typography.Title>

      <Row gutter={[16, 16]}>
        <Col xs={24} md={8}>
          <Card>
            <Statistic title="Total users" value={users.length} />
          </Card>
        </Col>
        <Col xs={24} md={8}>
          <Card>
            <Statistic title="Suspended users" value={suspendedUsers} />
          </Card>
        </Col>
        <Col xs={24} md={8}>
          <Card>
            <Statistic title="Total produce" value={produce.length} />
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
          <Card title="Pending seller stores" styles={{ body: { paddingTop: 8 } }}>
            <Table<SellerStore>
              rowKey={(s) => s.id}
              size="small"
              pagination={false}
              dataSource={pendingStoreRows}
              columns={[
                { title: 'Store', dataIndex: 'storeName' },
                { title: 'Owner', dataIndex: 'ownerFullName' },
                { title: 'City', dataIndex: 'city' },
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
          <Card title="Produce expiring soon" styles={{ body: { paddingTop: 8 } }}>
            <Table<Produce>
              rowKey={(p) => p.id}
              size="small"
              pagination={false}
              dataSource={expiringSoon}
              columns={[
                { title: 'Title', dataIndex: 'title' },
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
