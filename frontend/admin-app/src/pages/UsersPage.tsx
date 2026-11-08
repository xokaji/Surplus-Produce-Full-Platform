import {
  CheckCircleOutlined,
  DownloadOutlined,
  EyeOutlined,
  ReloadOutlined,
  SearchOutlined,
  StopOutlined,
  TeamOutlined,
  UserOutlined,
} from '@ant-design/icons'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import {
  Alert,
  Avatar,
  Button,
  Card,
  Col,
  Descriptions,
  Drawer,
  Empty,
  Image,
  Input,
  Popconfirm,
  Row,
  Select,
  Space,
  Statistic,
  Table,
  Tag,
  Typography,
  message,
} from 'antd'
import { useMemo, useState } from 'react'
import { activateUser, getAllUsers, suspendUser } from '../api/admin'
import { resolveMediaUrl } from '../api/resolveUrl'
import type { ApiUser } from '../api/types'
import { useAuth } from '../auth/AuthContext'
import { exportCsv } from '../utils/exportCsv'

type UserStatusFilter = 'all' | 'active' | 'suspended'

function formatUserMode(mode: number) {
  if (mode === 0) return 'Buyer'
  if (mode === 1) return 'Seller'
  if (mode === 2) return 'Driver'
  return String(mode)
}

