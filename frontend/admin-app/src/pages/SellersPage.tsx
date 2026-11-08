import {
  CheckCircleOutlined,
  ClockCircleOutlined,
  CloseCircleOutlined,
  DownloadOutlined,
  EyeOutlined,
  ReloadOutlined,
  SearchOutlined,
  ShopOutlined,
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
  Form,
  Image,
  Input,
  Modal,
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
import { useEffect, useMemo, useState } from 'react'
import { useSearchParams } from 'react-router-dom'
import { resolveMediaUrl } from '../api/resolveUrl'
import { approveStore, getStores, rejectStore } from '../api/seller'
import type { SellerStore } from '../api/types'
import { useAuth } from '../auth/AuthContext'
import { exportCsv } from '../utils/exportCsv'

const statusOptions = [
  { label: 'All Statuses', value: 'All' },
  { label: 'Pending KYC', value: 'Pending' },
  { label: 'Approved', value: 'Approved' },
  { label: 'Rejected', value: 'Rejected' },
]

function statusTag(status: number) {
  if (status === 0) return <Tag color="warning">Pending</Tag>
  if (status === 1) return <Tag color="success">Approved</Tag>
  if (status === 2) return <Tag color="error">Rejected</Tag>
  return <Tag>Unknown</Tag>
}

function businessTypeLabel(t: number) {
  if (t === 0) return 'Home Farmer'
  if (t === 1) return 'Home Baker'
  if (t === 2) return 'Dairy Supplier'
  if (t === 3) return 'Grocery Reseller'
  return String(t)
}

export function SellersPage() {
  const { idToken } = useAuth()
  const qc = useQueryClient()
  const [searchParams, setSearchParams] = useSearchParams()

  const initialStatus = searchParams.get('status') ?? 'All'
  const [status, setStatus] = useState<string>(
    ['All', 'Pending', 'Approved', 'Rejected'].includes(initialStatus)
      ? initialStatus
      : 'All',
  )
  const [search, setSearch] = useState('')
  const [selectedId, setSelectedId] = useState<string | null>(null)
  const [actingId, setActingId] = useState<string | null>(null)
  const [rejectingStoreId, setRejectingStoreId] = useState<string | null>(null)
  const [rejectForm] = Form.useForm<{ reason: string }>()

  useEffect(() => {
    const qStatus = searchParams.get('status')
    if (qStatus && ['All', 'Pending', 'Approved', 'Rejected'].includes(qStatus)) {
      setStatus(qStatus)
    }
  }, [searchParams])

  const storesQuery = useQuery({
    queryKey: ['stores'],
    queryFn: () => getStores(idToken!),
    enabled: Boolean(idToken),
  })

  const allStores = useMemo(() => storesQuery.data ?? [], [storesQuery.data])

  const selected = useMemo(
    () => allStores.find((s) => s.id === selectedId) ?? null,
    [allStores, selectedId],
  )

  const rejectingStore = useMemo(
    () => allStores.find((s) => s.id === rejectingStoreId) ?? null,
    [allStores, rejectingStoreId],
  )

  const approveMutation = useMutation({
    mutationFn: async (id: string) => {
      setActingId(id)
      return approveStore(idToken!, id)
    },
    onSuccess: async () => {
      message.success('Seller store approved')
      await Promise.all([
        qc.invalidateQueries({ queryKey: ['stores'] }),
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] }),
      ])
    },
    onError: (err: unknown) => {
      const msg =
        (err as { response?: { data?: { message?: string } } })?.response?.data
          ?.message ??
        (err instanceof Error ? err.message : 'Failed to approve seller store')
      message.error(msg)
    },
    onSettled: () => setActingId(null),
  })

  const rejectMutation = useMutation({
    mutationFn: async ({ id, reason }: { id: string; reason?: string }) => {
      setActingId(id)
      return rejectStore(idToken!, id, reason)
    },
    onSuccess: async () => {
      message.success('Seller store rejected with feedback note')
      setRejectingStoreId(null)
      rejectForm.resetFields()
      await Promise.all([
        qc.invalidateQueries({ queryKey: ['stores'] }),
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] }),
      ])
    },
    onError: (err: unknown) => {
      const msg =
        (err as { response?: { data?: { message?: string } } })?.response?.data
          ?.message ??
        (err instanceof Error ? err.message : 'Failed to reject seller store')
      message.error(msg)
    },
    onSettled: () => setActingId(null),
  })

  const stats = useMemo(
    () => ({
      total: allStores.length,
      pending: allStores.filter((s) => s.status === 0).length,
      approved: allStores.filter((s) => s.status === 1).length,
      rejected: allStores.filter((s) => s.status === 2).length,
    }),
    [allStores],
  )

  const filteredStores = useMemo(() => {
    const q = search.trim().toLowerCase()
    return allStores.filter((s) => {
      if (status === 'Pending' && s.status !== 0) return false
      if (status === 'Approved' && s.status !== 1) return false
      if (status === 'Rejected' && s.status !== 2) return false

      if (q) {
        const haystack = [
          s.storeName,
          s.ownerFullName,
          s.email,
          s.phoneNumber,
          s.city,
          s.district,
          s.nicNumber,
          s.businessRegistration,
        ]
          .filter(Boolean)
          .join(' ')
          .toLowerCase()
        if (!haystack.includes(q)) return false
      }
      return true
    })
  }, [allStores, status, search])

  const openRejectModal = (store: SellerStore) => {
    setRejectingStoreId(store.id)
    rejectForm.setFieldsValue({
      reason: store.rejectionReason ?? '',
    })
  }

  const handleExportCsv = () => {
    exportCsv(
      `surplify-seller-stores-${status.toLowerCase()}.csv`,
      filteredStores.map((s) => ({
        StoreId: s.id,
        StoreName: s.storeName,
        OwnerName: s.ownerFullName,
        Email: s.email,
        Phone: s.phoneNumber,
        City: s.city,
        District: s.district,
        BusinessType: businessTypeLabel(s.businessType),
        NIC: s.nicNumber ?? '',
        BusinessReg: s.businessRegistration ?? '',
        Status:
          s.status === 1 ? 'Approved' : s.status === 2 ? 'Rejected' : 'Pending',
        RejectionReason: s.rejectionReason ?? '',
        CreatedAt: s.createdAt,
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
              title="Total Stores"
              value={stats.total}
              prefix={<ShopOutlined />}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Pending KYC Review"
              value={stats.pending}
              valueStyle={{ color: stats.pending > 0 ? '#d97706' : undefined }}
              prefix={<ClockCircleOutlined />}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Approved Stores"
              value={stats.approved}
              valueStyle={{ color: '#16a34a' }}
              prefix={<CheckCircleOutlined />}
            />
          </Card>
        </Col>
        <Col xs={12} md={6}>
          <Card size="small">
            <Statistic
              title="Rejected Stores"
              value={stats.rejected}
              valueStyle={{ color: stats.rejected > 0 ? '#dc2626' : undefined }}
              prefix={<CloseCircleOutlined />}
            />
          </Card>
        </Col>
      </Row>

      {storesQuery.isError && (
        <Alert
          type="error"
          showIcon
          style={{ marginBottom: 16 }}
          message="Failed to load seller stores"
          description={
            storesQuery.error instanceof Error
              ? storesQuery.error.message
              : 'Unable to fetch seller store directory.'
          }
          action={
            <Button size="small" danger onClick={() => void storesQuery.refetch()}>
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
              placeholder="Search store, owner, NIC, city, district..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              style={{ width: 290 }}
            />
            <Select
              style={{ width: 175 }}
              value={status}
              onChange={(val) => {
                setStatus(val)
                const next = new URLSearchParams(searchParams)
                if (val === 'All') next.delete('status')
                else next.set('status', val)
                setSearchParams(next, { replace: true })
              }}
              options={statusOptions}
            />
          </Space>

          <Space>
            <Button
              icon={<DownloadOutlined />}
              disabled={filteredStores.length === 0}
              onClick={handleExportCsv}
            >
              Export CSV
            </Button>
            <Button
              icon={<ReloadOutlined spin={storesQuery.isFetching} />}
              onClick={() => void storesQuery.refetch()}
            />
          </Space>
        </div>

        <Table<SellerStore>
          rowKey={(s) => s.id}
          loading={storesQuery.isLoading}
          dataSource={filteredStores}
          scroll={{ x: 'max-content' }}
          rowClassName="clickable-row"
          onRow={(s) => ({
            onClick: () => setSelectedId(s.id),
          })}
          pagination={{
            pageSize: 10,
            showSizeChanger: true,
            showTotal: (total, range) =>
              `Showing ${range[0]}-${range[1]} of ${total} stores`,
          }}
          locale={{
            emptyText: (
              <Empty
                image={Empty.PRESENTED_IMAGE_SIMPLE}
                description="No seller stores match your selected filters"
              />
            ),
          }}
          columns={[
            {
              title: 'Store & Owner',
              render: (_, s) => {
                const logoUrl = resolveMediaUrl(
                  s.storeLogoUrl || s.sellerProfileImageUrl,
                )
                return (
                  <Space size={10}>
                    <Avatar src={logoUrl} icon={<ShopOutlined />} shape="square" size={40} />
                    <div>
                      <Typography.Text strong style={{ display: 'block' }}>
                        {s.storeName}
                      </Typography.Text>
                      <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                        {s.ownerFullName}
                      </Typography.Text>
                    </div>
                  </Space>
                )
              },
            },
            {
              title: 'Contact',
              render: (_, s) => (
                <div>
                  <Typography.Text style={{ display: 'block', fontSize: 13 }}>
                    {s.phoneNumber || '-'}
                  </Typography.Text>
                  <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                    {s.email || '-'}
                  </Typography.Text>
                </div>
              ),
            },
            {
              title: 'Location',
              render: (_, s) => (
                <div>
                  <Typography.Text style={{ display: 'block', fontSize: 13 }}>
                    {s.city || '-'}
                  </Typography.Text>
                  <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                    {s.district || '-'}
                  </Typography.Text>
                </div>
              ),
            },
            {
              title: 'Business Type',
              dataIndex: 'businessType',
              render: (v: number) => <Tag>{businessTypeLabel(v)}</Tag>,
            },
            {
              title: 'Status',
              render: (_, s) => (
                <div>
                  {statusTag(s.status)}
                  {s.status === 2 && s.rejectionReason && (
                    <Typography.Text
                      type="danger"
                      style={{
                        display: 'block',
                        fontSize: 11,
                        maxWidth: 180,
                        marginTop: 2,
                      }}
                      ellipsis={{ tooltip: s.rejectionReason }}
                    >
                      Reason: {s.rejectionReason}
                    </Typography.Text>
                  )}
                </div>
              ),
            },
            {
              title: 'Applied',
              dataIndex: 'createdAt',
              sorter: (a, b) =>
                new Date(a.createdAt).getTime() - new Date(b.createdAt).getTime(),
              defaultSortOrder: 'descend',
              render: (v: string) => new Date(v).toLocaleDateString(),
            },
            {
              title: 'Actions',
              fixed: 'right',
              render: (_, s) => {
                const isRowActing = actingId === s.id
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
                      onClick={() => setSelectedId(s.id)}
                    >
                      Inspect
                    </Button>
                    <Popconfirm
                      title="Approve this seller store?"
                      description="Enables the seller to publish produce listings to the live marketplace."
                      okText="Approve"
                      onConfirm={() => approveMutation.mutate(s.id)}
                      disabled={s.status === 1}
                    >
                      <Button
                        size="small"
                        type={s.status === 0 ? 'primary' : 'default'}
                        disabled={s.status === 1}
                        loading={isRowActing && approveMutation.isPending}
                      >
                        Approve
                      </Button>
                    </Popconfirm>

                    <Button
                      size="small"
                      danger
                      disabled={s.status === 2}
                      loading={isRowActing && rejectMutation.isPending}
                      onClick={() => openRejectModal(s)}
                    >
                      Reject
                    </Button>
                  </Space>
                )
              },
            },
          ]}
        />
      </Card>

      {/* Live Store KYC Drawer */}
      <Drawer
        title={selected ? `Seller Store KYC - ${selected.storeName}` : 'Seller Store Details'}
        width={640}
        open={Boolean(selected)}
        onClose={() => setSelectedId(null)}
        extra={
          selected ? (
            <Space>
              <Popconfirm
                title="Approve this seller store?"
                onConfirm={() => approveMutation.mutate(selected.id)}
                disabled={selected.status === 1}
              >
                <Button
                  type="primary"
                  disabled={selected.status === 1}
                  loading={actingId === selected.id && approveMutation.isPending}
                >
                  Approve Store
                </Button>
              </Popconfirm>
              <Button
                danger
                disabled={selected.status === 2}
                loading={actingId === selected.id && rejectMutation.isPending}
                onClick={() => openRejectModal(selected)}
              >
                Reject Store
              </Button>
            </Space>
          ) : null
        }
      >
        {selected && (
          <Space direction="vertical" size={16} style={{ width: '100%' }}>
            {selected.status === 2 && selected.rejectionReason && (
              <Alert
                type="error"
                showIcon
                message="Store Application Rejected"
                description={`Reason shared with seller: ${selected.rejectionReason}`}
              />
            )}

            <Descriptions bordered size="small" column={2}>
              <Descriptions.Item label="Store ID" span={2}>
                <Typography.Text copyable>{selected.id}</Typography.Text>
              </Descriptions.Item>
              <Descriptions.Item label="KYC Status">
                {statusTag(selected.status)}
              </Descriptions.Item>
              <Descriptions.Item label="Business Type">
                {businessTypeLabel(selected.businessType)}
              </Descriptions.Item>
              <Descriptions.Item label="Store Name" span={2}>
                <Typography.Text strong>{selected.storeName}</Typography.Text>
              </Descriptions.Item>
              <Descriptions.Item label="Owner Name">
                {selected.ownerFullName}
              </Descriptions.Item>
              <Descriptions.Item label="NIC Number">
                {selected.nicNumber || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Phone">
                {selected.phoneNumber}
              </Descriptions.Item>
              <Descriptions.Item label="Email">
                {selected.email}
              </Descriptions.Item>
              <Descriptions.Item label="Business Reg. No.">
                {selected.businessRegistration || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Food Safety Agreement">
                {selected.foodSafetyAgreementAccepted ? (
                  <Tag color="success">Accepted</Tag>
                ) : (
                  <Tag color="error">Not Accepted</Tag>
                )}
              </Descriptions.Item>
              <Descriptions.Item label="Street Address" span={2}>
                {selected.streetAddress}
              </Descriptions.Item>
              <Descriptions.Item label="City">{selected.city}</Descriptions.Item>
              <Descriptions.Item label="District">
                {selected.district}
              </Descriptions.Item>
              <Descriptions.Item label="Google Maps Pin" span={2}>
                {selected.googleMapsPin || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Description" span={2}>
                {selected.storeDescription || '-'}
              </Descriptions.Item>
              <Descriptions.Item label="Created">
                {new Date(selected.createdAt).toLocaleString()}
              </Descriptions.Item>
              <Descriptions.Item label="Updated">
                {new Date(selected.updatedAt).toLocaleString()}
              </Descriptions.Item>
            </Descriptions>

            {(resolveMediaUrl(selected.sellerProfileImageUrl) ||
              resolveMediaUrl(selected.storeLogoUrl) ||
              resolveMediaUrl(selected.storeBannerImageUrl)) && (
              <div>
                <Typography.Text strong style={{ display: 'block', marginBottom: 8 }}>
                  Store & Seller Media
                </Typography.Text>
                <Space wrap size={12}>
                  {resolveMediaUrl(selected.sellerProfileImageUrl) && (
                    <div>
                      <Image
                        width={120}
                        height={120}
                        src={resolveMediaUrl(selected.sellerProfileImageUrl)}
                        alt="Seller profile"
                        style={{ borderRadius: 10, objectFit: 'cover' }}
                      />
                      <Typography.Text
                        type="secondary"
                        style={{ display: 'block', fontSize: 11, marginTop: 4 }}
                      >
                        Seller Profile
                      </Typography.Text>
                    </div>
                  )}
                  {resolveMediaUrl(selected.storeLogoUrl) && (
                    <div>
                      <Image
                        width={120}
                        height={120}
                        src={resolveMediaUrl(selected.storeLogoUrl)}
                        alt="Store logo"
                        style={{ borderRadius: 10, objectFit: 'cover' }}
                      />
                      <Typography.Text
                        type="secondary"
                        style={{ display: 'block', fontSize: 11, marginTop: 4 }}
                      >
                        Store Logo
                      </Typography.Text>
                    </div>
                  )}
                  {resolveMediaUrl(selected.storeBannerImageUrl) && (
                    <div>
                      <Image
                        width={260}
                        height={120}
                        src={resolveMediaUrl(selected.storeBannerImageUrl)}
                        alt="Store banner"
                        style={{ borderRadius: 10, objectFit: 'cover' }}
                      />
                      <Typography.Text
                        type="secondary"
                        style={{ display: 'block', fontSize: 11, marginTop: 4 }}
                      >
                        Store Banner
                      </Typography.Text>
                    </div>
                  )}
                </Space>
              </div>
            )}
          </Space>
        )}
      </Drawer>

      {/* Rejection Reason Modal */}
      <Modal
        title={
          rejectingStore
            ? `Reject Store - ${rejectingStore.storeName}`
            : 'Reject Seller Store'
        }
        open={Boolean(rejectingStore)}
        onCancel={() => setRejectingStoreId(null)}
        okText="Confirm Rejection"
        okButtonProps={{ danger: true }}
        confirmLoading={rejectMutation.isPending}
        onOk={async () => {
          if (!rejectingStore) return
          const values = await rejectForm.validateFields()
          rejectMutation.mutate({
            id: rejectingStore.id,
            reason: values.reason,
          })
        }}
      >
        <Form form={rejectForm} layout="vertical">
          <Form.Item
            name="reason"
            label="Rejection Reason (Visible to Seller)"
            rules={[
              {
                required: true,
                message: 'Please provide a clear reason so the seller can correct and resubmit',
              },
              { max: 400, message: 'Keep reason under 400 characters' },
            ]}
          >
            <Input.TextArea
              rows={4}
              placeholder="e.g., NIC number incomplete or store address / business registration could not be verified. Please update your store details and resubmit."
            />
          </Form.Item>
        </Form>
      </Modal>
    </div>
  )
}
