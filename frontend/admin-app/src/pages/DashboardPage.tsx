import { Card, Col, Row, Statistic, Typography } from 'antd'
import { useQuery } from '@tanstack/react-query'
import { useAuth } from '../auth/AuthContext'
import { getAllUsers } from '../api/admin'
import { getAllProduce } from '../api/produce'
import { getStores } from '../api/seller'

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
    </div>
  )
}