export function UsersPage() {
  const { idToken } = useAuth()
  const qc = useQueryClient()

  const [search, setSearch] = useState('')
  const [statusFilter, setStatusFilter] = useState<UserStatusFilter>('all')
  const [selectedId, setSelectedId] = useState<string | null>(null)
  const [actingId, setActingId] = useState<string | null>(null)

  const usersQuery = useQuery({
    queryKey: ['users'],
    queryFn: () => getAllUsers(idToken!),
    enabled: Boolean(idToken),
  })

  const data = useMemo(() => usersQuery.data ?? [], [usersQuery.data])

  const selected = useMemo(
    () => data.find((u) => u.id === selectedId) ?? null,
    [data, selectedId],
  )

  const suspendMutation = useMutation({
    mutationFn: async (id: string) => {
      setActingId(id)
      await suspendUser(idToken!, id)
    },
    onSuccess: async () => {
      message.success('User account suspended')
      await Promise.all([
        qc.invalidateQueries({ queryKey: ['users'] }),
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] }),
      ])
    },
    onError: (err: unknown) => {
      const msg =
        (err as { response?: { data?: { message?: string } } })?.response?.data
          ?.message ??
        (err instanceof Error ? err.message : 'Failed to suspend user')
      message.error(msg)
    },
    onSettled: () => setActingId(null),
  })

  const activateMutation = useMutation({
    mutationFn: async (id: string) => {
      setActingId(id)
      await activateUser(idToken!, id)
    },
    onSuccess: async () => {
      message.success('User account activated')
      await Promise.all([
        qc.invalidateQueries({ queryKey: ['users'] }),
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] }),
      ])
    },
    onError: (err: unknown) => {
      const msg =
        (err as { response?: { data?: { message?: string } } })?.response?.data
          ?.message ??
        (err instanceof Error ? err.message : 'Failed to activate user')
      message.error(msg)
    },
    onSettled: () => setActingId(null),
  })

  const stats = useMemo(() => {
    const suspended = data.filter((u) => u.isSuspended).length
    const completed = data.filter((u) => u.profileCompleted).length
    return {
      total: data.length,
      active: data.length - suspended,
      suspended,
      completed,
    }
  }, [data])

  const filteredUsers = useMemo(() => {
    const q = search.trim().toLowerCase()
    return data.filter((u) => {
      if (statusFilter === 'active' && u.isSuspended) return false
      if (statusFilter === 'suspended' && !u.isSuspended) return false

      if (q) {
        const haystack = [
          u.name,
          u.email,
          u.phone,
          u.city,
          u.firebaseUid,
          u.id,
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase()
        if (!haystack.includes(q)) return false
      }
      return true
    })
  }, [data, statusFilter, search])

  const handleExportCsv = () => {
    exportCsv(
      `surplify-users-${statusFilter}.csv`,
      filteredUsers.map((u) => ({
        UserId: u.id,
        FirebaseUid: u.firebaseUid,
        Name: u.name,
        Email: u.email,
        Phone: u.phone,
        City: u.city,
        Country: u.country,
        ProfileCompleted: u.profileCompleted ? 'Yes' : 'No',
        LastActiveMode: formatUserMode(u.lastActiveMode),
        Status: u.isSuspended ? 'Suspended' : 'Active',
        CreatedAt: u.createdAt,
      })),
    )
  }

  return (
    <div>
      {/* KPI Strip */}
      <Row gutter={[14, 14]} style={{ marginBottom: 16 }}>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Total Users"
              value={stats.total}
              prefix={<TeamOutlined />}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Active Accounts"
              value={stats.active}
              valueStyle={{ color: '#16a34a' }}
              prefix={<CheckCircleOutlined />}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Suspended Accounts"
              value={stats.suspended}
              valueStyle={{ color: stats.suspended > 0 ? '#dc2626' : undefined }}
              prefix={<StopOutlined />}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic title="Completed Profiles" value={stats.completed} />
          </Card>
        </Col>
      </Row>

      {usersQuery.isError && (
        <Alert
          type="error"
          showIcon
          style={{ marginBottom: 16 }}
          message="Failed to load users"
          description={
            usersQuery.error instanceof Error
              ? usersQuery.error.message
              : 'Unable to fetch user directory.'
          }
          action={
            <Button size="small" danger onClick={() => void usersQuery.refetch()}>
              Retry
            </Button>
          }
        />
      )}

      <Card styles={{ body: { padding: 18 } }}>
        {/* Filter Toolbar */}
        <div
          style={{
            display: 'flex',
            justifyContent: 'space-between',
            alignItems: 'center',
            flexWrap: 'wrap',
            gap: 12,
            marginBottom: 16,
          }}
        >
          <Space wrap>
            <Input
              allowClear
              prefix={<SearchOutlined style={{ color: 'var(--color-text-muted)' }} />}
              placeholder="Search name, email, phone, city, or UID..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              style={{ width: 290 }}
            />
            <Select<UserStatusFilter>
              value={statusFilter}
              onChange={setStatusFilter}
              style={{ width: 170 }}
              options={[
                { label: 'All Accounts', value: 'all' },
                { label: 'Active Only', value: 'active' },
                { label: 'Suspended Only', value: 'suspended' },
              ]}
            />
          </Space>

          <Space>
            <Button
              icon={<DownloadOutlined />}
              disabled={filteredUsers.length === 0}
              onClick={handleExportCsv}
            >
              Export CSV
            </Button>
            <Button
              icon={<ReloadOutlined spin={usersQuery.isFetching} />}
              onClick={() => void usersQuery.refetch()}
            />
          </Space>
        </div>

        {/* Users Table */}
        <Table<ApiUser>
          rowKey={(u) => u.id}
          loading={usersQuery.isLoading}
          dataSource={filteredUsers}
          scroll={{ x: 'max-content' }}
          rowClassName="clickable-row"
          onRow={(u) => ({
            onClick: () => setSelectedId(u.id),
          })}
          pagination={{
            pageSize: 10,
            showSizeChanger: true,
            showTotal: (total, range) =>
              `Showing ${range[0]}-${range[1]} of ${total} users`,
          }}
          locale={{
            emptyText: (
              <Empty
                image={Empty.PRESENTED_IMAGE_SIMPLE}
                description="No users match your search criteria"
              />
            ),
          }}
          columns={[
            {
              title: 'User',
              render: (_, u) => {
                const avatarSrc = resolveMediaUrl(u.profileImageUrl)
                return (
                  <Space size={10}>
                    <Avatar src={avatarSrc} icon={<UserOutlined />} />
                    <div>
                      <Typography.Text strong style={{ display: 'block' }}>
                        {u.name || 'Unnamed User'}
                      </Typography.Text>
                      <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                        {u.email || '-'}
                      </Typography.Text>
                    </div>
                  </Space>
                )
              },
            },
            {
              title: 'Phone',
              dataIndex: 'phone',
              render: (v: string) => v || '-',
            },
            {
              title: 'City',
              dataIndex: 'city',
              render: (v: string) => v || '-',
            },
            {
              title: 'Active Mode',
              dataIndex: 'lastActiveMode',
              render: (mode: number) => (
                <Tag
                  color={mode === 1 ? 'green' : mode === 2 ? 'blue' : 'default'}
                >
                  {formatUserMode(mode)}
                </Tag>
              ),
            },
            {
              title: 'Profile',
              dataIndex: 'profileCompleted',
              render: (v: boolean) =>
                v ? <Tag color="success">Complete</Tag> : <Tag>Incomplete</Tag>,
            },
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
              sorter: (a, b) =>
                new Date(a.createdAt).getTime() - new Date(b.createdAt).getTime(),
              defaultSortOrder: 'descend',
              render: (v: string) => new Date(v).toLocaleDateString(),
            },
            {
              title: 'Actions',
              fixed: 'right',
              render: (_, u) => {
                const isRowLoading = actingId === u.id
                return (
                  <Space
                    size={6}
                    onClick={(e) => {
                      e.stopPropagation()
                    }}
                  >
                    <Button
                      size="small"
                      icon={<EyeOutlined />}
                      onClick={() => setSelectedId(u.id)}
                    >
                      Inspect
                    </Button>
                    {u.isSuspended ? (
                      <Popconfirm
                        title="Re-activate this user account?"
                        description="Restores marketplace access for this account."
                        okText="Activate"
                        onConfirm={() => activateMutation.mutate(u.id)}
                      >
                        <Button size="small" loading={isRowLoading}>
                          Activate
                        </Button>
                      </Popconfirm>
                    ) : (
                      <Popconfirm
                        title="Suspend this user account?"
                        description="Immediately blocks checkout, listing creation, and API actions."
                        okText="Suspend"
                        okButtonProps={{ danger: true }}
                        onConfirm={() => suspendMutation.mutate(u.id)}
                      >
                        <Button size="small" danger loading={isRowLoading}>
                          Suspend
                        </Button>
                      </Popconfirm>
                    )}
                  </Space>
                )
              },
            },
          ]}
        />
      </Card>

      {/* Live User Details Drawer */}
      <Drawer
        title={selected ? `User Profile - ${selected.name || selected.email}` : 'User Details'}
        width={540}
        open={Boolean(selected)}
        onClose={() => setSelectedId(null)}
        extra={
          selected ? (
            <Space>
              {selected.isSuspended ? (
                <Popconfirm
                  title="Activate this user account?"
                  onConfirm={() => activateMutation.mutate(selected.id)}
                >
                  <Button
                    type="primary"
                    loading={actingId === selected.id && activateMutation.isPending}
                  >
                    Activate
                  </Button>
                </Popconfirm>
              ) : (
                <Popconfirm
                  title="Suspend this user account?"
                  okButtonProps={{ danger: true }}
                  onConfirm={() => suspendMutation.mutate(selected.id)}
                >
                  <Button
                    danger
                    loading={actingId === selected.id && suspendMutation.isPending}
                  >
                    Suspend
                  </Button>
                </Popconfirm>
              )}
            </Space>
          ) : null
        }
      >
        {selected && (
          <Space direction="vertical" size={16} style={{ width: '100%' }}>
            {resolveMediaUrl(selected.profileImageUrl) && (
              <Image
                width={110}
                height={110}
                src={resolveMediaUrl(selected.profileImageUrl)}
                alt="User profile"
                style={{ borderRadius: 14, objectFit: 'cover' }}
              />
            )}
            <Descriptions bordered size="small" column={1}>
              <Descriptions.Item label="Account Status">
                {selected.isSuspended ? (
                  <Tag color="error">Suspended</Tag>
                ) : (
                  <Tag color="success">Active</Tag>
                )}
              </Descriptions.Item>
              <Descriptions.Item label="User ID">
                <Typography.Text copyable>{selected.id}</Typography.Text>
              </Descriptions.Item>
              <Descriptions.Item label="Firebase UID">
                <Typography.Text copyable>{selected.firebaseUid}</Typography.Text>
              </Descriptions.Item>
              <Descriptions.Item label="Full Name">
                {selected.name || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Email">
                {selected.email || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Phone">
                {selected.phone || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Street Address">
                {selected.addressLine1 || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="City">
                {selected.city || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Postal Code">
                {selected.postalCode || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Country">
                {selected.country || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Last Active Role">
                <Tag>{formatUserMode(selected.lastActiveMode)}</Tag>
              </Descriptions.Item>
              <Descriptions.Item label="Profile Completed">
                {selected.profileCompleted ? 'Yes' : 'No'}
              </Descriptions.Item>
              <Descriptions.Item label="Created At">
                {new Date(selected.createdAt).toLocaleString()}
              </Descriptions.Item>
            </Descriptions>
          </Space>
        )}
      </Drawer>
    </div>
  )
}
